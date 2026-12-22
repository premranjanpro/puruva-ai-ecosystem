using System.Data;
using System.Security.Claims;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.SignalR;
using PruvaVoice.Api.Endpoints.AiCalls;
using PruvaVoice.Api.Hubs;
using PruvaVoice.Api.Models;
using PruvaVoice.Api.Services;

namespace PruvaVoice.Api.Endpoints;

public static class AiCallEndpoints
{
    private static async Task EnsureTablesAsync(IDbConnection db) =>
        await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

    private static async Task<(string apiKey, string apiSecret, string url)> GetLiveKitConfigAsync(IDbConnection db) =>
        await AiCallsSchemaAndHelpers.GetLiveKitConfigAsync(db);

    private static string ResolvePublicLiveKitUrl(string rawUrl, string? requestHost) =>
        AiCallsSchemaAndHelpers.ResolvePublicLiveKitUrl(rawUrl, requestHost);

    public static void MapAiCallEndpoints(this WebApplication app)
    {
        // 1. Check AI feature visibility for current user
        app.MapGet("/api/ai/visibility", async (ClaimsPrincipal? cp, IDbConnection db) =>
        {
            var mode = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_visibility_mode'") ?? "all";

            if (mode == "none") return Results.Ok(new { isVisible = false, mode });
            if (mode == "all") return Results.Ok(new { isVisible = true, mode });

            var userId = cp != null ? CurrentUser.Id(cp) : Guid.Empty;
            if (userId == Guid.Empty) return Results.Ok(new { isVisible = false, mode, reason = "Authentication required for targeted access" });

            var userPhone = await db.ExecuteScalarAsync<string?>("SELECT phone FROM app_user WHERE id=@userId", new { userId }) ?? "";
            var userIdStr = userId.ToString();

            if (mode == "whitelist")
            {
                var whitelist = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_whitelist_users'") ?? "";
                var isAllowed = whitelist.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Any(entry => entry.Equals(userPhone, StringComparison.OrdinalIgnoreCase) || entry.Equals(userIdStr, StringComparison.OrdinalIgnoreCase));
                return Results.Ok(new { isVisible = isAllowed, mode });
            }

            if (mode == "blacklist")
            {
                var blacklist = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_blacklist_users'") ?? "";
                var isBlocked = blacklist.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Any(entry => entry.Equals(userPhone, StringComparison.OrdinalIgnoreCase) || entry.Equals(userIdStr, StringComparison.OrdinalIgnoreCase));
                return Results.Ok(new { isVisible = !isBlocked, mode });
            }

            return Results.Ok(new { isVisible = true, mode });
        });

        // 2. Available AI Personas catalog & options (Dynamic from ai_persona_config, scoped by appType)
        app.MapGet("/api/ai/options", async (string? appType, HttpContext httpContext, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);

            var resolvedAppType = (appType ?? httpContext.Request.Headers["X-App-Type"].FirstOrDefault() ?? "").Trim().ToLowerInvariant();

            var dbPersonas = await db.QueryAsync<dynamic>(@"
                SELECT id, name, subtitle, category, rate_per_minute, greeting_text, tts_engine, tts_voice, custom_questions::text as questions_json, is_active
                FROM ai_persona_config
                WHERE is_active = TRUE
                ORDER BY created_at ASC");

            var filteredPersonas = dbPersonas.Where(p =>
            {
                var pid = ((string)p.id).ToLowerInvariant();
                if (resolvedAppType is "puruva_kids" or "kids")
                    return pid == "persona_role_kids_learning";
                if (resolvedAppType is "calling_adult" or "calling")
                    return pid != "persona_role_kids_learning" && pid != "persona_role_kids_game";
                return pid != "persona_role_kids_game"; // Unified Puruva replaces standalone kids_game
            });

            var iconMap = new Dictionary<string, (string icon, string color)>
            {
                ["persona_role_cab_booking"] = ("local_taxi", "#F59E0B"),
                ["persona_role_software_sales"] = ("storefront", "#6366F1"),
                ["persona_role_sales_office"] = ("business", "#0EA5E9"),
                ["persona_role_hr_interview"] = ("work_outline", "#3B82F6"),
                ["persona_role_software_developer"] = ("code", "#10B981"),
                ["persona_role_hr_job"] = ("badge", "#0284C7"),
                ["persona_role_kids_learning"] = ("child_care", "#F59E0B"),
                ["persona_role_kids_game"] = ("sports_esports", "#F97316"),
                ["persona_role_romantic_chat"] = ("favorite", "#EC4899"),
                ["persona_role_parents_care"] = ("health_and_safety", "#10B981"),
                ["persona_role_english_tutor"] = ("school", "#8B5CF6")
            };

            var personas = filteredPersonas.Select(p =>
            {
                var pid = (string)p.id;
                var (icon, color) = iconMap.TryGetValue(pid, out var ic) ? ic : ("smart_toy", "#6366F1");
                return new
                {
                    id = pid,
                    name = (string)p.name,
                    subtitle = (string)p.subtitle,
                    category = (string)p.category,
                    rate_per_minute = (decimal)p.rate_per_minute,
                    ratePerMinute = (decimal)p.rate_per_minute,
                    greeting_text = (string)p.greeting_text,
                    tts_engine = (string)p.tts_engine,
                    tts_voice = (string)p.tts_voice,
                    custom_questions = (string)p.questions_json,
                    icon,
                    color
                };
            }).ToList();

            var languages = new[]
            {
                new { id = "hindi", name = "हिन्दी (Hindi)", flag = "🇮🇳" },
                new { id = "hinglish", name = "Hinglish", flag = "🗣️" },
                new { id = "english", name = "English (India)", flag = "🇬🇧" }
            };

            var genders = new[]
            {
                new { id = "female", title = "Female Character", voice = "Swara / Neerja", icon = "woman" },
                new { id = "male", title = "Male Character", voice = "Madhur / Prabhat", icon = "man" }
            };

            return Results.Ok(new { success = true, personas, languages, genders });
        });

        // 3. Start AI Voice Call Session (Caller-Pays Model: Checks User Wallet Balance)
        app.MapPost("/api/ai/calls/start", async (StartAiCallDto dto, ClaimsPrincipal cp, IDbConnection db, LiveKitTokenService livekit, HttpContext httpContext) =>
        {
            await EnsureTablesAsync(db);

            var callerId = CurrentUser.Id(cp);
            if (callerId == Guid.Empty) return Results.Unauthorized();

            // Check visibility permission
            var mode = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_visibility_mode'") ?? "all";
            if (mode == "none") return Results.Problem("AI Calling is currently disabled by administrator.", statusCode: 403);

            if (mode == "whitelist" || mode == "blacklist")
            {
                var userPhone = await db.ExecuteScalarAsync<string?>("SELECT phone FROM app_user WHERE id=@callerId", new { callerId }) ?? "";
                var targetList = await db.ExecuteScalarAsync<string?>($"SELECT value FROM app_setting WHERE key='ai_{mode}_users'") ?? "";
                var isInList = targetList.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Any(entry => entry.Equals(userPhone, StringComparison.OrdinalIgnoreCase) || entry.Equals(callerId.ToString(), StringComparison.OrdinalIgnoreCase));

                if (mode == "whitelist" && !isInList) return Results.Problem("AI Calling is currently restricted.", statusCode: 403);
                if (mode == "blacklist" && isInList) return Results.Problem("AI Calling is not available for this account.", statusCode: 403);
            }

            // Read user's specific assigned persona (fallback to dto.PersonaId or default 'persona_role_kids_learning')
            var reqAppType = (httpContext.Request.Headers["X-App-Type"].FirstOrDefault() ?? "").Trim().ToLowerInvariant();
            var assignedPersona = await db.ExecuteScalarAsync<string?>("SELECT assigned_persona_id FROM app_user WHERE id=@callerId", new { callerId });
            var effectivePersona = !string.IsNullOrWhiteSpace(assignedPersona) ? assignedPersona : (string.IsNullOrWhiteSpace(dto.PersonaId) ? "persona_role_kids_learning" : dto.PersonaId);
            var cleanPersonaId = effectivePersona.StartsWith("persona_role_") ? effectivePersona : $"persona_role_{effectivePersona}";

            // Safety boundary: Kids app sessions must always stay on unified Puruva Kids Companion
            if (reqAppType is "puruva_kids" or "kids" || cleanPersonaId == "persona_role_kids_game")
            {
                cleanPersonaId = "persona_role_kids_learning";
            }

            // Dynamic Admin-configured billing resolution (no hardcoded free bypass)
            var personaFallbackRate = await db.ExecuteScalarAsync<decimal?>("SELECT rate_per_minute FROM ai_persona_config WHERE id=@cleanPersonaId", new { cleanPersonaId }) ?? 3.00m;
            var billingRule = await ApiPuruva.Services.BillingService.ResolveEffectiveBillingAsync(
                db, callerId, string.IsNullOrEmpty(reqAppType) ? "puruva_kids" : reqAppType, personaFallbackRate);

            if (billingRule.BillingMode == "quota_hard_stop" && billingRule.RemainingFreeMinutes <= 0)
            {
                return Results.BadRequest(new
                {
                    error = "Free minutes quota exhausted",
                    code = "QUOTA_EXHAUSTED",
                    message = $"Your {billingRule.QuotaPeriod} quota of {billingRule.FreeMinutesLimit} minutes has been used.",
                    planName = billingRule.PlanName,
                    quotaPeriod = billingRule.QuotaPeriod,
                    freeMinutesLimit = billingRule.FreeMinutesLimit,
                    minutesUsed = billingRule.MinutesUsedInPeriod
                });
            }

            bool requiresWalletCheck = billingRule.BillingMode == "per_minute"
                || (billingRule.BillingMode == "quota_then_per_minute" && billingRule.RemainingFreeMinutes <= 0);

            var personaRate = !requiresWalletCheck
                ? 0m
                : (billingRule.OverageRatePerMinute > 0m ? billingRule.OverageRatePerMinute : personaFallbackRate);

            if (requiresWalletCheck)
            {
                // Check caller wallet balance (must have at least 2 minutes of balance)
                var accBalance = await db.ExecuteScalarAsync<decimal?>("SELECT balance FROM wallet_account WHERE user_id=@callerId", new { callerId }) ?? 0m;
                var txnBalance = await db.ExecuteScalarAsync<decimal?>("SELECT COALESCE(SUM(amount), 0) FROM wallet_transaction WHERE user_id=@callerId", new { callerId }) ?? 0m;
                var balance = Math.Max(accBalance, txnBalance);

                if (balance > accBalance)
                {
                    await db.ExecuteAsync("INSERT INTO wallet_account (user_id, balance, currency, updated_at) VALUES (@callerId, @balance, 'INR', now()) ON CONFLICT (user_id) DO UPDATE SET balance=@balance, updated_at=now()", new { callerId, balance });
                }

                var minRequired = personaRate * 2.0m;
                if (balance < minRequired)
                {
                    return Results.BadRequest(new
                    {
                        error = "Insufficient wallet balance",
                        code = "LOW_BALANCE",
                        message = $"AI Call requires at least ₹{minRequired:F2} (2 minutes balance @ ₹{personaRate:F2}/min). Current balance: ₹{balance:F2}",
                        currentBalance = balance,
                        requiredBalance = minRequired,
                        ratePerMinute = personaRate
                    });
                }
            }

            var roomName = $"ai_call_{cleanPersonaId}_{Guid.NewGuid():N}";

            // Insert into call_session: is_outbound_ai = FALSE (User initiated, so user pays)
            var callId = await db.ExecuteScalarAsync<Guid>(
                "INSERT INTO call_session(caller_user_id, host_user_id, room_name, status, rate_per_minute, is_outbound_ai, started_at, call_type) " +
                "VALUES(@callerId, @callerId, @roomName, 'connected', @personaRate, FALSE, now(), 'ai') RETURNING id",
                new { callerId, roomName, personaRate }
            );

            var (apiKey, apiSecret, rawLiveKitUrl) = await GetLiveKitConfigAsync(db);
            var liveKitUrl = ResolvePublicLiveKitUrl(rawLiveKitUrl, httpContext.Request.Host.Host);

            // Build metadata payload for Python Agent
            var metadataObj = new
            {
                call_id = callId.ToString(),
                caller_id = callerId.ToString(),
                persona_id = cleanPersonaId,
                rate_per_minute = personaRate,
                is_outbound = false,
                language = dto.Language,
                gender = dto.Gender,
                tts_provider = dto.TtsProvider,
                pitch = dto.Pitch,
                rate = dto.Rate,
                created_at = DateTimeOffset.UtcNow.ToUnixTimeSeconds()
            };
            var metadataJson = JsonSerializer.Serialize(metadataObj);

            // Generate JWT token with metadata
            var token = livekit.CreateToken(apiKey, apiSecret, roomName, callerId.ToString(), metadataJson);

            // Log event
            await db.ExecuteAsync("INSERT INTO call_event(call_session_id, event_type, actor_user_id) VALUES(@callId, 'ai_call_started', @callerId)", new { callId, callerId });

            return Results.Ok(new
            {
                callId,
                roomName,
                liveKitUrl,
                token,
                personaId = cleanPersonaId,
                ratePerMinute = personaRate,
                language = dto.Language,
                gender = dto.Gender
            });
        }).RequireAuthorization();

        // 3a. Bridge Call: Find matching online host (girl or boy based on requirement) and invite them into the ongoing LiveKit room
        app.MapPost("/api/ai/bridge-call", async (BridgeAiCallDto dto, IDbConnection db, LiveKitTokenService livekit, CallNotifier notifier, IHubContext<CallHub> hubContext) =>
        {
            if (string.IsNullOrWhiteSpace(dto.RoomName))
            {
                return Results.BadRequest(new { success = false, message = "RoomName is required" });
            }

            var genderFilter = (dto.DesiredGender?.Trim().ToLower() == "male" || dto.DesiredGender?.Trim().ToLower() == "boy") ? "male" : "female";
            var genderLabel = genderFilter == "female" ? "ladki" : "ladka";
            var cleanCity = dto.City?.Trim();
            var hasCity = !string.IsNullOrWhiteSpace(cleanCity);
            var cleanLanguage = dto.Language?.Trim();
            var hasLanguage = !string.IsNullOrWhiteSpace(cleanLanguage);

            // Resolve Caller User ID to strictly ensure AI never calls the caller themselves!
            Guid? callerId = null;
            if (!string.IsNullOrWhiteSpace(dto.CallerUserId) && Guid.TryParse(dto.CallerUserId, out var parsedCaller))
            {
                callerId = parsedCaller;
            }
            else
            {
                callerId = await db.QueryFirstOrDefaultAsync<Guid?>(
                    "SELECT caller_user_id FROM call_session WHERE room_name=@RoomName ORDER BY started_at DESC LIMIT 1",
                    new { dto.RoomName });
            }

            dynamic? host = null;
            bool isExactMatch = false;

            // 0. If specific target user requested (e.g. "priya", "user_5542", "rahul", "@username")
            if (host == null && !string.IsNullOrWhiteSpace(dto.TargetUsername))
            {
                var cleanTarget = dto.TargetUsername.Trim().TrimStart('@');
                host = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                    SELECT u.id, u.username, u.display_name, u.display_gender, u.city, u.languages, 
                           COALESCE(hp.rate_per_minute, 5.00) as rate_per_minute, 
                           COALESCE(hp.rating_avg, 4.85) as rating_avg, 
                           COALESCE(p.status, 'offline') as presence
                    FROM app_user u
                    LEFT JOIN host_profile hp ON hp.user_id = u.id AND hp.status = 'approved'
                    LEFT JOIN user_presence p ON p.user_id = u.id
                    WHERE u.status = 'active'
                      AND (@callerId IS NULL OR u.id <> @callerId)
                      AND (u.username ILIKE @cleanTarget 
                           OR u.display_name ILIKE @cleanTarget
                           OR u.username ILIKE '%' || @cleanTarget || '%'
                           OR u.display_name ILIKE '%' || @cleanTarget || '%')
                    ORDER BY CASE WHEN u.username ILIKE @cleanTarget THEN 0 ELSE 1 END,
                             CASE WHEN COALESCE(p.status, 'offline') = 'online' THEN 0 ELSE 1 END
                    LIMIT 1",
                    new { cleanTarget, callerId });

                if (host != null)
                {
                    string targetPresence = (string)(host.presence ?? "offline");
                    if (targetPresence != "online")
                    {
                        string foundName = (string)(host.display_name ?? host.username ?? cleanTarget);
                        string foundCity = (string)(host.city ?? "unke shahar");
                        return Results.Ok(new
                        {
                            success = false,
                            exactMatch = false,
                            targetUserFound = true,
                            isOnline = false,
                            message = $"@{foundName} abhi offline hain. Kya main {foundCity} se kisi doosri online host ko connect karoon?"
                        });
                    }
                    isExactMatch = true;
                }
                else
                {
                    return Results.Ok(new
                    {
                        success = false,
                        exactMatch = false,
                        targetUserFound = false,
                        message = $"Maaf kijiye, '@{cleanTarget}' naam ka koi registered user nahi mil paaya. Kya main kisi doosri online host se baat karaoon?"
                    });
                }
            }

            // Check if this is a confirmed bridge for a specific alternate host
            Guid confirmedGuid = Guid.Empty;
            if (host == null && !string.IsNullOrWhiteSpace(dto.ConfirmedHostId) && Guid.TryParse(dto.ConfirmedHostId, out confirmedGuid))
            {
                host = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                    SELECT u.id, u.username, u.display_gender, u.city, u.languages, hp.rate_per_minute, hp.rating_avg, COALESCE(p.status, 'offline') as presence
                    FROM host_profile hp
                    JOIN app_user u ON u.id = hp.user_id
                    LEFT JOIN user_presence p ON p.user_id = u.id
                    WHERE u.id = @confirmedGuid 
                      AND hp.status = 'approved' 
                      AND u.status = 'active'
                      AND (@callerId IS NULL OR u.id <> @callerId)",
                    new { confirmedGuid, callerId });
                isExactMatch = true;
            }

            // 1. If city requested (e.g. 'Delhi'), search for an active, approved REAL ONLINE host from that city
            if (host == null && hasCity)
            {
                host = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                    SELECT u.id, u.username, u.display_gender, u.city, u.languages, hp.rate_per_minute, hp.rating_avg, COALESCE(p.status, 'offline') as presence
                    FROM host_profile hp
                    JOIN app_user u ON u.id = hp.user_id
                    LEFT JOIN user_presence p ON p.user_id = u.id
                    WHERE hp.status = 'approved' 
                      AND u.status = 'active'
                      AND LOWER(u.display_gender) = @genderFilter
                      AND COALESCE(p.status, 'offline') = 'online'
                      AND (@callerId IS NULL OR u.id <> @callerId)
                      AND (u.city ILIKE '%' || @cleanCity || '%' OR array_to_string(hp.languages, ', ') ILIKE '%' || @cleanCity || '%' OR u.languages ILIKE '%' || @cleanCity || '%')
                    ORDER BY hp.rating_avg DESC
                    LIMIT 1",
                    new { genderFilter, cleanCity, callerId });

                if (host != null)
                {
                    isExactMatch = true;
                }
            }

            // 2. If city was requested but NO online host found in that city:
            // Check if an alternate ONLINE host of that gender is available elsewhere!
            if (host == null && hasCity)
            {
                var alternateHost = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                    SELECT u.id, u.username, u.display_gender, u.city, u.languages, hp.rate_per_minute, hp.rating_avg, COALESCE(p.status, 'offline') as presence
                    FROM host_profile hp
                    JOIN app_user u ON u.id = hp.user_id
                    LEFT JOIN user_presence p ON p.user_id = u.id
                    WHERE hp.status = 'approved' 
                      AND u.status = 'active'
                      AND LOWER(u.display_gender) = @genderFilter
                      AND COALESCE(p.status, 'offline') = 'online'
                      AND (@callerId IS NULL OR u.id <> @callerId)
                    ORDER BY CASE WHEN (@hasLanguage AND (u.languages ILIKE '%' || @cleanLanguage || '%' OR array_to_string(hp.languages, ', ') ILIKE '%' || @cleanLanguage || '%')) THEN 0 ELSE 1 END,
                             hp.rating_avg DESC
                    LIMIT 1",
                    new { genderFilter, hasLanguage, cleanLanguage, callerId });

                if (alternateHost != null)
                {
                    if (dto.ForceConnectAlternate)
                    {
                        host = alternateHost;
                        isExactMatch = true;
                    }
                    else
                    {
                        // Return alternate option HONESTLY without fake commitment
                        string altUsername = (string)alternateHost.username ?? "User";
                        string altCity = (string)(alternateHost.city ?? "dusre shahar");
                        string altGender = (string)(alternateHost.display_gender ?? genderFilter);
                        return Results.Ok(new
                        {
                            success = false,
                            exactMatch = false,
                            alternateFound = true,
                            alternateHostId = alternateHost.id.ToString(),
                            alternateUsername = altUsername,
                            alternateCity = altCity,
                            alternateGender = altGender,
                            message = $"{cleanCity} ki to abhi koi {genderLabel} online nahi hai, lekin ek {genderLabel} ({altCity} se) abhi online hain. Kya unke sath call laga doon?"
                        });
                    }
                }
            }

            // 3. If no specific city was requested (e.g. user simply asked for a Hindi-speaking boy or girl who is not boring)
            if (host == null && !hasCity)
            {
                host = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                    SELECT u.id, u.username, u.display_gender, u.city, u.languages, hp.rate_per_minute, hp.rating_avg, COALESCE(p.status, 'offline') as presence
                    FROM host_profile hp
                    JOIN app_user u ON u.id = hp.user_id
                    LEFT JOIN user_presence p ON p.user_id = u.id
                    WHERE hp.status = 'approved' 
                      AND u.status = 'active'
                      AND LOWER(u.display_gender) = @genderFilter
                      AND COALESCE(p.status, 'offline') = 'online'
                      AND (@callerId IS NULL OR u.id <> @callerId)
                    ORDER BY CASE WHEN (@hasLanguage AND (u.languages ILIKE '%' || @cleanLanguage || '%' OR array_to_string(hp.languages, ', ') ILIKE '%' || @cleanLanguage || '%')) THEN 0 ELSE 1 END,
                             hp.rating_avg DESC
                    LIMIT 1",
                    new { genderFilter, hasLanguage, cleanLanguage, callerId });

                if (host != null)
                {
                    isExactMatch = true;
                }
            }

            // 4. No online host available at all
            if (host == null)
            {
                var cityMention = hasCity ? $" {cleanCity} se" : "";
                return Results.Ok(new
                {
                    success = false,
                    exactMatch = false,
                    alternateFound = false,
                    message = $"Maaf kijiye, is samay koi bhi {genderLabel}{cityMention} online nahi mil paaye. Lekin main yahin hoon aapke saath, bataiye aapka din kaisa raha?"
                });
            }

            Guid hostUserId = (Guid)host.id;
            string hostUsername = (string)host.username ?? "Host";
            string matchedGender = (string)(host.display_gender ?? genderFilter);
            string hostCity = (string)(host.city ?? "Online");

            // Generate LiveKit token for the host into the SAME room
            var (apiKey, apiSecret, _) = await GetLiveKitConfigAsync(db);
            var hostToken = livekit.CreateToken(apiKey, apiSecret, dto.RoomName, hostUserId.ToString());

            // Create call_session entry for this bridged call so /api/calls/{callId}/accept succeeds
            var bridgeCallId = Guid.NewGuid();
            decimal hostRate = host.rate_per_minute is decimal rm ? rm : (decimal.TryParse(host.rate_per_minute?.ToString(), out decimal pr) ? pr : 5.0m);
            await db.ExecuteAsync(@"
                INSERT INTO call_session(id, caller_user_id, host_user_id, room_name, status, rate_per_minute, is_outbound_ai, started_at)
                VALUES(@bridgeCallId, @callerGuid, @hostUserId, @RoomName, 'ringing', @hostRate, false, now())",
                new { bridgeCallId, callerGuid = callerId ?? hostUserId, hostUserId, dto.RoomName, hostRate });

            // Notify host via SignalR and FCM push (Strictly Anonymous: Caller phone/real name hidden!)
            await hubContext.Clients.Group($"user:{hostUserId}").SendAsync("incomingCall", new
            {
                callId = bridgeCallId.ToString(),
                callerUsername = "AI Matchmaker • Live Connect",
                roomName = dto.RoomName,
                token = hostToken
            });

            var latestDeviceToken = await db.ExecuteScalarAsync<string?>("SELECT fcm_token FROM user_device WHERE user_id=@hostUserId ORDER BY last_seen_at DESC LIMIT 1", new { hostUserId });
            await notifier.NotifyIncomingCallAsync(db, hostUserId, bridgeCallId, "AI Matchmaker • Live Connect", latestDeviceToken);

            return Results.Ok(new
            {
                success = true,
                exactMatch = isExactMatch,
                hostId = hostUserId,
                hostUsername,
                gender = matchedGender,
                city = hostCity,
                rating = host.rating_avg ?? 4.8,
                roomName = dto.RoomName,
                message = $"Badhai ho! {hostUsername} ({matchedGender}{(string.IsNullOrWhiteSpace(hostCity) ? "" : $", {hostCity}")}) ko aapki call me connect kiya ja raha hai. Bas do second hold kijiye."
            });
        });

        // 3b. User-to-User Direct Chat: Fetch recent messages between 2 users
        app.MapGet("/api/chat/messages/{otherUserId:guid}", async (Guid otherUserId, ClaimsPrincipal cp, IDbConnection db) =>
        {
            var myId = CurrentUser.Id(cp);
            if (myId == Guid.Empty) return Results.Unauthorized();

            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS user_chat_message (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    sender_id UUID NOT NULL,
                    recipient_id UUID NOT NULL,
                    text TEXT NOT NULL,
                    message_type VARCHAR(50) DEFAULT 'text',
                    is_read BOOLEAN DEFAULT false,
                    created_at TIMESTAMPTZ DEFAULT NOW()
                );");

            var messages = await db.QueryAsync(@"
                SELECT id, sender_id, recipient_id, text, message_type, is_read, created_at
                FROM user_chat_message
                WHERE (sender_id = @myId AND recipient_id = @otherUserId)
                   OR (sender_id = @otherUserId AND recipient_id = @myId)
                ORDER BY created_at ASC
                LIMIT 100", new { myId, otherUserId });

            // Mark unread messages as read
            await db.ExecuteAsync(@"
                UPDATE user_chat_message 
                SET is_read = true 
                WHERE recipient_id = @myId AND sender_id = @otherUserId AND is_read = false",
                new { myId, otherUserId });

            return Results.Ok(messages);
        }).RequireAuthorization();

        // 3c. User-to-User Direct Chat: Send a message via REST
        app.MapPost("/api/chat/send", async (SendChatRestDto dto, ClaimsPrincipal cp, IDbConnection db, IHubContext<CallHub> hubContext) =>
        {
            var myId = CurrentUser.Id(cp);
            if (myId == Guid.Empty) return Results.Unauthorized();

            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS user_chat_message (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    sender_id UUID NOT NULL,
                    recipient_id UUID NOT NULL,
                    text TEXT NOT NULL,
                    message_type VARCHAR(50) DEFAULT 'text',
                    is_read BOOLEAN DEFAULT false,
                    created_at TIMESTAMPTZ DEFAULT NOW()
                );");

            var msgId = await db.ExecuteScalarAsync<Guid>(@"
                INSERT INTO user_chat_message(sender_id, recipient_id, text, message_type)
                VALUES(@myId, @RecipientId, @Text, @MessageType)
                RETURNING id",
                new { myId, dto.RecipientId, dto.Text, MessageType = dto.MessageType ?? "text" });

            var payload = new
            {
                id = msgId,
                senderId = myId.ToString(),
                recipientUserId = dto.RecipientId.ToString(),
                text = dto.Text,
                messageType = dto.MessageType ?? "text",
                timestamp = DateTime.UtcNow
            };

            await hubContext.Clients.Group($"user:{dto.RecipientId}").SendAsync("receiveDirectMessage", payload);

            return Results.Ok(new { success = true, id = msgId, message = "Message sent" });
        }).RequireAuthorization();

        // 3b. Start AI Voice Call Session for Admin (Browser Dashboard)
        app.MapPost("/api/admin/ai/calls/start", async (StartAiCallDto dto, IDbConnection db, LiveKitTokenService livekit, HttpContext httpContext) =>
        {
            await EnsureTablesAsync(db);

            // Find or create admin user for caller ID foreign key
            var adminId = await db.ExecuteScalarAsync<Guid?>(
                "SELECT id FROM app_user WHERE role='admin' ORDER BY created_at ASC LIMIT 1"
            );

            if (!adminId.HasValue)
            {
                adminId = await db.ExecuteScalarAsync<Guid?>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");
                if (!adminId.HasValue)
                {
                    adminId = await db.ExecuteScalarAsync<Guid>(
                        "INSERT INTO app_user(username, phone, role, status) VALUES('Admin', 'admin', 'admin', 'active') RETURNING id"
                    );
                }
            }

            var callerId = adminId.Value;
            var cleanPersonaId = dto.PersonaId.StartsWith("persona_role_") ? dto.PersonaId : $"persona_role_{dto.PersonaId}";
            var roomName = $"ai_call_{cleanPersonaId}_{Guid.NewGuid():N}";

            // Insert into call_session for tracking duration and billing
            var callId = await db.ExecuteScalarAsync<Guid>(
                "INSERT INTO call_session(caller_user_id, host_user_id, room_name, status, rate_per_minute, started_at, call_type) " +
                "VALUES(@callerId, @callerId, @roomName, 'connected', 0, now(), 'ai') RETURNING id",
                new { callerId, roomName }
            );

            var (apiKey, apiSecret, rawLiveKitUrl) = await GetLiveKitConfigAsync(db);
            var liveKitUrl = ResolvePublicLiveKitUrl(rawLiveKitUrl, httpContext.Request.Host.Host);

            // Build metadata payload for Python Agent
            var metadataObj = new
            {
                call_id = callId.ToString(),
                caller_id = callerId.ToString(),
                persona_id = cleanPersonaId,
                language = dto.Language,
                gender = dto.Gender,
                tts_provider = dto.TtsProvider,
                pitch = dto.Pitch,
                rate = dto.Rate,
                is_admin = true,
                created_at = DateTimeOffset.UtcNow.ToUnixTimeSeconds()
            };
            var metadataJson = JsonSerializer.Serialize(metadataObj);

            // Generate JWT token with metadata
            var token = livekit.CreateToken(apiKey, apiSecret, roomName, $"admin_{callerId}", metadataJson);

            // Log event
            await db.ExecuteAsync("INSERT INTO call_event(call_session_id, event_type, actor_user_id) VALUES(@callId, 'admin_ai_call_started', @callerId)", new { callId, callerId });

            return Results.Ok(new
            {
                callId,
                roomName,
                liveKitUrl,
                token,
                personaId = cleanPersonaId,
                language = dto.Language,
                gender = dto.Gender
            });
        });

        // 4. End AI Call & Log Duration + Audio Recording (Enforces Caller-Pays Wallet Deduction)
        app.MapPost("/api/ai/calls/{callId:guid}/end", async (Guid callId, EndAiCallDto dto, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);
            var session = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT * FROM call_session WHERE id=@callId", new { callId });
            if (session == null) return Results.NotFound("Call session not found");

            var durationSeconds = dto.DurationSeconds > 0 ? dto.DurationSeconds : 0;
            var endReason = string.IsNullOrWhiteSpace(dto.RecordingFile) ? "ai_completed" : $"recording:{dto.RecordingFile}";

            var llmProvider = string.IsNullOrWhiteSpace(dto.LlmProvider) ? "groq" : dto.LlmProvider;
            var llmModel = string.IsNullOrWhiteSpace(dto.LlmModel) ? "qwen/qwen3.8-27b" : dto.LlmModel;
            var latencyTelemetry = string.IsNullOrWhiteSpace(dto.LatencyTelemetry) ? "{}" : dto.LatencyTelemetry;

            bool isOutbound = session.is_outbound_ai ?? false;
            decimal ratePerMinute = (decimal)(session.rate_per_minute ?? 0m);
            decimal amountDeducted = 0m;

            // Caller-Pays Rule:
            // - If user called AI (!isOutbound): Deduct from caller's wallet at persona rate.
            // - If AI/Admin called user (isOutbound == true): User is NOT charged (amountDeducted = 0).
            if (!isOutbound && ratePerMinute > 0 && durationSeconds > 0 && session.caller_user_id != null)
            {
                var callerUserId = (Guid)session.caller_user_id;
                amountDeducted = Math.Round(((decimal)durationSeconds / 60m) * ratePerMinute, 2);
                if (amountDeducted > 0)
                {
                    await db.ExecuteAsync("UPDATE wallet_account SET balance = balance - @amountDeducted WHERE user_id = @callerUserId", new { amountDeducted, callerUserId });
                    await db.ExecuteAsync(@"
                        INSERT INTO wallet_transaction(user_id, txn_type, amount, reference_type, reference_id, note)
                        VALUES(@callerUserId, 'ai_call_charge', -@amountDeducted, 'call', @callId, @note)",
                        new { callerUserId, amountDeducted, callId, note = $"AI Voice Call charge ({durationSeconds}s @ ₹{ratePerMinute:F2}/min)" });
                }
            }

            await db.ExecuteAsync(@"
                UPDATE call_session 
                SET status='ended', 
                    ended_at=now(), 
                    end_reason=@endReason,
                    total_amount=@amountDeducted,
                    billable_seconds=@durationSeconds,
                    llm_provider=@llmProvider,
                    llm_model=@llmModel,
                    latency_telemetry=@latencyTelemetry::jsonb
                WHERE id=@callId",
                new { callId, endReason, amountDeducted, durationSeconds, llmProvider, llmModel, latencyTelemetry }
            );

            if (session.caller_user_id != null)
            {
                await db.ExecuteAsync(
                    "INSERT INTO call_event(call_session_id, event_type, actor_user_id) VALUES(@callId, @eventType, @callerId)",
                    new { callId, eventType = $"ai_duration:{durationSeconds}s,deducted:{amountDeducted}", callerId = (Guid)session.caller_user_id }
                );
            }

            return Results.Ok(new { success = true, callId, durationSeconds, amountDeducted, isOutbound });
        });

        // 4b. Rate AI Call Session & Save Takeaways
        app.MapPost("/api/ai/calls/{callId:guid}/rate", async (Guid callId, RateAiCallDto dto, ClaimsPrincipal? cp, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);
            var session = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT * FROM call_session WHERE id=@callId", new { callId });
            if (session == null) return Results.NotFound("Call session not found");

            var userId = session.caller_user_id != null ? (Guid)session.caller_user_id : (cp != null ? CurrentUser.Id(cp) : Guid.Empty);
            var rating = Math.Clamp(dto.Rating, 1, 5);
            var takeaways = dto.Takeaways ?? "";
            var feedback = dto.Feedback ?? "";
            var personaId = dto.PersonaId ?? "ai";

            await db.ExecuteAsync(@"
                INSERT INTO ai_call_rating(call_session_id, user_id, persona_id, rating, takeaways, feedback, created_at)
                VALUES(@callId, @userId, @personaId, @rating, @takeaways, @feedback, now())",
                new { callId, userId, personaId, rating, takeaways, feedback }
            );

            return Results.Ok(new { success = true, callId, rating });
        });

        // 4c. Get User's AI Call History & Past Conversations
        app.MapGet("/api/ai/calls/my-history", async (string? userId, ClaimsPrincipal? cp, IDbConnection db) =>
        {
            var uid = Guid.Empty;
            if (!string.IsNullOrWhiteSpace(userId))
            {
                var clean = userId.StartsWith("admin_") ? userId.Substring(6) : userId;
                Guid.TryParse(clean, out uid);
            }
            if (uid == Guid.Empty && cp != null)
            {
                try { uid = CurrentUser.Id(cp); } catch (Exception) {}
            }

            if (uid == Guid.Empty)
                return Results.Ok(Array.Empty<object>());

            await EnsureTablesAsync(db);
            var calls = await db.QueryAsync<dynamic>(@"
                SELECT 
                    c.id AS call_id,
                    c.status,
                    c.started_at,
                    c.ended_at,
                    c.end_reason,
                    c.llm_provider,
                    c.llm_model,
                    c.rate_per_minute,
                    c.total_amount,
                    c.is_outbound_ai,
                    c.room_name,
                    CASE 
                        WHEN c.billable_seconds > 0 THEN c.billable_seconds
                        WHEN c.ended_at IS NOT NULL AND c.started_at IS NOT NULL THEN GREATEST(0, ROUND(EXTRACT(EPOCH FROM (c.ended_at - c.started_at))))
                        WHEN c.ended_at IS NOT NULL AND c.created_at IS NOT NULL THEN GREATEST(0, ROUND(EXTRACT(EPOCH FROM (c.ended_at - c.created_at))))
                        WHEN c.status = 'connected' AND c.connected_at IS NOT NULL THEN GREATEST(0, ROUND(EXTRACT(EPOCH FROM (now() - c.connected_at))))
                        ELSE 0
                    END AS duration_seconds,
                    c.created_at,
                    COALESCE(
                        m.persona_id,
                        tr.persona_id,
                        CASE 
                            WHEN c.room_name LIKE 'ai_call_persona_role_%' THEN SUBSTRING(c.room_name FROM 'ai_call_(persona_role_[a-zA-Z0-9_]+)_[a-f0-9]+')
                            WHEN c.room_name LIKE 'ai_call_%' THEN SUBSTRING(c.room_name FROM 'ai_call_([a-zA-Z0-9_]+)_[a-f0-9]+')
                            WHEN c.room_name LIKE 'task_call_%' THEN SUBSTRING(c.room_name FROM 'task_call_([a-zA-Z0-9_]+)_[a-f0-9]+')
                            ELSE 'persona_role_companion'
                        END,
                        'persona_role_companion'
                    ) AS persona_id,
                    COALESCE(tr.task_title, apt.title, '') AS task_title,
                    COALESCE(tr.match_score, 0) AS match_score,
                    COALESCE(mem.memory_summary, tr.summary, '') AS memory_summary,
                    r.rating,
                    r.takeaways,
                    CASE 
                        WHEN c.end_reason LIKE 'recording:%' THEN REPLACE(c.end_reason, 'recording:', '')
                        ELSE CONCAT(c.id::text, '.wav')
                    END AS recording_file
                FROM call_session c
                LEFT JOIN (
                    SELECT DISTINCT ON (call_session_id) call_session_id, persona_id 
                    FROM ai_call_message 
                    WHERE call_session_id IS NOT NULL 
                    ORDER BY call_session_id, created_at DESC
                ) m ON m.call_session_id = c.id
                LEFT JOIN ai_persona_task_response tr ON tr.call_session_id = c.id
                LEFT JOIN ai_persona_task apt ON apt.id = tr.task_id
                LEFT JOIN ai_user_memory mem ON mem.user_id = c.caller_user_id AND mem.persona_id = m.persona_id
                LEFT JOIN ai_call_rating r ON r.call_session_id = c.id
                WHERE (c.caller_user_id = @uid OR c.host_user_id = @uid)
                  AND (
                    c.call_type IN ('ai', 'ai_call', 'task_call', 'outbound_ai')
                    OR c.is_outbound_ai = TRUE 
                    OR c.room_name LIKE 'ai_%' 
                    OR c.room_name LIKE 'task_%'
                    OR c.caller_user_id = c.host_user_id
                  )
                ORDER BY c.created_at DESC
                LIMIT 50",
                new { uid });

            return Results.Ok(calls);
        });

        // 7. Get Call Transcript for Admin
        app.MapGet("/api/admin/ai/calls/{callId:guid}/transcript", async (Guid callId, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);
            var messages = await db.QueryAsync<dynamic>(
                "SELECT id, role, content, created_at FROM ai_call_message WHERE call_session_id=@callId ORDER BY created_at ASC",
                new { callId });
            return Results.Ok(messages);
        });

        // 9. Admin AI Call History with Recordings, Ratings & Structured Data
        app.MapGet("/api/admin/ai/calls", async (IDbConnection db) =>
        {
            await EnsureTablesAsync(db);

            var sql = @"
                SELECT 
                    cs.id AS call_id,
                    cs.room_name,
                    cs.status,
                    cs.started_at,
                    cs.ended_at,
                    cs.end_reason,
                    COALESCE(ROUND(EXTRACT(EPOCH FROM (cs.ended_at - cs.started_at))), 0) AS duration_seconds,
                    u.phone AS caller_phone,
                    COALESCE(u.username, u.phone) AS caller_name,
                    r.rating,
                    r.takeaways,
                    r.feedback,
                    sd.data_type,
                    sd.structured_json::text AS structured_json_text,
                    sd.summary AS structured_summary,
                    COALESCE(cs.telephony_provider, 'livekit') AS telephony_provider
                FROM call_session cs
                JOIN app_user u ON u.id = cs.caller_user_id
                LEFT JOIN ai_call_rating r ON r.call_session_id = cs.id
                LEFT JOIN ai_call_structured_data sd ON sd.call_session_id = cs.id
                WHERE (cs.room_name LIKE 'ai_call_%' OR cs.room_name LIKE 'task_%' OR cs.call_type = 'ai' OR cs.is_outbound_ai = TRUE)
                ORDER BY cs.started_at DESC
                LIMIT 100";

            var rows = await db.QueryAsync<dynamic>(sql);
            var results = rows.Select(r =>
            {
                string endReason = r.end_reason ?? "";
                string recordingFile = "";
                if (endReason.StartsWith("recording:"))
                {
                    recordingFile = endReason.Substring("recording:".Length);
                }

                // Extract persona from room_name e.g. ai_call_persona_role_cab_booking_...
                var room = (string)r.room_name;
                var persona = "ai";
                if (room.StartsWith("ai_call_"))
                {
                    var afterPrefix = room.Substring("ai_call_".Length);
                    var lastUnderscore = afterPrefix.LastIndexOf('_');
                    persona = lastUnderscore > 0 ? afterPrefix.Substring(0, lastUnderscore) : afterPrefix;
                }
                else if (room.StartsWith("task_call_"))
                {
                    persona = "outbound_task";
                }

                return new
                {
                    id = r.call_id,
                    callId = r.call_id,
                    roomName = r.room_name,
                    callerName = r.caller_name,
                    callerPhone = r.caller_phone,
                    persona = persona,
                    personaId = persona,
                    status = r.status,
                    startedAt = r.started_at,
                    endedAt = r.ended_at,
                    durationSeconds = r.duration_seconds,
                    telephonyProvider = (string)(r.telephony_provider ?? "livekit"),
                    telephony_provider = (string)(r.telephony_provider ?? "livekit"),
                    recordingFile = recordingFile,
                    recordingUrl = string.IsNullOrEmpty(recordingFile) ? null : $"/api/ai/recordings/{recordingFile}",
                    rating = r.rating != null ? (int)r.rating : (int?)null,
                    takeaways = (string)(r.takeaways ?? ""),
                    feedback = (string)(r.feedback ?? ""),
                    dataType = (string)(r.data_type ?? ""),
                    structuredJson = (string)(r.structured_json_text ?? ""),
                    structuredSummary = (string)(r.structured_summary ?? "")
                };
            });

            return Results.Ok(results);
        });

        // 10. Get complete call inspection details: Audio + Transcript + Structured Data
        app.MapGet("/api/admin/ai/calls/{callId}/details", async (string callId, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);

            Guid sessionId = Guid.Empty;
            if (Guid.TryParse(callId, out var g)) sessionId = g;

            var sqlSession = @"
                SELECT 
                    cs.id AS call_id,
                    cs.room_name,
                    cs.status,
                    cs.started_at,
                    cs.ended_at,
                    cs.end_reason,
                    COALESCE(ROUND(EXTRACT(EPOCH FROM (cs.ended_at - cs.started_at))), 0) AS duration_seconds,
                    u.phone AS caller_phone,
                    COALESCE(u.username, u.phone) AS caller_name,
                    r.rating,
                    r.takeaways,
                    r.feedback
                FROM call_session cs
                JOIN app_user u ON u.id = cs.caller_user_id
                LEFT JOIN ai_call_rating r ON r.call_session_id = cs.id
                WHERE cs.id = @sessionId OR cs.room_name LIKE @likeRoom
                LIMIT 1";

            var sessionRow = await db.QueryFirstOrDefaultAsync<dynamic>(sqlSession, new { sessionId, likeRoom = $"%{callId}%" });
            if (sessionRow == null) return Results.NotFound(new { error = "Call session not found" });

            Guid realCallId = sessionRow.call_id;

            // Fetch structured data
            var structuredRow = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT data_type, structured_json::text AS json_text, summary
                FROM ai_call_structured_data
                WHERE call_session_id = @realCallId
                ORDER BY created_at DESC LIMIT 1",
                new { realCallId });

            // Fetch turn-by-turn dialogue transcript
            var messages = await db.QueryAsync<dynamic>(@"
                SELECT role, content, created_at
                FROM ai_call_message
                WHERE call_session_id = @realCallId
                ORDER BY created_at ASC",
                new { realCallId });

            string endReason = sessionRow.end_reason ?? "";
            string recordingFile = endReason.StartsWith("recording:") ? endReason.Substring("recording:".Length) : "";

            var result = new
            {
                callId = realCallId,
                roomName = (string)sessionRow.room_name,
                callerName = (string)sessionRow.caller_name,
                callerPhone = (string)sessionRow.caller_phone,
                status = (string)sessionRow.status,
                startedAt = sessionRow.started_at,
                endedAt = sessionRow.ended_at,
                durationSeconds = sessionRow.duration_seconds,
                recordingFile = recordingFile,
                recordingUrl = string.IsNullOrEmpty(recordingFile) ? null : $"/api/ai/recordings/{recordingFile}",
                rating = sessionRow.rating != null ? (int)sessionRow.rating : (int?)null,
                takeaways = (string)(sessionRow.takeaways ?? ""),
                feedback = (string)(sessionRow.feedback ?? ""),
                structuredData = structuredRow != null ? new {
                    dataType = (string)structuredRow.data_type,
                    json = (string)structuredRow.json_text,
                    summary = (string)structuredRow.summary
                } : null,
                transcript = messages.Select(m => new {
                    role = (string)m.role,
                    content = (string)m.content,
                    createdAt = m.created_at
                })
            };

            return Results.Ok(result);
        });

        // 10b. Get raw transcript messages
        app.MapGet("/api/admin/ai/calls/{callId}/transcript", async (string callId, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);
            Guid sessionId = Guid.Empty;
            if (Guid.TryParse(callId, out var g)) sessionId = g;

            var realCallId = sessionId != Guid.Empty ? sessionId : (await db.ExecuteScalarAsync<Guid?>("SELECT id FROM call_session WHERE room_name LIKE @likeRoom OR id::text=@callId LIMIT 1", new { callId, likeRoom = $"%{callId}%" })) ?? Guid.Empty;

            var messages = await db.QueryAsync<dynamic>(@"
                SELECT role, content, created_at
                FROM ai_call_message
                WHERE call_session_id = @realCallId
                ORDER BY created_at ASC",
                new { realCallId });

            return Results.Ok(messages);
        });

        // 12. Stream audio recording file
        app.MapGet("/api/ai/recordings/{filename}", (string filename) =>
        {
            var safeFilename = Path.GetFileName(filename);
            var possiblePaths = new[]
            {
                Path.Combine(Directory.GetCurrentDirectory(), "..", "ai-agent", "recordings", safeFilename),
                Path.Combine(Directory.GetCurrentDirectory(), "recordings", safeFilename)
            };

            foreach (var path in possiblePaths)
            {
                if (File.Exists(path))
                {
                    var ext = Path.GetExtension(path).ToLower();
                    var contentType = ext == ".wav" ? "audio/wav" : (ext == ".mp3" ? "audio/mpeg" : "application/octet-stream");
                    return Results.File(path, contentType, enableRangeProcessing: true);
                }
            }

            return Results.NotFound(new { error = "Recording file not found" });
        });
        app.MapPost("/api/ai/text-chat", async (AiTextChatDto dto, ClaimsPrincipal cp, HttpContext httpContext, IDbConnection db) =>
        {
            await EnsureTablesAsync(db);
            if (string.IsNullOrWhiteSpace(dto.Message))
            {
                return Results.BadRequest("Message cannot be empty");
            }

            Guid userId = dto.UserId ?? Guid.Empty;
            if (userId == Guid.Empty)
            {
                var sub = cp.FindFirst(ClaimTypes.NameIdentifier)?.Value;
                if (!Guid.TryParse(sub, out userId))
                {
                    userId = await db.ExecuteScalarAsync<Guid>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");
                }
            }

            string personaId = dto.PersonaId ?? "persona_role_companion";
            var reqAppType = (httpContext.Request.Headers["X-App-Type"].FirstOrDefault() ?? "").Trim().ToLowerInvariant();
            if (reqAppType is "puruva_kids" or "kids" || personaId == "persona_role_kids_game")
            {
                personaId = "persona_role_kids_learning";
            }
            string appType = (reqAppType is "puruva_kids" or "kids" || personaId.Contains("kids", StringComparison.OrdinalIgnoreCase))
                ? "puruva_kids"
                : "calling_adult";

            // Fetch recent turns & long-term memory BEFORE inserting current message
            var recentTurns = (await db.QueryAsync<dynamic>(@"
                SELECT role, content
                FROM ai_call_message
                WHERE user_id = @userId AND persona_id = @personaId
                ORDER BY created_at DESC
                LIMIT 8",
                new { userId, personaId }))
                .Reverse()
                .Select(t => new { role = (string)t.role, content = (string)t.content })
                .ToList();

            var memorySummary = await db.ExecuteScalarAsync<string?>(@"
                SELECT memory_summary
                FROM ai_user_memory
                WHERE user_id = @userId AND persona_id = @personaId
                ORDER BY updated_at DESC
                LIMIT 1",
                new { userId, personaId }) ?? "";

            await db.ExecuteAsync(@"
                INSERT INTO ai_call_message(user_id, persona_id, role, content, source, msg_type, created_at)
                VALUES(@userId, @personaId, 'user', @Message, 'chat', 'text', now())",
                new { userId, personaId, dto.Message });

            var persona = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT name, subtitle, category, system_prompt FROM ai_persona_config WHERE id = @personaId",
                new { personaId });

            string personaName = persona?.name ?? (appType == "puruva_kids" ? "Puruva AI Kids Companion" : "Pruva AI");
            string reply = "";
            string mode = "talk";
            object? mcpAction = null;
            int inputTokens = 0;
            int outputTokens = 0;
            double? temperature = null;
            int? accuracy = null;
            string? toolName = null;
            string? requestPayload = null;
            string? responsePayload = null;
            string? agentTask = null;
            string? toolArgs = null;
            string? toolResult = null;
            string? toolReason = null;
            bool ragUsed = false;
            string? embeddingInfo = null;
            bool cacheHit = false;
            string? toolsOffered = null;
            string? toolsCalled = null;
            int memoryHits = 0;
            int ctxTokens = 0;

            var resolvedTextChatLang = await db.ExecuteScalarAsync<string?>(
                "SELECT COALESCE(NULLIF(p.preferred_language, ''), NULLIF(u.language, ''), 'hinglish') FROM app_user u LEFT JOIN kids_learning_progress p ON p.user_id = u.id WHERE u.id = @userId",
                new { userId }) ?? "hinglish";

            // Route to Python AI Brain (LangGraph + FastMCP + RAG + Groq LLM)
            var aiBrainUrl = (Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL") ?? "http://localhost:8090").TrimEnd('/');
            try
            {
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };
                var payload = new
                {
                    message = dto.Message,
                    persona_id = personaId,
                    user_id = userId.ToString(),
                    app_type = appType,
                    language = resolvedTextChatLang,
                    history = recentTurns,
                    memory_summary = memorySummary
                };
                var aiResp = await http.PostAsJsonAsync($"{aiBrainUrl}/chat", payload);
                if (aiResp.IsSuccessStatusCode)
                {
                    var json = await aiResp.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>();
                    if (json.TryGetProperty("reply", out var replyEl))
                        reply = replyEl.GetString() ?? "";
                    if (json.TryGetProperty("mode", out var modeEl))
                        mode = modeEl.GetString() ?? "talk";
                    if (json.TryGetProperty("mcp_action", out var mcpEl) && mcpEl.ValueKind != System.Text.Json.JsonValueKind.Null)
                        mcpAction = mcpEl;
                    if (json.TryGetProperty("telemetry", out var tel) && tel.ValueKind == System.Text.Json.JsonValueKind.Object)
                    {
                        if (tel.TryGetProperty("input_tokens", out var p) && p.TryGetInt32(out var iv)) inputTokens = iv;
                        if (tel.TryGetProperty("output_tokens", out var p2) && p2.TryGetInt32(out var ov)) outputTokens = ov;
                        if (tel.TryGetProperty("temperature", out var p3) && p3.ValueKind == System.Text.Json.JsonValueKind.Number && p3.TryGetDouble(out var tv)) temperature = tv;
                        if (tel.TryGetProperty("accuracy", out var p4) && p4.ValueKind == System.Text.Json.JsonValueKind.Number && p4.TryGetInt32(out var av)) accuracy = av;
                        if (tel.TryGetProperty("tool_name", out var p5) && p5.ValueKind == System.Text.Json.JsonValueKind.String) toolName = p5.GetString();
                        if (tel.TryGetProperty("request_payload", out var p6) && p6.ValueKind == System.Text.Json.JsonValueKind.String) requestPayload = p6.GetString();
                        if (tel.TryGetProperty("response_payload", out var p7) && p7.ValueKind == System.Text.Json.JsonValueKind.String) responsePayload = p7.GetString();
                        if (tel.TryGetProperty("agent_task", out var p8) && p8.ValueKind == System.Text.Json.JsonValueKind.String) agentTask = p8.GetString();
                        if (tel.TryGetProperty("tool_args", out var p9) && p9.ValueKind == System.Text.Json.JsonValueKind.String) toolArgs = p9.GetString();
                        if (tel.TryGetProperty("tool_result", out var p10) && p10.ValueKind == System.Text.Json.JsonValueKind.String) toolResult = p10.GetString();
                        if (tel.TryGetProperty("tool_reason", out var p11) && p11.ValueKind == System.Text.Json.JsonValueKind.String) toolReason = p11.GetString();
                        if (tel.TryGetProperty("rag_used", out var p12) && p12.ValueKind is System.Text.Json.JsonValueKind.True or System.Text.Json.JsonValueKind.False) ragUsed = p12.GetBoolean();
                        if (tel.TryGetProperty("embedding_info", out var p13) && p13.ValueKind == System.Text.Json.JsonValueKind.String) embeddingInfo = p13.GetString();
                        if (tel.TryGetProperty("cache_hit", out var p14) && p14.ValueKind is System.Text.Json.JsonValueKind.True or System.Text.Json.JsonValueKind.False) cacheHit = p14.GetBoolean();
                        if (tel.TryGetProperty("tools_offered", out var p15) && p15.ValueKind == System.Text.Json.JsonValueKind.String) toolsOffered = p15.GetString();
                        if (tel.TryGetProperty("tools_called", out var p16) && p16.ValueKind == System.Text.Json.JsonValueKind.String) toolsCalled = p16.GetString();
                        if (tel.TryGetProperty("memory_hits", out var p17) && p17.TryGetInt32(out var mv)) memoryHits = mv;
                        if (tel.TryGetProperty("ctx_tokens", out var p18) && p18.TryGetInt32(out var cv)) ctxTokens = cv;
                    }
                }
            }
            catch
            {
                // Graceful fallback if Python AI Brain service is offline
            }

            if (string.IsNullOrWhiteSpace(reply))
            {
                reply = appType == "puruva_kids"
                    ? $"Yaaay! Main {personaName} hoon! Chalo Zoo ghoomein ya ek mazedaar quiz khelein?"
                    : $"Hey! Main {personaName} bol rahi hoon. Abhi thoda network slow hai, par hum voice call par bhi baat kar sakte hain!";
                agentTask = "text_chat_fallback";
                toolName = "none";
                toolReason = "AI Brain service unavailable — served deterministic fallback reply (0 LLM tokens).";
                inputTokens = 0;
                outputTokens = 0;
            }

            await db.ExecuteAsync(@"
                INSERT INTO ai_call_message(
                    user_id, persona_id, role, content, source, msg_type,
                    input_tokens, output_tokens, temperature, accuracy, tool_name,
                    request_payload, response_payload, agent_task, tool_args,
                    tool_result, tool_reason, rag_used, embedding_info,
                    cache_hit, tools_offered, tools_called, memory_hits, ctx_tokens,
                    created_at)
                VALUES(
                    @userId, @personaId, 'assistant', @reply, 'chat', 'text',
                    @inputTokens, @outputTokens, @temperature, @accuracy, @toolName,
                    @requestPayload, @responsePayload, @agentTask, @toolArgs,
                    @toolResult, @ToolReason, @ragUsed, @embeddingInfo,
                    @cacheHit, @toolsOffered, @toolsCalled, @memoryHits, @ctxTokens,
                    now())",
                new
                {
                    userId,
                    personaId,
                    reply,
                    inputTokens,
                    outputTokens,
                    temperature,
                    accuracy,
                    toolName,
                    requestPayload,
                    responsePayload,
                    agentTask,
                    toolArgs,
                    toolResult,
                    ToolReason = toolReason,
                    ragUsed,
                    embeddingInfo,
                    cacheHit,
                    toolsOffered,
                    toolsCalled,
                    memoryHits,
                    ctxTokens
                });

            return Results.Ok(new
            {
                success = true,
                persona_id = personaId,
                persona_name = personaName,
                app_type = appType,
                mode,
                mcp_action = mcpAction,
                reply,
                timestamp = DateTime.UtcNow
            });
        });

        app.MapPost("/api/ai/adventure-turn", async (System.Text.Json.JsonElement body, ClaimsPrincipal cp) =>
        {
            var aiBrainUrl = (Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL") ?? "http://localhost:8090").TrimEnd('/');
            try
            {
                var dict = System.Text.Json.JsonSerializer.Deserialize<Dictionary<string, object?>>(body.GetRawText())
                           ?? new Dictionary<string, object?>();
                if (!dict.ContainsKey("user_id") || string.IsNullOrWhiteSpace(dict["user_id"]?.ToString()))
                {
                    var sub = cp.FindFirst(ClaimTypes.NameIdentifier)?.Value;
                    if (!string.IsNullOrWhiteSpace(sub)) dict["user_id"] = sub;
                }
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };
                var resp = await http.PostAsJsonAsync($"{aiBrainUrl}/adventure/turn", dict);
                var raw = await resp.Content.ReadAsStringAsync();
                return Results.Content(raw, "application/json", statusCode: (int)resp.StatusCode);
            }
            catch (Exception ex)
            {
                return Results.Json(new { success = false, error = ex.Message }, statusCode: 502);
            }
        });

    }
}


using System.Data;
using System.Security.Claims;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.SignalR;
using PruvaVoice.Api.Hubs;
using PruvaVoice.Api.Models;
using PruvaVoice.Api.Services;

namespace PruvaVoice.Api.Endpoints.AiCalls;

public static class AiPersonasAndCampaignsEndpoints
{
    public static void MapAiPersonasAndCampaignsEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        admin.MapGet("/api/admin/ai/settings", async (IDbConnection db) =>
        {
            var mode = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_visibility_mode'") ?? "all";
            var whitelist = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_whitelist_users'") ?? "";
            var blacklist = await db.ExecuteScalarAsync<string?>("SELECT value FROM app_setting WHERE key='ai_blacklist_users'") ?? "";
            return Results.Ok(new { mode, whitelist, blacklist });
        });

        admin.MapPost("/api/admin/ai/settings", async (AiSettingsDto dto, IDbConnection db) =>
        {
            await db.ExecuteAsync("INSERT INTO app_setting(key, value, updated_at) VALUES('ai_visibility_mode', @Mode, now()) ON CONFLICT(key) DO UPDATE SET value=@Mode, updated_at=now()", new { dto.Mode });
            await db.ExecuteAsync("INSERT INTO app_setting(key, value, updated_at) VALUES('ai_whitelist_users', @Whitelist, now()) ON CONFLICT(key) DO UPDATE SET value=@Whitelist, updated_at=now()", new { Whitelist = dto.Whitelist ?? "" });
            await db.ExecuteAsync("INSERT INTO app_setting(key, value, updated_at) VALUES('ai_blacklist_users', @Blacklist, now()) ON CONFLICT(key) DO UPDATE SET value=@Blacklist, updated_at=now()", new { Blacklist = dto.Blacklist ?? "" });
            return Results.Ok(new { message = "AI settings updated successfully" });
        });

        admin.MapGet("/api/admin/ai/personas", async (IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var personas = await db.QueryAsync<dynamic>(@"
                SELECT id, name, subtitle, category, rate_per_minute, system_prompt, greeting_text, tts_engine, tts_voice, temperature,
                       custom_questions::text AS custom_questions_json, is_active, created_at, updated_at
                FROM ai_persona_config
                ORDER BY created_at ASC");
            return Results.Ok(personas);
        });

        admin.MapPut("/api/admin/ai/personas/{personaId}", async (string personaId, UpdateAiPersonaDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var questionsJson = string.IsNullOrWhiteSpace(dto.CustomQuestionsJson) ? "[]" : dto.CustomQuestionsJson;
            var rows = await db.ExecuteAsync(@"
                UPDATE ai_persona_config
                SET name = COALESCE(@Name, name),
                    subtitle = COALESCE(@Subtitle, subtitle),
                    category = COALESCE(@Category, category),
                    rate_per_minute = COALESCE(@RatePerMinute, rate_per_minute),
                    system_prompt = COALESCE(@SystemPrompt, system_prompt),
                    greeting_text = COALESCE(@GreetingText, greeting_text),
                    tts_engine = COALESCE(@TtsEngine, tts_engine),
                    tts_voice = COALESCE(@TtsVoice, tts_voice),
                    custom_questions = @questionsJson::jsonb,
                    is_active = COALESCE(@IsActive, is_active),
                    updated_at = now()
                WHERE id = @personaId",
                new
                {
                    personaId, dto.Name, dto.Subtitle, dto.Category, dto.RatePerMinute,
                    dto.SystemPrompt, dto.GreetingText, dto.TtsEngine, dto.TtsVoice,
                    questionsJson, dto.IsActive
                });
            return Results.Ok(new { success = rows > 0, personaId });
        });

        admin.MapPost("/api/admin/ai/personas", async (CreateAiPersonaDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var cleanId = dto.Id.StartsWith("persona_role_") ? dto.Id : $"persona_role_{dto.Id}";
            var questionsJson = string.IsNullOrWhiteSpace(dto.CustomQuestionsJson) ? "[]" : dto.CustomQuestionsJson;
            await db.ExecuteAsync(@"
                INSERT INTO ai_persona_config (id, name, subtitle, category, rate_per_minute, system_prompt, greeting_text, tts_engine, tts_voice, custom_questions, is_active)
                VALUES (@cleanId, @Name, @Subtitle, @Category, @RatePerMinute, @SystemPrompt, @GreetingText, @TtsEngine, @TtsVoice, @questionsJson::jsonb, @IsActive)
                ON CONFLICT (id) DO UPDATE
                SET name = EXCLUDED.name,
                    subtitle = EXCLUDED.subtitle,
                    category = EXCLUDED.category,
                    rate_per_minute = EXCLUDED.rate_per_minute,
                    system_prompt = EXCLUDED.system_prompt,
                    greeting_text = EXCLUDED.greeting_text,
                    tts_engine = EXCLUDED.tts_engine,
                    tts_voice = EXCLUDED.tts_voice,
                    custom_questions = EXCLUDED.custom_questions,
                    is_active = EXCLUDED.is_active,
                    updated_at = now()",
                new
                {
                    cleanId, dto.Name, dto.Subtitle, dto.Category,
                    RatePerMinute = dto.RatePerMinute > 0 ? dto.RatePerMinute : 3.00m,
                    SystemPrompt = dto.SystemPrompt ?? "",
                    GreetingText = dto.GreetingText ?? "",
                    TtsEngine = dto.TtsEngine ?? "edge",
                    TtsVoice = dto.TtsVoice ?? "hi-IN-SwaraNeural",
                    questionsJson,
                    IsActive = dto.IsActive ?? true
                });
            return Results.Ok(new { success = true, id = cleanId });
        });

        app.MapGet("/api/ai/personas/{personaId}/config", async (string personaId, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var cleanPersonaId = personaId.StartsWith("persona_role_") ? personaId : $"persona_role_{personaId}";
            var persona = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT id, name, subtitle, category, rate_per_minute, system_prompt, greeting_text, tts_engine, tts_voice,
                       custom_questions::text AS custom_questions_json
                FROM ai_persona_config
                WHERE id = @cleanPersonaId",
                new { cleanPersonaId });

            if (persona == null)
                return Results.NotFound(new { error = "Persona not found", personaId });

            return Results.Ok(new
            {
                id = (string)persona.id,
                name = (string)persona.name,
                subtitle = (string)persona.subtitle,
                category = (string)persona.category,
                ratePerMinute = (decimal)persona.rate_per_minute,
                systemPrompt = (string)persona.system_prompt,
                greetingText = (string)persona.greeting_text,
                ttsEngine = (string)persona.tts_engine,
                ttsVoice = (string)persona.tts_voice,
                customQuestions = (string)persona.custom_questions_json
            });
        });

        admin.MapPost("/api/admin/ai/trigger-call", async (TriggerAiCallDto dto, IDbConnection db, LiveKitTokenService livekit, CallNotifier notifier, IHubContext<CallHub> hubContext, HttpContext httpContext) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            if (string.IsNullOrWhiteSpace(dto.TargetPhoneOrUsername))
                return Results.BadRequest(new { error = "Target phone or username is required" });

            var cleanTarget = dto.TargetPhoneOrUsername.Trim();
            var targetUser = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT id, phone, username FROM app_user WHERE phone=@cleanTarget OR username=@cleanTarget OR id::text=@cleanTarget LIMIT 1",
                new { cleanTarget });

            Guid targetUserId;
            string targetPhone = cleanTarget;
            string targetName = cleanTarget;

            if (targetUser != null)
            {
                targetUserId = (Guid)targetUser.id;
                targetPhone = (string)(targetUser.phone ?? cleanTarget);
                targetName = (string)(targetUser.username ?? targetPhone);
            }
            else
            {
                targetUserId = await db.ExecuteScalarAsync<Guid>(
                    "INSERT INTO app_user(username, phone, role, status) VALUES(@cleanTarget, @cleanTarget, 'user', 'active') RETURNING id",
                    new { cleanTarget });
            }

            var cleanPersonaId = (dto.PersonaId ?? "persona_role_software_sales").StartsWith("persona_role_")
                ? dto.PersonaId!
                : $"persona_role_{dto.PersonaId}";

            var persona = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT name, rate_per_minute, greeting_text, tts_engine, tts_voice FROM ai_persona_config WHERE id=@cleanPersonaId",
                new { cleanPersonaId });

            decimal personaRate = persona != null ? (decimal)persona.rate_per_minute : 3.00m;
            string personaName = persona != null ? (string)persona.name : "AI Voice Assistant";

            var adminId = await db.ExecuteScalarAsync<Guid?>("SELECT id FROM app_user WHERE role='admin' ORDER BY created_at ASC LIMIT 1")
                ?? await db.ExecuteScalarAsync<Guid>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");

            var roomName = $"ai_call_{cleanPersonaId}_{Guid.NewGuid():N}";

            var callId = await db.ExecuteScalarAsync<Guid>(@"
                INSERT INTO call_session(caller_user_id, host_user_id, room_name, status, rate_per_minute, is_outbound_ai, started_at)
                VALUES(@adminId, @targetUserId, @roomName, 'ringing', @personaRate, TRUE, now()) RETURNING id",
                new { adminId, targetUserId, roomName, personaRate });

            var (apiKey, apiSecret, rawLiveKitUrl) = await AiCallsSchemaAndHelpers.GetLiveKitConfigAsync(db);
            var liveKitUrl = AiCallsSchemaAndHelpers.ResolvePublicLiveKitUrl(rawLiveKitUrl, httpContext.Request.Host.Host);

            var metadataJson = JsonSerializer.Serialize(new
            {
                call_id = callId.ToString(),
                caller_id = targetUserId.ToString(),
                target_user_id = targetUserId.ToString(),
                persona_id = cleanPersonaId,
                rate_per_minute = personaRate,
                is_outbound = true,
                campaign_id = dto.CampaignId,
                lead_id = dto.LeadId,
                created_at = DateTimeOffset.UtcNow.ToUnixTimeSeconds()
            });

            var userToken = livekit.CreateToken(apiKey, apiSecret, roomName, targetUserId.ToString(), metadataJson);
            var fcmToken = await db.ExecuteScalarAsync<string?>("SELECT fcm_token FROM user_device WHERE user_id=@targetUserId ORDER BY last_seen_at DESC LIMIT 1", new { targetUserId });
            await notifier.NotifyIncomingCallAsync(db, targetUserId, callId, personaName, fcmToken);
            await db.ExecuteAsync("INSERT INTO call_event(call_session_id, event_type, actor_user_id) VALUES(@callId, 'admin_outbound_ai_dialed', @adminId)", new { callId, adminId });

            return Results.Ok(new
            {
                success = true, callId, roomName, targetUserId, targetName, targetPhone,
                personaName, liveKitUrl, userToken, isOutbound = true,
                message = $"Outbound AI call initiated to {targetName} ({targetPhone}) using persona {personaName}."
            });
        });

        admin.MapPost("/api/admin/ai/campaigns", async (CreateAiCampaignDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            if (string.IsNullOrWhiteSpace(dto.Title))
                return Results.BadRequest(new { error = "Campaign title is required" });

            var questionsJson = string.IsNullOrWhiteSpace(dto.CustomQuestionsJson) ? "[]" : dto.CustomQuestionsJson;
            var telephonyProvider = string.IsNullOrWhiteSpace(dto.TelephonyProvider) ? "livekit" : dto.TelephonyProvider.Trim().ToLower();
            var campaignId = await db.ExecuteScalarAsync<Guid>(@"
                INSERT INTO ai_campaign (title, persona_id, campaign_type, custom_prompt, custom_questions, telephony_provider, status, created_at)
                VALUES (@Title, @PersonaId, @CampaignType, @CustomPrompt, @questionsJson::jsonb, @telephonyProvider, 'active', now()) RETURNING id",
                new
                {
                    dto.Title,
                    PersonaId = dto.PersonaId ?? "persona_role_software_sales",
                    CampaignType = dto.CampaignType ?? "general",
                    CustomPrompt = dto.CustomPrompt ?? "",
                    questionsJson,
                    telephonyProvider
                });

            int addedCount = 0;
            if (dto.PhoneNumbers != null && dto.PhoneNumbers.Count > 0)
            {
                foreach (var rawPhone in dto.PhoneNumbers)
                {
                    var phone = rawPhone.Trim();
                    if (!string.IsNullOrWhiteSpace(phone))
                    {
                        await db.ExecuteAsync(@"
                            INSERT INTO ai_campaign_lead (campaign_id, phone_number, recipient_name, status, created_at)
                            VALUES (@campaignId, @phone, @phone, 'pending', now())",
                            new { campaignId, phone });
                        addedCount++;
                    }
                }
            }

            return Results.Ok(new { success = true, campaignId, addedLeads = addedCount });
        });

        admin.MapGet("/api/admin/ai/campaigns", async (IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var campaigns = await db.QueryAsync<dynamic>(@"
                SELECT
                    c.id, c.title, c.persona_id, c.campaign_type, c.custom_prompt,
                    c.custom_questions::text AS custom_questions_json,
                    COALESCE(c.telephony_provider, 'livekit') AS telephony_provider,
                    c.status, c.created_at, p.name AS persona_name, p.rate_per_minute,
                    COUNT(l.id) AS total_leads,
                    COUNT(CASE WHEN l.status = 'completed' THEN 1 END) AS completed_leads,
                    COUNT(CASE WHEN l.status = 'answered' THEN 1 END) AS answered_leads,
                    COUNT(CASE WHEN l.status = 'dialing' THEN 1 END) AS dialing_leads
                FROM ai_campaign c
                LEFT JOIN ai_persona_config p ON p.id = c.persona_id
                LEFT JOIN ai_campaign_lead l ON l.campaign_id = c.id
                GROUP BY c.id, c.title, c.persona_id, c.campaign_type, c.custom_prompt, c.custom_questions, c.telephony_provider, c.status, c.created_at, p.name, p.rate_per_minute
                ORDER BY c.created_at DESC");
            return Results.Ok(campaigns);
        });

        admin.MapGet("/api/admin/ai/campaigns/{campaignId:guid}/leads", async (Guid campaignId, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var leads = await db.QueryAsync<dynamic>(@"
                SELECT id, campaign_id, phone_number, recipient_name, status,
                       call_session_id, duration_seconds,
                       extracted_responses::text AS extracted_responses_json,
                       call_summary, created_at
                FROM ai_campaign_lead
                WHERE campaign_id = @campaignId
                ORDER BY created_at ASC",
                new { campaignId });
            return Results.Ok(leads);
        });

        admin.MapPost("/api/admin/ai/campaigns/{campaignId:guid}/dial-lead/{leadId:guid}", async (Guid campaignId, Guid leadId, IDbConnection db, LiveKitTokenService livekit, CallNotifier notifier, IHubContext<CallHub> hubContext, HttpContext httpContext) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            var lead = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT phone_number, recipient_name, status FROM ai_campaign_lead WHERE id=@leadId AND campaign_id=@campaignId",
                new { leadId, campaignId });
            if (lead == null) return Results.NotFound("Lead not found");

            var campaign = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT persona_id, custom_questions::text as questions_json FROM ai_campaign WHERE id=@campaignId",
                new { campaignId });

            var personaId = campaign != null ? (string)campaign.persona_id : "persona_role_software_sales";
            await db.ExecuteAsync("UPDATE ai_campaign_lead SET status='dialing' WHERE id=@leadId", new { leadId });

            var cleanTarget = ((string)lead.phone_number).Trim();
            var targetUser = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT id, phone, username FROM app_user WHERE phone=@cleanTarget OR username=@cleanTarget OR id::text=@cleanTarget LIMIT 1",
                new { cleanTarget });

            Guid targetUserId = targetUser != null
                ? (Guid)targetUser.id
                : await db.ExecuteScalarAsync<Guid>("INSERT INTO app_user(username, phone, role, status) VALUES(@cleanTarget, @cleanTarget, 'user', 'active') RETURNING id", new { cleanTarget });

            var persona = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT name, rate_per_minute FROM ai_persona_config WHERE id=@personaId",
                new { personaId });

            decimal personaRate = persona != null ? (decimal)persona.rate_per_minute : 3.00m;
            string personaName = persona != null ? (string)persona.name : "AI Voice Assistant";

            var adminId = await db.ExecuteScalarAsync<Guid?>("SELECT id FROM app_user WHERE role='admin' ORDER BY created_at ASC LIMIT 1")
                ?? await db.ExecuteScalarAsync<Guid>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");

            var roomName = $"ai_call_{personaId}_{Guid.NewGuid():N}";
            var callId = await db.ExecuteScalarAsync<Guid>(@"
                INSERT INTO call_session(caller_user_id, host_user_id, room_name, status, rate_per_minute, is_outbound_ai, started_at)
                VALUES(@adminId, @targetUserId, @roomName, 'ringing', @personaRate, TRUE, now()) RETURNING id",
                new { adminId, targetUserId, roomName, personaRate });

            await db.ExecuteAsync("UPDATE ai_campaign_lead SET call_session_id=@callId WHERE id=@leadId", new { callId, leadId });

            var (apiKey, apiSecret, rawLiveKitUrl) = await AiCallsSchemaAndHelpers.GetLiveKitConfigAsync(db);
            _ = AiCallsSchemaAndHelpers.ResolvePublicLiveKitUrl(rawLiveKitUrl, httpContext.Request.Host.Host);

            var metadataJson = JsonSerializer.Serialize(new
            {
                call_id = callId.ToString(),
                caller_id = targetUserId.ToString(),
                target_user_id = targetUserId.ToString(),
                persona_id = personaId,
                rate_per_minute = personaRate,
                is_outbound = true,
                campaign_id = campaignId.ToString(),
                lead_id = leadId.ToString(),
                created_at = DateTimeOffset.UtcNow.ToUnixTimeSeconds()
            });

            _ = livekit.CreateToken(apiKey, apiSecret, roomName, targetUserId.ToString(), metadataJson);
            var fcmToken = await db.ExecuteScalarAsync<string?>("SELECT fcm_token FROM user_device WHERE user_id=@targetUserId ORDER BY last_seen_at DESC LIMIT 1", new { targetUserId });
            await notifier.NotifyIncomingCallAsync(db, targetUserId, callId, personaName, fcmToken);

            return Results.Ok(new
            {
                success = true, callId, leadId, phone = cleanTarget, status = "dialing",
                message = $"Calling lead {cleanTarget} for campaign."
            });
        });

        app.MapGet("/api/referral/my-info", async (string? userId, ClaimsPrincipal cp, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            Guid uid;
            if (!string.IsNullOrEmpty(userId) && Guid.TryParse(userId, out var parsedUid))
                uid = parsedUid;
            else
            {
                var sub = cp.FindFirst(ClaimTypes.NameIdentifier)?.Value;
                if (!Guid.TryParse(sub, out uid))
                    uid = await db.ExecuteScalarAsync<Guid>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");
            }

            var user = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT id, username, phone, referral_code FROM app_user WHERE id = @uid", new { uid });
            if (user == null) return Results.NotFound("User not found");

            string refCode = (string)user.referral_code ?? "";
            if (string.IsNullOrEmpty(refCode))
            {
                refCode = "REF" + Guid.NewGuid().ToString("N")[..6].ToUpperInvariant();
                await db.ExecuteAsync("UPDATE app_user SET referral_code = @refCode WHERE id = @uid", new { refCode, uid });
            }

            var rewardVal = await db.QueryFirstOrDefaultAsync<string>("SELECT value FROM app_setting WHERE key='referral_bonus_amount'");
            decimal rewardAmount = !string.IsNullOrEmpty(rewardVal) && decimal.TryParse(rewardVal, out var parsedReward) ? parsedReward : 10m;

            int totalInvited = await db.ExecuteScalarAsync<int>("SELECT COUNT(1) FROM app_user_referral WHERE referrer_user_id = @uid", new { uid });
            decimal totalEarned = await db.ExecuteScalarAsync<decimal?>("SELECT COALESCE(SUM(reward_amount), 0) FROM app_user_referral WHERE referrer_user_id = @uid", new { uid }) ?? 0m;

            var recentReferrals = await db.QueryAsync(@"
                SELECT r.id, r.reward_amount, r.reward_status, r.created_at, u.username, u.phone
                FROM app_user_referral r
                JOIN app_user u ON u.id = r.referred_user_id
                WHERE r.referrer_user_id = @uid
                ORDER BY r.created_at DESC
                LIMIT 20", new { uid });

            string shareLink = $"https://pruva.app/join?ref={refCode}";
            string shareMessage = $"Hey! Join Pruva Voice App using my referral code {refCode} to get instant bonus wallet balance! Download now: {shareLink}";

            return Results.Ok(new
            {
                userId = uid, referral_code = refCode, share_link = shareLink, share_message = shareMessage,
                reward_per_referral = rewardAmount, total_invited = totalInvited, total_earned = totalEarned,
                recent_referrals = recentReferrals
            });
        });

        app.MapPost("/api/referral/apply", async (ApplyReferralDto dto, ClaimsPrincipal cp, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var sub = cp.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (!Guid.TryParse(sub, out var uid))
                uid = await db.ExecuteScalarAsync<Guid>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");

            if (string.IsNullOrWhiteSpace(dto.ReferralCode)) return Results.BadRequest("Referral code is required");
            string cleanCode = dto.ReferralCode.Trim().ToUpperInvariant();

            var currentUser = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT id, referred_by_user_id, referral_code FROM app_user WHERE id = @uid", new { uid });
            if (currentUser == null) return Results.NotFound("User not found");
            if (currentUser.referred_by_user_id != null) return Results.BadRequest("You have already applied a referral code.");
            if (string.Equals((string)currentUser.referral_code, cleanCode, StringComparison.OrdinalIgnoreCase))
                return Results.BadRequest("You cannot use your own referral code.");

            var referrer = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT id, username FROM app_user WHERE UPPER(referral_code) = @cleanCode", new { cleanCode });
            if (referrer == null) return Results.BadRequest("Invalid referral code. Please check and try again.");

            Guid referrerId = (Guid)referrer.id;
            var rewardVal = await db.QueryFirstOrDefaultAsync<string>("SELECT value FROM app_setting WHERE key='referral_bonus_amount'");
            decimal referralReward = !string.IsNullOrEmpty(rewardVal) && decimal.TryParse(rewardVal, out var pr) ? pr : 10m;
            var refereeBonusVal = await db.QueryFirstOrDefaultAsync<string>("SELECT value FROM app_setting WHERE key='referred_user_bonus_amount'");
            decimal refereeReward = !string.IsNullOrEmpty(refereeBonusVal) && decimal.TryParse(refereeBonusVal, out var prf) ? prf : 5m;

            await db.ExecuteAsync("UPDATE app_user SET referred_by_user_id = @referrerId WHERE id = @uid", new { referrerId, uid });
            await db.ExecuteAsync(@"
                INSERT INTO wallet_account(user_id, balance, currency, updated_at)
                VALUES (@referrerId, @referralReward, 'INR', now())
                ON CONFLICT (user_id) DO UPDATE SET balance = wallet_account.balance + @referralReward, updated_at = now();
                INSERT INTO wallet_transaction(user_id, txn_type, amount, note)
                VALUES (@referrerId, 'referral_bonus', @referralReward, 'Referral bonus for inviting new user');
                INSERT INTO app_user_referral(referrer_user_id, referred_user_id, reward_amount, reward_status)
                VALUES (@referrerId, @uid, @referralReward, 'credited');",
                new { referrerId, referralReward, uid });

            if (refereeReward > 0)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO wallet_account(user_id, balance, currency, updated_at)
                    VALUES (@uid, @refereeReward, 'INR', now())
                    ON CONFLICT (user_id) DO UPDATE SET balance = wallet_account.balance + @refereeReward, updated_at = now();
                    INSERT INTO wallet_transaction(user_id, txn_type, amount, note)
                    VALUES (@uid, 'recharge', @refereeReward, 'Referral sign-up bonus credited');",
                    new { uid, refereeReward });
            }

            return Results.Ok(new
            {
                success = true,
                message = $"Referral code applied! You received ₹{refereeReward} bonus, and referrer was rewarded ₹{referralReward}!",
                referee_reward = refereeReward,
                referrer_reward = referralReward
            });
        });

        admin.MapGet("/api/admin/referrals", async (IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var rows = await db.QueryAsync(@"
                SELECT r.id, r.reward_amount, r.reward_status, r.created_at,
                       ref.id AS referrer_id, ref.username AS referrer_username, ref.phone AS referrer_phone,
                       usr.id AS referred_id, usr.username AS referred_username, usr.phone AS referred_phone, usr.created_at AS referred_joined_at
                FROM app_user_referral r
                JOIN app_user ref ON ref.id = r.referrer_user_id
                JOIN app_user usr ON usr.id = r.referred_user_id
                ORDER BY r.created_at DESC
                LIMIT 500");
            return Results.Ok(rows);
        });
    }
}

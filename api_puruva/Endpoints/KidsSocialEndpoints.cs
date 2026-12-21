using System;
using System.Collections.Concurrent;
using System.Data;
using System.Linq;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.SignalR;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using PruvaVoice.Api.Endpoints.Kids;
using PruvaVoice.Api.Hubs;
using PruvaVoice.Api.Services;

namespace PruvaVoice.Api.Endpoints;

public static class KidsSocialEndpoints
{
    private record WaitingKid(Guid UserId, string ChildName, string AgeBand, string GameId, string Mode, DateTime EnqueuedAt);
    public sealed record KidsGameMatchFinishDto(string RoomId, string GameId, Guid PlayerAId, Guid PlayerBId, int ScoreA, int ScoreB);

    // Thread-safe age-band matchmaking queues (kids-only, never mixed with adults)
    private static readonly ConcurrentDictionary<string, ConcurrentQueue<WaitingKid>> _queues = new();

    public static void MapKidsSocialEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        static bool IsKidsAllowed(HttpContext ctx)
        {
            var appType = (ctx.Request.Headers["X-App-Type"].FirstOrDefault() ?? "puruva_kids").Trim().ToLowerInvariant();
            return appType is "puruva_kids" or "kids" or "";
        }

        // Serve uniform Kids-Painting PNG illustrations cleanly through /api proxy & LAN IP
        app.MapGet("/api/kids/art/{fileName}", (string fileName, IWebHostEnvironment env) =>
        {
            var safe = Path.GetFileName(fileName ?? "");
            if (string.IsNullOrWhiteSpace(safe) || !safe.EndsWith(".png", StringComparison.OrdinalIgnoreCase))
                return Results.NotFound();
            var root = env.WebRootPath ?? Path.Combine(AppContext.BaseDirectory, "wwwroot");
            var path = Path.Combine(root, "kids-art", safe);
            if (!File.Exists(path))
                return Results.NotFound();
            return Results.File(path, "image/png");
        });

        // Child Usage Summary (total, today, week, month, day_wise) + WhatsApp phone
        app.MapGet("/api/kids/usage/summary", async (string? user_id, string? period, IDbConnection db) =>
        {
            var p = (period ?? "total").Trim().ToLowerInvariant();
            string dateFilter = p switch
            {
                "today" => "AND started_at >= CURRENT_DATE",
                "week" => "AND started_at >= date_trunc('week', CURRENT_DATE)",
                "month" => "AND started_at >= date_trunc('month', CURRENT_DATE)",
                _ => ""
            };
            string ansFilter = p switch
            {
                "today" => "AND created_at >= CURRENT_DATE",
                "week" => "AND created_at >= date_trunc('week', CURRENT_DATE)",
                "month" => "AND created_at >= date_trunc('month', CURRENT_DATE)",
                _ => ""
            };

            Guid.TryParse(user_id, out var uid);
            var callStats = await db.QuerySingleOrDefaultAsync<dynamic>($@"
                SELECT COUNT(*)::int AS total_calls,
                       COALESCE(ROUND(SUM(GREATEST(1, EXTRACT(EPOCH FROM (COALESCE(ended_at, started_at + interval '1 minute') - started_at)) / 60.0)))::int, 0) AS total_minutes
                FROM call_session
                WHERE (@Uid = '00000000-0000-0000-0000-000000000000'::uuid OR caller_user_id = @Uid) {dateFilter};",
                new { Uid = uid });

            var ansStats = await db.QuerySingleOrDefaultAsync<dynamic>($@"
                SELECT COUNT(*)::int AS total_activities,
                       COALESCE(SUM(stars_earned), 0)::int AS stars_earned
                FROM kids_answer_history
                WHERE (@UidStr = '' OR user_id = @UidStr) {ansFilter};",
                new { UidStr = user_id ?? "" });

            var daily = (await db.QueryAsync<dynamic>(@"
                SELECT to_char(d::date, 'DD Mon') AS date_label,
                       d::date AS day_date,
                       COALESCE(c.calls, 0)::int AS calls,
                       COALESCE(c.mins, 0)::int AS minutes,
                       COALESCE(a.stars, 0)::int AS stars
                FROM generate_series(CURRENT_DATE - interval '6 days', CURRENT_DATE, interval '1 day') d
                LEFT JOIN (
                    SELECT started_at::date AS dt, COUNT(*)::int AS calls,
                           COALESCE(ROUND(SUM(GREATEST(1, EXTRACT(EPOCH FROM (COALESCE(ended_at, started_at + interval '1 minute') - started_at)) / 60.0)))::int, 0) AS mins
                    FROM call_session
                    WHERE (@Uid = '00000000-0000-0000-0000-000000000000'::uuid OR caller_user_id = @Uid)
                      AND started_at >= CURRENT_DATE - interval '6 days'
                    GROUP BY started_at::date
                ) c ON c.dt = d::date
                LEFT JOIN (
                    SELECT created_at::date AS dt, COALESCE(SUM(stars_earned), 0)::int AS stars
                    FROM kids_answer_history
                    WHERE (@UidStr = '' OR user_id = @UidStr)
                      AND created_at >= CURRENT_DATE - interval '6 days'
                    GROUP BY created_at::date
                ) a ON a.dt = d::date
                ORDER BY d::date DESC;",
                new { Uid = uid, UidStr = user_id ?? "" })).ToList();

            string phone = "";
            if (uid != Guid.Empty)
            {
                phone = await db.ExecuteScalarAsync<string?>("SELECT COALESCE(phone, '') FROM app_user WHERE id = @Uid", new { Uid = uid }) ?? "";
            }

            return Results.Ok(new
            {
                success = true,
                period = p,
                total_calls = (int)(callStats?.total_calls ?? 0),
                total_minutes = (int)(callStats?.total_minutes ?? 0),
                total_activities = (int)(ansStats?.total_activities ?? 0),
                stars_earned = (int)(ansStats?.stars_earned ?? 0),
                whatsapp_phone = phone,
                daily_breakdown = daily
            });
        });

        static async Task EnsureSocialTablesAsync(IDbConnection db) =>
            await KidsSchemaSeeder.EnsureSocialTablesAsync(db);

        static async Task EnsureKidsContentSeededAsync(IDbConnection db) =>
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);

        static async Task<dynamic> GetAndAutoResumeAppControlAsync(IDbConnection db) =>
            await KidsSchemaSeeder.GetAndAutoResumeAppControlAsync(db);

        // 1. Safe Random Kids Matchmaking (Audio + Video + Online Game)
        app.MapPost("/api/kids/matchmaking/join", async (KidsMatchmakingDto dto, HttpContext httpContext, IConfiguration config, LiveKitTokenService livekit) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids matchmaking is strictly isolated to puruva_kids.", statusCode: 403);

            var ageBand = string.IsNullOrWhiteSpace(dto.AgeBand) ? "6-8" : dto.AgeBand.Trim();
            var gameId = string.IsNullOrWhiteSpace(dto.GameId) ? "memory_match" : dto.GameId.Trim();
            var callMode = string.IsNullOrWhiteSpace(dto.CallMode) ? "audio_video" : dto.CallMode.Trim();
            var queueKey = $"{ageBand}:{gameId}";

            var queue = _queues.GetOrAdd(queueKey, _ => new ConcurrentQueue<WaitingKid>());

            // Try to pair with another waiting child in the exact same age band
            while (queue.TryDequeue(out var peer))
            {
                if (peer.UserId == dto.UserId) continue;
                if ((DateTime.UtcNow - peer.EnqueuedAt).TotalMinutes > 3) continue;

                var roomName = $"kids_play_{ageBand}_{Guid.NewGuid().ToString("N")[..8]}";
                var lkUrl = AiCalls.AiCallsSchemaAndHelpers.ResolvePublicLiveKitUrl(config["LiveKit:Url"] ?? "ws://localhost:7880", httpContext.Request.Host.Host);
                var lkKey = config["LiveKit:ApiKey"] ?? "devkey";
                var lkSecret = config["LiveKit:ApiSecret"] ?? "devsecretkeyshouldbe48characterslongforsecurity!";
                var meta = JsonSerializer.Serialize(new { app_type = "puruva_kids", age_band = ageBand, game_id = gameId, call_mode = callMode });

                var token = livekit.CreateToken(lkKey, lkSecret, roomName, dto.UserId.ToString(), meta, canPublish: true, canSubscribe: true);
                var peerToken = livekit.CreateToken(lkKey, lkSecret, roomName, peer.UserId.ToString(), meta, canPublish: true, canSubscribe: true);
                var hub = httpContext.RequestServices.GetService<IHubContext<CallHub>>();
                if (hub is not null)
                {
                    await hub.Clients.Group($"user:{peer.UserId}").SendAsync("KidsMatchFound", new
                    {
                        matched = true,
                        room_name = roomName,
                        livekit_url = lkUrl,
                        token = peerToken,
                        peer_name = dto.ChildName ?? "Champion",
                        peer_user_id = dto.UserId,
                        game_id = gameId,
                        call_mode = callMode
                    });
                }
                return Results.Ok(new
                {
                    success = true,
                    matched = true,
                    room_name = roomName,
                    livekit_url = lkUrl,
                    token,
                    peer_name = peer.ChildName,
                    peer_user_id = peer.UserId,
                    game_id = gameId,
                    call_mode = callMode
                });
            }

            // No peer waiting yet — enqueue child and return waiting status
            queue.Enqueue(new WaitingKid(dto.UserId, dto.ChildName ?? "Champion", ageBand, gameId, callMode, DateTime.UtcNow));
            return Results.Ok(new
            {
                success = true,
                matched = false,
                status = "waiting_for_buddy",
                age_band = ageBand,
                game_id = gameId
            });
        });

        // 2. Add a Kids Friend via Friend Code / User ID
        app.MapPost("/api/kids/friends/add", async (KidsAddFriendDto dto, HttpContext httpContext, IDbConnection db) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids social endpoints are strictly isolated to puruva_kids.", statusCode: 403);

            await EnsureSocialTablesAsync(db);
            await db.ExecuteAsync(@"
                INSERT INTO kids_friend_link (user_id, friend_user_id, friend_name, parent_approved)
                VALUES (@UserId, @FriendUserId, COALESCE(@FriendName, 'Buddy'), TRUE)
                ON CONFLICT (user_id, friend_user_id) DO NOTHING",
                dto);

            return Results.Ok(new { success = true, user_id = dto.UserId, friend_user_id = dto.FriendUserId });
        });

        // 3. List Approved Kids Friends (unified from kids_friend_link + accepted kids_friend_requests)
        app.MapGet("/api/kids/friends/{userId:guid}", async (Guid userId, HttpContext httpContext, IDbConnection db) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids social endpoints are strictly isolated to puruva_kids.", statusCode: 403);

            await EnsureSocialTablesAsync(db);
            var friends = await db.QueryAsync<dynamic>(@"
                SELECT DISTINCT ON (friend_user_id) friend_user_id, friend_name, parent_approved, created_at
                FROM (
                    SELECT friend_user_id, friend_name, parent_approved, created_at
                    FROM kids_friend_link
                    WHERE user_id = @userId AND parent_approved = TRUE
                    UNION ALL
                    SELECT u.id AS friend_user_id,
                           COALESCE(NULLIF(u.display_name, ''), NULLIF(u.username, ''), 'Buddy') AS friend_name,
                           TRUE AS parent_approved,
                           r.created_at
                    FROM kids_friend_requests r
                    JOIN app_user u ON UPPER(COALESCE(u.referral_code, '')) = UPPER(r.to_code)
                    WHERE r.from_user_id = @userId::text
                      AND LOWER(COALESCE(r.status, '')) = 'accepted'
                ) unified
                ORDER BY friend_user_id, created_at DESC",
                new { userId });

            return Results.Ok(new { success = true, friends });
        });

        // 3b. Persist 2-Player Online Game Match Result & Award Bonus Stars
        app.MapPost("/api/kids/games/match/finish", async (KidsGameMatchFinishDto dto, HttpContext httpContext, IDbConnection db) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids social endpoints are strictly isolated to puruva_kids.", statusCode: 403);

            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_game_match (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    room_id TEXT NOT NULL,
                    game_id TEXT NOT NULL,
                    player_a_id UUID NOT NULL,
                    player_b_id UUID NOT NULL,
                    score_a INT NOT NULL DEFAULT 0,
                    score_b INT NOT NULL DEFAULT 0,
                    winner_id UUID NULL,
                    status TEXT NOT NULL DEFAULT 'playing',
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    finished_at TIMESTAMPTZ NULL
                );
                INSERT INTO kids_game_match (room_id, game_id, player_a_id, player_b_id, score_a, score_b, winner_id, status, finished_at)
                VALUES (@RoomId, @GameId, @PlayerAId, @PlayerBId, @ScoreA, @ScoreB, @WinnerId, 'finished', now());",
                new
                {
                    dto.RoomId,
                    dto.GameId,
                    dto.PlayerAId,
                    dto.PlayerBId,
                    dto.ScoreA,
                    dto.ScoreB,
                    WinnerId = dto.ScoreA > dto.ScoreB ? (Guid?)dto.PlayerAId : (dto.ScoreB > dto.ScoreA ? (Guid?)dto.PlayerBId : null)
                });

            return Results.Ok(new
            {
                success = true,
                room_id = dto.RoomId,
                bonus_stars_winner = 5,
                bonus_stars_runner_up = 2
            });
        });

        // 4. Start Direct Friend Audio/Video + Online Game Room
        app.MapPost("/api/kids/friends/call", async (KidsFriendCallDto dto, HttpContext httpContext, IConfiguration config, LiveKitTokenService livekit, IHubContext<CallHub> hub) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids social endpoints are strictly isolated to puruva_kids.", statusCode: 403);

            var pair = new[] { dto.UserId.ToString("N")[..8], dto.FriendUserId.ToString("N")[..8] }.OrderBy(x => x).ToArray();
            var roomName = $"kids_friend_{pair[0]}_{pair[1]}";
            var lkUrl = AiCalls.AiCallsSchemaAndHelpers.ResolvePublicLiveKitUrl(config["LiveKit:Url"] ?? "ws://localhost:7880", httpContext.Request.Host.Host);
            var lkKey = config["LiveKit:ApiKey"] ?? "devkey";
            var lkSecret = config["LiveKit:ApiSecret"] ?? "devsecretkeyshouldbe48characterslongforsecurity!";
            var meta = JsonSerializer.Serialize(new { app_type = "puruva_kids", call_mode = dto.CallMode ?? "audio_video", game_id = dto.GameId ?? "memory_match" });

            var token = livekit.CreateToken(lkKey, lkSecret, roomName, dto.UserId.ToString(), meta, canPublish: true, canSubscribe: true);
            var calleeToken = livekit.CreateToken(lkKey, lkSecret, roomName, dto.FriendUserId.ToString(), meta, canPublish: true, canSubscribe: true);
            await hub.Clients.Group($"user:{dto.FriendUserId}").SendAsync("IncomingFriendCall", new
            {
                caller_user_id = dto.UserId,
                room_name = roomName,
                livekit_url = lkUrl,
                token = calleeToken,
                call_mode = dto.CallMode ?? "audio_video",
                game_id = dto.GameId ?? "memory_match"
            });
            return Results.Ok(new
            {
                success = true,
                room_name = roomName,
                livekit_url = lkUrl,
                token,
                call_mode = dto.CallMode ?? "audio_video",
                game_id = dto.GameId ?? "memory_match"
            });
        });

        // 12b. Kids Support Concerns (AI Agent checks previous concerns & registers new ones)
        app.MapGet("/api/kids/concerns", async (string user_id, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_support_concern (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id VARCHAR(128) NOT NULL,
                    concern_text TEXT NOT NULL,
                    contact_preference VARCHAR(32) NOT NULL DEFAULT 'call',
                    status VARCHAR(32) NOT NULL DEFAULT 'open',
                    notified_user BOOLEAN NOT NULL DEFAULT FALSE,
                    admin_notes TEXT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );");

            var concerns = (await db.QueryAsync<dynamic>(@"
                SELECT id, user_id, concern_text, contact_preference, status, notified_user, admin_notes, created_at, updated_at
                FROM kids_support_concern
                WHERE user_id = @user_id
                  AND (status != 'solved' OR notified_user = FALSE)
                ORDER BY created_at DESC",
                new { user_id })).ToList();

            // Mark newly-reported solved concerns as notified so they aren't repeated next time
            await db.ExecuteAsync(@"
                UPDATE kids_support_concern
                SET notified_user = TRUE, updated_at = now()
                WHERE user_id = @user_id AND status = 'solved' AND notified_user = FALSE",
                new { user_id });

            return Results.Ok(new { success = true, concerns });
        });

        app.MapPost("/api/kids/concerns", async (KidsConcernCreateDto dto, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(dto.UserId) || string.IsNullOrWhiteSpace(dto.ConcernText))
                return Results.BadRequest(new { error = "user_id and concern_text are required" });

            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_support_concern (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id VARCHAR(128) NOT NULL,
                    concern_text TEXT NOT NULL,
                    contact_preference VARCHAR(32) NOT NULL DEFAULT 'call',
                    status VARCHAR(32) NOT NULL DEFAULT 'open',
                    notified_user BOOLEAN NOT NULL DEFAULT FALSE,
                    admin_notes TEXT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );");

            var id = Guid.NewGuid();
            await db.ExecuteAsync(@"
                INSERT INTO kids_support_concern (id, user_id, concern_text, contact_preference, status)
                VALUES (@Id, @UserId, @ConcernText, @ContactPreference, 'open')",
                new
                {
                    Id = id,
                    dto.UserId,
                    dto.ConcernText,
                    ContactPreference = dto.ContactPreference ?? "call"
                });

            return Results.Ok(new { success = true, id, status = "open" });
        });

        // 12c. Daily 3-Minute Streak & Mystery Chest
        app.MapGet("/api/kids/daily-goal", async (string user_id, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_daily_goal_claim (
                    user_id VARCHAR(128) NOT NULL,
                    claim_date DATE NOT NULL DEFAULT CURRENT_DATE,
                    bonus_stars INT NOT NULL DEFAULT 20,
                    claimed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    PRIMARY KEY (user_id, claim_date)
                );");

            var completedToday = await db.ExecuteScalarAsync<int>(@"
                SELECT COUNT(*)::int FROM kids_answer_history
                WHERE user_id = @user_id AND created_at::date = CURRENT_DATE",
                new { user_id });

            var claimed = await db.ExecuteScalarAsync<int>(@"
                SELECT COUNT(*)::int FROM kids_daily_goal_claim
                WHERE user_id = @user_id AND claim_date = CURRENT_DATE",
                new { user_id }) > 0;

            var streakDays = await db.ExecuteScalarAsync<int>(@"
                SELECT COUNT(DISTINCT claim_date)::int FROM kids_daily_goal_claim
                WHERE user_id = @user_id AND claim_date >= CURRENT_DATE - INTERVAL '30 days'",
                new { user_id });

            return Results.Ok(new
            {
                success = true,
                user_id,
                target = 3,
                completed_today = completedToday,
                chest_unlocked = completedToday >= 3,
                chest_claimed = claimed,
                streak_days = streakDays
            });
        });

        app.MapPost("/api/kids/daily-goal/claim", async (KidsDailyClaimDto dto, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(dto.UserId))
                return Results.BadRequest(new { error = "user_id is required" });

            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_daily_goal_claim (
                    user_id VARCHAR(128) NOT NULL,
                    claim_date DATE NOT NULL DEFAULT CURRENT_DATE,
                    bonus_stars INT NOT NULL DEFAULT 20,
                    claimed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    PRIMARY KEY (user_id, claim_date)
                );");

            var inserted = await db.ExecuteAsync(@"
                INSERT INTO kids_daily_goal_claim (user_id, claim_date, bonus_stars)
                VALUES (@UserId, CURRENT_DATE, 20)
                ON CONFLICT (user_id, claim_date) DO NOTHING",
                new { dto.UserId });

            return Results.Ok(new
            {
                success = true,
                already_claimed = inserted == 0,
                bonus_stars = inserted > 0 ? 20 : 0
            });
        });

        // 12d. Long-Term Child Memory (Personal Facts across sessions)
        app.MapGet("/api/kids/memory", async (string user_id, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_memory_fact (
                    user_id VARCHAR(128) NOT NULL,
                    fact_key VARCHAR(64) NOT NULL,
                    fact_value TEXT NOT NULL,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    PRIMARY KEY (user_id, fact_key)
                );");

            var facts = await db.QueryAsync<dynamic>(@"
                SELECT fact_key, fact_value, updated_at
                FROM kids_memory_fact
                WHERE user_id = @user_id
                ORDER BY updated_at DESC",
                new { user_id });

            return Results.Ok(new { success = true, user_id, facts });
        });

        app.MapPost("/api/kids/memory", async (KidsMemoryUpsertDto dto, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(dto.UserId) || string.IsNullOrWhiteSpace(dto.FactKey) || string.IsNullOrWhiteSpace(dto.FactValue))
                return Results.BadRequest(new { error = "user_id, fact_key, and fact_value are required" });

            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_memory_fact (
                    user_id VARCHAR(128) NOT NULL,
                    fact_key VARCHAR(64) NOT NULL,
                    fact_value TEXT NOT NULL,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    PRIMARY KEY (user_id, fact_key)
                );");

            await db.ExecuteAsync(@"
                INSERT INTO kids_memory_fact (user_id, fact_key, fact_value, updated_at)
                VALUES (@UserId, @FactKey, @FactValue, now())
                ON CONFLICT (user_id, fact_key) DO UPDATE SET
                    fact_value = EXCLUDED.fact_value,
                    updated_at = now()",
                new { dto.UserId, FactKey = dto.FactKey.Trim().ToLowerInvariant(), FactValue = dto.FactValue.Trim() });

            return Results.Ok(new { success = true });
        });

        // 16. Record Every Kids Answer (Voice or Tap) for Adaptive Tracking & Admin Analytics
        app.MapPost("/api/kids/answers/record", async (RecordKidsAnswerDto dto, System.Security.Claims.ClaimsPrincipal cp, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var authUserId = cp.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value
                ?? cp.FindFirst("sub")?.Value;
            var effectiveUserId = !string.IsNullOrWhiteSpace(authUserId) ? authUserId : (dto.UserId ?? "");
            await db.ExecuteAsync(@"
                INSERT INTO kids_answer_history
                    (user_id, call_id, question_id, pattern, difficulty, child_answer, correct_answer, is_correct, input_mode, stars_earned)
                VALUES
                    (@UserId, @CallId, @QuestionId, @Pattern, @Difficulty, @ChildAnswer, @CorrectAnswer, @IsCorrect, @InputMode, @StarsEarned)",
                new
                {
                    UserId = effectiveUserId,
                    CallId = dto.CallId ?? "",
                    QuestionId = dto.QuestionId ?? "",
                    Pattern = dto.Pattern ?? "quiz",
                    Difficulty = dto.Difficulty ?? "Easy",
                    ChildAnswer = dto.ChildAnswer ?? "",
                    CorrectAnswer = dto.CorrectAnswer ?? "",
                    dto.IsCorrect,
                    InputMode = dto.InputMode ?? "voice",
                    dto.StarsEarned
                });
            return Results.Ok(new { success = true });
        });

        admin.MapGet("/api/admin/kids/answers", async (string? user_id, int? limit, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, user_id, call_id, question_id, pattern, difficulty, child_answer,
                       correct_answer, is_correct, input_mode, stars_earned, created_at
                FROM kids_answer_history
                WHERE (@UserId IS NULL OR @UserId = '' OR user_id = @UserId)
                ORDER BY created_at DESC
                LIMIT @Lim",
                new { UserId = user_id, Lim = Math.Clamp(limit ?? 100, 1, 500) });
            return Results.Ok(new { success = true, answers = rows });
        });

        // 22. App Kill-Switch / Maintenance / Feature Control (Public + Admin + Real-Time SignalR Broadcast)
        app.MapGet("/api/kids/app-config", async (IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var cfg = await GetAndAutoResumeAppControlAsync(db);
            return Results.Ok(new { success = true, config = cfg });
        });

        admin.MapGet("/api/admin/kids/app-control", async (IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var cfg = await GetAndAutoResumeAppControlAsync(db);
            return Results.Ok(new { success = true, config = cfg });
        });

        admin.MapPut("/api/admin/kids/app-control", async (UpdateKidsAppControlDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
        {
            await EnsureKidsContentSeededAsync(db);
            DateTimeOffset? nextOfflineUntil = null;
            bool shouldUpdateOfflineUntil = false;
            if (dto.IsAppOnline == true || dto.ClearOfflineUntil == true)
            {
                nextOfflineUntil = null;
                shouldUpdateOfflineUntil = true;
            }
            else if (dto.DurationMinutes.HasValue && dto.DurationMinutes.Value > 0)
            {
                nextOfflineUntil = DateTimeOffset.UtcNow.AddMinutes(dto.DurationMinutes.Value);
                shouldUpdateOfflineUntil = true;
            }
            else if (dto.OfflineUntil.HasValue)
            {
                nextOfflineUntil = dto.OfflineUntil.Value.ToUniversalTime();
                shouldUpdateOfflineUntil = true;
            }

            await db.ExecuteAsync(@"
                UPDATE kids_app_control
                SET is_app_online = COALESCE(@IsAppOnline, is_app_online),
                    offline_title = COALESCE(@OfflineTitle, offline_title),
                    offline_message = COALESCE(@OfflineMessage, offline_message),
                    offline_until = CASE
                        WHEN @ShouldUpdateOfflineUntil THEN @NextOfflineUntil
                        ELSE offline_until
                    END,
                    allow_offline_games = COALESCE(@AllowOfflineGames, allow_offline_games),
                    allow_voice_ai = COALESCE(@AllowVoiceAi, allow_voice_ai),
                    allow_godot_3d = COALESCE(@AllowGodot3d, allow_godot_3d),
                    allow_social_lobby = COALESCE(@AllowSocialLobby, allow_social_lobby),
                    updated_at = now()
                WHERE id = 1",
                new
                {
                    dto.IsAppOnline,
                    dto.OfflineTitle,
                    dto.OfflineMessage,
                    ShouldUpdateOfflineUntil = shouldUpdateOfflineUntil,
                    NextOfflineUntil = nextOfflineUntil?.UtcDateTime,
                    dto.AllowOfflineGames,
                    dto.AllowVoiceAi,
                    dto.AllowGodot3d,
                    dto.AllowSocialLobby
                });

            var cfg = await db.QuerySingleAsync<dynamic>("SELECT * FROM kids_app_control WHERE id = 1");
            await hubContext.Clients.All.SendAsync("KidsAppControlUpdated", (object)cfg);
            return Results.Ok(new { success = true, config = cfg });
        });

        // 22b. Kids Presence Heartbeat & Live Profile Sync
        app.MapPost("/api/kids/presence/heartbeat", async (KidsPresenceHeartbeatDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
        {
            if (string.IsNullOrWhiteSpace(dto.UserId) || !Guid.TryParse(dto.UserId, out var uid))
                return Results.BadRequest(new { error = "Invalid userId" });
            await EnsureKidsContentSeededAsync(db);
            var st = string.IsNullOrWhiteSpace(dto.Status) ? "online" : dto.Status.Trim().ToLowerInvariant();
            // Ensure app_user record exists so FK constraints on user_presence / user_device never fail
            await db.ExecuteAsync(@"
                INSERT INTO app_user (id, username, role, language)
                VALUES (@Uid, COALESCE(NULLIF(@Name, ''), 'Puruva Kid'), 'user', COALESCE(NULLIF(@Lang, ''), 'hinglish'))
                ON CONFLICT (id) DO NOTHING",
                new { Uid = uid, Name = dto.Name, Lang = dto.Language });

            var acct = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT COALESCE(status, 'active') AS status, COALESCE(is_blocked, false) AS is_blocked FROM app_user WHERE id = @Uid",
                new { Uid = uid });
            if (acct != null && (((string)acct.status) != "active" || (bool)acct.is_blocked))
            {
                await db.ExecuteAsync(
                    "INSERT INTO user_presence (user_id, status, online_since, last_seen_at, updated_at) VALUES (@Uid, 'offline', NULL, now(), now()) ON CONFLICT (user_id) DO UPDATE SET status='offline', online_since=NULL, last_seen_at=now(), updated_at=now()",
                    new { Uid = uid });
                return Results.Json(new { success = false, deactivated = true, status = "deactivated", error = "Account has been deactivated by admin." }, statusCode: 403);
            }

            if (!string.IsNullOrWhiteSpace(dto.Name) || dto.Age.HasValue || !string.IsNullOrWhiteSpace(dto.City) || !string.IsNullOrWhiteSpace(dto.Language) || !string.IsNullOrWhiteSpace(dto.Gender))
            {
                var mappedGender = string.IsNullOrWhiteSpace(dto.Gender) ? null :
                    (dto.Gender.Trim().ToLowerInvariant() is "boy" or "male" ? "male" :
                     dto.Gender.Trim().ToLowerInvariant() is "girl" or "female" ? "female" : dto.Gender.Trim().ToLowerInvariant());
                await db.ExecuteAsync(@"
                    UPDATE app_user SET
                        username = CASE WHEN NULLIF(@Name, '') IS NOT NULL THEN @Name ELSE username END,
                        display_name = CASE WHEN NULLIF(@Name, '') IS NOT NULL THEN @Name ELSE display_name END,
                        age = COALESCE(@Age, age),
                        city = COALESCE(NULLIF(@City, ''), city),
                        language = COALESCE(NULLIF(@Lang, ''), language),
                        gender = COALESCE(@Gender, gender),
                        display_gender = COALESCE(@Gender, display_gender)
                    WHERE id = @Uid;",
                    new { Uid = uid, Name = dto.Name, Age = dto.Age, City = dto.City, Lang = dto.Language, Gender = mappedGender });
                var ag = dto.Age.HasValue ? (dto.Age.Value <= 5 ? "3-5" : (dto.Age.Value <= 8 ? "5-8" : "8-12")) : null;
                await db.ExecuteAsync(@"
                    INSERT INTO kids_learning_progress (user_id, child_name, age_group, preferred_language)
                    VALUES (@Uid, COALESCE(NULLIF(@Name, ''), 'Puruva Kid'), COALESCE(@Ag, '5-8'), COALESCE(NULLIF(@Lang, ''), 'hinglish'))
                    ON CONFLICT (user_id) DO UPDATE SET
                        child_name = COALESCE(NULLIF(@Name, ''), kids_learning_progress.child_name),
                        age_group = COALESCE(@Ag, kids_learning_progress.age_group),
                        preferred_language = COALESCE(NULLIF(@Lang, ''), kids_learning_progress.preferred_language);",
                    new { Uid = uid, Name = dto.Name, Ag = ag, Lang = dto.Language });
            }

            if (st == "online")
            {
                await db.ExecuteAsync(@"
                    INSERT INTO user_presence (user_id, status, online_since, last_seen_at, updated_at)
                    VALUES (@Uid, 'online', now(), now(), now())
                    ON CONFLICT (user_id) DO UPDATE SET
                        status = 'online',
                        online_since = CASE WHEN user_presence.status <> 'online' OR user_presence.online_since IS NULL OR user_presence.updated_at < now() - interval '3 minutes' THEN now() ELSE user_presence.online_since END,
                        last_seen_at = now(),
                        updated_at = now()",
                    new { Uid = uid });
            }
            else
            {
                await db.ExecuteAsync(@"
                    INSERT INTO user_presence (user_id, status, online_since, last_seen_at, updated_at)
                    VALUES (@Uid, @St, NULL, now(), now())
                    ON CONFLICT (user_id) DO UPDATE SET
                        status = @St,
                        online_since = NULL,
                        last_seen_at = now(),
                        updated_at = now()",
                    new { Uid = uid, St = st });
            }
            await hubContext.Clients.All.SendAsync("presenceChanged", new { userId = uid.ToString(), status = st });
            return Results.Ok(new { success = true, status = st, deactivated = false });
        });

        // 22c. Kids Profile Sync Endpoint
        app.MapPost("/api/kids/profile", async (KidsPresenceHeartbeatDto dto, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(dto.UserId) || !Guid.TryParse(dto.UserId, out var uid))
                return Results.BadRequest(new { error = "Invalid userId" });
            await EnsureKidsContentSeededAsync(db);
            var mappedGender = string.IsNullOrWhiteSpace(dto.Gender) ? null :
                (dto.Gender.Trim().ToLowerInvariant() is "boy" or "male" ? "male" :
                 dto.Gender.Trim().ToLowerInvariant() is "girl" or "female" ? "female" : dto.Gender.Trim().ToLowerInvariant());
            await db.ExecuteAsync(@"
                INSERT INTO app_user (id, username, role, age, city, language, gender, display_gender)
                VALUES (@Uid, COALESCE(NULLIF(@Name, ''), 'Puruva Kid'), 'user', @Age, @City, COALESCE(NULLIF(@Lang, ''), 'hinglish'), @Gender, @Gender)
                ON CONFLICT (id) DO UPDATE SET
                    username = COALESCE(NULLIF(@Name, ''), app_user.username),
                    display_name = COALESCE(NULLIF(@Name, ''), app_user.display_name),
                    age = COALESCE(@Age, app_user.age),
                    city = COALESCE(NULLIF(@City, ''), app_user.city),
                    language = COALESCE(NULLIF(@Lang, ''), app_user.language),
                    gender = COALESCE(@Gender, app_user.gender),
                    display_gender = COALESCE(@Gender, app_user.display_gender);",
                new { Uid = uid, Name = dto.Name, Age = dto.Age, City = dto.City, Lang = dto.Language, Gender = mappedGender });
            var ag = dto.Age.HasValue ? (dto.Age.Value <= 5 ? "3-5" : (dto.Age.Value <= 8 ? "5-8" : "8-12")) : null;
            await db.ExecuteAsync(@"
                INSERT INTO kids_learning_progress (user_id, child_name, age_group, preferred_language)
                VALUES (@Uid, COALESCE(NULLIF(@Name, ''), 'Puruva Kid'), COALESCE(@Ag, '5-8'), COALESCE(NULLIF(@Lang, ''), 'hinglish'))
                ON CONFLICT (user_id) DO UPDATE SET
                    child_name = COALESCE(NULLIF(@Name, ''), kids_learning_progress.child_name),
                    age_group = COALESCE(@Ag, kids_learning_progress.age_group),
                    preferred_language = COALESCE(NULLIF(@Lang, ''), kids_learning_progress.preferred_language);",
                new { Uid = uid, Name = dto.Name, Ag = ag, Lang = dto.Language });
            return Results.Ok(new { success = true });
        });

        // 23. Admin: List Kids Users with Live Presence (Online Duration / Last Seen), Name, Age, City, Language, Gender, Account Status
        admin.MapGet("/api/admin/kids/users", async (string? age_group, string? status, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var users = (await db.QueryAsync<dynamic>(@"
                SELECT
                    u.id AS user_id,
                    COALESCE(NULLIF(p.child_name, ''), NULLIF(u.display_name, ''), NULLIF(u.username, ''), u.phone, 'Child') AS child_name,
                    u.phone,
                    u.age,
                    COALESCE(p.age_group, CASE WHEN COALESCE(u.age,6) <= 5 THEN '3-5' WHEN COALESCE(u.age,6) <= 8 THEN '5-8' ELSE '8-12' END) AS age_group,
                    COALESCE(u.city, '') AS city,
                    COALESCE(NULLIF(u.language, ''), p.preferred_language, 'hinglish') AS language,
                    COALESCE(NULLIF(u.display_gender, ''), NULLIF(u.gender, ''), 'neutral') AS gender,
                    COALESCE(u.status, 'active') AS account_status,
                    COALESCE(u.is_blocked, false) AS is_blocked,
                    COALESCE(p.total_stars, 0) AS total_stars,
                    CASE
                        WHEN COALESCE(u.status, 'active') <> 'active' OR COALESCE(u.is_blocked, false) = true THEN 'offline'
                        WHEN COALESCE(up.status, 'offline') = 'online'
                          OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '2 minutes')
                        THEN 'online'
                        ELSE 'offline'
                    END AS presence_status,
                    up.online_since,
                    CASE
                        WHEN COALESCE(u.status, 'active') = 'active' AND COALESCE(u.is_blocked, false) = false
                          AND (COALESCE(up.status, 'offline') = 'online' OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '2 minutes'))
                          AND COALESCE(up.online_since, up.updated_at) IS NOT NULL
                        THEN GREATEST(0, EXTRACT(EPOCH FROM (now() - COALESCE(up.online_since, up.updated_at)))::int)
                        ELSE 0
                    END AS online_seconds,
                    COALESCE(up.last_seen_at, up.updated_at, u.last_login_at, u.created_at) AS last_seen_at,
                    u.created_at,
                    EXISTS (SELECT 1 FROM user_device ud WHERE ud.user_id = u.id AND ud.fcm_token IS NOT NULL AND ud.fcm_token <> '') AS has_fcm
                FROM app_user u
                LEFT JOIN user_presence up ON up.user_id = u.id
                LEFT JOIN kids_learning_progress p ON p.user_id = u.id
                WHERE u.role <> 'admin'
                  AND (@AgeGroup IS NULL OR @AgeGroup = '' OR COALESCE(p.age_group, '5-8') = @AgeGroup)
                  AND (@Status IS NULL OR @Status = '' OR
                       (CASE
                            WHEN COALESCE(u.status, 'active') <> 'active' OR COALESCE(u.is_blocked, false) = true THEN 'offline'
                            WHEN COALESCE(up.status, 'offline') = 'online' OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '2 minutes') THEN 'online'
                            ELSE 'offline'
                        END) = @Status)
                ORDER BY (CASE WHEN COALESCE(u.status, 'active') = 'active' AND (COALESCE(up.status, 'offline') = 'online' OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '2 minutes')) THEN 0 ELSE 1 END),
                         COALESCE(up.last_seen_at, up.updated_at, u.created_at) DESC NULLS LAST
                LIMIT 100",
                new { AgeGroup = age_group, Status = status })).ToList();

            return Results.Ok(new { success = true, users });
        });

        // 23b. Admin: Update Kid Profile Modal (Name, Age, City, Language, Gender, Active/Deactive Status)
        admin.MapPost("/api/admin/kids/users/{userId:guid}/update", async (Guid userId, AdminUpdateKidUserDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var cleanStatus = string.IsNullOrWhiteSpace(dto.Status) ? null : dto.Status.Trim().ToLowerInvariant();
            bool? isBlocked = cleanStatus == null ? null : (cleanStatus != "active");
            await db.ExecuteAsync(@"
                UPDATE app_user SET
                    username = COALESCE(NULLIF(@Name, ''), username),
                    display_name = COALESCE(NULLIF(@Name, ''), display_name),
                    age = COALESCE(@Age, age),
                    city = COALESCE(@City, city),
                    language = COALESCE(NULLIF(@Lang, ''), language),
                    gender = COALESCE(NULLIF(@Gender, ''), gender),
                    display_gender = COALESCE(NULLIF(@Gender, ''), display_gender),
                    status = COALESCE(@Status, status, 'active'),
                    is_blocked = COALESCE(@Blocked, is_blocked, false)
                WHERE id = @Uid",
                new { Uid = userId, Name = dto.Name, Age = dto.Age, City = dto.City, Lang = dto.Language, Gender = dto.Gender, Status = cleanStatus, Blocked = isBlocked });

            var ag = dto.Age.HasValue ? (dto.Age.Value <= 5 ? "3-5" : (dto.Age.Value <= 8 ? "5-8" : "8-12")) : null;
            await db.ExecuteAsync(@"
                INSERT INTO kids_learning_progress (user_id, child_name, age_group, preferred_language)
                VALUES (@Uid, COALESCE(NULLIF(@Name, ''), 'Child'), COALESCE(@Ag, '5-8'), COALESCE(NULLIF(@Lang, ''), 'hinglish'))
                ON CONFLICT (user_id) DO UPDATE SET
                    child_name = COALESCE(NULLIF(@Name, ''), kids_learning_progress.child_name),
                    age_group = COALESCE(@Ag, kids_learning_progress.age_group),
                    preferred_language = COALESCE(NULLIF(@Lang, ''), kids_learning_progress.preferred_language);",
                new { Uid = userId, Name = dto.Name, Ag = ag, Lang = dto.Language });

            if (isBlocked == true)
            {
                await db.ExecuteAsync("UPDATE user_presence SET status='offline', online_since=NULL, last_seen_at=now(), updated_at=now() WHERE user_id=@Uid", new { Uid = userId });
                await hubContext.Clients.Group($"user:{userId}").SendAsync("AccountStatusChanged", new { userId = userId.ToString(), status = cleanStatus, isActive = false });
            }
            else if (cleanStatus == "active")
            {
                await hubContext.Clients.Group($"user:{userId}").SendAsync("AccountStatusChanged", new { userId = userId.ToString(), status = "active", isActive = true });
            }

            await hubContext.Clients.Group($"user:{userId}").SendAsync("ProfileUpdatedByAdmin", new
            {
                userId = userId.ToString(),
                name = dto.Name,
                age = dto.Age,
                city = dto.City,
                language = dto.Language,
                gender = dto.Gender,
            });
            return Results.Ok(new { success = true });
        });

        admin.MapPost("/api/admin/kids/users/{userId:guid}/status", async (Guid userId, AdminUpdateKidUserDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var st = string.IsNullOrWhiteSpace(dto.Status) ? "active" : dto.Status.Trim().ToLowerInvariant();
            bool blocked = st != "active";
            await db.ExecuteAsync("UPDATE app_user SET status=@St, is_blocked=@Blocked WHERE id=@Uid", new { Uid = userId, St = st, Blocked = blocked });
            if (blocked)
            {
                await db.ExecuteAsync("UPDATE user_presence SET status='offline', online_since=NULL, last_seen_at=now(), updated_at=now() WHERE user_id=@Uid", new { Uid = userId });
            }
            await hubContext.Clients.Group($"user:{userId}").SendAsync("AccountStatusChanged", new { userId = userId.ToString(), status = st, isActive = !blocked });
            return Results.Ok(new { success = true, status = st, isActive = !blocked });
        });

        // 24. Admin: Initiate Live Audio / Video Call to Individual Kid, Age Group, or All Kids
        // Online kids get SignalR "AdminDirectCall" (auto-opens video/audio); Offline kids get FCM Ring!
        admin.MapPost("/api/admin/kids/call", async (
            AdminKidsCallDto dto,
            IDbConnection db,
            LiveKitTokenService livekit,
            IHubContext<CallHub> hubContext,
            FcmService fcm,
            HttpContext httpContext) =>
        {
            await EnsureKidsContentSeededAsync(db);
            string? credJson = null;
            try
            {
                credJson = await db.ExecuteScalarAsync<string?>("SELECT config_json::text FROM integration_credential WHERE provider_type='livekit' AND is_active=true LIMIT 1");
            }
            catch { }
            var config = string.IsNullOrWhiteSpace(credJson) ? null : JsonSerializer.Deserialize<Dictionary<string, string>>(credJson);
            var apiKey = config != null && config.TryGetValue("apiKey", out var ak) ? ak : (Environment.GetEnvironmentVariable("LiveKit__ApiKey") ?? "devkey");
            var apiSecret = config != null && config.TryGetValue("apiSecret", out var asec) ? asec : (Environment.GetEnvironmentVariable("LiveKit__ApiSecret") ?? "devsecretkeyshouldbe48characterslongforsecurity!");
            var rawLiveKitUrl = config != null && config.TryGetValue("url", out var u) ? u : (Environment.GetEnvironmentVariable("LiveKit__Url") ?? "ws://livekit:7880");
            var requestHost = httpContext.Request.Host.Host;
            if (Uri.TryCreate(rawLiveKitUrl, UriKind.Absolute, out var lkUri) &&
                (lkUri.Host.Equals("localhost", StringComparison.OrdinalIgnoreCase) ||
                 lkUri.Host.Equals("127.0.0.1", StringComparison.OrdinalIgnoreCase) ||
                 lkUri.Host.Equals("livekit", StringComparison.OrdinalIgnoreCase)) &&
                !string.IsNullOrWhiteSpace(requestHost))
            {
                rawLiveKitUrl = new UriBuilder(lkUri) { Host = requestHost }.Uri.ToString().TrimEnd('/');
            }

            var callMode = (dto.CallMode ?? "video").ToLowerInvariant() == "audio" ? "audio" : "video";
            var roomName = $"admin_kids_{callMode}_{Guid.NewGuid().ToString("N")[..10]}";
            var callerName = string.IsNullOrWhiteSpace(dto.CallerName) ? "Puruva Admin" : dto.CallerName.Trim();
            var adminToken = livekit.CreateToken(apiKey, apiSecret, roomName, "puruva_admin_host");

            List<dynamic> targets;
            if (string.Equals(dto.TargetType, "user", StringComparison.OrdinalIgnoreCase) && dto.TargetUserId.HasValue)
            {
                targets = (await db.QueryAsync<dynamic>(@"
                    SELECT u.id AS user_id,
                           COALESCE((SELECT ud.fcm_token FROM user_device ud WHERE ud.user_id = u.id AND ud.fcm_token IS NOT NULL AND ud.fcm_token <> '' ORDER BY ud.last_seen_at DESC LIMIT 1), '') AS fcm_token,
                           CASE WHEN COALESCE(up.status, 'offline') = 'online' OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '3 minutes') THEN 'online' ELSE 'offline' END AS status
                    FROM app_user u
                    LEFT JOIN user_presence up ON up.user_id = u.id
                    WHERE u.id = @Uid", new { Uid = dto.TargetUserId.Value })).ToList();
            }
            else if (string.Equals(dto.TargetType, "age_group", StringComparison.OrdinalIgnoreCase) && !string.IsNullOrWhiteSpace(dto.AgeGroup))
            {
                targets = (await db.QueryAsync<dynamic>(@"
                    SELECT u.id AS user_id,
                           COALESCE((SELECT ud.fcm_token FROM user_device ud WHERE ud.user_id = u.id AND ud.fcm_token IS NOT NULL AND ud.fcm_token <> '' ORDER BY ud.last_seen_at DESC LIMIT 1), '') AS fcm_token,
                           CASE WHEN COALESCE(up.status, 'offline') = 'online' OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '3 minutes') THEN 'online' ELSE 'offline' END AS status
                    FROM app_user u
                    LEFT JOIN user_presence up ON up.user_id = u.id
                    LEFT JOIN kids_learning_progress p ON p.user_id = u.id
                    WHERE COALESCE(p.age_group, '5-8') = @Ag", new { Ag = dto.AgeGroup })).ToList();
            }
            else
            {
                targets = (await db.QueryAsync<dynamic>(@"
                    SELECT u.id AS user_id,
                           COALESCE((SELECT ud.fcm_token FROM user_device ud WHERE ud.user_id = u.id AND ud.fcm_token IS NOT NULL AND ud.fcm_token <> '' ORDER BY ud.last_seen_at DESC LIMIT 1), '') AS fcm_token,
                           CASE WHEN COALESCE(up.status, 'offline') = 'online' OR (up.updated_at IS NOT NULL AND up.updated_at >= now() - interval '3 minutes') THEN 'online' ELSE 'offline' END AS status
                    FROM app_user u
                    LEFT JOIN user_presence up ON up.user_id = u.id
                    ORDER BY up.updated_at DESC NULLS LAST
                    LIMIT 100")).ToList();
            }

            int onlineSent = 0;
            int offlineRung = 0;
            foreach (var t in targets)
            {
                string uid = t.user_id.ToString();
                string kidToken = livekit.CreateToken(apiKey, apiSecret, roomName, uid);
                string status = (t.status ?? "offline").ToString();
                string fcmTok = (t.fcm_token ?? "").ToString();

                if (status == "online")
                {
                    await hubContext.Clients.Group($"user:{uid}").SendAsync("AdminDirectCall", new
                    {
                        room_name = roomName,
                        livekit_url = rawLiveKitUrl,
                        token = kidToken,
                        call_mode = callMode,
                        caller_name = callerName,
                        auto_open = true
                    });
                    onlineSent++;
                }
                else if (!string.IsNullOrWhiteSpace(fcmTok))
                {
                    try
                    {
                        await fcm.SendNotificationAsync(
                            db,
                            fcmTok,
                            $"📞 {callerName} calling ({callMode.ToUpperInvariant()})",
                            "Tap to join live Puruva session!",
                            null,
                            new System.Collections.Generic.Dictionary<string, string>
                            {
                                ["type"] = "admin_incoming_call",
                                ["room_name"] = roomName,
                                ["livekit_url"] = rawLiveKitUrl,
                                ["token"] = kidToken,
                                ["call_mode"] = callMode,
                                ["caller_name"] = callerName
                            });
                        offlineRung++;
                    }
                    catch { }
                }
            }

            return Results.Ok(new
            {
                success = true,
                room_name = roomName,
                livekit_url = rawLiveKitUrl,
                admin_token = adminToken,
                call_mode = callMode,
                online_direct_count = onlineSent,
                offline_ring_count = offlineRung,
                total_targeted = targets.Count
            });
        });
    }
}

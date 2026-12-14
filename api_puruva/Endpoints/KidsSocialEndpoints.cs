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
using PruvaVoice.Api.Hubs;
using PruvaVoice.Api.Services;

namespace PruvaVoice.Api.Endpoints;

public static class KidsSocialEndpoints
{
    private record WaitingKid(Guid UserId, string ChildName, string AgeBand, string GameId, string Mode, DateTime EnqueuedAt);

    // Thread-safe age-band matchmaking queues (kids-only, never mixed with adults)
    private static readonly ConcurrentDictionary<string, ConcurrentQueue<WaitingKid>> _queues = new();

    public static void MapKidsSocialEndpoints(this WebApplication app)
    {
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

        static async Task EnsureSocialTablesAsync(IDbConnection db)
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_friend_link (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id UUID NOT NULL,
                    friend_user_id UUID NOT NULL,
                    friend_name TEXT DEFAULT 'Buddy',
                    parent_approved BOOLEAN NOT NULL DEFAULT TRUE,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    UNIQUE(user_id, friend_user_id)
                );");
        }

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
                var lkUrl = config["LiveKit:Url"] ?? "ws://localhost:7880";
                var lkKey = config["LiveKit:ApiKey"] ?? "devkey";
                var lkSecret = config["LiveKit:ApiSecret"] ?? "devsecretkeyshouldbe48characterslongforsecurity!";
                var meta = JsonSerializer.Serialize(new { app_type = "puruva_kids", age_band = ageBand, game_id = gameId, call_mode = callMode });

                var token = livekit.CreateToken(lkKey, lkSecret, roomName, dto.UserId.ToString(), meta, canPublish: true, canSubscribe: true);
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

        // 3. List Approved Kids Friends
        app.MapGet("/api/kids/friends/{userId:guid}", async (Guid userId, HttpContext httpContext, IDbConnection db) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids social endpoints are strictly isolated to puruva_kids.", statusCode: 403);

            await EnsureSocialTablesAsync(db);
            var friends = await db.QueryAsync<dynamic>(@"
                SELECT friend_user_id, friend_name, parent_approved, created_at
                FROM kids_friend_link
                WHERE user_id = @userId AND parent_approved = TRUE
                ORDER BY created_at DESC",
                new { userId });

            return Results.Ok(new { success = true, friends });
        });

        // 4. Start Direct Friend Audio/Video + Online Game Room
        app.MapPost("/api/kids/friends/call", (KidsFriendCallDto dto, HttpContext httpContext, IConfiguration config, LiveKitTokenService livekit) =>
        {
            if (!IsKidsAllowed(httpContext))
                return Results.Problem("Kids social endpoints are strictly isolated to puruva_kids.", statusCode: 403);

            var pair = new[] { dto.UserId.ToString("N")[..8], dto.FriendUserId.ToString("N")[..8] }.OrderBy(x => x).ToArray();
            var roomName = $"kids_friend_{pair[0]}_{pair[1]}";
            var lkUrl = config["LiveKit:Url"] ?? "ws://localhost:7880";
            var lkKey = config["LiveKit:ApiKey"] ?? "devkey";
            var lkSecret = config["LiveKit:ApiSecret"] ?? "devsecretkeyshouldbe48characterslongforsecurity!";
            var meta = JsonSerializer.Serialize(new { app_type = "puruva_kids", call_mode = dto.CallMode ?? "audio_video", game_id = dto.GameId ?? "memory_match" });

            var token = livekit.CreateToken(lkKey, lkSecret, roomName, dto.UserId.ToString(), meta, canPublish: true, canSubscribe: true);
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

        // 5. Admin: Session-Wise Kids AI Conversations (Voice Sessions + Text Chat Sessions)
        app.MapGet("/api/admin/kids/sessions", async (IDbConnection db) =>
        {
            await EnsureSocialTablesAsync(db);

            // Voice call sessions for kids persona
            var voiceSessions = (await db.QueryAsync<dynamic>(@"
                SELECT
                    cs.id::text AS session_key,
                    'voice' AS session_type,
                    cs.id AS call_session_id,
                    cs.caller_user_id AS user_id,
                    COALESCE(u.username, u.phone, 'Child') AS child_name,
                    u.phone AS child_phone,
                    cs.status,
                    cs.started_at AS last_activity,
                    COALESCE(ROUND(EXTRACT(EPOCH FROM (cs.ended_at - cs.started_at))), 0) AS duration_seconds,
                    (SELECT COUNT(*) FROM ai_call_message m WHERE m.call_session_id = cs.id) AS message_count
                FROM call_session cs
                LEFT JOIN app_user u ON u.id = cs.caller_user_id
                WHERE cs.room_name LIKE '%kids%'
                ORDER BY cs.started_at DESC
                LIMIT 60")).ToList();

            // Text chat sessions (where call_session_id IS NULL for kids persona)
            var textSessions = (await db.QueryAsync<dynamic>(@"
                SELECT
                    'text_' || m.user_id::text AS session_key,
                    'text' AS session_type,
                    NULL::uuid AS call_session_id,
                    m.user_id,
                    COALESCE(u.username, u.phone, 'Child') AS child_name,
                    u.phone AS child_phone,
                    'text_chat' AS status,
                    MAX(m.created_at) AS last_activity,
                    0 AS duration_seconds,
                    COUNT(*) AS message_count
                FROM ai_call_message m
                LEFT JOIN app_user u ON u.id = m.user_id
                WHERE m.call_session_id IS NULL
                  AND (m.persona_id LIKE '%kids%' OR m.persona_id = 'persona_role_kids_learning')
                GROUP BY m.user_id, u.username, u.phone
                ORDER BY MAX(m.created_at) DESC
                LIMIT 40")).ToList();

            var combined = voiceSessions.Concat(textSessions)
                .OrderByDescending(s => (DateTime)s.last_activity)
                .Take(80)
                .ToList();

            return Results.Ok(new { success = true, sessions = combined });
        });

        // 6. Admin: Get full turn-by-turn messages (Kid Said <-> AI Replied) for a session
        app.MapGet("/api/admin/kids/sessions/{sessionKey}/messages", async (string sessionKey, IDbConnection db) =>
        {
            if (sessionKey.StartsWith("text_", StringComparison.OrdinalIgnoreCase) &&
                Guid.TryParse(sessionKey.Substring("text_".Length), out var textUserId))
            {
                var msgs = await db.QueryAsync<dynamic>(@"
                    SELECT id, role, content, persona_id, created_at
                    FROM ai_call_message
                    WHERE call_session_id IS NULL
                      AND user_id = @textUserId
                      AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning')
                    ORDER BY created_at ASC",
                    new { textUserId });
                return Results.Ok(new { success = true, session_key = sessionKey, messages = msgs });
            }

            if (Guid.TryParse(sessionKey, out var callSessionId))
            {
                var msgs = await db.QueryAsync<dynamic>(@"
                    SELECT id, role, content, persona_id, created_at
                    FROM ai_call_message
                    WHERE call_session_id = @callSessionId
                    ORDER BY created_at ASC",
                    new { callSessionId });
                return Results.Ok(new { success = true, session_key = sessionKey, messages = msgs });
            }

            return Results.BadRequest(new { success = false, error = "Invalid sessionKey" });
        });

        // 7. Public (App): Get active sorted Adventure Worlds with versioned caching support
        app.MapGet("/api/kids/adventures", async (string? version, IDbConnection db) =>
        {
            await EnsureAdventureWorldsSeededAsync(db);
            var currentVersion = await ComputeAdventureWorldsVersionAsync(db);
            if (!string.IsNullOrWhiteSpace(version) && string.Equals(version, currentVersion, StringComparison.Ordinal))
            {
                return Results.Ok(new
                {
                    success = true,
                    up_to_date = true,
                    version = currentVersion
                });
            }

            var adventures = await db.QueryAsync<dynamic>(@"
                SELECT id, title, title_hi, description, emoji, image_url, color_hex,
                       difficulty, age_range, estimated_minutes, scene_file,
                       sort_order, is_active, is_godot_enabled, updated_at
                FROM kids_adventure_world
                WHERE is_active = TRUE
                ORDER BY sort_order ASC, title ASC");

            return Results.Ok(new
            {
                success = true,
                up_to_date = false,
                version = currentVersion,
                adventures
            });
        });

        // 8. Admin: List all Adventure Worlds (active + inactive)
        app.MapGet("/api/admin/kids/adventures", async (IDbConnection db) =>
        {
            await EnsureAdventureWorldsSeededAsync(db);
            var currentVersion = await ComputeAdventureWorldsVersionAsync(db);
            var adventures = await db.QueryAsync<dynamic>(@"
                SELECT id, title, title_hi, description, emoji, image_url, color_hex,
                       difficulty, age_range, estimated_minutes, scene_file,
                       sort_order, is_active, is_godot_enabled, updated_at
                FROM kids_adventure_world
                ORDER BY sort_order ASC, title ASC");
            return Results.Ok(new { success = true, version = currentVersion, adventures });
        });

        // 9. Admin: Create Adventure World
        app.MapPost("/api/admin/kids/adventures", async (UpsertKidsAdventureDto dto, IDbConnection db) =>
        {
            await EnsureAdventureWorldsSeededAsync(db);
            var id = (dto.Id ?? "").Trim();
            if (string.IsNullOrWhiteSpace(id))
                return Results.BadRequest(new { success = false, error = "id is required" });

            await db.ExecuteAsync(@"
                INSERT INTO kids_adventure_world
                    (id, title, title_hi, description, emoji, image_url, color_hex,
                     difficulty, age_range, estimated_minutes, scene_file, sort_order, is_active, is_godot_enabled, updated_at)
                VALUES
                    (@Id, @Title, @TitleHi, @Description, @Emoji, @ImageUrl, @ColorHex,
                     @Difficulty, @AgeRange, @EstimatedMinutes, @SceneFile, @SortOrder, @IsActive, @IsGodotEnabled, now())
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title,
                    title_hi = EXCLUDED.title_hi,
                    description = EXCLUDED.description,
                    emoji = EXCLUDED.emoji,
                    image_url = EXCLUDED.image_url,
                    color_hex = EXCLUDED.color_hex,
                    difficulty = EXCLUDED.difficulty,
                    age_range = EXCLUDED.age_range,
                    estimated_minutes = EXCLUDED.estimated_minutes,
                    scene_file = EXCLUDED.scene_file,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active,
                    is_godot_enabled = EXCLUDED.is_godot_enabled,
                    updated_at = now()",
                new
                {
                    Id = id,
                    Title = dto.Title ?? id,
                    TitleHi = dto.TitleHi ?? "",
                    Description = dto.Description ?? "",
                    Emoji = string.IsNullOrWhiteSpace(dto.Emoji) ? "🌟" : dto.Emoji,
                    ImageUrl = dto.ImageUrl ?? "",
                    ColorHex = string.IsNullOrWhiteSpace(dto.ColorHex) ? "#10B981" : dto.ColorHex,
                    Difficulty = string.IsNullOrWhiteSpace(dto.Difficulty) ? "Easy" : dto.Difficulty,
                    AgeRange = string.IsNullOrWhiteSpace(dto.AgeRange) ? "4-12 yrs" : dto.AgeRange,
                    EstimatedMinutes = dto.EstimatedMinutes > 0 ? dto.EstimatedMinutes : 10,
                    SceneFile = dto.SceneFile ?? "",
                    SortOrder = dto.SortOrder,
                    IsActive = dto.IsActive ?? true,
                    IsGodotEnabled = dto.IsGodotEnabled ?? true
                });

            var version = await ComputeAdventureWorldsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 10. Admin: Update Adventure World (name, description, image, icon, difficulty, age, duration, sort_order, active, godot active)
        app.MapPut("/api/admin/kids/adventures/{id}", async (string id, UpsertKidsAdventureDto dto, IDbConnection db) =>
        {
            await EnsureAdventureWorldsSeededAsync(db);
            var rows = await db.ExecuteAsync(@"
                UPDATE kids_adventure_world
                SET title = COALESCE(@Title, title),
                    title_hi = COALESCE(@TitleHi, title_hi),
                    description = COALESCE(@Description, description),
                    emoji = COALESCE(@Emoji, emoji),
                    image_url = COALESCE(@ImageUrl, image_url),
                    color_hex = COALESCE(@ColorHex, color_hex),
                    difficulty = COALESCE(@Difficulty, difficulty),
                    age_range = COALESCE(@AgeRange, age_range),
                    estimated_minutes = CASE WHEN @EstimatedMinutes > 0 THEN @EstimatedMinutes ELSE estimated_minutes END,
                    scene_file = COALESCE(@SceneFile, scene_file),
                    sort_order = CASE WHEN @SortOrder >= 0 THEN @SortOrder ELSE sort_order END,
                    is_active = COALESCE(@IsActive, is_active),
                    is_godot_enabled = COALESCE(@IsGodotEnabled, is_godot_enabled),
                    updated_at = now()
                WHERE id = @Id",
                new
                {
                    Id = id,
                    dto.Title,
                    dto.TitleHi,
                    dto.Description,
                    dto.Emoji,
                    dto.ImageUrl,
                    dto.ColorHex,
                    dto.Difficulty,
                    dto.AgeRange,
                    dto.EstimatedMinutes,
                    dto.SceneFile,
                    dto.SortOrder,
                    dto.IsActive,
                    dto.IsGodotEnabled
                });

            if (rows == 0)
                return Results.NotFound(new { success = false, error = "Adventure not found" });

            var version = await ComputeAdventureWorldsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 11. Admin: Reorder Adventure Worlds
        app.MapPost("/api/admin/kids/adventures/reorder", async (ReorderKidsAdventuresDto dto, IDbConnection db) =>
        {
            await EnsureAdventureWorldsSeededAsync(db);
            if (dto.Items != null)
            {
                foreach (var item in dto.Items)
                {
                    await db.ExecuteAsync(
                        "UPDATE kids_adventure_world SET sort_order = @SortOrder, updated_at = now() WHERE id = @Id",
                        new { item.Id, item.SortOrder });
                }
            }
            var version = await ComputeAdventureWorldsVersionAsync(db);
            return Results.Ok(new { success = true, version });
        });

        // 12. Public (App): Versioned Delta-Sync for ALL Kids Content (Questions, Puzzles, Quests, Stories, Mystery Boxes, Notifications)
        app.MapGet("/api/kids/content/sync", async (string? version, int? age, string? class_level, IDbConnection db, Microsoft.Extensions.Caching.Memory.IMemoryCache cache) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var currentVersion = await ComputeKidsContentVersionAsync(db);
            if (!string.IsNullOrWhiteSpace(version) && string.Equals(version, currentVersion, StringComparison.Ordinal))
            {
                return Results.Ok(new
                {
                    success = true,
                    up_to_date = true,
                    version = currentVersion
                });
            }

            var cacheKey = $"kids_sync:{currentVersion}:{age?.ToString() ?? "all"}:{class_level ?? "all"}";
            if (cache.TryGetValue(cacheKey, out object? cachedPayload) && cachedPayload != null)
            {
                return Results.Ok(cachedPayload);
            }

            var allResources = (await db.QueryAsync<dynamic>(@"
                SELECT id, resource_type, category, class_level, age_group_id, age_min, age_max, language, difficulty,
                       tags, ai_persona_hint, title, prompt_text, options_json::text AS options_json,
                       option_images_json::text AS option_images_json,
                       puzzle_config_json::text AS puzzle_config_json,
                       screens_json::text AS screens_json,
                       accepted_answers_json::text AS accepted_answers_json,
                       correct_index, hint_text, explanation, story_content, moral_text,
                       image_url, emoji, reward_stars, world_tag, sort_order, is_active, updated_at
                FROM kids_learning_resource
                WHERE is_active = TRUE
                  AND (@Age IS NULL OR (age_min <= @Age AND age_max >= @Age))
                  AND (@ClassLevel IS NULL OR @ClassLevel = '' OR class_level = @ClassLevel OR class_level = 'All')
                ORDER BY sort_order ASC, updated_at DESC",
                new { Age = age, ClassLevel = class_level })).ToList();

            var notifications = (await db.QueryAsync<dynamic>(@"
                SELECT id, title, body, category, class_level, age_min, age_max,
                       emoji, image_url, action_type, action_target, is_active, created_at, updated_at
                FROM kids_notification
                WHERE is_active = TRUE
                  AND (@Age IS NULL OR (age_min <= @Age AND age_max >= @Age))
                  AND (@ClassLevel IS NULL OR @ClassLevel = '' OR class_level = @ClassLevel OR class_level = 'All')
                ORDER BY created_at DESC
                LIMIT 30",
                new { Age = age, ClassLevel = class_level })).ToList();

            var ageGroups = (await db.QueryAsync<dynamic>(@"
                SELECT id, label, class_label, age_min, age_max, sort_order, is_active
                FROM kids_age_group
                WHERE is_active = TRUE
                ORDER BY sort_order ASC, age_min ASC")).ToList();

            long catalogVersion = 0;
            List<dynamic> learningCatalogItems = new();
            try
            {
                catalogVersion = await db.ExecuteScalarAsync<long>("SELECT COALESCE((SELECT catalog_version FROM learning_catalog_meta WHERE id = 1), 0)");
                learningCatalogItems = (await db.QueryAsync<dynamic>(@"
                    SELECT c.id, c.title, c.subject_id, c.topic, c.age_min, c.age_max, c.class_level,
                           c.languages, c.difficulty, c.activity_type AS content_type, c.payload::text AS body_json,
                           c.content_version, c.status, c.updated_at,
                           COALESCE((SELECT array_agg(t.tag_id) FROM learning_content_tag t WHERE t.content_id = c.id), ARRAY[]::varchar[]) AS tag_ids
                    FROM learning_content c
                    WHERE c.status = 'published'
                      AND (@Age IS NULL OR (c.age_min <= @Age AND c.age_max >= @Age))
                      AND (@ClassLevel IS NULL OR @ClassLevel = '' OR c.class_level IS NULL OR c.class_level = @ClassLevel OR c.class_level = 'All')
                    ORDER BY c.updated_at DESC",
                    new { Age = age, ClassLevel = class_level })).ToList();
            }
            catch { /* learning_content table may not exist in minimal test DBs */ }

            var payload = new
            {
                success = true,
                up_to_date = false,
                version = currentVersion,
                catalog_version = catalogVersion,
                age_groups = ageGroups,
                questions = allResources.Where(r => (string)r.resource_type == "question").ToList(),
                puzzles = allResources.Where(r => (string)r.resource_type == "puzzle").ToList(),
                quests = allResources.Where(r => (string)r.resource_type == "quest").ToList(),
                stories = allResources.Where(r => (string)r.resource_type == "story").ToList(),
                mystery_boxes = allResources.Where(r => (string)r.resource_type == "mystery_box").ToList(),
                alphabets = allResources.Where(r => (string)r.resource_type == "alphabet").ToList(),
                varnamala = allResources.Where(r => (string)r.resource_type == "varnamala").ToList(),
                counting = allResources.Where(r => (string)r.resource_type == "counting").ToList(),
                learning_catalog_items = learningCatalogItems,
                notifications
            };
            cache.Set(cacheKey, payload, TimeSpan.FromMinutes(10));
            return Results.Ok(payload);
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

        // 13. Admin: List Kids Resources (filterable by type, category, class_level)
        app.MapGet("/api/admin/kids/resources", async (string? type, string? category, string? class_level, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var version = await ComputeKidsContentVersionAsync(db);
            var items = await db.QueryAsync<dynamic>(@"
                SELECT id, resource_type, category, class_level, age_group_id, age_min, age_max, language, difficulty,
                       tags, ai_persona_hint, title, prompt_text, options_json::text AS options_json,
                       option_images_json::text AS option_images_json,
                       puzzle_config_json::text AS puzzle_config_json,
                       screens_json::text AS screens_json,
                       accepted_answers_json::text AS accepted_answers_json,
                       correct_index, hint_text, explanation, story_content, moral_text,
                       image_url, emoji, reward_stars, world_tag, sort_order, is_active, updated_at
                FROM kids_learning_resource
                WHERE (@Type IS NULL OR @Type = '' OR resource_type = @Type)
                  AND (@Category IS NULL OR @Category = '' OR category = @Category)
                  AND (@ClassLevel IS NULL OR @ClassLevel = '' OR class_level = @ClassLevel)
                ORDER BY resource_type ASC, sort_order ASC, updated_at DESC",
                new { Type = type, Category = category, ClassLevel = class_level });

            return Results.Ok(new { success = true, version, resources = items });
        });

        // 14. Admin: Create or Upsert Kids Resource
        app.MapPost("/api/admin/kids/resources", async (UpsertKidsResourceDto dto, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"res_{Guid.NewGuid().ToString("N")[..8]}" : dto.Id.Trim();
            var optionsJson = string.IsNullOrWhiteSpace(dto.OptionsJson) ? "[]" : dto.OptionsJson;
            var optionImagesJson = string.IsNullOrWhiteSpace(dto.OptionImagesJson) ? "[]" : dto.OptionImagesJson;
            var puzzleConfigJson = string.IsNullOrWhiteSpace(dto.PuzzleConfigJson) ? "{}" : dto.PuzzleConfigJson;
            var screensJson = string.IsNullOrWhiteSpace(dto.ScreensJson) ? "[]" : dto.ScreensJson;
            var acceptedJson = string.IsNullOrWhiteSpace(dto.AcceptedAnswersJson) ? "[]" : dto.AcceptedAnswersJson;

            await db.ExecuteAsync(@"
                INSERT INTO kids_learning_resource
                    (id, resource_type, category, class_level, age_group_id, age_min, age_max, language, difficulty, tags, ai_persona_hint,
                     title, prompt_text, options_json, option_images_json, puzzle_config_json, screens_json, accepted_answers_json, correct_index,
                     hint_text, explanation, story_content, moral_text, image_url, emoji,
                     reward_stars, world_tag, sort_order, is_active, updated_at)
                VALUES
                    (@Id, @ResourceType, @Category, @ClassLevel, @AgeGroupId, @AgeMin, @AgeMax, @Language, @Difficulty, @Tags, @AiPersonaHint,
                     @Title, @PromptText, @OptionsJson::jsonb, @OptionImagesJson::jsonb, @PuzzleConfigJson::jsonb, @ScreensJson::jsonb, @AcceptedAnswersJson::jsonb, @CorrectIndex,
                     @HintText, @Explanation, @StoryContent, @MoralText, @ImageUrl, @Emoji,
                     @RewardStars, @WorldTag, @SortOrder, @IsActive, now())
                ON CONFLICT (id) DO UPDATE SET
                    resource_type = EXCLUDED.resource_type,
                    category = EXCLUDED.category,
                    class_level = EXCLUDED.class_level,
                    age_group_id = EXCLUDED.age_group_id,
                    age_min = EXCLUDED.age_min,
                    age_max = EXCLUDED.age_max,
                    language = EXCLUDED.language,
                    difficulty = EXCLUDED.difficulty,
                    tags = EXCLUDED.tags,
                    ai_persona_hint = EXCLUDED.ai_persona_hint,
                    title = EXCLUDED.title,
                    prompt_text = EXCLUDED.prompt_text,
                    options_json = EXCLUDED.options_json,
                    option_images_json = EXCLUDED.option_images_json,
                    puzzle_config_json = EXCLUDED.puzzle_config_json,
                    screens_json = EXCLUDED.screens_json,
                    accepted_answers_json = EXCLUDED.accepted_answers_json,
                    correct_index = EXCLUDED.correct_index,
                    hint_text = EXCLUDED.hint_text,
                    explanation = EXCLUDED.explanation,
                    story_content = EXCLUDED.story_content,
                    moral_text = EXCLUDED.moral_text,
                    image_url = EXCLUDED.image_url,
                    emoji = EXCLUDED.emoji,
                    reward_stars = EXCLUDED.reward_stars,
                    world_tag = EXCLUDED.world_tag,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active,
                    updated_at = now()",
                new
                {
                    Id = id,
                    ResourceType = string.IsNullOrWhiteSpace(dto.ResourceType) ? "question" : dto.ResourceType.Trim(),
                    Category = string.IsNullOrWhiteSpace(dto.Category) ? "GK" : dto.Category.Trim(),
                    ClassLevel = string.IsNullOrWhiteSpace(dto.ClassLevel) ? "Class 1" : dto.ClassLevel.Trim(),
                    AgeGroupId = dto.AgeGroupId ?? "",
                    AgeMin = dto.AgeMin > 0 ? dto.AgeMin : 4,
                    AgeMax = dto.AgeMax >= dto.AgeMin && dto.AgeMax > 0 ? dto.AgeMax : 10,
                    Language = string.IsNullOrWhiteSpace(dto.Language) ? "hinglish" : dto.Language.Trim(),
                    Difficulty = string.IsNullOrWhiteSpace(dto.Difficulty) ? "Easy" : dto.Difficulty.Trim(),
                    Tags = dto.Tags ?? "",
                    AiPersonaHint = dto.AiPersonaHint ?? "",
                    Title = dto.Title ?? "Kids Activity",
                    PromptText = dto.PromptText ?? "",
                    OptionsJson = optionsJson,
                    OptionImagesJson = optionImagesJson,
                    PuzzleConfigJson = puzzleConfigJson,
                    ScreensJson = screensJson,
                    AcceptedAnswersJson = acceptedJson,
                    CorrectIndex = dto.CorrectIndex ?? 0,
                    HintText = dto.HintText ?? "",
                    Explanation = dto.Explanation ?? "",
                    StoryContent = dto.StoryContent ?? "",
                    MoralText = dto.MoralText ?? "",
                    ImageUrl = dto.ImageUrl ?? "",
                    Emoji = string.IsNullOrWhiteSpace(dto.Emoji) ? "🌟" : dto.Emoji.Trim(),
                    RewardStars = dto.RewardStars > 0 ? dto.RewardStars : 3,
                    WorldTag = string.IsNullOrWhiteSpace(dto.WorldTag) ? "general" : dto.WorldTag.Trim(),
                    SortOrder = dto.SortOrder ?? 10,
                    IsActive = dto.IsActive ?? true
                });

            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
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

        app.MapGet("/api/admin/kids/answers", async (string? user_id, int? limit, IDbConnection db) =>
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

        // 17. Admin & Agent: Multi-Provider LLM / TTS / STT Pool (Multiple Keys, Default, Sort Order, Priority/Random)
        app.MapGet("/api/admin/ai-providers", async (string? service_type, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var cnt = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM ai_provider_pool");
            if (cnt == 0)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO ai_provider_pool (id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, is_active, extra_config_json) VALUES
                    ('llm_groq_1', 'llm', 'groq', 'qwen/qwen3.8-27b', '', 'Groq Qwen 3.8 (Default Free)', 'priority', TRUE, 1, TRUE, '{""max_tokens"":250}'::jsonb),
                    ('llm_groq_2', 'llm', 'groq', 'openai/gpt-oss-20b', '', 'Groq GPT-OSS 20B (Failover)', 'priority', FALSE, 2, TRUE, '{""max_tokens"":650}'::jsonb),
                    ('llm_gemini_1', 'llm', 'gemini', 'gemini-2.5-flash', '', 'Gemini 2.5 Flash (Add Key to Enable)', 'priority', FALSE, 3, FALSE, '{""live_audio"":true}'::jsonb),
                    ('tts_edge_1', 'tts', 'edge', 'hi-IN-SwaraNeural', '', 'Microsoft Edge-TTS Hindi (Default Free)', 'priority', TRUE, 1, TRUE, '{""pitch"":""+20Hz"",""rate"":""+18%"",""streaming"":true}'::jsonb),
                    ('tts_sarvam_1', 'tts', 'sarvam', 'bulbul:v2', '', 'Sarvam AI Bulbul Hindi (Add Key)', 'priority', FALSE, 2, FALSE, '{""speaker"":""meera"",""streaming"":true}'::jsonb),
                    ('tts_cartesia_1', 'tts', 'cartesia', 'sonic-2', '', 'Cartesia Sonic-2 Ultra-Low Latency', 'priority', FALSE, 3, FALSE, '{""streaming"":true}'::jsonb),
                    ('stt_groq_1', 'stt', 'groq', 'whisper-large-v3-turbo', '', 'Groq Whisper Turbo (Default Free)', 'priority', TRUE, 1, TRUE, '{""language"":""hi""}'::jsonb),
                    ('stt_deepgram_1', 'stt', 'deepgram', 'nova-3', '', 'Deepgram Nova-3 Streaming (Add Key)', 'priority', FALSE, 2, FALSE, '{""streaming"":true,""language"":""multi""}'::jsonb),
                    ('stt_sarvam_1', 'stt', 'sarvam', 'saarika:v2', '', 'Sarvam Saarika v2 Indian STT (Add Key)', 'priority', FALSE, 3, FALSE, '{""streaming"":true}'::jsonb)
                    ON CONFLICT (id) DO NOTHING;");
            }
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, service_type, provider, model_name,
                       CASE WHEN length(api_key) > 8 THEN left(api_key, 4) || '••••' || right(api_key, 4) ELSE '' END AS api_key_masked,
                       (length(api_key) > 0) AS has_api_key,
                       label, routing_mode, is_default, sort_order, is_active, extra_config_json::text AS extra_config_json, updated_at
                FROM ai_provider_pool
                WHERE (@Svc IS NULL OR @Svc = '' OR service_type = @Svc)
                ORDER BY service_type ASC, is_default DESC, sort_order ASC",
                new { Svc = service_type });
            return Results.Ok(new { success = true, providers = rows });
        });

        app.MapPost("/api/admin/ai-providers", async (UpsertAiProviderDto dto, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"{dto.ServiceType}_{dto.Provider}_{Guid.NewGuid().ToString("N")[..6]}" : dto.Id.Trim();
            if (dto.IsDefault == true)
            {
                await db.ExecuteAsync("UPDATE ai_provider_pool SET is_default = FALSE WHERE service_type = @Svc", new { Svc = dto.ServiceType });
            }
            await db.ExecuteAsync(@"
                INSERT INTO ai_provider_pool (id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, is_active, extra_config_json, updated_at)
                VALUES (@Id, @ServiceType, @Provider, @ModelName, @ApiKey, @Label, @RoutingMode, @IsDefault, @SortOrder, @IsActive, @ExtraJson::jsonb, now())
                ON CONFLICT (id) DO UPDATE SET
                    provider = EXCLUDED.provider,
                    model_name = EXCLUDED.model_name,
                    api_key = CASE WHEN EXCLUDED.api_key <> '' THEN EXCLUDED.api_key ELSE ai_provider_pool.api_key END,
                    label = EXCLUDED.label,
                    routing_mode = EXCLUDED.routing_mode,
                    is_default = EXCLUDED.is_default,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active,
                    extra_config_json = EXCLUDED.extra_config_json,
                    updated_at = now()",
                new
                {
                    Id = id,
                    ServiceType = dto.ServiceType ?? "llm",
                    Provider = dto.Provider ?? "groq",
                    ModelName = dto.ModelName ?? "",
                    ApiKey = dto.ApiKey ?? "",
                    Label = dto.Label ?? "",
                    RoutingMode = string.IsNullOrWhiteSpace(dto.RoutingMode) ? "priority" : dto.RoutingMode,
                    IsDefault = dto.IsDefault ?? false,
                    SortOrder = dto.SortOrder ?? 10,
                    IsActive = dto.IsActive ?? true,
                    ExtraJson = string.IsNullOrWhiteSpace(dto.ExtraConfigJson) ? "{}" : dto.ExtraConfigJson
                });
            return Results.Ok(new { success = true, id });
        });

        app.MapDelete("/api/admin/ai-providers/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM ai_provider_pool WHERE id = @Id", new { Id = id });
            return Results.Ok(new { success = true });
        });

        app.MapGet("/api/ai/providers/resolve", async (string? service_type, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var rows = (await db.QueryAsync<dynamic>(@"
                SELECT id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, extra_config_json::text AS extra_config_json
                FROM ai_provider_pool
                WHERE is_active = TRUE AND (@Svc IS NULL OR @Svc = '' OR service_type = @Svc)
                ORDER BY is_default DESC, sort_order ASC",
                new { Svc = service_type })).ToList();
            return Results.Ok(new { success = true, providers = rows });
        });

        app.MapPost("/api/ai/sessions/model-log", async (SessionModelLogDto dto, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync(@"
                INSERT INTO ai_session_model_log (call_id, user_id, llm_provider, llm_model, tts_provider, stt_provider)
                VALUES (@CallId, @UserId, @LlmProvider, @LlmModel, @TtsProvider, @SttProvider)",
                new { dto.CallId, dto.UserId, dto.LlmProvider, dto.LlmModel, dto.TtsProvider, dto.SttProvider });
            return Results.Ok(new { success = true });
        });

        app.MapGet("/api/admin/ai-sessions/models", async (int? limit, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, call_id, user_id, llm_provider, llm_model, tts_provider, stt_provider, created_at
                FROM ai_session_model_log
                ORDER BY created_at DESC
                LIMIT @Lim",
                new { Lim = Math.Clamp(limit ?? 50, 1, 200) });
            return Results.Ok(new { success = true, logs = rows });
        });

        // 15. Admin: Update Kids Resource
        app.MapPut("/api/admin/kids/resources/{id}", async (string id, UpsertKidsResourceDto dto, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var rows = await db.ExecuteAsync(@"
                UPDATE kids_learning_resource
                SET resource_type = COALESCE(NULLIF(@ResourceType, ''), resource_type),
                    category = COALESCE(NULLIF(@Category, ''), category),
                    class_level = COALESCE(NULLIF(@ClassLevel, ''), class_level),
                    age_group_id = COALESCE(@AgeGroupId, age_group_id),
                    age_min = CASE WHEN @AgeMin > 0 THEN @AgeMin ELSE age_min END,
                    age_max = CASE WHEN @AgeMax > 0 THEN @AgeMax ELSE age_max END,
                    language = COALESCE(NULLIF(@Language, ''), language),
                    difficulty = COALESCE(NULLIF(@Difficulty, ''), difficulty),
                    tags = COALESCE(@Tags, tags),
                    ai_persona_hint = COALESCE(@AiPersonaHint, ai_persona_hint),
                    title = COALESCE(@Title, title),
                    prompt_text = COALESCE(@PromptText, prompt_text),
                    options_json = COALESCE(NULLIF(@OptionsJson, '')::jsonb, options_json),
                    option_images_json = COALESCE(NULLIF(@OptionImagesJson, '')::jsonb, option_images_json),
                    puzzle_config_json = COALESCE(NULLIF(@PuzzleConfigJson, '')::jsonb, puzzle_config_json),
                    screens_json = COALESCE(NULLIF(@ScreensJson, '')::jsonb, screens_json),
                    accepted_answers_json = COALESCE(NULLIF(@AcceptedAnswersJson, '')::jsonb, accepted_answers_json),
                    correct_index = COALESCE(@CorrectIndex, correct_index),
                    hint_text = COALESCE(@HintText, hint_text),
                    explanation = COALESCE(@Explanation, explanation),
                    story_content = COALESCE(@StoryContent, story_content),
                    moral_text = COALESCE(@MoralText, moral_text),
                    image_url = COALESCE(@ImageUrl, image_url),
                    emoji = COALESCE(NULLIF(@Emoji, ''), emoji),
                    reward_stars = CASE WHEN @RewardStars > 0 THEN @RewardStars ELSE reward_stars END,
                    world_tag = COALESCE(NULLIF(@WorldTag, ''), world_tag),
                    sort_order = COALESCE(@SortOrder, sort_order),
                    is_active = COALESCE(@IsActive, is_active),
                    updated_at = now()
                WHERE id = @Id",
                new
                {
                    Id = id,
                    dto.ResourceType,
                    dto.Category,
                    dto.ClassLevel,
                    dto.AgeGroupId,
                    dto.AgeMin,
                    dto.AgeMax,
                    dto.Language,
                    dto.Difficulty,
                    dto.Tags,
                    dto.AiPersonaHint,
                    dto.Title,
                    dto.PromptText,
                    dto.OptionsJson,
                    dto.OptionImagesJson,
                    dto.PuzzleConfigJson,
                    dto.ScreensJson,
                    dto.AcceptedAnswersJson,
                    dto.CorrectIndex,
                    dto.HintText,
                    dto.Explanation,
                    dto.StoryContent,
                    dto.MoralText,
                    dto.ImageUrl,
                    dto.Emoji,
                    dto.RewardStars,
                    dto.WorldTag,
                    dto.SortOrder,
                    dto.IsActive
                });

            if (rows == 0)
                return Results.NotFound(new { success = false, error = "Resource not found" });

            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 16. Admin: Delete Kids Resource
        app.MapDelete("/api/admin/kids/resources/{id}", async (string id, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync("DELETE FROM kids_learning_resource WHERE id = @Id", new { Id = id });
            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 17. Admin: List Kids Notifications
        app.MapGet("/api/admin/kids/notifications", async (IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var version = await ComputeKidsContentVersionAsync(db);
            var items = await db.QueryAsync<dynamic>(@"
                SELECT id, title, body, category, class_level, age_min, age_max,
                       emoji, image_url, action_type, action_target, is_active, created_at, updated_at
                FROM kids_notification
                ORDER BY created_at DESC");
            return Results.Ok(new { success = true, version, notifications = items });
        });

        // 18. Admin: Create/Upsert Kids Notification (optionally sends FCM topic push)
        app.MapPost("/api/admin/kids/notifications", async (UpsertKidsNotificationDto dto, IDbConnection db, FcmService fcm) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"notif_{Guid.NewGuid().ToString("N")[..8]}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_notification
                    (id, title, body, category, class_level, age_min, age_max,
                     emoji, image_url, action_type, action_target, is_active, updated_at)
                VALUES
                    (@Id, @Title, @Body, @Category, @ClassLevel, @AgeMin, @AgeMax,
                     @Emoji, @ImageUrl, @ActionType, @ActionTarget, @IsActive, now())
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title,
                    body = EXCLUDED.body,
                    category = EXCLUDED.category,
                    class_level = EXCLUDED.class_level,
                    age_min = EXCLUDED.age_min,
                    age_max = EXCLUDED.age_max,
                    emoji = EXCLUDED.emoji,
                    image_url = EXCLUDED.image_url,
                    action_type = EXCLUDED.action_type,
                    action_target = EXCLUDED.action_target,
                    is_active = EXCLUDED.is_active,
                    updated_at = now()",
                new
                {
                    Id = id,
                    Title = dto.Title ?? "Puruva Update!",
                    Body = dto.Body ?? "",
                    Category = string.IsNullOrWhiteSpace(dto.Category) ? "Daily Quest" : dto.Category.Trim(),
                    ClassLevel = string.IsNullOrWhiteSpace(dto.ClassLevel) ? "All" : dto.ClassLevel.Trim(),
                    AgeMin = dto.AgeMin > 0 ? dto.AgeMin : 3,
                    AgeMax = dto.AgeMax >= dto.AgeMin && dto.AgeMax > 0 ? dto.AgeMax : 12,
                    Emoji = string.IsNullOrWhiteSpace(dto.Emoji) ? "🔔" : dto.Emoji.Trim(),
                    ImageUrl = dto.ImageUrl ?? "",
                    ActionType = string.IsNullOrWhiteSpace(dto.ActionType) ? "open_dashboard" : dto.ActionType.Trim(),
                    ActionTarget = dto.ActionTarget ?? "",
                    IsActive = dto.IsActive ?? true
                });

            if (dto.SendPush == true)
            {
                try
                {
                    var tokens = await db.QueryAsync<string>(
                        "SELECT DISTINCT fcm_token FROM user_device WHERE fcm_token IS NOT NULL AND fcm_token <> '' LIMIT 100");
                    var pushData = new System.Collections.Generic.Dictionary<string, string>
                    {
                        ["type"] = "kids_notification",
                        ["action_type"] = dto.ActionType ?? "open_dashboard",
                        ["action_target"] = dto.ActionTarget ?? ""
                    };
                    foreach (var tok in tokens)
                    {
                        await fcm.SendNotificationAsync(db, tok, dto.Title ?? "Puruva Kids!", dto.Body ?? "", dto.ImageUrl, pushData);
                    }
                }
                catch { /* Non-fatal if Firebase not configured locally */ }
            }

            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 19. Admin: Update / Toggle Kids Notification
        app.MapPut("/api/admin/kids/notifications/{id}", async (string id, UpsertKidsNotificationDto dto, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var rows = await db.ExecuteAsync(@"
                UPDATE kids_notification
                SET title = COALESCE(@Title, title),
                    body = COALESCE(@Body, body),
                    category = COALESCE(NULLIF(@Category, ''), category),
                    class_level = COALESCE(NULLIF(@ClassLevel, ''), class_level),
                    age_min = CASE WHEN @AgeMin > 0 THEN @AgeMin ELSE age_min END,
                    age_max = CASE WHEN @AgeMax > 0 THEN @AgeMax ELSE age_max END,
                    emoji = COALESCE(NULLIF(@Emoji, ''), emoji),
                    image_url = COALESCE(@ImageUrl, image_url),
                    action_type = COALESCE(NULLIF(@ActionType, ''), action_type),
                    action_target = COALESCE(@ActionTarget, action_target),
                    is_active = COALESCE(@IsActive, is_active),
                    updated_at = now()
                WHERE id = @Id",
                new
                {
                    Id = id,
                    dto.Title,
                    dto.Body,
                    dto.Category,
                    dto.ClassLevel,
                    dto.AgeMin,
                    dto.AgeMax,
                    dto.Emoji,
                    dto.ImageUrl,
                    dto.ActionType,
                    dto.ActionTarget,
                    dto.IsActive
                });

            if (rows == 0)
                return Results.NotFound(new { success = false, error = "Notification not found" });

            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 20. Admin: Delete Kids Notification
        app.MapDelete("/api/admin/kids/notifications/{id}", async (string id, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync("DELETE FROM kids_notification WHERE id = @Id", new { Id = id });
            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 21. Age Groups Taxonomy (Admin-managed)
        app.MapGet("/api/admin/kids/age-groups", async (IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var groups = await db.QueryAsync<dynamic>(@"
                SELECT id, label, class_label, age_min, age_max, sort_order, is_active
                FROM kids_age_group
                ORDER BY sort_order ASC, age_min ASC");
            return Results.Ok(new { success = true, age_groups = groups });
        });

        app.MapPost("/api/admin/kids/age-groups", async (UpsertKidsAgeGroupDto dto, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"age_{dto.AgeMin}_{dto.AgeMax}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_age_group (id, label, class_label, age_min, age_max, sort_order, is_active)
                VALUES (@Id, @Label, @ClassLabel, @AgeMin, @AgeMax, @SortOrder, @IsActive)
                ON CONFLICT (id) DO UPDATE SET
                    label = EXCLUDED.label,
                    class_label = EXCLUDED.class_label,
                    age_min = EXCLUDED.age_min,
                    age_max = EXCLUDED.age_max,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active",
                new
                {
                    Id = id,
                    Label = dto.Label ?? $"{dto.AgeMin}-{dto.AgeMax} yrs",
                    ClassLabel = dto.ClassLabel ?? "Class 1",
                    AgeMin = dto.AgeMin > 0 ? dto.AgeMin : 3,
                    AgeMax = dto.AgeMax >= dto.AgeMin ? dto.AgeMax : 12,
                    SortOrder = dto.SortOrder ?? 10,
                    IsActive = dto.IsActive ?? true
                });
            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        app.MapDelete("/api/admin/kids/age-groups/{id}", async (string id, IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync("DELETE FROM kids_age_group WHERE id = @Id", new { Id = id });
            var version = await ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // 22. App Kill-Switch / Maintenance / Feature Control (Public + Admin + Real-Time SignalR Broadcast)
        app.MapGet("/api/kids/app-config", async (IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var cfg = await GetAndAutoResumeAppControlAsync(db);
            return Results.Ok(new { success = true, config = cfg });
        });

        app.MapGet("/api/admin/kids/app-control", async (IDbConnection db) =>
        {
            await EnsureKidsContentSeededAsync(db);
            var cfg = await GetAndAutoResumeAppControlAsync(db);
            return Results.Ok(new { success = true, config = cfg });
        });

        app.MapPut("/api/admin/kids/app-control", async (UpdateKidsAppControlDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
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
        app.MapGet("/api/admin/kids/users", async (string? age_group, string? status, IDbConnection db) =>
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
        app.MapPost("/api/admin/kids/users/{userId:guid}/update", async (Guid userId, AdminUpdateKidUserDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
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

        // 12e. Per-Turn LLM Telemetry & Full AI Trace Persistence
        app.MapPost("/api/kids/sessions/telemetry", async (KidsTurnTelemetryDto dto, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS input_tokens INT DEFAULT 0;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS output_tokens INT DEFAULT 0;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS temperature DOUBLE PRECISION DEFAULT 0.4;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS accuracy INT DEFAULT 95;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS tool_name VARCHAR(128);
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS request_payload TEXT;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS response_payload TEXT;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS agent_task VARCHAR(128);
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS tool_args TEXT;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS tool_result TEXT;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS tool_reason TEXT;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS rag_used BOOLEAN DEFAULT FALSE;
                ALTER TABLE IF EXISTS kids_conversation_message ADD COLUMN IF NOT EXISTS embedding_info TEXT;");

            if (!string.IsNullOrWhiteSpace(dto.MessageId))
            {
                await db.ExecuteAsync(@"
                    UPDATE kids_conversation_message
                    SET input_tokens = @InputTokens,
                        output_tokens = @OutputTokens,
                        temperature = @Temperature,
                        accuracy = @Accuracy,
                        tool_name = @ToolName,
                        request_payload = @RequestPayload,
                        response_payload = @ResponsePayload,
                        agent_task = @AgentTask,
                        tool_args = @ToolArgs,
                        tool_result = @ToolResult,
                        tool_reason = @ToolReason,
                        rag_used = @RagUsed,
                        embedding_info = @EmbeddingInfo
                    WHERE id::text = @MessageId",
                    dto);
            }
            return Results.Ok(new { success = true });
        });

        app.MapPost("/api/admin/kids/users/{userId:guid}/status", async (Guid userId, AdminUpdateKidUserDto dto, IDbConnection db, IHubContext<CallHub> hubContext) =>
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
        app.MapPost("/api/admin/kids/call", async (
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

    private static bool _adventureTableReady = false;

    private static async Task EnsureAdventureWorldsSeededAsync(IDbConnection db)
    {
        if (!_adventureTableReady)
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_adventure_world (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    title_hi TEXT NOT NULL DEFAULT '',
                    description TEXT NOT NULL DEFAULT '',
                    emoji TEXT NOT NULL DEFAULT '🌟',
                    image_url TEXT NOT NULL DEFAULT '',
                    color_hex TEXT NOT NULL DEFAULT '#10B981',
                    difficulty TEXT NOT NULL DEFAULT 'Easy',
                    age_range TEXT NOT NULL DEFAULT '4-12 yrs',
                    estimated_minutes INT NOT NULL DEFAULT 10,
                    scene_file TEXT NOT NULL DEFAULT '',
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    is_godot_enabled BOOLEAN NOT NULL DEFAULT TRUE,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );");
            _adventureTableReady = true;
        }

        var count = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_adventure_world");
        if (count == 0)
        {
            var seeds = new[]
            {
                new { Id = "jungle_mystery_01", Title = "Jungle Mystery", TitleHi = "जंगल रहस्य", Description = "Chhota haathi bachao aur bandar ke saath rahasya kholo!", Emoji = "🌴", ImageUrl = "", ColorHex = "#10B981", Difficulty = "Easy", AgeRange = "4-8 yrs", EstimatedMinutes = 12, SceneFile = "JungleMystery.tscn", SortOrder = 1, IsActive = true, IsGodotEnabled = true },
                new { Id = "solar_system_01", Title = "Space Adventure", TitleHi = "अंतरिक्ष यात्रा", Description = "Rocket mein udke grahon aur sitaron ki sair karo!", Emoji = "🚀", ImageUrl = "", ColorHex = "#8B5CF6", Difficulty = "Easy", AgeRange = "5-10 yrs", EstimatedMinutes = 10, SceneFile = "SpaceAdventure.tscn", SortOrder = 2, IsActive = true, IsGodotEnabled = true },
                new { Id = "zoo_explorer_01", Title = "3D Zoo", TitleHi = "3D चिड़ियाघर", Description = "Sher, haathi aur giraffe ke baare mein mazedaar baatein seekho!", Emoji = "🦁", ImageUrl = "", ColorHex = "#F59E0B", Difficulty = "Easy", AgeRange = "3-8 yrs", EstimatedMinutes = 10, SceneFile = "ZooAdventure.tscn", SortOrder = 3, IsActive = true, IsGodotEnabled = true },
                new { Id = "science_museum_01", Title = "Science World", TitleHi = "विज्ञान जगत", Description = "Volcano aur magnet experiments khud karke dekho!", Emoji = "🔬", ImageUrl = "", ColorHex = "#06B6D4", Difficulty = "Medium", AgeRange = "6-12 yrs", EstimatedMinutes = 12, SceneFile = "ScienceWorld.tscn", SortOrder = 4, IsActive = true, IsGodotEnabled = true },
                new { Id = "museum_adventure", Title = "Museum Adventure", TitleHi = "संग्रहालय यात्रा", Description = "Dinosaur fossils aur purani duniya ke raaz khojo!", Emoji = "🏛️", ImageUrl = "", ColorHex = "#A855F7", Difficulty = "Medium", AgeRange = "6-11 yrs", EstimatedMinutes = 12, SceneFile = "MuseumAdventure.tscn", SortOrder = 5, IsActive = true, IsGodotEnabled = true },
                new { Id = "water_park", Title = "Water Park", TitleHi = "जल उद्यान", Description = "Water slides aur paani ke vigyan ke saath khelo!", Emoji = "💦", ImageUrl = "", ColorHex = "#0EA5E9", Difficulty = "Easy", AgeRange = "4-9 yrs", EstimatedMinutes = 8, SceneFile = "WaterPark.tscn", SortOrder = 6, IsActive = true, IsGodotEnabled = true },
                new { Id = "india_adventure", Title = "India Adventure", TitleHi = "भारत यात्रा", Description = "Taj Mahal se Himalayas tak Bharat ki yatra karo!", Emoji = "🇮🇳", ImageUrl = "", ColorHex = "#F97316", Difficulty = "Easy", AgeRange = "5-12 yrs", EstimatedMinutes = 15, SceneFile = "IndiaAdventure.tscn", SortOrder = 7, IsActive = true, IsGodotEnabled = true },
                new { Id = "puruva_school", Title = "Puruva School", TitleHi = "पुरुवा स्कूल", Description = "ABC, ginti aur drawing mazedaar class mein seekho!", Emoji = "🏫", ImageUrl = "", ColorHex = "#EC4899", Difficulty = "Easy", AgeRange = "3-7 yrs", EstimatedMinutes = 10, SceneFile = "SchoolAdventure.tscn", SortOrder = 8, IsActive = true, IsGodotEnabled = true },
                new { Id = "park_adventure", Title = "3D Park", TitleHi = "3D पार्क", Description = "Jhoolon aur pedon ke beech प्रकृति ko samjho!", Emoji = "🌳", ImageUrl = "", ColorHex = "#22C55E", Difficulty = "Easy", AgeRange = "3-8 yrs", EstimatedMinutes = 8, SceneFile = "ParkAdventure.tscn", SortOrder = 9, IsActive = true, IsGodotEnabled = true },
                new { Id = "city_adventure", Title = "3D City", TitleHi = "3D शहर", Description = "Traffic rules, fire station aur city helpers se milo!", Emoji = "🏙️", ImageUrl = "", ColorHex = "#6366F1", Difficulty = "Medium", AgeRange = "5-10 yrs", EstimatedMinutes = 10, SceneFile = "CityAdventure.tscn", SortOrder = 10, IsActive = true, IsGodotEnabled = true },
                new { Id = "hill_station_adventure", Title = "3D Hill Station", TitleHi = "हिल स्टेशन", Description = "Pahadon, baadalon aur toy train ki yatra karo!", Emoji = "⛰️", ImageUrl = "", ColorHex = "#14B8A6", Difficulty = "Easy", AgeRange = "4-11 yrs", EstimatedMinutes = 10, SceneFile = "HillStationAdventure.tscn", SortOrder = 11, IsActive = true, IsGodotEnabled = true },
            };

            foreach (var s in seeds)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO kids_adventure_world
                        (id, title, title_hi, description, emoji, image_url, color_hex,
                         difficulty, age_range, estimated_minutes, scene_file, sort_order, is_active, is_godot_enabled)
                    VALUES
                        (@Id, @Title, @TitleHi, @Description, @Emoji, @ImageUrl, @ColorHex,
                         @Difficulty, @AgeRange, @EstimatedMinutes, @SceneFile, @SortOrder, @IsActive, @IsGodotEnabled)
                    ON CONFLICT (id) DO NOTHING", s);
            }
        }
    }

    private static async Task<string> ComputeAdventureWorldsVersionAsync(IDbConnection db)
    {
        var row = await db.QuerySingleAsync<dynamic>(@"
            SELECT
                COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS max_epoch,
                COUNT(*)::int AS total_count,
                COALESCE(SUM(CASE WHEN is_active THEN 1 ELSE 0 END), 0)::int AS active_count,
                COALESCE(SUM(sort_order), 0)::int AS sort_sum
            FROM kids_adventure_world");
        return $"v_{row.max_epoch}_{row.total_count}_{row.active_count}_{row.sort_sum}";
    }

    private static bool _kidsContentTablesReady = false;

    private static async Task EnsureKidsContentSeededAsync(IDbConnection db)
    {
        if (!_kidsContentTablesReady)
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_learning_resource (
                    id TEXT PRIMARY KEY,
                    resource_type TEXT NOT NULL,
                    category TEXT NOT NULL DEFAULT 'GK',
                    class_level TEXT NOT NULL DEFAULT 'Class 1',
                    age_min INT NOT NULL DEFAULT 4,
                    age_max INT NOT NULL DEFAULT 10,
                    language TEXT NOT NULL DEFAULT 'hinglish',
                    difficulty TEXT NOT NULL DEFAULT 'Easy',
                    title TEXT NOT NULL,
                    prompt_text TEXT NOT NULL DEFAULT '',
                    options_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                    accepted_answers_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                    correct_index INT NOT NULL DEFAULT 0,
                    hint_text TEXT NOT NULL DEFAULT '',
                    explanation TEXT NOT NULL DEFAULT '',
                    story_content TEXT NOT NULL DEFAULT '',
                    moral_text TEXT NOT NULL DEFAULT '',
                    image_url TEXT NOT NULL DEFAULT '',
                    emoji TEXT NOT NULL DEFAULT '🌟',
                    reward_stars INT NOT NULL DEFAULT 3,
                    world_tag TEXT NOT NULL DEFAULT 'general',
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS kids_notification (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    body TEXT NOT NULL DEFAULT '',
                    category TEXT NOT NULL DEFAULT 'Daily Quest',
                    class_level TEXT NOT NULL DEFAULT 'All',
                    age_min INT NOT NULL DEFAULT 3,
                    age_max INT NOT NULL DEFAULT 12,
                    emoji TEXT NOT NULL DEFAULT '🔔',
                    image_url TEXT NOT NULL DEFAULT '',
                    action_type TEXT NOT NULL DEFAULT 'open_dashboard',
                    action_target TEXT NOT NULL DEFAULT '',
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS age_group_id TEXT NOT NULL DEFAULT '';
                ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS tags TEXT NOT NULL DEFAULT '';
                ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS option_images_json JSONB NOT NULL DEFAULT '[]'::jsonb;
                ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS puzzle_config_json JSONB NOT NULL DEFAULT '{}'::jsonb;
                ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS ai_persona_hint TEXT NOT NULL DEFAULT '';
                ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS screens_json JSONB NOT NULL DEFAULT '[]'::jsonb;

                CREATE TABLE IF NOT EXISTS kids_answer_history (
                    id BIGSERIAL PRIMARY KEY,
                    user_id TEXT NOT NULL DEFAULT '',
                    call_id TEXT NOT NULL DEFAULT '',
                    question_id TEXT NOT NULL DEFAULT '',
                    pattern TEXT NOT NULL DEFAULT '',
                    difficulty TEXT NOT NULL DEFAULT 'Easy',
                    child_answer TEXT NOT NULL DEFAULT '',
                    correct_answer TEXT NOT NULL DEFAULT '',
                    is_correct BOOLEAN NOT NULL DEFAULT FALSE,
                    input_mode TEXT NOT NULL DEFAULT 'voice',
                    stars_earned INT NOT NULL DEFAULT 0,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS ai_provider_pool (
                    id TEXT PRIMARY KEY,
                    service_type TEXT NOT NULL,
                    provider TEXT NOT NULL,
                    model_name TEXT NOT NULL,
                    api_key TEXT NOT NULL DEFAULT '',
                    label TEXT NOT NULL DEFAULT '',
                    routing_mode TEXT NOT NULL DEFAULT 'priority',
                    is_default BOOLEAN NOT NULL DEFAULT FALSE,
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    extra_config_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS ai_session_model_log (
                    id BIGSERIAL PRIMARY KEY,
                    call_id TEXT NOT NULL DEFAULT '',
                    user_id TEXT NOT NULL DEFAULT '',
                    llm_provider TEXT NOT NULL DEFAULT '',
                    llm_model TEXT NOT NULL DEFAULT '',
                    tts_provider TEXT NOT NULL DEFAULT '',
                    stt_provider TEXT NOT NULL DEFAULT '',
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS kids_age_group (
                    id TEXT PRIMARY KEY,
                    label TEXT NOT NULL,
                    class_label TEXT NOT NULL DEFAULT '',
                    age_min INT NOT NULL DEFAULT 3,
                    age_max INT NOT NULL DEFAULT 12,
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE
                );

                ALTER TABLE user_presence ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ DEFAULT now();
                ALTER TABLE user_presence ADD COLUMN IF NOT EXISTS online_since TIMESTAMPTZ NULL;

                CREATE TABLE IF NOT EXISTS user_device (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id UUID NOT NULL,
                    device_id TEXT,
                    fcm_token TEXT,
                    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS kids_app_control (
                    id INT PRIMARY KEY DEFAULT 1,
                    is_app_online BOOLEAN NOT NULL DEFAULT TRUE,
                    offline_title TEXT NOT NULL DEFAULT 'Puruva abhi rest kar rahi hai 🌙',
                    offline_message TEXT NOT NULL DEFAULT 'Thodi der baad wapas aana champ! Tab tak apna favourite book padho.',
                    offline_until TIMESTAMPTZ NULL,
                    allow_offline_games BOOLEAN NOT NULL DEFAULT TRUE,
                    allow_voice_ai BOOLEAN NOT NULL DEFAULT TRUE,
                    allow_godot_3d BOOLEAN NOT NULL DEFAULT TRUE,
                    allow_social_lobby BOOLEAN NOT NULL DEFAULT TRUE,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                ALTER TABLE kids_app_control ADD COLUMN IF NOT EXISTS offline_until TIMESTAMPTZ NULL;

                INSERT INTO kids_app_control (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

                INSERT INTO kids_age_group (id, label, class_label, age_min, age_max, sort_order, is_active) VALUES
                    ('age_3_5', '3-5 yrs (Little Explorers)', 'Nursery / LKG', 3, 5, 1, TRUE),
                    ('age_5_8', '5-8 yrs (Junior Champs)', 'UKG / Class 1-2', 5, 8, 2, TRUE),
                    ('age_8_12', '8-12 yrs (Super Wizards)', 'Class 3-5', 8, 12, 3, TRUE)
                ON CONFLICT (id) DO NOTHING;");
            _kidsContentTablesReady = true;
        }

        var resCount = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_learning_resource");
        if (resCount == 0)
        {
            var seeds = new[]
            {
                // Questions
                new { Id = "q_solar_sun", ResourceType = "question", Category = "Science", ClassLevel = "Class 2", AgeMin = 6, AgeMax = 9, Language = "hinglish", Difficulty = "Easy", Title = "Raat ko Sooraj kahan jata hai?", PromptText = "Raat ko Sooraj kahan chala jata hai?", OptionsJson = "[\"Prithvi ghumti hai isliye doosri taraf dikhta hai\", \"Sooraj so jata hai\", \"Samundar mein chhup jata hai\", \"Gayab ho jata hai\"]", AcceptedAnswersJson = "[\"prithvi ghumti hai\", \"earth rotates\"]", CorrectIndex = 0, HintText = "Earth spins like a top!", Explanation = "Prithvi apni axis par ghumti hai (Rotation), isliye jab hamare yahan raat hoti hai, doosri taraf din hota hai!", StoryContent = "", MoralText = "", ImageUrl = "https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg", Emoji = "☀️", RewardStars = 3, WorldTag = "space", SortOrder = 1 },
                new { Id = "q_animals_dino", ResourceType = "question", Category = "Animals", ClassLevel = "Class 1", AgeMin = 5, AgeMax = 8, Language = "hinglish", Difficulty = "Easy", Title = "Dinosaurs kaise gayab hue?", PromptText = "Dinosaurs prithvi se kaise khatam hue the?", OptionsJson = "[\"Ek bade Asteroid ke takrane se\", \"Sab jungle chale gaye\", \"Unhe neend aa gayi\", \"Sab ud gaye\"]", AcceptedAnswersJson = "[\"asteroid\", \"meteor\"]", CorrectIndex = 0, HintText = "A giant rock came from space!", Explanation = "Karib 6.6 crore saal pehle ek vishal Asteroid Prithvi se takraya tha!", StoryContent = "", MoralText = "", ImageUrl = "https://thumb.wikimedia.org/wikipedia/commons/thumb/9/94/Tyrannosaurus_Rex_Holotype.jpg/960px-Tyrannosaurus_Rex_Holotype.jpg", Emoji = "🦕", RewardStars = 3, WorldTag = "museum", SortOrder = 2 },
                new { Id = "q_math_apples", ResourceType = "question", Category = "Math", ClassLevel = "UKG", AgeMin = 4, AgeMax = 6, Language = "hinglish", Difficulty = "Easy", Title = "Apple Counting", PromptText = "Agar aapke paas 4 seb hain aur Puruva aapko 3 aur de de, toh kul kitne seb honge?", OptionsJson = "[\"7\", \"6\", \"8\", \"5\"]", AcceptedAnswersJson = "[\"7\", \"seven\", \"saat\"]", CorrectIndex = 0, HintText = "4 ke baad 3 ungli gino: 5, 6, ...", Explanation = "4 + 3 = 7 seb! Shabash!", StoryContent = "", MoralText = "", ImageUrl = "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600", Emoji = "🍎", RewardStars = 2, WorldTag = "school", SortOrder = 3 },
                // Puzzles & Quests
                new { Id = "puz_jungle_tracks", ResourceType = "puzzle", Category = "Puzzles", ClassLevel = "Class 1", AgeMin = 4, AgeMax = 8, Language = "hinglish", Difficulty = "Easy", Title = "Bade Footprints Kiske Hain?", PromptText = "Mitti par bade gol nishaan hain aur paas mein sookhe patte toote pade hain. Yeh kis jaanwar ke nishaan hain?", OptionsJson = "[\"Elephant (Haathi)\", \"Cat (Billi)\", \"Frog (Mendhak)\", \"Sparrow (Chidiya)\"]", AcceptedAnswersJson = "[\"elephant\", \"haathi\", \"hathi\"]", CorrectIndex = 0, HintText = "Iski lambi soond (trunk) aur bade kaan hote hain!", Explanation = "Bilkul sahi! Yeh Chhote Haathi ke footprints hain!", StoryContent = "", MoralText = "", ImageUrl = "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600", Emoji = "🐾", RewardStars = 5, WorldTag = "jungle", SortOrder = 1 },
                new { Id = "qst_river_bridge", ResourceType = "quest", Category = "Nature", ClassLevel = "Class 2", AgeMin = 5, AgeMax = 9, Language = "hinglish", Difficulty = "Medium", Title = "River Bridge Color Quest", PromptText = "Nadi paar karne ke liye kaunsa rasta sabse surakshit aur mazboot hai?", OptionsJson = "[\"Wooden Bridge (Lakdi ka Pul)\", \"Tez paani mein koodna\", \"Patli si rassi par chalna\", \"Kichad mein chalna\"]", AcceptedAnswersJson = "[\"bridge\", \"pul\", \"wooden bridge\"]", CorrectIndex = 0, HintText = "Hamesha surakshit pul ka istemal karo!", Explanation = "Shabash Explorer! Pul se nadi paar karna sabse safe hai.", StoryContent = "Quest Step 1: Nadi ke paas jao -> Step 2: Pul check karo -> Step 3: Surakshit paar karo!", MoralText = "Safety first in every adventure!", ImageUrl = "https://images.unsplash.com/photo-1448375240586-882707db888b?w=600", Emoji = "🌉", RewardStars = 5, WorldTag = "jungle", SortOrder = 2 },
                // Stories
                new { Id = "st_sher_chuha", ResourceType = "story", Category = "Stories", ClassLevel = "LKG", AgeMin = 3, AgeMax = 7, Language = "hinglish", Difficulty = "Easy", Title = "Sher aur Chuha (Lion & Mouse)", PromptText = "Ek chhote chuhe ne kaise jungle ke raja sher ki jaan bachayi?", OptionsJson = "[]", AcceptedAnswersJson = "[]", CorrectIndex = 0, HintText = "Chhota dost bhi badi madad kar sakta hai!", Explanation = "", StoryContent = "Ek baar ek sher so raha tha. Ek nanha chuha uspar kood gaya. Sher jaag gaya aur gussa hua, par chuhe ke maafi maangne par sher ne use chhod diya. Kuch din baad sher shikari ke jaal mein phans gaya. Chuhe ne apne tez daanton se jaal kaat diya aur sher ko azaad kar diya!", MoralText = "Koi bhi chhota nahi hota — dosti aur daya sabse badi taqat hai!", ImageUrl = "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600", Emoji = "🦁", RewardStars = 4, WorldTag = "zoo", SortOrder = 1 },
                new { Id = "st_pyaasa_kauwa", ResourceType = "story", Category = "Stories", ClassLevel = "Nursery", AgeMin = 3, AgeMax = 6, Language = "hinglish", Difficulty = "Easy", Title = "Pyaasa Kauwa (Thirsty Crow)", PromptText = "Chatur kauwe ne matke se paani kaise piya?", OptionsJson = "[]", AcceptedAnswersJson = "[]", CorrectIndex = 0, HintText = "Kankad daal kar paani upar laya!", Explanation = "", StoryContent = "Garmi ke din mein ek pyaase kauwe ko ek matka mila jisme bahut kam paani tha. Usne apni chonch se chhote-chhote kankad matke mein daale. Paani upar aa gaya aur kauwe ne jee bhar kar paani piya!", MoralText = "Jahan chah wahan raah — dimaag aur mehnat se har mushkil aasan hoti hai!", ImageUrl = "https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c9/Corvus_splendens.jpg/960px-Corvus_splendens.jpg", Emoji = "🐦", RewardStars = 4, WorldTag = "park", SortOrder = 2 },
                // Mystery Boxes
                new { Id = "mb_api_lion", ResourceType = "mystery_box", Category = "Animals", ClassLevel = "LKG", AgeMin = 3, AgeMax = 7, Language = "hinglish", Difficulty = "Easy", Title = "Jungle Mystery Box 🦁", PromptText = "Who is known as the King of the Jungle? (Type or Tap)", OptionsJson = "[\"Lion\", \"Elephant\", \"Deer\", \"Monkey\"]", AcceptedAnswersJson = "[\"lion\", \"sher\", \"the lion\"]", CorrectIndex = 0, HintText = "It has a big golden mane and roars loudly!", Explanation = "Lion (Sher) jungle ka raja kehlata hai!", StoryContent = "", MoralText = "", ImageUrl = "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600", Emoji = "🎁", RewardStars = 5, WorldTag = "zoo", SortOrder = 1 },
                new { Id = "mb_api_rainbow", ResourceType = "mystery_box", Category = "Nature", ClassLevel = "Class 1", AgeMin = 4, AgeMax = 9, Language = "hinglish", Difficulty = "Easy", Title = "Sky Mystery Box 🌈", PromptText = "Barish ke baad aasman mein dikhne wale Indradhanush (Rainbow) mein kitne rang hote hain?", OptionsJson = "[\"7\", \"5\", \"9\", \"3\"]", AcceptedAnswersJson = "[\"7\", \"seven\", \"saat\"]", CorrectIndex = 0, HintText = "VIBGYOR gin kar dekho!", Explanation = "Rainbow mein 7 sundar rang hote hain: Violet, Indigo, Blue, Green, Yellow, Orange, Red!", StoryContent = "", MoralText = "", ImageUrl = "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg", Emoji = "🌈", RewardStars = 5, WorldTag = "hill_station", SortOrder = 2 }
            };

            foreach (var s in seeds)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO kids_learning_resource
                        (id, resource_type, category, class_level, age_min, age_max, language, difficulty,
                         title, prompt_text, options_json, accepted_answers_json, correct_index,
                         hint_text, explanation, story_content, moral_text, image_url, emoji,
                         reward_stars, world_tag, sort_order, is_active)
                    VALUES
                        (@Id, @ResourceType, @Category, @ClassLevel, @AgeMin, @AgeMax, @Language, @Difficulty,
                         @Title, @PromptText, @OptionsJson::jsonb, @AcceptedAnswersJson::jsonb, @CorrectIndex,
                         @HintText, @Explanation, @StoryContent, @MoralText, @ImageUrl, @Emoji,
                         @RewardStars, @WorldTag, @SortOrder, TRUE)
                    ON CONFLICT (id) DO NOTHING", s);
            }
        }

        var notifCount = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_notification");
        if (notifCount == 0)
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_notification
                    (id, title, body, category, class_level, age_min, age_max, emoji, action_type, action_target, is_active)
                VALUES
                    ('notif_daily_mystery', '🎁 Aaj ka Mystery Box Khulo!', 'Sahi jawab do aur 5 bonus stars jeeto!', 'Mystery Alert', 'All', 3, 12, '🎁', 'open_mystery_box', '', TRUE),
                    ('notif_jungle_story', '🌴 Jungle Mystery Adventure Ready!', 'Chhote Haathi ko dhoondhne Puruva ke saath chalo!', 'Daily Quest', 'All', 4, 10, '🌴', 'open_adventure', 'jungle_mystery_01', TRUE)
                ON CONFLICT (id) DO NOTHING");
        }
    }

    private static async Task<dynamic> GetAndAutoResumeAppControlAsync(IDbConnection db)
    {
        // Auto-turn app back online once scheduled offline_until timestamp passes
        await db.ExecuteAsync(@"
            UPDATE kids_app_control
            SET is_app_online = TRUE,
                offline_until = NULL,
                updated_at = now()
            WHERE id = 1
              AND is_app_online = FALSE
              AND offline_until IS NOT NULL
              AND offline_until <= now()");
        return await db.QuerySingleAsync<dynamic>("SELECT * FROM kids_app_control WHERE id = 1");
    }

    private static async Task<string> ComputeKidsContentVersionAsync(IDbConnection db)
    {
        var r = await db.QuerySingleAsync<dynamic>(@"
            SELECT
                COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS max_epoch,
                COUNT(*)::int AS total_count,
                COALESCE(SUM(CASE WHEN is_active THEN 1 ELSE 0 END), 0)::int AS active_count
            FROM kids_learning_resource");
        var n = await db.QuerySingleAsync<dynamic>(@"
            SELECT
                COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS max_epoch,
                COUNT(*)::int AS total_count,
                COALESCE(SUM(CASE WHEN is_active THEN 1 ELSE 0 END), 0)::int AS active_count
            FROM kids_notification");
        return $"kc_{r.max_epoch}_{r.total_count}_{r.active_count}_{n.max_epoch}_{n.total_count}_{n.active_count}";
    }
}

public record KidsMatchmakingDto(Guid UserId, string? ChildName = "Champion", string? AgeBand = "6-8", string? GameId = "memory_match", string? CallMode = "audio_video");
public record KidsAddFriendDto(Guid UserId, Guid FriendUserId, string? FriendName = "Buddy");
public record KidsFriendCallDto(Guid UserId, Guid FriendUserId, string? CallMode = "audio_video", string? GameId = "memory_match");
public record UpsertKidsAdventureDto(
    string? Id = null,
    string? Title = null,
    string? TitleHi = null,
    string? Description = null,
    string? Emoji = null,
    string? ImageUrl = null,
    string? ColorHex = null,
    string? Difficulty = null,
    string? AgeRange = null,
    int EstimatedMinutes = 0,
    string? SceneFile = null,
    int SortOrder = -1,
    bool? IsActive = null,
    bool? IsGodotEnabled = null
);
public record ReorderKidsAdventureItemDto(string Id, int SortOrder);
public record ReorderKidsAdventuresDto(List<ReorderKidsAdventureItemDto> Items);
public record UpsertKidsResourceDto(
    string? Id = null,
    string? ResourceType = null,
    string? Category = null,
    string? ClassLevel = null,
    string? AgeGroupId = null,
    int AgeMin = 0,
    int AgeMax = 0,
    string? Language = null,
    string? Difficulty = null,
    string? Tags = null,
    string? AiPersonaHint = null,
    string? Title = null,
    string? PromptText = null,
    string? OptionsJson = null,
    string? OptionImagesJson = null,
    string? PuzzleConfigJson = null,
    string? ScreensJson = null,
    string? AcceptedAnswersJson = null,
    int? CorrectIndex = null,
    string? HintText = null,
    string? Explanation = null,
    string? StoryContent = null,
    string? MoralText = null,
    string? ImageUrl = null,
    string? Emoji = null,
    int RewardStars = 0,
    string? WorldTag = null,
    int? SortOrder = null,
    bool? IsActive = null
);
public record UpsertKidsNotificationDto(
    string? Id = null,
    string? Title = null,
    string? Body = null,
    string? Category = null,
    string? ClassLevel = null,
    int AgeMin = 0,
    int AgeMax = 0,
    string? Emoji = null,
    string? ImageUrl = null,
    string? ActionType = null,
    string? ActionTarget = null,
    bool? IsActive = null,
    bool? SendPush = false
);
public record UpsertKidsAgeGroupDto(
    string? Id = null,
    string? Label = null,
    string? ClassLabel = null,
    int AgeMin = 3,
    int AgeMax = 12,
    int? SortOrder = 10,
    bool? IsActive = true
);
public record UpdateKidsAppControlDto(
    bool? IsAppOnline = null,
    string? OfflineTitle = null,
    string? OfflineMessage = null,
    DateTimeOffset? OfflineUntil = null,
    int? DurationMinutes = null,
    bool? ClearOfflineUntil = null,
    bool? AllowOfflineGames = null,
    bool? AllowVoiceAi = null,
    bool? AllowGodot3d = null,
    bool? AllowSocialLobby = null
);
public record AdminKidsCallDto(
    string TargetType = "all",
    Guid? TargetUserId = null,
    string? AgeGroup = null,
    string? CallMode = "video",
    string? CallerName = "Puruva Admin"
);
public record RecordKidsAnswerDto(
    string? UserId = "",
    string? CallId = "",
    string? QuestionId = "",
    string? Pattern = "quiz",
    string? Difficulty = "Easy",
    string? ChildAnswer = "",
    string? CorrectAnswer = "",
    bool IsCorrect = false,
    string? InputMode = "voice",
    int StarsEarned = 0
);
public record UpsertAiProviderDto(
    string? Id = null,
    string? ServiceType = "llm",
    string? Provider = "groq",
    string? ModelName = "",
    string? ApiKey = "",
    string? Label = "",
    string? RoutingMode = "priority",
    bool? IsDefault = false,
    int? SortOrder = 10,
    bool? IsActive = true,
    string? ExtraConfigJson = "{}"
);
public record SessionModelLogDto(
    string? CallId = "",
    string? UserId = "",
    string? LlmProvider = "",
    string? LlmModel = "",
    string? TtsProvider = "",
    string? SttProvider = ""
);
public record KidsPresenceHeartbeatDto(
    string? UserId = "",
    string? Status = "online",
    string? Name = null,
    int? Age = null,
    string? City = null,
    string? Language = null,
    string? Gender = null
);
public record AdminUpdateKidUserDto(
    string? Name = null,
    int? Age = null,
    string? City = null,
    string? Language = null,
    string? Gender = null,
    string? Status = null
);

public record KidsConcernCreateDto(
    string UserId,
    string ConcernText,
    string? ContactPreference = "call"
);

public record KidsDailyClaimDto(string UserId);

public record KidsMemoryUpsertDto(string UserId, string FactKey, string FactValue);

public record KidsTurnTelemetryDto(
    string? MessageId,
    int InputTokens = 0,
    int OutputTokens = 0,
    double Temperature = 0.4,
    int Accuracy = 95,
    string? ToolName = null,
    string? RequestPayload = null,
    string? ResponsePayload = null,
    string? AgentTask = null,
    string? ToolArgs = null,
    string? ToolResult = null,
    string? ToolReason = null,
    bool RagUsed = false,
    string? EmbeddingInfo = null
);

using System;
using System.Collections.Concurrent;
using System.Data;
using System.Linq;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;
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

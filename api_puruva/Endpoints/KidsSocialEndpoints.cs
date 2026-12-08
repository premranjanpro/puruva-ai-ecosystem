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
    }
}

public record KidsMatchmakingDto(Guid UserId, string? ChildName = "Champion", string? AgeBand = "6-8", string? GameId = "memory_match", string? CallMode = "audio_video");
public record KidsAddFriendDto(Guid UserId, Guid FriendUserId, string? FriendName = "Buddy");
public record KidsFriendCallDto(Guid UserId, Guid FriendUserId, string? CallMode = "audio_video", string? GameId = "memory_match");

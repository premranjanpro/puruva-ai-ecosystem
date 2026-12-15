using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsSessionsEndpoints
{
    public static void MapKidsSessionsEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // Admin: Session-Wise Kids AI Conversations (Voice Sessions + Text Chat Sessions)
        admin.MapGet("/api/admin/kids/sessions", async (int? days, int? limit, int? offset, IDbConnection db) =>
        {
            var lim = Math.Clamp(limit ?? 80, 1, 200);
            var off = Math.Max(offset ?? 0, 0);
            DateTime? since = days is > 0 ? DateTime.UtcNow.AddDays(-days.Value) : null;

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
                  AND (@Since::timestamptz IS NULL OR cs.started_at >= @Since::timestamptz)
                ORDER BY cs.started_at DESC
                LIMIT @FetchLim",
                new { Since = since, FetchLim = lim + off })).ToList();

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
                HAVING (@Since::timestamptz IS NULL OR MAX(m.created_at) >= @Since::timestamptz)
                ORDER BY MAX(m.created_at) DESC
                LIMIT @FetchLim",
                new { Since = since, FetchLim = lim + off })).ToList();

            var combined = voiceSessions.Concat(textSessions)
                .OrderByDescending(s => (DateTime)s.last_activity)
                .Skip(off)
                .Take(lim)
                .ToList();

            return Results.Ok(new { success = true, sessions = combined, limit = lim, offset = off });
        });

        // Admin: Get full turn-by-turn messages (Kid Said <-> AI Replied) with telemetry
        admin.MapGet("/api/admin/kids/sessions/{sessionKey}/messages", async (string sessionKey, IDbConnection db) =>
        {
            if (sessionKey.StartsWith("text_", StringComparison.OrdinalIgnoreCase) &&
                Guid.TryParse(sessionKey.Substring("text_".Length), out var textUserId))
            {
                var msgs = await db.QueryAsync<dynamic>(@"
                    SELECT id, role, content, persona_id, created_at,
                           input_tokens, output_tokens, temperature, accuracy, tool_name,
                           request_payload, response_payload, agent_task, tool_args,
                           tool_result, tool_reason, rag_used, embedding_info,
                           cache_hit, tools_offered, tools_called, memory_hits, ctx_tokens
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
                    SELECT id, role, content, persona_id, created_at,
                           input_tokens, output_tokens, temperature, accuracy, tool_name,
                           request_payload, response_payload, agent_task, tool_args,
                           tool_result, tool_reason, rag_used, embedding_info,
                           cache_hit, tools_offered, tools_called, memory_hits, ctx_tokens
                    FROM ai_call_message
                    WHERE call_session_id = @callSessionId
                    ORDER BY created_at ASC",
                    new { callSessionId });
                return Results.Ok(new { success = true, session_key = sessionKey, messages = msgs });
            }

            return Results.BadRequest(new { success = false, error = "Invalid sessionKey" });
        });

        static async Task<int> DeleteKidsSessionAsync(IDbConnection db, string sessionKey)
        {
            var deleted = 0;
            if (db.State != ConnectionState.Open) db.Open();
            using var tx = db.BeginTransaction();

            if (sessionKey.StartsWith("text_", StringComparison.OrdinalIgnoreCase) &&
                Guid.TryParse(sessionKey.Substring("text_".Length), out var textUserId))
            {
                deleted += await db.ExecuteAsync(@"
                    DELETE FROM ai_call_message
                    WHERE call_session_id IS NULL
                      AND user_id = @textUserId
                      AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning');",
                    new { textUserId }, transaction: tx);
            }
            else if (Guid.TryParse(sessionKey, out var callSessionId))
            {
                deleted += await db.ExecuteAsync(@"
                    DELETE FROM ai_call_message
                    WHERE call_session_id = @callSessionId;",
                    new { callSessionId }, transaction: tx);
                deleted += await db.ExecuteAsync(@"
                    DELETE FROM call_session
                    WHERE id = @callSessionId;",
                    new { callSessionId }, transaction: tx);
            }

            try
            {
                deleted += await db.ExecuteAsync(
                    "DELETE FROM ai_conversation_memory WHERE session_key = @Key;",
                    new { Key = sessionKey }, transaction: tx);
                deleted += await db.ExecuteAsync(@"
                    DELETE FROM kids_conversation_message
                    WHERE session_id IN (
                        SELECT id FROM kids_conversation_session WHERE session_key = @Key OR id::text = @Key
                    );", new { Key = sessionKey }, transaction: tx);
                deleted += await db.ExecuteAsync(@"
                    DELETE FROM kids_conversation_session
                    WHERE session_key = @Key OR id::text = @Key;", new { Key = sessionKey }, transaction: tx);
            }
            catch
            {
                // optional tables may not exist in all environments
            }

            tx.Commit();
            return deleted;
        }

        admin.MapDelete("/api/admin/kids/sessions/{sessionKey}", async (string sessionKey, HttpContext ctx, IDbConnection db) =>
        {
            var deleted = await DeleteKidsSessionAsync(db, sessionKey);
            await KidsContextEndpoints.LogAuditAsync(db, ctx, "delete_session", "kids_session", sessionKey, $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        admin.MapDelete("/api/kids/sessions/{sessionKey}", async (string sessionKey, HttpContext ctx, IDbConnection db) =>
        {
            var deleted = await DeleteKidsSessionAsync(db, sessionKey);
            await KidsContextEndpoints.LogAuditAsync(db, ctx, "delete_session", "kids_session", sessionKey, $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        admin.MapDelete("/api/admin/kids/messages/{messageId}", async (string messageId, HttpContext ctx, IDbConnection db) =>
        {
            var deleted = 0;

            if (Guid.TryParse(messageId, out var msgGuid))
            {
                deleted += await db.ExecuteAsync(
                    "DELETE FROM ai_call_message WHERE id = @MsgId;",
                    new { MsgId = msgGuid });
            }

            try
            {
                deleted += await db.ExecuteAsync(
                    "DELETE FROM kids_conversation_message WHERE id::text = @Key;",
                    new { Key = messageId });
            }
            catch
            {
                // kids_conversation_message may not exist in all environments
            }

            await KidsContextEndpoints.LogAuditAsync(db, ctx, "delete_message", "ai_call_message", messageId, $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        // Per-Turn LLM Telemetry & Full AI Trace Persistence
        app.MapPost("/api/kids/sessions/telemetry", async (KidsTurnTelemetryDto dto, IDbConnection db) =>
        {
            if (!string.IsNullOrWhiteSpace(dto.MessageId))
            {
                var updated = await db.ExecuteAsync(@"
                    UPDATE ai_call_message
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
                        embedding_info = @EmbeddingInfo,
                        cache_hit = @CacheHit,
                        tools_offered = @ToolsOffered,
                        tools_called = @ToolsCalled,
                        memory_hits = @MemoryHits,
                        ctx_tokens = @CtxTokens
                    WHERE id::text = @MessageId;",
                    dto);

                if (updated == 0)
                {
                    try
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
                            WHERE id::text = @MessageId;",
                            dto);
                    }
                    catch
                    {
                        // kids_conversation_message may not exist
                    }
                }
            }
            return Results.Ok(new { success = true });
        });
    }
}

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
    string? EmbeddingInfo = null,
    bool CacheHit = false,
    string? ToolsOffered = null,
    string? ToolsCalled = null,
    int MemoryHits = 0,
    int CtxTokens = 0
);

using System.Data;
using Dapper;
using Microsoft.AspNetCore.SignalR;
using PruvaVoice.Api.Hubs;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Single canonical SignalR publisher for unified Kids timeline turns (Voice, Chat, AI, Admin).
/// Keeps Admin UI and Flutter app synchronized with zero duplicate projection logic.
/// </summary>
internal static class KidsTimelineRealtime
{
    public const string AdminGroup = "admin:kids_timeline";

    public static async Task<dynamic?> FetchCanonicalMessageAsync(IDbConnection db, Guid messageId)
    {
        return await db.QueryFirstOrDefaultAsync<dynamic>(@"
            SELECT m.id::text AS id,
                   m.user_id::text AS user_id,
                   m.role,
                   CASE WHEN m.role = 'user' THEN 'kid' ELSE 'ai' END AS sender,
                   m.content,
                   m.content AS text,
                   m.persona_id,
                   m.created_at,
                   m.created_at AS ""createdAt"",
                   m.call_session_id::text AS call_session_id,
                   COALESCE(NULLIF(m.source, ''), CASE WHEN m.call_session_id IS NOT NULL THEN 'voice' ELSE 'chat' END) AS source,
                   COALESCE(NULLIF(m.msg_type, ''), 'text') AS msg_type,
                   COALESCE(NULLIF(m.msg_type, ''), 'text') AS ""msgType"",
                   COALESCE(NULLIF(m.msg_type, ''), 'text') AS type,
                   m.payload_json::text AS payload_json,
                   m.payload_json::text AS ""payloadJson"",
                   COALESCE(m.stars_delta, 0)::int AS stars_delta,
                   COALESCE(m.stars_delta, 0)::int AS ""starsDelta"",
                   m.input_tokens, m.output_tokens, m.temperature, m.accuracy, m.tool_name,
                   m.request_payload, m.response_payload, m.agent_task, m.tool_args,
                   m.tool_result, m.tool_reason, m.rag_used, m.embedding_info,
                   m.cache_hit, m.tools_offered, m.tools_called, m.memory_hits, m.ctx_tokens
            FROM ai_call_message m
            WHERE m.id = @MsgId
            LIMIT 1;",
            new { MsgId = messageId });
    }

    public static async Task<dynamic?> BroadcastByIdAsync(IDbConnection db, IHubContext<CallHub> hub, Guid messageId, bool adminOnly = false)
    {
        var row = await FetchCanonicalMessageAsync(db, messageId);
        if (row == null) return null;

        if (!adminOnly)
        {
            var uid = ((object?)row.user_id)?.ToString();
            if (!string.IsNullOrWhiteSpace(uid))
            {
                await hub.Clients.Group($"user:{uid}").SendAsync("KidsTimelineMessage", (object)row);
            }
        }
        await hub.Clients.Group(AdminGroup).SendAsync("KidsTimelineMessage", (object)row);
        return row;
    }
}

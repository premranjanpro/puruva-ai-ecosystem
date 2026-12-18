using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace PruvaVoice.Api.Endpoints;

public static class ObservabilityAndEvaluationEndpoints
{
    public sealed record SystemLogIngestRequest(
        string Service,
        string Level,
        string Message,
        string? StackTrace,
        string? CallSessionId,
        string? MetadataJson
    );

    public sealed record SessionEvaluationIngestRequest(
        string CallSessionId,
        int OverallScore,
        int SttScore,
        int ToolSyncScore,
        int LatencyP95Ms,
        int MismatchCount,
        string? NotesJson
    );

    private static string BuildDateFilterSql(string? range, string col = "created_at") =>
        (range ?? "all").ToLowerInvariant() switch
        {
            "7d" => $"AND {col} >= NOW() - INTERVAL '7 days'",
            "week" => $"AND {col} >= date_trunc('week', NOW())",
            "month" => $"AND {col} >= date_trunc('month', NOW())",
            _ => ""
        };

    public static async Task EnsureKidsExtensionsSchemaAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS kids_user_study_cache (
                id SERIAL PRIMARY KEY,
                user_id TEXT NOT NULL,
                item_id TEXT NOT NULL,
                language_code TEXT NOT NULL DEFAULT 'hinglish',
                ai_response_text TEXT NOT NULL,
                times_opened INT NOT NULL DEFAULT 1,
                last_used_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
                UNIQUE (user_id, item_id, language_code)
            );
            CREATE TABLE IF NOT EXISTS kids_study_usage_logs (
                id SERIAL PRIMARY KEY,
                item_id TEXT NOT NULL,
                item_type TEXT NOT NULL DEFAULT 'study',
                domain TEXT,
                user_id TEXT NOT NULL,
                trigger_source TEXT NOT NULL,
                question_or_prompt TEXT,
                duration_seconds INT NOT NULL DEFAULT 0,
                call_session_id TEXT,
                created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_kids_usage_item_created ON kids_study_usage_logs (item_id, created_at DESC);
            CREATE INDEX IF NOT EXISTS idx_kids_usage_user_created ON kids_study_usage_logs (user_id, created_at DESC);
            CREATE INDEX IF NOT EXISTS idx_kids_usage_source_created ON kids_study_usage_logs (trigger_source, created_at DESC);

            CREATE TABLE IF NOT EXISTS system_error_logs (
                id SERIAL PRIMARY KEY,
                service TEXT NOT NULL,
                level TEXT NOT NULL,
                message TEXT NOT NULL,
                stack_trace TEXT,
                call_session_id TEXT,
                metadata_json JSONB,
                created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_system_error_logs_created ON system_error_logs (created_at DESC);
            CREATE INDEX IF NOT EXISTS idx_system_error_logs_svc_lvl ON system_error_logs (service, level);

            CREATE TABLE IF NOT EXISTS ai_session_evaluations (
                id SERIAL PRIMARY KEY,
                call_session_id TEXT NOT NULL,
                overall_score INT NOT NULL,
                stt_score INT NOT NULL,
                tool_sync_score INT NOT NULL,
                latency_p95_ms INT NOT NULL DEFAULT 0,
                mismatch_count INT NOT NULL DEFAULT 0,
                notes_json JSONB,
                created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_ai_session_eval_created ON ai_session_evaluations (created_at DESC);

            CREATE TABLE IF NOT EXISTS ai_voice_settings (
                id INT PRIMARY KEY DEFAULT 1,
                turn_detector_enabled BOOLEAN NOT NULL DEFAULT TRUE,
                tts_speed NUMERIC(4,2) NOT NULL DEFAULT 1.00,
                min_endpointing_delay NUMERIC(4,2) NOT NULL DEFAULT 0.80,
                vad_threshold NUMERIC(4,2) NOT NULL DEFAULT 0.28,
                min_interruption_duration NUMERIC(4,2) NOT NULL DEFAULT 0.25,
                allow_interruptions BOOLEAN NOT NULL DEFAULT TRUE,
                response_length TEXT NOT NULL DEFAULT 'short',
                min_speech_duration NUMERIC(4,2) NOT NULL DEFAULT 0.10,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            INSERT INTO ai_voice_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

            CREATE TABLE IF NOT EXISTS kids_mystery_boxes (
                id SERIAL PRIMARY KEY,
                title TEXT NOT NULL,
                reward_stars INT NOT NULL DEFAULT 5,
                badge_emoji TEXT NOT NULL DEFAULT '🎁',
                image_url TEXT,
                surprise_message TEXT NOT NULL,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                age_min INT NOT NULL DEFAULT 3,
                age_max INT NOT NULL DEFAULT 12,
                box_type TEXT NOT NULL DEFAULT 'scratch_card',
                outcome_type TEXT NOT NULL DEFAULT 'stars',
                created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS rarity TEXT NOT NULL DEFAULT 'rare';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS reward_badge_title TEXT NOT NULL DEFAULT 'Mystery Explorer 🏅';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS animation_theme TEXT NOT NULL DEFAULT 'golden_chest';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS quest_question TEXT NOT NULL DEFAULT '';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS quest_options_json JSONB NOT NULL DEFAULT '[]'::jsonb;
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS quest_answer TEXT NOT NULL DEFAULT '';
            CREATE TABLE IF NOT EXISTS kids_user_mystery_claims (
                id SERIAL PRIMARY KEY,
                user_id TEXT NOT NULL,
                mystery_box_id INT NOT NULL REFERENCES kids_mystery_boxes(id) ON DELETE CASCADE,
                claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
                UNIQUE (user_id, mystery_box_id)
            );
            CREATE TABLE IF NOT EXISTS kids_friend_requests (
                id SERIAL PRIMARY KEY,
                from_user_id TEXT NOT NULL,
                to_code TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'pending',
                created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            CREATE TABLE IF NOT EXISTS kids_chat_messages (
                id SERIAL PRIMARY KEY,
                user_id TEXT NOT NULL,
                peer_id TEXT NOT NULL DEFAULT 'puruva_ai',
                sender TEXT NOT NULL,
                msg_type TEXT NOT NULL DEFAULT 'text',
                content TEXT NOT NULL,
                payload_json JSONB,
                stars_delta INT NOT NULL DEFAULT 0,
                created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_kids_chat_user_peer ON kids_chat_messages (user_id, peer_id, created_at DESC);
        ");
    }

    public static void MapObservabilityAndEvaluationEndpoints(this WebApplication app)
    {
        var logs = app.MapGroup("/api/admin/system-logs").WithTags("Observability");

        logs.MapGet("/", async (IDbConnection db, string? service, string? level, string? range, string? q) =>
        {
            var dateSql = BuildDateFilterSql(range);
            var svcSql = string.IsNullOrWhiteSpace(service) ? "" : "AND service = @Service";
            var lvlSql = string.IsNullOrWhiteSpace(level) ? "" : "AND level = @Level";
            var search = string.IsNullOrWhiteSpace(q) ? null : $"%{q.Trim()}%";
            var qSql = search is null ? "" : "AND (message ILIKE @Search OR COALESCE(stack_trace,'') ILIKE @Search)";

            var items = await db.QueryAsync(
                $@"SELECT id, service, level, message,
                          COALESCE(stack_trace, '') AS ""stackTrace"",
                          COALESCE(stack_trace, '') AS details,
                          call_session_id AS ""callSessionId"",
                          metadata_json::text AS ""metadataJson"",
                          created_at AS ""createdAt"",
                          created_at AS created_at
                   FROM system_error_logs
                   WHERE 1=1 {dateSql} {svcSql} {lvlSql} {qSql}
                   ORDER BY created_at DESC
                   LIMIT 200",
                new { Service = service?.Trim(), Level = level?.Trim().ToUpperInvariant(), Search = search });

            return Results.Ok(new { items, logs = items });
        });

        logs.MapPost("/", async ([FromBody] SystemLogIngestRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.Service) || string.IsNullOrWhiteSpace(req.Message))
                return Results.BadRequest(new { error = "service and message are required" });

            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO system_error_logs (service, level, message, stack_trace, call_session_id, metadata_json)
                  VALUES (@Service, @Level, @Message, @StackTrace, @CallSessionId, NULLIF(@MetadataJson, '')::jsonb)
                  RETURNING id",
                new
                {
                    Service = req.Service.Trim(),
                    Level = string.IsNullOrWhiteSpace(req.Level) ? "ERROR" : req.Level.Trim().ToUpperInvariant(),
                    Message = req.Message.Trim(),
                    req.StackTrace,
                    req.CallSessionId,
                    req.MetadataJson
                });

            return Results.Ok(new { ok = true, id });
        });

        logs.MapDelete("/{id:int}", async (int id, IDbConnection db) =>
        {
            var deleted = await db.ExecuteAsync("DELETE FROM system_error_logs WHERE id = @Id", new { Id = id });
            return deleted > 0 ? Results.Ok(new { ok = true, id }) : Results.NotFound();
        }).RequireAuthorization("AdminOnly");

        logs.MapDelete("/", async (IDbConnection db, string? service, string? level, string? range) =>
        {
            var dateSql = BuildDateFilterSql(range);
            var svcSql = string.IsNullOrWhiteSpace(service) ? "" : "AND service = @Service";
            var lvlSql = string.IsNullOrWhiteSpace(level) ? "" : "AND level = @Level";
            var deleted = await db.ExecuteAsync(
                $"DELETE FROM system_error_logs WHERE 1=1 {dateSql} {svcSql} {lvlSql}",
                new { Service = service?.Trim(), Level = level?.Trim().ToUpperInvariant() });
            return Results.Ok(new { ok = true, deleted });
        }).RequireAuthorization("AdminOnly");

        var evals = app.MapGroup("/api/admin/evaluations").WithTags("Evaluation");

        evals.MapGet("/", async (IDbConnection db, string? range) =>
        {
            var dateSql = BuildDateFilterSql(range);
            var summary = await db.QuerySingleAsync(
                $@"SELECT COUNT(*)::int AS total_sessions,
                          COALESCE(ROUND(AVG(overall_score)), 0)::int AS avg_score,
                          COALESCE(ROUND(AVG(latency_p95_ms)), 0)::int AS avg_latency_ms,
                          COALESCE(SUM(mismatch_count), 0)::int AS total_mismatches
                   FROM ai_session_evaluations
                   WHERE 1=1 {dateSql}");

            var items = await db.QueryAsync(
                $@"SELECT id,
                          call_session_id AS ""callSessionId"",
                          overall_score AS ""overallScore"",
                          stt_score AS ""sttScore"",
                          tool_sync_score AS ""toolSyncScore"",
                          latency_p95_ms AS ""latencyP95Ms"",
                          mismatch_count AS ""mismatchCount"",
                          notes_json::text AS ""notesJson"",
                          created_at AS ""createdAt""
                   FROM ai_session_evaluations
                   WHERE 1=1 {dateSql}
                   ORDER BY created_at DESC
                   LIMIT 200");

            return Results.Ok(new
            {
                summary = new
                {
                    totalSessions = (int)summary.total_sessions,
                    avgScore = (int)summary.avg_score,
                    avgLatencyMs = (int)summary.avg_latency_ms,
                    totalMismatches = (int)summary.total_mismatches
                },
                items
            });
        });

        evals.MapPost("/", async ([FromBody] SessionEvaluationIngestRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.CallSessionId))
                return Results.BadRequest(new { error = "callSessionId is required" });

            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO ai_session_evaluations
                  (call_session_id, overall_score, stt_score, tool_sync_score, latency_p95_ms, mismatch_count, notes_json)
                  VALUES (@CallSessionId, @OverallScore, @SttScore, @ToolSyncScore, @LatencyP95Ms, @MismatchCount, NULLIF(@NotesJson, '')::jsonb)
                  RETURNING id",
                new
                {
                    CallSessionId = req.CallSessionId.Trim(),
                    req.OverallScore,
                    req.SttScore,
                    req.ToolSyncScore,
                    req.LatencyP95Ms,
                    req.MismatchCount,
                    req.NotesJson
                });

            return Results.Ok(new { ok = true, id });
        });
    }
}

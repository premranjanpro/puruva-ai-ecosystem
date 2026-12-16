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
                          stack_trace AS ""stackTrace"",
                          call_session_id AS ""callSessionId"",
                          metadata_json::text AS ""metadataJson"",
                          created_at AS ""createdAt""
                   FROM system_error_logs
                   WHERE 1=1 {dateSql} {svcSql} {lvlSql} {qSql}
                   ORDER BY created_at DESC
                   LIMIT 200",
                new { Service = service?.Trim(), Level = level?.Trim().ToUpperInvariant(), Search = search });

            return Results.Ok(new { items });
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
        });

        logs.MapDelete("/", async (IDbConnection db, string? service, string? level, string? range) =>
        {
            var dateSql = BuildDateFilterSql(range);
            var svcSql = string.IsNullOrWhiteSpace(service) ? "" : "AND service = @Service";
            var lvlSql = string.IsNullOrWhiteSpace(level) ? "" : "AND level = @Level";
            var deleted = await db.ExecuteAsync(
                $"DELETE FROM system_error_logs WHERE 1=1 {dateSql} {svcSql} {lvlSql}",
                new { Service = service?.Trim(), Level = level?.Trim().ToUpperInvariant() });
            return Results.Ok(new { ok = true, deleted });
        });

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

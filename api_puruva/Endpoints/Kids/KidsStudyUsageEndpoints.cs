using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsStudyUsageEndpoints
{
    public sealed record LogStudyUsageRequest(
        string ItemId,
        string? ItemType,
        string? Domain,
        string UserId,
        string TriggerSource,
        string? QuestionOrPrompt,
        int DurationSeconds,
        string? CallSessionId
    );

    private static string BuildDateFilterSql(string? range) =>
        (range ?? "all").ToLowerInvariant() switch
        {
            "7d" => "AND created_at >= NOW() - INTERVAL '7 days'",
            "week" => "AND created_at >= date_trunc('week', NOW())",
            "month" => "AND created_at >= date_trunc('month', NOW())",
            _ => ""
        };

    public static void MapKidsStudyUsageEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/kids/study-usage").WithTags("KidsStudyUsage");

        group.MapPost("/", async ([FromBody] LogStudyUsageRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.ItemId) || string.IsNullOrWhiteSpace(req.UserId))
                return Results.BadRequest(new { error = "itemId and userId are required" });

            var src = (req.TriggerSource ?? "user_manual").Trim().ToLowerInvariant();
            if (src is not ("ai_suggested" or "user_manual" or "user_voice"))
                src = "user_manual";

            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO kids_study_usage_logs
                  (item_id, item_type, domain, user_id, trigger_source, question_or_prompt, duration_seconds, call_session_id)
                  VALUES (@ItemId, @ItemType, @Domain, @UserId, @TriggerSource, @QuestionOrPrompt, @DurationSeconds, @CallSessionId)
                  RETURNING id",
                new
                {
                    ItemId = req.ItemId.Trim(),
                    ItemType = string.IsNullOrWhiteSpace(req.ItemType) ? "study" : req.ItemType.Trim(),
                    Domain = req.Domain?.Trim(),
                    UserId = req.UserId.Trim(),
                    TriggerSource = src,
                    QuestionOrPrompt = req.QuestionOrPrompt?.Trim(),
                    DurationSeconds = Math.Max(0, req.DurationSeconds),
                    CallSessionId = req.CallSessionId?.Trim()
                });

            return Results.Ok(new { ok = true, id });
        });

        group.MapGet("/item/{itemId}", async (string itemId, IDbConnection db) =>
        {
            var counts = await db.QuerySingleAsync(
                @"SELECT
                    COUNT(*) FILTER (WHERE trigger_source = 'ai_suggested')::int AS ai_suggested_count,
                    COUNT(*) FILTER (WHERE trigger_source = 'user_manual')::int AS user_manual_count,
                    COUNT(*) FILTER (WHERE trigger_source = 'user_voice')::int AS user_voice_count,
                    COALESCE(SUM(duration_seconds), 0)::int AS total_duration_seconds
                  FROM kids_study_usage_logs
                  WHERE item_id = @ItemId",
                new { ItemId = itemId });

            var recent = await db.QueryAsync(
                @"SELECT id,
                         item_id AS ""itemId"",
                         item_type AS ""itemType"",
                         domain,
                         user_id AS ""userId"",
                         trigger_source AS ""triggerSource"",
                         question_or_prompt AS ""questionOrPrompt"",
                         duration_seconds AS ""durationSeconds"",
                         call_session_id AS ""callSessionId"",
                         created_at AS ""createdAt""
                  FROM kids_study_usage_logs
                  WHERE item_id = @ItemId
                  ORDER BY created_at DESC
                  LIMIT 20",
                new { ItemId = itemId });

            return Results.Ok(new
            {
                itemId,
                counts = new
                {
                    aiSuggestedCount = (int)counts.ai_suggested_count,
                    userManualCount = (int)counts.user_manual_count,
                    userVoiceCount = (int)counts.user_voice_count,
                    totalDurationSeconds = (int)counts.total_duration_seconds
                },
                recent
            });
        });

        group.MapGet("/reports", async (
            IDbConnection db,
            int page = 1,
            int pageSize = 50,
            string? triggerSource = null,
            string? itemType = null,
            string? range = "all",
            string? q = null) =>
        {
            page = Math.Max(1, page);
            pageSize = Math.Clamp(pageSize, 1, 100);
            var offset = (page - 1) * pageSize;

            var dateSql = BuildDateFilterSql(range);
            var srcSql = string.IsNullOrWhiteSpace(triggerSource) ? "" : "AND trigger_source = @TriggerSource";
            var typeSql = string.IsNullOrWhiteSpace(itemType) ? "" : "AND item_type = @ItemType";
            var search = string.IsNullOrWhiteSpace(q) ? null : $"%{q.Trim()}%";
            var qSql = search is null
                ? ""
                : "AND (item_id ILIKE @Search OR user_id ILIKE @Search OR COALESCE(question_or_prompt,'') ILIKE @Search)";

            var total = await db.ExecuteScalarAsync<int>(
                $"SELECT COUNT(*)::int FROM kids_study_usage_logs WHERE 1=1 {dateSql} {srcSql} {typeSql} {qSql}",
                new { TriggerSource = triggerSource?.Trim(), ItemType = itemType?.Trim(), Search = search });

            var items = await db.QueryAsync(
                $@"SELECT id,
                          item_id AS ""itemId"",
                          item_type AS ""itemType"",
                          domain,
                          user_id AS ""userId"",
                          trigger_source AS ""triggerSource"",
                          question_or_prompt AS ""questionOrPrompt"",
                          duration_seconds AS ""durationSeconds"",
                          call_session_id AS ""callSessionId"",
                          created_at AS ""createdAt""
                   FROM kids_study_usage_logs
                   WHERE 1=1 {dateSql} {srcSql} {typeSql} {qSql}
                   ORDER BY created_at DESC
                   LIMIT @PageSize OFFSET @Offset",
                new
                {
                    TriggerSource = triggerSource?.Trim(),
                    ItemType = itemType?.Trim(),
                    Search = search,
                    PageSize = pageSize,
                    Offset = offset
                });

            return Results.Ok(new
            {
                page,
                pageSize,
                total,
                totalPages = (int)Math.Ceiling(total / (double)pageSize),
                items
            });
        });
    }
}

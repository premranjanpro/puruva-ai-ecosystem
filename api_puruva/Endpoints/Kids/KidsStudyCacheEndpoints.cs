using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsStudyCacheEndpoints
{
    public sealed record UpdateStudyCacheRequest(string AiResponseText);

    public sealed record LookupOrUpsertStudyCacheRequest(
        string UserId,
        string ItemId,
        string? LanguageCode,
        string? AiResponseText
    );

    private static string BuildDateFilterSql(string? range)
    {
        return (range ?? "all").ToLowerInvariant() switch
        {
            "7d" => "AND last_used_at >= NOW() - INTERVAL '7 days'",
            "week" => "AND last_used_at >= date_trunc('week', NOW())",
            "month" => "AND last_used_at >= date_trunc('month', NOW())",
            _ => ""
        };
    }

    public static void MapKidsStudyCacheEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/kids/study-cache").WithTags("KidsStudyCache");

        group.MapGet("/", async (IDbConnection db, string? range, string? q) =>
        {
            var dateSql = BuildDateFilterSql(range);
            var search = string.IsNullOrWhiteSpace(q) ? null : $"%{q.Trim()}%";
            var searchSql = search is null
                ? ""
                : "AND (user_id ILIKE @Search OR item_id ILIKE @Search OR ai_response_text ILIKE @Search)";

            var summarySql = $@"
                SELECT
                    COUNT(*)::int AS total_entries,
                    COALESCE(SUM(times_opened), 0)::int AS total_times_opened,
                    COALESCE(SUM(GREATEST(times_opened - 1, 0)), 0)::int AS llm_calls_saved,
                    COUNT(DISTINCT user_id)::int AS active_users
                FROM kids_user_study_cache
                WHERE 1=1 {dateSql} {searchSql}";

            var summary = await db.QuerySingleAsync(summarySql, new { Search = search });

            var itemsSql = $@"
                SELECT
                    id,
                    user_id AS ""userId"",
                    item_id AS ""itemId"",
                    language_code AS ""languageCode"",
                    ai_response_text AS ""aiResponseText"",
                    times_opened AS ""timesOpened"",
                    last_used_at AS ""lastUsedAt""
                FROM kids_user_study_cache
                WHERE 1=1 {dateSql} {searchSql}
                ORDER BY last_used_at DESC
                LIMIT 200";

            var items = await db.QueryAsync(itemsSql, new { Search = search });

            return Results.Ok(new
            {
                summary = new
                {
                    totalEntries = (int)summary.total_entries,
                    totalTimesOpened = (int)summary.total_times_opened,
                    llmCallsSaved = (int)summary.llm_calls_saved,
                    activeUsers = (int)summary.active_users
                },
                items
            });
        });

        group.MapPut("/{id:int}", async (int id, [FromBody] UpdateStudyCacheRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.AiResponseText))
                return Results.BadRequest(new { error = "aiResponseText is required" });

            var updated = await db.ExecuteAsync(
                @"UPDATE kids_user_study_cache
                  SET ai_response_text = @Text, last_used_at = NOW()
                  WHERE id = @Id",
                new { Id = id, Text = req.AiResponseText.Trim() });

            return updated > 0
                ? Results.Ok(new { ok = true, id })
                : Results.NotFound(new { error = "Cache entry not found" });
        });

        group.MapDelete("/{id:int}", async (int id, IDbConnection db) =>
        {
            var deleted = await db.ExecuteAsync("DELETE FROM kids_user_study_cache WHERE id = @Id", new { Id = id });
            return deleted > 0
                ? Results.Ok(new { ok = true, id })
                : Results.NotFound(new { error = "Cache entry not found" });
        });

        group.MapDelete("/", async (IDbConnection db, string? range, string? q) =>
        {
            var dateSql = BuildDateFilterSql(range);
            var search = string.IsNullOrWhiteSpace(q) ? null : $"%{q.Trim()}%";
            var searchSql = search is null
                ? ""
                : "AND (user_id ILIKE @Search OR item_id ILIKE @Search OR ai_response_text ILIKE @Search)";

            var deleted = await db.ExecuteAsync(
                $"DELETE FROM kids_user_study_cache WHERE 1=1 {dateSql} {searchSql}",
                new { Search = search });

            return Results.Ok(new { ok = true, deleted });
        });

        group.MapPost("/lookup-or-upsert", async ([FromBody] LookupOrUpsertStudyCacheRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.UserId) || string.IsNullOrWhiteSpace(req.ItemId))
                return Results.BadRequest(new { error = "userId and itemId are required" });

            var lang = string.IsNullOrWhiteSpace(req.LanguageCode) ? "hinglish" : req.LanguageCode.Trim();

            if (string.IsNullOrWhiteSpace(req.AiResponseText))
            {
                var row = await db.QuerySingleOrDefaultAsync(
                    @"UPDATE kids_user_study_cache
                      SET times_opened = times_opened + 1, last_used_at = NOW()
                      WHERE user_id = @UserId AND item_id = @ItemId AND language_code = @Lang
                      RETURNING id, ai_response_text AS ""aiResponseText"", times_opened AS ""timesOpened""",
                    new { UserId = req.UserId.Trim(), ItemId = req.ItemId.Trim(), Lang = lang });

                if (row is null)
                    return Results.Ok(new { hit = false });

                return Results.Ok(new
                {
                    hit = true,
                    id = (int)row.id,
                    aiResponseText = (string)row.aiResponseText,
                    timesOpened = (int)row.timesOpened
                });
            }

            var upserted = await db.QuerySingleAsync(
                @"INSERT INTO kids_user_study_cache (user_id, item_id, language_code, ai_response_text, times_opened, last_used_at)
                  VALUES (@UserId, @ItemId, @Lang, @Text, 1, NOW())
                  ON CONFLICT (user_id, item_id, language_code)
                  DO UPDATE SET
                      ai_response_text = EXCLUDED.ai_response_text,
                      times_opened = kids_user_study_cache.times_opened + 1,
                      last_used_at = NOW()
                  RETURNING id, times_opened AS ""timesOpened""",
                new { UserId = req.UserId.Trim(), ItemId = req.ItemId.Trim(), Lang = lang, Text = req.AiResponseText.Trim() });

            return Results.Ok(new
            {
                hit = false,
                saved = true,
                id = (int)upserted.id,
                timesOpened = (int)upserted.timesOpened
            });
        });
    }
}

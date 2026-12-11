using System.Data;
using ApiPuruva.Services;
using Dapper;

namespace PruvaVoice.Api.Endpoints;

public sealed record UpsertSubjectDto(string Id, string Name, string? Icon, int DisplayOrder = 0, bool IsActive = true);
public sealed record UpsertTagDto(string Id, string Slug, string Name, string? Color);
public sealed record UpsertLearningContentDto(
    string Id,
    string Title,
    string SubjectId,
    string? Topic,
    string ActivityType,
    int AgeMin,
    int AgeMax,
    string? ClassLevel,
    string Difficulty,
    string Status,
    string PayloadJson,
    string[]? TagIds
);

public static class LearningCatalogEndpoints
{
    public static void MapLearningCatalogEndpoints(this WebApplication app)
    {
        app.MapGet("/api/admin/learning/subjects", async (IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            var rows = await db.QueryAsync("SELECT * FROM learning_subjects ORDER BY display_order, name");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/learning/subjects", async (UpsertSubjectDto dto, IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            await db.ExecuteAsync(@"
                INSERT INTO learning_subjects (id, name, icon, display_order, is_active)
                VALUES (@Id, @Name, @Icon, @DisplayOrder, @IsActive)
                ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, icon = EXCLUDED.icon, display_order = EXCLUDED.display_order, is_active = EXCLUDED.is_active",
                dto);
            var ver = await LearningCatalogService.BumpCatalogVersionAsync(db);
            return Results.Ok(new { ok = true, catalog_version = ver });
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/admin/learning/tags", async (IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            var rows = await db.QueryAsync("SELECT * FROM learning_tags ORDER BY name");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/learning/tags", async (UpsertTagDto dto, IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            await db.ExecuteAsync(@"
                INSERT INTO learning_tags (id, slug, name, color)
                VALUES (@Id, @Slug, @Name, @Color)
                ON CONFLICT (id) DO UPDATE SET slug = EXCLUDED.slug, name = EXCLUDED.name, color = EXCLUDED.color",
                dto);
            var ver = await LearningCatalogService.BumpCatalogVersionAsync(db);
            return Results.Ok(new { ok = true, catalog_version = ver });
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/admin/learning/content", async (string? subject_id, string? tag_id, string? activity_type, IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            var rows = await db.QueryAsync(@"
                SELECT c.*,
                    COALESCE((SELECT array_agg(t.tag_id) FROM learning_content_tag t WHERE t.content_id = c.id), ARRAY[]::varchar[]) AS tag_ids
                FROM learning_content c
                WHERE (@subject_id IS NULL OR c.subject_id = @subject_id)
                  AND (@activity_type IS NULL OR c.activity_type = @activity_type)
                  AND (@tag_id IS NULL OR EXISTS (SELECT 1 FROM learning_content_tag t WHERE t.content_id = c.id AND t.tag_id = @tag_id))
                ORDER BY c.updated_at DESC",
                new { subject_id, tag_id, activity_type });
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/learning/content", async (UpsertLearningContentDto dto, IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"lc_{Guid.NewGuid():N}"[..14] : dto.Id.Trim();
            var payload = string.IsNullOrWhiteSpace(dto.PayloadJson) ? "{}" : dto.PayloadJson;

            await db.ExecuteAsync(@"
                INSERT INTO learning_content (id, title, subject_id, topic, activity_type, age_min, age_max, class_level, difficulty, status, payload, updated_at)
                VALUES (@id, @Title, @SubjectId, @Topic, @ActivityType, @AgeMin, @AgeMax, @ClassLevel, @Difficulty, @Status, @payload::jsonb, now())
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title,
                    subject_id = EXCLUDED.subject_id,
                    topic = EXCLUDED.topic,
                    activity_type = EXCLUDED.activity_type,
                    age_min = EXCLUDED.age_min,
                    age_max = EXCLUDED.age_max,
                    class_level = EXCLUDED.class_level,
                    difficulty = EXCLUDED.difficulty,
                    status = EXCLUDED.status,
                    payload = EXCLUDED.payload,
                    content_version = learning_content.content_version + 1,
                    updated_at = now()",
                new { id, dto.Title, dto.SubjectId, dto.Topic, dto.ActivityType, dto.AgeMin, dto.AgeMax, dto.ClassLevel, dto.Difficulty, dto.Status, payload });

            await db.ExecuteAsync("DELETE FROM learning_content_tag WHERE content_id = @id", new { id });
            if (dto.TagIds != null)
            {
                foreach (var tid in dto.TagIds.Distinct())
                {
                    await db.ExecuteAsync(
                        "INSERT INTO learning_content_tag (content_id, tag_id) VALUES (@id, @tid) ON CONFLICT DO NOTHING",
                        new { id, tid });
                }
            }

            var ver = await LearningCatalogService.BumpCatalogVersionAsync(db);
            return Results.Ok(new { ok = true, id, catalog_version = ver });
        }).RequireAuthorization("AdminOnly");

        app.MapDelete("/api/admin/learning/content/{id}", async (string id, IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            await db.ExecuteAsync("DELETE FROM learning_content WHERE id = @id", new { id });
            var ver = await LearningCatalogService.BumpCatalogVersionAsync(db);
            return Results.Ok(new { ok = true, deleted = id, catalog_version = ver });
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/kids/learning/manifest", async (IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            var version = await db.ExecuteScalarAsync<long>("SELECT catalog_version FROM learning_catalog_meta WHERE id = 1");
            var subjects = await db.QueryAsync("SELECT * FROM learning_subjects WHERE is_active = TRUE ORDER BY display_order");
            var tags = await db.QueryAsync("SELECT * FROM learning_tags ORDER BY name");
            return Results.Ok(new { catalog_version = version, subjects, tags });
        });

        app.MapGet("/api/kids/learning/sync", async (string? subject, string? tag, int? age, string? class_level, IDbConnection db) =>
        {
            await LearningCatalogService.EnsureCatalogTablesAsync(db);
            var version = await db.ExecuteScalarAsync<long>("SELECT catalog_version FROM learning_catalog_meta WHERE id = 1");
            var items = await db.QueryAsync(@"
                SELECT c.*,
                    COALESCE((SELECT array_agg(t.tag_id) FROM learning_content_tag t WHERE t.content_id = c.id), ARRAY[]::varchar[]) AS tag_ids
                FROM learning_content c
                WHERE c.status = 'published'
                  AND (@subject IS NULL OR c.subject_id = @subject)
                  AND (@age IS NULL OR (c.age_min <= @age AND c.age_max >= @age))
                  AND (@class_level IS NULL OR c.class_level IS NULL OR c.class_level = @class_level)
                  AND (@tag IS NULL OR EXISTS (SELECT 1 FROM learning_content_tag t WHERE t.content_id = c.id AND t.tag_id = @tag))
                ORDER BY c.updated_at DESC",
                new { subject, tag, age, class_level });
            return Results.Ok(new { catalog_version = version, items });
        });
    }
}

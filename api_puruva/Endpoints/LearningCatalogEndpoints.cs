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

        app.MapGet("/api/kids/parent/analytics", async (System.Security.Claims.ClaimsPrincipal cp, IDbConnection db) =>
        {
            var userId = cp.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value
                ?? cp.FindFirst("sub")?.Value;
            if (string.IsNullOrWhiteSpace(userId)) return Results.Unauthorized();

            var summary = await db.QueryFirstOrDefaultAsync(@"
                SELECT
                    COUNT(*) AS total_attempts,
                    SUM(CASE WHEN is_correct THEN 1 ELSE 0 END) AS correct_count,
                    SUM(CASE WHEN NOT is_correct THEN 1 ELSE 0 END) AS incorrect_count,
                    COALESCE(SUM(stars_earned), 0) AS stars_earned
                FROM kids_answer_history
                WHERE user_id = @userId", new { userId });

            return Results.Ok(new { userId, summary });
        }).RequireAuthorization();

        app.MapPost("/api/admin/learning/migrate-legacy", async (IDbConnection db) =>
        {
            var migrated = await LearningCatalogService.MigrateLegacyResourcesAsync(db);
            return Results.Ok(new { ok = true, migrated });
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/kids/parent/weekly-digest", async (System.Security.Claims.ClaimsPrincipal cp, IDbConnection db) =>
        {
            var userId = cp.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value
                ?? cp.FindFirst("sub")?.Value;
            if (string.IsNullOrWhiteSpace(userId)) return Results.Unauthorized();

            var row = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT
                    COUNT(*) AS total_attempts,
                    COALESCE(SUM(CASE WHEN is_correct THEN 1 ELSE 0 END), 0) AS correct_count,
                    COALESCE(SUM(stars_earned), 0) AS stars_earned
                FROM kids_answer_history
                WHERE user_id = @userId AND created_at >= now() - interval '7 days'", new { userId });

            long total = row?.total_attempts ?? 0;
            long correct = row?.correct_count ?? 0;
            long stars = row?.stars_earned ?? 0;
            int accuracy = total > 0 ? (int)Math.Round((correct * 100.0) / total) : 0;
            var digestText = $"This week: {total} questions practiced, {accuracy}% accuracy, {stars} stars earned!";
            return Results.Ok(new { userId, total, correct, accuracy, stars, digestText });
        }).RequireAuthorization();

        app.MapGet("/api/kids/learning/taxonomy", async (string? kind, IDbConnection db) =>
        {
            await EnsureLearningTaxonomyTableAsync(db);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, kind, name, sort_order
                FROM learning_taxonomy_item
                WHERE is_active = TRUE
                  AND (@kind IS NULL OR @kind = '' OR kind = @kind)
                ORDER BY sort_order ASC, name ASC",
                new { kind });
            return Results.Ok(new { success = true, items = rows });
        });

        // Unified Admin Taxonomy CRUD (class, language, course, difficulty)
        app.MapGet("/api/admin/learning/taxonomy", async (string? kind, IDbConnection db) =>
        {
            await EnsureLearningTaxonomyTableAsync(db);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, kind, name, sort_order, is_active
                FROM learning_taxonomy_item
                WHERE (@kind IS NULL OR @kind = '' OR kind = @kind)
                ORDER BY sort_order ASC, name ASC",
                new { kind });
            return Results.Ok(rows);
        });

        app.MapPost("/api/admin/learning/taxonomy", async (LearningTaxonomyUpsertDto dto, IDbConnection db) =>
        {
            await EnsureLearningTaxonomyTableAsync(db);
            if (string.IsNullOrWhiteSpace(dto.Kind) || string.IsNullOrWhiteSpace(dto.Name))
                return Results.BadRequest(new { error = "kind and name are required" });

            var id = string.IsNullOrWhiteSpace(dto.Id)
                ? $"{dto.Kind.Trim().ToLowerInvariant()}_{dto.Name.Trim().ToLowerInvariant().Replace(" ", "_")}"
                : dto.Id.Trim();

            await db.ExecuteAsync(@"
                INSERT INTO learning_taxonomy_item (id, kind, name, sort_order, is_active)
                VALUES (@Id, @Kind, @Name, @SortOrder, TRUE)
                ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, sort_order = EXCLUDED.sort_order, is_active = TRUE",
                new { Id = id, Kind = dto.Kind.Trim().ToLowerInvariant(), Name = dto.Name.Trim(), SortOrder = dto.SortOrder ?? 0 });

            return Results.Ok(new { success = true, id });
        });

        app.MapDelete("/api/admin/learning/taxonomy/{id}", async (string id, IDbConnection db) =>
        {
            await EnsureLearningTaxonomyTableAsync(db);
            await db.ExecuteAsync("DELETE FROM learning_taxonomy_item WHERE id = @id", new { id });
            return Results.Ok(new { success = true });
        });

        // Authoritative Answer Evaluation + Duplicate Reward Prevention
        app.MapPost("/api/kids/learning/submit-answer", async (SubmitKidsAnswerDto dto, System.Security.Claims.ClaimsPrincipal cp, IDbConnection db) =>
        {
            var authUserId = cp.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value
                ?? cp.FindFirst("sub")?.Value;
            var userId = !string.IsNullOrWhiteSpace(authUserId) ? authUserId : dto.UserId;
            if (string.IsNullOrWhiteSpace(userId) || string.IsNullOrWhiteSpace(dto.QuestionId))
                return Results.BadRequest(new { error = "user_id and question_id are required" });

            // Check duplicate submission for same (user_id, question_id, session_id)
            var existingStars = await db.ExecuteScalarAsync<int?>(@"
                SELECT stars_earned FROM kids_answer_history
                WHERE user_id = @userId AND question_id = @questionId
                  AND (@sessionId IS NULL OR session_id = @sessionId)
                  AND is_correct = TRUE
                LIMIT 1",
                new { userId, questionId = dto.QuestionId, sessionId = dto.SessionId });

            int rewardStars = dto.IsCorrect && existingStars == null ? Math.Max(1, dto.RewardStars ?? 5) : 0;

            await db.ExecuteAsync(@"
                INSERT INTO kids_answer_history (user_id, question_id, session_id, answer_text, is_correct, difficulty, input_mode, stars_earned)
                VALUES (@userId, @questionId, @sessionId, @answerText, @isCorrect, @difficulty, @inputMode, @starsEarned)",
                new
                {
                    userId,
                    questionId = dto.QuestionId,
                    sessionId = dto.SessionId,
                    answerText = dto.Answer ?? string.Empty,
                    isCorrect = dto.IsCorrect,
                    difficulty = dto.Difficulty ?? "easy",
                    inputMode = dto.InputMode ?? "text",
                    starsEarned = rewardStars
                });

            return Results.Ok(new
            {
                success = true,
                user_id = userId,
                question_id = dto.QuestionId,
                is_correct = dto.IsCorrect,
                stars_earned = rewardStars,
                duplicate_prevented = dto.IsCorrect && existingStars != null
            });
        });

        // Next Recommended Activity (excludes already completed questions)
        app.MapGet("/api/kids/learning/recommend", async (string? user_id, int? age, string? class_level, string? language, string? subject, IDbConnection db) =>
        {
            var next = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT c.id, c.title, c.subject_id, c.topic, c.age_min, c.age_max, c.class_level,
                       c.languages, c.difficulty, c.activity_type AS content_type, c.payload::text AS body_json,
                       c.content_version
                FROM learning_content c
                WHERE c.status = 'published'
                  AND (@age IS NULL OR (c.age_min <= @age AND c.age_max >= @age))
                  AND (@class_level IS NULL OR @class_level = '' OR c.class_level IS NULL OR c.class_level = @class_level OR c.class_level = 'All')
                  AND (@language IS NULL OR @language = '' OR @language = ANY(c.languages))
                  AND (@subject IS NULL OR @subject = '' OR c.subject_id = @subject)
                  AND (@user_id IS NULL OR NOT EXISTS (
                      SELECT 1 FROM kids_answer_history h
                      WHERE h.user_id = @user_id AND h.question_id = c.id::text AND h.is_correct = TRUE
                  ))
                ORDER BY c.updated_at DESC
                LIMIT 1",
                new { user_id, age, class_level, language, subject });

            return Results.Ok(new { success = true, item = next });
        });

        // Scheduled App Offline Window + Audit Log
        app.MapGet("/api/admin/kids/offline-schedule", async (IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_offline_schedule_log (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    from_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    to_at TIMESTAMPTZ NULL,
                    target_age_group VARCHAR(64) NULL,
                    target_class VARCHAR(64) NULL,
                    target_gender VARCHAR(32) NULL,
                    target_city VARCHAR(120) NULL,
                    reason TEXT NULL,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );");
            var rows = await db.QueryAsync("SELECT * FROM kids_offline_schedule_log ORDER BY created_at DESC LIMIT 100");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/kids/offline-schedule", async (UpsertOfflineScheduleDto dto, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_offline_schedule_log (from_at, to_at, target_age_group, target_class, target_gender, target_city, reason, is_active)
                VALUES (
                    COALESCE(@FromAt, now()), @ToAt,
                    @AgeGroupsCsv, @ClassesCsv, @GendersCsv, @CitiesCsv,
                    @Reason, TRUE
                )",
                new
                {
                    dto.FromAt,
                    dto.ToAt,
                    AgeGroupsCsv = string.Join(",", dto.TargetAgeGroups is { Length: > 0 } ? dto.TargetAgeGroups : ["all"]),
                    ClassesCsv = string.Join(",", dto.TargetClasses is { Length: > 0 } ? dto.TargetClasses : ["all"]),
                    GendersCsv = string.Join(",", dto.TargetGenders is { Length: > 0 } ? dto.TargetGenders : ["all"]),
                    CitiesCsv = string.Join(",", dto.TargetCities is { Length: > 0 } ? dto.TargetCities : ["all"]),
                    dto.Reason
                });
            return Results.Ok(new { ok = true });
        }).RequireAuthorization("AdminOnly");

        // Targeted & Scheduled Notifications
        app.MapGet("/api/admin/kids/targeted-notifications", async (IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_targeted_notifications (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    title VARCHAR(200) NOT NULL,
                    body TEXT NOT NULL,
                    send_mode VARCHAR(32) NOT NULL DEFAULT 'instant',
                    scheduled_at TIMESTAMPTZ NULL,
                    visible_from TIMESTAMPTZ NULL,
                    visible_to TIMESTAMPTZ NULL,
                    target_age_group VARCHAR(64) NULL,
                    target_class VARCHAR(64) NULL,
                    target_gender VARCHAR(32) NULL,
                    target_city VARCHAR(120) NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );");
            var rows = await db.QueryAsync("SELECT * FROM kids_targeted_notifications ORDER BY created_at DESC LIMIT 100");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/kids/targeted-notifications", async (UpsertTargetedNotificationDto dto, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_targeted_notifications (title, body, send_mode, scheduled_at, visible_from, visible_to, target_age_group, target_class, target_gender, target_city)
                VALUES (
                    @Title, @Body, COALESCE(@SendMode, 'instant'), @ScheduledAt, @VisibleFrom, @VisibleTo,
                    @AgeGroupsCsv, @ClassesCsv, @GendersCsv, @CitiesCsv
                )",
                new
                {
                    dto.Title,
                    dto.Body,
                    dto.SendMode,
                    dto.ScheduledAt,
                    dto.VisibleFrom,
                    dto.VisibleTo,
                    AgeGroupsCsv = string.Join(",", dto.TargetAgeGroups is { Length: > 0 } ? dto.TargetAgeGroups : ["all"]),
                    ClassesCsv = string.Join(",", dto.TargetClasses is { Length: > 0 } ? dto.TargetClasses : ["all"]),
                    GendersCsv = string.Join(",", dto.TargetGenders is { Length: > 0 } ? dto.TargetGenders : ["all"]),
                    CitiesCsv = string.Join(",", dto.TargetCities is { Length: > 0 } ? dto.TargetCities : ["all"])
                });
            return Results.Ok(new { ok = true });
        }).RequireAuthorization("AdminOnly");
    }

    private static async Task EnsureLearningTaxonomyTableAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS learning_taxonomy_item (
                id VARCHAR(128) PRIMARY KEY,
                kind VARCHAR(32) NOT NULL,
                name VARCHAR(128) NOT NULL,
                sort_order INT NOT NULL DEFAULT 0,
                is_active BOOLEAN NOT NULL DEFAULT TRUE
            );");

        var count = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM learning_taxonomy_item");
        if (count == 0)
        {
            await db.ExecuteAsync(@"
                INSERT INTO learning_taxonomy_item (id, kind, name, sort_order, is_active) VALUES
                ('class_nursery', 'class', 'Nursery', 1, TRUE),
                ('class_lkg', 'class', 'LKG', 2, TRUE),
                ('class_ukg', 'class', 'UKG', 3, TRUE),
                ('class_1', 'class', 'Class 1', 4, TRUE),
                ('class_2', 'class', 'Class 2', 5, TRUE),
                ('class_3', 'class', 'Class 3', 6, TRUE),
                ('lang_english', 'language', 'English', 1, TRUE),
                ('lang_hindi', 'language', 'Hindi', 2, TRUE),
                ('lang_hinglish', 'language', 'Hinglish', 3, TRUE),
                ('diff_easy', 'difficulty', 'easy', 1, TRUE),
                ('diff_medium', 'difficulty', 'medium', 2, TRUE),
                ('diff_hard', 'difficulty', 'hard', 3, TRUE)
                ON CONFLICT (id) DO NOTHING;");
        }
    }
}

public sealed record UpsertOfflineScheduleDto(
    DateTimeOffset? FromAt,
    DateTimeOffset? ToAt,
    string[]? TargetAgeGroups,
    string[]? TargetClasses,
    string[]? TargetGenders,
    string[]? TargetCities,
    string? Reason
);

public sealed record UpsertTargetedNotificationDto(
    string Title,
    string Body,
    string? SendMode,
    DateTimeOffset? ScheduledAt,
    DateTimeOffset? VisibleFrom,
    DateTimeOffset? VisibleTo,
    string[]? TargetAgeGroups,
    string[]? TargetClasses,
    string[]? TargetGenders,
    string[]? TargetCities
);

public sealed record SubmitKidsAnswerDto(
    string? UserId,
    string QuestionId,
    string? SessionId,
    string? Answer,
    bool IsCorrect,
    string? Difficulty,
    string? InputMode,
    int? RewardStars
);

public sealed record LearningTaxonomyUpsertDto(
    string? Id,
    string Kind,
    string Name,
    int? SortOrder
);

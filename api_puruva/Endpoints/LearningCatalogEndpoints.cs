using System.Data;
using Dapper;
using PruvaVoice.Api.Endpoints.Kids;

namespace PruvaVoice.Api.Endpoints;

public static class LearningCatalogEndpoints
{
    public static void MapLearningCatalogEndpoints(this WebApplication app)
    {
        // Legacy route aliases transparently backed by the clean 3-Layer tables
        app.MapGet("/api/admin/learning/subjects", async (IDbConnection db) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var rows = await db.QueryAsync("SELECT id, name_en AS name, icon_emoji AS icon, sort_order AS display_order, is_active FROM kids_subject ORDER BY sort_order, name_en");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/admin/learning/tags", async (IDbConnection db) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var rows = await db.QueryAsync("SELECT id, slug, label AS name, color_hex AS color FROM kids_tag ORDER BY label");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/kids/learning/taxonomy", async (string? kind, IDbConnection db) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var k = (kind ?? "").Trim().ToLowerInvariant();
            object rows = k switch
            {
                "class" => await db.QueryAsync("SELECT id, 'class' AS kind, class_label AS name, sort_order FROM kids_age_group WHERE is_active = TRUE ORDER BY sort_order"),
                "language" => await db.QueryAsync("SELECT code AS id, 'language' AS kind, name, sort_order FROM kids_language WHERE is_active = TRUE ORDER BY sort_order"),
                "difficulty" => await db.QueryAsync("SELECT code AS id, 'difficulty' AS kind, label AS name, level_order AS sort_order FROM kids_difficulty WHERE is_active = TRUE ORDER BY level_order"),
                _ => await db.QueryAsync("SELECT id, 'category' AS kind, name_en AS name, sort_order FROM kids_category WHERE is_active = TRUE ORDER BY sort_order")
            };
            return Results.Ok(new { success = true, items = rows });
        });

        app.MapGet("/api/kids/learning/weekly-digest", async (string userId, IDbConnection db) =>
        {
            var since = DateTimeOffset.UtcNow.AddDays(-7);
            var row = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT COUNT(*)::int AS total_answered,
                       COALESCE(SUM(CASE WHEN is_correct THEN 1 ELSE 0 END), 0)::int AS correct_count,
                       COALESCE(SUM(stars_earned), 0)::bigint AS stars_earned
                FROM kids_answer_history
                WHERE user_id = @userId AND created_at >= @since",
                new { userId, since });

            int total = row?.total_answered ?? 0;
            int correct = row?.correct_count ?? 0;
            long stars = row?.stars_earned ?? 0;
            int accuracy = total > 0 ? (int)Math.Round((correct * 100.0) / total) : 0;
            return Results.Ok(new { userId, total, correct, accuracy, stars, digestText = $"This week: {total} questions practiced, {accuracy}% accuracy, {stars} stars earned!" });
        }).RequireAuthorization();

        app.MapPost("/api/kids/learning/submit-answer", async (SubmitKidsAnswerDto dto, ClaimsPrincipal cp, IDbConnection db) =>
        {
            var authUserId = cp.FindFirst(ClaimTypes.NameIdentifier)?.Value ?? cp.FindFirst("sub")?.Value;
            var userId = !string.IsNullOrWhiteSpace(authUserId) ? authUserId : dto.UserId;
            if (string.IsNullOrWhiteSpace(userId) || string.IsNullOrWhiteSpace(dto.QuestionId))
                return Results.BadRequest(new { error = "user_id and question_id are required" });

            var existingStars = await db.ExecuteScalarAsync<int?>(@"
                SELECT stars_earned FROM kids_answer_history
                WHERE user_id = @userId AND question_id = @questionId
                  AND (@sessionId IS NULL OR session_id = @sessionId)
                  AND is_correct = TRUE LIMIT 1",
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

            return Results.Ok(new { success = true, user_id = userId, question_id = dto.QuestionId, is_correct = dto.IsCorrect, stars_earned = rewardStars, duplicate_prevented = dto.IsCorrect && existingStars != null });
        });

        app.MapGet("/api/kids/learning/recommend", async (string? user_id, int? age, string? language, string? subject, IDbConnection db) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var next = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT s.id, s.title_en AS title, s.subject_id, s.item_type AS content_type, s.age_min, s.age_max,
                       s.language_code, s.difficulty, s.reward_stars
                FROM kids_study_item s
                WHERE s.is_active = TRUE
                  AND (@age IS NULL OR (s.age_min <= @age AND s.age_max >= @age))
                  AND (@language IS NULL OR @language = '' OR s.language_code = @language OR s.language_code = 'bilingual')
                  AND (@subject IS NULL OR @subject = '' OR s.subject_id = @subject)
                  AND (@user_id IS NULL OR NOT EXISTS (
                      SELECT 1 FROM kids_answer_history h
                      WHERE h.user_id = @user_id AND h.question_id = s.id AND h.is_correct = TRUE
                  ))
                ORDER BY s.sort_order ASC LIMIT 1",
                new { user_id, age, language, subject });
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
            return Results.Ok(await db.QueryAsync("SELECT * FROM kids_offline_schedule_log ORDER BY created_at DESC LIMIT 100"));
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/kids/offline-schedule", async (UpsertOfflineScheduleDto dto, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_offline_schedule_log (from_at, to_at, target_age_group, target_class, target_gender, target_city, reason, is_active)
                VALUES (COALESCE(@FromAt, now()), @ToAt, @AgeGroupsCsv, @ClassesCsv, @GendersCsv, @CitiesCsv, @Reason, TRUE)",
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

        // Targeted Notifications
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
            return Results.Ok(await db.QueryAsync("SELECT * FROM kids_targeted_notifications ORDER BY created_at DESC LIMIT 100"));
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/kids/targeted-notifications", async (UpsertTargetedNotificationDto dto, IDbConnection db) =>
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_targeted_notifications (title, body, send_mode, scheduled_at, visible_from, visible_to, target_age_group, target_class, target_gender, target_city)
                VALUES (@Title, @Body, COALESCE(@SendMode, 'instant'), @ScheduledAt, @VisibleFrom, @VisibleTo, @AgeGroupsCsv, @ClassesCsv, @GendersCsv, @CitiesCsv)",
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
}

public sealed record UpsertOfflineScheduleDto(DateTimeOffset? FromAt, DateTimeOffset? ToAt, string[]? TargetAgeGroups, string[]? TargetClasses, string[]? TargetGenders, string[]? TargetCities, string? Reason);
public sealed record UpsertTargetedNotificationDto(string Title, string Body, string? SendMode, DateTimeOffset? ScheduledAt, DateTimeOffset? VisibleFrom, DateTimeOffset? VisibleTo, string[]? TargetAgeGroups, string[]? TargetClasses, string[]? TargetGenders, string[]? TargetCities);
public sealed record SubmitKidsAnswerDto(string? UserId, string QuestionId, string? SessionId, string? Answer, bool IsCorrect, string? Difficulty, string? InputMode, int? RewardStars);

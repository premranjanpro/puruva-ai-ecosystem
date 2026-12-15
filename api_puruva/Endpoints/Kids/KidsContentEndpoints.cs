using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Caching.Memory;
using PruvaVoice.Api.Services;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsContentEndpoints
{
    public static void MapKidsContentEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // Adventure Worlds (public versioned sync + admin CRUD)
        app.MapGet("/api/kids/adventures", async (string? version, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureAdventureWorldsSeededAsync(db);
            var currentVersion = await KidsSchemaSeeder.ComputeAdventureWorldsVersionAsync(db);
            if (!string.IsNullOrWhiteSpace(version) && string.Equals(version, currentVersion, StringComparison.Ordinal))
            {
                return Results.Ok(new { success = true, up_to_date = true, version = currentVersion });
            }

            var adventures = await db.QueryAsync<dynamic>(@"
                SELECT id, title, title_hi, description, emoji, image_url, color_hex,
                       difficulty, age_range, estimated_minutes, scene_file,
                       sort_order, is_active, is_godot_enabled, updated_at
                FROM kids_adventure_world
                WHERE is_active = TRUE
                ORDER BY sort_order ASC, title ASC");

            return Results.Ok(new { success = true, up_to_date = false, version = currentVersion, adventures });
        });

        admin.MapGet("/api/admin/kids/adventures", async (IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureAdventureWorldsSeededAsync(db);
            var currentVersion = await KidsSchemaSeeder.ComputeAdventureWorldsVersionAsync(db);
            var adventures = await db.QueryAsync<dynamic>(@"
                SELECT id, title, title_hi, description, emoji, image_url, color_hex,
                       difficulty, age_range, estimated_minutes, scene_file,
                       sort_order, is_active, is_godot_enabled, updated_at
                FROM kids_adventure_world
                ORDER BY sort_order ASC, title ASC");
            return Results.Ok(new { success = true, version = currentVersion, adventures });
        });

        admin.MapPost("/api/admin/kids/adventures", async (UpsertKidsAdventureDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureAdventureWorldsSeededAsync(db);
            var id = (dto.Id ?? "").Trim();
            if (string.IsNullOrWhiteSpace(id))
                return Results.BadRequest(new { success = false, error = "id is required" });

            await db.ExecuteAsync(@"
                INSERT INTO kids_adventure_world
                    (id, title, title_hi, description, emoji, image_url, color_hex,
                     difficulty, age_range, estimated_minutes, scene_file, sort_order, is_active, is_godot_enabled, updated_at)
                VALUES
                    (@Id, @Title, @TitleHi, @Description, @Emoji, @ImageUrl, @ColorHex,
                     @Difficulty, @AgeRange, @EstimatedMinutes, @SceneFile, @SortOrder, @IsActive, @IsGodotEnabled, now())
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title,
                    title_hi = EXCLUDED.title_hi,
                    description = EXCLUDED.description,
                    emoji = EXCLUDED.emoji,
                    image_url = EXCLUDED.image_url,
                    color_hex = EXCLUDED.color_hex,
                    difficulty = EXCLUDED.difficulty,
                    age_range = EXCLUDED.age_range,
                    estimated_minutes = EXCLUDED.estimated_minutes,
                    scene_file = EXCLUDED.scene_file,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active,
                    is_godot_enabled = EXCLUDED.is_godot_enabled,
                    updated_at = now()",
                new
                {
                    Id = id,
                    Title = dto.Title ?? id,
                    TitleHi = dto.TitleHi ?? "",
                    Description = dto.Description ?? "",
                    Emoji = string.IsNullOrWhiteSpace(dto.Emoji) ? "🌟" : dto.Emoji,
                    ImageUrl = dto.ImageUrl ?? "",
                    ColorHex = string.IsNullOrWhiteSpace(dto.ColorHex) ? "#10B981" : dto.ColorHex,
                    Difficulty = string.IsNullOrWhiteSpace(dto.Difficulty) ? "Easy" : dto.Difficulty,
                    AgeRange = string.IsNullOrWhiteSpace(dto.AgeRange) ? "4-12 yrs" : dto.AgeRange,
                    EstimatedMinutes = dto.EstimatedMinutes > 0 ? dto.EstimatedMinutes : 10,
                    SceneFile = dto.SceneFile ?? "",
                    SortOrder = dto.SortOrder,
                    IsActive = dto.IsActive ?? true,
                    IsGodotEnabled = dto.IsGodotEnabled ?? true
                });

            var version = await KidsSchemaSeeder.ComputeAdventureWorldsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapPut("/api/admin/kids/adventures/{id}", async (string id, UpsertKidsAdventureDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureAdventureWorldsSeededAsync(db);
            var rows = await db.ExecuteAsync(@"
                UPDATE kids_adventure_world
                SET title = COALESCE(@Title, title),
                    title_hi = COALESCE(@TitleHi, title_hi),
                    description = COALESCE(@Description, description),
                    emoji = COALESCE(@Emoji, emoji),
                    image_url = COALESCE(@ImageUrl, image_url),
                    color_hex = COALESCE(@ColorHex, color_hex),
                    difficulty = COALESCE(@Difficulty, difficulty),
                    age_range = COALESCE(@AgeRange, age_range),
                    estimated_minutes = CASE WHEN @EstimatedMinutes > 0 THEN @EstimatedMinutes ELSE estimated_minutes END,
                    scene_file = COALESCE(@SceneFile, scene_file),
                    sort_order = CASE WHEN @SortOrder >= 0 THEN @SortOrder ELSE sort_order END,
                    is_active = COALESCE(@IsActive, is_active),
                    is_godot_enabled = COALESCE(@IsGodotEnabled, is_godot_enabled),
                    updated_at = now()
                WHERE id = @Id",
                new
                {
                    Id = id,
                    dto.Title,
                    dto.TitleHi,
                    dto.Description,
                    dto.Emoji,
                    dto.ImageUrl,
                    dto.ColorHex,
                    dto.Difficulty,
                    dto.AgeRange,
                    dto.EstimatedMinutes,
                    dto.SceneFile,
                    dto.SortOrder,
                    dto.IsActive,
                    dto.IsGodotEnabled
                });

            if (rows == 0)
                return Results.NotFound(new { success = false, error = "Adventure not found" });

            var version = await KidsSchemaSeeder.ComputeAdventureWorldsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapPost("/api/admin/kids/adventures/reorder", async (ReorderKidsAdventuresDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureAdventureWorldsSeededAsync(db);
            if (dto.Items != null)
            {
                foreach (var item in dto.Items)
                {
                    await db.ExecuteAsync(
                        "UPDATE kids_adventure_world SET sort_order = @SortOrder, updated_at = now() WHERE id = @Id",
                        new { item.Id, item.SortOrder });
                }
            }
            var version = await KidsSchemaSeeder.ComputeAdventureWorldsVersionAsync(db);
            return Results.Ok(new { success = true, version });
        });

        // Versioned Delta-Sync for ALL Kids Content (3-Layer Typed Tables -> Unified Sync Bundle)
        app.MapGet("/api/kids/content/sync", async (string? version, int? age, string? class_level, string? subject_id, string? course_id, string? language_code, IDbConnection db, IMemoryCache cache, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var currentVersion = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            if (!string.IsNullOrWhiteSpace(version) && string.Equals(version, currentVersion, StringComparison.Ordinal))
            {
                return Results.Ok(new { success = true, up_to_date = true, version = currentVersion });
            }

            var cacheKey = $"kids_sync_v3:{currentVersion}:{age?.ToString() ?? "all"}:{class_level ?? "all"}:{subject_id ?? "all"}:{course_id ?? "all"}:{language_code ?? "all"}";
            if (cache.TryGetValue(cacheKey, out object? cachedPayload) && cachedPayload != null)
            {
                return Results.Ok(cachedPayload);
            }

            string filterSql = @"
                AND s.is_active = TRUE
                AND (@Age IS NULL OR (s.age_min <= @Age AND s.age_max >= @Age))
                AND (@Subj IS NULL OR @Subj = '' OR s.subject_id = @Subj)
                AND (@Course IS NULL OR @Course = '' OR s.course_id = @Course)
                AND (@Lang IS NULL OR @Lang = '' OR s.language_code = @Lang OR s.language_code = 'bilingual')
                AND (@ClassLevel IS NULL OR @ClassLevel = '' OR EXISTS (SELECT 1 FROM kids_age_group ag WHERE ag.id = s.age_group_id AND ag.class_label ILIKE '%' || @ClassLevel || '%'))";
            var fArgs = new { Age = age, ClassLevel = class_level, Subj = subject_id, Course = course_id, Lang = language_code };

            var questions = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, 'question' AS resource_type, COALESCE(c.name_en, 'GK') AS category, s.group_key, s.group_name,
                       s.subject_id, s.category_id, s.age_group_id, s.age_min, s.age_max, s.difficulty, s.language_code AS language, s.course_id,
                       s.title_en AS title, q.question_text AS prompt_text, q.options_json::text AS options_json,
                       q.option_images_json::text AS option_images_json, q.accepted_answers_json::text AS accepted_answers_json,
                       q.correct_index, q.hint_text, q.explanation, q.image_url, s.emoji, s.reward_stars, s.world_tag, s.sort_order
                FROM kids_study_item s JOIN kids_quiz_detail q ON q.item_id = s.id
                LEFT JOIN kids_category c ON c.id = s.category_id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var puzzles = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, 'puzzle' AS resource_type, COALESCE(c.name_en, 'Puzzles') AS category, s.group_key, s.group_name,
                       s.age_min, s.age_max, s.difficulty, s.language_code AS language, s.title_en AS title,
                       p.puzzle_type, p.prompt_text, p.config_json::text AS puzzle_config_json, p.hint_text, p.explanation, p.image_url,
                       s.emoji, s.reward_stars, s.sort_order
                FROM kids_study_item s JOIN kids_puzzle_detail p ON p.item_id = s.id
                LEFT JOIN kids_category c ON c.id = s.category_id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var storyRows = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, 'story' AS resource_type, 'Stories' AS category, s.group_key, s.group_name,
                       s.age_min, s.age_max, s.difficulty, s.language_code AS language, s.title_en AS title, s.title_hi,
                       st.summary_text AS story_content, st.moral_text, st.cover_image_url AS image_url, st.narrator_hint AS ai_persona_hint,
                       s.emoji, s.reward_stars, s.sort_order
                FROM kids_study_item s JOIN kids_story_detail st ON st.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();
            var sceneMap = (await db.QueryAsync<dynamic>("SELECT * FROM kids_story_scene ORDER BY story_item_id, scene_order ASC"))
                .GroupBy(sc => (string)sc.story_item_id).ToDictionary(g => g.Key, g => g.ToList());
            var stories = storyRows.Select(st =>
            {
                var d = new Dictionary<string, object>((IDictionary<string, object>)st);
                var scList = sceneMap.TryGetValue((string)st.id, out var l) ? l : new List<dynamic>();
                d["scenes"] = scList;
                d["screens_json"] = System.Text.Json.JsonSerializer.Serialize(scList);
                return d;
            }).ToList();

            var alphabets = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.title_en AS title, a.letter, a.word_en, a.word_hi, a.phonics_sound, a.example_sentence AS explanation,
                       a.trace_path, a.image_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_alphabet_detail a ON a.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var varnamala = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.title_en AS title, v.letter, v.group_kind, v.word_hi, v.roman, v.pronunciation_tip AS explanation,
                       v.trace_path, v.image_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_varnamala_detail v ON v.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var counting = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en AS title, c.num_value, c.word_en, c.word_hi, c.roman, c.emoji_visual, s.sort_order
                FROM kids_study_item s JOIN kids_counting_detail c ON c.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY c.num_value ASC", fArgs)).ToList();

            var mathsTables = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.title_en AS title, s.title_hi, m.table_number, m.steps_json::text AS steps_json, m.hinglish_chant, s.difficulty, s.sort_order
                FROM kids_study_item s JOIN kids_maths_table_detail m ON m.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY m.table_number ASC", fArgs)).ToList();

            var calAll = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en AS title, s.title_hi, c.calendar_kind, c.order_no,
                       c.name_en, c.name_hi, c.roman, c.spelling, c.days_count, c.season, c.tip, c.image_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_calendar_detail c ON c.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY c.order_no ASC, s.sort_order ASC", fArgs)).ToList();
            var weekdays = calAll.Where(x => (string)x.calendar_kind == "weekday").ToList();
            var months = calAll.Where(x => (string)x.calendar_kind == "month").ToList();

            var clockTime = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en AS title, s.difficulty, c.stage_level, c.hour, c.minute,
                       c.show_seconds, c.rule_hi, c.rule_en, c.speech_script, c.svg_url AS image_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_clock_detail c ON c.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var habits = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en AS title, h.topic_key, h.good_action_en, h.good_action_hi,
                       h.bad_action_en, h.bad_action_hi, h.moral_tip, h.image_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_habit_detail h ON h.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var dailyQuotes = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, q.day_number, q.date_label, q.quote_en, q.quote_hi, q.author, q.theme, q.kid_takeaway, s.reward_stars
                FROM kids_study_item s JOIN kids_quote_detail q ON q.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY q.day_number ASC", fArgs)).ToList();

            var rhymes = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en AS title, r.language_tag, r.lyrics_lines_json::text AS lyrics_lines_json, r.tune_hint, r.audio_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_rhyme_detail r ON r.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var places = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, p.place_name, p.city_state, p.country, p.fun_fact_hi, p.fun_fact_en, p.gallery_json::text AS gallery_json, p.image_url, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_place_detail p ON p.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var readingWords = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, r.language_tag, r.curriculum_tier, r.vowel_group, r.word, r.syllables, r.phonetic_tip, r.hindi_meaning, r.example_sentence, r.image_url, s.difficulty
                FROM kids_study_item s JOIN kids_reading_detail r ON r.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var curiosity = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, c.item_subtype, c.topic_tag, c.question_prompt, c.answer_text, c.hint_text, c.fun_fact, c.extra_json::text AS extra_json, c.image_url, s.emoji
                FROM kids_study_item s JOIN kids_curiosity_detail c ON c.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var sketchRows = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en, s.title_hi, s.difficulty, s.emoji, s.reward_stars,
                       d.svg_url, d.view_box, d.default_mode, d.allowed_modes_json::text AS allowed_modes_json
                FROM kids_study_item s JOIN kids_drawing_detail d ON d.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();
            var regionMap = (await db.QueryAsync<dynamic>("SELECT * FROM kids_drawing_region ORDER BY sketch_item_id, step_order ASC"))
                .GroupBy(r => (string)r.sketch_item_id).ToDictionary(g => g.Key, g => g.ToList());
            var drawingSketches = sketchRows.Select(sk =>
            {
                var d = new Dictionary<string, object>((IDictionary<string, object>)sk);
                d["regions"] = regionMap.TryGetValue((string)sk.id, out var l) ? l : new List<dynamic>();
                return d;
            }).ToList();

            var mediaRows = (await db.QueryAsync<dynamic>($@"
                SELECT s.id, s.group_key, s.group_name, s.title_en AS title, s.title_hi, m.media_subtype, m.media_url, m.config_json::text AS config_json, s.emoji, s.sort_order
                FROM kids_study_item s JOIN kids_media_detail m ON m.item_id = s.id
                WHERE 1=1 {filterSql} ORDER BY s.sort_order ASC", fArgs)).ToList();

            var keywordRoutes = (await db.QueryAsync<dynamic>(@"
                SELECT keyword, normalized_keyword, intent_hint, target_item_id, target_type, target_table, priority, language_code
                FROM kids_keyword_route WHERE is_active = TRUE ORDER BY priority DESC")).ToList();

            var ageGroups = (await db.QueryAsync<dynamic>("SELECT * FROM kids_age_group WHERE is_active = TRUE ORDER BY sort_order ASC, age_min ASC")).ToList();
            var subjects = (await db.QueryAsync<dynamic>("SELECT * FROM kids_subject WHERE is_active = TRUE ORDER BY sort_order ASC")).ToList();
            var categories = (await db.QueryAsync<dynamic>("SELECT * FROM kids_category WHERE is_active = TRUE ORDER BY sort_order ASC")).ToList();
            var courses = (await db.QueryAsync<dynamic>("SELECT * FROM kids_course WHERE is_active = TRUE ORDER BY sort_order ASC")).ToList();
            var notifications = (await db.QueryAsync<dynamic>(@"
                SELECT id, title, body, category, class_level, age_min, age_max, emoji, image_url, action_type, action_target, is_active, created_at, updated_at
                FROM kids_notification
                WHERE is_active = TRUE AND (@Age IS NULL OR (age_min <= @Age AND age_max >= @Age))
                ORDER BY created_at DESC LIMIT 30", new { Age = age })).ToList();

            var payload = new
            {
                success = true,
                up_to_date = false,
                version = currentVersion,
                age_groups = ageGroups,
                taxonomy = new { subjects, categories, age_groups = ageGroups, courses },
                questions,
                puzzles,
                stories,
                alphabets,
                varnamala,
                counting,
                maths_tables = mathsTables,
                weekdays,
                months,
                clock_time = clockTime,
                habits,
                daily_quotes = dailyQuotes,
                rhymes,
                places,
                reading_words = readingWords,
                curiosity,
                drawing_sketches = drawingSketches,
                videos = mediaRows.Where(m => (string)m.media_subtype == "video").ToList(),
                instruments = mediaRows.Where(m => (string)m.media_subtype == "instrument").ToList(),
                flashcards = mediaRows.Where(m => (string)m.media_subtype == "flashcard").ToList(),
                quests = mediaRows.Where(m => (string)m.media_subtype == "quest").ToList(),
                mystery_boxes = mediaRows.Where(m => (string)m.media_subtype == "mystery_box").ToList(),
                keyword_routes = keywordRoutes,
                courses,
                notifications
            };
            cache.Set(cacheKey, payload, TimeSpan.FromMinutes(10));
            return Results.Ok(payload);
        });

        // Legacy Compatibility Endpoint (/api/admin/kids/resources -> delegates cleanly to kids_study_item summary)
        admin.MapGet("/api/admin/kids/resources", async (string? type, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            var items = await db.QueryAsync<dynamic>(@"
                SELECT s.id, s.item_type AS resource_type, COALESCE(c.name_en, 'GK') AS category, s.group_key, s.group_name,
                       s.age_group_id, s.age_min, s.age_max, s.language_code AS language, s.difficulty,
                       s.title_en AS title, s.emoji, s.reward_stars, s.world_tag, s.sort_order, s.is_active, s.updated_at
                FROM kids_study_item s
                LEFT JOIN kids_category c ON c.id = s.category_id
                WHERE (@Type IS NULL OR @Type = '' OR s.item_type = @Type)
                ORDER BY s.item_type ASC, s.sort_order ASC",
                new { Type = type });
            return Results.Ok(new { success = true, version, resources = items });
        });

        admin.MapDelete("/api/admin/kids/resources/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_study_item WHERE id = @Id", new { Id = id });
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // Admin: Notifications CRUD
        admin.MapGet("/api/admin/kids/notifications", async (IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var version = await KidsSchemaSeeder.ComputeKidsContentVersionAsync(db);
            var items = await db.QueryAsync<dynamic>(@"
                SELECT id, title, body, category, class_level, age_min, age_max,
                       emoji, image_url, action_type, action_target, is_active, created_at, updated_at
                FROM kids_notification
                ORDER BY created_at DESC");
            return Results.Ok(new { success = true, version, notifications = items });
        });

        admin.MapPost("/api/admin/kids/notifications", async (UpsertKidsNotificationDto dto, IDbConnection db, FcmService fcm) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"notif_{Guid.NewGuid().ToString("N")[..8]}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_notification
                    (id, title, body, category, class_level, age_min, age_max,
                     emoji, image_url, action_type, action_target, is_active, updated_at)
                VALUES
                    (@Id, @Title, @Body, @Category, @ClassLevel, @AgeMin, @AgeMax,
                     @Emoji, @ImageUrl, @ActionType, @ActionTarget, @IsActive, now())
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title,
                    body = EXCLUDED.body,
                    category = EXCLUDED.category,
                    class_level = EXCLUDED.class_level,
                    age_min = EXCLUDED.age_min,
                    age_max = EXCLUDED.age_max,
                    emoji = EXCLUDED.emoji,
                    image_url = EXCLUDED.image_url,
                    action_type = EXCLUDED.action_type,
                    action_target = EXCLUDED.action_target,
                    is_active = EXCLUDED.is_active,
                    updated_at = now()",
                new
                {
                    Id = id,
                    Title = dto.Title ?? "Puruva Update!",
                    Body = dto.Body ?? "",
                    Category = string.IsNullOrWhiteSpace(dto.Category) ? "Daily Quest" : dto.Category.Trim(),
                    ClassLevel = string.IsNullOrWhiteSpace(dto.ClassLevel) ? "All" : dto.ClassLevel.Trim(),
                    AgeMin = dto.AgeMin > 0 ? dto.AgeMin : 3,
                    AgeMax = dto.AgeMax >= dto.AgeMin && dto.AgeMax > 0 ? dto.AgeMax : 12,
                    Emoji = string.IsNullOrWhiteSpace(dto.Emoji) ? "🔔" : dto.Emoji.Trim(),
                    ImageUrl = dto.ImageUrl ?? "",
                    ActionType = string.IsNullOrWhiteSpace(dto.ActionType) ? "open_dashboard" : dto.ActionType.Trim(),
                    ActionTarget = dto.ActionTarget ?? "",
                    IsActive = dto.IsActive ?? true
                });

            if (dto.SendPush == true)
            {
                try
                {
                    var tokens = await db.QueryAsync<string>(
                        "SELECT DISTINCT fcm_token FROM user_device WHERE fcm_token IS NOT NULL AND fcm_token <> '' LIMIT 100");
                    var pushData = new Dictionary<string, string>
                    {
                        ["type"] = "kids_notification",
                        ["action_type"] = dto.ActionType ?? "open_dashboard",
                        ["action_target"] = dto.ActionTarget ?? ""
                    };
                    foreach (var tok in tokens)
                    {
                        await fcm.SendNotificationAsync(db, tok, dto.Title ?? "Puruva Kids!", dto.Body ?? "", dto.ImageUrl, pushData);
                    }
                }
                catch { /* Non-fatal if Firebase not configured locally */ }
            }

            var version = await KidsSchemaSeeder.ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapPut("/api/admin/kids/notifications/{id}", async (string id, UpsertKidsNotificationDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var rows = await db.ExecuteAsync(@"
                UPDATE kids_notification
                SET title = COALESCE(@Title, title),
                    body = COALESCE(@Body, body),
                    category = COALESCE(NULLIF(@Category, ''), category),
                    class_level = COALESCE(NULLIF(@ClassLevel, ''), class_level),
                    age_min = CASE WHEN @AgeMin > 0 THEN @AgeMin ELSE age_min END,
                    age_max = CASE WHEN @AgeMax > 0 THEN @AgeMax ELSE age_max END,
                    emoji = COALESCE(NULLIF(@Emoji, ''), emoji),
                    image_url = COALESCE(@ImageUrl, image_url),
                    action_type = COALESCE(NULLIF(@ActionType, ''), action_type),
                    action_target = COALESCE(@ActionTarget, action_target),
                    is_active = COALESCE(@IsActive, is_active),
                    updated_at = now()
                WHERE id = @Id",
                new
                {
                    Id = id,
                    dto.Title,
                    dto.Body,
                    dto.Category,
                    dto.ClassLevel,
                    dto.AgeMin,
                    dto.AgeMax,
                    dto.Emoji,
                    dto.ImageUrl,
                    dto.ActionType,
                    dto.ActionTarget,
                    dto.IsActive
                });

            if (rows == 0)
                return Results.NotFound(new { success = false, error = "Notification not found" });

            var version = await KidsSchemaSeeder.ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapDelete("/api/admin/kids/notifications/{id}", async (string id, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync("DELETE FROM kids_notification WHERE id = @Id", new { Id = id });
            var version = await KidsSchemaSeeder.ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // Age Groups Taxonomy
        admin.MapGet("/api/admin/kids/age-groups", async (IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var groups = await db.QueryAsync<dynamic>(@"
                SELECT id, label, class_label, age_min, age_max, sort_order, is_active
                FROM kids_age_group
                ORDER BY sort_order ASC, age_min ASC");
            return Results.Ok(new { success = true, age_groups = groups });
        });

        admin.MapPost("/api/admin/kids/age-groups", async (UpsertKidsAgeGroupDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"age_{dto.AgeMin}_{dto.AgeMax}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_age_group (id, label, class_label, age_min, age_max, sort_order, is_active)
                VALUES (@Id, @Label, @ClassLabel, @AgeMin, @AgeMax, @SortOrder, @IsActive)
                ON CONFLICT (id) DO UPDATE SET
                    label = EXCLUDED.label,
                    class_label = EXCLUDED.class_label,
                    age_min = EXCLUDED.age_min,
                    age_max = EXCLUDED.age_max,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active",
                new
                {
                    Id = id,
                    Label = dto.Label ?? $"{dto.AgeMin}-{dto.AgeMax} yrs",
                    ClassLabel = dto.ClassLabel ?? "Class 1",
                    AgeMin = dto.AgeMin > 0 ? dto.AgeMin : 3,
                    AgeMax = dto.AgeMax >= dto.AgeMin ? dto.AgeMax : 12,
                    SortOrder = dto.SortOrder ?? 10,
                    IsActive = dto.IsActive ?? true
                });
            var version = await KidsSchemaSeeder.ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapDelete("/api/admin/kids/age-groups/{id}", async (string id, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync("DELETE FROM kids_age_group WHERE id = @Id", new { Id = id });
            var version = await KidsSchemaSeeder.ComputeKidsContentVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });
    }
}

using System.Data;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Admin Typed Study Material CRUD across all domains + Multi-Scene Story Builder + Direct Keyword Router.
/// Every Add/Update writes to Layer-2 kids_study_item + its Layer-3 typed detail table + kids_content_tag_map + kids_keyword_route.
/// </summary>
public static class KidsStudyEndpoints
{
    public static void MapKidsStudyEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // Generic Typed Domain Fetch (supports filters: subject_id, category_id, age_group_id, difficulty, course_id, language_code, tag_id, group_key, q)
        admin.MapGet("/api/admin/kids/study/{domain}", async (
            string domain,
            string? subject_id,
            string? category_id,
            string? age_group_id,
            string? difficulty,
            string? course_id,
            string? language_code,
            string? tag_id,
            string? group_key,
            string? q,
            IDbConnection db,
            IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var (itemType, detailTable) = ResolveDomain(domain);
            if (string.IsNullOrEmpty(detailTable))
                return Results.BadRequest(new { error = $"Unknown study domain: {domain}" });

            var effectiveGroupKey = string.Equals(domain, "true_false", StringComparison.OrdinalIgnoreCase)
                ? "true_false"
                : group_key;

            var items = (await db.QueryAsync<dynamic>($@"
                SELECT s.*, d.*,
                       COALESCE((SELECT json_agg(t.tag_id) FROM kids_content_tag_map t WHERE t.item_id = s.id), '[]'::json)::text AS tag_ids_json,
                       COALESCE((SELECT string_agg(k.keyword, ', ') FROM kids_keyword_route k WHERE k.target_item_id = s.id), '') AS trigger_keywords
                FROM kids_study_item s
                JOIN {detailTable} d ON d.item_id = s.id
                WHERE s.item_type = @ItemType
                  AND (@Subj IS NULL OR @Subj = '' OR s.subject_id = @Subj)
                  AND (@Cat IS NULL OR @Cat = '' OR s.category_id = @Cat)
                  AND (@AgeGrp IS NULL OR @AgeGrp = '' OR s.age_group_id = @AgeGrp)
                  AND (@Diff IS NULL OR @Diff = '' OR s.difficulty = @Diff)
                  AND (@Course IS NULL OR @Course = '' OR s.course_id = @Course)
                  AND (@Lang IS NULL OR @Lang = '' OR s.language_code = @Lang)
                  AND (@GKey IS NULL OR @GKey = '' OR s.group_key = @GKey)
                  AND (@Tag IS NULL OR @Tag = '' OR EXISTS (SELECT 1 FROM kids_content_tag_map m WHERE m.item_id = s.id AND m.tag_id = @Tag))
                  AND (@Q IS NULL OR @Q = '' OR s.title_en ILIKE '%' || @Q || '%' OR s.group_name ILIKE '%' || @Q || '%')
                ORDER BY s.sort_order ASC, s.updated_at DESC",
                new { ItemType = itemType, Subj = subject_id, Cat = category_id, AgeGrp = age_group_id, Diff = difficulty, Course = course_id, Lang = language_code, GKey = effectiveGroupKey, Tag = tag_id, Q = q })).ToList();

            // Attach multi-scene children for stories
            if (itemType == "story" && items.Count > 0)
            {
                var allScenes = (await db.QueryAsync<dynamic>(
                    "SELECT * FROM kids_story_scene ORDER BY story_item_id, scene_order ASC"))
                    .GroupBy(sc => (string)sc.story_item_id)
                    .ToDictionary(g => g.Key, g => g.ToList());
                var enriched = items.Select(it =>
                {
                    var dict = new Dictionary<string, object>((IDictionary<string, object>)it);
                    dict["scenes"] = allScenes.TryGetValue((string)it.id, out var scList) ? scList : new List<dynamic>();
                    return dict;
                }).ToList();
                return Results.Ok(new { success = true, domain, items = enriched });
            }

            return Results.Ok(new { success = true, domain, items });
        });

        // Create / Update Typed Study Item (Add + Edit unified cleanly)
        admin.MapPost("/api/admin/kids/study/{domain}", async (string domain, JsonElement body, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var (itemType, detailTable) = ResolveDomain(domain);
            if (string.IsNullOrEmpty(detailTable))
                return Results.BadRequest(new { error = $"Unknown study domain: {domain}" });

            string id = Str(body, "id");
            if (string.IsNullOrWhiteSpace(id)) id = $"{itemType}_{Guid.NewGuid().ToString("N")[..8]}";

            await SaveHeaderAndMetaAsync(db, id, itemType, detailTable, body);
            await SaveTypedDetailAsync(db, id, detailTable, body);

            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, domain, version });
        });

        admin.MapPut("/api/admin/kids/study/{domain}/{id}", async (string domain, string id, JsonElement body, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var (itemType, detailTable) = ResolveDomain(domain);
            if (string.IsNullOrEmpty(detailTable))
                return Results.BadRequest(new { error = $"Unknown study domain: {domain}" });

            await SaveHeaderAndMetaAsync(db, id, itemType, detailTable, body);
            await SaveTypedDetailAsync(db, id, detailTable, body);

            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, domain, version });
        });

        admin.MapDelete("/api/admin/kids/study/{domain}/{id}", async (string domain, string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_study_item WHERE id = @Id", new { Id = id });
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        // Multi-Scene Story Endpoints (Add / Edit / Reorder / Delete Scene)
        admin.MapPost("/api/admin/kids/study/stories/{storyId}/scenes", async (string storyId, JsonElement body, IDbConnection db) =>
        {
            string sid = Str(body, "id");
            if (string.IsNullOrWhiteSpace(sid)) sid = $"{storyId}_sc_{Guid.NewGuid().ToString("N")[..5]}";
            await db.ExecuteAsync(@"
                INSERT INTO kids_story_scene (id, story_item_id, scene_order, scene_title, narration_hi, narration_en, dialogue_json, scene_image_url, sound_cue)
                VALUES (@Sid, @StoryId, @Ord, @Title, @Hi, @En, @Dial::jsonb, @Img, @Cue)
                ON CONFLICT (id) DO UPDATE SET
                    scene_order = EXCLUDED.scene_order, scene_title = EXCLUDED.scene_title,
                    narration_hi = EXCLUDED.narration_hi, narration_en = EXCLUDED.narration_en,
                    dialogue_json = EXCLUDED.dialogue_json, scene_image_url = EXCLUDED.scene_image_url, sound_cue = EXCLUDED.sound_cue",
                new
                {
                    Sid = sid, StoryId = storyId, Ord = Int(body, "scene_order", 1),
                    Title = Str(body, "scene_title"), Hi = Str(body, "narration_hi"), En = Str(body, "narration_en"),
                    Dial = RawJson(body, "dialogue_json", "{}"), Img = Str(body, "scene_image_url"), Cue = Str(body, "sound_cue")
                });
            await db.ExecuteAsync("UPDATE kids_study_item SET updated_at = now() WHERE id = @StoryId", new { StoryId = storyId });
            return Results.Ok(new { success = true, id = sid });
        });

        admin.MapDelete("/api/admin/kids/study/stories/scenes/{sceneId}", async (string sceneId, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_story_scene WHERE id = @Id", new { Id = sceneId });
            return Results.Ok(new { success = true, id = sceneId });
        });

        // Direct Keyword Router CRUD (kids_keyword_route)
        admin.MapGet("/api/admin/kids/keywords", async (IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT k.*, s.title_en AS target_title, s.emoji AS target_emoji
                FROM kids_keyword_route k
                JOIN kids_study_item s ON s.id = k.target_item_id
                ORDER BY k.priority DESC, k.normalized_keyword ASC");
            return Results.Ok(new { success = true, keywords = rows });
        });

        admin.MapPost("/api/admin/kids/keywords", async (UpsertKeywordDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var norm = (dto.Keyword ?? "").Trim().ToLowerInvariant();
            if (string.IsNullOrWhiteSpace(norm)) return Results.BadRequest(new { error = "Keyword is required" });
            var item = await db.QuerySingleOrDefaultAsync<dynamic>("SELECT item_type, detail_table FROM kids_study_item WHERE id = @Id", new { Id = dto.TargetItemId });
            if (item == null) return Results.NotFound(new { error = "Target study item not found" });

            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"kw_{Guid.NewGuid().ToString("N")[..8]}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_keyword_route (id, keyword, normalized_keyword, intent_hint, target_item_id, target_type, target_table, priority, language_code, is_active, updated_at)
                VALUES (@Id, @Kw, @Norm, @Hint, @TargetId, @Type, @Table, @Pri, @Lang, @Active, now())
                ON CONFLICT (normalized_keyword, target_type, target_item_id) DO UPDATE SET
                    keyword = EXCLUDED.keyword, intent_hint = EXCLUDED.intent_hint, priority = EXCLUDED.priority,
                    language_code = EXCLUDED.language_code, is_active = EXCLUDED.is_active, updated_at = now()",
                new
                {
                    Id = id, Kw = dto.Keyword!.Trim(), Norm = norm,
                    Hint = string.IsNullOrWhiteSpace(dto.IntentHint) ? "any" : dto.IntentHint.Trim().ToLowerInvariant(),
                    TargetId = dto.TargetItemId, Type = (string)item.item_type, Table = (string)item.detail_table,
                    Pri = dto.Priority ?? 10, Lang = dto.LanguageCode ?? "hinglish", Active = dto.IsActive ?? true
                });
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapDelete("/api/admin/kids/keywords/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_keyword_route WHERE id = @Id", new { Id = id });
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });
    }

    internal static (string itemType, string detailTable) ResolveDomain(string domain)
    {
        return (domain ?? "").Trim().ToLowerInvariant() switch
        {
            "quizzes" or "quiz" or "question" or "true_false" => ("quiz", "kids_quiz_detail"),
            "puzzles" or "puzzle" => ("puzzle", "kids_puzzle_detail"),
            "stories" or "story" => ("story", "kids_story_detail"),
            "drawings" or "drawing" or "drawing_sketch" => ("drawing_sketch", "kids_drawing_detail"),
            "alphabets" or "alphabet" => ("alphabet", "kids_alphabet_detail"),
            "varnamala" => ("varnamala", "kids_varnamala_detail"),
            "counting" => ("counting", "kids_counting_detail"),
            "maths_tables" or "maths_table" => ("maths_table", "kids_maths_table_detail"),
            "calendar" or "weekdays" or "months" => ("calendar", "kids_calendar_detail"),
            "clock" or "clock_time" or "clock_lesson" => ("clock_lesson", "kids_clock_detail"),
            "habits" or "habit" => ("habit", "kids_habit_detail"),
            "curiosity" or "riddles" or "roleplay" => ("curiosity", "kids_curiosity_detail"),
            "rhymes" or "rhyme" => ("rhyme", "kids_rhyme_detail"),
            "places" or "place" => ("place", "kids_place_detail"),
            "reading" or "reading_word" or "phonics" => ("reading_word", "kids_reading_detail"),
            "quotes" or "daily_quote" => ("daily_quote", "kids_quote_detail"),
            "media" or "videos" or "instruments" or "flashcards" => ("media", "kids_media_detail"),
            _ => ("", ""),
        };
    }

    internal static async Task SaveHeaderAndMetaAsync(IDbConnection db, string id, string itemType, string detailTable, JsonElement body)
    {
        int ageMin = Int(body, "age_min", 3);
        int ageMax = Int(body, "age_max", 12);
        string diff = Str(body, "difficulty", "easy").ToLowerInvariant();
        if (diff is not ("easy" or "medium" or "hard")) diff = "easy";
        string lang = Str(body, "language_code", "hinglish").ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(lang)) lang = "hinglish";

        await db.ExecuteAsync(@"
            INSERT INTO kids_study_item
                (id, item_type, detail_table, subject_id, category_id, age_group_id, age_min, age_max,
                 difficulty, course_id, language_code, group_key, group_name, title_en, title_hi, emoji,
                 ai_persona_hint, world_tag, reward_stars, sort_order, is_active, updated_at)
            VALUES
                (@Id, @ItemType, @DetailTable, NULLIF(@SubjId,''), NULLIF(@CatId,''), NULLIF(@AgeGrp,''), @AgeMin, @AgeMax,
                 @Diff, NULLIF(@CourseId,''), @Lang, @GKey, @GName, @TitleEn, @TitleHi, @Emoji,
                 @PersonaHint, @World, @Stars, @Sort, @Active, now())
            ON CONFLICT (id) DO UPDATE SET
                subject_id = EXCLUDED.subject_id, category_id = EXCLUDED.category_id,
                age_group_id = EXCLUDED.age_group_id, age_min = EXCLUDED.age_min, age_max = EXCLUDED.age_max,
                difficulty = EXCLUDED.difficulty, course_id = EXCLUDED.course_id, language_code = EXCLUDED.language_code,
                group_key = EXCLUDED.group_key, group_name = EXCLUDED.group_name,
                title_en = EXCLUDED.title_en, title_hi = EXCLUDED.title_hi, emoji = EXCLUDED.emoji,
                ai_persona_hint = EXCLUDED.ai_persona_hint, world_tag = EXCLUDED.world_tag,
                reward_stars = EXCLUDED.reward_stars, sort_order = EXCLUDED.sort_order, is_active = EXCLUDED.is_active,
                updated_at = now();",
            new
            {
                Id = id, ItemType = itemType, DetailTable = detailTable,
                SubjId = Str(body, "subject_id"), CatId = Str(body, "category_id"), AgeGrp = Str(body, "age_group_id"),
                AgeMin = ageMin, AgeMax = Math.Max(ageMin, ageMax), Diff = diff, CourseId = Str(body, "course_id"),
                Lang = lang, GKey = Str(body, "group_key"), GName = Str(body, "group_name"),
                TitleEn = Str(body, "title_en", Str(body, "title", id)), TitleHi = "",
                Emoji = Str(body, "emoji", "🌟"), PersonaHint = Str(body, "ai_persona_hint"),
                World = Str(body, "world_tag", "general"), Stars = Int(body, "reward_stars", 3),
                Sort = Int(body, "sort_order", 10), Active = Bool(body, "is_active", true)
            });

        // Sync Tags if provided
        if (body.TryGetProperty("tag_ids", out var tagArr) && tagArr.ValueKind == JsonValueKind.Array)
        {
            await db.ExecuteAsync("DELETE FROM kids_content_tag_map WHERE item_id = @Id", new { Id = id });
            foreach (var t in tagArr.EnumerateArray())
            {
                var tid = t.ValueKind == JsonValueKind.String ? t.GetString() : t.ToString();
                if (!string.IsNullOrWhiteSpace(tid))
                    await db.ExecuteAsync("INSERT INTO kids_content_tag_map (item_id, tag_id) VALUES (@Id, @Tid) ON CONFLICT DO NOTHING", new { Id = id, Tid = tid });
            }
        }

        // Sync Trigger Keywords if provided (comma-separated)
        if (body.TryGetProperty("trigger_keywords", out var kwEl) && kwEl.ValueKind != JsonValueKind.Null)
        {
            var rawKws = kwEl.ValueKind == JsonValueKind.String ? (kwEl.GetString() ?? "") : kwEl.ToString();
            var kws = rawKws.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            await db.ExecuteAsync("DELETE FROM kids_keyword_route WHERE target_item_id = @Id", new { Id = id });
            await KidsSeedDataMigration.AddKeywordsAsync(db, id, itemType, detailTable, "any", kws, 12, lang);
        }
    }

    private static async Task SaveTypedDetailAsync(IDbConnection db, string id, string detailTable, JsonElement b)
    {
        switch (detailTable)
        {
            case "kids_quiz_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_quiz_detail (item_id, question_text, options_json, option_images_json, correct_index, accepted_answers_json, explanation, hint_text, image_url)
                    VALUES (@Id, @Q, @Opts::jsonb, @OptImgs::jsonb, @Corr, @Acc::jsonb, @Expl, @Hint, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET question_text=EXCLUDED.question_text, options_json=EXCLUDED.options_json,
                        option_images_json=EXCLUDED.option_images_json, correct_index=EXCLUDED.correct_index,
                        accepted_answers_json=EXCLUDED.accepted_answers_json, explanation=EXCLUDED.explanation, hint_text=EXCLUDED.hint_text, image_url=EXCLUDED.image_url",
                    new { Id = id, Q = Str(b, "question_text"), Opts = RawJson(b, "options_json", "[]"), OptImgs = RawJson(b, "option_images_json", "[]"), Corr = Int(b, "correct_index", 0), Acc = RawJson(b, "accepted_answers_json", "[]"), Expl = Str(b, "explanation"), Hint = Str(b, "hint_text"), Img = Str(b, "image_url") });
                break;
            case "kids_puzzle_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_puzzle_detail (item_id, puzzle_type, prompt_text, config_json, hint_text, explanation, image_url)
                    VALUES (@Id, @Pt, @Pr, @Cfg::jsonb, @Hint, @Expl, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET puzzle_type=EXCLUDED.puzzle_type, prompt_text=EXCLUDED.prompt_text, config_json=EXCLUDED.config_json, hint_text=EXCLUDED.hint_text, explanation=EXCLUDED.explanation, image_url=EXCLUDED.image_url",
                    new { Id = id, Pt = Str(b, "puzzle_type", "jigsaw"), Pr = Str(b, "prompt_text"), Cfg = RawJson(b, "config_json", "{}"), Hint = Str(b, "hint_text"), Expl = Str(b, "explanation"), Img = Str(b, "image_url") });
                break;
            case "kids_story_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_story_detail (item_id, moral_text, narrator_hint, cover_image_url, summary_text)
                    VALUES (@Id, @Moral, @Hint, @Img, @Sum)
                    ON CONFLICT (item_id) DO UPDATE SET moral_text=EXCLUDED.moral_text, narrator_hint=EXCLUDED.narrator_hint, cover_image_url=EXCLUDED.cover_image_url, summary_text=EXCLUDED.summary_text",
                    new { Id = id, Moral = Str(b, "moral_text"), Hint = Str(b, "narrator_hint", "Storyteller"), Img = Str(b, "cover_image_url"), Sum = Str(b, "summary_text") });
                if (b.TryGetProperty("scenes", out var scArr) && scArr.ValueKind == JsonValueKind.Array)
                {
                    await db.ExecuteAsync("DELETE FROM kids_story_scene WHERE story_item_id = @Id", new { Id = id });
                    int ord = 1;
                    foreach (var sc in scArr.EnumerateArray())
                    {
                        var sid = Str(sc, "id");
                        if (string.IsNullOrWhiteSpace(sid)) sid = $"{id}_sc{ord}";
                        await db.ExecuteAsync(@"
                            INSERT INTO kids_story_scene (id, story_item_id, scene_order, scene_title, narration_hi, narration_en, scene_image_url, sound_cue)
                            VALUES (@Sid, @Id, @Ord, @T, @Hi, @En, @Img, @Cue)",
                            new { Sid = sid, Id = id, Ord = Int(sc, "scene_order", ord++), T = Str(sc, "scene_title"), Hi = Str(sc, "narration_hi"), En = Str(sc, "narration_en"), Img = Str(sc, "scene_image_url"), Cue = Str(sc, "sound_cue") });
                    }
                }
                break;
            case "kids_habit_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_habit_detail (item_id, topic_key, good_action_en, good_action_hi, bad_action_en, bad_action_hi, moral_tip, image_url)
                    VALUES (@Id, @Tk, @Ge, @Gh, @Be, @Bh, @Mt, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET topic_key=EXCLUDED.topic_key, good_action_en=EXCLUDED.good_action_en, good_action_hi=EXCLUDED.good_action_hi, bad_action_en=EXCLUDED.bad_action_en, bad_action_hi=EXCLUDED.bad_action_hi, moral_tip=EXCLUDED.moral_tip, image_url=EXCLUDED.image_url",
                    new { Id = id, Tk = Str(b, "topic_key", id), Ge = Str(b, "good_action_en"), Gh = Str(b, "good_action_hi"), Be = Str(b, "bad_action_en"), Bh = Str(b, "bad_action_hi"), Mt = Str(b, "moral_tip"), Img = Str(b, "image_url") });
                break;
            case "kids_alphabet_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_alphabet_detail (item_id, letter, word_en, word_hi, phonics_sound, example_sentence, trace_path, image_url)
                    VALUES (@Id, @L, @We, @Wh, @Ph, @Ex, @Tp, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET letter=EXCLUDED.letter, word_en=EXCLUDED.word_en, word_hi=EXCLUDED.word_hi, phonics_sound=EXCLUDED.phonics_sound, example_sentence=EXCLUDED.example_sentence, trace_path=EXCLUDED.trace_path, image_url=EXCLUDED.image_url",
                    new { Id = id, L = Str(b, "letter"), We = Str(b, "word_en"), Wh = Str(b, "word_hi"), Ph = Str(b, "phonics_sound"), Ex = Str(b, "example_sentence"), Tp = Str(b, "trace_path"), Img = Str(b, "image_url") });
                break;
            case "kids_varnamala_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_varnamala_detail (item_id, letter, group_kind, word_hi, roman, pronunciation_tip, trace_path, image_url)
                    VALUES (@Id, @L, @Gk, @Wh, @Rom, @Tip, @Tp, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET letter=EXCLUDED.letter, group_kind=EXCLUDED.group_kind, word_hi=EXCLUDED.word_hi, roman=EXCLUDED.roman, pronunciation_tip=EXCLUDED.pronunciation_tip, trace_path=EXCLUDED.trace_path, image_url=EXCLUDED.image_url",
                    new { Id = id, L = Str(b, "letter"), Gk = Str(b, "group_kind", "Vyanjan"), Wh = Str(b, "word_hi"), Rom = Str(b, "roman"), Tip = Str(b, "pronunciation_tip"), Tp = Str(b, "trace_path"), Img = Str(b, "image_url") });
                break;
            case "kids_counting_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_counting_detail (item_id, num_value, word_en, word_hi, roman, emoji_visual)
                    VALUES (@Id, @Num, @We, @Wh, @Rom, @Vis)
                    ON CONFLICT (item_id) DO UPDATE SET num_value=EXCLUDED.num_value, word_en=EXCLUDED.word_en, word_hi=EXCLUDED.word_hi, roman=EXCLUDED.roman, emoji_visual=EXCLUDED.emoji_visual",
                    new { Id = id, Num = Int(b, "num_value", 1), We = Str(b, "word_en"), Wh = Str(b, "word_hi"), Rom = Str(b, "roman"), Vis = Str(b, "emoji_visual") });
                break;
            case "kids_maths_table_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_maths_table_detail (item_id, table_number, steps_json, hinglish_chant)
                    VALUES (@Id, @Num, @Steps::jsonb, @Chant)
                    ON CONFLICT (item_id) DO UPDATE SET table_number=EXCLUDED.table_number, steps_json=EXCLUDED.steps_json, hinglish_chant=EXCLUDED.hinglish_chant",
                    new { Id = id, Num = Int(b, "table_number", 2), Steps = RawJson(b, "steps_json", "[]"), Chant = Str(b, "hinglish_chant") });
                break;
            case "kids_calendar_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_calendar_detail (item_id, calendar_kind, order_no, name_en, name_hi, roman, spelling, days_count, season, tip, image_url)
                    VALUES (@Id, @Ck, @Ord, @En, @Hi, @Rom, @Sp, @Dc, @Sea, @Tip, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET calendar_kind=EXCLUDED.calendar_kind, order_no=EXCLUDED.order_no, name_en=EXCLUDED.name_en, name_hi=EXCLUDED.name_hi, roman=EXCLUDED.roman, spelling=EXCLUDED.spelling, days_count=EXCLUDED.days_count, season=EXCLUDED.season, tip=EXCLUDED.tip, image_url=EXCLUDED.image_url",
                    new { Id = id, Ck = Str(b, "calendar_kind", "weekday"), Ord = Int(b, "order_no", 1), En = Str(b, "name_en"), Hi = Str(b, "name_hi"), Rom = Str(b, "roman"), Sp = Str(b, "spelling"), Dc = Str(b, "days_count"), Sea = Str(b, "season"), Tip = Str(b, "tip"), Img = Str(b, "image_url") });
                break;
            case "kids_clock_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_clock_detail (item_id, stage_level, hour, minute, show_seconds, rule_hi, rule_en, speech_script, svg_url)
                    VALUES (@Id, @Lvl, @Hr, @Min, @Sec, @Rhi, @Ren, @Sp, @Svg)
                    ON CONFLICT (item_id) DO UPDATE SET stage_level=EXCLUDED.stage_level, hour=EXCLUDED.hour, minute=EXCLUDED.minute, show_seconds=EXCLUDED.show_seconds, rule_hi=EXCLUDED.rule_hi, rule_en=EXCLUDED.rule_en, speech_script=EXCLUDED.speech_script, svg_url=EXCLUDED.svg_url",
                    new { Id = id, Lvl = Str(b, "stage_level", "concept"), Hr = Int(b, "hour", 3), Min = Int(b, "minute", 0), Sec = b.TryGetProperty("show_seconds", out var sv) && sv.ValueKind == JsonValueKind.True, Rhi = Str(b, "rule_hi"), Ren = Str(b, "rule_en"), Sp = Str(b, "speech_script"), Svg = Str(b, "svg_url") });
                break;
            case "kids_curiosity_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_curiosity_detail (item_id, item_subtype, topic_tag, question_prompt, answer_text, hint_text, fun_fact, extra_json, image_url)
                    VALUES (@Id, @Sub, @Tag, @Q, @Ans, @Hint, @Fact, @Ex::jsonb, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET item_subtype=EXCLUDED.item_subtype, topic_tag=EXCLUDED.topic_tag, question_prompt=EXCLUDED.question_prompt, answer_text=EXCLUDED.answer_text, hint_text=EXCLUDED.hint_text, fun_fact=EXCLUDED.fun_fact, extra_json=EXCLUDED.extra_json, image_url=EXCLUDED.image_url",
                    new { Id = id, Sub = Str(b, "item_subtype", "curiosity"), Tag = Str(b, "topic_tag"), Q = Str(b, "question_prompt"), Ans = Str(b, "answer_text"), Hint = Str(b, "hint_text"), Fact = Str(b, "fun_fact"), Ex = RawJson(b, "extra_json", "{}"), Img = Str(b, "image_url") });
                break;
            case "kids_rhyme_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_rhyme_detail (item_id, language_tag, lyrics_lines_json, tune_hint, audio_url)
                    VALUES (@Id, @Lang, @Ly::jsonb, @Tune, @Aud)
                    ON CONFLICT (item_id) DO UPDATE SET language_tag=EXCLUDED.language_tag, lyrics_lines_json=EXCLUDED.lyrics_lines_json, tune_hint=EXCLUDED.tune_hint, audio_url=EXCLUDED.audio_url",
                    new { Id = id, Lang = Str(b, "language_tag", "hindi"), Ly = RawJson(b, "lyrics_lines_json", "[]"), Tune = Str(b, "tune_hint"), Aud = Str(b, "audio_url") });
                break;
            case "kids_place_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_place_detail (item_id, place_name, city_state, country, fun_fact_hi, fun_fact_en, gallery_json, image_url)
                    VALUES (@Id, @Name, @City, @Country, @Fhi, @Fen, @Gal::jsonb, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET place_name=EXCLUDED.place_name, city_state=EXCLUDED.city_state, country=EXCLUDED.country, fun_fact_hi=EXCLUDED.fun_fact_hi, fun_fact_en=EXCLUDED.fun_fact_en, gallery_json=EXCLUDED.gallery_json, image_url=EXCLUDED.image_url",
                    new { Id = id, Name = Str(b, "place_name"), City = Str(b, "city_state"), Country = Str(b, "country", "India"), Fhi = Str(b, "fun_fact_hi"), Fen = Str(b, "fun_fact_en"), Gal = RawJson(b, "gallery_json", "[]"), Img = Str(b, "image_url") });
                break;
            case "kids_reading_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_reading_detail (item_id, language_tag, curriculum_tier, vowel_group, word, syllables, phonetic_tip, hindi_meaning, example_sentence, image_url)
                    VALUES (@Id, @Lang, @Tier, @Vg, @Word, @Syl, @Tip, @Hm, @Ex, @Img)
                    ON CONFLICT (item_id) DO UPDATE SET language_tag=EXCLUDED.language_tag, curriculum_tier=EXCLUDED.curriculum_tier, vowel_group=EXCLUDED.vowel_group, word=EXCLUDED.word, syllables=EXCLUDED.syllables, phonetic_tip=EXCLUDED.phonetic_tip, hindi_meaning=EXCLUDED.hindi_meaning, example_sentence=EXCLUDED.example_sentence, image_url=EXCLUDED.image_url",
                    new { Id = id, Lang = Str(b, "language_tag", "english"), Tier = Str(b, "curriculum_tier", "nursery"), Vg = Str(b, "vowel_group"), Word = Str(b, "word"), Syl = Str(b, "syllables"), Tip = Str(b, "phonetic_tip"), Hm = Str(b, "hindi_meaning"), Ex = Str(b, "example_sentence"), Img = Str(b, "image_url") });
                break;
            case "kids_quote_detail":
                await db.ExecuteAsync(@"
                    INSERT INTO kids_quote_detail (item_id, day_number, date_label, quote_en, quote_hi, author, theme, kid_takeaway)
                    VALUES (@Id, @Day, @Dt, @Qe, @Qh, @Auth, @Th, @Take)
                    ON CONFLICT (item_id) DO UPDATE SET day_number=EXCLUDED.day_number, date_label=EXCLUDED.date_label, quote_en=EXCLUDED.quote_en, quote_hi=EXCLUDED.quote_hi, author=EXCLUDED.author, theme=EXCLUDED.theme, kid_takeaway=EXCLUDED.kid_takeaway",
                    new { Id = id, Day = Int(b, "day_number", 1), Dt = Str(b, "date_label"), Qe = Str(b, "quote_en"), Qh = Str(b, "quote_hi"), Auth = Str(b, "author"), Th = Str(b, "theme"), Take = Str(b, "kid_takeaway") });
                break;
            default:
                await db.ExecuteAsync(@"
                    INSERT INTO kids_media_detail (item_id, media_subtype, media_url, config_json)
                    VALUES (@Id, @Sub, @Url, @Cfg::jsonb)
                    ON CONFLICT (item_id) DO UPDATE SET media_subtype=EXCLUDED.media_subtype, media_url=EXCLUDED.media_url, config_json=EXCLUDED.config_json",
                    new { Id = id, Sub = Str(b, "media_subtype", "video"), Url = Str(b, "media_url"), Cfg = RawJson(b, "config_json", "{}") });
                break;
        }
    }

    internal static string Str(JsonElement el, string key, string fallback = "")
    {
        if (!el.TryGetProperty(key, out var v) || v.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
            return fallback;
        return v.ValueKind == JsonValueKind.String ? (v.GetString() ?? fallback) : v.ToString();
    }

    internal static int Int(JsonElement el, string key, int fallback = 0)
    {
        if (!el.TryGetProperty(key, out var v) || v.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
            return fallback;
        if (v.ValueKind == JsonValueKind.Number)
            return v.TryGetInt32(out var iv) ? iv : (v.TryGetDouble(out var dv) ? (int)Math.Round(dv) : fallback);
        if (v.ValueKind == JsonValueKind.String && int.TryParse(v.GetString()?.Trim(), out var sv))
            return sv;
        return fallback;
    }

    internal static bool Bool(JsonElement el, string key, bool fallback = true)
    {
        if (!el.TryGetProperty(key, out var v) || v.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
            return fallback;
        if (v.ValueKind == JsonValueKind.True) return true;
        if (v.ValueKind == JsonValueKind.False) return false;
        if (v.ValueKind == JsonValueKind.Number && v.TryGetInt32(out var iv)) return iv != 0;
        if (v.ValueKind == JsonValueKind.String && bool.TryParse(v.GetString()?.Trim(), out var bv)) return bv;
        return fallback;
    }

    internal static string RawJson(JsonElement el, string key, string fallback = "{}")
    {
        if (!el.TryGetProperty(key, out var v) || v.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
            return fallback;
        string raw = v.ValueKind == JsonValueKind.String ? (v.GetString() ?? "") : v.GetRawText();
        if (string.IsNullOrWhiteSpace(raw) || raw == "null")
            return fallback;
        try
        {
            using var _ = JsonDocument.Parse(raw);
            return raw;
        }
        catch
        {
            return fallback;
        }
    }
}

public record UpsertKeywordDto(string TargetItemId, string Keyword, string? Id = null, string? IntentHint = null, int? Priority = null, string? LanguageCode = null, bool? IsActive = null);

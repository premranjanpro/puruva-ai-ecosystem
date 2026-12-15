using System.Data;
using System.Text.Json;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Idempotent first-boot seeder for all typed Kids Study Material tables using canonical JSONs in api_puruva/SeedData.
/// Never overwrites Admin edits (uses ON CONFLICT DO NOTHING and per-domain emptiness checks).
/// Ensures complete parity across: Habits (24), Daily Quotes (365), Rhymes (100), Places (62), Reading/Vocab,
/// Curiosity/Riddles/Roleplay, Videos/Instruments/Flashcards, Varnamala (52), Counting (100), Maths Tables (1-20),
/// Weekdays (7+concept), Months (12+concept), Clock (5 stages), Stories + Multi-Scene, Visual Quizzes & Keywords.
/// </summary>
internal static class KidsSeedDataMigration
{
    private static string SeedDir
    {
        get
        {
            var baseDir = Path.Combine(AppContext.BaseDirectory, "SeedData");
            if (Directory.Exists(baseDir)) return baseDir;
            return Path.Combine(Directory.GetCurrentDirectory(), "SeedData");
        }
    }

    private static JsonDocument? ReadSeed(string file)
    {
        var path = Path.Combine(SeedDir, file);
        if (!File.Exists(path)) return null;
        return JsonDocument.Parse(File.ReadAllText(path));
    }

    internal static async Task SeedAllStudyDatasetsAsync(IDbConnection db)
    {
        await SeedAlphabetsAsync(db);
        await SeedVarnamalaAsync(db);
        await SeedCountingAndMathsAsync(db);
        await SeedCalendarAndClockAsync(db);
        await SeedHabitsAsync(db);
        await SeedQuotesAsync(db);
        await SeedRhymesAsync(db);
        await SeedPlacesAsync(db);
        await SeedCuriosityRiddlesRoleplayAsync(db);
        await SeedReadingWordsAsync(db);
        await SeedStoriesScenesAsync(db);
        await SeedQuizzesAsync(db);
        await SeedMediaResourcesAsync(db);
    }

    internal static async Task UpsertStudyHeaderAsync(
        IDbConnection db,
        string id,
        string itemType,
        string detailTable,
        string subjectId,
        string categoryId,
        string ageGroupId,
        int ageMin,
        int ageMax,
        string difficulty,
        string languageCode,
        string groupKey,
        string groupName,
        string titleEn,
        string titleHi = "",
        string emoji = "🌟",
        int rewardStars = 3,
        int sortOrder = 10,
        string? courseId = null)
    {
        await db.ExecuteAsync(@"
            INSERT INTO kids_study_item
                (id, item_type, detail_table, subject_id, category_id, age_group_id, age_min, age_max,
                 difficulty, course_id, language_code, group_key, group_name, title_en, title_hi,
                 emoji, reward_stars, sort_order, is_active)
            VALUES
                (@Id, @ItemType, @DetailTable, @SubjectId, @CategoryId, @AgeGroupId, @AgeMin, @AgeMax,
                 @Difficulty, @CourseId, @LanguageCode, @GroupKey, @GroupName, @TitleEn, @TitleHi,
                 @Emoji, @RewardStars, @SortOrder, TRUE)
            ON CONFLICT (id) DO NOTHING;",
            new
            {
                Id = id, ItemType = itemType, DetailTable = detailTable,
                SubjectId = subjectId, CategoryId = categoryId, AgeGroupId = ageGroupId,
                AgeMin = ageMin, AgeMax = ageMax, Difficulty = difficulty, CourseId = courseId,
                LanguageCode = languageCode, GroupKey = groupKey, GroupName = groupName,
                TitleEn = titleEn, TitleHi = titleHi, Emoji = emoji, RewardStars = rewardStars, SortOrder = sortOrder
            });
    }

    internal static async Task AddKeywordsAsync(IDbConnection db, string targetItemId, string targetType, string targetTable, string intentHint, IEnumerable<string> keywords, int priority = 10, string lang = "hinglish")
    {
        foreach (var raw in keywords)
        {
            var kw = (raw ?? "").Trim();
            if (string.IsNullOrWhiteSpace(kw)) continue;
            var norm = kw.ToLowerInvariant();
            var id = $"kw_{Math.Abs((norm + "|" + targetType + "|" + targetItemId).GetHashCode()):x}";
            await db.ExecuteAsync(@"
                INSERT INTO kids_keyword_route
                    (id, keyword, normalized_keyword, intent_hint, target_item_id, target_type, target_table, priority, language_code, is_active)
                VALUES (@Id, @Kw, @Norm, @Intent, @TargetId, @TargetType, @TargetTable, @Priority, @Lang, TRUE)
                ON CONFLICT (normalized_keyword, target_type, target_item_id) DO NOTHING;",
                new { Id = id, Kw = kw, Norm = norm, Intent = intentHint, TargetId = targetItemId, TargetType = targetType, TargetTable = targetTable, Priority = priority, Lang = lang });
        }
    }

    private static string S(JsonElement el, string prop, string fallback = "")
        => el.TryGetProperty(prop, out var v) ? (v.ValueKind == JsonValueKind.String ? v.GetString() ?? fallback : v.ToString()) : fallback;

    private static int I(JsonElement el, string prop, int fallback = 0)
        => el.TryGetProperty(prop, out var v) && v.TryGetInt32(out var iv) ? iv : fallback;

    private static async Task SeedAlphabetsAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_alphabet_detail") >= 26) return;
        using var doc = ReadSeed("alphabet_a_to_z_full.json");
        if (doc == null) return;
        int i = 1;
        foreach (var prop in doc.RootElement.EnumerateObject())
        {
            var e = prop.Value;
            var id = $"alpha_{prop.Name.ToLowerInvariant()}";
            var word = S(e, "word");
            await UpsertStudyHeaderAsync(db, id, "alphabet", "kids_alphabet_detail", "subj_english", "cat_alphabets",
                "age_3_5", 3, 7, "easy", "bilingual", "alphabets_group", "A to Z Alphabets", $"{prop.Name} for {word}", S(e, "hindi_meaning"), S(e, "emoji", "🔤"), 2, i++, "course_lkg_foundation");
            await db.ExecuteAsync(@"
                INSERT INTO kids_alphabet_detail (item_id, letter, word_en, word_hi, phonics_sound, example_sentence, image_url)
                VALUES (@Id, @Letter, @WordEn, @WordHi, @Phonics, @Ex, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Letter = prop.Name, WordEn = word, WordHi = S(e, "hindi_meaning"), Phonics = S(e, "phonics"), Ex = S(e, "speech") + " " + S(e, "fun_fact"), Img = S(e, "image_url") });
            await AddKeywordsAsync(db, id, "alphabet", "kids_alphabet_detail", "teach", new[] { $"{prop.Name} for {word}", word }, 8);
        }
    }

    private static async Task SeedVarnamalaAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_varnamala_detail") >= 50) return;
        using var doc = ReadSeed("hindi_varnamala_full.json");
        if (doc == null) return;
        int i = 1;
        foreach (var prop in doc.RootElement.EnumerateObject())
        {
            var e = prop.Value;
            var id = $"varn_{i:D2}";
            var kind = S(e, "type", "Vyanjan");
            await UpsertStudyHeaderAsync(db, id, "varnamala", "kids_varnamala_detail", "subj_hindi", "cat_varnamala",
                "age_3_5", 3, 8, "easy", "hi", kind.ToLowerInvariant().Contains("swar") ? "varnamala_swar" : "varnamala_vyanjan",
                $"Hindi Varnamala ({kind})", $"{prop.Name} ({S(e, "word")})", S(e, "word"), "🕉️", 2, i, "course_lkg_foundation");
            await db.ExecuteAsync(@"
                INSERT INTO kids_varnamala_detail (item_id, letter, group_kind, word_hi, roman, pronunciation_tip, image_url)
                VALUES (@Id, @Letter, @Kind, @WordHi, @Roman, @Tip, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Letter = prop.Name, Kind = kind, WordHi = S(e, "word"), Roman = S(e, "english"), Tip = S(e, "speech") + " " + S(e, "fun_fact"), Img = S(e, "image_url") });
            i++;
        }
    }

    private static async Task SeedCountingAndMathsAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_counting_detail") < 95)
        {
            using var doc = ReadSeed("counting_1_to_100_full.json");
            if (doc != null)
            {
                foreach (var e in doc.RootElement.EnumerateArray())
                {
                    int num = I(e, "number", 1);
                    var id = $"cnt_{num:D3}";
                    string band = num <= 20 ? "cnt_1_20" : (num <= 50 ? "cnt_21_50" : "cnt_51_100");
                    string bandName = num <= 20 ? "Counting 1–20" : (num <= 50 ? "Counting 21–50" : "Counting 51–100");
                    await UpsertStudyHeaderAsync(db, id, "counting", "kids_counting_detail", "subj_maths", "cat_counting",
                        num <= 20 ? "age_3_5" : "age_5_8", num <= 20 ? 3 : 5, 10, num <= 20 ? "easy" : "medium", "bilingual",
                        band, bandName, $"{num} — {S(e, "english_name")}", S(e, "hindi_name"), "🔢", 1, num);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_counting_detail (item_id, num_value, word_en, word_hi, roman, emoji_visual)
                        VALUES (@Id, @Num, @En, @Hi, @Roman, @Vis)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Num = num, En = S(e, "english_name"), Hi = S(e, "hindi_name"), Roman = S(e, "roman_hindi"), Vis = S(e, "speech") });
                }
            }
        }

        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_maths_table_detail") == 0)
        {
            for (int t = 1; t <= 20; t++)
            {
                var id = $"table_{t:D2}";
                var steps = Enumerable.Range(1, 10).Select(k => $"{t} × {k} = {t * k}").ToArray();
                await UpsertStudyHeaderAsync(db, id, "maths_table", "kids_maths_table_detail", "subj_maths", "cat_counting",
                    t <= 5 ? "age_3_5" : "age_5_8", 4, 12, t <= 5 ? "easy" : (t <= 12 ? "medium" : "hard"), "hinglish",
                    "maths_tables", "Maths Tables (Pahade 1–20)", $"Table of {t}", $"{t} का पहाड़ा", "🧮", 2, t);
                await db.ExecuteAsync(@"
                    INSERT INTO kids_maths_table_detail (item_id, table_number, steps_json, hinglish_chant)
                    VALUES (@Id, @T, @Steps::jsonb, @Chant)
                    ON CONFLICT (item_id) DO NOTHING;",
                    new { Id = id, T = t, Steps = JsonSerializer.Serialize(steps), Chant = $"{t} ekam {t}, {t} dooni {t * 2}, {t} tiya {t * 3}!" });
                await AddKeywordsAsync(db, id, "maths_table", "kids_maths_table_detail", "teach", new[] { $"{t} ka pahada", $"table of {t}" }, 12);
            }
        }
    }

    private static async Task SeedCalendarAndClockAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_calendar_detail") < 19)
        {
            using var doc = ReadSeed("weekdays_and_months.json");
            if (doc != null)
            {
                // Seed Weekdays
                foreach (var w in doc.RootElement.GetProperty("weekdays").EnumerateArray())
                {
                    int ord = I(w, "order", 1);
                    string en = S(w, "english");
                    string hi = S(w, "hindi");
                    string roman = S(w, "roman");
                    string id = $"wd_{ord:D2}_{en.ToLowerInvariant()}";
                    await UpsertStudyHeaderAsync(db, id, "calendar", "kids_calendar_detail", "subj_gk", "cat_weekdays",
                        "age_3_5", 3, 10, "easy", "bilingual", "weekdays_group", "Weekdays (Sunday–Saturday)",
                        $"Day {ord}: {en}", hi, S(w, "emoji", "📅"), 2, ord, "course_class1_time_cal");
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_calendar_detail (item_id, calendar_kind, order_no, name_en, name_hi, roman, spelling, tip, image_url)
                        VALUES (@Id, 'weekday', @Ord, @En, @Hi, @Roman, @Spell, @Tip, '/kids-media/calendar/week_concept.svg')
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Ord = ord, En = en, Hi = hi, Roman = roman, Spell = S(w, "spelling"), Tip = S(w, "tip") });
                    await AddKeywordsAsync(db, id, "calendar", "kids_calendar_detail", "teach", new[] { en, roman, hi.Split('/')[0].Trim() }, 10);
                }
                // Seed Months
                foreach (var m in doc.RootElement.GetProperty("months").EnumerateArray())
                {
                    int ord = I(m, "order", 1);
                    string en = S(m, "english");
                    string hi = S(m, "hindi");
                    string id = $"mo_{ord:D2}_{en.ToLowerInvariant()}";
                    await UpsertStudyHeaderAsync(db, id, "calendar", "kids_calendar_detail", "subj_gk", "cat_months",
                        "age_3_5", 4, 12, "easy", "bilingual", "months_group", "Months (January–December)",
                        $"Month {ord}: {en}", hi, S(m, "emoji", "🗓️"), 2, ord + 10, "course_class1_time_cal");
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_calendar_detail (item_id, calendar_kind, order_no, name_en, name_hi, days_count, season, tip, image_url)
                        VALUES (@Id, 'month', @Ord, @En, @Hi, @Days, @Season, @Tip, '/kids-media/calendar/months_seasons.svg')
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Ord = ord, En = en, Hi = hi, Days = S(m, "days"), Season = S(m, "season"), Tip = S(m, "tip") });
                    await AddKeywordsAsync(db, id, "calendar", "kids_calendar_detail", "teach", new[] { en, hi }, 10);
                }
            }
        }

        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_clock_detail") < 5)
        {
            using var doc = ReadSeed("clock_time_curriculum.json");
            if (doc != null)
            {
                int i = 1;
                foreach (var c in doc.RootElement.EnumerateArray())
                {
                    var lvl = S(c, "level", $"stage_{i}");
                    var id = $"clk_{i:D2}_{lvl}";
                    string diff = lvl.Contains("high") ? "hard" : (lvl.Contains("medium") || lvl.Contains("quarter") ? "medium" : "easy");
                    await UpsertStudyHeaderAsync(db, id, "clock_lesson", "kids_clock_detail", "subj_maths", "cat_clock",
                        lvl == "concept" || lvl == "basic" ? "age_3_5" : "age_5_8", 4, 12, diff, "bilingual",
                        "clock_time_group", "Clock & Time Curriculum", S(c, "title"), "", "⏰", 3, i, "course_class1_time_cal");
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_clock_detail (item_id, stage_level, hour, minute, show_seconds, rule_hi, speech_script, svg_url)
                        VALUES (@Id, @Lvl, @Hr, @Min, @Sec, @Rule, @Speech, '/kids-media/calendar/watch_parts_concept.svg')
                        ON CONFLICT (item_id) DO NOTHING;",
                        new
                        {
                            Id = id, Lvl = lvl, Hr = I(c, "hour", 3), Min = I(c, "minute", 0),
                            Sec = c.TryGetProperty("show_seconds", out var sv) && sv.ValueKind == JsonValueKind.True,
                            Rule = S(c, "rule"), Speech = S(c, "speech")
                        });
                    await AddKeywordsAsync(db, id, "clock_lesson", "kids_clock_detail", "teach", new[] { "clock", "watch", "ghadi", "time dekhna", "watch concept" }, 14);
                    i++;
                }
            }
        }
    }

    private static async Task SeedHabitsAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_habit_detail") > 0) return;

        using var doc = ReadSeed("habits_good_and_bad.json");
        if (doc != null)
        {
            int i = 1;
            foreach (var h in doc.RootElement.EnumerateArray())
            {
                string id = $"hab_{S(h, "id", i.ToString())}";
                await UpsertStudyHeaderAsync(db, id, "habit", "kids_habit_detail", "subj_moral", "cat_habits",
                    "age_3_5", 3, 9, "easy", "bilingual", "habits_good_bad", "Good vs Bad Habits 🌟",
                    S(h, "title"), "", "🧼", 2, i++, "course_lkg_foundation");
                await db.ExecuteAsync(@"
                    INSERT INTO kids_habit_detail (item_id, topic_key, good_action_en, good_action_hi, bad_action_en, bad_action_hi, moral_tip, image_url)
                    VALUES (@Id, @Topic, @GoodEn, @GoodHi, @BadEn, @BadHi, @Moral, '')
                    ON CONFLICT (item_id) DO NOTHING;",
                    new
                    {
                        Id = id, Topic = S(h, "id"),
                        GoodEn = h.TryGetProperty("good", out var g) ? S(g, "label") : "",
                        GoodHi = h.TryGetProperty("good", out var g2) ? S(g2, "speech") : "",
                        BadEn = h.TryGetProperty("bad", out var b) ? S(b, "label") : "",
                        BadHi = h.TryGetProperty("bad", out var b2) ? S(b2, "speech") : "",
                        Moral = S(h, "marquee_text") + " " + S(h, "rhyme")
                    });
                await AddKeywordsAsync(db, id, "habit", "kids_habit_detail", "teach", new[] { S(h, "id"), S(h, "title"), "good habit", "bad habit" }, 11);
            }
        }

        using var doc2 = ReadSeed("good_habits.json");
        if (doc2 != null)
        {
            int i = 1;
            foreach (var gh in doc2.RootElement.EnumerateArray())
            {
                string id = $"ghab_{i:D2}";
                await UpsertStudyHeaderAsync(db, id, "habit", "kids_habit_detail", "subj_moral", "cat_habits",
                    "age_3_5", 3, 9, "easy", "hinglish", "habits_daily", "Daily Good Habits ⭐",
                    S(gh, "title"), "", "⭐", 2, 20 + i++);
                await db.ExecuteAsync(@"
                    INSERT INTO kids_habit_detail (item_id, topic_key, good_action_en, good_action_hi, bad_action_en, bad_action_hi, moral_tip, image_url)
                    VALUES (@Id, @Topic, @Good, @Desc, '', '', @Desc, @Img)
                    ON CONFLICT (item_id) DO NOTHING;",
                    new { Id = id, Topic = S(gh, "title"), Good = S(gh, "title"), Desc = S(gh, "desc"), Img = S(gh, "image_url") });
            }
        }
    }

    private static async Task SeedQuotesAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_quote_detail") > 0) return;
        using var doc = ReadSeed("daily_quotes_365.json");
        if (doc == null) return;
        foreach (var q in doc.RootElement.EnumerateArray())
        {
            int day = I(q, "day", 1);
            string month = S(q, "month", "Jan");
            string id = $"quote_{day:D3}";
            await UpsertStudyHeaderAsync(db, id, "daily_quote", "kids_quote_detail", "subj_moral", "cat_quotes",
                "age_5_8", 4, 12, "easy", "bilingual", $"quotes_{month.ToLowerInvariant()}", $"Daily Quotes — {month}",
                $"Day {day}: {S(q, "theme")}", S(q, "theme_hindi"), "💬", I(q, "stars_reward", 2), day);
            await db.ExecuteAsync(@"
                INSERT INTO kids_quote_detail (item_id, day_number, date_label, quote_en, quote_hi, author, theme, kid_takeaway)
                VALUES (@Id, @Day, @Dt, @En, @Hi, @Author, @Theme, @Take)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Day = day, Dt = S(q, "date"), En = S(q, "quote_english"), Hi = S(q, "quote_hindi"), Author = S(q, "author_or_character"), Theme = S(q, "theme"), Take = S(q, "kid_takeaway") });
        }
    }

    private static async Task SeedRhymesAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_rhyme_detail") > 0) return;
        using var doc = ReadSeed("rhymes.json");
        if (doc == null) return;
        int i = 1;
        foreach (var r in doc.RootElement.EnumerateArray())
        {
            string id = S(r, "id", $"rhyme_{i:D3}");
            string lang = S(r, "language", "hindi").ToLowerInvariant() == "english" ? "en" : "hi";
            await UpsertStudyHeaderAsync(db, id, "rhyme", "kids_rhyme_detail", "subj_music", "cat_rhymes",
                "age_3_5", 3, 8, "easy", lang, lang == "hi" ? "rhymes_hindi" : "rhymes_english",
                lang == "hi" ? "Hindi Balgeet 🎵" : "English Nursery Rhymes 🎶", S(r, "title"), "", "🎵", 2, i++);
            await db.ExecuteAsync(@"
                INSERT INTO kids_rhyme_detail (item_id, language_tag, lyrics_lines_json, tune_hint)
                VALUES (@Id, @Lang, @Lyrics::jsonb, @Tune)
                ON CONFLICT (item_id) DO NOTHING;",
                new
                {
                    Id = id, Lang = S(r, "language", "hindi"),
                    Lyrics = r.TryGetProperty("lyrics", out var ly) ? ly.GetRawText() : "[]",
                    Tune = S(r, "speech")
                });
        }
    }

    private static async Task SeedPlacesAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_place_detail") == 0)
        {
            using var doc = ReadSeed("places_explorer.json");
            if (doc != null)
            {
                int i = 1;
                foreach (var p in doc.RootElement.EnumerateArray())
                {
                    string id = $"place_{S(p, "id", i.ToString())}";
                    string name = S(p, "name");
                    await UpsertStudyHeaderAsync(db, id, "place", "kids_place_detail", "subj_gk", "cat_places",
                        "age_5_8", 4, 12, "easy", "hinglish", $"places_{S(p, "category", "india").ToLowerInvariant()}",
                        $"Safari — {S(p, "category", "India")}", name, "", S(p, "emoji", "🏛️"), 3, i++);
                    string firstImg = "";
                    if (p.TryGetProperty("gallery_images", out var gal) && gal.ValueKind == JsonValueKind.Array && gal.GetArrayLength() > 0)
                        firstImg = gal[0].GetString() ?? "";
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_place_detail (item_id, place_name, city_state, country, fun_fact_hi, fun_fact_en, gallery_json, image_url)
                        VALUES (@Id, @Name, @City, 'India', @Speech, @Hook, @Gal::jsonb, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new
                        {
                            Id = id, Name = name, City = $"{S(p, "city")}, {S(p, "state")}".Trim(' ', ','),
                            Speech = S(p, "voice_speech"), Hook = S(p, "kids_hook"),
                            Gal = p.TryGetProperty("gallery_images", out var gal2) ? gal2.GetRawText() : "[]",
                            Img = firstImg
                        });
                    await AddKeywordsAsync(db, id, "place", "kids_place_detail", "teach", new[] { name, S(p, "city") }, 9);
                }
            }
        }

        // Merge any unique landmarks from places_landmarks.json not already present in kids_place_detail
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_place_detail WHERE item_id LIKE 'plm_%'") == 0)
        {
            using var lmDoc = ReadSeed("places_landmarks.json");
            if (lmDoc != null)
            {
                var existingNames = (await db.QueryAsync<string>("SELECT LOWER(place_name) FROM kids_place_detail")).ToHashSet();
                int idx = 100;
                foreach (var lm in lmDoc.RootElement.EnumerateArray())
                {
                    string name = S(lm, "name");
                    string baseName = name.Split('(')[0].Trim().ToLowerInvariant();
                    if (string.IsNullOrWhiteSpace(name) || existingNames.Any(en => en.Contains(baseName) || baseName.Contains(en.Split('(')[0].Trim())))
                        continue;

                    string rawId = S(lm, "id", idx.ToString()).Replace("place_", "");
                    string id = $"plm_{rawId}";
                    string img = S(lm, "photo_url");
                    string built = $"{S(lm, "built_by")} ({S(lm, "year")})".Trim(' ', '(', ')');
                    string factEn = string.IsNullOrWhiteSpace(built) ? $"{name} in {S(lm, "city")}" : $"Built by {built} in {S(lm, "city")}";
                    await UpsertStudyHeaderAsync(db, id, "place", "kids_place_detail", "subj_gk", "cat_places",
                        "age_5_8", 4, 12, "easy", "hinglish", "places_heritage", "Indian Monuments & Landmarks 🏛️",
                        name, "", "🏛️", 3, idx++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_place_detail (item_id, place_name, city_state, country, fun_fact_hi, fun_fact_en, gallery_json, image_url)
                        VALUES (@Id, @Name, @City, 'India', @Hi, @En, @Gal::jsonb, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new
                        {
                            Id = id, Name = name, City = $"{S(lm, "city")}, {S(lm, "state")}".Trim(' ', ','),
                            Hi = S(lm, "hindi_description"), En = factEn,
                            Gal = string.IsNullOrWhiteSpace(img) ? "[]" : JsonSerializer.Serialize(new[] { img }),
                            Img = img
                        });
                    await AddKeywordsAsync(db, id, "place", "kids_place_detail", "teach", new[] { name, baseName, S(lm, "city") }, 10);
                    existingNames.Add(name.ToLowerInvariant());
                }
            }
        }
    }

    private static async Task SeedCuriosityRiddlesRoleplayAsync(IDbConnection db)
    {
        int i = 1;
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_curiosity_detail WHERE item_subtype IN ('curiosity','riddle','roleplay')") == 0)
        {
            using var cDoc = ReadSeed("curiosity_bank.json");
            if (cDoc != null)
            {
                foreach (var c in cDoc.RootElement.EnumerateArray())
                {
                    string id = S(c, "id", $"cur_{i:D2}");
                    await UpsertStudyHeaderAsync(db, id, "curiosity", "kids_curiosity_detail", "subj_science", "cat_curiosity",
                        "age_5_8", 4, 12, "easy", "hinglish", "curiosity_why", "Science Why? Questions 🔬",
                        S(c, "question"), S(c, "english_question"), "🔬", 3, i++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_curiosity_detail (item_id, item_subtype, topic_tag, question_prompt, answer_text, fun_fact, image_url)
                        VALUES (@Id, 'curiosity', @Tag, @Q, @Ans, @Fact, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Tag = S(c, "question"), Q = S(c, "question"), Ans = S(c, "simple_explanation"), Fact = S(c, "fun_fact"), Img = S(c, "image_url") });
                }
            }
            using var rDoc = ReadSeed("riddles_bank.json");
            if (rDoc != null)
            {
                foreach (var r in rDoc.RootElement.EnumerateArray())
                {
                    string id = S(r, "id", $"rid_{i:D2}");
                    await UpsertStudyHeaderAsync(db, id, "curiosity", "kids_curiosity_detail", "subj_gk", "cat_curiosity",
                        "age_5_8", 4, 12, "easy", "hinglish", "riddles_paheli", "Paheliyan (Riddles) 🧩",
                        S(r, "riddle"), S(r, "english"), "🧩", 3, i++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_curiosity_detail (item_id, item_subtype, question_prompt, answer_text, hint_text, extra_json, image_url)
                        VALUES (@Id, 'riddle', @Q, @Ans, @Hint, @Extra::jsonb, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Q = S(r, "riddle"), Ans = S(r, "correct_option"), Hint = S(r, "hint"), Extra = r.GetRawText(), Img = S(r, "image_url") });
                }
            }
            using var rpDoc = ReadSeed("roleplay_missions.json");
            if (rpDoc != null)
            {
                foreach (var rp in rpDoc.RootElement.EnumerateArray())
                {
                    string id = S(rp, "id", $"rp_{i:D2}");
                    await UpsertStudyHeaderAsync(db, id, "curiosity", "kids_curiosity_detail", "subj_moral", "cat_curiosity",
                        "age_5_8", 4, 10, "easy", "hinglish", "roleplay_missions", "Roleplay Missions 🎭",
                        S(rp, "title"), "", "🎭", 4, i++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_curiosity_detail (item_id, item_subtype, question_prompt, answer_text, extra_json, image_url)
                        VALUES (@Id, 'roleplay', @Title, @RoleAi, @Extra::jsonb, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Title = S(rp, "title"), RoleAi = S(rp, "role_ai"), Extra = rp.GetRawText(), Img = S(rp, "image_url") });
                }
            }
        }

        // Seed Everyday Knowledge (30 safety, science, India & space Q&As from everyday_knowledge.json)
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_curiosity_detail WHERE item_subtype = 'everyday_knowledge'") == 0)
        {
            using var ekDoc = ReadSeed("everyday_knowledge.json");
            if (ekDoc != null)
            {
                int ekIdx = 100;
                foreach (var ek in ekDoc.RootElement.EnumerateArray())
                {
                    string id = S(ek, "id", $"ek_{ekIdx:D2}");
                    string topic = S(ek, "topic", "gk");
                    string subj = topic is "science" or "plants" or "human_body" or "nature" or "space" ? "subj_science" : "subj_gk";
                    string qText = S(ek, "question");
                    string ansText = S(ek, "answer");
                    await UpsertStudyHeaderAsync(db, id, "curiosity", "kids_curiosity_detail", subj, "cat_curiosity",
                        "age_5_8", 4, 12, "easy", "hinglish", $"everyday_{topic}", $"Everyday Knowledge — {topic.ToUpperInvariant()}",
                        qText, "", "🌍", 3, ekIdx++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_curiosity_detail (item_id, item_subtype, topic_tag, question_prompt, answer_text)
                        VALUES (@Id, 'everyday_knowledge', @Topic, @Q, @Ans)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Topic = topic, Q = qText, Ans = ansText });
                    await AddKeywordsAsync(db, id, "curiosity", "kids_curiosity_detail", "teach",
                        new[] { id.Replace("ek_", "").Replace("_", " "), topic }, 10);
                }
            }
        }
    }

    private static async Task SeedReadingWordsAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_reading_detail WHERE curriculum_tier IN ('nursery','primary')") == 0)
        {
            int i = 1;
            using var hDoc = ReadSeed("hindi_reading_words.json");
            if (hDoc != null)
            {
                foreach (var w in hDoc.RootElement.EnumerateArray())
                {
                    string id = S(w, "id", $"hword_{i:D3}");
                    await UpsertStudyHeaderAsync(db, id, "reading_word", "kids_reading_detail", "subj_hindi", "cat_phonics",
                        "age_3_5", 3, 9, "easy", "hi", "reading_hindi", "Hindi Shabda Reading 📖",
                        S(w, "word"), S(w, "meaning"), "📖", 2, i++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_reading_detail (item_id, language_tag, curriculum_tier, word, phonetic_tip, hindi_meaning, example_sentence, image_url)
                        VALUES (@Id, 'hindi', @Tier, @Word, @Tip, @Mean, @Sent, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Tier = S(w, "curriculum_tier", "nursery"), Word = S(w, "word"), Tip = S(w, "phonics_speech"), Mean = S(w, "meaning"), Sent = S(w, "sentence"), Img = S(w, "image_url") });
                }
            }
            using var eDoc = ReadSeed("english_reading_words.json");
            if (eDoc != null)
            {
                foreach (var w in eDoc.RootElement.EnumerateArray())
                {
                    string wordStr = S(w, "word");
                    string id = $"eword_{S(w, "id", i.ToString())}";
                    string diff = S(w, "difficulty", "easy").ToLowerInvariant() is "medium" or "hard" ? S(w, "difficulty").ToLowerInvariant() : "easy";
                    await UpsertStudyHeaderAsync(db, id, "reading_word", "kids_reading_detail", "subj_english", "cat_phonics",
                        diff == "easy" ? "age_3_5" : "age_5_8", 4, 11, diff, "bilingual",
                        $"phonics_{S(w, "vowel_group", "core").ToLowerInvariant()}", $"English Phonics — {S(w, "vowel_group", "Core")}",
                        wordStr, S(w, "hindi_word"), "🔤", 2, i++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_reading_detail (item_id, language_tag, curriculum_tier, vowel_group, word, syllables, phonetic_tip, hindi_meaning, example_sentence, image_url)
                        VALUES (@Id, 'english', @Tier, @Vg, @Word, @Syl, @Tip, @Hi, @Sent, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new
                        {
                            Id = id, Tier = S(w, "curriculum_tier", "primary"), Vg = S(w, "vowel_group"),
                            Word = wordStr, Syl = S(w, "syllables"), Tip = S(w, "phonics_speech"),
                            Hi = S(w, "hindi_word"), Sent = S(w, "sentence"), Img = S(w, "image_url")
                        });
                }
            }
        }

        // Seed Playgroup -> Class 2 Primary Vocabulary (518 words from primary_class2_vocabulary.json)
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_reading_detail WHERE curriculum_tier = 'class2_vocab'") == 0)
        {
            using var pDoc = ReadSeed("primary_class2_vocabulary.json");
            if (pDoc != null)
            {
                int pvIdx = 1000;
                foreach (var w in pDoc.RootElement.EnumerateArray())
                {
                    string rawId = S(w, "id", $"pv_{pvIdx}");
                    string id = $"vocab_{rawId}";
                    string wordStr = S(w, "word");
                    string lvlName = S(w, "level_name", "primary");
                    string cat = S(w, "category", "general");
                    string diff = S(w, "difficulty", "easy").ToLowerInvariant() is "medium" or "hard" ? S(w, "difficulty").ToLowerInvariant() : "easy";
                    string sylText = w.TryGetProperty("syllables", out var sy) ? sy.GetRawText() : "[]";
                    await UpsertStudyHeaderAsync(db, id, "reading_word", "kids_reading_detail", "subj_english", "cat_phonics",
                        diff == "easy" ? "age_3_5" : (diff == "medium" ? "age_5_8" : "age_9_12"), 3, 12, diff, "bilingual",
                        $"vocab_{lvlName.ToLowerInvariant()}", $"Vocabulary — {lvlName.ToUpperInvariant()} ({cat})",
                        wordStr, S(w, "hindi_word"), "📚", 2, pvIdx++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_reading_detail (item_id, language_tag, curriculum_tier, vowel_group, word, syllables, phonetic_tip, hindi_meaning, example_sentence, image_url)
                        VALUES (@Id, 'english', 'class2_vocab', @Vg, @Word, @Syl, @Tip, @Hi, @Sent, @Img)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new
                        {
                            Id = id, Vg = cat, Word = wordStr, Syl = sylText,
                            Tip = $"{S(w, "phonics_speech")} {S(w, "syllable_speech")}".Trim(),
                            Hi = $"{S(w, "hindi_word")} ({S(w, "hindi_translit")})".Trim(' ', '(', ')'),
                            Sent = S(w, "sample_sentence"), Img = S(w, "image_url")
                        });
                }
            }
        }
    }

    private static async Task SeedStoriesScenesAsync(IDbConnection db)
    {
        using var doc = ReadSeed("stories.json");
        if (doc == null) return;
        int i = 1;
        foreach (var st in doc.RootElement.EnumerateArray())
        {
            string id = $"story_{S(st, "id", i.ToString())}";
            await UpsertStudyHeaderAsync(db, id, "story", "kids_story_detail", "subj_moral", "cat_stories",
                "age_3_5", 3, 10, "easy", "bilingual", "stories_group", "Illustrated Moral Stories 📖",
                S(st, "title"), S(st, "hindi_title"), "📖", 4, i++);
            await db.ExecuteAsync(@"
                INSERT INTO kids_story_detail (item_id, moral_text, summary_text)
                VALUES (@Id, @Moral, @Title)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Moral = S(st, "moral"), Title = S(st, "title") });
            if (st.TryGetProperty("scenes", out var scenes) && scenes.ValueKind == JsonValueKind.Array)
            {
                foreach (var sc in scenes.EnumerateArray())
                {
                    int sNum = I(sc, "scene_num", 1);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_story_scene (id, story_item_id, scene_order, scene_title, narration_hi, narration_en, scene_image_url)
                        VALUES (@Sid, @Id, @Ord, @Title, @Speech, @Text, @Img)
                        ON CONFLICT (id) DO NOTHING;",
                        new { Sid = $"{id}_s{sNum}", Id = id, Ord = sNum, Title = S(sc, "title"), Speech = S(sc, "speech"), Text = S(sc, "text"), Img = S(sc, "image_url") });
                }
            }
        }
    }

    private static async Task SeedQuizzesAsync(IDbConnection db)
    {
        int i = 1;
        using var qDoc = ReadSeed("quiz_bank.json");
        if (qDoc != null)
        {
            foreach (var q in qDoc.RootElement.EnumerateArray())
            {
                string id = $"qb_{S(q, "id", i.ToString())}";
                await UpsertStudyHeaderAsync(db, id, "quiz", "kids_quiz_detail", "subj_gk", "cat_animals",
                    "age_5_8", 4, 12, "easy", "hinglish", "quiz_general", "GK & Brain Quizzes ❓",
                    S(q, "question"), "", "❓", 3, i++);
                await db.ExecuteAsync(@"
                    INSERT INTO kids_quiz_detail (item_id, question_text, options_json, correct_index, explanation, hint_text)
                    VALUES (@Id, @Q, @Opts::jsonb, @Corr, @Expl, @Hint)
                    ON CONFLICT (item_id) DO NOTHING;",
                    new
                    {
                        Id = id, Q = S(q, "question"),
                        Opts = q.TryGetProperty("options", out var opts) ? opts.GetRawText() : "[]",
                        Corr = I(q, "correct_index", 0), Expl = S(q, "explanation"), Hint = S(q, "voice_hint")
                    });
            }
        }

        using var vDoc = ReadSeed("visual_quiz_bank.json");
        if (vDoc != null)
        {
            foreach (var prop in vDoc.RootElement.EnumerateObject())
            {
                var v = prop.Value;
                string id = $"vquiz_{prop.Name.ToLowerInvariant()}";
                string corr = S(v, "correct");
                await UpsertStudyHeaderAsync(db, id, "quiz", "kids_quiz_detail", "subj_gk", "cat_animals",
                    "age_3_5", 3, 9, "easy", "hinglish", "quiz_visual_animals", "Pehchano Kaun? Visual Quiz 🦁",
                    S(v, "question"), "", "🦁", 3, i++);
                await db.ExecuteAsync(@"
                    INSERT INTO kids_quiz_detail (item_id, question_text, options_json, accepted_answers_json, correct_index, explanation, hint_text, image_url)
                    VALUES (@Id, @Q, @Opts::jsonb, @Acc::jsonb, 0, @Fact, @Clue, @Img)
                    ON CONFLICT (item_id) DO NOTHING;",
                    new
                    {
                        Id = id, Q = S(v, "question"),
                        Opts = v.TryGetProperty("options", out var opts) ? opts.GetRawText() : "[]",
                        Acc = JsonSerializer.Serialize(new[] { prop.Name, corr.ToLowerInvariant() }),
                        Fact = S(v, "fact"), Clue = S(v, "clue"), Img = S(v, "image_url")
                    });
                await AddKeywordsAsync(db, id, "quiz", "kids_quiz_detail", "photo",
                    new[] { $"{prop.Name} pic", $"{prop.Name} photo", prop.Name, corr.Split('(')[0].Trim() }, 12);
            }
        }
    }

    private static async Task SeedMediaResourcesAsync(IDbConnection db)
    {
        if (await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_media_detail WHERE media_subtype IN ('video','instrument','flashcard')") > 0) return;
        int i = 1;
        using var vDoc = ReadSeed("kids_videos.json");
        if (vDoc != null)
        {
            foreach (var grp in vDoc.RootElement.EnumerateObject())
            {
                if (grp.Value.ValueKind != JsonValueKind.Array) continue;
                foreach (var vid in grp.Value.EnumerateArray())
                {
                    string id = $"vid_{S(vid, "id", i.ToString())}";
                    await UpsertStudyHeaderAsync(db, id, "media", "kids_media_detail", "subj_music", "cat_media",
                        "age_3_5", 3, 10, "easy", "hinglish", $"video_{grp.Name}", $"Videos — {grp.Name}",
                        S(vid, "title"), "", "🎬", 2, i++);
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_media_detail (item_id, media_subtype, media_url, config_json)
                        VALUES (@Id, 'video', @Url, @Cfg::jsonb)
                        ON CONFLICT (item_id) DO NOTHING;",
                        new { Id = id, Url = S(vid, "video_url"), Cfg = vid.GetRawText() });
                }
            }
        }
        using var mDoc = ReadSeed("musical_instruments.json");
        if (mDoc != null && mDoc.RootElement.TryGetProperty("instruments", out var insts))
        {
            foreach (var inst in insts.EnumerateArray())
            {
                string id = $"inst_{S(inst, "id", i.ToString())}";
                await UpsertStudyHeaderAsync(db, id, "media", "kids_media_detail", "subj_music", "cat_media",
                    "age_3_5", 3, 10, "easy", "bilingual", "instruments_group", "Musical Instruments 🎹",
                    S(inst, "name"), S(inst, "hindi_name"), "🎹", 2, i++);
                await db.ExecuteAsync(@"
                    INSERT INTO kids_media_detail (item_id, media_subtype, media_url, config_json)
                    VALUES (@Id, 'instrument', @Url, @Cfg::jsonb)
                    ON CONFLICT (item_id) DO NOTHING;",
                    new { Id = id, Url = S(inst, "image_url"), Cfg = inst.GetRawText() });
            }
        }
        using var fcDoc = ReadSeed("learning_cards.json");
        if (fcDoc != null)
        {
            foreach (var fc in fcDoc.RootElement.EnumerateArray())
            {
                string id = $"fc_{S(fc, "id", i.ToString())}";
                await UpsertStudyHeaderAsync(db, id, "media", "kids_media_detail", "subj_gk", "cat_media",
                    "age_3_5", 3, 8, "easy", "bilingual", $"flash_{S(fc, "category", "general").ToLowerInvariant()}",
                    $"Flashcards — {S(fc, "category", "General")}", S(fc, "english_name"), S(fc, "hindi_name"), "🃏", 2, i++);
                await db.ExecuteAsync(@"
                    INSERT INTO kids_media_detail (item_id, media_subtype, media_url, config_json)
                    VALUES (@Id, 'flashcard', @Url, @Cfg::jsonb)
                    ON CONFLICT (item_id) DO NOTHING;",
                    new { Id = id, Url = S(fc, "image_url"), Cfg = fc.GetRawText() });
            }
        }
    }
}

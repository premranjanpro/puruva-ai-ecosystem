using System.Data;
using System.Text.Json;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsStudyHydrator
{
    private static readonly Random Rng = new();

    private static string CleanSingleOptionWord(string? raw)
    {
        var s = (raw ?? "").Trim();
        if (string.IsNullOrEmpty(s)) return "";
        // Strip leading "E se kya hota hai? E for " or "हिंदी अक्षर 'अ' से क्या होता है? अ से "
        var qIdx = s.LastIndexOf('?');
        if (qIdx >= 0 && qIdx + 1 < s.Length)
            s = s[(qIdx + 1)..].Trim();
        var forMatch = System.Text.RegularExpressions.Regex.Match(s, @"\bfor\s+(.+)$", System.Text.RegularExpressions.RegexOptions.IgnoreCase);
        if (forMatch.Success)
            s = forMatch.Groups[1].Value.Trim();
        else
        {
            var seMatch = System.Text.RegularExpressions.Regex.Match(s, @"^\S+\s+से\s+(.+)$");
            if (seMatch.Success)
                s = seMatch.Groups[1].Value.Trim();
        }
        // Strip trailing parenthetical translations like "(हाथी)" or "(Pomegranate)" and trailing "!"
        s = System.Text.RegularExpressions.Regex.Replace(s, @"\s*\([^)]*\)\s*!?\s*$", "").Trim().TrimEnd('!').Trim();
        return s;
    }

    private static List<string> ParseStringList(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return new();
        try
        {
            return JsonSerializer.Deserialize<List<string>>(json) ?? new();
        }
        catch
        {
            return new();
        }
    }

    public static async Task<object> GetDynamicGreetingAsync(IDbConnection db, string? childName, string? language = "hinglish")
    {
        var name = string.IsNullOrWhiteSpace(childName) ? "Champ" : childName.Trim();
        var rawLang = string.IsNullOrWhiteSpace(language) ? "hinglish" : language.Trim().ToLowerInvariant();
        var lang = rawLang switch
        {
            "hindi" or "hi" or "hi-in" => "hi",
            "english" or "en" or "en-in" or "en-us" => "en",
            _ => "hinglish"
        };
        var hour = DateTime.UtcNow.AddHours(5.5).Hour;
        var slot = hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening";

        var row = await db.QueryFirstOrDefaultAsync(
            @"SELECT t.id, t.title, t.emotion, t.suggested_tool AS ""suggestedTool"",
                     t.suggested_topic AS ""suggestedTopic"",
                     COALESCE(tr.template_text, tr_fb.template_text) AS ""templateText""
              FROM kids_greeting_template t
              LEFT JOIN kids_greeting_translation tr ON tr.greeting_id = t.id AND tr.language_code = @Lang
              LEFT JOIN kids_greeting_translation tr_fb ON tr_fb.greeting_id = t.id AND tr_fb.language_code = 'hinglish'
              WHERE t.is_active = TRUE
                AND (t.time_slot = @Slot OR t.time_slot = 'any')
                AND COALESCE(tr.template_text, tr_fb.template_text) IS NOT NULL
              ORDER BY CASE WHEN tr.template_text IS NOT NULL THEN 0 ELSE 1 END, RANDOM()
              LIMIT 1",
            new { Slot = slot, Lang = lang });

        if (row is null)
        {
            var fallbackText = lang == "en"
                ? $"Hello {name}! I am Puruva — let's play a fun quiz, story, or puzzle today!"
                : lang == "hi"
                    ? $"नमस्ते {name}! मैं पुरुवा हूँ — चलो आज मज़ेदार क्विज़, कहानी और पहेली खेलते हैं!"
                    : $"Namaste {name}! Main Puruva hoon — chalo aaj mazedar quiz, story aur puzzles khelte hain!";
            return new
            {
                id = "default_greet",
                text = fallbackText,
                emotion = "happy",
                suggestedTopic = "quiz",
                language = rawLang
            };
        }

        var rawText = ((string?)row.templateText ?? $"Namaste {name}!").Replace("{name}", name, StringComparison.OrdinalIgnoreCase);
        return new
        {
            id = row.id?.ToString() ?? "greet",
            text = rawText,
            emotion = (string?)row.emotion ?? "happy",
            suggestedTool = (string?)row.suggestedTool ?? "",
            suggestedTopic = (string?)row.suggestedTopic ?? "quiz",
            language = rawLang
        };
    }

    public static async Task<HashSet<string>> GetSeenItemIdsAsync(IDbConnection db, Guid userGuid, string? rawUserId = null)
    {
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var keys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        if (userGuid != Guid.Empty)
        {
            keys.Add(userGuid.ToString());
            var userAliases = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT phone, username FROM app_user WHERE id = @Uid LIMIT 1",
                new { Uid = userGuid });
            if (userAliases != null)
            {
                if (!string.IsNullOrWhiteSpace((string?)userAliases.phone)) keys.Add(((string)userAliases.phone).Trim());
                if (!string.IsNullOrWhiteSpace((string?)userAliases.username)) keys.Add(((string)userAliases.username).Trim());
            }
        }
        if (!string.IsNullOrWhiteSpace(rawUserId)) keys.Add(rawUserId.Trim());
        var keyArr = keys.ToArray();

        if (userGuid != Guid.Empty)
        {
            var msgIds = await db.QueryAsync<string>(@"
                SELECT DISTINCT COALESCE(payload_json->>'id', '')
                FROM ai_call_message
                WHERE user_id = @Uid
                  AND payload_json IS NOT NULL
                  AND COALESCE(payload_json->>'id', '') <> ''",
                new { Uid = userGuid });
            foreach (var x in msgIds) if (!string.IsNullOrWhiteSpace(x)) seen.Add(x.Trim());
        }

        if (keyArr.Length > 0)
        {
            var ansIds = await db.QueryAsync<string>(@"
                SELECT DISTINCT question_id FROM kids_answer_history
                WHERE user_id::text = ANY(@Keys) AND question_id IS NOT NULL",
                new { Keys = keyArr });
            foreach (var x in ansIds) if (!string.IsNullOrWhiteSpace(x)) seen.Add(x.Trim());

            var usageIds = await db.QueryAsync<string>(@"
                SELECT DISTINCT item_id FROM kids_study_usage_logs
                WHERE user_id::text = ANY(@Keys) AND item_id IS NOT NULL",
                new { Keys = keyArr });
            foreach (var x in usageIds) if (!string.IsNullOrWhiteSpace(x)) seen.Add(x.Trim());
        }
        return seen;
    }

    private static bool IsOrderedSeriesCategory(string cat) =>
        cat.Equals("alphabet", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("varnamala", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("swar", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("vyanjan", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("counting", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("maths_table", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("calendar", StringComparison.OrdinalIgnoreCase)
        || cat.Equals("clock_lesson", StringComparison.OrdinalIgnoreCase);

    public static async Task<object?> GetNextHydratedItemAsync(
        IDbConnection db,
        string? category = null,
        string? excludeId = null,
        string? userId = null,
        string? subMode = null,
        Guid userGuid = default)
    {
        var rawCat = category?.Trim() ?? "";
        var hasCat = !string.IsNullOrWhiteSpace(rawCat) && !rawCat.Equals("random", StringComparison.OrdinalIgnoreCase);
        var effectiveCat = rawCat.Equals("vyanjan", StringComparison.OrdinalIgnoreCase) || rawCat.Equals("swar", StringComparison.OrdinalIgnoreCase)
            ? "varnamala"
            : (rawCat.Equals("video", StringComparison.OrdinalIgnoreCase) || rawCat.Equals("instrument", StringComparison.OrdinalIgnoreCase) || rawCat.Equals("flashcard", StringComparison.OrdinalIgnoreCase))
                ? "media"
                : rawCat;

        if (userGuid == Guid.Empty && !string.IsNullOrWhiteSpace(userId))
            userGuid = await KidsChatAndMysteryEndpoints.ResolveKidsUserGuidAsync(db, userId);

        var seen = await GetSeenItemIdsAsync(db, userGuid, userId);
        if (!string.IsNullOrWhiteSpace(excludeId)) seen.Add(excludeId.Trim());

        var catFilter = hasCat
            ? "AND item_type = @Category"
            : "AND item_type IN ('quiz','story','alphabet','varnamala','habit','place','counting','maths_table','curiosity','rhyme','puzzle','reading_word','drawing_sketch','daily_quote','calendar','clock_lesson','media')";

        var extraJoin = rawCat.Equals("vyanjan", StringComparison.OrdinalIgnoreCase)
            ? "AND EXISTS (SELECT 1 FROM kids_varnamala_detail vd WHERE vd.item_id = kids_study_item.id AND LOWER(vd.group_kind) = 'vyanjan')"
            : rawCat.Equals("swar", StringComparison.OrdinalIgnoreCase)
                ? "AND EXISTS (SELECT 1 FROM kids_varnamala_detail vd WHERE vd.item_id = kids_study_item.id AND LOWER(vd.group_kind) = 'swar')"
                : (rawCat.Equals("video", StringComparison.OrdinalIgnoreCase) || rawCat.Equals("instrument", StringComparison.OrdinalIgnoreCase) || rawCat.Equals("flashcard", StringComparison.OrdinalIgnoreCase))
                    ? "AND EXISTS (SELECT 1 FROM kids_media_detail md WHERE md.item_id = kids_study_item.id AND LOWER(md.media_subtype) = @MediaSub)"
                    : "";

        if (!string.IsNullOrWhiteSpace(subMode))
        {
            var sm = subMode.Trim().ToLowerInvariant();
            if (sm == "jigsaw")
                extraJoin += " AND EXISTS (SELECT 1 FROM kids_puzzle_detail pd WHERE pd.item_id = kids_study_item.id AND LOWER(pd.puzzle_type) = 'jigsaw' AND COALESCE(pd.config_json->>'mode', '') = 'jigsaw_grid')";
            else if (sm == "order_sequence")
                extraJoin += " AND EXISTS (SELECT 1 FROM kids_puzzle_detail pd WHERE pd.item_id = kids_study_item.id AND LOWER(pd.puzzle_type) = 'order_sequence')";
            else if (sm == "true_false")
                extraJoin += " AND EXISTS (SELECT 1 FROM kids_quiz_detail qd WHERE qd.item_id = kids_study_item.id AND jsonb_array_length(qd.options_json::jsonb) = 2)";
            else if (sm == "four_options")
                extraJoin += " AND EXISTS (SELECT 1 FROM kids_quiz_detail qd WHERE qd.item_id = kids_study_item.id AND jsonb_array_length(qd.options_json::jsonb) = 4)";
        }

        var rows = (await db.QueryAsync<dynamic>(
            $@"SELECT id, item_type AS ""itemType"", detail_table AS ""detailTable"",
                      COALESCE(NULLIF(title_en, ''), title_hi, id) AS ""titleEn"",
                      COALESCE(NULLIF(title_hi, ''), title_en, '') AS ""titleHi"",
                      COALESCE(emoji, '🌟') AS emoji,
                      2 AS ""starsReward"",
                      COALESCE(sort_order, 0) AS ""sortOrder"",
                      COALESCE(ai_persona_hint, '') AS ""microPersona""
               FROM kids_study_item
               WHERE is_active = TRUE {catFilter} {extraJoin}
               ORDER BY sort_order ASC, id ASC",
            new { Category = effectiveCat, MediaSub = rawCat.ToLowerInvariant(), SubMode = subMode?.Trim().ToLowerInvariant() ?? "" })).ToList();

        if (rows.Count == 0) return null;

        dynamic? chosen = null;
        if (hasCat && IsOrderedSeriesCategory(rawCat))
        {
            // History-aware progression: if A..D (sortOrder 1..4) have been seen, pick E (sortOrder 5)!
            var seenOrders = rows
                .Where(r => seen.Contains((string)r.id))
                .Select(r => (int)r.sortOrder)
                .ToList();
            int maxSeenOrder = seenOrders.Count > 0 ? seenOrders.Max() : int.MinValue;
            chosen = rows.FirstOrDefault(r => !seen.Contains((string)r.id) && (int)r.sortOrder > maxSeenOrder)
                  ?? rows.FirstOrDefault(r => !seen.Contains((string)r.id))
                  ?? rows.First();
        }
        else
        {
            var unseen = rows.Where(r => !seen.Contains((string)r.id)).ToList();
            var pool = unseen.Count > 0 ? unseen : rows;
            chosen = pool[Rng.Next(pool.Count)];
        }

        return await HydrateItemAsync(db, chosen);
    }

    public static async Task<object?> SearchHydratedItemAsync(IDbConnection db, string q)
    {
        var term = $"%{(q ?? "").Trim()}%";
        var item = await db.QueryFirstOrDefaultAsync(
            @"SELECT id, item_type AS ""itemType"", detail_table AS ""detailTable"",
                     COALESCE(NULLIF(title_en, ''), title_hi, id) AS ""titleEn"",
                     COALESCE(NULLIF(title_hi, ''), title_en, '') AS ""titleHi"",
                     COALESCE(emoji, '🌟') AS emoji,
                     2 AS ""starsReward"",
                     COALESCE(ai_persona_hint, '') AS ""microPersona""
              FROM kids_study_item
              WHERE is_active = TRUE
                AND item_type <> 'greetings'
                AND (COALESCE(title_en,'') ILIKE @Term
                     OR COALESCE(title_hi,'') ILIKE @Term
                     OR id ILIKE @Term)
              ORDER BY RANDOM()
              LIMIT 1",
            new { Term = term });

        if (item is null) return null;
        return await HydrateItemAsync(db, item);
    }

    public static async Task<object?> GetHydratedItemByIdAsync(IDbConnection db, string? itemId)
    {
        if (string.IsNullOrWhiteSpace(itemId)) return null;
        var item = await db.QueryFirstOrDefaultAsync(
            @"SELECT id, item_type AS ""itemType"", detail_table AS ""detailTable"",
                     COALESCE(NULLIF(title_en, ''), title_hi, id) AS ""titleEn"",
                     COALESCE(NULLIF(title_hi, ''), title_en, '') AS ""titleHi"",
                     COALESCE(emoji, '🌟') AS emoji,
                     2 AS ""starsReward"",
                     COALESCE(ai_persona_hint, '') AS ""microPersona""
              FROM kids_study_item
              WHERE is_active = TRUE AND id = @Id
              LIMIT 1",
            new { Id = itemId.Trim() });

        if (item is null) return null;
        return await HydrateItemAsync(db, item);
    }

    public static async Task<List<dynamic>> SearchStudyCatalogAsync(IDbConnection db, string? q, string? domain, int limit = 15)
    {
        var cleanQ = (q ?? "").Trim();
        var cleanDom = (domain ?? "").Trim().ToLowerInvariant();
        var lim = Math.Clamp(limit, 1, 40);
        var likeTerm = $"%{cleanQ}%";
        var prefixTerm = $"{cleanQ}%";

        var rows = await db.QueryAsync<dynamic>(@"
            SELECT id,
                   item_type AS item_type,
                   COALESCE(NULLIF(title_en, ''), title_hi, id) AS title_en,
                   COALESCE(title_hi, '') AS title_hi,
                   COALESCE(group_name, item_type) AS group_name,
                   COALESCE(emoji, '🌟') AS emoji,
                   COALESCE(reward_stars, 2)::int AS reward_stars
            FROM kids_study_item
            WHERE is_active = TRUE
              AND item_type <> 'greetings'
              AND (@Dom = '' OR LOWER(item_type) = @Dom)
              AND (
                  @CleanQ = ''
                  OR COALESCE(title_en, '') ILIKE @LikeTerm
                  OR COALESCE(title_hi, '') ILIKE @LikeTerm
                  OR COALESCE(group_name, '') ILIKE @LikeTerm
                  OR id ILIKE @LikeTerm
              )
            ORDER BY
                CASE WHEN @CleanQ <> '' AND (COALESCE(title_en, '') ILIKE @PrefixTerm OR id ILIKE @PrefixTerm) THEN 0 ELSE 1 END,
                sort_order ASC,
                title_en ASC
            LIMIT @Lim;",
            new { Dom = cleanDom, CleanQ = cleanQ, LikeTerm = likeTerm, PrefixTerm = prefixTerm, Lim = lim });

        return rows.ToList();
    }

    private static async Task<object> HydrateItemAsync(IDbConnection db, dynamic item)
    {
        string id = item.id;
        string itemType = item.itemType;
        string titleEn = item.titleEn;
        string titleHi = item.titleHi;
        string emoji = item.emoji;
        int stars = item.starsReward > 0 ? (int)item.starsReward : 2;
        string microPersona = item.microPersona;

        switch (itemType)
        {
            case "quiz":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_quiz_detail WHERE item_id = @Id", new { Id = id });
                if (d != null)
                {
                    var optLabels = ParseStringList((string?)d.options_json);
                    var optImgs = ParseStringList((string?)d.option_images_json);
                    var options = optLabels.Select((lbl, idx) => new
                    {
                        label = lbl,
                        imageUrl = idx < optImgs.Count ? optImgs[idx] : ""
                    }).ToList();
                    var qText = (string?)d.question_text ?? titleEn;
                    var imgUrl = (string?)d.image_url ?? "";
                    if (string.IsNullOrWhiteSpace(imgUrl) && optLabels.Count == 2)
                        imgUrl = "/api/kids/art/general_trophy.png";
                    return new
                    {
                        id, category = itemType, bubbleType = "image_quiz_4opt", emoji,
                        title = qText, subtitle = titleHi,
                        imageUrl = imgUrl,
                        options,
                        correctIndex = (int?)d.correct_index ?? 0,
                        hint = (string?)d.hint_text ?? "Dhyan se photo dekho aur sahi option chuno!",
                        explanation = (string?)d.explanation ?? $"Shabash! Bilkul sahi jawab!",
                        rewardStars = Math.Max(stars, 3),
                        voiceText = qText,
                        microPersona
                    };
                }
                break;
            }

            case "story":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_story_detail WHERE item_id = @Id", new { Id = id });
                var scenes = (await db.QueryAsync(
                    @"SELECT scene_order AS ""sceneOrder"", scene_title AS ""sceneTitle"",
                             narration_hi AS ""narrationHi"", narration_en AS ""narrationEn"",
                             scene_image_url AS ""imageUrl""
                      FROM kids_story_scene WHERE story_item_id = @Id ORDER BY scene_order ASC",
                    new { Id = id })).ToList();
                var cover = (string?)d?.cover_image_url ?? (scenes.Count > 0 ? (string?)scenes[0].imageUrl : "") ?? "";
                var moral = (string?)d?.moral_text ?? "Hamesha sach bolo aur sabki madad karo!";
                var summary = (string?)d?.summary_text ?? "";
                var firstNarration = scenes.Count > 0 ? ((string?)scenes[0].narrationHi ?? (string?)scenes[0].narrationEn ?? titleEn) : (!string.IsNullOrWhiteSpace(summary) ? summary : titleEn);
                return new
                {
                    id, category = itemType, bubbleType = "story_scene", emoji = "📖",
                    title = titleEn, subtitle = titleHi,
                    summary,
                    imageUrl = cover,
                    moral,
                    scenes,
                    rewardStars = Math.Max(stars, 4),
                    voiceText = $"Chalo sunte hain kahani: {titleEn}! {firstNarration}",
                    microPersona
                };
            }

            case "habit":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_habit_detail WHERE item_id = @Id", new { Id = id });
                var good = (string?)d?.good_action_hi ?? (string?)d?.good_action_en ?? titleEn;
                var bad = (string?)d?.bad_action_hi ?? (string?)d?.bad_action_en ?? "";
                var moral = (string?)d?.moral_tip ?? "Achhi aadatein humein superstar banati hain!";
                return new
                {
                    id, category = itemType, bubbleType = "yes_no_card", emoji = "🌟",
                    title = titleEn,
                    subtitle = good,
                    imageUrl = (string?)d?.image_url ?? "",
                    yesLabel = "👍 Good Habit",
                    noLabel = "👎 Bad Habit",
                    correctIsYes = true,
                    explanation = moral,
                    rewardStars = 2,
                    voiceText = $"{good} — kya ye ek achhi aadat hai?",
                    microPersona
                };
            }

            case "place":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_place_detail WHERE item_id = @Id", new { Id = id });
                var placeName = (string?)d?.place_name ?? titleEn;
                var city = (string?)d?.city_state ?? "";
                var fact = (string?)d?.fun_fact_hi ?? (string?)d?.fun_fact_en ?? titleHi;
                return new
                {
                    id, category = itemType, bubbleType = "yes_no_card", emoji = "🏛️",
                    title = string.IsNullOrWhiteSpace(city) ? placeName : $"{placeName} ({city})",
                    subtitle = fact,
                    imageUrl = (string?)d?.image_url ?? "",
                    yesLabel = "👀 Dekha Hai!",
                    noLabel = "🧐 Nahi Dekha",
                    correctIsYes = true,
                    explanation = $"Wah! {fact}",
                    rewardStars = 2,
                    voiceText = $"Ye hai {placeName}! {fact} Kya tumne ise dekha hai?",
                    microPersona
                };
            }

            case "alphabet":
            case "varnamala":
            {
                var isAlpha = itemType == "alphabet";
                var d = await db.QueryFirstOrDefaultAsync(
                    isAlpha ? "SELECT * FROM kids_alphabet_detail WHERE item_id = @Id" : "SELECT * FROM kids_varnamala_detail WHERE item_id = @Id",
                    new { Id = id });
                string letter = (string?)d?.letter ?? titleEn;
                string rawWord = isAlpha ? ((string?)d?.word_en ?? titleEn) : ((string?)d?.word_hi ?? titleHi);
                string word = CleanSingleOptionWord(rawWord);
                if (string.IsNullOrWhiteSpace(word)) word = rawWord;
                string img = (string?)d?.image_url ?? "";
                string tip = isAlpha ? ((string?)d?.phonics_sound ?? "") : ((string?)d?.pronunciation_tip ?? "");

                var distractors = (await db.QueryAsync<string>(
                    isAlpha
                        ? "SELECT word_en FROM kids_alphabet_detail WHERE item_id <> @Id AND word_en IS NOT NULL ORDER BY RANDOM() LIMIT 3"
                        : "SELECT word_hi FROM kids_varnamala_detail WHERE item_id <> @Id AND word_hi IS NOT NULL ORDER BY RANDOM() LIMIT 3",
                    new { Id = id })).Select(CleanSingleOptionWord).Where(w => !string.IsNullOrWhiteSpace(w)).ToList();

                var allOpts = new List<string> { word };
                allOpts.AddRange(distractors);
                allOpts = allOpts.OrderBy(_ => Rng.Next()).ToList();
                var correctIdx = allOpts.IndexOf(word);

                return new
                {
                    id, category = itemType, bubbleType = "image_quiz_4opt", emoji,
                    title = $"{letter} — {titleEn}",
                    subtitle = string.IsNullOrWhiteSpace(tip) ? $"Batao '{letter}' se kya hota hai?" : tip,
                    imageUrl = img,
                    options = allOpts.Select(o => new { label = o, imageUrl = "" }).ToList(),
                    correctIndex = Math.Max(0, correctIdx),
                    hint = $"Shuruat '{letter}' se hoti hai!",
                    explanation = $"Shabash! {letter} for {word}!",
                    rewardStars = 2,
                    voiceText = $"Dekho! {letter} se kya hota hai? Sahi option par tap karo!",
                    microPersona
                };
            }

            case "counting":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_counting_detail WHERE item_id = @Id", new { Id = id });
                int num = (int?)d?.num_value ?? 5;
                string wordEn = (string?)d?.word_en ?? num.ToString();
                string wordHi = (string?)d?.word_hi ?? "";
                string vis = (string?)d?.emoji_visual ?? "⭐";
                var choices = new HashSet<int> { num };
                while (choices.Count < 4) choices.Add(Math.Max(1, num + Rng.Next(-3, 5)));
                var optList = choices.OrderBy(_ => Rng.Next()).ToList();
                return new
                {
                    id, category = itemType, bubbleType = "image_quiz_4opt", emoji = "🔢",
                    title = $"Count karo: {vis}",
                    subtitle = $"'{wordEn}' ({wordHi}) kaunsa number hai?",
                    imageUrl = "/api/kids/art/general_trophy.png",
                    options = optList.Select(n => new { label = n.ToString(), imageUrl = "" }).ToList(),
                    correctIndex = optList.IndexOf(num),
                    hint = $"Aaram se gino — {wordEn}!",
                    explanation = $"Bilkul sahi! {num} — {wordEn} ({wordHi})!",
                    rewardStars = 2,
                    voiceText = $"{wordEn}, yani {wordHi}, kaunsa number hai? Tap karo!",
                    microPersona
                };
            }

            case "maths_table":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_maths_table_detail WHERE item_id = @Id", new { Id = id });
                int t = (int?)d?.table_number ?? 2;
                int mult = Rng.Next(2, 10);
                int ans = t * mult;
                var choices = new HashSet<int> { ans };
                while (choices.Count < 4) choices.Add(Math.Max(1, ans + Rng.Next(-4, 6)));
                var optList = choices.OrderBy(_ => Rng.Next()).ToList();
                return new
                {
                    id, category = itemType, bubbleType = "image_quiz_4opt", emoji = "✖️",
                    title = $"Table of {t}:  {t} × {mult} = ?",
                    subtitle = (string?)d?.hinglish_chant ?? $"{t} ka pahada bolo!",
                    imageUrl = "/api/kids/art/general_trophy.png",
                    options = optList.Select(n => new { label = n.ToString(), imageUrl = "" }).ToList(),
                    correctIndex = optList.IndexOf(ans),
                    hint = $"{t} ko {mult} baar jodo!",
                    explanation = $"Superstar! {t} × {mult} = {ans}!",
                    rewardStars = 3,
                    voiceText = $"{t} into {mult} kitna hota hai? Sahi number chuno!",
                    microPersona
                };
            }

            case "curiosity":
            case "puzzle":
            {
                var isCur = itemType == "curiosity";
                var d = await db.QueryFirstOrDefaultAsync(
                    isCur ? "SELECT * FROM kids_curiosity_detail WHERE item_id = @Id" : "SELECT * FROM kids_puzzle_detail WHERE item_id = @Id",
                    new { Id = id });
                string q = isCur ? ((string?)d?.question_prompt ?? titleEn) : ((string?)d?.prompt_text ?? titleEn);
                string ans = isCur ? ((string?)d?.answer_text ?? (string?)d?.fun_fact ?? titleHi) : ((string?)d?.explanation ?? titleHi);
                string hint = (string?)d?.hint_text ?? "Thoda socho champ!";
                string img = (string?)d?.image_url ?? "";
                string pType = isCur ? "curiosity" : ((string?)d?.puzzle_type ?? "jigsaw");
                object? cfgObj = null;
                if (!isCur && !string.IsNullOrWhiteSpace((string?)d?.config_json))
                {
                    try { cfgObj = JsonSerializer.Deserialize<JsonElement>((string)d.config_json); } catch { }
                }
                return new
                {
                    id, category = itemType, puzzleType = pType, config = cfgObj,
                    bubbleType = isCur ? "riddle_reveal" : (pType == "order_sequence" ? "puzzle_sequence" : pType == "jigsaw" ? "puzzle_jigsaw" : "riddle_reveal"),
                    emoji = isCur ? "🔬" : "🧩",
                    title = q,
                    subtitle = titleHi,
                    imageUrl = img,
                    hint,
                    answerText = ans,
                    rewardStars = isCur ? 2 : 3,
                    voiceText = q,
                    microPersona
                };
            }

            case "rhyme":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_rhyme_detail WHERE item_id = @Id", new { Id = id });
                var lines = ParseStringList((string?)d?.lyrics_lines_json);
                var body = lines.Count > 0 ? string.Join("\n", lines) : titleHi;
                var lowerTitle = titleEn.ToLowerInvariant();
                var rhymeImg = lowerTitle.Contains("machli") || lowerTitle.Contains("fish")
                    ? "/api/kids/art/water_animals_fish.png"
                    : (lowerTitle.Contains("chidiya") || lowerTitle.Contains("owl") || lowerTitle.Contains("bird"))
                        ? "/api/kids/art/birds_owl.png"
                        : (lowerTitle.Contains("chanda") || lowerTitle.Contains("twinkle") || lowerTitle.Contains("star") || lowerTitle.Contains("moon"))
                            ? "/api/kids/art/space_planet.png"
                            : "/api/kids/art/general_trophy.png";
                return new
                {
                    id, category = itemType, bubbleType = "quote_or_rhyme", emoji = "🎵",
                    title = titleEn,
                    subtitle = body,
                    imageUrl = rhymeImg,
                    rewardStars = 1,
                    voiceText = $"{titleEn}. {string.Join(" ", lines.Take(4))}",
                    microPersona
                };
            }

            case "daily_quote":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_quote_detail WHERE item_id = @Id", new { Id = id });
                var qEn = (string?)d?.quote_en ?? titleEn;
                var qHi = (string?)d?.quote_hi ?? titleHi;
                var takeaway = (string?)d?.kid_takeaway ?? "";
                return new
                {
                    id, category = itemType, bubbleType = "quote_or_rhyme", emoji = "💬",
                    title = titleEn,
                    subtitle = $"{qEn}\n{qHi}" + (string.IsNullOrWhiteSpace(takeaway) ? "" : $"\n✨ {takeaway}"),
                    imageUrl = "/api/kids/art/general_trophy.png",
                    rewardStars = 1,
                    voiceText = string.IsNullOrWhiteSpace(qHi) ? qEn : qHi,
                    microPersona
                };
            }

            case "drawing_sketch":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_drawing_detail WHERE item_id = @Id", new { Id = id });
                var regions = (await db.QueryAsync(
                    @"SELECT id, region_id AS ""regionId"",
                             COALESCE(NULLIF(label_en, ''), region_id) AS ""partName"",
                             label_hi AS ""labelHi"",
                             target_color AS ""targetColor""
                      FROM kids_drawing_region
                      WHERE sketch_item_id = @Id
                      ORDER BY step_order ASC
                      LIMIT 12",
                    new { Id = id })).ToList();
                return new
                {
                    id, category = itemType, bubbleType = "drawing_card", emoji = "🎨",
                    title = $"Drawing Studio: {titleEn}",
                    subtitle = titleHi,
                    imageUrl = (string?)d?.svg_url ?? "",
                    regions,
                    rewardStars = 4,
                    voiceText = $"Chalo {titleEn} draw aur color karte hain!",
                    microPersona
                };
            }

            case "calendar":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_calendar_detail WHERE item_id = @Id", new { Id = id });
                string nameEn = (string?)d?.name_en ?? titleEn;
                string nameHi = (string?)d?.name_hi ?? titleHi;
                string kind = (string?)d?.calendar_kind ?? "weekday";
                string tip = (string?)d?.tip ?? "";
                string season = (string?)d?.season ?? "";
                string daysCnt = (string?)d?.days_count ?? "";
                string sub = string.Join(" • ", new[] { nameHi, daysCnt, season, tip }.Where(s => !string.IsNullOrWhiteSpace(s)));
                return new
                {
                    id, category = itemType, bubbleType = "study_flashcard", emoji = "📅",
                    title = $"{nameEn} ({kind})",
                    subtitle = string.IsNullOrWhiteSpace(sub) ? titleHi : sub,
                    imageUrl = (string?)d?.image_url ?? "",
                    rewardStars = 2,
                    voiceText = $"Aaj seekhte hain {nameEn}! Hindi mein {nameHi}. {tip}",
                    microPersona
                };
            }

            case "clock_lesson":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_clock_detail WHERE item_id = @Id", new { Id = id });
                int hr = (int?)d?.hour ?? 3;
                int min = (int?)d?.minute ?? 0;
                string timeLabel = $"{hr}:{min:D2}";
                string ruleHi = (string?)d?.rule_hi ?? (string?)d?.rule_en ?? titleHi;
                string script = (string?)d?.speech_script ?? $"Ghadi mein abhi {timeLabel} baje hain! {ruleHi}";
                return new
                {
                    id, category = itemType, bubbleType = "study_flashcard", emoji = "🕰️",
                    title = $"Clock Time: {timeLabel} — {titleEn}",
                    subtitle = ruleHi,
                    imageUrl = (string?)d?.svg_url ?? "",
                    rewardStars = 2,
                    voiceText = script,
                    microPersona
                };
            }

            case "reading_word":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_reading_detail WHERE item_id = @Id", new { Id = id });
                var word = (string?)d?.word ?? titleEn;
                var sylParts = ParseStringList((string?)d?.syllables);
                var syl = sylParts.Count > 0 ? string.Join(" • ", sylParts) : word;
                var hi = (string?)d?.hindi_meaning ?? titleHi;
                var tip = (string?)d?.phonetic_tip ?? $"Dheere se bolo: {syl} — phir poora shabd '{word}' bolkar sunao!";
                return new
                {
                    id, category = itemType, bubbleType = "study_flashcard", emoji = "🗣️",
                    title = $"{word}  ({syl})",
                    subtitle = $"{hi}" + (string.IsNullOrWhiteSpace((string?)d?.example_sentence) ? "" : $" • {(string?)d?.example_sentence}"),
                    phoneticTip = tip,
                    speakKeyword = word,
                    requiredInputMode = "speak_or_type",
                    imageUrl = string.IsNullOrWhiteSpace((string?)d?.image_url) ? $"/api/kids/reading-art/{id}.svg" : (string)d!.image_url,
                    rewardStars = 2,
                    voiceText = $"Bolo mere saath: {word}! {tip}",
                    microPersona
                };
            }

            case "media":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT media_subtype, media_url, config_json::text AS config_json FROM kids_media_detail WHERE item_id = @Id", new { Id = id });
                var sub = ((string?)d?.media_subtype ?? "flashcard").ToLowerInvariant();
                var mUrl = (string?)d?.media_url ?? "";
                if (sub == "video")
                {
                    var resolvedVideoUrl = string.IsNullOrWhiteSpace(mUrl) || mUrl.Contains("commondatastorage.googleapis.com", StringComparison.OrdinalIgnoreCase)
                        ? $"/kids-media/videos/{id}.mp4"
                        : mUrl;
                    return new
                    {
                        id, category = "video", bubbleType = "video_player", emoji = "🎬",
                        title = titleEn,
                        subtitle = string.IsNullOrWhiteSpace(titleHi) ? "Learning Video" : titleHi,
                        imageUrl = "",
                        videoUrl = resolvedVideoUrl,
                        rewardStars = Math.Max(stars, 2),
                        voiceText = $"Chalo {titleEn} video dekhte hain!",
                        microPersona
                    };
                }
                if (sub == "instrument")
                {
                    return new
                    {
                        id, category = "instrument", bubbleType = "instrument_pad", emoji = "🎹",
                        title = titleEn,
                        subtitle = string.IsNullOrWhiteSpace(titleHi) ? "Musical Instrument & Rhythm" : titleHi,
                        imageUrl = mUrl,
                        rewardStars = Math.Max(stars, 2),
                        voiceText = $"Chalo {titleEn} bajate aur seekhte hain!",
                        microPersona
                    };
                }
                return new
                {
                    id, category = sub, bubbleType = "study_flashcard", emoji,
                    title = titleEn, subtitle = titleHi, imageUrl = mUrl,
                    rewardStars = stars, voiceText = $"Chalo {titleEn} dekhte hain!", microPersona
                };
            }

            case "video":
            {
                var vUrl = id switch
                {
                    "vid_abc_song" => "/kids-media/videos/vid_abc_song.mp4",
                    "vid_counting_1_10" => "/kids-media/videos/vid_counting_1_10.mp4",
                    "vid_animals_safari" => "/kids-media/videos/vid_animals_safari.mp4",
                    "vid_solar_system" => "/kids-media/videos/vid_solar_system.mp4",
                    "vid_good_habits" => "/kids-media/videos/vid_good_habits.mp4",
                    _ => $"/kids-media/videos/{id}.mp4"
                };
                return new
                {
                    id, category = itemType, bubbleType = "video_player", emoji,
                    title = titleEn,
                    subtitle = titleHi,
                    imageUrl = "",
                    videoUrl = vUrl,
                    rewardStars = stars,
                    voiceText = $"Chalo {titleEn} dekhte hain!",
                    microPersona
                };
            }

            case "instrument":
            {
                return new
                {
                    id, category = itemType, bubbleType = "instrument_pad", emoji,
                    title = titleEn,
                    subtitle = titleHi,
                    imageUrl = "",
                    rewardStars = stars,
                    voiceText = $"Chalo {titleEn} bajate hain!",
                    microPersona
                };
            }

            default:
            {
                var kw = id.StartsWith("mb_api_", StringComparison.OrdinalIgnoreCase)
                    ? id.Substring(7).Replace("_", " ").Trim()
                    : titleEn;
                return new
                {
                    id, category = itemType, bubbleType = "study_flashcard", emoji,
                    title = titleEn,
                    subtitle = titleHi,
                    speakKeyword = kw,
                    imageUrl = "",
                    rewardStars = stars,
                    voiceText = $"Bolo '{kw}' aur jeeto {stars} stars!",
                    microPersona
                };
            }
        }

        return new
        {
            id, category = itemType, bubbleType = "study_flashcard", emoji,
            title = titleEn, subtitle = titleHi, imageUrl = "",
            rewardStars = stars, voiceText = $"Chalo {titleEn} dekhte hain!", microPersona
        };
    }
}

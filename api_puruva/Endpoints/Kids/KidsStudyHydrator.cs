using System.Data;
using System.Text.Json;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsStudyHydrator
{
    private static readonly Random Rng = new();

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
        var lang = string.IsNullOrWhiteSpace(language) ? "hinglish" : language.Trim().ToLowerInvariant();
        var hour = DateTime.UtcNow.AddHours(5.5).Hour;
        var slot = hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening";

        var row = await db.QueryFirstOrDefaultAsync(
            @"SELECT t.id, t.title, t.emotion, t.suggested_tool AS ""suggestedTool"",
                     t.suggested_topic AS ""suggestedTopic"", tr.template_text AS ""templateText""
              FROM kids_greeting_template t
              JOIN kids_greeting_translation tr ON tr.greeting_id = t.id
              WHERE t.is_active = TRUE
                AND (t.time_slot = @Slot OR t.time_slot = 'any')
                AND tr.language_code = @Lang
              ORDER BY RANDOM()
              LIMIT 1",
            new { Slot = slot, Lang = lang });

        if (row is null)
        {
            return new
            {
                id = "default_greet",
                text = $"Namaste {name}! Main Puruva hoon — chalo aaj mazedar quiz, story aur puzzles khelte hain!",
                emotion = "happy",
                suggestedTopic = "quiz"
            };
        }

        var rawText = ((string?)row.templateText ?? $"Namaste {name}!").Replace("{name}", name, StringComparison.OrdinalIgnoreCase);
        return new
        {
            id = row.id?.ToString() ?? "greet",
            text = rawText,
            emotion = (string?)row.emotion ?? "happy",
            suggestedTool = (string?)row.suggestedTool ?? "",
            suggestedTopic = (string?)row.suggestedTopic ?? "quiz"
        };
    }

    public static async Task<object?> GetNextHydratedItemAsync(IDbConnection db, string? category = null, string? excludeId = null)
    {
        var hasCat = !string.IsNullOrWhiteSpace(category) && !category.Equals("random", StringComparison.OrdinalIgnoreCase);
        var hasEx = !string.IsNullOrWhiteSpace(excludeId);

        // Prefer rich visual/interactive categories when random
        var catFilter = hasCat
            ? "AND item_type = @Category"
            : "AND item_type IN ('quiz','story','alphabet','varnamala','habit','place','counting','maths_table','curiosity','rhyme','puzzle','reading_word','drawing_sketch','daily_quote','calendar','clock_lesson')";
        var exFilter = hasEx ? "AND id <> @ExcludeId" : "";

        var item = await db.QueryFirstOrDefaultAsync(
            $@"SELECT id, item_type AS ""itemType"", detail_table AS ""detailTable"",
                      COALESCE(NULLIF(title_en, ''), title_hi, id) AS ""titleEn"",
                      COALESCE(NULLIF(title_hi, ''), title_en, '') AS ""titleHi"",
                      COALESCE(emoji, '🌟') AS emoji,
                      2 AS ""starsReward"",
                      COALESCE(ai_persona_hint, '') AS ""microPersona""
               FROM kids_study_item
               WHERE is_active = TRUE {catFilter} {exFilter}
               ORDER BY RANDOM()
               LIMIT 1",
            new { Category = category?.Trim(), ExcludeId = excludeId?.Trim() });

        if (item is null) return null;
        return await HydrateItemAsync(db, item);
    }

    public static async Task<object?> SearchHydratedItemAsync(IDbConnection db, string q)
    {
        var term = $"%{(q ?? "").Trim()}%";
        var item = await db.QueryFirstOrDefaultAsync(
            @"SELECT id, item_type AS ""itemType"", detail_table AS ""detailTable"",
                     COALESCE(NULLIF(title_en, ''), title_hi, id) AS ""titleEn"",
                     COALESCE(NULLIF(title_hi, ''), title_en, '') AS ""titleHi"",
                     COALESCE(emoji, '🌟') AS emoji,
                     COALESCE(stars_reward, 2) AS ""starsReward"",
                     COALESCE(ai_persona_hint, '') AS ""microPersona""
              FROM kids_study_item
              WHERE is_active = TRUE
                AND item_type <> 'greetings'
                AND (COALESCE(title_en,'') ILIKE @Term
                     OR COALESCE(title_hi,'') ILIKE @Term
                     OR COALESCE(trigger_keywords,'') ILIKE @Term
                     OR id ILIKE @Term)
              ORDER BY RANDOM()
              LIMIT 1",
            new { Term = term });

        if (item is null) return null;
        return await HydrateItemAsync(db, item);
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
                    return new
                    {
                        id, category = itemType, bubbleType = "image_quiz_4opt", emoji,
                        title = qText, subtitle = titleHi,
                        imageUrl = (string?)d.image_url ?? "",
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
                var firstNarration = scenes.Count > 0 ? ((string?)scenes[0].narrationHi ?? (string?)scenes[0].narrationEn ?? titleEn) : ((string?)d?.summary_text ?? titleEn);
                return new
                {
                    id, category = itemType, bubbleType = "story_scene", emoji = "📖",
                    title = titleEn, subtitle = titleHi,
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
                string word = isAlpha ? ((string?)d?.word_en ?? titleEn) : ((string?)d?.word_hi ?? titleHi);
                string img = (string?)d?.image_url ?? "";
                string tip = isAlpha ? ((string?)d?.phonics_sound ?? "") : ((string?)d?.pronunciation_tip ?? "");

                var distractors = (await db.QueryAsync<string>(
                    isAlpha
                        ? "SELECT word_en FROM kids_alphabet_detail WHERE item_id <> @Id AND word_en IS NOT NULL ORDER BY RANDOM() LIMIT 3"
                        : "SELECT word_hi FROM kids_varnamala_detail WHERE item_id <> @Id AND word_hi IS NOT NULL ORDER BY RANDOM() LIMIT 3",
                    new { Id = id })).ToList();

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
                    imageUrl = "",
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
                    imageUrl = "",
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
                return new
                {
                    id, category = itemType, bubbleType = "riddle_reveal", emoji = isCur ? "🔬" : "🧩",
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
                return new
                {
                    id, category = itemType, bubbleType = "quote_or_rhyme", emoji = "🎵",
                    title = titleEn,
                    subtitle = body,
                    imageUrl = "",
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
                    imageUrl = "",
                    rewardStars = 1,
                    voiceText = string.IsNullOrWhiteSpace(qHi) ? qEn : qHi,
                    microPersona
                };
            }

            case "drawing_sketch":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_drawing_detail WHERE item_id = @Id", new { Id = id });
                return new
                {
                    id, category = itemType, bubbleType = "drawing_card", emoji = "🎨",
                    title = $"Drawing Studio: {titleEn}",
                    subtitle = titleHi,
                    imageUrl = (string?)d?.svg_url ?? "",
                    rewardStars = 4,
                    voiceText = $"Chalo {titleEn} draw aur color karte hain!",
                    microPersona
                };
            }

            case "reading_word":
            {
                var d = await db.QueryFirstOrDefaultAsync("SELECT * FROM kids_reading_detail WHERE item_id = @Id", new { Id = id });
                var word = (string?)d?.word ?? titleEn;
                var syl = (string?)d?.syllables ?? word;
                var hi = (string?)d?.hindi_meaning ?? titleHi;
                return new
                {
                    id, category = itemType, bubbleType = "study_flashcard", emoji = "📚",
                    title = $"{word}  ({syl})",
                    subtitle = $"{hi} • {(string?)d?.example_sentence ?? ""}",
                    imageUrl = (string?)d?.image_url ?? "",
                    rewardStars = 2,
                    voiceText = $"Bolo mere saath: {word}! Hindi mein ise {hi} kehte hain.",
                    microPersona
                };
            }

            case "video":
            {
                var vUrl = id switch
                {
                    "vid_abc_song" => "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4",
                    "vid_counting_1_10" => "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoy.mp4",
                    "vid_animals_safari" => "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4",
                    "vid_solar_system" => "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4",
                    _ => "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4"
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
                return new
                {
                    id, category = itemType, bubbleType = "study_flashcard", emoji,
                    title = titleEn,
                    subtitle = titleHi,
                    imageUrl = "",
                    rewardStars = stars,
                    voiceText = $"Chalo {titleEn} dekhte hain!",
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

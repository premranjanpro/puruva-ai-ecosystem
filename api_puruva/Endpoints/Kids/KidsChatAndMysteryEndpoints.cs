using System.Data;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using Microsoft.Extensions.Caching.Memory;
using PruvaVoice.Api.Hubs;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsChatAndMysteryEndpoints
{
    public sealed record MysteryBoxUpsertRequest(
        string Title,
        int RewardStars,
        string? BadgeEmoji,
        string? ImageUrl,
        string SurpriseMessage,
        bool IsActive = true,
        int AgeMin = 3,
        int AgeMax = 12,
        string? BoxType = "scratch_card",
        string? OutcomeType = "stars",
        string? Rarity = "rare",
        string? RewardBadgeTitle = "Mystery Explorer 🏅",
        string? AnimationTheme = "golden_chest",
        string? QuestQuestion = "",
        List<string>? QuestOptions = null,
        string? QuestAnswer = ""
    );

    public sealed record ClaimMysteryBoxRequest(string UserId, int MysteryBoxId, string? Source = "chat", string? CallSessionId = null);

    private static async Task EnsureMysteryBoxUpgradedAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS rarity TEXT NOT NULL DEFAULT 'rare';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS reward_badge_title TEXT NOT NULL DEFAULT 'Mystery Explorer 🏅';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS animation_theme TEXT NOT NULL DEFAULT 'golden_chest';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS quest_question TEXT NOT NULL DEFAULT '';
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS quest_options_json JSONB NOT NULL DEFAULT '[]'::jsonb;
            ALTER TABLE kids_mystery_boxes ADD COLUMN IF NOT EXISTS quest_answer TEXT NOT NULL DEFAULT '';");

        var count = await db.ExecuteScalarAsync<int>("SELECT COUNT(*)::int FROM kids_mystery_boxes");
        if (count == 0)
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_mystery_boxes
                    (title, reward_stars, badge_emoji, surprise_message, is_active, age_min, age_max, box_type, outcome_type, rarity, reward_badge_title, animation_theme, quest_question, quest_options_json, quest_answer)
                VALUES
                    ('Golden Jungle Treasure Chest', 10, '🦁', 'Roar-some! Sher Raja ne tumhe Golden Jungle Treasure diya!', TRUE, 3, 12, 'scratch_card', 'stars', 'legendary', 'Jungle King Crown 👑', 'golden_chest', 'Jungle ka Raja kaun hota hai?', '[""Sher (Lion)"", ""Haathi (Elephant)"", ""Hiran (Deer)"", ""Bandar (Monkey)""]'::jsonb, 'Sher (Lion)'),
                    ('Cosmic Space Rocket Capsule', 8, '🚀', '3... 2... 1... Blast Off! Chand aur Taaron ki sair + 8 Stars!', TRUE, 3, 12, 'scratch_card', 'badge', 'epic', 'Space Astronaut Badge 🧑‍🚀', 'space_capsule', 'Raat ko aasman mein kya chamakta hai?', '[""Chand & Taare"", ""Car"", ""Train"", ""Cycle""]'::jsonb, 'Chand & Taare'),
                    ('Mystery Dinosaur Egg Hatch', 7, '🦕', 'Crack! Ek pyara Baby Dino bahar aaya aur +7 Stars laya!', TRUE, 3, 12, 'gift_box', 'stars', 'rare', 'Dino Buddy Egg 🥚', 'dino_egg', 'Sabse lamba gardan wala jaanwar kaun hai?', '[""Giraffe"", ""Cat"", ""Dog"", ""Duck""]'::jsonb, 'Giraffe'),
                    ('Rainbow Magic Pinata', 6, '🦄', 'Pop! Indradhanush ke 7 rangon ke saath +6 Magic Stars!', TRUE, 3, 12, 'scratch_card', 'stars', 'epic', 'Rainbow Sparkle 🌟', 'rainbow_pinata', 'Rainbow mein kitne rang hote hain?', '[""7"", ""3"", ""10"", ""2""]'::jsonb, '7'),
                    ('Hindi Varnamala Jadui Pitara', 5, '🕉️', 'Shabash Vidwan! अ से अनार aur क से कमल ka Jadui Pitara khul gaya!', TRUE, 3, 12, 'gift_box', 'badge', 'rare', 'Hindi Superstar 📖', 'golden_chest', 'क से kya hota hai?', '[""कमल (Lotus)"", ""सेब (Apple)"", ""बॉल (Ball)"", ""कार (Car)""]'::jsonb, 'कमल (Lotus)');");
        }
    }

    public sealed record ChatAnswerRequest(
        string UserId,
        string ItemId,
        string? Domain,
        string? AnswerText,
        bool IsCorrect,
        int RewardStars = 2
    );

    public sealed record FriendRequestCreate(string FromUserId, string FriendCode);
    public sealed record FriendRequestRespond(int RequestId, bool Accept);

    public sealed record ChatMessageCreateRequest(
        string UserId,
        string? PeerId,
        string Sender,
        string? MsgType,
        string Content,
        string? PayloadJson,
        int StarsDelta = 0,
        string? Source = "chat",
        string? CallSessionId = null,
        string? AgentTask = null,
        string? ToolName = null,
        string? ToolReason = null,
        string? RequestPayload = null,
        string? ResponsePayload = null,
        bool RagUsed = false
    );

    internal static async Task<Guid> ResolveKidsUserGuidAsync(IDbConnection db, string? rawUserId)
    {
        var clean = (rawUserId ?? "").Trim();
        if (clean.StartsWith("admin_", StringComparison.OrdinalIgnoreCase))
            clean = clean.Substring(6);

        if (Guid.TryParse(clean, out var parsed) && parsed != Guid.Empty)
            return parsed;

        if (!string.IsNullOrWhiteSpace(clean) && !clean.Equals("guest", StringComparison.OrdinalIgnoreCase) && !clean.Equals("kid", StringComparison.OrdinalIgnoreCase))
        {
            var found = await db.ExecuteScalarAsync<Guid?>(
                "SELECT id FROM app_user WHERE phone = @Key OR username = @Key LIMIT 1",
                new { Key = clean });
            if (found.HasValue && found.Value != Guid.Empty)
                return found.Value;

            var isPhone = clean.All(c => char.IsDigit(c) || c == '+');
            var newUid = Guid.NewGuid();
            await db.ExecuteAsync(@"
                INSERT INTO app_user (id, phone, username, display_name, role, status)
                VALUES (@Id, @Phone, @User, @Disp, 'user', 'active')
                ON CONFLICT DO NOTHING;",
                new
                {
                    Id = newUid,
                    Phone = isPhone ? clean : (string?)null,
                    User = isPhone ? $"kid_{clean}" : clean,
                    Disp = clean
                });

            var confirmed = await db.ExecuteScalarAsync<Guid?>(
                "SELECT id FROM app_user WHERE phone = @Key OR username = @Key LIMIT 1",
                new { Key = clean });
            if (confirmed.HasValue && confirmed.Value != Guid.Empty)
                return confirmed.Value;
        }

        var fallback = await db.ExecuteScalarAsync<Guid?>("SELECT id FROM app_user ORDER BY created_at ASC LIMIT 1");
        return fallback ?? Guid.Empty;
    }

    public static void MapKidsChatAndMysteryEndpoints(this WebApplication app)
    {
        app.MapGet("/api/kids/reading-art/{itemId}.svg", async (string itemId, IDbConnection db) =>
        {
            var row = await db.QueryFirstOrDefaultAsync(
                "SELECT word, syllables, hindi_meaning FROM kids_reading_detail WHERE item_id = @Id LIMIT 1",
                new { Id = itemId });
            var word = System.Net.WebUtility.HtmlEncode(((string?)row?.word ?? itemId).Trim());
            var hi = System.Net.WebUtility.HtmlEncode(((string?)row?.hindi_meaning ?? "").Trim());
            var rawSyl = ((string?)row?.syllables ?? "").Replace("[", "").Replace("]", "").Replace("\"", "").Replace("\r", "").Replace("\n", "");
            var sylParts = rawSyl.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            var sylText = System.Net.WebUtility.HtmlEncode(sylParts.Length > 0 ? string.Join(" • ", sylParts) : word);

            var low = ($"{word} {hi} {itemId}").ToLowerInvariant();
            var emoji = low.Contains("nal") || low.Contains("नल") || low.Contains("tap") ? "🚰"
                : low.Contains("jal") || low.Contains("जल") || low.Contains("water") || low.Contains("paani") ? "💧"
                : low.Contains("ghar") || low.Contains("घर") || low.Contains("home") || low.Contains("house") ? "🏠"
                : low.Contains("phal") || low.Contains("फल") || low.Contains("fruit") || low.Contains("apple") ? "🍎"
                : low.Contains("aero") || low.Contains("air") || low.Contains("plane") ? "✈️"
                : low.Contains("sun") || low.Contains("suraj") ? "☀️"
                : low.Contains("moon") || low.Contains("chand") ? "🌙"
                : low.Contains("tree") || low.Contains("ped") ? "🌳"
                : low.Contains("fish") || low.Contains("machli") ? "🐟"
                : low.Contains("bird") || low.Contains("chidiya") ? "🐦"
                : low.Contains("cat") || low.Contains("billi") ? "🐱"
                : low.Contains("dog") || low.Contains("kutta") ? "🐶"
                : low.Contains("book") || low.Contains("kitab") ? "📖"
                : low.Contains("ball") || low.Contains("gend") ? "⚽"
                : low.Contains("car") || low.Contains("bus") ? "🚌"
                : low.Contains("flower") || low.Contains("phool") ? "🌸"
                : "🗣️";

            var palettes = new[]
            {
                ("#1E3A8A", "#3B82F6"),
                ("#581C87", "#9333EA"),
                ("#065F46", "#10B981"),
                ("#9A3412", "#F97316"),
                ("#831843", "#EC4899"),
                ("#0E7490", "#06B6D4"),
            };
            var p = palettes[Math.Abs(itemId.GetHashCode()) % palettes.Length];
            var svg = $@"<svg xmlns=""http://www.w3.org/2000/svg"" viewBox=""0 0 360 220"">
  <defs>
    <linearGradient id=""g"" x1=""0"" y1=""0"" x2=""1"" y2=""1"">
      <stop offset=""0%"" stop-color=""{p.Item1}""/>
      <stop offset=""100%"" stop-color=""{p.Item2}""/>
    </linearGradient>
  </defs>
  <rect width=""360"" height=""220"" rx=""26"" fill=""url(#g)""/>
  <circle cx=""315"" cy=""42"" r=""48"" fill=""rgba(255,255,255,0.12)""/>
  <circle cx=""45"" cy=""185"" r=""38"" fill=""rgba(255,255,255,0.10)""/>
  <text x=""180"" y=""82"" font-size=""54"" text-anchor=""middle"">{emoji}</text>
  <text x=""180"" y=""140"" font-size=""34"" font-weight=""bold"" font-family=""Segoe UI, Arial, sans-serif"" fill=""#ffffff"" text-anchor=""middle"">{word}</text>
  <rect x=""40"" y=""158"" width=""280"" height=""34"" rx=""17"" fill=""rgba(0,0,0,0.28)""/>
  <text x=""180"" y=""180"" font-size=""15"" font-weight=""600"" font-family=""Segoe UI, Arial, sans-serif"" fill=""#fde68a"" text-anchor=""middle"">{sylText}</text>
</svg>";
            return Results.Text(svg, "image/svg+xml; charset=utf-8");
        });

        var mystery = app.MapGroup("/api/kids/mystery-boxes").WithTags("KidsMysteryBox");

        mystery.MapGet("/", async (IDbConnection db) =>
        {
            await EnsureMysteryBoxUpgradedAsync(db);
            var items = await db.QueryAsync(
                @"SELECT id, title,
                         reward_stars AS ""rewardStars"",
                         badge_emoji AS ""badgeEmoji"",
                         image_url AS ""imageUrl"",
                         surprise_message AS ""surpriseMessage"",
                         is_active AS ""isActive"",
                         age_min AS ""ageMin"",
                         age_max AS ""ageMax"",
                         box_type AS ""boxType"",
                         outcome_type AS ""outcomeType"",
                         rarity,
                         reward_badge_title AS ""rewardBadgeTitle"",
                         animation_theme AS ""animationTheme"",
                         quest_question AS ""questQuestion"",
                         quest_options_json::text AS ""questOptionsJson"",
                         quest_answer AS ""questAnswer"",
                         created_at AS ""createdAt""
                  FROM kids_mystery_boxes
                  ORDER BY id ASC");
            return Results.Ok(new { items });
        });

        mystery.MapPost("/", async ([FromBody] MysteryBoxUpsertRequest req, IDbConnection db) =>
        {
            await EnsureMysteryBoxUpgradedAsync(db);
            if (string.IsNullOrWhiteSpace(req.Title) || string.IsNullOrWhiteSpace(req.SurpriseMessage))
                return Results.BadRequest(new { error = "title and surpriseMessage are required" });

            var qOptsJson = JsonSerializer.Serialize(req.QuestOptions ?? new List<string>());
            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO kids_mystery_boxes (title, reward_stars, badge_emoji, image_url, surprise_message, is_active, age_min, age_max, box_type, outcome_type, rarity, reward_badge_title, animation_theme, quest_question, quest_options_json, quest_answer)
                  VALUES (@Title, @RewardStars, @BadgeEmoji, @ImageUrl, @SurpriseMessage, @IsActive, @AgeMin, @AgeMax, @BoxType, @OutcomeType, @Rarity, @RewardBadgeTitle, @AnimationTheme, @QuestQuestion, @QuestOptionsJson::jsonb, @QuestAnswer)
                  RETURNING id",
                new
                {
                    Title = req.Title.Trim(),
                    RewardStars = Math.Max(1, req.RewardStars),
                    BadgeEmoji = string.IsNullOrWhiteSpace(req.BadgeEmoji) ? "🎁" : req.BadgeEmoji.Trim(),
                    req.ImageUrl,
                    SurpriseMessage = req.SurpriseMessage.Trim(),
                    req.IsActive,
                    AgeMin = Math.Clamp(req.AgeMin, 3, 12),
                    AgeMax = Math.Clamp(req.AgeMax, 3, 12),
                    BoxType = string.IsNullOrWhiteSpace(req.BoxType) ? "scratch_card" : req.BoxType.Trim(),
                    OutcomeType = string.IsNullOrWhiteSpace(req.OutcomeType) ? "stars" : req.OutcomeType.Trim(),
                    Rarity = string.IsNullOrWhiteSpace(req.Rarity) ? "rare" : req.Rarity.Trim().ToLowerInvariant(),
                    RewardBadgeTitle = string.IsNullOrWhiteSpace(req.RewardBadgeTitle) ? "Mystery Explorer 🏅" : req.RewardBadgeTitle.Trim(),
                    AnimationTheme = string.IsNullOrWhiteSpace(req.AnimationTheme) ? "golden_chest" : req.AnimationTheme.Trim(),
                    QuestQuestion = req.QuestQuestion?.Trim() ?? "",
                    QuestOptionsJson = qOptsJson,
                    QuestAnswer = req.QuestAnswer?.Trim() ?? ""
                });

            return Results.Ok(new { ok = true, id });
        });

        mystery.MapPut("/{id:int}", async (int id, [FromBody] MysteryBoxUpsertRequest req, IDbConnection db) =>
        {
            await EnsureMysteryBoxUpgradedAsync(db);
            var qOptsJson = JsonSerializer.Serialize(req.QuestOptions ?? new List<string>());
            var updated = await db.ExecuteAsync(
                @"UPDATE kids_mystery_boxes
                  SET title = @Title,
                      reward_stars = @RewardStars,
                      badge_emoji = @BadgeEmoji,
                      image_url = @ImageUrl,
                      surprise_message = @SurpriseMessage,
                      is_active = @IsActive,
                      age_min = @AgeMin,
                      age_max = @AgeMax,
                      box_type = @BoxType,
                      outcome_type = @OutcomeType,
                      rarity = @Rarity,
                      reward_badge_title = @RewardBadgeTitle,
                      animation_theme = @AnimationTheme,
                      quest_question = @QuestQuestion,
                      quest_options_json = @QuestOptionsJson::jsonb,
                      quest_answer = @QuestAnswer
                  WHERE id = @Id",
                new
                {
                    Id = id,
                    Title = req.Title.Trim(),
                    RewardStars = Math.Max(1, req.RewardStars),
                    BadgeEmoji = string.IsNullOrWhiteSpace(req.BadgeEmoji) ? "🎁" : req.BadgeEmoji.Trim(),
                    req.ImageUrl,
                    SurpriseMessage = req.SurpriseMessage.Trim(),
                    req.IsActive,
                    AgeMin = Math.Clamp(req.AgeMin, 3, 12),
                    AgeMax = Math.Clamp(req.AgeMax, 3, 12),
                    BoxType = string.IsNullOrWhiteSpace(req.BoxType) ? "scratch_card" : req.BoxType.Trim(),
                    OutcomeType = string.IsNullOrWhiteSpace(req.OutcomeType) ? "stars" : req.OutcomeType.Trim(),
                    Rarity = string.IsNullOrWhiteSpace(req.Rarity) ? "rare" : req.Rarity.Trim().ToLowerInvariant(),
                    RewardBadgeTitle = string.IsNullOrWhiteSpace(req.RewardBadgeTitle) ? "Mystery Explorer 🏅" : req.RewardBadgeTitle.Trim(),
                    AnimationTheme = string.IsNullOrWhiteSpace(req.AnimationTheme) ? "golden_chest" : req.AnimationTheme.Trim(),
                    QuestQuestion = req.QuestQuestion?.Trim() ?? "",
                    QuestOptionsJson = qOptsJson,
                    QuestAnswer = req.QuestAnswer?.Trim() ?? ""
                });

            return updated > 0 ? Results.Ok(new { ok = true, id }) : Results.NotFound();
        });

        mystery.MapDelete("/{id:int}", async (int id, IDbConnection db) =>
        {
            var deleted = await db.ExecuteAsync("DELETE FROM kids_mystery_boxes WHERE id = @Id", new { Id = id });
            return deleted > 0 ? Results.Ok(new { ok = true, id }) : Results.NotFound();
        });

        mystery.MapGet("/next", async (string userId, int? age, IDbConnection db) =>
        {
            await EnsureMysteryBoxUpgradedAsync(db);
            if (string.IsNullOrWhiteSpace(userId))
                return Results.BadRequest(new { error = "userId is required" });

            var userAge = Math.Clamp(age ?? 6, 3, 12);
            var box = await db.QuerySingleOrDefaultAsync(
                @"SELECT b.id, b.title,
                         b.reward_stars AS ""rewardStars"",
                         b.badge_emoji AS ""badgeEmoji"",
                         b.image_url AS ""imageUrl"",
                         b.surprise_message AS ""surpriseMessage"",
                         b.box_type AS ""boxType"",
                         b.outcome_type AS ""outcomeType"",
                         b.rarity,
                         b.reward_badge_title AS ""rewardBadgeTitle"",
                         b.animation_theme AS ""animationTheme"",
                         b.quest_question AS ""questQuestion"",
                         b.quest_options_json::text AS ""questOptionsJson"",
                         b.quest_answer AS ""questAnswer""
                  FROM kids_mystery_boxes b
                  WHERE b.is_active = TRUE
                    AND @Age BETWEEN b.age_min AND b.age_max
                    AND NOT EXISTS (
                        SELECT 1 FROM kids_user_mystery_claims c
                        WHERE c.user_id = @UserId AND c.mystery_box_id = b.id
                    )
                  ORDER BY b.id ASC
                  LIMIT 1",
                new { UserId = userId.Trim(), Age = userAge });

            return box is null ? Results.Ok(new { available = false }) : Results.Ok(new { available = true, box });
        });

        mystery.MapPost("/claim", async ([FromBody] ClaimMysteryBoxRequest req, IDbConnection db) =>
        {
            await EnsureMysteryBoxUpgradedAsync(db);
            if (string.IsNullOrWhiteSpace(req.UserId))
                return Results.BadRequest(new { error = "userId is required" });

            var inserted = await db.ExecuteAsync(
                @"INSERT INTO kids_user_mystery_claims (user_id, mystery_box_id)
                  VALUES (@UserId, @MysteryBoxId)
                  ON CONFLICT (user_id, mystery_box_id) DO NOTHING",
                new { UserId = req.UserId.Trim(), req.MysteryBoxId });

            var box = await db.QuerySingleOrDefaultAsync(
                @"SELECT id, title, reward_stars AS ""rewardStars"", badge_emoji AS ""badgeEmoji"", image_url AS ""imageUrl"", surprise_message AS ""surpriseMessage"", rarity, reward_badge_title AS ""rewardBadgeTitle"", animation_theme AS ""animationTheme""
                  FROM kids_mystery_boxes WHERE id = @Id",
                new { Id = req.MysteryBoxId });

            if (inserted > 0 && box != null)
            {
                var userGuid = await ResolveKidsUserGuidAsync(db, req.UserId);
                if (userGuid != Guid.Empty)
                {
                    int stars = (int)box.rewardStars;
                    await db.ExecuteAsync(@"
                        INSERT INTO kids_learning_progress (user_id, total_stars, updated_at)
                        VALUES (@Uid, @Stars, now())
                        ON CONFLICT (user_id) DO UPDATE SET
                            total_stars = COALESCE(kids_learning_progress.total_stars, 0) + @Stars,
                            updated_at = now()",
                        new { Uid = userGuid, Stars = stars });
                }
            }

            return Results.Ok(new { ok = true, newlyClaimed = inserted > 0, box });
        });

        var chat = app.MapGroup("/api/kids/chat").WithTags("KidsChat");

        chat.MapGet("/greeting", async (string? name, string? language, IDbConnection db) =>
        {
            var g = await KidsStudyHydrator.GetDynamicGreetingAsync(db, name, language);
            return Results.Ok(g);
        });

        chat.MapGet("/next-item", async (string? userId, string? category, string? excludeId, string? excludeIds, string? subMode, IDbConnection db) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var effectiveExclude = !string.IsNullOrWhiteSpace(excludeId)
                ? excludeId
                : (excludeIds ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).FirstOrDefault();
            var item = await KidsStudyHydrator.GetNextHydratedItemAsync(db, category, effectiveExclude, userId, subMode);
            return item is null ? Results.NotFound(new { error = "No study items available" }) : Results.Ok(item);
        });

        app.MapGet("/api/kids/learning/seen-ids", async (string userId, IDbConnection db) =>
        {
            var uid = await ResolveKidsUserGuidAsync(db, userId);
            var seen = await KidsStudyHydrator.GetSeenItemIdsAsync(db, uid, userId);
            return Results.Ok(new { userId = uid, seen_ids = seen.ToList() });
        }).WithTags("KidsChat");

        chat.MapGet("/search", async (string q, IDbConnection db) =>
        {
            var item = await KidsStudyHydrator.SearchHydratedItemAsync(db, q);
            return item is null ? Results.NotFound(new { error = "No matching item" }) : Results.Ok(item);
        });

        app.MapPost("/api/kids/tts", async ([FromBody] JsonElement body, IHttpClientFactory httpFactory, IMemoryCache cache) =>
        {
            var text = (body.TryGetProperty("text", out var tEl) ? tEl.GetString() : "")?.Trim() ?? "";
            var voice = (body.TryGetProperty("voice", out var vEl) ? vEl.GetString() : "hi-IN-SwaraNeural")?.Trim() ?? "hi-IN-SwaraNeural";
            if (string.IsNullOrWhiteSpace(text))
                return Results.BadRequest(new { error = "text is required" });

            var cacheKey = $"kids_tts_{voice}_{text}";
            if (cache.TryGetValue(cacheKey, out byte[]? cachedBytes) && cachedBytes is { Length: > 0 })
                return Results.File(cachedBytes, "audio/mpeg");

            try
            {
                var client = httpFactory.CreateClient();
                client.Timeout = TimeSpan.FromSeconds(22);
                var aiBrainUrl = Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL") ?? "http://ai-brain:8090";
                var resp = await client.PostAsJsonAsync($"{aiBrainUrl.TrimEnd('/')}/tts", new { text, voice });
                if (!resp.IsSuccessStatusCode)
                    return Results.StatusCode((int)resp.StatusCode);

                var audioBytes = await resp.Content.ReadAsByteArrayAsync();
                if (audioBytes.Length > 0 && text.Length <= 220)
                {
                    cache.Set(cacheKey, audioBytes, TimeSpan.FromMinutes(30));
                }
                return Results.File(audioBytes, "audio/mpeg");
            }
            catch (TaskCanceledException)
            {
                return Results.StatusCode(504);
            }
            catch (Exception)
            {
                return Results.StatusCode(502);
            }
        }).WithTags("KidsChat");

        chat.MapPost("/answer", async ([FromBody] ChatAnswerRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.UserId) || string.IsNullOrWhiteSpace(req.ItemId))
                return Results.BadRequest(new { error = "userId and itemId are required" });

            await db.ExecuteAsync(
                @"INSERT INTO kids_study_usage_logs
                  (item_id, item_type, domain, user_id, trigger_source, question_or_prompt, duration_seconds)
                  VALUES (@ItemId, 'chat_interactive', @Domain, @UserId, 'user_manual', @AnswerText, 5)",
                new
                {
                    ItemId = req.ItemId.Trim(),
                    Domain = req.Domain?.Trim(),
                    UserId = req.UserId.Trim(),
                    AnswerText = req.AnswerText?.Trim()
                });

            return Results.Ok(new
            {
                ok = true,
                isCorrect = req.IsCorrect,
                starsAwarded = req.IsCorrect ? req.RewardStars : 0
            });
        });

        chat.MapGet("/history", async (string userId, string? peerId, int? limit, string? before, string? after, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(userId))
                return Results.BadRequest(new { error = "userId is required" });

            await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var uid = userId.Trim();
            var pid = string.IsNullOrWhiteSpace(peerId) ? "puruva_ai" : peerId.Trim();
            var lim = Math.Clamp(limit ?? 30, 1, 100);

            if (!pid.Equals("puruva_ai", StringComparison.OrdinalIgnoreCase))
            {
                var friendMsgs = (await db.QueryAsync(
                    @"SELECT id::text AS id,
                             sender,
                             msg_type AS ""type"",
                             content AS text,
                             payload_json::text AS ""payloadJson"",
                             stars_delta AS ""starsDelta"",
                             'chat' AS source,
                             NULL::text AS ""callSessionId"",
                             created_at AS ""createdAt""
                      FROM kids_chat_messages
                      WHERE user_id = @UserId AND peer_id = @PeerId
                      ORDER BY created_at DESC
                      LIMIT @Lim",
                    new { UserId = uid, PeerId = pid, Lim = lim })).Reverse().ToList();
                return Results.Ok(new { totalStars = 0, hasMore = false, nextCursor = (string?)null, latestCursor = (string?)null, messages = friendMsgs });
            }

            var userGuid = await ResolveKidsUserGuidAsync(db, uid);
            if (userGuid == Guid.Empty)
                return Results.Ok(new { totalStars = 0, hasMore = false, nextCursor = (string?)null, latestCursor = (string?)null, messages = Array.Empty<object>() });

            DateTime? afterDt = null;
            if (!string.IsNullOrWhiteSpace(after) && DateTime.TryParse(after, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal, out var parsedAfter))
            {
                afterDt = parsedAfter;
            }

            var totalStars = await db.ExecuteScalarAsync<int>(@"
                SELECT (
                    COALESCE((SELECT total_stars FROM kids_learning_progress WHERE user_id = @UserGuid), 0)
                    + COALESCE((SELECT SUM(stars_delta) FROM ai_call_message WHERE user_id = @UserGuid AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning')), 0)
                )::int",
                new { UserGuid = userGuid });

            if (afterDt.HasValue)
            {
                var newer = (await db.QueryAsync(
                    @"SELECT id::text AS id,
                             CASE WHEN role = 'user' THEN 'kid' ELSE 'ai' END AS sender,
                             COALESCE(NULLIF(msg_type, ''), 'text') AS ""type"",
                             content AS text,
                             payload_json::text AS ""payloadJson"",
                             COALESCE(stars_delta, 0)::int AS ""starsDelta"",
                             COALESCE(NULLIF(source, ''), CASE WHEN call_session_id IS NOT NULL THEN 'voice' ELSE 'chat' END) AS source,
                             call_session_id::text AS ""callSessionId"",
                             created_at AS ""createdAt""
                      FROM ai_call_message
                      WHERE user_id = @UserGuid
                        AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning')
                        AND created_at > @AfterDt::timestamptz
                      ORDER BY created_at ASC
                      LIMIT 50",
                    new { UserGuid = userGuid, AfterDt = afterDt.Value })).ToList();
                string? latestNewCursor = newer.Count > 0
                    ? ((DateTime)newer[^1].createdAt).ToUniversalTime().ToString("O")
                    : afterDt.Value.ToString("O");
                return Results.Ok(new { totalStars, hasMore = false, nextCursor = (string?)null, latestCursor = latestNewCursor, messages = newer });
            }

            DateTime? beforeDt = null;
            if (!string.IsNullOrWhiteSpace(before) && DateTime.TryParse(before, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal, out var parsedBefore))
            {
                beforeDt = parsedBefore;
            }

            var rows = (await db.QueryAsync(
                @"SELECT id::text AS id,
                         CASE WHEN role = 'user' THEN 'kid' ELSE 'ai' END AS sender,
                         COALESCE(NULLIF(msg_type, ''), 'text') AS ""type"",
                         content AS text,
                         payload_json::text AS ""payloadJson"",
                         COALESCE(stars_delta, 0)::int AS ""starsDelta"",
                         COALESCE(NULLIF(source, ''), CASE WHEN call_session_id IS NOT NULL THEN 'voice' ELSE 'chat' END) AS source,
                         call_session_id::text AS ""callSessionId"",
                         created_at AS ""createdAt""
                  FROM ai_call_message
                  WHERE user_id = @UserGuid
                    AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning')
                    AND (@BeforeDt::timestamptz IS NULL OR created_at < @BeforeDt::timestamptz)
                  ORDER BY created_at DESC
                  LIMIT @FetchLim",
                new { UserGuid = userGuid, BeforeDt = beforeDt, FetchLim = lim + 1 })).ToList();

            var hasMore = rows.Count > lim;
            var pageDesc = hasMore ? rows.Take(lim).ToList() : rows;
            var ordered = pageDesc.AsEnumerable().Reverse().ToList();
            string? nextCursor = ordered.Count > 0 ? ((DateTime)ordered[0].createdAt).ToUniversalTime().ToString("O") : null;
            string? latestCursor = ordered.Count > 0 ? ((DateTime)ordered[^1].createdAt).ToUniversalTime().ToString("O") : null;

            return Results.Ok(new { totalStars, hasMore, nextCursor, latestCursor, messages = ordered });
        });

        chat.MapPost("/messages", async ([FromBody] ChatMessageCreateRequest req, IDbConnection db, IHubContext<CallHub> hub) =>
        {
            if (string.IsNullOrWhiteSpace(req.UserId) || string.IsNullOrWhiteSpace(req.Content))
                return Results.BadRequest(new { error = "userId and content are required" });

            await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var pid = string.IsNullOrWhiteSpace(req.PeerId) ? "puruva_ai" : req.PeerId.Trim();
            if (!pid.Equals("puruva_ai", StringComparison.OrdinalIgnoreCase))
            {
                var fid = await db.QuerySingleAsync<int>(
                    @"INSERT INTO kids_chat_messages (user_id, peer_id, sender, msg_type, content, payload_json, stars_delta)
                      VALUES (@UserId, @PeerId, @Sender, @MsgType, @Content, NULLIF(@PayloadJson, '')::jsonb, @StarsDelta)
                      RETURNING id",
                    new
                    {
                        UserId = req.UserId.Trim(),
                        PeerId = pid,
                        Sender = string.IsNullOrWhiteSpace(req.Sender) ? "user" : req.Sender.Trim(),
                        MsgType = string.IsNullOrWhiteSpace(req.MsgType) ? "text" : req.MsgType.Trim(),
                        Content = req.Content.Trim(),
                        req.PayloadJson,
                        req.StarsDelta
                    });
                return Results.Ok(new { ok = true, id = fid.ToString() });
            }

            var userGuid = await ResolveKidsUserGuidAsync(db, req.UserId);
            if (userGuid == Guid.Empty)
                return Results.BadRequest(new { error = "Could not resolve user GUID" });

            Guid? callGuid = Guid.TryParse(req.CallSessionId, out var cg) && cg != Guid.Empty ? cg : null;
            var role = (req.Sender ?? "user").Trim().ToLowerInvariant() is "kid" or "user" ? "user" : "assistant";
            var src = string.IsNullOrWhiteSpace(req.Source) ? "chat" : req.Source.Trim().ToLowerInvariant();
            var mType = string.IsNullOrWhiteSpace(req.MsgType) ? "text" : req.MsgType.Trim().ToLowerInvariant();
            var agentTask = !string.IsNullOrWhiteSpace(req.AgentTask)
                ? req.AgentTask
                : (mType == "study_card" ? "study_card_dispatch"
                   : mType == "mystery_box" ? "mystery_box_reward"
                   : mType == "quiz_answer" ? "quiz_answer"
                   : mType == "story_card" ? "story_card"
                   : role == "user" ? "user_text_input" : "chat_message");

            var msgId = await db.ExecuteScalarAsync<Guid>(
                @"INSERT INTO ai_call_message (
                      call_session_id, user_id, persona_id, role, content,
                      source, msg_type, payload_json, stars_delta,
                      agent_task, tool_name, tool_reason, request_payload, response_payload, rag_used,
                      input_tokens, output_tokens, created_at)
                  VALUES (
                      @CallGuid, @UserGuid, 'persona_role_kids_learning', @Role, @Content,
                      @Source, @MsgType, NULLIF(@PayloadJson, '')::jsonb, @StarsDelta,
                      @AgentTask, @ToolName, @ToolReason, @RequestPayload, @ResponsePayload, @RagUsed,
                      0, 0, NOW())
                  RETURNING id",
                new
                {
                    CallGuid = callGuid,
                    UserGuid = userGuid,
                    Role = role,
                    Content = req.Content.Trim(),
                    Source = src,
                    MsgType = mType,
                    req.PayloadJson,
                    req.StarsDelta,
                    AgentTask = agentTask,
                    ToolName = req.ToolName ?? "none",
                    ToolReason = req.ToolReason ?? $"Kids {src} {mType} recorded (0 LLM tokens).",
                    req.RequestPayload,
                    req.ResponsePayload,
                    req.RagUsed
                });

            await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, msgId);
            return Results.Ok(new { ok = true, id = msgId.ToString() });
        });

        var friends = app.MapGroup("/api/kids/friends").WithTags("KidsFriends");

        friends.MapGet("/", async (string userId, IDbConnection db) =>
        {
            var accepted = await db.QueryAsync(
                @"SELECT id, from_user_id AS ""fromUserId"", to_code AS ""toCode"", status, created_at AS ""createdAt""
                  FROM kids_friend_requests
                  WHERE status = 'accepted' AND (from_user_id = @UserId OR to_code = @UserId)
                  ORDER BY created_at DESC",
                new { UserId = userId });

            var pending = await db.QueryAsync(
                @"SELECT id, from_user_id AS ""fromUserId"", to_code AS ""toCode"", status, created_at AS ""createdAt""
                  FROM kids_friend_requests
                  WHERE status = 'pending' AND to_code = @UserId
                  ORDER BY created_at DESC",
                new { UserId = userId });

            return Results.Ok(new { accepted, pending });
        });

        friends.MapPost("/request", async ([FromBody] FriendRequestCreate req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.FromUserId) || string.IsNullOrWhiteSpace(req.FriendCode))
                return Results.BadRequest(new { error = "fromUserId and friendCode are required" });

            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO kids_friend_requests (from_user_id, to_code, status)
                  VALUES (@FromUserId, @ToCode, 'pending')
                  RETURNING id",
                new { FromUserId = req.FromUserId.Trim(), ToCode = req.FriendCode.Trim().ToUpperInvariant() });

            return Results.Ok(new { ok = true, id });
        });

        friends.MapPost("/respond", async ([FromBody] FriendRequestRespond req, IDbConnection db) =>
        {
            var status = req.Accept ? "accepted" : "rejected";
            await db.ExecuteAsync("UPDATE kids_friend_requests SET status = @Status WHERE id = @Id", new { Status = status, Id = req.RequestId });
            return Results.Ok(new { ok = true, status });
        });

        var fq = app.MapGroup("/api/kids/chat/friend-quiz").WithTags("KidsFriendQuiz");

        fq.MapPost("/", async ([FromBody] FriendQuizCreateReq req, IDbConnection db) =>
        {
            await db.ExecuteAsync(
                @"CREATE TABLE IF NOT EXISTS kids_friend_quiz_set (
                    id SERIAL PRIMARY KEY,
                    owner_user_id TEXT NOT NULL,
                    title TEXT NOT NULL,
                    questions_json TEXT NOT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                  );
                  CREATE TABLE IF NOT EXISTS kids_friend_quiz_attempt (
                    id SERIAL PRIMARY KEY,
                    quiz_set_id INT NOT NULL,
                    sender_user_id TEXT NOT NULL,
                    friend_user_id TEXT NOT NULL,
                    answers_json TEXT NOT NULL,
                    score INT NOT NULL,
                    total INT NOT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                  );");

            var qJson = JsonSerializer.Serialize(req.Questions ?? new List<FriendQuizQuestionDto>());
            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO kids_friend_quiz_set (owner_user_id, title, questions_json)
                  VALUES (@OwnerUserId, @Title, @QuestionsJson)
                  RETURNING id",
                new
                {
                    OwnerUserId = req.OwnerUserId ?? "kid",
                    Title = string.IsNullOrWhiteSpace(req.Title) ? "How Well Do You Know Me?" : req.Title.Trim(),
                    QuestionsJson = qJson
                });

            return Results.Ok(new { ok = true, id, title = req.Title, questions = req.Questions });
        });

        fq.MapGet("/", async (string userId, IDbConnection db) =>
        {
            await db.ExecuteAsync(
                @"CREATE TABLE IF NOT EXISTS kids_friend_quiz_set (
                    id SERIAL PRIMARY KEY,
                    owner_user_id TEXT NOT NULL,
                    title TEXT NOT NULL,
                    questions_json TEXT NOT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                  );");

            var rows = await db.QueryAsync(
                @"SELECT id, owner_user_id AS ""ownerUserId"", title, questions_json AS ""questionsJson"", created_at AS ""createdAt""
                  FROM kids_friend_quiz_set
                  WHERE owner_user_id = @UserId
                  ORDER BY created_at DESC
                  LIMIT 20",
                new { UserId = userId });

            return Results.Ok(new { quizzes = rows });
        });

        fq.MapPost("/{id:int}/submit", async (int id, [FromBody] FriendQuizSubmitReq req, IDbConnection db) =>
        {
            var quiz = await db.QueryFirstOrDefaultAsync(
                @"SELECT id, owner_user_id AS ""ownerUserId"", questions_json AS ""questionsJson""
                  FROM kids_friend_quiz_set WHERE id = @Id",
                new { Id = id });
            if (quiz is null) return Results.NotFound(new { error = "Quiz not found" });

            var questions = JsonSerializer.Deserialize<List<FriendQuizQuestionDto>>((string)quiz.questionsJson) ?? new();
            var answers = req.Answers ?? new List<string>();
            int score = 0;
            for (int i = 0; i < questions.Count && i < answers.Count; i++)
            {
                if (string.Equals(questions[i].Answer?.Trim(), answers[i]?.Trim(), StringComparison.OrdinalIgnoreCase))
                    score++;
            }

            await db.ExecuteAsync(
                @"INSERT INTO kids_friend_quiz_attempt (quiz_set_id, sender_user_id, friend_user_id, answers_json, score, total)
                  VALUES (@QuizSetId, @SenderUserId, @FriendUserId, @AnswersJson, @Score, @Total)",
                new
                {
                    QuizSetId = id,
                    SenderUserId = (string)quiz.ownerUserId,
                    FriendUserId = req.FriendUserId ?? "friend",
                    AnswersJson = JsonSerializer.Serialize(answers),
                    Score = score,
                    Total = questions.Count
                });

            return Results.Ok(new { ok = true, score, total = questions.Count });
        });

        chat.MapPost("/ai-reply", async ([FromBody] AiChatReplyReq req, IDbConnection db, IHttpClientFactory httpFactory, IHubContext<CallHub> hub, ILoggerFactory loggerFactory) =>
        {
            var logger = loggerFactory.CreateLogger("KidsAiReply");
            await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var uid = string.IsNullOrWhiteSpace(req.UserId) ? "kid" : req.UserId.Trim();
            var msg = (req.Message ?? "").Trim();
            var turnId = string.IsNullOrWhiteSpace(req.TurnId) ? Guid.NewGuid().ToString("N")[..12] : req.TurnId.Trim();
            if (string.IsNullOrEmpty(msg)) return Results.BadRequest(new { error = "message required" });
            logger.LogInformation("KidsAiReply turn={TurnId} user={UserId} lang={Lang}", turnId, uid, req.Language ?? "");

            const string personaId = "persona_role_kids_learning";
            var userGuid = await ResolveKidsUserGuidAsync(db, uid);

            // 1. Load unified recent turns (voice + chat), preferred language, and long-term memory BEFORE saving current turn
            var recentTurns = new List<object>();
            string memorySummary = "";
            string effectiveLanguage = (req.Language ?? "").Trim().ToLowerInvariant();
            if (userGuid != Guid.Empty)
            {
                if (string.IsNullOrWhiteSpace(effectiveLanguage))
                {
                    effectiveLanguage = await db.ExecuteScalarAsync<string?>(@"
                        SELECT COALESCE(NULLIF(p.preferred_language, ''), NULLIF(u.language, ''), 'hinglish')
                        FROM app_user u
                        LEFT JOIN kids_learning_progress p ON p.user_id = u.id
                        WHERE u.id = @userGuid",
                        new { userGuid }) ?? "hinglish";
                }

                recentTurns = (await db.QueryAsync<dynamic>(@"
                    SELECT role, content
                    FROM ai_call_message
                    WHERE user_id = @userGuid AND (persona_id LIKE '%kids%' OR persona_id = @personaId)
                    ORDER BY created_at DESC
                    LIMIT 10",
                    new { userGuid, personaId }))
                    .Reverse()
                    .Select(t => (object)new { role = (string)t.role, content = (string)t.content })
                    .ToList();

                memorySummary = await db.ExecuteScalarAsync<string?>(@"
                    SELECT memory_summary
                    FROM ai_user_memory
                    WHERE user_id = @userGuid AND persona_id = @personaId
                    ORDER BY updated_at DESC
                    LIMIT 1",
                    new { userGuid, personaId }) ?? "";
            }
            if (string.IsNullOrWhiteSpace(effectiveLanguage))
                effectiveLanguage = "hinglish";

            // 2. Persist user's text/voice-input message unless caller already saved it
            Guid? userMsgId = null;
            if (userGuid != Guid.Empty && !req.SkipUserPersist)
            {
                userMsgId = await db.ExecuteScalarAsync<Guid>(@"
                    INSERT INTO ai_call_message (
                        user_id, persona_id, role, content, source, msg_type, temperature,
                        agent_task, tool_name, tool_reason, created_at)
                    VALUES (
                        @userGuid, @personaId, 'user', @msg, 'chat', 'text', NULL,
                        'user_text_input', 'none', 'Child message in Kids Chat', NOW())
                    RETURNING id",
                    new { userGuid, personaId, msg });
            }

            string replyText = "";
            object? studyCard = null;
            bool studyCardFromNextItem = false;
            object? mcpAction = null;
            object? interactiveSheet = null;
            object? quickChips = null;
            int inputTokens = 0, outputTokens = 0, memoryHits = 0, ctxTokens = 0;
            double? temperature = null;
            int? accuracy = null;
            string? toolName = null, requestPayload = null, responsePayload = null;
            string? agentTask = null, toolArgs = null, toolResult = null, toolReason = null;
            string? embeddingInfo = null, toolsOffered = null, toolsCalled = null;
            bool ragUsed = false, cacheHit = false;

            bool skipFallbackCard = false;
            try
            {
                var client = httpFactory.CreateClient();
                client.Timeout = TimeSpan.FromSeconds(25);
                var brainUrl = (Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL")
                    ?? Environment.GetEnvironmentVariable("AI_BRAIN_URL")
                    ?? "http://ai-brain:8090").TrimEnd('/');
                var payload = new
                {
                    message = msg,
                    persona_id = personaId,
                    user_id = userGuid != Guid.Empty ? userGuid.ToString() : uid,
                    app_type = "puruva_kids",
                    language = effectiveLanguage,
                    history = recentTurns,
                    memory_summary = memorySummary,
                    selected_option_id = req.SelectedOptionId,
                    sheet_id = req.SheetId,
                    input_modality = req.InputModality ?? "text",
                    turn_id = turnId
                };
                var resp = await client.PostAsJsonAsync($"{brainUrl}/chat", payload);
                if (resp.IsSuccessStatusCode)
                {
                    var json = await resp.Content.ReadFromJsonAsync<JsonElement>();
                    if (json.TryGetProperty("reply", out var rProp) && rProp.ValueKind == JsonValueKind.String)
                        replyText = rProp.GetString() ?? "";
                    if (json.TryGetProperty("interactive_sheet", out var sheetProp) && sheetProp.ValueKind == JsonValueKind.Object)
                        interactiveSheet = sheetProp;
                    if (json.TryGetProperty("quick_chips", out var chipsProp) && chipsProp.ValueKind == JsonValueKind.Array)
                        quickChips = chipsProp;
                    if (json.TryGetProperty("telemetry", out var tel) && tel.ValueKind == JsonValueKind.Object)
                    {
                        if (tel.TryGetProperty("input_tokens", out var p) && p.TryGetInt32(out var iv)) inputTokens = iv;
                        if (tel.TryGetProperty("output_tokens", out var p2) && p2.TryGetInt32(out var ov)) outputTokens = ov;
                        if (tel.TryGetProperty("temperature", out var p3) && p3.ValueKind == JsonValueKind.Number && p3.TryGetDouble(out var tv)) temperature = tv;
                        if (tel.TryGetProperty("accuracy", out var p4) && p4.ValueKind == JsonValueKind.Number && p4.TryGetInt32(out var av)) accuracy = av;
                        if (tel.TryGetProperty("tool_name", out var p5) && p5.ValueKind == JsonValueKind.String) toolName = p5.GetString();
                        if (tel.TryGetProperty("request_payload", out var p6) && p6.ValueKind == JsonValueKind.String) requestPayload = p6.GetString();
                        if (tel.TryGetProperty("response_payload", out var p7) && p7.ValueKind == JsonValueKind.String) responsePayload = p7.GetString();
                        if (tel.TryGetProperty("agent_task", out var p8) && p8.ValueKind == JsonValueKind.String) agentTask = p8.GetString();
                        if (tel.TryGetProperty("tool_args", out var p9) && p9.ValueKind == JsonValueKind.String) toolArgs = p9.GetString();
                        if (tel.TryGetProperty("tool_result", out var p10) && p10.ValueKind == JsonValueKind.String) toolResult = p10.GetString();
                        if (tel.TryGetProperty("tool_reason", out var p11) && p11.ValueKind == JsonValueKind.String) toolReason = p11.GetString();
                        if (tel.TryGetProperty("rag_used", out var p12) && p12.ValueKind is JsonValueKind.True or JsonValueKind.False) ragUsed = p12.GetBoolean();
                        if (tel.TryGetProperty("embedding_info", out var p13) && p13.ValueKind == JsonValueKind.String) embeddingInfo = p13.GetString();
                        if (tel.TryGetProperty("cache_hit", out var p14) && p14.ValueKind is JsonValueKind.True or JsonValueKind.False) cacheHit = p14.GetBoolean();
                        if (tel.TryGetProperty("tools_offered", out var p15) && p15.ValueKind == JsonValueKind.String) toolsOffered = p15.GetString();
                        if (tel.TryGetProperty("tools_called", out var p16) && p16.ValueKind == JsonValueKind.String) toolsCalled = p16.GetString();
                        if (tel.TryGetProperty("memory_hits", out var p17) && p17.TryGetInt32(out var mv)) memoryHits = mv;
                        if (tel.TryGetProperty("ctx_tokens", out var p18) && p18.TryGetInt32(out var cv)) ctxTokens = cv;
                    }
                    try
                    {
                        if (json.TryGetProperty("mcp_action", out var mcpEl) && mcpEl.ValueKind != JsonValueKind.Null)
                        {
                            mcpAction = mcpEl;
                            if (mcpEl.ValueKind == JsonValueKind.Object &&
                                mcpEl.TryGetProperty("tool", out var toolEl) &&
                                toolEl.ValueKind == JsonValueKind.String)
                            {
                                var mcpTool = (toolEl.GetString() ?? "").ToLowerInvariant();
                                if (mcpTool == "register_kids_concern" || mcpTool == "emit_godot_world_command" || mcpTool == "open_mystery_box" || mcpTool == "open_game")
                                    skipFallbackCard = true;
                                if (mcpTool == "open_game")
                                {
                                    replyText = "Ye raha Kids Game Arcade! Apna pasandida game chuno aur khelo!";
                                }
                                string? exactId = null;
                                if (mcpEl.TryGetProperty("payload", out var payEl))
                                {
                                    if (payEl.ValueKind == JsonValueKind.Object &&
                                        payEl.TryGetProperty("id", out var idEl) && idEl.ValueKind == JsonValueKind.String)
                                    {
                                        exactId = idEl.GetString();
                                    }
                                    else if (payEl.ValueKind == JsonValueKind.String)
                                    {
                                        var payStr = payEl.GetString() ?? "";
                                        if (payStr.TrimStart().StartsWith("{"))
                                        {
                                            try
                                            {
                                                using var pDoc = JsonDocument.Parse(payStr);
                                                if (pDoc.RootElement.TryGetProperty("id", out var pIdEl) && pIdEl.ValueKind == JsonValueKind.String)
                                                    exactId = pIdEl.GetString();
                                            }
                                            catch { }
                                        }
                                    }
                                }
                                if (!string.IsNullOrWhiteSpace(exactId))
                                    studyCard = await KidsStudyHydrator.GetHydratedItemByIdAsync(db, exactId);

                                if (studyCard is null && !skipFallbackCard)
                                {
                                    var mcpTitle = mcpEl.TryGetProperty("title", out var tProp) ? (tProp.GetString() ?? "") : "";
                                    var msgLow = msg.ToLowerInvariant();
                                    string? subMode = null;
                                    if (mcpTool == "get_kids_puzzle")
                                    {
                                        if (msgLow.Contains("swap") || msgLow.Contains("jigsaw") || msgLow.Contains("tukd"))
                                            subMode = "jigsaw";
                                        else if (msgLow.Contains("order") || msgLow.Contains("slide") || msgLow.Contains("sequence"))
                                            subMode = "order_sequence";
                                    }
                                    else if (mcpTool == "get_kids_quiz")
                                    {
                                        if (msgLow.Contains("true") || msgLow.Contains("false") || msgLow.Contains("sahi") || msgLow.Contains("galat"))
                                            subMode = "true_false";
                                        else if (msgLow.Contains("four") || msgLow.Contains("4 option") || msgLow.Contains("mcq"))
                                            subMode = "four_options";
                                    }

                                    string? mappedCat = mcpTool switch
                                    {
                                        "get_kids_quiz" or "show_quiz" => "quiz",
                                        "get_kids_puzzle" or "open_game" => "puzzle",
                                        "get_kids_story" or "show_story_card" => "story",
                                        "get_kids_drawing_sketch" or "open_drawing_canvas" => "drawing_sketch",
                                        "get_kids_rhyme" or "show_rhyme" => "rhyme",
                                        "get_kids_media" or "show_media" => mcpTitle.Contains("video", StringComparison.OrdinalIgnoreCase) ? "video" : "instrument",
                                        "get_kids_learning_card" or "show_study_card" => mcpTitle.Contains("clock", StringComparison.OrdinalIgnoreCase)
                                            ? "clock_lesson"
                                            : (mcpTitle.Contains("weekday", StringComparison.OrdinalIgnoreCase) || mcpTitle.Contains("month", StringComparison.OrdinalIgnoreCase) || mcpTitle.Contains("calendar", StringComparison.OrdinalIgnoreCase))
                                                ? "calendar"
                                                : mcpTitle.Contains("vyanjan", StringComparison.OrdinalIgnoreCase)
                                                    ? "vyanjan"
                                                    : mcpTitle.Contains("swar", StringComparison.OrdinalIgnoreCase)
                                                        ? "swar"
                                                        : (mcpTitle.Contains("varnamala", StringComparison.OrdinalIgnoreCase) || mcpTitle.Contains("hindi", StringComparison.OrdinalIgnoreCase))
                                                            ? "varnamala"
                                                            : mcpTitle.Contains("counting", StringComparison.OrdinalIgnoreCase)
                                                                ? "counting"
                                                                : (mcpTitle.Contains("math", StringComparison.OrdinalIgnoreCase) || mcpTitle.Contains("table", StringComparison.OrdinalIgnoreCase))
                                                                    ? "maths_table"
                                                                    : mcpTitle.Contains("habit", StringComparison.OrdinalIgnoreCase)
                                                                        ? "habit"
                                                                        : mcpTitle.Contains("place", StringComparison.OrdinalIgnoreCase)
                                                                            ? "place"
                                                                            : "alphabet",
                                        _ => null
                                    };
                                    if (!string.IsNullOrWhiteSpace(req.SelectedOptionId))
                                    {
                                        var selOpt = req.SelectedOptionId.Trim().ToLowerInvariant();
                                        if (selOpt == "quiz") mappedCat = "quiz";
                                        else if (selOpt == "story") mappedCat = "story";
                                        else if (selOpt == "drawing") mappedCat = "drawing_sketch";
                                        else if (selOpt == "game" || selOpt == "puzzle") mappedCat = "puzzle";
                                    }
                                    if (!string.IsNullOrWhiteSpace(mappedCat))
                                    {
                                        studyCard = await KidsStudyHydrator.GetNextHydratedItemAsync(db, mappedCat, null, uid, subMode, userGuid);
                                        if (studyCard is not null) studyCardFromNextItem = true;
                                    }
                                }
                            }
                        }
                        if (studyCard is null && !skipFallbackCard && json.TryGetProperty("category", out var cProp) && cProp.ValueKind == JsonValueKind.String)
                        {
                            var cat = cProp.GetString();
                            if (!string.IsNullOrWhiteSpace(cat))
                            {
                                studyCard = await KidsStudyHydrator.GetNextHydratedItemAsync(db, cat, null, uid, null, userGuid);
                                if (studyCard is not null) studyCardFromNextItem = true;
                            }
                        }
                    }
                    catch (Exception cardEx)
                    {
                        Console.WriteLine($"[KidsAiReply] StudyCard hydration skipped: {cardEx.Message}");
                    }
                }
                else
                {
                    var errBody = await resp.Content.ReadAsStringAsync();
                    logger.LogWarning("AI Brain /chat returned HTTP {Status} for user {UserId}: {Body}", (int)resp.StatusCode, uid, errBody.Length > 200 ? errBody[..200] : errBody);
                }
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "AI Brain /chat call failed for user {UserId}", uid);
            }

            var trimmedLower = msg.Trim().ToLowerInvariant();
            if (studyCard is null && !string.IsNullOrWhiteSpace(req.SelectedOptionId))
            {
                var selFallback = req.SelectedOptionId.Trim().ToLowerInvariant() switch
                {
                    "quiz" => "quiz",
                    "story" => "story",
                    "drawing" => "drawing_sketch",
                    "game" or "puzzle" => "puzzle",
                    _ => null
                };
                if (selFallback is not null)
                {
                    studyCard = await KidsStudyHydrator.GetNextHydratedItemAsync(db, selFallback, null, uid, null, userGuid);
                    if (studyCard is not null) studyCardFromNextItem = true;
                }
            }
            if (trimmedLower.Contains("mystery box") || trimmedLower.Contains("surprise box") || trimmedLower.Contains("khazana"))
            {
                mcpAction = new { tool = "open_mystery_box" };
            }
            var isShortReply = msg.Split(' ', StringSplitOptions.RemoveEmptyEntries).Length <= 2
                || trimmedLower is "yes" or "no" or "ok" or "okay" or "haan" or "han" or "nahi" or "hi" or "hello" or "thanks" or "thank you";
            if (studyCard is null && !skipFallbackCard && !isShortReply)
                studyCard = await KidsStudyHydrator.SearchHydratedItemAsync(db, msg);

            if (studyCard is not null && studyCardFromNextItem)
            {
                try
                {
                    using var cardDoc = JsonDocument.Parse(JsonSerializer.Serialize(studyCard));
                    var root = cardDoc.RootElement;
                    var cVoice = root.TryGetProperty("voiceText", out var vEl) && vEl.ValueKind == JsonValueKind.String ? (vEl.GetString() ?? "").Trim() : "";
                    var cTitle = root.TryGetProperty("title", out var tEl) && tEl.ValueKind == JsonValueKind.String ? (tEl.GetString() ?? "").Trim() : "";
                    var cSub = root.TryGetProperty("subtitle", out var sEl) && sEl.ValueKind == JsonValueKind.String ? (sEl.GetString() ?? "").Trim() : "";
                    var synced = !string.IsNullOrWhiteSpace(cVoice)
                        ? cVoice
                        : (!string.IsNullOrWhiteSpace(cSub) ? cSub : $"Chalo! {cTitle} dekhte hain!");
                    if (!string.IsNullOrWhiteSpace(synced))
                    {
                        replyText = synced;
                    }
                }
                catch { }
            }

            if (string.IsNullOrWhiteSpace(replyText))
            {
                replyText = $"Wah! \"{msg}\" ke baare mein aur seekhte hain!";
                agentTask ??= "text_chat_fallback";
                toolName ??= "none";
                toolReason ??= "AI Brain service unavailable — served deterministic fallback reply (0 LLM tokens).";
            }

            Guid? aiMsgId = null;
            Guid? cardMsgId = null;
            Guid? sheetMsgId = null;
            if (userGuid != Guid.Empty)
            {
                aiMsgId = await db.ExecuteScalarAsync<Guid>(@"
                    INSERT INTO ai_call_message (
                        user_id, persona_id, role, content, source, msg_type,
                        input_tokens, output_tokens, temperature, accuracy, tool_name,
                        request_payload, response_payload, agent_task, tool_args,
                        tool_result, tool_reason, rag_used, embedding_info,
                        cache_hit, tools_offered, tools_called, memory_hits, ctx_tokens,
                        created_at)
                    VALUES (
                        @userGuid, @personaId, 'assistant', @replyText, 'chat', 'text',
                        @inputTokens, @outputTokens, @temperature, @accuracy, @toolName,
                        @requestPayload, @responsePayload, @agentTask, @toolArgs,
                        @toolResult, @toolReason, @ragUsed, @embeddingInfo,
                        @cacheHit, @toolsOffered, @toolsCalled, @memoryHits, @ctxTokens,
                        NOW())
                    RETURNING id",
                    new
                    {
                        userGuid, personaId, replyText,
                        inputTokens, outputTokens, temperature, accuracy, toolName,
                        requestPayload, responsePayload, agentTask, toolArgs,
                        toolResult, toolReason, ragUsed, embeddingInfo,
                        cacheHit, toolsOffered, toolsCalled, memoryHits, ctxTokens
                    });

                if (studyCard is not null)
                {
                    var cardJson = JsonSerializer.Serialize(studyCard);
                    string cardTitle = "Study Card";
                    try
                    {
                        using var doc = JsonDocument.Parse(cardJson);
                        if (doc.RootElement.TryGetProperty("title", out var tEl))
                            cardTitle = tEl.GetString() ?? cardTitle;
                    }
                    catch { }
                    cardMsgId = await db.ExecuteScalarAsync<Guid>(@"
                        INSERT INTO ai_call_message (
                            user_id, persona_id, role, content, source, msg_type, temperature, payload_json,
                            agent_task, tool_name, tool_reason, created_at)
                        VALUES (
                            @userGuid, @personaId, 'assistant', @cardTitle, 'chat', 'study_card', NULL, @cardJson::jsonb,
                            'study_card_dispatch', @toolName, 'Study card surfaced alongside AI chat reply', NOW())
                        RETURNING id",
                        new { userGuid, personaId, cardTitle, cardJson, toolName = toolName ?? "kids_study_hydrator" });
                }

                if (interactiveSheet is not null)
                {
                    var sheetJson = JsonSerializer.Serialize(interactiveSheet);
                    string sheetTitle = "Choose an option";
                    try
                    {
                        using var doc = JsonDocument.Parse(sheetJson);
                        if (doc.RootElement.TryGetProperty("title", out var sEl) && sEl.ValueKind == JsonValueKind.String)
                            sheetTitle = sEl.GetString() ?? sheetTitle;
                    }
                    catch { }
                    sheetMsgId = await db.ExecuteScalarAsync<Guid>(@"
                        INSERT INTO ai_call_message (
                            user_id, persona_id, role, content, source, msg_type, temperature, payload_json,
                            agent_task, tool_name, tool_reason, created_at)
                        VALUES (
                            @userGuid, @personaId, 'assistant', @sheetTitle, 'chat', 'interactive_sheet', NULL, @sheetJson::jsonb,
                            'interactive_sheet_dispatch', @toolName, 'Interactive bottom sheet surfaced with AI reply', NOW())
                        RETURNING id",
                        new { userGuid, personaId, sheetTitle, sheetJson, toolName = toolName ?? "interactive_sheet" });
                }
            }

            if (userMsgId.HasValue) await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, userMsgId.Value);
            if (aiMsgId.HasValue) await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, aiMsgId.Value);
            if (cardMsgId.HasValue) await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, cardMsgId.Value);
            if (sheetMsgId.HasValue) await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, sheetMsgId.Value);

            return Results.Ok(new
            {
                replyText,
                language = effectiveLanguage,
                studyCard,
                interactiveSheet,
                quickChips,
                mcpAction,
                userMessageId = userMsgId?.ToString(),
                aiMessageId = aiMsgId?.ToString(),
                studyCardMessageId = cardMsgId?.ToString(),
                interactiveSheetMessageId = sheetMsgId?.ToString()
            });
        });
    }

    public record AiChatReplyReq(
        string? UserId,
        string? Message,
        string? Language = null,
        bool SkipUserPersist = false,
        string? SelectedOptionId = null,
        string? SheetId = null,
        string? InputModality = null,
        string? TurnId = null);

    public record FriendQuizQuestionDto(string Question, string Answer);
    public record FriendQuizCreateReq(string? OwnerUserId, string? Title, List<FriendQuizQuestionDto>? Questions);
    public record FriendQuizSubmitReq(string? FriendUserId, List<string>? Answers);
}

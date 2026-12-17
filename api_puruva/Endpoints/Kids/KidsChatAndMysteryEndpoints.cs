using System.Data;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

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
        string? OutcomeType = "stars"
    );

    public sealed record ClaimMysteryBoxRequest(string UserId, int MysteryBoxId);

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
        int StarsDelta = 0
    );

    public static void MapKidsChatAndMysteryEndpoints(this WebApplication app)
    {
        var mystery = app.MapGroup("/api/kids/mystery-boxes").WithTags("KidsMysteryBox");

        mystery.MapGet("/", async (IDbConnection db) =>
        {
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
                         created_at AS ""createdAt""
                  FROM kids_mystery_boxes
                  ORDER BY id ASC");
            return Results.Ok(new { items });
        });

        mystery.MapPost("/", async ([FromBody] MysteryBoxUpsertRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.Title) || string.IsNullOrWhiteSpace(req.SurpriseMessage))
                return Results.BadRequest(new { error = "title and surpriseMessage are required" });

            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO kids_mystery_boxes (title, reward_stars, badge_emoji, image_url, surprise_message, is_active, age_min, age_max, box_type, outcome_type)
                  VALUES (@Title, @RewardStars, @BadgeEmoji, @ImageUrl, @SurpriseMessage, @IsActive, @AgeMin, @AgeMax, @BoxType, @OutcomeType)
                  RETURNING id",
                new
                {
                    Title = req.Title.Trim(),
                    RewardStars = Math.Max(0, req.RewardStars),
                    BadgeEmoji = string.IsNullOrWhiteSpace(req.BadgeEmoji) ? "🎁" : req.BadgeEmoji.Trim(),
                    req.ImageUrl,
                    SurpriseMessage = req.SurpriseMessage.Trim(),
                    req.IsActive,
                    AgeMin = Math.Clamp(req.AgeMin, 3, 12),
                    AgeMax = Math.Clamp(req.AgeMax, 3, 12),
                    BoxType = string.IsNullOrWhiteSpace(req.BoxType) ? "scratch_card" : req.BoxType.Trim(),
                    OutcomeType = string.IsNullOrWhiteSpace(req.OutcomeType) ? "stars" : req.OutcomeType.Trim()
                });

            return Results.Ok(new { ok = true, id });
        });

        mystery.MapPut("/{id:int}", async (int id, [FromBody] MysteryBoxUpsertRequest req, IDbConnection db) =>
        {
            var updated = await db.ExecuteAsync(
                @"UPDATE kids_mystery_boxes
                  SET title = @Title,
                      reward_stars = @RewardStars,
                      badge_emoji = @BadgeEmoji,
                      image_url = @ImageUrl,
                      surprise_message = @SurpriseMessage,
                      is_active = @IsActive
                  WHERE id = @Id",
                new
                {
                    Id = id,
                    Title = req.Title.Trim(),
                    RewardStars = Math.Max(1, req.RewardStars),
                    BadgeEmoji = string.IsNullOrWhiteSpace(req.BadgeEmoji) ? "🎁" : req.BadgeEmoji.Trim(),
                    req.ImageUrl,
                    SurpriseMessage = req.SurpriseMessage.Trim(),
                    req.IsActive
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
                         b.outcome_type AS ""outcomeType""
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
            if (string.IsNullOrWhiteSpace(req.UserId))
                return Results.BadRequest(new { error = "userId is required" });

            var inserted = await db.ExecuteAsync(
                @"INSERT INTO kids_user_mystery_claims (user_id, mystery_box_id)
                  VALUES (@UserId, @MysteryBoxId)
                  ON CONFLICT (user_id, mystery_box_id) DO NOTHING",
                new { UserId = req.UserId.Trim(), req.MysteryBoxId });

            var box = await db.QuerySingleOrDefaultAsync(
                @"SELECT id, title, reward_stars AS ""rewardStars"", badge_emoji AS ""badgeEmoji"", surprise_message AS ""surpriseMessage""
                  FROM kids_mystery_boxes WHERE id = @Id",
                new { Id = req.MysteryBoxId });

            return Results.Ok(new { ok = true, newlyClaimed = inserted > 0, box });
        });

        var chat = app.MapGroup("/api/kids/chat").WithTags("KidsChat");

        chat.MapGet("/greeting", async (string? name, string? language, IDbConnection db) =>
        {
            var g = await KidsStudyHydrator.GetDynamicGreetingAsync(db, name, language);
            return Results.Ok(g);
        });

        chat.MapGet("/next-item", async (string? userId, string? category, string? excludeId, IDbConnection db) =>
        {
            var item = await KidsStudyHydrator.GetNextHydratedItemAsync(db, category, excludeId);
            return item is null ? Results.NotFound(new { error = "No study items available" }) : Results.Ok(item);
        });

        chat.MapGet("/search", async (string q, IDbConnection db) =>
        {
            var item = await KidsStudyHydrator.SearchHydratedItemAsync(db, q);
            return item is null ? Results.NotFound(new { error = "No matching item" }) : Results.Ok(item);
        });

        app.MapPost("/api/kids/tts", async ([FromBody] JsonElement body, IHttpClientFactory httpFactory) =>
        {
            var text = body.TryGetProperty("text", out var tEl) ? tEl.GetString() : "";
            var voice = body.TryGetProperty("voice", out var vEl) ? vEl.GetString() : "hi-IN-SwaraNeural";
            if (string.IsNullOrWhiteSpace(text))
                return Results.BadRequest(new { error = "text is required" });

            var client = httpFactory.CreateClient();
            client.Timeout = TimeSpan.FromSeconds(15);
            var aiBrainUrl = Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL") ?? "http://ai-brain:8090";
            var resp = await client.PostAsJsonAsync($"{aiBrainUrl.TrimEnd('/')}/tts", new { text, voice });
            if (!resp.IsSuccessStatusCode)
                return Results.StatusCode((int)resp.StatusCode);

            var audioBytes = await resp.Content.ReadAsByteArrayAsync();
            return Results.File(audioBytes, "audio/mpeg");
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

        chat.MapGet("/history", async (string userId, string? peerId, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(userId))
                return Results.BadRequest(new { error = "userId is required" });

            var uid = userId.Trim();
            var pid = string.IsNullOrWhiteSpace(peerId) ? "puruva_ai" : peerId.Trim();

            var chatMsgs = (await db.QueryAsync(
                @"SELECT id::text AS id,
                         sender,
                         msg_type AS ""type"",
                         content AS text,
                         payload_json::text AS ""payloadJson"",
                         stars_delta AS ""starsDelta"",
                         'chat' AS source,
                         created_at AS ""createdAt""
                  FROM kids_chat_messages
                  WHERE user_id = @UserId AND peer_id = @PeerId
                  ORDER BY created_at DESC
                  LIMIT 60",
                new { UserId = uid, PeerId = pid })).ToList();

            var totalStars = await db.ExecuteScalarAsync<int>(
                @"SELECT COALESCE(SUM(stars_delta), 0)::int FROM kids_chat_messages WHERE user_id = @UserId",
                new { UserId = uid });

            var merged = new List<dynamic>(chatMsgs);

            // For Puruva AI chat, also merge recent Dashboard Voice AI call transcripts
            if (pid.Equals("puruva_ai", StringComparison.OrdinalIgnoreCase))
            {
                try
                {
                    var voiceMsgs = await db.QueryAsync(
                        @"SELECT m.id::text AS id,
                                 CASE WHEN m.role = 'user' THEN 'user' ELSE 'ai' END AS sender,
                                 'text' AS ""type"",
                                 m.content AS text,
                                 NULL::text AS ""payloadJson"",
                                 0 AS ""starsDelta"",
                                 'voice' AS source,
                                 m.created_at AS ""createdAt""
                          FROM ai_call_message m
                          JOIN call_session c ON c.id = m.call_session_id
                          WHERE c.caller_id::text = @UserId AND m.role IN ('user', 'assistant')
                          ORDER BY m.created_at DESC
                          LIMIT 30",
                        new { UserId = uid });
                    merged.AddRange(voiceMsgs);
                }
                catch { /* caller_id format mismatch safe fallback */ }
            }

            var ordered = merged.OrderBy(x => (DateTime)x.createdAt).TakeLast(80).ToList();
            return Results.Ok(new { totalStars, messages = ordered });
        });

        chat.MapPost("/messages", async ([FromBody] ChatMessageCreateRequest req, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(req.UserId) || string.IsNullOrWhiteSpace(req.Content))
                return Results.BadRequest(new { error = "userId and content are required" });

            var id = await db.QuerySingleAsync<int>(
                @"INSERT INTO kids_chat_messages (user_id, peer_id, sender, msg_type, content, payload_json, stars_delta)
                  VALUES (@UserId, @PeerId, @Sender, @MsgType, @Content, NULLIF(@PayloadJson, '')::jsonb, @StarsDelta)
                  RETURNING id",
                new
                {
                    UserId = req.UserId.Trim(),
                    PeerId = string.IsNullOrWhiteSpace(req.PeerId) ? "puruva_ai" : req.PeerId.Trim(),
                    Sender = string.IsNullOrWhiteSpace(req.Sender) ? "user" : req.Sender.Trim(),
                    MsgType = string.IsNullOrWhiteSpace(req.MsgType) ? "text" : req.MsgType.Trim(),
                    Content = req.Content.Trim(),
                    req.PayloadJson,
                    req.StarsDelta
                });

            return Results.Ok(new { ok = true, id });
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

        chat.MapPost("/ai-reply", async ([FromBody] AiChatReplyReq req, IDbConnection db, IHttpClientFactory httpFactory) =>
        {
            var uid = string.IsNullOrWhiteSpace(req.UserId) ? "kid" : req.UserId.Trim();
            var msg = (req.Message ?? "").Trim();
            if (string.IsNullOrEmpty(msg)) return Results.BadRequest(new { error = "message required" });

            string replyText = $"Wah! \"{msg}\" ke baare mein aur seekhte hain!";
            object? studyCard = null;

            try
            {
                var client = httpFactory.CreateClient();
                client.Timeout = TimeSpan.FromSeconds(15);
                var brainUrl = Environment.GetEnvironmentVariable("AI_BRAIN_URL") ?? "http://ai-brain:8090";
                var resp = await client.PostAsJsonAsync($"{brainUrl}/chat", new { user_id = uid, message = msg, mode = "kids" });
                if (resp.IsSuccessStatusCode)
                {
                    var json = await resp.Content.ReadFromJsonAsync<JsonElement>();
                    if (json.TryGetProperty("reply", out var rProp) && rProp.ValueKind == JsonValueKind.String)
                        replyText = rProp.GetString() ?? replyText;
                    if (json.TryGetProperty("category", out var cProp) && cProp.ValueKind == JsonValueKind.String)
                    {
                        var cat = cProp.GetString();
                        if (!string.IsNullOrWhiteSpace(cat))
                            studyCard = await KidsStudyHydrator.GetNextHydratedItemAsync(db, cat, null);
                    }
                }
            }
            catch { }

            if (studyCard is null)
                studyCard = await KidsStudyHydrator.SearchHydratedItemAsync(db, msg);

            return Results.Ok(new { replyText, studyCard });
        });
    }

    public record AiChatReplyReq(string? UserId, string? Message);

    public record FriendQuizQuestionDto(string Question, string Answer);
    public record FriendQuizCreateReq(string? OwnerUserId, string? Title, List<FriendQuizQuestionDto>? Questions);
    public record FriendQuizSubmitReq(string? FriendUserId, List<string>? Answers);
}

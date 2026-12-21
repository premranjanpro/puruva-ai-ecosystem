using System.Data;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.SignalR;
using PruvaVoice.Api.Hubs;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsSessionsEndpoints
{
    public static void MapKidsSessionsEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // Admin: Unified User-Wise Kids Timeline (Voice + Bottom Sheets + Chat + Drawings + Stories)
        admin.MapGet("/api/admin/kids/sessions", async (int? days, int? limit, int? offset, IDbConnection db) =>
        {
            await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var lim = Math.Clamp(limit ?? 80, 1, 200);
            var off = Math.Max(offset ?? 0, 0);
            DateTime? since = days is > 0 ? DateTime.UtcNow.AddDays(-days.Value) : null;

            var users = (await db.QueryAsync<dynamic>(@"
                WITH kids_users AS (
                    SELECT
                        m.user_id,
                        MAX(m.created_at) AS last_activity,
                        COUNT(*)::int AS message_count,
                        COUNT(*) FILTER (WHERE COALESCE(m.source, 'voice') = 'voice' OR m.call_session_id IS NOT NULL)::int AS voice_count,
                        COUNT(*) FILTER (WHERE m.source = 'chat')::int AS chat_count,
                        COUNT(*) FILTER (WHERE m.msg_type IN ('study_card', 'bottom_sheet', 'quiz_question', 'quiz_answer', 'mystery_box'))::int AS cards_count,
                        COUNT(*) FILTER (WHERE m.msg_type IN ('drawing_submission', 'story_card'))::int AS media_count
                    FROM ai_call_message m
                    WHERE (m.persona_id LIKE '%kids%' OR m.persona_id = 'persona_role_kids_learning')
                    GROUP BY m.user_id
                )
                SELECT
                    'user_' || ku.user_id::text AS session_key,
                    'unified' AS session_type,
                    ku.user_id,
                    COALESCE(NULLIF(p.child_name, ''), NULLIF(u.username, ''), u.phone, 'Child') AS child_name,
                    u.phone AS child_phone,
                    ku.last_activity,
                    ku.message_count,
                    ku.voice_count,
                    ku.chat_count,
                    ku.cards_count,
                    ku.media_count,
                    (SELECT cs.id FROM call_session cs
                     WHERE cs.caller_user_id = ku.user_id AND cs.room_name LIKE '%kids%'
                     ORDER BY cs.started_at DESC LIMIT 1) AS latest_call_session_id
                FROM kids_users ku
                LEFT JOIN app_user u ON u.id = ku.user_id
                LEFT JOIN kids_learning_progress p ON p.user_id = ku.user_id
                WHERE (@Since::timestamptz IS NULL OR ku.last_activity >= @Since::timestamptz)
                ORDER BY ku.last_activity DESC
                LIMIT @Lim OFFSET @Off",
                new { Since = since, Lim = lim, Off = off })).ToList();

            return Results.Ok(new { success = true, sessions = users, limit = lim, offset = off });
        });

        // Admin: Paginated Unified Timeline for a Child User (Latest N first + Scroll-Up Cursor + Live After Cursor)
        admin.MapGet("/api/admin/kids/sessions/{sessionKey}/messages", async (
            string sessionKey,
            int? limit,
            string? before,
            string? after,
            string? source,
            IDbConnection db) =>
        {
            await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var lim = Math.Clamp(limit ?? 40, 1, 200);
            DateTime? beforeDt = null;
            if (!string.IsNullOrWhiteSpace(before) && DateTime.TryParse(before, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal, out var parsedBefore))
            {
                beforeDt = parsedBefore;
            }
            DateTime? afterDt = null;
            if (!string.IsNullOrWhiteSpace(after) && DateTime.TryParse(after, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal, out var parsedAfter))
            {
                afterDt = parsedAfter;
            }

            Guid? targetUserId = null;
            Guid? targetCallSessionId = null;

            if (sessionKey.StartsWith("user_", StringComparison.OrdinalIgnoreCase) &&
                Guid.TryParse(sessionKey.Substring("user_".Length), out var u1))
            {
                targetUserId = u1;
            }
            else if (Guid.TryParse(sessionKey, out var anyGuid))
            {
                var isCall = await db.ExecuteScalarAsync<int>(
                    "SELECT COUNT(*)::int FROM call_session WHERE id = @Id", new { Id = anyGuid });
                if (isCall > 0)
                    targetCallSessionId = anyGuid;
                else
                    targetUserId = anyGuid;
            }

            if (!targetUserId.HasValue && !targetCallSessionId.HasValue)
                return Results.BadRequest(new { success = false, error = "Invalid sessionKey" });

            var srcFilter = (source ?? "all").Trim().ToLowerInvariant();
            var srcClause = srcFilter switch
            {
                "voice" => "AND (COALESCE(m.source, 'voice') = 'voice' OR m.call_session_id IS NOT NULL)",
                "chat" => "AND m.source = 'chat'",
                "admin" => "AND m.source = 'admin'",
                "cards" => "AND m.msg_type IN ('study_card', 'bottom_sheet', 'quiz_question', 'quiz_answer', 'mystery_box', 'reward_stars', 'greeting')",
                "media" => "AND m.msg_type IN ('drawing_submission', 'story_card', 'image')",
                _ => ""
            };

            var whereOwner = targetUserId.HasValue
                ? "m.user_id = @OwnerId AND (m.persona_id LIKE '%kids%' OR m.persona_id = 'persona_role_kids_learning')"
                : "m.call_session_id = @OwnerId";
            var ownerId = targetUserId ?? targetCallSessionId!.Value;

            if (afterDt.HasValue)
            {
                var newer = (await db.QueryAsync<dynamic>(
                    $@"SELECT m.id, m.user_id::text AS user_id, m.role, m.content, m.persona_id, m.created_at,
                              m.call_session_id,
                              COALESCE(NULLIF(m.source, ''), CASE WHEN m.call_session_id IS NOT NULL THEN 'voice' ELSE 'chat' END) AS source,
                              COALESCE(NULLIF(m.msg_type, ''), 'text') AS msg_type,
                              m.payload_json::text AS payload_json,
                              COALESCE(m.stars_delta, 0)::int AS stars_delta,
                              m.input_tokens, m.output_tokens, m.temperature, m.accuracy, m.tool_name,
                              m.request_payload, m.response_payload, m.agent_task, m.tool_args,
                              m.tool_result, m.tool_reason, m.rag_used, m.embedding_info,
                              m.cache_hit, m.tools_offered, m.tools_called, m.memory_hits, m.ctx_tokens
                       FROM ai_call_message m
                       WHERE {whereOwner}
                         {srcClause}
                         AND m.created_at > @AfterDt::timestamptz
                       ORDER BY m.created_at ASC
                       LIMIT @FetchLim",
                    new { OwnerId = ownerId, AfterDt = afterDt.Value, FetchLim = lim })).ToList();
                return Results.Ok(new
                {
                    success = true,
                    session_key = sessionKey,
                    messages = newer,
                    hasMore = false
                });
            }

            var totalCount = await db.ExecuteScalarAsync<int>(
                $@"SELECT COUNT(*)::int FROM ai_call_message m WHERE {whereOwner} {srcClause}",
                new { OwnerId = ownerId });

            var rowsDesc = (await db.QueryAsync<dynamic>(
                $@"SELECT m.id, m.user_id::text AS user_id, m.role, m.content, m.persona_id, m.created_at,
                          m.call_session_id,
                          COALESCE(NULLIF(m.source, ''), CASE WHEN m.call_session_id IS NOT NULL THEN 'voice' ELSE 'chat' END) AS source,
                          COALESCE(NULLIF(m.msg_type, ''), 'text') AS msg_type,
                          m.payload_json::text AS payload_json,
                          COALESCE(m.stars_delta, 0)::int AS stars_delta,
                          m.input_tokens, m.output_tokens, m.temperature, m.accuracy, m.tool_name,
                          m.request_payload, m.response_payload, m.agent_task, m.tool_args,
                          m.tool_result, m.tool_reason, m.rag_used, m.embedding_info,
                          m.cache_hit, m.tools_offered, m.tools_called, m.memory_hits, m.ctx_tokens
                   FROM ai_call_message m
                   WHERE {whereOwner}
                     {srcClause}
                     AND (@BeforeDt::timestamptz IS NULL OR m.created_at < @BeforeDt::timestamptz)
                   ORDER BY m.created_at DESC
                   LIMIT @FetchLim",
                new { OwnerId = ownerId, BeforeDt = beforeDt, FetchLim = lim + 1 })).ToList();

            var hasMore = rowsDesc.Count > lim;
            var pageDesc = hasMore ? rowsDesc.Take(lim).ToList() : rowsDesc;
            var ordered = pageDesc.AsEnumerable().Reverse().ToList();
            string? nextCursor = ordered.Count > 0
                ? ((DateTime)ordered[0].created_at).ToUniversalTime().ToString("O")
                : null;

            return Results.Ok(new
            {
                success = true,
                session_key = sessionKey,
                messages = ordered,
                hasMore,
                nextCursor,
                totalCount
            });
        });

        static async Task<int> DeleteUserKidsTimelineAsync(IDbConnection db, Guid userId)
        {
            var deleted = 0;
            if (db.State != ConnectionState.Open) db.Open();
            using var tx = db.BeginTransaction();

            deleted += await db.ExecuteAsync(@"
                DELETE FROM ai_call_message
                WHERE user_id = @Uid
                  AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning');",
                new { Uid = userId }, transaction: tx);

            deleted += await db.ExecuteAsync(@"
                DELETE FROM call_session
                WHERE caller_user_id = @Uid AND room_name LIKE '%kids%';",
                new { Uid = userId }, transaction: tx);

            deleted += await db.ExecuteAsync(@"
                DELETE FROM kids_drawing_submission
                WHERE user_id = @UidStr;",
                new { UidStr = userId.ToString() }, transaction: tx);

            deleted += await db.ExecuteAsync(@"
                DELETE FROM ai_user_memory
                WHERE user_id = @Uid AND (persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning');",
                new { Uid = userId }, transaction: tx);

            tx.Commit();
            return deleted;
        }

        // Admin: Search study catalog + mystery boxes + greetings for @mention autocomplete
        admin.MapGet("/api/admin/kids/study-search", async (string? q, string? domain, int? limit, IDbConnection db) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
            var cleanQ = (q ?? "").Trim();
            var cleanDom = (domain ?? "").Trim().ToLowerInvariant();
            var lim = Math.Clamp(limit ?? 15, 1, 40);
            var results = new List<object>();

            if (cleanDom is "" or "study")
            {
                var studyRows = await KidsStudyHydrator.SearchStudyCatalogAsync(db, cleanQ, "", lim);
                foreach (var r in studyRows)
                {
                    results.Add(new
                    {
                        id = (string)r.id,
                        kind = "study_card",
                        item_type = (string)r.item_type,
                        title_en = (string)r.title_en,
                        title_hi = (string)r.title_hi,
                        group_name = (string)r.group_name,
                        emoji = (string)r.emoji,
                        reward_stars = (int)r.reward_stars,
                        study_item_id = (string)r.id
                    });
                }
            }
            else if (cleanDom != "mystery_box" && cleanDom != "greeting")
            {
                var studyRows = await KidsStudyHydrator.SearchStudyCatalogAsync(db, cleanQ, cleanDom, lim);
                foreach (var r in studyRows)
                {
                    results.Add(new
                    {
                        id = (string)r.id,
                        kind = "study_card",
                        item_type = (string)r.item_type,
                        title_en = (string)r.title_en,
                        title_hi = (string)r.title_hi,
                        group_name = (string)r.group_name,
                        emoji = (string)r.emoji,
                        reward_stars = (int)r.reward_stars,
                        study_item_id = (string)r.id
                    });
                }
            }

            if (cleanDom is "" or "mystery_box")
            {
                var boxes = await db.QueryAsync<dynamic>(@"
                    SELECT id, title, badge_emoji, reward_stars, rarity, surprise_message
                    FROM kids_mystery_boxes
                    WHERE is_active = TRUE
                      AND (@Q = '' OR title ILIKE @Like OR surprise_message ILIKE @Like)
                    ORDER BY id ASC
                    LIMIT 8;",
                    new { Q = cleanQ, Like = $"%{cleanQ}%" });
                foreach (var b in boxes)
                {
                    results.Add(new
                    {
                        id = $"box_{b.id}",
                        kind = "mystery_box",
                        item_type = "mystery_box",
                        title_en = (string)b.title,
                        title_hi = (string)(b.rarity ?? "Mystery Box"),
                        group_name = "Mystery Box",
                        emoji = (string)(b.badge_emoji ?? "🎁"),
                        reward_stars = (int)(b.reward_stars ?? 5),
                        mystery_box_id = (int)b.id
                    });
                }
            }

            if (cleanDom is "" or "greeting")
            {
                var greets = await db.QueryAsync<dynamic>(@"
                    SELECT g.id::text AS id, g.title,
                           COALESCE(gt.template_text, g.title) AS body_text
                    FROM kids_greeting_template g
                    LEFT JOIN kids_greeting_translation gt
                      ON gt.greeting_id = g.id AND gt.language_code IN ('hinglish', 'hi', 'en')
                    WHERE g.is_active = TRUE
                      AND (@Q = '' OR g.title ILIKE @Like OR COALESCE(gt.template_text,'') ILIKE @Like)
                    ORDER BY g.id ASC
                    LIMIT 8;",
                    new { Q = cleanQ, Like = $"%{cleanQ}%" });
                foreach (var g in greets)
                {
                    results.Add(new
                    {
                        id = $"greet_{g.id}",
                        kind = "greeting",
                        item_type = "greeting",
                        title_en = (string)(g.body_text ?? g.title),
                        title_hi = (string)g.title,
                        group_name = "Greeting",
                        emoji = "👋",
                        reward_stars = 0,
                        greeting_id = (string)g.id
                    });
                }
            }

            return Results.Ok(new { success = true, items = results.Take(lim).ToList() });
        });

        // Admin: List built-in Kids painted PNG illustrations for instant image push
        admin.MapGet("/api/admin/kids/art-gallery", (string? q, IWebHostEnvironment env) =>
        {
            var root = env.WebRootPath ?? Path.Combine(AppContext.BaseDirectory, "wwwroot");
            var artDir = Path.Combine(root, "kids-art");
            if (!Directory.Exists(artDir))
                return Results.Ok(new { success = true, images = Array.Empty<object>() });

            var cleanQ = (q ?? "").Trim().ToLowerInvariant();
            var files = Directory.GetFiles(artDir, "*.png")
                .Select(Path.GetFileName)
                .Where(f => !string.IsNullOrWhiteSpace(f) && (cleanQ == "" || f!.ToLowerInvariant().Contains(cleanQ)))
                .OrderBy(f => f)
                .Take(60)
                .Select(f => new { name = f, url = $"/api/kids/art/{f}" })
                .ToList();
            return Results.Ok(new { success = true, images = files });
        });

        // Admin: Upload image for Kid chat push
        admin.MapPost("/api/admin/kids/upload-media", async (HttpRequest request, IWebHostEnvironment env) =>
        {
            if (!request.HasFormContentType)
                return Results.BadRequest(new { error = "multipart/form-data required" });
            var form = await request.ReadFormAsync();
            var file = form.Files.GetFile("file") ?? form.Files.FirstOrDefault();
            if (file == null || file.Length == 0)
                return Results.BadRequest(new { error = "No file uploaded" });
            if (file.Length > 5 * 1024 * 1024)
                return Results.BadRequest(new { error = "Max file size is 5 MB" });

            var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
            if (ext is not (".png" or ".jpg" or ".jpeg" or ".webp" or ".gif" or ".svg"))
                return Results.BadRequest(new { error = "Only PNG, JPG, WEBP, GIF, or SVG images allowed" });

            var root = env.WebRootPath ?? Path.Combine(AppContext.BaseDirectory, "wwwroot");
            var dir = Path.Combine(root, "kids-media", "admin_uploads");
            Directory.CreateDirectory(dir);
            var safeName = $"{Guid.NewGuid():N}{ext}";
            var fullPath = Path.Combine(dir, safeName);
            await using (var fs = File.Create(fullPath))
            {
                await file.CopyToAsync(fs);
            }
            return Results.Ok(new { ok = true, url = $"/kids-media/admin_uploads/{safeName}" });
        }).DisableAntiforgery();

        // Admin: Push Text, Image, Greeting, Star Reward, Mystery Box, or Study Card live to Kid Timeline
        admin.MapPost("/api/admin/kids/sessions/{sessionKey}/send", async (
            string sessionKey,
            AdminSendKidsMessageDto req,
            IDbConnection db,
            IHubContext<CallHub> hub) =>
        {
            await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);

            Guid? userGuid = null;
            if (sessionKey.StartsWith("user_", StringComparison.OrdinalIgnoreCase) &&
                Guid.TryParse(sessionKey.Substring("user_".Length), out var u1))
            {
                userGuid = u1;
            }
            else if (Guid.TryParse(sessionKey, out var u2))
            {
                userGuid = u2;
            }

            if (!userGuid.HasValue)
                return Results.BadRequest(new { success = false, error = "Invalid sessionKey" });

            var uid = userGuid.Value;
            var kind = (req.Kind ?? "text").Trim().ToLowerInvariant();
            var customText = (req.Text ?? "").Trim();
            string msgType = "text";
            string content = customText;
            string? payloadJson = null;
            int starsDelta = 0;

            switch (kind)
            {
                case "image":
                {
                    var imgUrl = (req.ImageUrl ?? "").Trim();
                    if (string.IsNullOrWhiteSpace(imgUrl))
                        return Results.BadRequest(new { success = false, error = "imageUrl is required" });
                    msgType = "image";
                    content = string.IsNullOrWhiteSpace(customText) ? "🖼️ Puruva sent you a picture!" : customText;
                    payloadJson = JsonSerializer.Serialize(new
                    {
                        imageUrl = imgUrl,
                        caption = customText,
                        speakAloud = req.SpeakAloud
                    });
                    break;
                }
                case "greeting":
                {
                    string greetText = customText;
                    string greetTitle = "Warm Greeting 👋";
                    if (!string.IsNullOrWhiteSpace(req.GreetingId))
                    {
                        var gRow = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                            SELECT g.title, COALESCE(gt.template_text, g.title) AS body_text
                            FROM kids_greeting_template g
                            LEFT JOIN kids_greeting_translation gt
                              ON gt.greeting_id = g.id AND gt.language_code IN ('hinglish', 'hi', 'en')
                            WHERE g.id::text = @Id
                            LIMIT 1;",
                            new { Id = req.GreetingId.Trim() });
                        if (gRow != null)
                        {
                            greetTitle = (string)(gRow.title ?? greetTitle);
                            if (string.IsNullOrWhiteSpace(greetText))
                                greetText = (string)(gRow.body_text ?? greetTitle);
                        }
                    }
                    if (string.IsNullOrWhiteSpace(greetText))
                        greetText = "Namaste Champ! Aaj kuch naya aur mazedaar seekhte hain! 🌟";
                    msgType = "greeting";
                    content = greetText;
                    payloadJson = JsonSerializer.Serialize(new
                    {
                        title = greetTitle,
                        text = greetText,
                        emoji = "👋",
                        speakAloud = req.SpeakAloud
                    });
                    break;
                }
                case "reward_stars":
                {
                    starsDelta = Math.Clamp(req.StarsDelta <= 0 ? 5 : req.StarsDelta, 1, 50);
                    var badgeTitle = string.IsNullOrWhiteSpace(req.BadgeTitle) ? "Super Star Award!" : req.BadgeTitle.Trim();
                    content = string.IsNullOrWhiteSpace(customText)
                        ? $"⭐ Wah Champ! Puruva Admin ne aapko +{starsDelta} Stars ({badgeTitle}) reward kiye hain!"
                        : customText;
                    msgType = "reward_stars";
                    payloadJson = JsonSerializer.Serialize(new
                    {
                        badgeTitle,
                        stars = starsDelta,
                        message = content,
                        speakAloud = req.SpeakAloud
                    });
                    break;
                }
                case "mystery_box":
                {
                    if (!req.MysteryBoxId.HasValue)
                        return Results.BadRequest(new { success = false, error = "mysteryBoxId is required" });
                    var box = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                        SELECT id, title,
                               reward_stars AS ""rewardStars"",
                               badge_emoji AS ""badgeEmoji"",
                               image_url AS ""imageUrl"",
                               surprise_message AS ""surpriseMessage"",
                               box_type AS ""boxType"",
                               outcome_type AS ""outcomeType"",
                               rarity,
                               reward_badge_title AS ""rewardBadgeTitle"",
                               animation_theme AS ""animationTheme"",
                               quest_question AS ""questQuestion"",
                               quest_options_json::text AS ""questOptionsJson"",
                               quest_answer AS ""questAnswer""
                        FROM kids_mystery_boxes
                        WHERE id = @Id
                        LIMIT 1;",
                        new { Id = req.MysteryBoxId.Value });
                    if (box == null)
                        return Results.NotFound(new { success = false, error = "Mystery box not found" });
                    msgType = "mystery_box";
                    content = string.IsNullOrWhiteSpace(customText)
                        ? $"🎁 Surprise! Scratch & open: {(string)box.title}"
                        : customText;
                    payloadJson = JsonSerializer.Serialize((object)box);
                    break;
                }
                case "study_card":
                {
                    var item = await KidsStudyHydrator.GetHydratedItemByIdAsync(db, req.StudyItemId);
                    if (item == null)
                        return Results.NotFound(new { success = false, error = "Study item not found" });
                    var itemJson = JsonSerializer.Serialize(item);
                    using var doc = JsonDocument.Parse(itemJson);
                    var bType = doc.RootElement.TryGetProperty("bubbleType", out var bt) ? bt.GetString() : "";
                    var itemTitle = doc.RootElement.TryGetProperty("title", out var tt) ? tt.GetString() : "Study Card";
                    msgType = string.Equals(bType, "story_scene", StringComparison.OrdinalIgnoreCase) ? "story_card" : "study_card";
                    content = string.IsNullOrWhiteSpace(customText) ? (itemTitle ?? "Study Card") : customText;
                    payloadJson = itemJson;
                    break;
                }
                default:
                {
                    if (string.IsNullOrWhiteSpace(customText))
                        return Results.BadRequest(new { success = false, error = "text is required" });
                    msgType = "text";
                    content = customText;
                    if (req.SpeakAloud)
                        payloadJson = JsonSerializer.Serialize(new { speakAloud = true });
                    break;
                }
            }

            var msgId = await db.ExecuteScalarAsync<Guid>(@"
                INSERT INTO ai_call_message (
                    user_id, persona_id, role, content, source, msg_type, payload_json, stars_delta,
                    agent_task, tool_name, tool_reason, input_tokens, output_tokens, created_at)
                VALUES (
                    @Uid, 'persona_role_kids_learning', 'assistant', @Content, 'admin', @MsgType,
                    NULLIF(@PayloadJson, '')::jsonb, @StarsDelta,
                    'admin_push', 'admin_composer', @ToolReason, 0, 0, NOW())
                RETURNING id;",
                new
                {
                    Uid = uid,
                    Content = content,
                    MsgType = msgType,
                    PayloadJson = payloadJson,
                    StarsDelta = starsDelta,
                    ToolReason = $"Pushed directly by Admin ({kind})"
                });

            var pushed = await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, msgId);
            return Results.Ok(new { ok = true, message = pushed });
        });

        // Admin: Clear one user's unified Kids timeline + calls + drawings
        admin.MapDelete("/api/admin/kids/sessions/{sessionKey}", async (string sessionKey, HttpContext ctx, IDbConnection db) =>
        {
            Guid? userGuid = null;
            if (sessionKey.StartsWith("user_", StringComparison.OrdinalIgnoreCase) &&
                Guid.TryParse(sessionKey.Substring("user_".Length), out var u1))
            {
                userGuid = u1;
            }
            else if (Guid.TryParse(sessionKey, out var u2))
            {
                userGuid = u2;
            }

            if (!userGuid.HasValue)
                return Results.BadRequest(new { success = false, error = "Invalid sessionKey" });

            var deleted = await DeleteUserKidsTimelineAsync(db, userGuid.Value);
            await KidsContextEndpoints.LogAuditAsync(db, ctx, "clear_user_timeline", "kids_user", sessionKey, $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        // Admin: Clear ALL Kids test sessions, messages, drawings, and memories cleanly
        admin.MapDelete("/api/admin/kids/sessions/clear-all", async (HttpContext ctx, IDbConnection db) =>
        {
            if (db.State != ConnectionState.Open) db.Open();
            using var tx = db.BeginTransaction();
            var deleted = 0;

            deleted += await db.ExecuteAsync(@"
                DELETE FROM ai_call_message
                WHERE persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning';", transaction: tx);
            deleted += await db.ExecuteAsync(@"
                DELETE FROM call_session
                WHERE room_name LIKE '%kids%';", transaction: tx);
            deleted += await db.ExecuteAsync("DELETE FROM kids_drawing_submission;", transaction: tx);
            deleted += await db.ExecuteAsync(@"
                DELETE FROM ai_user_memory
                WHERE persona_id LIKE '%kids%' OR persona_id = 'persona_role_kids_learning';", transaction: tx);
            try { deleted += await db.ExecuteAsync("DELETE FROM kids_chat_messages;", transaction: tx); } catch { }

            tx.Commit();
            await KidsContextEndpoints.LogAuditAsync(db, ctx, "clear_all_kids_sessions", "kids_timeline", "all", $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        admin.MapDelete("/api/admin/kids/messages/{messageId}", async (string messageId, HttpContext ctx, IDbConnection db) =>
        {
            var deleted = 0;
            if (Guid.TryParse(messageId, out var msgGuid))
            {
                deleted += await db.ExecuteAsync(
                    "DELETE FROM ai_call_message WHERE id = @MsgId;",
                    new { MsgId = msgGuid });
            }
            await KidsContextEndpoints.LogAuditAsync(db, ctx, "delete_message", "ai_call_message", messageId, $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        // Per-Turn LLM Telemetry & Full AI Trace Persistence
        app.MapPost("/api/kids/sessions/telemetry", async (KidsTurnTelemetryDto dto, IDbConnection db, IHubContext<CallHub> hub) =>
        {
            if (!string.IsNullOrWhiteSpace(dto.MessageId))
            {
                await db.ExecuteAsync(@"
                    UPDATE ai_call_message
                    SET input_tokens = @InputTokens,
                        output_tokens = @OutputTokens,
                        temperature = @Temperature,
                        accuracy = @Accuracy,
                        tool_name = @ToolName,
                        request_payload = @RequestPayload,
                        response_payload = @ResponsePayload,
                        agent_task = @AgentTask,
                        tool_args = @ToolArgs,
                        tool_result = @ToolResult,
                        tool_reason = @ToolReason,
                        rag_used = @RagUsed,
                        embedding_info = @EmbeddingInfo,
                        cache_hit = @CacheHit,
                        tools_offered = @ToolsOffered,
                        tools_called = @ToolsCalled,
                        memory_hits = @MemoryHits,
                        ctx_tokens = @CtxTokens
                    WHERE id::text = @MessageId;",
                    dto);
                if (Guid.TryParse(dto.MessageId, out var telMsgId))
                {
                    await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, telMsgId, adminOnly: true);
                }
            }
            return Results.Ok(new { success = true });
        });
    }
}

public record AdminSendKidsMessageDto(
    string Kind = "text",
    string? Text = null,
    string? ImageUrl = null,
    string? StudyItemId = null,
    int? MysteryBoxId = null,
    string? GreetingId = null,
    int StarsDelta = 0,
    string? BadgeTitle = null,
    bool SpeakAloud = true
);

public record KidsTurnTelemetryDto(
    string? MessageId,
    int InputTokens = 0,
    int OutputTokens = 0,
    double Temperature = 0.4,
    int Accuracy = 95,
    string? ToolName = null,
    string? RequestPayload = null,
    string? ResponsePayload = null,
    string? AgentTask = null,
    string? ToolArgs = null,
    string? ToolResult = null,
    string? ToolReason = null,
    bool RagUsed = false,
    string? EmbeddingInfo = null,
    bool CacheHit = false,
    string? ToolsOffered = null,
    string? ToolsCalled = null,
    int MemoryHits = 0,
    int CtxTokens = 0
);

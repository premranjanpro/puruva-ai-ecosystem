using System.Data;
using System.Net.Http.Json;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.SignalR;
using PruvaVoice.Api.Endpoints.Kids;
using PruvaVoice.Api.Hubs;

namespace PruvaVoice.Api.Endpoints.AiCalls;

public static class AiMemoryAndReportsEndpoints
{
    public static void MapAiMemoryAndReportsEndpoints(this WebApplication app)
    {
        app.MapGet("/api/ai/memory", async (string? userId, string? personaId, IDbConnection db) =>
        {
            if (string.IsNullOrWhiteSpace(userId) || string.IsNullOrWhiteSpace(personaId))
                return Results.Ok(new { hasHistory = false, memorySummary = "", recentTurns = Array.Empty<object>() });

            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            var cleanUserId = userId.StartsWith("admin_") ? userId.Substring(6) : userId;
            if (!Guid.TryParse(cleanUserId, out var userGuid))
            {
                if (Guid.TryParse(userId, out var possibleCallId))
                {
                    var callerId = await db.ExecuteScalarAsync<Guid?>("SELECT caller_user_id FROM call_session WHERE id=@possibleCallId", new { possibleCallId });
                    if (callerId.HasValue) userGuid = callerId.Value;
                }
            }

            if (userGuid == Guid.Empty)
                return Results.Ok(new { hasHistory = false, memorySummary = "", recentTurns = Array.Empty<object>() });

            var cleanPersonaId = personaId.StartsWith("persona_role_") ? personaId : $"persona_role_{personaId}";

            var memory = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT * FROM ai_user_memory WHERE user_id=@userGuid AND persona_id=@cleanPersonaId",
                new { userGuid, cleanPersonaId });

            var turns = await db.QueryAsync<dynamic>(@"
                SELECT role, content, source, msg_type, payload_json::text AS payload_json
                FROM ai_call_message
                WHERE user_id=@userGuid AND persona_id=@cleanPersonaId
                ORDER BY created_at DESC
                LIMIT 12",
                new { userGuid, cleanPersonaId });

            var recentTurns = turns.Reverse().Select(t =>
            {
                string role = (string)t.role;
                string content = (string)t.content;
                string mType = (string?)t.msg_type ?? "text";
                string src = (string?)t.source ?? "voice";
                if (mType != "text" && !string.IsNullOrWhiteSpace((string?)t.payload_json))
                {
                    content = $"[{src}:{mType}] {content}";
                }
                return new { role, content, source = src, msgType = mType };
            }).ToList();
            var hasHistory = memory != null || recentTurns.Count > 0;
            var summary = memory != null ? (string)memory.memory_summary : "";
            var totalCalls = memory != null ? (int)memory.total_calls : (recentTurns.Count > 0 ? 1 : 0);

            DateTime? lastCallAt = null;
            if (memory != null && memory.last_call_at != null)
            {
                lastCallAt = (DateTime)memory.last_call_at;
            }
            double? hoursSinceLastCall = lastCallAt.HasValue ? Math.Round((DateTime.UtcNow - lastCallAt.Value).TotalHours, 1) : null;
            double? daysSinceLastCall = lastCallAt.HasValue ? Math.Round((DateTime.UtcNow - lastCallAt.Value).TotalDays, 1) : null;
            var lastTopic = memory != null && memory.last_topic != null ? (string)memory.last_topic : "";
            var lastUserStatement = memory != null && memory.last_user_statement != null ? (string)memory.last_user_statement : "";
            var lastOpeningStyle = memory != null && memory.last_opening_style != null ? (string)memory.last_opening_style : "default";

            var familyMembers = await db.QueryAsync<dynamic>(
                "SELECT id, relation, name, nickname, age, birthday, favorite_color, favorite_food, hobbies, health_notes, preferences::text AS preferences_json FROM ai_user_family_member WHERE user_id=@userGuid ORDER BY created_at ASC",
                new { userGuid });

            string rememberedName = memory != null ? (string)(memory.child_name ?? memory.user_name ?? "") : "";
            if (string.IsNullOrWhiteSpace(rememberedName))
            {
                var dbName = await db.ExecuteScalarAsync<string?>(
                    "SELECT COALESCE(NULLIF(p.child_name, ''), NULLIF(u.username, '')) FROM app_user u LEFT JOIN kids_learning_progress p ON p.user_id = u.id WHERE u.id=@userGuid",
                    new { userGuid });
                if (!string.IsNullOrWhiteSpace(dbName)) rememberedName = dbName;
            }
            if (string.IsNullOrWhiteSpace(rememberedName))
            {
                var childFromRep = await db.ExecuteScalarAsync<string?>(
                    "SELECT child_name FROM ai_call_learning_report WHERE (caller_id=@cleanUserId OR caller_id=@userGuidStr) AND child_name IS NOT NULL AND child_name != '' ORDER BY created_at DESC LIMIT 1",
                    new { cleanUserId, userGuidStr = userGuid.ToString() });
                if (!string.IsNullOrWhiteSpace(childFromRep)) rememberedName = childFromRep;
            }

            string rememberedLanguage = await db.ExecuteScalarAsync<string?>(
                "SELECT COALESCE(NULLIF(p.preferred_language, ''), NULLIF(u.language, ''), 'hinglish') FROM app_user u LEFT JOIN kids_learning_progress p ON p.user_id = u.id WHERE u.id=@userGuid",
                new { userGuid }) ?? "hinglish";

            return Results.Ok(new
            {
                hasHistory,
                userName = rememberedName,
                childName = rememberedName,
                language = rememberedLanguage,
                preferredLanguage = rememberedLanguage,
                totalCalls,
                daysSinceLastCall,
                hoursSinceLastCall,
                lastTopic,
                lastUserStatement,
                lastOpeningStyle,
                memorySummary = summary,
                familyMembers,
                recentTurns
            });
        });

        app.MapPost("/api/ai/memory/append-turn", async (AppendTurnDto dto, IDbConnection db, IHubContext<CallHub> hub) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            if (string.IsNullOrWhiteSpace(dto.Content))
                return Results.Ok(new { success = true });

            Guid.TryParse(dto.CallId, out var callGuid);
            var rawUser = (dto.UserId ?? "").StartsWith("admin_") ? (dto.UserId ?? "").Substring(6) : (dto.UserId ?? "");
            if (!Guid.TryParse(rawUser, out var userGuid))
            {
                userGuid = await KidsChatAndMysteryEndpoints.ResolveKidsUserGuidAsync(db, rawUser);
            }
            if (userGuid == Guid.Empty && callGuid != Guid.Empty)
            {
                var cid = await db.ExecuteScalarAsync<Guid?>("SELECT caller_user_id FROM call_session WHERE id=@callGuid", new { callGuid });
                if (cid.HasValue) userGuid = cid.Value;
            }

            if (userGuid != Guid.Empty)
            {
                var cleanPersonaId = (dto.PersonaId ?? "").StartsWith("persona_role_") ? dto.PersonaId : $"persona_role_{dto.PersonaId}";
                var cleanSource = string.IsNullOrWhiteSpace(dto.Source) ? "voice" : dto.Source.Trim().ToLowerInvariant();
                var cleanMsgType = string.IsNullOrWhiteSpace(dto.MsgType) ? "text" : dto.MsgType.Trim().ToLowerInvariant();
                var insertedId = await db.ExecuteScalarAsync<Guid>(@"
                    INSERT INTO ai_call_message(
                        call_session_id, user_id, persona_id, role, content,
                        source, msg_type, payload_json, stars_delta,
                        input_tokens, output_tokens, temperature, accuracy, tool_name,
                        request_payload, response_payload, agent_task, tool_args,
                        tool_result, tool_reason, rag_used, embedding_info,
                        cache_hit, tools_offered, tools_called, memory_hits, ctx_tokens,
                        created_at)
                    VALUES(
                        @callGuid, @userGuid, @cleanPersonaId, @Role, @Content,
                        @cleanSource, @cleanMsgType, NULLIF(@PayloadJson, '')::jsonb, @StarsDelta,
                        @InputTokens, @OutputTokens, @Temperature, @Accuracy, @ToolName,
                        @RequestPayload, @ResponsePayload, @AgentTask, @ToolArgs,
                        @ToolResult, @ToolReason, @RagUsed, @EmbeddingInfo,
                        @CacheHit, @ToolsOffered, @ToolsCalled, @MemoryHits, @CtxTokens,
                        now())
                    RETURNING id",
                    new
                    {
                        callGuid = (callGuid == Guid.Empty ? (Guid?)null : callGuid),
                        userGuid,
                        cleanPersonaId,
                        dto.Role,
                        dto.Content,
                        cleanSource,
                        cleanMsgType,
                        dto.PayloadJson,
                        dto.StarsDelta,
                        dto.InputTokens,
                        dto.OutputTokens,
                        dto.Temperature,
                        dto.Accuracy,
                        dto.ToolName,
                        dto.RequestPayload,
                        dto.ResponsePayload,
                        dto.AgentTask,
                        dto.ToolArgs,
                        dto.ToolResult,
                        dto.ToolReason,
                        dto.RagUsed,
                        dto.EmbeddingInfo,
                        dto.CacheHit,
                        dto.ToolsOffered,
                        dto.ToolsCalled,
                        dto.MemoryHits,
                        dto.CtxTokens,
                    });
                if (cleanPersonaId.Contains("kids", StringComparison.OrdinalIgnoreCase))
                {
                    await KidsTimelineRealtime.BroadcastByIdAsync(db, hub, insertedId);
                }
                return Results.Ok(new { success = true, message_id = insertedId });
            }
            return Results.BadRequest(new { error = "unresolved user_id" });
        });

        app.MapPost("/api/ai/memory/save", async (SaveAiMemoryDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            Guid.TryParse(dto.CallId, out var callGuid);
            var rawUser = (dto.UserId ?? "").StartsWith("admin_") ? (dto.UserId ?? "").Substring(6) : (dto.UserId ?? "");
            if (!Guid.TryParse(rawUser, out var userGuid))
            {
                userGuid = await KidsChatAndMysteryEndpoints.ResolveKidsUserGuidAsync(db, rawUser);
            }
            if (userGuid == Guid.Empty && callGuid != Guid.Empty)
            {
                var cid = await db.ExecuteScalarAsync<Guid?>("SELECT caller_user_id FROM call_session WHERE id=@callGuid", new { callGuid });
                if (cid.HasValue) userGuid = cid.Value;
            }

            if (userGuid == Guid.Empty)
                return Results.Ok(new { success = false, reason = "User GUID could not be resolved" });

            var cleanPersonaId = (dto.PersonaId ?? "").StartsWith("persona_role_") ? dto.PersonaId : $"persona_role_{dto.PersonaId}";

            if (dto.Turns != null && dto.Turns.Count > 0)
            {
                // Avoid duplicating turns already persisted in real-time via /api/ai/memory/append-turn
                int existingCount = 0;
                if (callGuid != Guid.Empty)
                {
                    existingCount = await db.ExecuteScalarAsync<int>(
                        "SELECT COUNT(*) FROM ai_call_message WHERE call_session_id = @callGuid",
                        new { callGuid });
                }

                if (existingCount == 0)
                {
                    foreach (var turn in dto.Turns)
                    {
                        if (!string.IsNullOrWhiteSpace(turn.Content))
                        {
                            await db.ExecuteAsync(
                                "INSERT INTO ai_call_message(call_session_id, user_id, persona_id, role, content, created_at) " +
                                "VALUES(@callGuid, @userGuid, @cleanPersonaId, @Role, @Content, now())",
                                new { callGuid = (callGuid == Guid.Empty ? (Guid?)null : callGuid), userGuid, cleanPersonaId, turn.Role, turn.Content }
                            );
                        }
                    }
                }
            }

            var summary = dto.MemorySummary ?? "";
            var lastTopic = dto.LastTopic ?? "";
            var lastUserStatement = dto.LastUserStatement ?? "";
            var lastOpeningStyle = dto.LastOpeningStyle ?? "default";
            var userName = dto.UserName ?? "";

            await db.ExecuteAsync(@"
                INSERT INTO ai_user_memory(user_id, persona_id, memory_summary, last_topic, last_user_statement, last_opening_style, user_name, child_name, last_call_at, total_calls, updated_at)
                VALUES(@userGuid, @cleanPersonaId, @summary, @lastTopic, @lastUserStatement, @lastOpeningStyle, @userName, @userName, now(), 1, now())
                ON CONFLICT (user_id, persona_id) DO UPDATE
                SET memory_summary = CASE WHEN @summary <> '' THEN @summary ELSE ai_user_memory.memory_summary END,
                    last_topic = CASE WHEN @lastTopic <> '' THEN @lastTopic ELSE ai_user_memory.last_topic END,
                    last_user_statement = CASE WHEN @lastUserStatement <> '' THEN @lastUserStatement ELSE ai_user_memory.last_user_statement END,
                    last_opening_style = CASE WHEN @lastOpeningStyle <> '' THEN @lastOpeningStyle ELSE ai_user_memory.last_opening_style END,
                    user_name = CASE WHEN @userName <> '' THEN @userName ELSE ai_user_memory.user_name END,
                    child_name = CASE WHEN @userName <> '' THEN @userName ELSE ai_user_memory.child_name END,
                    total_calls = ai_user_memory.total_calls + 1,
                    last_call_at = now(),
                    updated_at = now()",
                new { userGuid, cleanPersonaId, summary, lastTopic, lastUserStatement, lastOpeningStyle, userName });

            return Results.Ok(new { success = true, savedTurns = dto.Turns?.Count ?? 0 });
        });

        app.MapGet("/api/ai/user-family", async (string? userId, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var rawUser = (userId ?? "").StartsWith("admin_") ? (userId ?? "").Substring(6) : (userId ?? "");
            if (!Guid.TryParse(rawUser, out var userGuid))
                return Results.Ok(Array.Empty<object>());

            var family = await db.QueryAsync<dynamic>(
                "SELECT id, user_id, relation, name, nickname, age, birthday, favorite_color, favorite_food, hobbies, health_notes, preferences::text AS preferences_json, created_at, updated_at FROM ai_user_family_member WHERE user_id=@userGuid ORDER BY created_at ASC",
                new { userGuid });
            return Results.Ok(family);
        });

        app.MapPost("/api/ai/user-family", async (UpsertFamilyMemberDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var rawUser = (dto.UserId ?? "").StartsWith("admin_") ? (dto.UserId ?? "").Substring(6) : (dto.UserId ?? "");
            if (!Guid.TryParse(rawUser, out var userGuid))
                return Results.BadRequest(new { error = "Valid user ID is required" });

            if (string.IsNullOrWhiteSpace(dto.Relation) || string.IsNullOrWhiteSpace(dto.Name))
                return Results.BadRequest(new { error = "Relation and Name are required" });

            var rel = dto.Relation.Trim().ToLower();
            var name = dto.Name.Trim();
            var prefs = string.IsNullOrWhiteSpace(dto.PreferencesJson) ? "{}" : dto.PreferencesJson;

            Guid memberId = dto.Id ?? Guid.Empty;
            if (memberId == Guid.Empty)
            {
                var existingId = await db.ExecuteScalarAsync<Guid?>(
                    "SELECT id FROM ai_user_family_member WHERE user_id=@userGuid AND LOWER(relation)=@rel AND (LOWER(name)=LOWER(@name) OR @rel IN ('mother', 'father', 'spouse')) LIMIT 1",
                    new { userGuid, rel, name });
                if (existingId.HasValue) memberId = existingId.Value;
            }

            if (memberId != Guid.Empty)
            {
                await db.ExecuteAsync(@"
                    UPDATE ai_user_family_member
                    SET name = @name,
                        nickname = COALESCE(NULLIF(@Nickname, ''), nickname),
                        age = COALESCE(@Age, age),
                        birthday = COALESCE(NULLIF(@Birthday, ''), birthday),
                        favorite_color = COALESCE(NULLIF(@FavoriteColor, ''), favorite_color),
                        favorite_food = COALESCE(NULLIF(@FavoriteFood, ''), favorite_food),
                        hobbies = COALESCE(NULLIF(@Hobbies, ''), hobbies),
                        health_notes = COALESCE(NULLIF(@HealthNotes, ''), health_notes),
                        preferences = CASE WHEN @prefs <> '{}' THEN @prefs::jsonb ELSE preferences END,
                        updated_at = now()
                    WHERE id = @memberId",
                    new
                    {
                        memberId, name, dto.Nickname, dto.Age, dto.Birthday,
                        dto.FavoriteColor, dto.FavoriteFood, dto.Hobbies, dto.HealthNotes, prefs
                    });
            }
            else
            {
                memberId = await db.ExecuteScalarAsync<Guid>(@"
                    INSERT INTO ai_user_family_member(user_id, relation, name, nickname, age, birthday, favorite_color, favorite_food, hobbies, health_notes, preferences, created_at, updated_at)
                    VALUES(@userGuid, @rel, @name, @Nickname, @Age, @Birthday, @FavoriteColor, @FavoriteFood, @Hobbies, @HealthNotes, @prefs::jsonb, now(), now())
                    RETURNING id",
                    new
                    {
                        userGuid, rel, name, dto.Nickname, dto.Age, dto.Birthday,
                        dto.FavoriteColor, dto.FavoriteFood, dto.Hobbies, dto.HealthNotes, prefs
                    });
            }

            return Results.Ok(new { success = true, id = memberId, message = $"Family member {name} ({rel}) saved successfully." });
        });

        app.MapDelete("/api/ai/user-family/{id:guid}", async (Guid id, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            await db.ExecuteAsync("DELETE FROM ai_user_family_member WHERE id=@id", new { id });
            return Results.Ok(new { success = true });
        });

        app.MapPost("/api/ai/calls/{callId}/structured-data", async (string callId, SaveStructuredDataDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            Guid callSessionId = Guid.Empty;
            if (Guid.TryParse(callId, out var parsedId)) callSessionId = parsedId;
            if (callSessionId == Guid.Empty && !string.IsNullOrWhiteSpace(dto.CallSessionId) && Guid.TryParse(dto.CallSessionId, out var parsedDtoId))
                callSessionId = parsedDtoId;
            if (callSessionId == Guid.Empty)
            {
                var queryId = !string.IsNullOrWhiteSpace(dto.CallSessionId) ? dto.CallSessionId : callId;
                var found = await db.ExecuteScalarAsync<Guid?>("SELECT id FROM call_session WHERE room_name LIKE @likeRoom OR id::text=@queryId LIMIT 1", new { queryId, likeRoom = $"%{queryId}%" });
                if (found.HasValue) callSessionId = found.Value;
            }
            if (callSessionId == Guid.Empty) callSessionId = Guid.NewGuid();

            Guid userId = Guid.Empty;
            if (!string.IsNullOrWhiteSpace(dto.UserId) && Guid.TryParse(dto.UserId, out var parsedUser)) userId = parsedUser;
            if (userId == Guid.Empty && callSessionId != Guid.Empty)
            {
                var foundUser = await db.ExecuteScalarAsync<Guid?>("SELECT caller_user_id FROM call_session WHERE id=@callSessionId", new { callSessionId });
                if (foundUser.HasValue) userId = foundUser.Value;
            }
            if (userId == Guid.Empty) userId = Guid.NewGuid();

            var safeJson = !string.IsNullOrWhiteSpace(dto.StructuredJson) ? dto.StructuredJson : "{}";

            await db.ExecuteAsync(@"
                INSERT INTO ai_call_structured_data (call_session_id, user_id, persona_id, data_type, structured_json, summary)
                VALUES (@callSessionId, @userId, @personaId, @dataType, @safeJson::jsonb, @summary)",
                new
                {
                    callSessionId, userId,
                    personaId = dto.PersonaId ?? "persona_role_cab_booking",
                    dataType = dto.DataType ?? "general",
                    safeJson,
                    summary = dto.Summary ?? ""
                });

            return Results.Ok(new { success = true, callSessionId });
        });

        app.MapPost("/api/ai/calls/{callId}/learning-report", async (string callId, JsonElement body, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            string callSessionIdStr = callId;
            Guid callSessionId = Guid.Empty;
            if (Guid.TryParse(callId, out var parsedId)) callSessionId = parsedId;

            if (callSessionId == Guid.Empty)
            {
                var found = await db.ExecuteScalarAsync<Guid?>("SELECT id FROM call_session WHERE room_name LIKE @likeRoom OR id::text=@callId LIMIT 1", new { callId, likeRoom = $"%{callId}%" });
                if (found.HasValue) callSessionId = found.Value;
            }
            if (callSessionId == Guid.Empty) callSessionId = Guid.NewGuid();

            Guid userId = Guid.Empty;
            var foundUser = await db.ExecuteScalarAsync<Guid?>("SELECT caller_user_id FROM call_session WHERE id=@callSessionId", new { callSessionId });
            if (foundUser.HasValue) userId = foundUser.Value;
            if (userId == Guid.Empty) userId = Guid.NewGuid();

            string rawJson = body.GetRawText();
            string callerId = body.TryGetProperty("caller_id", out var cProp) ? cProp.GetString() ?? "" : (body.TryGetProperty("callerId", out var ciProp) ? ciProp.GetString() ?? "" : "");
            int durationSec = body.TryGetProperty("duration_seconds", out var dProp) ? dProp.GetInt32() : (body.TryGetProperty("durationSeconds", out var dsProp) ? dsProp.GetInt32() : 0);
            string durationFmt = body.TryGetProperty("duration_formatted", out var dfProp) ? dfProp.GetString() ?? "" : (body.TryGetProperty("durationFormatted", out var dfsProp) ? dfsProp.GetString() ?? "" : "");
            if (string.IsNullOrWhiteSpace(durationFmt) && durationSec > 0)
                durationFmt = $"{durationSec / 60}m {durationSec % 60}s";
            string tier = body.TryGetProperty("curriculum_tier", out var tProp) ? tProp.GetString() ?? "primary" : (body.TryGetProperty("curriculumTier", out var ctProp) ? ctProp.GetString() ?? "primary" : "primary");
            int stars = body.TryGetProperty("stars_earned", out var sProp) ? sProp.GetInt32() : (body.TryGetProperty("starsEarned", out var seProp) ? seProp.GetInt32() : 0);
            string parentTip = body.TryGetProperty("parent_tip", out var ptProp) ? ptProp.GetString() ?? "" : (body.TryGetProperty("parentTip", out var pt2Prop) ? pt2Prop.GetString() ?? "" : "");

            await db.ExecuteAsync(@"
                INSERT INTO ai_call_learning_report (call_session_id, caller_id, duration_seconds, duration_formatted, curriculum_tier, stars_earned, parent_tip)
                VALUES (@callSessionIdStr, @callerId, @durationSec, @durationFmt, @tier, @stars, @parentTip)",
                new { callSessionIdStr, callerId, durationSec, durationFmt, tier, stars, parentTip });

            await db.ExecuteAsync(@"
                INSERT INTO ai_call_structured_data (call_session_id, user_id, persona_id, data_type, structured_json, summary)
                VALUES (@callSessionId, @userId, 'persona_role_kids_learning', 'kids_learning_report', @rawJson::jsonb, @parentTip)",
                new { callSessionId, userId, rawJson, parentTip });

            return Results.Ok(new { success = true, callSessionId, durationFormatted = durationFmt, starsEarned = stars });
        });

        app.MapGet("/api/ai/calls/{callId}/learning-report", async (string callId, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            var repRow = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT call_session_id, caller_id, duration_seconds, duration_formatted, curriculum_tier, stars_earned, parent_tip, created_at
                FROM ai_call_learning_report
                WHERE call_session_id = @callId
                ORDER BY created_at DESC LIMIT 1",
                new { callId });

            if (repRow != null)
            {
                return Results.Ok(new
                {
                    success = true,
                    callId = (string)repRow.call_session_id,
                    callerId = (string)repRow.caller_id,
                    durationSeconds = (int)repRow.duration_seconds,
                    durationFormatted = (string)repRow.duration_formatted,
                    curriculumTier = (string)repRow.curriculum_tier,
                    starsEarned = (int)repRow.stars_earned,
                    parentTip = (string)repRow.parent_tip,
                    createdAt = (DateTime)repRow.created_at
                });
            }

            var row = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT structured_json::text AS json_text, summary, created_at, persona_id
                FROM ai_call_structured_data
                WHERE (call_session_id::text = @callId OR call_session_id IN (SELECT id FROM call_session WHERE room_name LIKE @likeRoom))
                  AND data_type = 'kids_learning_report'
                ORDER BY created_at DESC LIMIT 1",
                new { callId, likeRoom = $"%{callId}%" });

            if (row == null) return Results.NotFound(new { error = "Learning report not found" });

            return Results.Ok(new
            {
                success = true,
                report = JsonDocument.Parse((string)row.json_text).RootElement,
                summary = (string)row.summary,
                createdAt = (DateTime)row.created_at
            });
        });

        app.MapGet("/api/ai/users/{userId}/learning-reports", async (string userId, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            Guid uid = Guid.Empty;
            if (Guid.TryParse(userId, out var g)) uid = g;

            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, call_session_id, structured_json::text AS json_text, summary, created_at
                FROM ai_call_structured_data
                WHERE user_id = @uid AND data_type = 'kids_learning_report'
                ORDER BY created_at DESC LIMIT 20",
                new { uid });

            var list = rows.Select(r => new
            {
                id = (Guid)r.id,
                callSessionId = (Guid)r.call_session_id,
                report = JsonDocument.Parse((string)r.json_text).RootElement,
                summary = (string)r.summary,
                createdAt = (DateTime)r.created_at
            });

            return Results.Ok(new { success = true, reports = list });
        });

        app.MapPost("/api/ai/godot-event", async (JsonElement body, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);

            string sessionId = body.TryGetProperty("session_id", out var sProp) ? sProp.GetString() ?? "" :
                               (body.TryGetProperty("sessionId", out var siProp) ? siProp.GetString() ?? "" : "");

            JsonElement eventElement = body.TryGetProperty("event", out var evProp) ? evProp : body;
            string eventType = eventElement.TryGetProperty("event", out var etProp) ? etProp.GetString() ?? "unknown" : "unknown";
            string rawEventJson = eventElement.GetRawText();

            string speech = "";
            object? action = null;
            string emotion = "happy";

            if (eventType == "puzzle_completed")
            {
                string puzzleId = eventElement.TryGetProperty("puzzle_id", out var pzProp) ? pzProp.GetString() ?? "" : "";
                speech = $"Shabash! Tumne {puzzleId} puzzle solve kar liya!";
                action = new { animation = "celebrate", target = "player", speech };
                emotion = "celebrating";
            }
            else if (eventType == "child_stuck")
            {
                speech = "Dost, agar koi dikkat ho rahi hai toh hint button dabao!";
                action = new { animation = "think", target = "player", speech };
                emotion = "thinking";
            }
            else if (eventType == "object_interacted")
            {
                string objectId = eventElement.TryGetProperty("object_id", out var objProp) ? objProp.GetString() ?? "" : "";
                speech = $"Dekho, {objectId}! Chalo dekhte hain isme kya rahasya hai!";
                action = new { animation = "point", target = objectId, speech };
                emotion = "excited";
            }

            try
            {
                string responseActionJson = action != null ? JsonSerializer.Serialize(action) : "{}";
                await db.ExecuteAsync(@"
                    INSERT INTO ai_godot_event (call_session_id, event_type, event_data, response_speech, response_action)
                    VALUES (@sessionId, @eventType, @rawEventJson::jsonb, @speech, @responseActionJson::jsonb)",
                    new { sessionId, eventType, rawEventJson, speech, responseActionJson });
            }
            catch { /* non-fatal database logging */ }

            return Results.Ok(new { success = true, speech, action, emotion });
        });

        // Persistent Kids Learning Progress
        app.MapGet("/api/kids/progress/{userId:guid}", async (Guid userId, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_learning_progress (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id UUID NOT NULL UNIQUE,
                    child_name TEXT DEFAULT '',
                    age_group TEXT DEFAULT '5-8',
                    preferred_language TEXT DEFAULT 'hinglish',
                    total_stars INT NOT NULL DEFAULT 0,
                    current_level INT NOT NULL DEFAULT 1,
                    topics_completed JSONB NOT NULL DEFAULT '[]'::jsonb,
                    topic_mastery JSONB NOT NULL DEFAULT '{}'::jsonb,
                    favorite_world TEXT DEFAULT 'zoo',
                    next_recommendation TEXT DEFAULT '',
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );
                CREATE TABLE IF NOT EXISTS kids_reward_idempotency (
                    user_id UUID NOT NULL,
                    idempotency_key TEXT NOT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    PRIMARY KEY (user_id, idempotency_key)
                )");

            var row = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT user_id, child_name, age_group, preferred_language, total_stars, current_level,
                       topics_completed::text AS topics_completed_json,
                       topic_mastery::text AS topic_mastery_json,
                       favorite_world, next_recommendation, updated_at
                FROM kids_learning_progress
                WHERE user_id = @userId",
                new { userId });

            if (row == null)
            {
                return Results.Ok(new
                {
                    success = true,
                    user_id = userId,
                    total_stars = 0,
                    current_level = 1,
                    age_group = "5-8",
                    favorite_world = "zoo",
                    topics_completed = "[]",
                    topic_mastery = "{}",
                    next_recommendation = "zoo_lion_safari"
                });
            }

            return Results.Ok(new { success = true, progress = row });
        });

        app.MapGet("/api/kids/recommend/{userId:guid}", async (Guid userId, IDbConnection db, IHttpClientFactory httpFactory) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            var row = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT age_group, topic_mastery::text AS topic_mastery_json
                FROM kids_learning_progress
                WHERE user_id = @userId",
                new { userId });

            string ageBand = row?.age_group?.ToString() ?? "6-8";
            string masteryRaw = row?.topic_mastery_json?.ToString() ?? "{}";
            Dictionary<string, double> masteryDict;
            try
            {
                masteryDict = JsonSerializer.Deserialize<Dictionary<string, double>>(masteryRaw) ?? new();
            }
            catch
            {
                masteryDict = new();
            }

            var aiBrainUrl = (Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL") ?? "http://localhost:8090").TrimEnd('/');
            try
            {
                var client = httpFactory.CreateClient();
                client.Timeout = TimeSpan.FromSeconds(4);
                var resp = await client.PostAsJsonAsync($"{aiBrainUrl}/curriculum/recommend", new
                {
                    user_id = userId.ToString(),
                    age_band = ageBand,
                    topic_mastery = masteryDict
                });
                if (resp.IsSuccessStatusCode)
                {
                    var json = await resp.Content.ReadFromJsonAsync<JsonElement>();
                    return Results.Ok(json);
                }
            }
            catch { }

            return Results.Ok(new
            {
                success = true,
                recommended_subject = "english_phonics",
                recommended_world = "school",
                mastery_score = 0.0,
                lessons = Array.Empty<object>()
            });
        });

        app.MapPost("/api/kids/progress/upsert", async (KidsProgressUpsertDto dto, IDbConnection db) =>
        {
            await AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_learning_progress (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id UUID NOT NULL UNIQUE,
                    child_name TEXT DEFAULT '',
                    age_group TEXT DEFAULT '5-8',
                    preferred_language TEXT DEFAULT 'hinglish',
                    total_stars INT NOT NULL DEFAULT 0,
                    current_level INT NOT NULL DEFAULT 1,
                    topics_completed JSONB NOT NULL DEFAULT '[]'::jsonb,
                    topic_mastery JSONB NOT NULL DEFAULT '{}'::jsonb,
                    favorite_world TEXT DEFAULT 'zoo',
                    next_recommendation TEXT DEFAULT '',
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );
                CREATE TABLE IF NOT EXISTS kids_reward_idempotency (
                    user_id UUID NOT NULL,
                    idempotency_key TEXT NOT NULL,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    PRIMARY KEY (user_id, idempotency_key)
                )");

            if (!string.IsNullOrWhiteSpace(dto.IdempotencyKey))
            {
                var inserted = await db.ExecuteAsync(@"
                    INSERT INTO kids_reward_idempotency (user_id, idempotency_key)
                    VALUES (@UserId, @Key)
                    ON CONFLICT (user_id, idempotency_key) DO NOTHING",
                    new { dto.UserId, Key = dto.IdempotencyKey.Trim() });
                if (inserted == 0)
                {
                    return Results.Ok(new { success = true, user_id = dto.UserId, deduplicated = true });
                }
            }

            await db.ExecuteAsync(@"
                INSERT INTO kids_learning_progress (
                    user_id, child_name, age_group, preferred_language,
                    total_stars, current_level, topics_completed, topic_mastery,
                    favorite_world, next_recommendation, updated_at
                )
                VALUES (
                    @UserId, COALESCE(@ChildName, ''), COALESCE(@AgeGroup, '5-8'), COALESCE(@PreferredLanguage, 'hinglish'),
                    GREATEST(0, @StarsDelta), GREATEST(1, @CurrentLevel),
                    COALESCE(@TopicsCompletedJson, '[]')::jsonb,
                    COALESCE(@TopicMasteryJson, '{}')::jsonb,
                    COALESCE(@FavoriteWorld, 'zoo'),
                    COALESCE(@NextRecommendation, ''),
                    now()
                )
                ON CONFLICT (user_id) DO UPDATE SET
                    child_name = COALESCE(NULLIF(@ChildName, ''), kids_learning_progress.child_name),
                    age_group = COALESCE(NULLIF(@AgeGroup, ''), kids_learning_progress.age_group),
                    preferred_language = COALESCE(NULLIF(@PreferredLanguage, ''), kids_learning_progress.preferred_language),
                    total_stars = kids_learning_progress.total_stars + GREATEST(0, @StarsDelta),
                    current_level = GREATEST(kids_learning_progress.current_level, @CurrentLevel),
                    topics_completed = COALESCE(NULLIF(@TopicsCompletedJson, '')::jsonb, kids_learning_progress.topics_completed),
                    topic_mastery = COALESCE(NULLIF(@TopicMasteryJson, '')::jsonb, kids_learning_progress.topic_mastery),
                    favorite_world = COALESCE(NULLIF(@FavoriteWorld, ''), kids_learning_progress.favorite_world),
                    next_recommendation = COALESCE(NULLIF(@NextRecommendation, ''), kids_learning_progress.next_recommendation),
                    updated_at = now()",
                dto);

            return Results.Ok(new { success = true, user_id = dto.UserId });
        });
    }
}

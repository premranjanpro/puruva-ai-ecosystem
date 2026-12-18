using System.Data;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Admin Drawing Sketch + Region Studio CRUD & Kid Drawing Submissions / Art Gallery + Reward Endpoint.
/// </summary>
public static class KidsDrawingEndpoints
{
    public static void MapKidsDrawingEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // Admin: List all 100+ sketches with their child regions
        admin.MapGet("/api/admin/kids/drawings", async (string? group_key, string? q, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var sketches = (await db.QueryAsync<dynamic>(@"
                SELECT s.*, d.svg_url, d.svg_markup, d.view_box, d.default_mode, d.allowed_modes_json::text AS allowed_modes_json,
                       COALESCE((SELECT json_agg(t.tag_id) FROM kids_content_tag_map t WHERE t.item_id = s.id), '[]'::json)::text AS tag_ids_json,
                       COALESCE((SELECT string_agg(k.keyword, ', ') FROM kids_keyword_route k WHERE k.target_item_id = s.id), '') AS trigger_keywords
                FROM kids_study_item s
                JOIN kids_drawing_detail d ON d.item_id = s.id
                WHERE s.item_type = 'drawing_sketch'
                  AND (@Gk IS NULL OR @Gk = '' OR s.group_key = @Gk)
                  AND (@Q IS NULL OR @Q = '' OR s.title_en ILIKE '%' || @Q || '%' OR s.title_hi ILIKE '%' || @Q || '%')
                ORDER BY s.sort_order ASC, s.title_en ASC",
                new { Gk = group_key, Q = q })).ToList();

            var regionsBySketch = (await db.QueryAsync<dynamic>(
                "SELECT * FROM kids_drawing_region ORDER BY sketch_item_id, step_order ASC"))
                .GroupBy(r => (string)r.sketch_item_id)
                .ToDictionary(g => g.Key, g => g.ToList());

            var result = sketches.Select(sk =>
            {
                var d = new Dictionary<string, object>((IDictionary<string, object>)sk);
                d["regions"] = regionsBySketch.TryGetValue((string)sk.id, out var list) ? list : new List<dynamic>();
                return d;
            }).ToList();

            return Results.Ok(new { success = true, drawings = result });
        });

        // Admin: Add or Update Sketch + Regions + Auto-Regenerate SVG
        admin.MapPost("/api/admin/kids/drawings", async (JsonElement body, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var id = await UpsertDrawingInternalAsync(body, db, env.WebRootPath);
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapPut("/api/admin/kids/drawings/{id}", async (string id, JsonElement body, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var savedId = await UpsertDrawingInternalAsync(body, db, env.WebRootPath, forceId: id);
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id = savedId, version });
        });

        admin.MapDelete("/api/admin/kids/drawings/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_study_item WHERE id = @Id", new { Id = id });
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, id, version });
        });

        admin.MapGet("/api/admin/kids/drawings/submissions", async (IDbConnection db) =>
        {
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT sub.*, s.title_en AS sketch_title, s.emoji AS sketch_emoji
                FROM kids_drawing_submission sub
                LEFT JOIN kids_study_item s ON s.id = sub.sketch_item_id
                ORDER BY sub.created_at DESC LIMIT 100");
            return Results.Ok(new { success = true, submissions = rows });
        });

        // Kids Mobile / Voice Runtime: Submit completed drawing (Guided or Blank Canvas) -> Save Gallery + Award Stars
        app.MapPost("/api/kids/drawing/submit", async (SubmitDrawingDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            string id = $"draw_sub_{Guid.NewGuid().ToString("N")[..10]}";
            string snapshotUrl = dto.SnapshotUrl ?? "";

            if (!string.IsNullOrWhiteSpace(dto.SnapshotBase64))
            {
                try
                {
                    var b64 = dto.SnapshotBase64.Contains(",") ? dto.SnapshotBase64.Split(',')[1] : dto.SnapshotBase64;
                    var bytes = Convert.FromBase64String(b64);
                    var galleryDir = Path.Combine(env.WebRootPath ?? Directory.GetCurrentDirectory(), "kids-media", "gallery");
                    Directory.CreateDirectory(galleryDir);
                    var fileName = $"{id}.png";
                    await File.WriteAllBytesAsync(Path.Combine(galleryDir, fileName), bytes);
                    snapshotUrl = $"/kids-media/gallery/{fileName}";
                }
                catch { /* non-fatal if invalid image base64 */ }
            }

            int stars = Math.Clamp(dto.StarsEarned > 0 ? dto.StarsEarned : 3, 1, 10);
            await db.ExecuteAsync(@"
                INSERT INTO kids_drawing_submission
                    (id, user_id, call_id, sketch_item_id, mode, steps_completed, total_steps, stars_earned, snapshot_url, ai_feedback)
                VALUES
                    (@Id, @Uid, @Cid, NULLIF(@SkId, ''), @Mode, @Done, @Total, @Stars, @Url, @Fb)",
                new
                {
                    Id = id, Uid = dto.UserId ?? "", Cid = dto.CallId ?? "",
                    SkId = dto.SketchItemId ?? "", Mode = dto.Mode ?? "tap_fill",
                    Done = dto.StepsCompleted, Total = dto.TotalSteps, Stars = stars,
                    Url = snapshotUrl, Fb = dto.AiFeedback ?? "Wah Artist Champ! Bahut sundar drawing aur colors! ⭐⭐"
                });

            // Award stars cleanly to kids_learning_progress when userId is a valid UUID
            var userGuid = await KidsChatAndMysteryEndpoints.ResolveKidsUserGuidAsync(db, dto.UserId);
            if (userGuid != Guid.Empty)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO kids_learning_progress (user_id, total_stars, updated_at)
                    VALUES (@Uid, @Stars, now())
                    ON CONFLICT (user_id) DO UPDATE SET
                        total_stars = COALESCE(kids_learning_progress.total_stars, 0) + @Stars,
                        updated_at = now()",
                    new { Uid = userGuid, Stars = stars });
            }

            Guid? msgId = null;
            if (userGuid != Guid.Empty)
            {
                await AiCalls.AiCallsSchemaAndHelpers.EnsureTablesAsync(db);
                Guid? callGuid = Guid.TryParse(dto.CallId, out var cg) && cg != Guid.Empty ? cg : null;
                var src = string.IsNullOrWhiteSpace(dto.Source) ? (callGuid.HasValue ? "voice" : "chat") : dto.Source.Trim().ToLowerInvariant();
                var sketchTitle = !string.IsNullOrWhiteSpace(dto.SketchTitle)
                    ? dto.SketchTitle.Trim()
                    : (string.IsNullOrWhiteSpace(dto.SketchItemId) ? "Freehand Drawing" : dto.SketchItemId.Trim());

                if (string.IsNullOrWhiteSpace(dto.SketchTitle) && !string.IsNullOrWhiteSpace(dto.SketchItemId))
                {
                    var dbTitle = await db.ExecuteScalarAsync<string?>(
                        "SELECT COALESCE(NULLIF(title_en, ''), title_hi) FROM kids_study_item WHERE id = @Id",
                        new { Id = dto.SketchItemId.Trim() });
                    if (!string.IsNullOrWhiteSpace(dbTitle)) sketchTitle = dbTitle;
                }

                var payloadObj = new
                {
                    submission_id = id,
                    sketch_item_id = dto.SketchItemId ?? "",
                    sketch_title = sketchTitle,
                    mode = dto.Mode ?? "tap_fill",
                    steps_completed = dto.StepsCompleted,
                    total_steps = dto.TotalSteps,
                    stars_earned = stars,
                    snapshot_url = snapshotUrl,
                    ai_feedback = dto.AiFeedback ?? "Wah Artist Champ! Bahut sundar drawing aur colors! ⭐⭐"
                };
                var payloadJson = JsonSerializer.Serialize(payloadObj);

                msgId = await db.ExecuteScalarAsync<Guid>(@"
                    INSERT INTO ai_call_message (
                        call_session_id, user_id, persona_id, role, content,
                        source, msg_type, payload_json, stars_delta,
                        agent_task, tool_name, tool_reason, response_payload, created_at)
                    VALUES (
                        @CallGuid, @UserGuid, 'persona_role_kids_learning', 'user', @Content,
                        @Source, 'drawing_submission', @PayloadJson::jsonb, @Stars,
                        'drawing_submission', 'drawing_studio', 'Child submitted completed drawing artwork', @PayloadJson, NOW())
                    RETURNING id",
                    new
                    {
                        CallGuid = callGuid,
                        UserGuid = userGuid,
                        Content = $"🎨 Drawing Completed: {sketchTitle} (+{stars} ⭐)",
                        Source = src,
                        PayloadJson = payloadJson,
                        Stars = stars
                    });
            }

            return Results.Ok(new { success = true, id, snapshot_url = snapshotUrl, stars_earned = stars, message_id = msgId?.ToString() });
        });

        app.MapGet("/api/kids/drawing/gallery", async (string? user_id, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var items = await db.QueryAsync<dynamic>(@"
                SELECT sub.*, s.title_en AS sketch_title, s.title_hi AS sketch_title_hi, s.emoji AS sketch_emoji
                FROM kids_drawing_submission sub
                LEFT JOIN kids_study_item s ON s.id = sub.sketch_item_id
                WHERE (@Uid IS NULL OR @Uid = '' OR sub.user_id = @Uid)
                ORDER BY sub.created_at DESC LIMIT 60",
                new { Uid = user_id });
            return Results.Ok(new { success = true, gallery = items });
        });
    }

    private static async Task<string> UpsertDrawingInternalAsync(JsonElement body, IDbConnection db, string? webRootPath, string? forceId = null)
    {
        string id = !string.IsNullOrWhiteSpace(forceId) ? forceId : KidsStudyEndpoints.Str(body, "id");
        if (string.IsNullOrWhiteSpace(id)) id = $"draw_{Guid.NewGuid().ToString("N")[..8]}";

        await KidsStudyEndpoints.SaveHeaderAndMetaAsync(db, id, "drawing_sketch", "kids_drawing_detail", body);

        string customSvg = KidsStudyEndpoints.Str(body, "svg_markup");
        string svgUrl = KidsStudyEndpoints.Str(body, "svg_url", $"/kids-media/sketches/{id}.svg");
        string mode = KidsStudyEndpoints.Str(body, "default_mode", "auto_rotate");

        var regionSpecs = new List<KidsDrawingSeeder.RegionSpec>();
        if (body.TryGetProperty("regions", out var regArr) && regArr.ValueKind == JsonValueKind.Array)
        {
            foreach (var r in regArr.EnumerateArray())
            {
                var shape = KidsStudyEndpoints.Str(r, "shape_type", "rect");
                var geomStr = KidsStudyEndpoints.RawJson(r, "geometry_json", "{}");
                object geomObj;
                try { geomObj = JsonSerializer.Deserialize<object>(geomStr) ?? new { }; }
                catch { geomObj = new { }; }
                regionSpecs.Add(new KidsDrawingSeeder.RegionSpec(
                    RegionId: KidsStudyEndpoints.Str(r, "region_id", $"part_{regionSpecs.Count + 1}"),
                    LabelEn: KidsStudyEndpoints.Str(r, "label_en", "Part"),
                    LabelHi: KidsStudyEndpoints.Str(r, "label_hi"),
                    ShapeType: shape,
                    Geometry: geomObj,
                    TargetColor: KidsStudyEndpoints.Str(r, "target_color", "#EF4444"),
                    ColorName: KidsStudyEndpoints.Str(r, "color_name", "Red"),
                    AiPrompt: KidsStudyEndpoints.Str(r, "ai_prompt", "Is part mein rang bharo!")
                ));
            }
        }

        if (string.IsNullOrWhiteSpace(customSvg) && regionSpecs.Count > 0)
            customSvg = KidsDrawingSeeder.BuildSvgMarkup(regionSpecs, KidsStudyEndpoints.Str(body, "title_en", id));

        if (!string.IsNullOrWhiteSpace(customSvg))
        {
            var sketchesDir = Path.Combine(webRootPath ?? Directory.GetCurrentDirectory(), "kids-media", "sketches");
            Directory.CreateDirectory(sketchesDir);
            await File.WriteAllTextAsync(Path.Combine(sketchesDir, $"{id}.svg"), customSvg);
            svgUrl = $"/kids-media/sketches/{id}.svg";
        }

        await db.ExecuteAsync(@"
            INSERT INTO kids_drawing_detail (item_id, svg_url, svg_markup, view_box, default_mode, allowed_modes_json)
            VALUES (@Id, @Url, @Markup, @Vb, @Mode, @Allowed::jsonb)
            ON CONFLICT (item_id) DO UPDATE SET
                svg_url = EXCLUDED.svg_url, svg_markup = EXCLUDED.svg_markup,
                view_box = EXCLUDED.view_box, default_mode = EXCLUDED.default_mode,
                allowed_modes_json = EXCLUDED.allowed_modes_json",
            new
            {
                Id = id, Url = svgUrl, Markup = customSvg, Vb = KidsStudyEndpoints.Str(body, "view_box", "0 0 300 300"),
                Mode = mode, Allowed = KidsStudyEndpoints.RawJson(body, "allowed_modes_json", "[\"tap_fill\",\"brush_trace\",\"step_by_step_mixed\",\"blank_free_draw\"]")
            });

        if (body.TryGetProperty("regions", out var regArr2) && regArr2.ValueKind == JsonValueKind.Array)
        {
            await db.ExecuteAsync("DELETE FROM kids_drawing_region WHERE sketch_item_id = @Id", new { Id = id });
            int step = 1;
            foreach (var r in regArr2.EnumerateArray())
            {
                string regId = KidsStudyEndpoints.Str(r, "region_id", $"part_{step}");
                await db.ExecuteAsync(@"
                    INSERT INTO kids_drawing_region
                        (id, sketch_item_id, region_id, label_en, label_hi, shape_type, geometry_json, target_color, color_name, ai_prompt, step_order, reward_stars)
                    VALUES
                        (@Id, @SkId, @RegId, @En, @Hi, @Shape, @Geom::jsonb, @Color, @CName, @Prompt, @Step, @Stars)",
                    new
                    {
                        Id = $"{id}_{regId}", SkId = id, RegId = regId,
                        En = KidsStudyEndpoints.Str(r, "label_en", "Part"), Hi = KidsStudyEndpoints.Str(r, "label_hi"),
                        Shape = KidsStudyEndpoints.Str(r, "shape_type", "rect"),
                        Geom = KidsStudyEndpoints.RawJson(r, "geometry_json", "{}"),
                        Color = KidsStudyEndpoints.Str(r, "target_color", "#EF4444"),
                        CName = KidsStudyEndpoints.Str(r, "color_name", "Red"),
                        Prompt = KidsStudyEndpoints.Str(r, "ai_prompt"),
                        Step = KidsStudyEndpoints.Int(r, "step_order", step++),
                        Stars = KidsStudyEndpoints.Int(r, "reward_stars", 1)
                    });
            }
        }
        return id;
    }
}

public record SubmitDrawingDto(
    string? UserId = null,
    string? CallId = null,
    string? SketchItemId = null,
    string? Mode = "tap_fill",
    int StepsCompleted = 1,
    int TotalSteps = 1,
    int StarsEarned = 3,
    string? SnapshotBase64 = null,
    string? SnapshotUrl = null,
    string? AiFeedback = null,
    string? Source = null,
    string? SketchTitle = null
);

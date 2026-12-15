using System.Data;
using System.Text;
using System.Text.Json;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Generates & seeds 100 structured Drawing Sketches (kids_drawing_detail) + multi-part regions (kids_drawing_region)
/// + Keyword Routes + SVG preview files under wwwroot/kids-media/sketches/.
/// Categories: Animals (25), Vehicles (20), Houses & Objects (20), Nature & Food (20), Space & Heroes (15) = 100 Sketches.
/// </summary>
internal static class KidsDrawingSeeder
{
    internal record RegionSpec(
        string RegionId,
        string LabelEn,
        string LabelHi,
        string ShapeType, // "rect" | "polygon" | "circle" | "ellipse"
        object Geometry,  // { x, y, w, h } | { points: [[x,y],...] } | { cx, cy, r } | { cx, cy, rx, ry }
        string TargetColor,
        string ColorName,
        string AiPrompt
    );

    private record SketchTemplate(
        string Id,
        string GroupKey,
        string GroupName,
        string CategoryId,
        string TitleEn,
        string TitleHi,
        string Emoji,
        string Difficulty,
        string DefaultMode,
        string Archetype, // house | car | tiger | flower | rocket | animal_face | boat | fruit | castle | robot
        string PrimaryColor,
        string SecondaryColor,
        string AccentColor,
        string[] Keywords
    );

    internal static async Task Ensure100SketchesSeededAsync(IDbConnection db, string webRootPath = "")
    {
        var sketchesDir = string.IsNullOrWhiteSpace(webRootPath)
            ? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot", "kids-media", "sketches")
            : Path.Combine(webRootPath, "kids-media", "sketches");
        Directory.CreateDirectory(sketchesDir);

        var existingCount = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_drawing_detail");
        bool needsGeometryUpgrade = existingCount >= 100 &&
            await db.ExecuteScalarAsync<bool>("SELECT EXISTS(SELECT 1 FROM kids_drawing_region WHERE sketch_item_id = 'draw_cake' AND region_id = 'roof')");

        if (existingCount >= 100 && !needsGeometryUpgrade)
        {
            if (!File.Exists(Path.Combine(sketchesDir, "draw_house.svg")))
            {
                var rows = await db.QueryAsync<(string item_id, string svg_markup)>("SELECT item_id, svg_markup FROM kids_drawing_detail WHERE COALESCE(svg_markup, '') <> ''");
                foreach (var r in rows)
                {
                    var p = Path.Combine(sketchesDir, $"{r.item_id}.svg");
                    if (!File.Exists(p)) await File.WriteAllTextAsync(p, r.svg_markup, Encoding.UTF8);
                }
            }
            return;
        }

        var catalog = Build100SketchCatalog();
        int order = 1;

        foreach (var sk in catalog)
        {
            var regions = BuildRegionsForArchetype(sk);
            var svgMarkup = BuildSvgMarkup(regions, sk.TitleEn, sk.Id);
            var svgPath = Path.Combine(sketchesDir, $"{sk.Id}.svg");
            await File.WriteAllTextAsync(svgPath, svgMarkup, Encoding.UTF8);

            await KidsSeedDataMigration.UpsertStudyHeaderAsync(
                db,
                id: sk.Id,
                itemType: "drawing_sketch",
                detailTable: "kids_drawing_detail",
                subjectId: "subj_art",
                categoryId: sk.CategoryId,
                ageGroupId: sk.Difficulty == "easy" ? "age_3_5" : (sk.Difficulty == "medium" ? "age_5_8" : "age_8_12"),
                ageMin: 3,
                ageMax: 12,
                difficulty: sk.Difficulty,
                languageCode: "hinglish",
                groupKey: sk.GroupKey,
                groupName: sk.GroupName,
                titleEn: sk.TitleEn,
                titleHi: sk.TitleHi,
                emoji: sk.Emoji,
                rewardStars: 4,
                sortOrder: order++,
                courseId: "course_junior_artist_100");

            await db.ExecuteAsync(@"
                INSERT INTO kids_drawing_detail (item_id, svg_url, svg_markup, view_box, default_mode)
                VALUES (@Id, @SvgUrl, @Markup, '0 0 300 300', @Mode)
                ON CONFLICT (item_id) DO UPDATE SET
                    svg_url = EXCLUDED.svg_url,
                    svg_markup = EXCLUDED.svg_markup;",
                new
                {
                    Id = sk.Id,
                    SvgUrl = $"/kids-media/sketches/{sk.Id}.svg",
                    Markup = svgMarkup,
                    Mode = sk.DefaultMode
                });

            if (needsGeometryUpgrade)
            {
                await db.ExecuteAsync("DELETE FROM kids_drawing_region WHERE sketch_item_id = @Id", new { Id = sk.Id });
            }

            int step = 1;
            foreach (var reg in regions)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO kids_drawing_region
                        (id, sketch_item_id, region_id, label_en, label_hi, shape_type, geometry_json, target_color, color_name, ai_prompt, step_order, reward_stars)
                    VALUES
                        (@Id, @SkId, @RegId, @En, @Hi, @Shape, @Geom::jsonb, @Color, @ColorName, @Prompt, @Step, 1)
                    ON CONFLICT (sketch_item_id, region_id) DO UPDATE SET
                        label_en = EXCLUDED.label_en,
                        label_hi = EXCLUDED.label_hi,
                        shape_type = EXCLUDED.shape_type,
                        geometry_json = EXCLUDED.geometry_json,
                        target_color = EXCLUDED.target_color,
                        color_name = EXCLUDED.color_name,
                        ai_prompt = EXCLUDED.ai_prompt,
                        step_order = EXCLUDED.step_order;",
                    new
                    {
                        Id = $"{sk.Id}_{reg.RegionId}",
                        SkId = sk.Id,
                        RegId = reg.RegionId,
                        En = reg.LabelEn,
                        Hi = reg.LabelHi,
                        Shape = reg.ShapeType,
                        Geom = JsonSerializer.Serialize(reg.Geometry),
                        Color = reg.TargetColor,
                        ColorName = reg.ColorName,
                        Prompt = reg.AiPrompt,
                        Step = step++
                    });
            }

            await KidsSeedDataMigration.AddKeywordsAsync(
                db, sk.Id, "drawing_sketch", "kids_drawing_detail", "draw", sk.Keywords, priority: 15);
        }
        if (needsGeometryUpgrade)
        {
            await db.ExecuteAsync("UPDATE kids_study_item SET updated_at = now() WHERE item_type = 'drawing_sketch';");
        }
    }

    internal static string BuildSvgMarkup(IEnumerable<RegionSpec> regions, string title = "Sketch", string sketchId = "")
    {
        var sb = new StringBuilder();
        sb.AppendLine(@"<svg xmlns=""http://www.w3.org/2000/svg"" viewBox=""0 0 300 300"" width=""300"" height=""300"">");
        sb.AppendLine(@"  <rect x=""4"" y=""4"" width=""292"" height=""292"" rx=""24"" fill=""#f8fafc"" stroke=""#e2e8f0"" stroke-width=""2""/>");
        foreach (var r in regions)
        {
            var gJson = JsonSerializer.Serialize(r.Geometry);
            using var doc = JsonDocument.Parse(gJson);
            var g = doc.RootElement;
            string softFill = string.IsNullOrWhiteSpace(r.TargetColor) ? "#f1f5f9" : $"{r.TargetColor}26";
            string common = $@"id=""{r.RegionId}"" data-label=""{r.LabelEn}"" data-color=""{r.TargetColor}"" fill=""{softFill}"" stroke=""#0f172a"" stroke-width=""3.5"" stroke-linejoin=""round""";
            if (r.ShapeType == "rect")
            {
                sb.AppendLine($@"  <rect {common} x=""{g.GetProperty("x")}"" y=""{g.GetProperty("y")}"" width=""{g.GetProperty("w")}"" height=""{g.GetProperty("h")}"" rx=""8""/>");
            }
            else if (r.ShapeType == "circle")
            {
                sb.AppendLine($@"  <circle {common} cx=""{g.GetProperty("cx")}"" cy=""{g.GetProperty("cy")}"" r=""{g.GetProperty("r")}""/>");
            }
            else if (r.ShapeType == "ellipse")
            {
                sb.AppendLine($@"  <ellipse {common} cx=""{g.GetProperty("cx")}"" cy=""{g.GetProperty("cy")}"" rx=""{g.GetProperty("rx")}"" ry=""{g.GetProperty("ry")}""/>");
            }
            else if (r.ShapeType == "polygon")
            {
                var pts = string.Join(" ", g.GetProperty("points").EnumerateArray().Select(p => $"{p[0]},{p[1]}"));
                sb.AppendLine($@"  <polygon {common} points=""{pts}""/>");
            }
        }
        sb.AppendLine("</svg>");
        return sb.ToString();
    }

    private static List<RegionSpec> BuildRegionsForArchetype(SketchTemplate sk)
    {
        var id = sk.Id;
        // 1. Vehicles & Flying / Floating Machines (each distinct!)
        if (id == "draw_airplane") return new()
        {
            new("fuselage", "Plane Body", "मुख्य बॉडी", "ellipse", new { cx = 150, cy = 150, rx = 105, ry = 26 }, "#38BDF8", "Sky Blue", "Airplane ki lambi Body ko Sky Blue color karo!"),
            new("wing_top", "Top Wing", "ऊपरी पंख", "polygon", new { points = new[] { new[] { 130, 126 }, new[] { 90, 52 }, new[] { 155, 52 }, new[] { 175, 126 } } }, "#EF4444", "Red / लाल", "Airplane ke upar wale Wing ko Red color karo!"),
            new("wing_bottom", "Bottom Wing", "निचला पंख", "polygon", new { points = new[] { new[] { 130, 174 }, new[] { 90, 248 }, new[] { 155, 248 }, new[] { 175, 174 } } }, "#EF4444", "Red / लाल", "Neeche wale Wing ko bhi Red color do!"),
            new("tail", "Tail Fin", "पीछे की पूँछ", "polygon", new { points = new[] { new[] { 230, 134 }, new[] { 270, 82 }, new[] { 275, 150 } } }, "#F59E0B", "Yellow / पीला", "Tail Fin ko Yellow rang se bharo!"),
        };
        if (id == "draw_helicopter") return new()
        {
            new("rotor", "Top Rotor Blade", "ऊपरी पंखा", "rect", new { x = 48, y = 55, w = 204, h = 14 }, "#1E293B", "Dark Gray", "Helicopter ke ghoomne wale Top Blade ko color karo!"),
            new("cabin", "Glass Cabin", "केबिन", "ellipse", new { cx = 128, cy = 145, rx = 68, ry = 48 }, "#EF4444", "Red / लाल", "Helicopter ke main Cabin ko Red color do!"),
            new("cockpit", "Front Window", "शीशा", "ellipse", new { cx = 96, cy = 135, rx = 28, ry = 24 }, "#38BDF8", "Sky Blue", "Aage ke sheeshe ko Sky Blue color karo!"),
            new("tail", "Tail Boom", "पीछे की पूँछ", "polygon", new { points = new[] { new[] { 190, 140 }, new[] { 272, 120 }, new[] { 272, 154 }, new[] { 190, 160 } } }, "#F59E0B", "Yellow / पीला", "Peeche ki Tail ko Yellow rang do!"),
        };
        if (id is "draw_train" or "draw_metro") return new()
        {
            new("chimney", "Smoke Funnel", "चिमनी", "rect", new { x = 72, y = 58, w = 28, h = 48 }, "#1E293B", "Black", "Train ki Chimney ko color karo!"),
            new("boiler", "Engine Body", "इंजन", "rect", new { x = 52, y = 106, w = 118, h = 88 }, "#EF4444", "Red / लाल", "Train ke aage wale Engine ko Red color do!"),
            new("cabin", "Driver Cabin", "ड्राइवर केबिन", "rect", new { x = 170, y = 78, w = 78, h = 116 }, "#3B82F6", "Blue / नीला", "Driver Cabin ko Blue color karo!"),
            new("wheel_1", "Wheel 1", "पहिया 1", "circle", new { cx = 82, cy = 212, r = 24 }, "#F59E0B", "Gold / Yellow", "Teeno Wheels ko bright color karo!"),
            new("wheel_2", "Wheel 2", "पहिया 2", "circle", new { cx = 148, cy = 212, r = 24 }, "#F59E0B", "Gold / Yellow", "Beech wale Wheel ko rang do!"),
            new("wheel_3", "Wheel 3", "पहिया 3", "circle", new { cx = 214, cy = 212, r = 24 }, "#F59E0B", "Gold / Yellow", "Aakhri Wheel ko color karo!"),
        };
        if (id is "draw_bicycle" or "draw_scooter") return new()
        {
            new("wheel_l", "Front Wheel", "आगे का पहिया", "circle", new { cx = 82, cy = 196, r = 46 }, "#1E293B", "Black / Blue", "Front Wheel ko gol-gol color karo!"),
            new("wheel_r", "Back Wheel", "पीछे का पहिया", "circle", new { cx = 218, cy = 196, r = 46 }, "#1E293B", "Black / Blue", "Back Wheel ko bhi rang do!"),
            new("frame", "Cycle Frame", "फ्रेम", "polygon", new { points = new[] { new[] { 82, 196 }, new[] { 126, 112 }, new[] { 196, 112 }, new[] { 218, 196 }, new[] { 142, 196 } } }, "#EF4444", "Red / लाल", "Bech ke triangle Frame ko Red color do!"),
            new("seat", "Seat", "सीट", "ellipse", new { cx = 186, cy = 96, rx = 24, ry = 10 }, "#92400E", "Brown", "Upar wali Seat ko Brown color karo!"),
        };
        if (id == "draw_balloon") return new()
        {
            new("dome_l", "Left Stripe", "बायाँ हिस्सा", "ellipse", new { cx = 114, cy = 108, rx = 44, ry = 76 }, "#EF4444", "Red / लाल", "Balloon ke Left Stripe ko Red color do!"),
            new("dome_r", "Right Stripe", "दायाँ हिस्सा", "ellipse", new { cx = 186, cy = 108, rx = 44, ry = 76 }, "#3B82F6", "Blue / नीला", "Right Stripe ko Blue color karo!"),
            new("dome_c", "Center Stripe", "बीच की पट्टी", "ellipse", new { cx = 150, cy = 108, rx = 30, ry = 78 }, "#F59E0B", "Yellow / पीला", "Beech ki patti ko Yellow color karo!"),
            new("basket", "Basket", "टोकरी", "rect", new { x = 118, y = 216, w = 64, h = 48 }, "#92400E", "Brown / भूरा", "Neeche ki Basket ko Brown color karo!"),
        };
        if (id is "draw_bus" or "draw_van" or "draw_truck" or "draw_firetruck" or "draw_ambulance") return new()
        {
            new("roof", "Top Roof", "छत", "rect", new { x = 44, y = 78, w = 212, h = 28 }, "#F59E0B", "Yellow / Orange", $"{sk.TitleEn} ki Roof ko color karo!"),
            new("body", "Main Coach", "बॉडी", "rect", new { x = 40, y = 106, w = 220, h = 94 }, sk.PrimaryColor, "Bright Color", $"{sk.TitleEn} ki Body mein sundar rang bharo!"),
            new("win_1", "Window 1", "खिड़की 1", "rect", new { x = 58, y = 120, w = 48, h = 38 }, "#38BDF8", "Sky Blue", "Aage wali Window ko Sky Blue karo!"),
            new("win_2", "Window 2", "खिड़की 2", "rect", new { x = 122, y = 120, w = 48, h = 38 }, "#38BDF8", "Sky Blue", "Doosri Window ko bhi Sky Blue karo!"),
            new("wheel_l", "Front Wheel", "आगे का पहिया", "circle", new { cx = 88, cy = 214, r = 28 }, "#111827", "Black", "Front Wheel ko Black color karo!"),
            new("wheel_r", "Back Wheel", "पीछे का पहिया", "circle", new { cx = 210, cy = 214, r = 28 }, "#111827", "Black", "Back Wheel ko bhi Black color karo!"),
        };
        if (id == "draw_tractor") return new()
        {
            new("cab", "Driver Cab", "ड्राइवर केबिन", "rect", new { x = 148, y = 72, w = 88, h = 76 }, "#38BDF8", "Sky Blue", "Tractor ke Cabin ko color karo!"),
            new("hood", "Front Engine", "आगे का इंजन", "rect", new { x = 56, y = 114, w = 96, h = 68 }, "#10B981", "Green / हरा", "Tractor ke Engine ko Green color do!"),
            new("wheel_big", "Big Back Wheel", "बड़ा पहिया", "circle", new { cx = 204, cy = 198, r = 48 }, "#111827", "Black", "Peeche ke bade Wheel ko Black color karo!"),
            new("wheel_small", "Small Front Wheel", "छोटा पहिया", "circle", new { cx = 82, cy = 216, r = 28 }, "#111827", "Black", "Aage ke chhote Wheel ko rang do!"),
        };

        // 2. Animals, Birds & Aquatic (each family distinctly shaped!)
        if (id == "draw_elephant") return new()
        {
            new("ear_l", "Big Left Ear", "बड़ा बायाँ कान", "ellipse", new { cx = 66, cy = 142, rx = 44, ry = 66 }, "#94A3B8", "Gray / स्लेटी", "Haathi ke bade Left Ear ko Gray color karo!"),
            new("ear_r", "Big Right Ear", "बड़ा दायाँ कान", "ellipse", new { cx = 234, cy = 142, rx = 44, ry = 66 }, "#94A3B8", "Gray / स्लेटी", "Haathi ke Right Ear ko Gray color karo!"),
            new("head", "Big Head", "सिर", "circle", new { cx = 150, cy = 128, r = 68 }, "#CBD5E1", "Light Gray", "Haathi ke bade Head mein rang bharo!"),
            new("trunk", "Long Trunk", "लम्बी सूँड़", "polygon", new { points = new[] { new[] { 134, 152 }, new[] { 166, 152 }, new[] { 188, 250 }, new[] { 218, 236 }, new[] { 212, 266 }, new[] { 154, 266 } } }, "#64748B", "Gray / Blue-Gray", "Haathi ki lambi Trunk (सूँड़) ko color karo!"),
        };
        if (id == "draw_lion") return new()
        {
            new("mane", "Fluffy Lion Mane", "शेर के बाल", "polygon", new { points = new[] { new[] { 150, 28 }, new[] { 196, 56 }, new[] { 246, 58 }, new[] { 252, 112 }, new[] { 274, 152 }, new[] { 246, 198 }, new[] { 228, 246 }, new[] { 174, 254 }, new[] { 150, 272 }, new[] { 126, 254 }, new[] { 72, 246 }, new[] { 54, 198 }, new[] { 26, 152 }, new[] { 48, 112 }, new[] { 54, 58 }, new[] { 104, 56 } } }, "#B45309", "Golden Brown", "Sher ki badi golden Mane (बाल) ko Brown-Orange color karo!"),
            new("face", "Lion Face", "चेहरा", "circle", new { cx = 150, cy = 152, r = 68 }, "#F59E0B", "Golden Yellow", "Sher ke Face ko Golden Yellow rang do!"),
            new("snout", "Nose & Muzzle", "नाक", "ellipse", new { cx = 150, cy = 178, rx = 28, ry = 18 }, "#FDE68A", "Cream", "Nose aur Muzzle ko Cream color karo!"),
        };
        if (id == "draw_rabbit") return new()
        {
            new("ear_l", "Tall Left Ear", "लम्बा बायाँ कान", "ellipse", new { cx = 118, cy = 78, rx = 20, ry = 56 }, "#F9A8D4", "Pink / White", "Khargosh ke lambe Left Ear ko color karo!"),
            new("ear_r", "Tall Right Ear", "लम्बा दायाँ कान", "ellipse", new { cx = 182, cy = 78, rx = 20, ry = 56 }, "#F9A8D4", "Pink / White", "Right Ear ko bhi rang do!"),
            new("face", "Fluffy Face", "गोल चेहरा", "circle", new { cx = 150, cy = 178, r = 72 }, "#F8FAFC", "Soft Cream", "Khargosh ke Face ko soft rang se bharo!"),
            new("nose", "Pink Nose", "गुलाबी नाक", "ellipse", new { cx = 150, cy = 186, rx = 18, ry = 12 }, "#EC4899", "Pink", "Chhoti si Nose ko Pink color karo!"),
        };
        if (id == "draw_butterfly") return new()
        {
            new("wing_tl", "Top Left Wing", "ऊपरी बायाँ पंख", "ellipse", new { cx = 92, cy = 106, rx = 56, ry = 46 }, "#EC4899", "Pink / गुलाबी", "Titli ke upar wale Left Wing ko Pink color karo!"),
            new("wing_tr", "Top Right Wing", "ऊपरी दायाँ पंख", "ellipse", new { cx = 208, cy = 106, rx = 56, ry = 46 }, "#8B5CF6", "Purple / बैंगनी", "Top Right Wing ko Purple color do!"),
            new("wing_bl", "Bottom Left Wing", "निचला बायाँ पंख", "ellipse", new { cx = 102, cy = 196, rx = 44, ry = 38 }, "#F59E0B", "Yellow / पीला", "Neeche ke Left Wing ko Yellow color karo!"),
            new("wing_br", "Bottom Right Wing", "निचला दायाँ पंख", "ellipse", new { cx = 198, cy = 196, rx = 44, ry = 38 }, "#38BDF8", "Sky Blue", "Neeche ke Right Wing ko Blue color do!"),
            new("body", "Butterfly Body", "बीच की बॉडी", "ellipse", new { cx = 150, cy = 152, rx = 16, ry = 76 }, "#1E293B", "Dark Brown", "Beech ki patli Body ko rang do!"),
        };
        if (id is "draw_fish" or "draw_whale") return new()
        {
            new("tail", "Tail Fin", "पूँछ", "polygon", new { points = new[] { new[] { 205, 152 }, new[] { 274, 96 }, new[] { 274, 208 } } }, "#F59E0B", "Orange / Yellow", $"{sk.TitleEn} ki Tail Fin ko color karo!"),
            new("fin_top", "Top Fin", "ऊपरी पंख", "polygon", new { points = new[] { new[] { 108, 102 }, new[] { 150, 54 }, new[] { 174, 102 } } }, "#EF4444", "Coral Red", "Upar wali Fin ko Red color do!"),
            new("body", "Body", "शरीर", "ellipse", new { cx = 128, cy = 152, rx = 90, ry = 54 }, id == "draw_whale" ? "#3B82F6" : "#FB923C", id == "draw_whale" ? "Ocean Blue" : "Golden Orange", $"{sk.TitleEn} ki main Body mein sundar rang bharo!"),
        };
        if (id == "draw_turtle") return new()
        {
            new("shell", "Turtle Shell", "कछुए का कवच", "ellipse", new { cx = 148, cy = 152, rx = 86, ry = 62 }, "#10B981", "Green / हरा", "Kachhue ke bade Shell ko Green color karo!"),
            new("head", "Head", "सिर", "circle", new { cx = 248, cy = 142, r = 28 }, "#84CC16", "Light Green", "Kachhue ke Head ko color karo!"),
            new("leg_f", "Front Flipper", "आगे का पैर", "ellipse", new { cx = 196, cy = 220, rx = 24, ry = 18 }, "#84CC16", "Light Green", "Aage ke pair ko rang do!"),
            new("leg_b", "Back Flipper", "पीछे का पैर", "ellipse", new { cx = 98, cy = 220, rx = 24, ry = 18 }, "#84CC16", "Light Green", "Peeche ke pair ko bhi rang do!"),
        };
        if (id is "draw_peacock" or "draw_duck" or "draw_parrot" or "draw_owl" or "draw_penguin") return new()
        {
            new("plume", "Feathers / Crest", "पंख व कलगी", "polygon", new { points = new[] { new[] { 46, 156 }, new[] { 78, 62 }, new[] { 150, 38 }, new[] { 222, 62 }, new[] { 254, 156 } } }, id == "draw_parrot" ? "#10B981" : "#0EA5E9", "Vibrant Color", $"{sk.TitleEn} ke sundar Pankh color karo!"),
            new("body", "Bird Body", "चिड़िया का शरीर", "ellipse", new { cx = 150, cy = 184, rx = 56, ry = 66 }, id == "draw_duck" ? "#FBBF24" : "#2563EB", "Bright Color", $"{sk.TitleEn} ki Body mein rang bharo!"),
            new("head", "Head", "सिर", "circle", new { cx = 150, cy = 104, r = 38 }, id == "draw_duck" ? "#FDE047" : "#3B82F6", "Head Color", "Head ko rang do!"),
            new("beak", "Beak", "चोंच", "polygon", new { points = new[] { new[] { 138, 108 }, new[] { 162, 108 }, new[] { 150, 134 } } }, "#F97316", "Orange", "Chhote se Beak (चोंच) ko Orange karo!"),
        };
        if (id == "draw_bee") return new()
        {
            new("wing_l", "Left Wing", "बायाँ पंख", "ellipse", new { cx = 112, cy = 86, rx = 42, ry = 28 }, "#BAE6FD", "Sky Blue", "Madhumakkhi ke Left Wing ko color karo!"),
            new("wing_r", "Right Wing", "दायाँ पंख", "ellipse", new { cx = 188, cy = 86, rx = 42, ry = 28 }, "#BAE6FD", "Sky Blue", "Right Wing ko bhi Sky Blue karo!"),
            new("body", "Honey Stripe Body", "पीला शरीर", "ellipse", new { cx = 150, cy = 166, rx = 74, ry = 48 }, "#FACC15", "Yellow / पीला", "Body ko bright Yellow color do!"),
            new("stripe", "Dark Stripe", "काली पट्टी", "rect", new { x = 136, y = 122, w = 28, h = 88 }, "#1E293B", "Black", "Beech ki Stripe ko Black color karo!"),
        };
        if (id == "draw_panda") return new()
        {
            new("ear_l", "Black Left Ear", "काला कान", "circle", new { cx = 78, cy = 78, r = 30 }, "#111827", "Black", "Panda ke Left Ear ko Black color karo!"),
            new("ear_r", "Black Right Ear", "काला कान", "circle", new { cx = 222, cy = 78, r = 30 }, "#111827", "Black", "Panda ke Right Ear ko Black color karo!"),
            new("face", "White Face", "सफ़ेद चेहरा", "circle", new { cx = 150, cy = 158, r = 82 }, "#F8FAFC", "Soft White", "Panda ke Face ko soft rang se bharo!"),
            new("eye_l", "Left Eye Patch", "आँख का घेरा", "ellipse", new { cx = 116, cy = 144, rx = 20, ry = 24 }, "#111827", "Black", "Left Eye Patch ko Black karo!"),
            new("eye_r", "Right Eye Patch", "आँख का घेरा", "ellipse", new { cx = 184, cy = 144, rx = 20, ry = 24 }, "#111827", "Black", "Right Eye Patch ko Black karo!"),
        };

        // 3. Houses, Castles & Everyday Objects (distinct objects — no cake shaped like a house!)
        if (id == "draw_castle") return new()
        {
            new("tower_l", "Left Tower", "बायाँ मीनार", "rect", new { x = 44, y = 96, w = 52, h = 156 }, "#CBD5E1", "Stone Gray", "Castle ke Left Tower ko color karo!"),
            new("tower_r", "Right Tower", "दायाँ मीनार", "rect", new { x = 204, y = 96, w = 52, h = 156 }, "#CBD5E1", "Stone Gray", "Right Tower ko color karo!"),
            new("roof_l", "Left Spire", "बायाँ गुंबद", "polygon", new { points = new[] { new[] { 38, 96 }, new[] { 70, 38 }, new[] { 102, 96 } } }, "#EC4899", "Pink", "Spire top ko Pink color do!"),
            new("roof_r", "Right Spire", "दायाँ गुंबद", "polygon", new { points = new[] { new[] { 198, 96 }, new[] { 230, 38 }, new[] { 262, 96 } } }, "#EC4899", "Pink", "Doosri Spire ko bhi Pink karo!"),
            new("keep", "Main Castle Hall", "मुख्य महल", "rect", new { x = 96, y = 128, w = 108, h = 124 }, "#FDE68A", "Royal Gold", "Beech ke Castle Hall ko Gold rang do!"),
            new("gate", "Castle Gate", "बड़ा दरवाज़ा", "rect", new { x = 128, y = 184, w = 44, h = 68 }, "#92400E", "Brown", "Main Gate ko Brown color karo!"),
        };
        if (id is "draw_cake" or "draw_cupcake") return new()
        {
            new("candle", "Birthday Candle", "मोमबत्ती", "rect", new { x = 140, y = 48, w = 20, h = 44 }, "#F59E0B", "Yellow / Gold", "Upar ki Candle ko bright color karo!"),
            new("top_tier", "Top Cake Tier", "ऊपरी केक", "rect", new { x = 94, y = 92, w = 112, h = 66 }, "#F472B6", "Strawberry Pink", "Cake ki Top layer ko Pink color do!"),
            new("bottom_tier", "Bottom Cake Tier", "निचला केक", "rect", new { x = 58, y = 158, w = 184, h = 88 }, "#A78BFA", "Vanilla / Purple", "Neeche wali badi Cake layer ko color karo!"),
        };
        if (id == "draw_icecream") return new()
        {
            new("scoop_top", "Top Scoop", "ऊपरी स्कूप", "circle", new { cx = 150, cy = 84, r = 46 }, "#F472B6", "Strawberry Pink", "Ice cream ke Top Scoop ko Pink color do!"),
            new("scoop_mid", "Bottom Scoop", "निचला स्कूप", "circle", new { cx = 150, cy = 126, r = 52 }, "#FDE047", "Mango Yellow", "Doosre Scoop ko Mango Yellow color karo!"),
            new("cone", "Waffle Cone", "कोन", "polygon", new { points = new[] { new[] { 102, 152 }, new[] { 198, 152 }, new[] { 150, 272 } } }, "#D97706", "Golden Brown", "Neeche ke Cone ko Golden Brown color karo!"),
        };
        if (id == "draw_umbrella") return new()
        {
            new("canopy", "Umbrella Dome", "छाते की छतरी", "polygon", new { points = new[] { new[] { 38, 154 }, new[] { 70, 76 }, new[] { 150, 44 }, new[] { 230, 76 }, new[] { 262, 154 } } }, "#EC4899", "Rainbow Pink", "Chhate ki badi Canopy ko rang do!"),
            new("handle", "Umbrella Stick", "डंडी", "rect", new { x = 142, y = 154, w = 16, h = 104 }, "#92400E", "Brown", "Chhate ki Handle stick ko Brown color karo!"),
        };
        if (id == "draw_kite") return new()
        {
            new("top_l", "Top Left Diamond", "ऊपरी बायाँ", "polygon", new { points = new[] { new[] { 150, 32 }, new[] { 66, 128 }, new[] { 150, 128 } } }, "#EF4444", "Red / लाल", "Patang ke Top Left hisse ko Red karo!"),
            new("top_r", "Top Right Diamond", "ऊपरी दायाँ", "polygon", new { points = new[] { new[] { 150, 32 }, new[] { 234, 128 }, new[] { 150, 128 } } }, "#3B82F6", "Blue / नीला", "Top Right hisse ko Blue color do!"),
            new("bot_l", "Bottom Left", "निचला बायाँ", "polygon", new { points = new[] { new[] { 66, 128 }, new[] { 150, 224 }, new[] { 150, 128 } } }, "#F59E0B", "Yellow / पीला", "Neeche Left hisse ko Yellow karo!"),
            new("bot_r", "Bottom Right", "निचला दायाँ", "polygon", new { points = new[] { new[] { 234, 128 }, new[] { 150, 224 }, new[] { 150, 128 } } }, "#10B981", "Green / हरा", "Neeche Right hisse ko Green color do!"),
            new("tail", "Kite Tail", "पूँछ", "polygon", new { points = new[] { new[] { 150, 224 }, new[] { 122, 272 }, new[] { 178, 272 } } }, "#EC4899", "Pink", "Patang ki Tail ko Pink color karo!"),
        };
        if (id == "draw_crown") return new()
        {
            new("crown_body", "Royal Gold Crown", "सोने का मुकुट", "polygon", new { points = new[] { new[] { 46, 220 }, new[] { 38, 86 }, new[] { 100, 142 }, new[] { 150, 60 }, new[] { 200, 142 }, new[] { 262, 86 }, new[] { 254, 220 } } }, "#F59E0B", "Royal Gold", "Mukut ko chamakdar Gold color karo!"),
            new("gem_c", "Center Ruby", "बीच का हीरा", "circle", new { cx = 150, cy = 166, r = 18 }, "#EF4444", "Ruby Red", "Beech ke heere ko Red color karo!"),
            new("gem_l", "Left Sapphire", "बायाँ रत्न", "circle", new { cx = 92, cy = 176, r = 13 }, "#38BDF8", "Sky Blue", "Left stone ko Blue rang do!"),
            new("gem_r", "Right Emerald", "दायाँ रत्न", "circle", new { cx = 208, cy = 176, r = 13 }, "#10B981", "Emerald Green", "Right stone ko Green color karo!"),
        };
        if (id == "draw_trophy") return new()
        {
            new("cup", "Gold Trophy Cup", "ट्रॉफी कप", "polygon", new { points = new[] { new[] { 78, 56 }, new[] { 222, 56 }, new[] { 196, 166 }, new[] { 104, 166 } } }, "#FBBF24", "Gold / सुनहरा", "Trophy Cup ko Gold color do!"),
            new("stem", "Stem", "डंडी", "rect", new { x = 136, y = 166, w = 28, h = 44 }, "#F59E0B", "Gold", "Beech ke Stem ko color karo!"),
            new("base", "Base Stand", "नीचे का स्टैंड", "rect", new { x = 92, y = 210, w = 116, h = 42 }, "#92400E", "Wood Brown", "Trophy ke Base ko Brown color karo!"),
        };
        if (id == "draw_snowman") return new()
        {
            new("hat", "Top Hat", "टोपी", "rect", new { x = 110, y = 26, w = 80, h = 38 }, "#1E293B", "Black / काला", "Snowman ki Hat ko color karo!"),
            new("head", "Snowman Head", "सिर", "circle", new { cx = 150, cy = 94, r = 36 }, "#E0F2FE", "Snow White-Blue", "Head ko soft Snow Blue rang do!"),
            new("belly", "Big Snow Body", "बड़ा गोल पेट", "circle", new { cx = 150, cy = 192, r = 64 }, "#E0F2FE", "Snow White-Blue", "Bade gole ko rang do!"),
            new("scarf", "Warm Scarf", "मफ़लर", "rect", new { x = 112, y = 122, w = 76, h = 18 }, "#EF4444", "Red / लाल", "Garm Scarf ko Red color karo!"),
        };
        if (id == "draw_clock") return new()
        {
            new("frame", "Clock Outer Ring", "घड़ी का फ्रेम", "circle", new { cx = 150, cy = 152, r = 98 }, "#3B82F6", "Blue", "Ghadi ke outer Ring ko Blue color karo!"),
            new("dial", "Clock Face", "घड़ी का डायल", "circle", new { cx = 150, cy = 152, r = 76 }, "#FEF3C7", "Cream", "Andar ke Dial ko Cream color karo!"),
            new("hand_h", "Hour Hand", "घंटे की सुई", "rect", new { x = 144, y = 102, w = 12, h = 56 }, "#EF4444", "Red", "Ghante ki sui ko Red karo!"),
            new("hand_m", "Minute Hand", "मिनट की सुई", "rect", new { x = 148, y = 146, w = 54, h = 10 }, "#10B981", "Green", "Minute ki sui ko Green color karo!"),
        };
        if (id == "draw_gift") return new()
        {
            new("box", "Gift Box", "गिफ्ट बॉक्स", "rect", new { x = 68, y = 102, w = 164, h = 152 }, "#3B82F6", "Blue", "Gift Box ko bright Blue color karo!"),
            new("ribbon_v", "Vertical Ribbon", "रिबन पट्टी", "rect", new { x = 132, y = 102, w = 36, h = 152 }, "#EF4444", "Red", "Ribbon ko Red color karo!"),
            new("ribbon_h", "Horizontal Ribbon", "आड़ी पट्टी", "rect", new { x = 68, y = 162, w = 164, h = 32 }, "#EF4444", "Red", "Aadi Ribbon ko bhi Red color do!"),
            new("bow", "Top Bow", "ऊपर की गाँठ", "ellipse", new { cx = 150, cy = 84, rx = 46, ry = 20 }, "#F59E0B", "Gold Yellow", "Upar ke Bow ko Yellow color karo!"),
        };
        if (id is "draw_teddy" or "draw_bear" or "draw_koala") return new()
        {
            new("ear_l", "Left Ear", "बायाँ कान", "circle", new { cx = 86, cy = 76, r = 26 }, sk.PrimaryColor, "Brown", $"{sk.TitleEn} ke Left Ear ko color karo!"),
            new("ear_r", "Right Ear", "दायाँ कान", "circle", new { cx = 214, cy = 76, r = 26 }, sk.PrimaryColor, "Brown", "Right Ear ko bhi rang do!"),
            new("head", "Head", "सिर", "circle", new { cx = 150, cy = 114, r = 56 }, sk.SecondaryColor, "Warm Brown", "Head ko color karo!"),
            new("belly", "Big Belly", "गोल पेट", "ellipse", new { cx = 150, cy = 216, rx = 68, ry = 56 }, sk.AccentColor, "Soft Tan", "Gol Belly mein rang bharo!"),
        };
        if (id is "draw_tent") return new()
        {
            new("tent", "Camping Tent", "टेंट", "polygon", new { points = new[] { new[] { 40, 246 }, new[] { 150, 56 }, new[] { 260, 246 } } }, "#F97316", "Orange", "Camping Tent ko bright Orange color karo!"),
            new("flap", "Tent Door", "टेंट का दरवाज़ा", "polygon", new { points = new[] { new[] { 112, 246 }, new[] { 150, 134 }, new[] { 188, 246 } } }, "#1E293B", "Dark Blue", "Andar ke Door ko Dark Blue color do!"),
        };
        if (id is "draw_lamp" or "draw_bag") return new()
        {
            new("top", id == "draw_lamp" ? "Lamp Shade" : "Top Flap", "ऊपरी हिस्सा", "polygon", new { points = new[] { new[] { 86, 62 }, new[] { 214, 62 }, new[] { 238, 152 }, new[] { 62, 152 } } }, "#FBBF24", "Yellow / Bright", "Upar ke hisse ko bright color karo!"),
            new("stand", id == "draw_lamp" ? "Lamp Stand" : "Main Bag", "निचला हिस्सा", "rect", new { x = id == "draw_lamp" ? 136 : 76, y = 152, w = id == "draw_lamp" ? 28 : 148, h = 92 }, "#3B82F6", "Blue", "Neeche ke main hisse ko Blue color karo!"),
        };
        if (id == "draw_blank_studio") return new()
        {
            new("canvas", "Free Draw Art Canvas", "खाली कैनवास", "rect", new { x = 36, y = 36, w = 228, h = 228 }, "#F8FAFC", "Free Choice", "Apni pasand ki koi bhi drawing khud banao!"),
        };

        // 4. Nature, Trees, Fruits & Sky
        if (id is "draw_mango_tree" or "draw_palm" or "draw_pine") return new()
        {
            new("trunk", "Tree Trunk", "पेड़ का तना", "rect", new { x = 132, y = 158, w = 36, h = 104 }, "#92400E", "Brown / भूरा", "Ped ke Tane ko Brown color karo!"),
            new("canopy", "Green Leaves", "हरे पत्ते", id == "draw_pine" ? "polygon" : "circle",
                id == "draw_pine" ? (object)new { points = new[] { new[] { 60, 174 }, new[] { 150, 38 }, new[] { 240, 174 } } } : new { cx = 150, cy = 112, r = 74 },
                "#10B981", "Green / हरा", "Ped ke upar hare patton ko Green color do!"),
        };
        if (id is "draw_apple" or "draw_mango" or "draw_pineapple" or "draw_strawberry") return new()
        {
            new("leaf", "Green Leaf", "हरा पत्ता", "ellipse", new { cx = 176, cy = 58, rx = 34, ry = 14 }, "#10B981", "Green", "Upar ki Green Leaf ko color karo!"),
            new("fruit", sk.TitleEn, sk.TitleHi, id == "draw_strawberry" ? "polygon" : "ellipse",
                id == "draw_strawberry" ? (object)new { points = new[] { new[] { 78, 92 }, new[] { 222, 92 }, new[] { 150, 260 } } } : new { cx = 150, cy = 166, rx = 68, ry = 78 },
                id == "draw_mango" ? "#FACC15" : (id == "draw_pineapple" ? "#F59E0B" : "#EF4444"),
                "Fruit Color", $"{sk.TitleEn} ko uske natural bright rang se bharo!"),
        };
        if (id == "draw_banana") return new()
        {
            new("banana", "Yellow Banana", "पीला केला", "polygon", new { points = new[] { new[] { 74, 72 }, new[] { 114, 58 }, new[] { 132, 138 }, new[] { 196, 198 }, new[] { 246, 206 }, new[] { 230, 238 }, new[] { 152, 236 }, new[] { 86, 166 } } }, "#FACC15", "Yellow / पीला", "Kele ko bright Yellow color karo!"),
        };
        if (id == "draw_watermelon") return new()
        {
            new("rind", "Green Outer Skin", "हरी छिलका", "polygon", new { points = new[] { new[] { 38, 136 }, new[] { 262, 136 }, new[] { 224, 236 }, new[] { 150, 258 }, new[] { 76, 236 } } }, "#10B981", "Green", "Tarbooz ke neeche ke Green part ko color karo!"),
            new("pulp", "Juicy Red Slice", "लाल गूदा", "polygon", new { points = new[] { new[] { 60, 136 }, new[] { 240, 136 }, new[] { 206, 212 }, new[] { 150, 230 }, new[] { 94, 212 } } }, "#EF4444", "Red", "Andar ke meethe Red hisse ko color do!"),
        };
        if (id is "draw_grapes" or "draw_cherry") return new()
        {
            new("leaf", "Stem & Leaf", "डंडी", "ellipse", new { cx = 150, cy = 58, rx = 38, ry = 16 }, "#10B981", "Green", "Upar ke patte ko Green color karo!"),
            new("g1", "Fruit 1", "दाना 1", "circle", new { cx = 118, cy = 128, r = 36 }, id == "draw_grapes" ? "#8B5CF6" : "#EF4444", "Fruit Color", "Pehle fruit ko color karo!"),
            new("g2", "Fruit 2", "दाना 2", "circle", new { cx = 182, cy = 128, r = 36 }, id == "draw_grapes" ? "#8B5CF6" : "#EF4444", "Fruit Color", "Doosre fruit ko rang do!"),
            new("g3", "Fruit 3", "दाना 3", "circle", new { cx = 150, cy = 190, r = 36 }, id == "draw_grapes" ? "#7C3AED" : "#DC2626", "Fruit Color", "Neeche wale fruit ko bhi rang do!"),
        };
        if (id == "draw_sun") return new()
        {
            new("ray_t", "Top Ray", "ऊपरी किरण", "polygon", new { points = new[] { new[] { 126, 70 }, new[] { 150, 20 }, new[] { 174, 70 } } }, "#F97316", "Orange", "Sooraj ki rays ko Orange color karo!"),
            new("ray_b", "Bottom Ray", "निचली किरण", "polygon", new { points = new[] { new[] { 126, 230 }, new[] { 150, 280 }, new[] { 174, 230 } } }, "#F97316", "Orange", "Neeche ki ray ko Orange color karo!"),
            new("ray_l", "Left Ray", "बाईं किरण", "polygon", new { points = new[] { new[] { 70, 126 }, new[] { 20, 150 }, new[] { 70, 174 } } }, "#F97316", "Orange", "Baayin ray ko Orange color do!"),
            new("ray_r", "Right Ray", "दाईं किरण", "polygon", new { points = new[] { new[] { 230, 126 }, new[] { 280, 150 }, new[] { 230, 174 } } }, "#F97316", "Orange", "Daayin ray ko Orange color do!"),
            new("core", "Smiling Sun", "सूरज", "circle", new { cx = 150, cy = 150, r = 74 }, "#FACC15", "Yellow / पीला", "Sooraj ko bright Yellow color karo!"),
        };
        if (id is "draw_cloud" or "draw_rainbow") return new()
        {
            new("arch_1", "Rainbow / Cloud Top", "ऊपरी हिस्सा", "ellipse", new { cx = 150, cy = 112, rx = 98, ry = 54 }, id == "draw_rainbow" ? "#EF4444" : "#BAE6FD", "Sky / Red", "Upar ke curved hisse ko rang do!"),
            new("arch_2", "Middle Band", "बीच का हिस्सा", "ellipse", new { cx = 104, cy = 158, rx = 56, ry = 42 }, id == "draw_rainbow" ? "#F59E0B" : "#E0F2FE", "Yellow / Sky", "Left puff ko color karo!"),
            new("arch_3", "Right Puff", "दायाँ हिस्सा", "ellipse", new { cx = 196, cy = 158, rx = 56, ry = 42 }, id == "draw_rainbow" ? "#3B82F6" : "#E0F2FE", "Blue / Sky", "Right puff ko color karo!"),
        };
        if (id == "draw_mushroom") return new()
        {
            new("cap", "Spotted Cap", "ऊपरी छतरी", "ellipse", new { cx = 150, cy = 118, rx = 96, ry = 62 }, "#EF4444", "Red / लाल", "Mushroom ki Cap ko Red color do!"),
            new("stem", "Stem", "डंडी", "rect", new { x = 114, y = 174, w = 72, h = 84 }, "#FEF3C7", "Cream", "Neeche ke Stem ko Cream color karo!"),
        };

        // 5. Space, Magic & Heroes (stars, saturn, dino, moon...)
        if (id is "draw_star" or "draw_wand") return new()
        {
            new("star", "5-Point Star", "तारा", "polygon", new { points = new[] { new[] { 150, 28 }, new[] { 182, 108 }, new[] { 268, 114 }, new[] { 202, 168 }, new[] { 224, 254 }, new[] { 150, 206 }, new[] { 76, 254 }, new[] { 98, 168 }, new[] { 32, 114 }, new[] { 118, 108 } } }, "#FACC15", "Golden Yellow", "Chamakte Star ko Golden Yellow color karo!"),
        };
        if (id == "draw_saturn") return new()
        {
            new("planet", "Planet Sphere", "ग्रह", "circle", new { cx = 150, cy = 150, r = 68 }, "#F59E0B", "Golden Orange", "Saturn grah ko Orange-Gold color do!"),
            new("ring", "Planet Ring", "छल्ला", "ellipse", new { cx = 150, cy = 156, rx = 128, ry = 32 }, "#38BDF8", "Ice Blue", "Grah ke gol Ring ko Ice Blue color karo!"),
        };
        if (id == "draw_moon") return new()
        {
            new("moon", "Crescent Moon", "चाँद", "polygon", new { points = new[] { new[] { 186, 40 }, new[] { 112, 68 }, new[] { 78, 148 }, new[] { 108, 228 }, new[] { 190, 256 }, new[] { 142, 204 }, new[] { 134, 148 }, new[] { 146, 94 } } }, "#FDE047", "Moon Yellow", "Pyare Chanda Mama ko Yellow rang do!"),
            new("mini_star", "Little Star", "छोटा तारा", "circle", new { cx = 216, cy = 148, r = 20 }, "#FBBF24", "Gold", "Paas wale sitare ko Gold color karo!"),
        };
        if (id is "draw_dino" or "draw_dragon" or "draw_unicorn") return new()
        {
            new("head", "Head & Snout", "सिर", "ellipse", new { cx = 186, cy = 84, rx = 54, ry = 36 }, sk.PrimaryColor, "Vibrant", $"{sk.TitleEn} ke Head ko color karo!"),
            new("body", "Big Body", "शरीर", "ellipse", new { cx = 124, cy = 178, rx = 68, ry = 54 }, sk.SecondaryColor, "Body Color", $"{sk.TitleEn} ki Body mein rang bharo!"),
            new("tail", "Tail", "पूँछ", "polygon", new { points = new[] { new[] { 64, 178 }, new[] { 26, 224 }, new[] { 86, 214 } } }, sk.AccentColor, "Tail Color", "Peeche ki Tail ko color karo!"),
            new("legs", "Legs", "पैर", "rect", new { x = 96, y = 224, w = 68, h = 42 }, sk.PrimaryColor, "Legs Color", "Pairon ko rang do!"),
        };
        if (id == "draw_shield") return new()
        {
            new("shield", "Hero Shield", "ढाल", "polygon", new { points = new[] { new[] { 56, 48 }, new[] { 244, 48 }, new[] { 232, 168 }, new[] { 150, 266 }, new[] { 68, 168 } } }, "#2563EB", "Hero Blue", "Hero Shield ko Royal Blue color do!"),
            new("emblem", "Center Star Emblem", "निशान", "circle", new { cx = 150, cy = 138, r = 38 }, "#FACC15", "Gold", "Beech ke Emblem ko Gold color karo!"),
        };

        return sk.Archetype switch
        {
            "house" => new()
            {
                new("roof", "Roof", "छत", "polygon", new { points = new[] { new[] { 55, 130 }, new[] { 150, 40 }, new[] { 245, 130 } } }, sk.PrimaryColor, "Red / लाल", $"Chalo {sk.TitleEn} ki Roof (छत) mein ye rang bharo!"),
                new("walls", "Walls", "दीवार", "rect", new { x = 70, y = 130, w = 160, h = 130 }, sk.SecondaryColor, "Yellow / पीला", $"Ab {sk.TitleEn} ki Walls ko rang se bharo!"),
                new("door", "Door", "दरवाज़ा", "rect", new { x = 128, y = 180, w = 44, h = 80 }, sk.AccentColor, "Brown / भूरा", $"Ab beech wale Door (दरवाज़े) ko color karo!"),
                new("window", "Window", "खिड़की", "rect", new { x = 86, y = 152, w = 32, h = 32 }, "#38BDF8", "Sky Blue / नीला", "Side wali Window ko Blue rang se bharo!"),
            },
            "car" => new()
            {
                new("cabin", "Top Cabin", "ऊपर की छत", "polygon", new { points = new[] { new[] { 85, 145 }, new[] { 115, 90 }, new[] { 195, 90 }, new[] { 225, 145 } } }, sk.SecondaryColor, "Sky Blue / नीला", $"{sk.TitleEn} ke Top Cabin aur Window ko color karo!"),
                new("body", "Main Body", "मुख्य बॉडी", "rect", new { x = 40, y = 145, w = 220, h = 65 }, sk.PrimaryColor, "Red / लाल", $"Ab {sk.TitleEn} ki Body mein sundar rang bharo!"),
                new("wheel_left", "Front Wheel", "आगे का पहिया", "circle", new { cx = 92, cy = 218, r = 28 }, "#111827", "Black / काला", "Front Wheel ko Black color karo!"),
                new("wheel_right", "Back Wheel", "पीछे का पहिया", "circle", new { cx = 212, cy = 218, r = 28 }, "#111827", "Black / काला", "Back Wheel ko bhi Black color karo!"),
            },
            "tiger" or "animal_face" => new()
            {
                new("ear_left", "Left Ear", "बायाँ कान", "circle", new { cx = 82, cy = 84, r = 28 }, sk.SecondaryColor, "Orange / नारंगी", $"{sk.TitleEn} ke Left Ear ko color karo!"),
                new("ear_right", "Right Ear", "दायाँ कान", "circle", new { cx = 218, cy = 84, r = 28 }, sk.SecondaryColor, "Orange / नारंगी", $"{sk.TitleEn} ke Right Ear ko color karo!"),
                new("head", "Face / Head", "चेहरा", "circle", new { cx = 150, cy = 152, r = 82 }, sk.PrimaryColor, "Golden Orange", $"Ab {sk.TitleEn} ke pure Face ko rang do!"),
                new("snout", "Nose / Snout", "नाक व मुँह", "ellipse", new { cx = 150, cy = 182, rx = 34, ry = 22 }, sk.AccentColor, "Cream / Pink", "Bech wali Nose/Snout mein halka rang bharo!"),
            },
            "rocket" => new()
            {
                new("nose_cone", "Nose Cone", "ऊपरी नोक", "polygon", new { points = new[] { new[] { 150, 32 }, new[] { 110, 96 }, new[] { 190, 96 } } }, sk.PrimaryColor, "Red / लाल", $"{sk.TitleEn} ki Nose Cone ko Red rang do!"),
                new("fuselage", "Body Tube", "रॉकेट बॉडी", "rect", new { x = 110, y = 96, w = 80, h = 124 }, sk.SecondaryColor, "Blue / नीला", "Rocket ki Body ko bright color se bharo!"),
                new("window", "Space Window", "गोल खिड़की", "circle", new { cx = 150, cy = 148, r = 22 }, "#38BDF8", "Sky Blue", "Space Window ko Blue color karo!"),
                new("flame", "Fire Flame", "आग की लपट", "polygon", new { points = new[] { new[] { 122, 220 }, new[] { 150, 275 }, new[] { 178, 220 } } }, "#F59E0B", "Orange-Yellow", "Neeche ki Flame ko Yellow-Orange color karo!"),
            },
            "flower" => new()
            {
                new("petal_top", "Top Petals", "ऊपरी पंखुड़ियाँ", "circle", new { cx = 150, cy = 78, r = 34 }, sk.PrimaryColor, "Pink / गुलाबी", "Upar ki Petal ko Pink color karo!"),
                new("petal_left", "Left Petal", "बायाँ पंखुड़ी", "circle", new { cx = 92, cy = 128, r = 34 }, sk.PrimaryColor, "Pink / गुलाबी", "Left Petal mein rang bharo!"),
                new("petal_right", "Right Petal", "दायाँ पंखुड़ी", "circle", new { cx = 208, cy = 128, r = 34 }, sk.PrimaryColor, "Pink / गुलाबी", "Right Petal ko bhi color karo!"),
                new("center_disc", "Flower Center", "फूल का बीच", "circle", new { cx = 150, cy = 128, r = 30 }, "#F59E0B", "Yellow / पीला", "Phool ke beech mein Yellow rang bharo!"),
                new("stem", "Green Stem", "हरी डंडी", "rect", new { x = 140, y = 165, w = 20, h = 95 }, "#10B981", "Green / हरा", "Neeche ki Stem ko Green color karo!"),
            },
            "boat" => new()
            {
                new("sail_left", "Big Sail", "बड़ा पाल", "polygon", new { points = new[] { new[] { 148, 45 }, new[] { 78, 165 }, new[] { 148, 165 } } }, sk.PrimaryColor, "Red / लाल", $"{sk.TitleEn} ke Sail ko color karo!"),
                new("sail_right", "Small Sail", "छोटा पाल", "polygon", new { points = new[] { new[] { 154, 70 }, new[] { 154, 165 }, new[] { 215, 165 } } }, sk.SecondaryColor, "Yellow", "Doosri Sail ko Yellow color karo!"),
                new("hull", "Boat Hull", "नाव की बॉडी", "polygon", new { points = new[] { new[] { 55, 175 }, new[] { 245, 175 }, new[] { 210, 240 }, new[] { 90, 240 } } }, sk.AccentColor, "Brown / Blue", "Boat ke neeche wale Hull ko rang do!"),
            },
            "robot" => new()
            {
                new("head", "Robot Head", "सिर", "rect", new { x = 95, y = 45, w = 110, h = 72 }, sk.SecondaryColor, "Silver-Blue", $"{sk.TitleEn} ke Head ko color karo!"),
                new("body", "Chest Screen", "बॉडी स्क्रीन", "rect", new { x = 80, y = 125, w = 140, h = 95 }, sk.PrimaryColor, "Blue / Purple", $"{sk.TitleEn} ki Body ko rang se bharo!"),
                new("core", "Power Heart", "पावर बटन", "circle", new { cx = 150, cy = 170, r = 24 }, sk.AccentColor, "Yellow / Green", "Beech ka Power Heart glow karo!"),
                new("legs", "Robot Boots", "जूते", "rect", new { x = 95, y = 225, w = 110, h = 40 }, "#F59E0B", "Orange", "Robot ke Boots color karo!"),
            },
            _ => new()
            {
                new("main_body", sk.TitleEn, sk.TitleHi, "circle", new { cx = 150, cy = 155, r = 78 }, sk.PrimaryColor, "Bright Color", $"Chalo {sk.TitleEn} ke main part ko rang do!"),
                new("leaf_crown", "Top Crown / Leaf", "ऊपरी हिस्सा", "ellipse", new { cx = 170, cy = 62, rx = 34, ry = 18 }, sk.SecondaryColor, "Green / Gold", "Upar wali Leaf ya Crown mein rang bharo!"),
                new("highlight", "Magic Spot", "चमक", "circle", new { cx = 125, cy = 135, r = 22 }, sk.AccentColor, "Yellow / Light", "Chhote chamak wale hisse ko color karo!"),
            }
        };
    }

    private static List<SketchTemplate> Build100SketchCatalog()
    {
        var rawSpecs = new (string gKey, string gName, string catId, string diff, string mode, string arch, string c1, string c2, string c3, (string id, string en, string hi, string em, string[] kws)[] items)[]
        {
            ("draw_animals", "Animals & Birds 🐯 (25)", "cat_animals", "easy", "auto_rotate", "tiger", "#F97316", "#FB923C", "#FDE68A", new[]
            {
                ("draw_tiger", "Bengal Tiger", "बाघ", "🐯", new[] { "draw tiger", "tiger drawing", "baagh banana" }),
                ("draw_lion", "Jungle Lion", "शेर", "🦁", new[] { "draw lion", "lion drawing", "sher banana", "jungle king drawing" }),
                ("draw_elephant", "Baby Elephant", "हाथी", "🐘", new[] { "draw elephant", "hathi drawing" }),
                ("draw_cat", "Cute Kitty Cat", "बिल्ली", "🐱", new[] { "draw cat", "billi drawing" }),
                ("draw_dog", "Puppy Dog", "कुत्ता", "🐶", new[] { "draw dog", "puppy drawing" }),
                ("draw_panda", "Bamboo Panda", "पांडा", "🐼", new[] { "draw panda", "panda drawing" }),
                ("draw_rabbit", "Fluffy Rabbit", "खरगोश", "🐰", new[] { "draw rabbit", "bunny drawing", "khargosh" }),
                ("draw_monkey", "Naughty Monkey", "बंदर", "🐵", new[] { "draw monkey", "bandar drawing" }),
                ("draw_cow", "Happy Cow", "गाय", "🐮", new[] { "draw cow", "gaay drawing" }),
                ("draw_frog", "Green Frog", "मेंढक", "🐸", new[] { "draw frog", "mendhak drawing" }),
                ("draw_fox", "Clever Fox", "लोमड़ी", "🦊", new[] { "draw fox", "lomdi drawing" }),
                ("draw_bear", "Brown Bear", "भालू", "🐻", new[] { "draw bear", "bhalu drawing" }),
                ("draw_pig", "Pink Piggy", "सुअर", "🐷", new[] { "draw pig", "piggy drawing" }),
                ("draw_koala", "Sleepy Koala", "कोआला", "🐨", new[] { "draw koala" }),
                ("draw_mouse", "Little Mouse", "चूहा", "🐭", new[] { "draw mouse", "chuha drawing" }),
                ("draw_owl", "Wise Owl", "उल्लू", "🦉", new[] { "draw owl", "ullu drawing" }),
                ("draw_duck", "Yellow Duck", "बत्तख", "🦆", new[] { "draw duck", "batakh" }),
                ("draw_peacock", "National Peacock", "मोर", "🦚", new[] { "draw peacock", "mor drawing" }),
                ("draw_parrot", "Green Parrot", "तोता", "🦜", new[] { "draw parrot", "tota drawing" }),
                ("draw_penguin", "Snow Penguin", "पेंगुइन", "🐧", new[] { "draw penguin" }),
                ("draw_fish", "Goldfish", "मछली", "🐠", new[] { "draw fish", "machli drawing" }),
                ("draw_whale", "Blue Whale", "व्हेल", "🐳", new[] { "draw whale" }),
                ("draw_butterfly", "Garden Butterfly", "तितली", "🦋", new[] { "draw butterfly", "titli drawing" }),
                ("draw_turtle", "Sea Turtle", "कछुआ", "🐢", new[] { "draw turtle", "kachhua drawing" }),
                ("draw_bee", "Honey Bee", "मधुमक्खी", "🐝", new[] { "draw bee", "honeybee" }),
            }),
            ("draw_vehicles", "Vehicles & Machines 🚗 (20)", "cat_vehicles", "easy", "tap_fill", "car", "#EF4444", "#38BDF8", "#F59E0B", new[]
            {
                ("draw_car", "Red Racing Car", "लाल कार", "🚗", new[] { "draw car", "car drawing", "gaadi" }),
                ("draw_bus", "Yellow School Bus", "स्कूल बस", "🚌", new[] { "draw bus", "school bus drawing" }),
                ("draw_police_car", "Police Car", "पुलिस कार", "🚓", new[] { "draw police car" }),
                ("draw_ambulance", "Ambulance Van", "एम्बुलेंस", "🚑", new[] { "draw ambulance" }),
                ("draw_firetruck", "Fire Truck", "दमकल गाड़ी", "🚒", new[] { "draw fire truck" }),
                ("draw_taxi", "City Taxi", "टैक्सी", "🚕", new[] { "draw taxi" }),
                ("draw_tractor", "Farm Tractor", "ट्रैक्टर", "🚜", new[] { "draw tractor" }),
                ("draw_jeep", "Safari Jeep", "जीप", "🚙", new[] { "draw jeep" }),
                ("draw_van", "Family Van", "वैन", "🚐", new[] { "draw van" }),
                ("draw_truck", "Cargo Truck", "ट्रक", "🚚", new[] { "draw truck" }),
                ("draw_train", "Toy Train", "रेलगाड़ी", "🚂", new[] { "draw train", "railgaadi" }),
                ("draw_metro", "Metro Train", "मेट्रो", "🚇", new[] { "draw metro" }),
                ("draw_bicycle", "Kids Bicycle", "साइकिल", "🚲", new[] { "draw bicycle", "cycle drawing" }),
                ("draw_scooter", "Red Scooter", "स्कूटर", "🛵", new[] { "draw scooter" }),
                ("draw_auto", "Auto Rickshaw", "ऑटो रिक्शा", "🛺", new[] { "draw auto" }),
                ("draw_boat", "Sail Boat", "नाव", "⛵", new[] { "draw boat", "naav drawing" }),
                ("draw_ship", "Cruise Ship", "जहाज़", "🚢", new[] { "draw ship" }),
                ("draw_airplane", "Sky Airplane", "हवाई जहाज़", "✈️", new[] { "draw airplane", "aeroplane" }),
                ("draw_helicopter", "Rescue Helicopter", "हेलीकॉप्टर", "🚁", new[] { "draw helicopter" }),
                ("draw_balloon", "Hot Air Balloon", "गर्म गुब्बारा", "🎈", new[] { "draw balloon" }),
            }),
            ("draw_houses", "House, Castle & Everyday 🏠 (20)", "cat_houses", "easy", "step_by_step_mixed", "house", "#EF4444", "#F59E0B", "#92400E", new[]
            {
                ("draw_house", "Dream House", "मेरा घर", "🏠", new[] { "draw house", "ghar drawing", "house color" }),
                ("draw_hut", "Village Hut", "झोपड़ी", "🛖", new[] { "draw hut", "jhopdi" }),
                ("draw_school", "Puruva School", "स्कूल", "🏫", new[] { "draw school" }),
                ("draw_castle", "Magic Castle", "महल", "🏰", new[] { "draw castle", "mahal" }),
                ("draw_tent", "Camping Tent", "टेंट", "⛺", new[] { "draw tent" }),
                ("draw_hospital", "Care Hospital", "अस्पताल", "🏥", new[] { "draw hospital" }),
                ("draw_cake", "Birthday Cake", "जन्मदिन केक", "🎂", new[] { "draw cake", "birthday cake drawing" }),
                ("draw_gift", "Surprise Gift", "तोहफ़ा", "🎁", new[] { "draw gift" }),
                ("draw_teddy", "Teddy Bear", "टेडी बियर", "🧸", new[] { "draw teddy" }),
                ("draw_umbrella", "Rain Umbrella", "छाता", "☂️", new[] { "draw umbrella", "chhata" }),
                ("draw_kite", "Colorful Kite", "पतंग", "🪁", new[] { "draw kite", "patang" }),
                ("draw_lamp", "Study Lamp", "लैम्प", "🛋️", new[] { "draw lamp" }),
                ("draw_clock", "Wall Clock Sketch", "दीवार घड़ी", "🕰️", new[] { "draw clock", "ghadi drawing" }),
                ("draw_trophy", "Gold Trophy", "ट्रॉफी", "🏆", new[] { "draw trophy" }),
                ("draw_crown", "Royal Crown", "मुकुट", "👑", new[] { "draw crown", "mukut" }),
                ("draw_bag", "School Bag", "बस्ता", "🎒", new[] { "draw bag", "school bag" }),
                ("draw_cupcake", "Sweet Cupcake", "कपकेक", "🧁", new[] { "draw cupcake" }),
                ("draw_icecream", "Ice Cream Cone", "आइसक्रीम", "🍦", new[] { "draw ice cream" }),
                ("draw_snowman", "Winter Snowman", "स्नोमैन", "☃️", new[] { "draw snowman" }),
                ("draw_blank_studio", "Blank Free Canvas", "खाली कैनवास", "🎨", new[] { "blank drawing", "free draw", "khud drawing" }),
            }),
            ("draw_nature", "Nature, Fruits & Flowers 🌸 (20)", "cat_nature", "medium", "brush_trace", "flower", "#EC4899", "#10B981", "#F59E0B", new[]
            {
                ("draw_lotus", "National Lotus", "कमल", "🪷", new[] { "draw lotus", "kamal drawing" }),
                ("draw_rose", "Red Rose", "गुलाब", "🌹", new[] { "draw rose", "gulab" }),
                ("draw_sunflower", "Sunflower", "सूरजमुखी", "🌻", new[] { "draw sunflower" }),
                ("draw_tulip", "Spring Tulip", "ट्यूलिप", "🌷", new[] { "draw tulip" }),
                ("draw_hibiscus", "Garden Flower", "गुड़हल", "🌺", new[] { "draw flower", "phool drawing" }),
                ("draw_mango_tree", "Mango Tree", "आम का पेड़", "🌳", new[] { "draw tree", "ped drawing" }),
                ("draw_pine", "Mountain Pine", "पहाड़ी पेड़", "🌲", new[] { "draw pine tree" }),
                ("draw_palm", "Beach Coconut Tree", "नारियल पेड़", "🌴", new[] { "draw coconut tree" }),
                ("draw_apple", "Red Apple", "सेब", "🍎", new[] { "draw apple", "seb drawing" }),
                ("draw_mango", "Yellow Mango", "आम", "🥭", new[] { "draw mango", "aam drawing" }),
                ("draw_watermelon", "Juicy Watermelon", "तरबूज़", "🍉", new[] { "draw watermelon" }),
                ("draw_banana", "Yellow Banana", "केला", "🍌", new[] { "draw banana" }),
                ("draw_pineapple", "Sweet Pineapple", "अनानास", "🍍", new[] { "draw pineapple" }),
                ("draw_strawberry", "Strawberry", "स्ट्रॉबेरी", "🍓", new[] { "draw strawberry" }),
                ("draw_grapes", "Purple Grapes", "अंगूर", "🍇", new[] { "draw grapes" }),
                ("draw_cherry", "Twin Cherries", "चेरी", "🍒", new[] { "draw cherry" }),
                ("draw_sun", "Smiling Sun", "सूरज", "☀️", new[] { "draw sun", "sooraj drawing" }),
                ("draw_cloud", "Rain Cloud", "बादल", "☁️", new[] { "draw cloud", "baadal" }),
                ("draw_rainbow", "7-Color Rainbow", "इंद्रधनुष", "🌈", new[] { "draw rainbow" }),
                ("draw_mushroom", "Forest Mushroom", "मशरूम", "🍄", new[] { "draw mushroom" }),
            }),
            ("draw_space_heroes", "Space, Robots & Magic 🚀 (15)", "cat_space", "medium", "tap_fill", "rocket", "#EF4444", "#3B82F6", "#F59E0B", new[]
            {
                ("draw_rocket", "ISRO Rocket", "रॉकेट", "🚀", new[] { "draw rocket", "rocket drawing" }),
                ("draw_shuttle", "Space Shuttle", "स्पेस शटल", "🛸", new[] { "draw ufo", "spaceship" }),
                ("draw_robot", "Helper Robot", "रोबोट", "🤖", new[] { "draw robot", "robot drawing" }),
                ("draw_astronaut", "Space Hero", "अंतरिक्ष यात्री", "👩‍🚀", new[] { "draw astronaut" }),
                ("draw_saturn", "Planet Saturn", "शनि ग्रह", "🪐", new[] { "draw planet", "saturn drawing" }),
                ("draw_moon", "Crescent Moon", "चाँद", "🌙", new[] { "draw moon", "chaand drawing" }),
                ("draw_star", "Shooting Star", "तारा", "⭐", new[] { "draw star", "tara drawing" }),
                ("draw_earth", "Blue Earth", "पृथ्वी", "🌍", new[] { "draw earth", "prithvi" }),
                ("draw_dino", "T-Rex Dinosaur", "डायनासोर", "🦖", new[] { "draw dinosaur", "dino drawing" }),
                ("draw_dragon", "Friendly Dragon", "ड्रैगन", "🐉", new[] { "draw dragon" }),
                ("draw_unicorn", "Magic Unicorn", "यूनिकॉर्न", "🦄", new[] { "draw unicorn" }),
                ("draw_shield", "Hero Shield", "ढाल", "🛡️", new[] { "draw shield" }),
                ("draw_wand", "Magic Wand", "जादुई छड़ी", "🪄", new[] { "draw wand" }),
                ("draw_chest", "Treasure Chest", "खज़ाना", "🪙", new[] { "draw treasure" }),
                ("draw_comet", "Bright Comet", "धूमकेतु", "☄️", new[] { "draw comet" }),
            })
        };

        var result = new List<SketchTemplate>(100);
        foreach (var g in rawSpecs)
        {
            foreach (var it in g.items)
            {
                string arch = g.arch;
                if (it.id is "draw_boat" or "draw_ship") arch = "boat";
                else if (it.id is "draw_robot" or "draw_astronaut") arch = "robot";
                else if (it.id is "draw_apple" or "draw_mango" or "draw_watermelon" or "draw_sun" or "draw_earth" or "draw_saturn" or "draw_moon") arch = "fruit";
                string mode = it.id == "draw_blank_studio" ? "blank_free_draw" : g.mode;
                result.Add(new SketchTemplate(it.id, g.gKey, g.gName, g.catId, it.en, it.hi, it.em, g.diff, mode, arch, g.c1, g.c2, g.c3, it.kws));
            }
        }
        return result;
    }
}

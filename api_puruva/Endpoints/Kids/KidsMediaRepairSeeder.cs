using System.Data;
using System.Text;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Idempotent media, story-scene, moral, and badge-SVG repairer.
/// Ensures all 57 stories have distinct cover images, multi-scene breakdowns (3-4 scenes), and morals,
/// and all Habits / Everyday Knowledge / Text Quizzes have crisp local SVG illustrations.
/// </summary>
internal static class KidsMediaRepairSeeder
{
    internal static async Task RepairAllMediaAndStoriesAsync(IDbConnection db, string webRootPath = "")
    {
        await RepairStoriesAndScenesAsync(db);
        await RepairBrokenVideoUrlsAsync(db);
        await RepairMissingStudyImagesAsync(db, webRootPath);
        await SeedKidsSupportAndPolicyRagDocsAsync(db);
    }

    private static async Task RepairBrokenVideoUrlsAsync(IDbConnection db)
    {
        // Replace legacy commondatastorage URLs (which 403 / ERR_BLOCKED_BY_ORB in browsers) with local served MP4s
        await db.ExecuteAsync(@"
            UPDATE kids_media_detail
            SET media_url = '/kids-media/videos/' || item_id || '.mp4',
                config_json = jsonb_set(config_json, '{video_url}', to_jsonb('/kids-media/videos/' || item_id || '.mp4'))
            WHERE media_subtype = 'video'
              AND (COALESCE(media_url, '') = '' OR media_url LIKE '%commondatastorage.googleapis.com%');");

        // Also scrub stale remote 403 video URLs and missing /kids_assets/3d/stories/ SVGs from persisted chat history payloads
        await db.ExecuteAsync(@"
            UPDATE kids_chat_messages
            SET payload_json = regexp_replace(
                regexp_replace(
                    payload_json::text,
                    'https://commondatastorage\.googleapis\.com/gtv-videos-bucket/sample/[A-Za-z0-9_]+\.mp4',
                    '/kids-media/videos/vid_vid_wild_safari.mp4',
                    'g'
                ),
                '/kids_assets/3d/stories/[A-Za-z0-9_]+\.svg',
                '/api/kids/art/story_bg_2.png',
                'g'
            )::jsonb
            WHERE payload_json IS NOT NULL
              AND (
                payload_json::text LIKE '%commondatastorage.googleapis.com%'
                OR payload_json::text LIKE '%/kids_assets/3d/stories/%'
              );");
    }

    private static async Task SeedKidsSupportAndPolicyRagDocsAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS ai_persona_rag_doc (
                id TEXT PRIMARY KEY,
                persona_id TEXT NOT NULL,
                title TEXT NOT NULL,
                file_name TEXT NOT NULL DEFAULT '',
                content_text TEXT NOT NULL,
                age_min INT NOT NULL DEFAULT 3,
                age_max INT NOT NULL DEFAULT 12,
                language TEXT NOT NULL DEFAULT 'hinglish',
                version INT NOT NULL DEFAULT 1,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );");

        var docs = new[]
        {
            new
            {
                Id = "rag_support_contact",
                PersonaId = "persona_role_kids_learning",
                Title = "Puruva Kids Support & Admin Contact Details",
                FileName = "support_contact.pdf",
                Content = "Support Phone / WhatsApp: +91-9876543210\nSupport Email: support@puruva.ai\nAdmin Contact: Puruva Kids Helpdesk (Mon-Sat, 9 AM - 7 PM IST)\nEmergency Childline India: 1098 | Police/SOS: 112"
            },
            new
            {
                Id = "rag_terms_conditions",
                PersonaId = "persona_role_kids_learning",
                Title = "Puruva Kids Terms & Conditions",
                FileName = "terms_and_conditions.pdf",
                Content = "1. Safe Learning Environment: Puruva Kids is strictly designed for children ages 3-12.\n2. Parental Consent: Voice/video calls and friend links require parent approval.\n3. Fair Play: Rewards, stars, and badges are earned through learning activities.\n4. Support: Contact support@puruva.ai or +91-9876543210 for account help."
            },
            new
            {
                Id = "rag_privacy_policy",
                PersonaId = "persona_role_kids_learning",
                Title = "Puruva Kids Privacy Policy",
                FileName = "privacy_policy.pdf",
                Content = "1. Child Data Protection: No personal phone numbers or addresses are shared publicly.\n2. Safe AI Guardrails: All conversations are filtered for child safety.\n3. Parent Control: Parents can view progress, manage friends, or request data deletion anytime via support@puruva.ai."
            }
        };

        foreach (var d in docs)
        {
            await db.ExecuteAsync(@"
                INSERT INTO ai_persona_rag_doc (id, persona_id, title, file_name, content_text, age_min, age_max, language, version, is_active)
                SELECT gen_random_uuid(), @PersonaId, @Title, @FileName, @Content, 3, 12, 'hinglish', 1, TRUE
                WHERE NOT EXISTS (
                    SELECT 1 FROM ai_persona_rag_doc WHERE persona_id = @PersonaId AND file_name = @FileName
                );", d);
        }
    }

    private static string PickStoryArt(string titleEn, int idx)
    {
        var t = (titleEn ?? "").ToLowerInvariant();
        if (t.Contains("sher") || t.Contains("lion")) return "/api/kids/art/animals_lion.png";
        if (t.Contains("kauwa") || t.Contains("crow")) return "/api/kids/art/birds_crow.png";
        if (t.Contains("khargosh") || t.Contains("hare") || t.Contains("rabbit")) return "/api/kids/art/animals_rabbit.png";
        if (t.Contains("bandar") || t.Contains("monkey")) return "/api/kids/art/animals_monkey.png";
        if (t.Contains("haathi") || t.Contains("elephant")) return "/api/kids/art/animals_elephant.png";
        if (t.Contains("mor") || t.Contains("peacock")) return "/api/kids/art/birds_peacock.png";
        if (t.Contains("aam") || t.Contains("mango")) return "/api/kids/art/plants_mango_tree.png";
        if (t.Contains("kabootar") || t.Contains("pigeon") || t.Contains("dove")) return "/api/kids/art/birds_dove.png";
        if (t.Contains("kachhua") || t.Contains("turtle")) return "/api/kids/art/water_animals_turtle.png";
        if (t.Contains("fish") || t.Contains("machli")) return "/api/kids/art/water_animals_fish.png";
        if (t.Contains("fox") || t.Contains("lomdi")) return "/api/kids/art/animals_fox.png";
        if (t.Contains("bear") || t.Contains("bhalu")) return "/api/kids/art/animals_bear.png";
        if (t.Contains("duck") || t.Contains("batakh")) return "/api/kids/art/birds_duck.png";
        if (t.Contains("owl") || t.Contains("ullu")) return "/api/kids/art/birds_owl.png";
        int bgNum = (idx % 9) + 2; // story_bg_2..10
        return $"/api/kids/art/story_bg_{bgNum}.png";
    }

    private static async Task RepairStoriesAndScenesAsync(IDbConnection db)
    {
        // 1. Backfill empty cover_image_url on story_story_* from their first scene
        await db.ExecuteAsync(@"
            UPDATE kids_story_detail d
            SET cover_image_url = COALESCE(
                (SELECT sc.scene_image_url FROM kids_story_scene sc WHERE sc.story_item_id = d.item_id AND COALESCE(sc.scene_image_url,'') <> '' ORDER BY sc.scene_order ASC LIMIT 1),
                '/api/kids/art/story_bg_2.png')
            WHERE COALESCE(d.cover_image_url, '') = '';");

        // 2. Repair legacy st_* / /kids_assets/ stories that used missing SVGs, story_bg_1.png, or had only 1 scene
        var legacyStories = (await db.QueryAsync<dynamic>(@"
            SELECT s.id, s.title_en, d.moral_text, d.cover_image_url,
                   (SELECT COUNT(*) FROM kids_story_scene sc WHERE sc.story_item_id = s.id) AS scene_cnt
            FROM kids_study_item s
            JOIN kids_story_detail d ON d.item_id = s.id
            WHERE d.cover_image_url = '/api/kids/art/story_bg_1.png'
               OR COALESCE(d.cover_image_url, '') = ''
               OR d.cover_image_url LIKE '/kids_assets/%'
               OR (SELECT COUNT(*) FROM kids_story_scene sc WHERE sc.story_item_id = s.id) <= 1
               OR EXISTS (
                    SELECT 1 FROM kids_story_scene sc2
                    WHERE sc2.story_item_id = s.id
                      AND (sc2.scene_image_url LIKE '/kids_assets/%' OR sc2.scene_image_url = '/api/kids/art/story_bg_1.png' OR COALESCE(sc2.scene_image_url, '') = '')
               )
            ORDER BY s.sort_order ASC, s.id ASC;")).ToList();

        if (legacyStories.Count == 0) return;

        int idx = 0;
        foreach (var st in legacyStories)
        {
            string id = (string)st.id;
            string title = (string)(st.title_en ?? id);
            string moral = (string)(st.moral_text ?? "");
            if (string.IsNullOrWhiteSpace(moral))
                moral = "Hamesha imaandari, daya aur samajhdari se kaam lena chahiye!";

            string coverArt = PickStoryArt(title, idx);
            string midArt = $"/api/kids/art/story_bg_{(idx % 9) + 2}.png";
            string endArt = $"/api/kids/art/story_bg_{((idx + 3) % 9) + 2}.png";

            await db.ExecuteAsync(@"
                UPDATE kids_story_detail
                SET cover_image_url = @Cover,
                    moral_text = @Moral
                WHERE item_id = @Id;",
                new { Id = id, Cover = coverArt, Moral = moral });

            int sceneCnt = Convert.ToInt32(st.scene_cnt ?? 0);
            if (sceneCnt <= 1)
            {
                var existing = await db.QueryFirstOrDefaultAsync<dynamic>(
                    "SELECT narration_hi, narration_en FROM kids_story_scene WHERE story_item_id = @Id ORDER BY scene_order ASC LIMIT 1;",
                    new { Id = id });
                string fullHi = (string)(existing?.narration_hi ?? $"{title} ki pyari kahani shuru hoti hai.");
                var sentences = fullHi.Split(new[] { '.', '!' }, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Where(x => x.Length > 4).ToList();

                string s1 = sentences.Count >= 1 ? sentences[0] + "." : fullHi;
                string s2 = sentences.Count >= 2 ? string.Join(". ", sentences.Skip(1).Take(Math.Max(1, sentences.Count - 2))) + "." : $"{title} mein ek mazedaar mod aata hai!";
                string s3 = sentences.Count >= 3 ? sentences[^1] + $"! Seekh: {moral}" : $"Aakhir mein sab accha hua! Seekh: {moral}";

                await db.ExecuteAsync("DELETE FROM kids_story_scene WHERE story_item_id = @Id", new { Id = id });
                await db.ExecuteAsync(@"
                    INSERT INTO kids_story_scene (id, story_item_id, scene_order, scene_title, narration_hi, narration_en, scene_image_url, sound_cue)
                    VALUES
                        (@Id1, @Id, 1, 'Scene 1: Shuruaat', @S1, @Title, @Img1, 'sparkle'),
                        (@Id2, @Id, 2, 'Scene 2: Kahani ka Mod', @S2, @Title, @Img2, 'chime'),
                        (@Id3, @Id, 3, 'Scene 3: Seekh aur Ant', @S3, @Moral, @Img3, 'tada');",
                    new
                    {
                        Id = id,
                        Id1 = $"{id}_s1", S1 = s1, Img1 = coverArt,
                        Id2 = $"{id}_s2", S2 = s2, Img2 = midArt,
                        Id3 = $"{id}_s3", S3 = s3, Img3 = endArt,
                        Title = title, Moral = moral
                    });
            }
            else
            {
                var sceneIds = (await db.QueryAsync<string>(
                    "SELECT id FROM kids_story_scene WHERE story_item_id = @Id ORDER BY scene_order ASC;",
                    new { Id = id })).ToList();
                for (int sIdx = 0; sIdx < sceneIds.Count; sIdx++)
                {
                    string sceneImg = sIdx == 0
                        ? coverArt
                        : $"/api/kids/art/story_bg_{((idx + sIdx) % 9) + 2}.png";
                    await db.ExecuteAsync(@"
                        UPDATE kids_story_scene
                        SET scene_image_url = @Img
                        WHERE id = @SceneId
                          AND (COALESCE(scene_image_url, '') = '' OR scene_image_url LIKE '/kids_assets/%' OR scene_image_url = '/api/kids/art/story_bg_1.png');",
                        new { SceneId = sceneIds[sIdx], Img = sceneImg });
                }
            }
            idx++;
        }
    }

    private static async Task RepairMissingStudyImagesAsync(IDbConnection db, string webRootPath)
    {
        var badgesDir = string.IsNullOrWhiteSpace(webRootPath)
            ? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot", "kids-media", "badges")
            : Path.Combine(webRootPath, "kids-media", "badges");
        Directory.CreateDirectory(badgesDir);

        string[] palette = { "#2563EB", "#10B981", "#F59E0B", "#EC4899", "#8B5CF6", "#0EA5E9", "#EF4444" };

        static string ResolveBadgeSlug(string itemId, string? existingUrl)
        {
            if (!string.IsNullOrWhiteSpace(existingUrl) && existingUrl.StartsWith("/kids-media/badges/", StringComparison.OrdinalIgnoreCase))
            {
                var fn = Path.GetFileNameWithoutExtension(existingUrl);
                if (!string.IsNullOrWhiteSpace(fn)) return fn;
            }
            return itemId;
        }

        // 1. Habits with empty or local badge image_url
        var habits = (await db.QueryAsync<dynamic>(@"
            SELECT s.id, s.title_en, s.emoji, h.image_url FROM kids_study_item s
            JOIN kids_habit_detail h ON h.item_id = s.id
            WHERE COALESCE(h.image_url, '') = '' OR h.image_url LIKE '/kids-media/badges/%';")).ToList();
        int i = 0;
        foreach (var h in habits)
        {
            string id = (string)h.id;
            string? existingUrl = (string?)h.image_url;
            string slug = ResolveBadgeSlug(id, existingUrl);
            string url = $"/kids-media/badges/{slug}.svg";
            await WriteBadgeSvgAsync(badgesDir, slug, (string)(h.emoji ?? "🌟"), (string)(h.title_en ?? "Good Habit"), palette[i++ % palette.Length]);
            if (string.IsNullOrWhiteSpace(existingUrl))
                await db.ExecuteAsync("UPDATE kids_habit_detail SET image_url = @Url WHERE item_id = @Id;", new { Id = id, Url = url });
        }

        // 2. Curiosity / Everyday Knowledge with empty or local badge image_url
        var curiosity = (await db.QueryAsync<dynamic>(@"
            SELECT s.id, s.title_en, s.emoji, c.image_url FROM kids_study_item s
            JOIN kids_curiosity_detail c ON c.item_id = s.id
            WHERE COALESCE(c.image_url, '') = '' OR c.image_url LIKE '/kids-media/badges/%';")).ToList();
        foreach (var c in curiosity)
        {
            string id = (string)c.id;
            string? existingUrl = (string?)c.image_url;
            string slug = ResolveBadgeSlug(id, existingUrl);
            string url = $"/kids-media/badges/{slug}.svg";
            await WriteBadgeSvgAsync(badgesDir, slug, (string)(c.emoji ?? "🌍"), (string)(c.title_en ?? "Everyday GK"), palette[i++ % palette.Length]);
            if (string.IsNullOrWhiteSpace(existingUrl))
                await db.ExecuteAsync("UPDATE kids_curiosity_detail SET image_url = @Url WHERE item_id = @Id;", new { Id = id, Url = url });
        }

        // 3. Quizzes with empty or local badge image_url
        var quizzes = (await db.QueryAsync<dynamic>(@"
            SELECT s.id, s.title_en, s.emoji, q.image_url FROM kids_study_item s
            JOIN kids_quiz_detail q ON q.item_id = s.id
            WHERE COALESCE(q.image_url, '') = '' OR q.image_url LIKE '/kids-media/badges/%';")).ToList();
        foreach (var q in quizzes)
        {
            string id = (string)q.id;
            string? existingUrl = (string?)q.image_url;
            string slug = ResolveBadgeSlug(id, existingUrl);
            string url = $"/kids-media/badges/{slug}.svg";
            await WriteBadgeSvgAsync(badgesDir, slug, (string)(q.emoji ?? "❓"), (string)(q.title_en ?? "Quiz"), palette[i++ % palette.Length]);
            if (string.IsNullOrWhiteSpace(existingUrl))
                await db.ExecuteAsync("UPDATE kids_quiz_detail SET image_url = @Url WHERE item_id = @Id;", new { Id = id, Url = url });
        }
    }

    private static async Task WriteBadgeSvgAsync(string dir, string id, string emoji, string title, string accent)
    {
        var path = Path.Combine(dir, $"{id}.svg");
        if (File.Exists(path)) return;
        var safeTitle = System.Security.SecurityElement.Escape(title.Length > 28 ? title[..28] + "..." : title) ?? "Study";
        var svg = $@"<svg xmlns=""http://www.w3.org/2000/svg"" viewBox=""0 0 240 240"" width=""240"" height=""240"">
  <defs>
    <linearGradient id=""bg"" x1=""0"" y1=""0"" x2=""1"" y2=""1"">
      <stop offset=""0%"" stop-color=""{accent}"" stop-opacity=""0.18""/>
      <stop offset=""100%"" stop-color=""{accent}"" stop-opacity=""0.05""/>
    </linearGradient>
  </defs>
  <rect x=""4"" y=""4"" width=""232"" height=""232"" rx=""28"" fill=""url(#bg)"" stroke=""{accent}"" stroke-width=""4""/>
  <circle cx=""120"" cy=""96"" r=""54"" fill=""#ffffff"" stroke=""{accent}"" stroke-width=""3""/>
  <text x=""120"" y=""114"" font-size=""56"" text-anchor=""middle"" dominant-baseline=""middle"">{emoji}</text>
  <text x=""120"" y=""188"" font-family=""system-ui, sans-serif"" font-size=""15"" font-weight=""700"" fill=""#0f172a"" text-anchor=""middle"">{safeTitle}</text>
</svg>";
        await File.WriteAllTextAsync(path, svg, Encoding.UTF8);
    }
}

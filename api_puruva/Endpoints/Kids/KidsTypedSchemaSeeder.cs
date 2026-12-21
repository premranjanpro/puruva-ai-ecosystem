using System.Data;
using System.Text.Json;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// 3-Layer Typed PostgreSQL Schema:
///   Layer 1 (Master Lookups): kids_subject, kids_category, kids_age_group, kids_difficulty, kids_course, kids_language, kids_tag
///   Layer 2 (Common Envelope & Maps): kids_study_item, kids_content_tag_map, kids_course_item, kids_keyword_route + kids_knowledge_vectors (extended)
///   Layer 3 (20 Typed Domain Detail & Child Tables): linked to kids_study_item(id)
/// Safely backfills any legacy rows from kids_learning_resource / learning_* before dropping those 7 old generic tables.
/// </summary>
internal static class KidsTypedSchemaSeeder
{
    private static bool _schemaReady = false;
    private static readonly SemaphoreSlim _initLock = new(1, 1);

    internal static async Task EnsureTypedSchemaAndSeedAsync(IDbConnection db, string webRootPath = "")
    {
        if (_schemaReady) return;
        await _initLock.WaitAsync();
        try
        {
            if (_schemaReady) return;

            await CreateAllTablesAsync(db);
            await SeedMasterTaxonomiesAsync(db);
            await BackfillLegacyCatalogAsync(db);
            await DropLegacyGenericTablesAsync(db);
            await KidsSeedDataMigration.SeedAllStudyDatasetsAsync(db);
            await KidsMediaRepairSeeder.RepairAllMediaAndStoriesAsync(db, webRootPath);
            await KidsDrawingSeeder.Ensure100SketchesSeededAsync(db, webRootPath);
            await EnsureVarnamalaGroupsAndTrueFalseAsync(db);

            _schemaReady = true;
        }
        finally
        {
            _initLock.Release();
        }
    }

    private static async Task CreateAllTablesAsync(IDbConnection db)
    {
        // Layer 1: Master Lookup Tables (kids_age_group already created in KidsSchemaSeeder / ensured below)
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS kids_age_group (
                id TEXT PRIMARY KEY,
                label TEXT NOT NULL,
                class_label TEXT NOT NULL DEFAULT '',
                age_min INT NOT NULL DEFAULT 3,
                age_max INT NOT NULL DEFAULT 12,
                sort_order INT NOT NULL DEFAULT 10,
                is_active BOOLEAN NOT NULL DEFAULT TRUE
            );

            CREATE TABLE IF NOT EXISTS kids_subject (
                id TEXT PRIMARY KEY,
                code TEXT NOT NULL DEFAULT '',
                name_en TEXT NOT NULL,
                name_hi TEXT NOT NULL DEFAULT '',
                icon_emoji TEXT NOT NULL DEFAULT '📘',
                color_hex TEXT NOT NULL DEFAULT '#3B82F6',
                sort_order INT NOT NULL DEFAULT 10,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS kids_category (
                id TEXT PRIMARY KEY,
                code TEXT NOT NULL DEFAULT '',
                name_en TEXT NOT NULL,
                name_hi TEXT NOT NULL DEFAULT '',
                subject_id TEXT NULL REFERENCES kids_subject(id) ON DELETE SET NULL,
                group_key TEXT NOT NULL DEFAULT '',
                icon_emoji TEXT NOT NULL DEFAULT '📂',
                sort_order INT NOT NULL DEFAULT 10,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS kids_difficulty (
                code TEXT PRIMARY KEY,
                label TEXT NOT NULL,
                level_order INT NOT NULL DEFAULT 1,
                badge_color TEXT NOT NULL DEFAULT '#10B981',
                star_multiplier DOUBLE PRECISION NOT NULL DEFAULT 1.0,
                is_active BOOLEAN NOT NULL DEFAULT TRUE
            );

            CREATE TABLE IF NOT EXISTS kids_language (
                code TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                native_label TEXT NOT NULL DEFAULT '',
                sort_order INT NOT NULL DEFAULT 10,
                is_active BOOLEAN NOT NULL DEFAULT TRUE
            );

            CREATE TABLE IF NOT EXISTS kids_course (
                id TEXT PRIMARY KEY,
                code TEXT NOT NULL DEFAULT '',
                title_en TEXT NOT NULL,
                title_hi TEXT NOT NULL DEFAULT '',
                description TEXT NOT NULL DEFAULT '',
                subject_id TEXT NULL REFERENCES kids_subject(id) ON DELETE SET NULL,
                category_id TEXT NULL REFERENCES kids_category(id) ON DELETE SET NULL,
                age_group_id TEXT NULL REFERENCES kids_age_group(id) ON DELETE SET NULL,
                difficulty TEXT NOT NULL DEFAULT 'easy' REFERENCES kids_difficulty(code),
                language_code TEXT NOT NULL DEFAULT 'hinglish' REFERENCES kids_language(code),
                cover_emoji TEXT NOT NULL DEFAULT '🎓',
                sort_order INT NOT NULL DEFAULT 10,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS kids_tag (
                id TEXT PRIMARY KEY,
                slug TEXT NOT NULL UNIQUE,
                label TEXT NOT NULL,
                tag_group TEXT NOT NULL DEFAULT 'topic',
                color_hex TEXT NOT NULL DEFAULT '#8B5CF6',
                is_active BOOLEAN NOT NULL DEFAULT TRUE
            );
        ");

        // Layer 2: Common Study Item Header + Shared Bridge Tables + Extended Unified Vector Table
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS kids_study_item (
                id TEXT PRIMARY KEY,
                item_type TEXT NOT NULL,
                detail_table TEXT NOT NULL,
                subject_id TEXT NULL REFERENCES kids_subject(id) ON DELETE SET NULL,
                category_id TEXT NULL REFERENCES kids_category(id) ON DELETE SET NULL,
                age_group_id TEXT NULL REFERENCES kids_age_group(id) ON DELETE SET NULL,
                age_min INT NOT NULL DEFAULT 3,
                age_max INT NOT NULL DEFAULT 12,
                difficulty TEXT NOT NULL DEFAULT 'easy' REFERENCES kids_difficulty(code),
                course_id TEXT NULL REFERENCES kids_course(id) ON DELETE SET NULL,
                language_code TEXT NOT NULL DEFAULT 'hinglish' REFERENCES kids_language(code),
                group_key TEXT NOT NULL DEFAULT '',
                group_name TEXT NOT NULL DEFAULT '',
                title_en TEXT NOT NULL,
                title_hi TEXT NOT NULL DEFAULT '',
                emoji TEXT NOT NULL DEFAULT '🌟',
                ai_persona_hint TEXT NOT NULL DEFAULT '',
                world_tag TEXT NOT NULL DEFAULT 'general',
                reward_stars INT NOT NULL DEFAULT 3,
                sort_order INT NOT NULL DEFAULT 10,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE INDEX IF NOT EXISTS idx_study_item_type ON kids_study_item(item_type, is_active, sort_order);
            CREATE INDEX IF NOT EXISTS idx_study_item_taxonomy ON kids_study_item(subject_id, category_id, age_group_id, difficulty, language_code);
            CREATE INDEX IF NOT EXISTS idx_study_item_group ON kids_study_item(group_key, sort_order);

            CREATE TABLE IF NOT EXISTS kids_content_tag_map (
                item_id TEXT NOT NULL REFERENCES kids_study_item(id) ON DELETE CASCADE,
                tag_id TEXT NOT NULL REFERENCES kids_tag(id) ON DELETE CASCADE,
                PRIMARY KEY (item_id, tag_id)
            );

            CREATE TABLE IF NOT EXISTS kids_course_item (
                id TEXT PRIMARY KEY,
                course_id TEXT NOT NULL REFERENCES kids_course(id) ON DELETE CASCADE,
                item_id TEXT NOT NULL REFERENCES kids_study_item(id) ON DELETE CASCADE,
                unit_title TEXT NOT NULL DEFAULT '',
                sort_order INT NOT NULL DEFAULT 10,
                UNIQUE (course_id, item_id)
            );

            CREATE TABLE IF NOT EXISTS kids_keyword_route (
                id TEXT PRIMARY KEY,
                keyword TEXT NOT NULL,
                normalized_keyword TEXT NOT NULL,
                intent_hint TEXT NOT NULL DEFAULT 'any',
                target_item_id TEXT NOT NULL REFERENCES kids_study_item(id) ON DELETE CASCADE,
                target_type TEXT NOT NULL,
                target_table TEXT NOT NULL,
                priority INT NOT NULL DEFAULT 10,
                language_code TEXT NOT NULL DEFAULT 'hinglish',
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                UNIQUE (normalized_keyword, target_type, target_item_id)
            );
            CREATE INDEX IF NOT EXISTS idx_keyword_route_norm ON kids_keyword_route(normalized_keyword, is_active, priority DESC);
        ");

        // Ensure kids_knowledge_vectors has item_id FK, source_table & metadata_json
        await KidsRagEndpoints.EnsureVectorSchemaAsync(db);
        await db.ExecuteAsync(@"
            ALTER TABLE kids_knowledge_vectors ADD COLUMN IF NOT EXISTS item_id TEXT NULL REFERENCES kids_study_item(id) ON DELETE CASCADE;
            ALTER TABLE kids_knowledge_vectors ADD COLUMN IF NOT EXISTS source_table VARCHAR(64) NOT NULL DEFAULT 'kids_study_item';
            ALTER TABLE kids_knowledge_vectors ADD COLUMN IF NOT EXISTS metadata_json JSONB NOT NULL DEFAULT '{}'::jsonb;
            CREATE INDEX IF NOT EXISTS idx_kids_vectors_item ON kids_knowledge_vectors(item_id);
        ");

        // Layer 3: All 20 Typed Domain Detail & Child Tables
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS kids_quiz_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                question_text TEXT NOT NULL DEFAULT '',
                options_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                option_images_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                correct_index INT NOT NULL DEFAULT 0,
                accepted_answers_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                explanation TEXT NOT NULL DEFAULT '',
                hint_text TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_puzzle_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                puzzle_type TEXT NOT NULL DEFAULT 'jigsaw',
                prompt_text TEXT NOT NULL DEFAULT '',
                config_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                hint_text TEXT NOT NULL DEFAULT '',
                explanation TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_story_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                moral_text TEXT NOT NULL DEFAULT '',
                narrator_hint TEXT NOT NULL DEFAULT 'Expressive Moral Storyteller',
                cover_image_url TEXT NOT NULL DEFAULT '',
                summary_text TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_story_scene (
                id TEXT PRIMARY KEY,
                story_item_id TEXT NOT NULL REFERENCES kids_story_detail(item_id) ON DELETE CASCADE,
                scene_order INT NOT NULL DEFAULT 1,
                scene_title TEXT NOT NULL DEFAULT '',
                narration_hi TEXT NOT NULL DEFAULT '',
                narration_en TEXT NOT NULL DEFAULT '',
                dialogue_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                scene_image_url TEXT NOT NULL DEFAULT '',
                sound_cue TEXT NOT NULL DEFAULT ''
            );
            CREATE INDEX IF NOT EXISTS idx_story_scene_order ON kids_story_scene(story_item_id, scene_order);

            CREATE TABLE IF NOT EXISTS kids_drawing_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                svg_url TEXT NOT NULL DEFAULT '',
                svg_markup TEXT NOT NULL DEFAULT '',
                view_box TEXT NOT NULL DEFAULT '0 0 300 300',
                default_mode TEXT NOT NULL DEFAULT 'auto_rotate',
                allowed_modes_json JSONB NOT NULL DEFAULT '[""tap_fill"",""brush_trace"",""step_by_step_mixed"",""blank_free_draw""]'::jsonb
            );

            CREATE TABLE IF NOT EXISTS kids_drawing_region (
                id TEXT PRIMARY KEY,
                sketch_item_id TEXT NOT NULL REFERENCES kids_drawing_detail(item_id) ON DELETE CASCADE,
                region_id TEXT NOT NULL,
                label_en TEXT NOT NULL,
                label_hi TEXT NOT NULL DEFAULT '',
                shape_type TEXT NOT NULL DEFAULT 'path',
                geometry_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                target_color TEXT NOT NULL DEFAULT '#EF4444',
                color_name TEXT NOT NULL DEFAULT 'Red / लाल',
                ai_prompt TEXT NOT NULL DEFAULT '',
                step_order INT NOT NULL DEFAULT 1,
                reward_stars INT NOT NULL DEFAULT 1,
                UNIQUE (sketch_item_id, region_id)
            );
            CREATE INDEX IF NOT EXISTS idx_drawing_region_order ON kids_drawing_region(sketch_item_id, step_order);

            CREATE TABLE IF NOT EXISTS kids_drawing_submission (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL DEFAULT '',
                call_id TEXT NOT NULL DEFAULT '',
                sketch_item_id TEXT NULL REFERENCES kids_drawing_detail(item_id) ON DELETE SET NULL,
                mode TEXT NOT NULL DEFAULT 'tap_fill',
                steps_completed INT NOT NULL DEFAULT 0,
                total_steps INT NOT NULL DEFAULT 0,
                stars_earned INT NOT NULL DEFAULT 0,
                snapshot_url TEXT NOT NULL DEFAULT '',
                ai_feedback TEXT NOT NULL DEFAULT '',
                created_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS kids_alphabet_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                letter TEXT NOT NULL,
                word_en TEXT NOT NULL DEFAULT '',
                word_hi TEXT NOT NULL DEFAULT '',
                phonics_sound TEXT NOT NULL DEFAULT '',
                example_sentence TEXT NOT NULL DEFAULT '',
                trace_path TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_varnamala_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                letter TEXT NOT NULL,
                group_kind TEXT NOT NULL DEFAULT 'Vyanjan',
                word_hi TEXT NOT NULL DEFAULT '',
                roman TEXT NOT NULL DEFAULT '',
                pronunciation_tip TEXT NOT NULL DEFAULT '',
                trace_path TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_counting_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                num_value INT NOT NULL,
                word_en TEXT NOT NULL DEFAULT '',
                word_hi TEXT NOT NULL DEFAULT '',
                roman TEXT NOT NULL DEFAULT '',
                emoji_visual TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_maths_table_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                table_number INT NOT NULL,
                steps_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                hinglish_chant TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_calendar_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                calendar_kind TEXT NOT NULL DEFAULT 'weekday',
                order_no INT NOT NULL DEFAULT 1,
                name_en TEXT NOT NULL DEFAULT '',
                name_hi TEXT NOT NULL DEFAULT '',
                roman TEXT NOT NULL DEFAULT '',
                spelling TEXT NOT NULL DEFAULT '',
                days_count TEXT NOT NULL DEFAULT '',
                season TEXT NOT NULL DEFAULT '',
                tip TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_clock_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                stage_level TEXT NOT NULL DEFAULT 'concept',
                hour INT NOT NULL DEFAULT 3,
                minute INT NOT NULL DEFAULT 0,
                show_seconds BOOLEAN NOT NULL DEFAULT FALSE,
                rule_hi TEXT NOT NULL DEFAULT '',
                rule_en TEXT NOT NULL DEFAULT '',
                speech_script TEXT NOT NULL DEFAULT '',
                svg_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_habit_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                topic_key TEXT NOT NULL DEFAULT '',
                good_action_en TEXT NOT NULL DEFAULT '',
                good_action_hi TEXT NOT NULL DEFAULT '',
                bad_action_en TEXT NOT NULL DEFAULT '',
                bad_action_hi TEXT NOT NULL DEFAULT '',
                moral_tip TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_curiosity_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                item_subtype TEXT NOT NULL DEFAULT 'curiosity',
                topic_tag TEXT NOT NULL DEFAULT '',
                question_prompt TEXT NOT NULL DEFAULT '',
                answer_text TEXT NOT NULL DEFAULT '',
                hint_text TEXT NOT NULL DEFAULT '',
                fun_fact TEXT NOT NULL DEFAULT '',
                extra_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_rhyme_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                language_tag TEXT NOT NULL DEFAULT 'hindi',
                lyrics_lines_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                tune_hint TEXT NOT NULL DEFAULT '',
                audio_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_place_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                place_name TEXT NOT NULL DEFAULT '',
                city_state TEXT NOT NULL DEFAULT '',
                country TEXT NOT NULL DEFAULT 'India',
                fun_fact_hi TEXT NOT NULL DEFAULT '',
                fun_fact_en TEXT NOT NULL DEFAULT '',
                gallery_json JSONB NOT NULL DEFAULT '[]'::jsonb,
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_reading_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                language_tag TEXT NOT NULL DEFAULT 'english',
                curriculum_tier TEXT NOT NULL DEFAULT 'nursery',
                vowel_group TEXT NOT NULL DEFAULT '',
                word TEXT NOT NULL DEFAULT '',
                syllables TEXT NOT NULL DEFAULT '',
                phonetic_tip TEXT NOT NULL DEFAULT '',
                hindi_meaning TEXT NOT NULL DEFAULT '',
                example_sentence TEXT NOT NULL DEFAULT '',
                image_url TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_quote_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                day_number INT NOT NULL DEFAULT 1,
                date_label TEXT NOT NULL DEFAULT '',
                quote_en TEXT NOT NULL DEFAULT '',
                quote_hi TEXT NOT NULL DEFAULT '',
                author TEXT NOT NULL DEFAULT '',
                theme TEXT NOT NULL DEFAULT '',
                kid_takeaway TEXT NOT NULL DEFAULT ''
            );

            CREATE TABLE IF NOT EXISTS kids_media_detail (
                item_id TEXT PRIMARY KEY REFERENCES kids_study_item(id) ON DELETE CASCADE,
                media_subtype TEXT NOT NULL DEFAULT 'video',
                media_url TEXT NOT NULL DEFAULT '',
                config_json JSONB NOT NULL DEFAULT '{}'::jsonb
            );
        ");
    }

    private static async Task SeedMasterTaxonomiesAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            INSERT INTO kids_age_group (id, label, class_label, age_min, age_max, sort_order, is_active) VALUES
                ('age_3_5', '3-5 yrs (Little Explorers)', 'Nursery / LKG', 3, 5, 1, TRUE),
                ('age_5_8', '5-8 yrs (Junior Champs)', 'UKG / Class 1-2', 5, 8, 2, TRUE),
                ('age_8_12', '8-12 yrs (Super Wizards)', 'Class 3-5', 8, 12, 3, TRUE)
            ON CONFLICT (id) DO NOTHING;

            INSERT INTO kids_difficulty (code, label, level_order, badge_color, star_multiplier, is_active) VALUES
                ('easy', 'Easy (Beginner)', 1, '#10B981', 1.0, TRUE),
                ('medium', 'Medium (Explorer)', 2, '#F59E0B', 1.5, TRUE),
                ('hard', 'Hard (Pro Champion)', 3, '#EF4444', 2.0, TRUE)
            ON CONFLICT (code) DO NOTHING;

            INSERT INTO kids_language (code, name, native_label, sort_order, is_active) VALUES
                ('hinglish', 'Hinglish', 'Hindi + English Mix', 1, TRUE),
                ('hi', 'Hindi', 'हिन्दी', 2, TRUE),
                ('en', 'English', 'English', 3, TRUE),
                ('bilingual', 'Bilingual (HI + EN)', 'द्विभाषी (HI + EN)', 4, TRUE)
            ON CONFLICT (code) DO NOTHING;

            INSERT INTO kids_subject (id, code, name_en, name_hi, icon_emoji, color_hex, sort_order, is_active) VALUES
                ('subj_english', 'english', 'English & Phonics', 'अंग्रेज़ी', '🔤', '#3B82F6', 1, TRUE),
                ('subj_hindi', 'hindi', 'Hindi & Varnamala', 'हिन्दी', '🕉️', '#F97316', 2, TRUE),
                ('subj_maths', 'maths', 'Maths & Clock', 'गणित और घड़ी', '🔢', '#8B5CF6', 3, TRUE),
                ('subj_science', 'science', 'Science & Curiosity', 'विज्ञान', '🔬', '#06B6D4', 4, TRUE),
                ('subj_gk', 'gk', 'GK, Calendar & Safari', 'सामान्य ज्ञान', '🌍', '#10B981', 5, TRUE),
                ('subj_art', 'art', 'Drawing & Coloring', 'चित्रकला', '🎨', '#EC4899', 6, TRUE),
                ('subj_moral', 'moral', 'Stories, Habits & Quotes', 'अच्छी आदतें व कहानियाँ', '🌟', '#EAB308', 7, TRUE),
                ('subj_music', 'music', 'Rhymes & Instruments', 'कविता व संगीत', '🎵', '#6366F1', 8, TRUE)
            ON CONFLICT (id) DO NOTHING;

            INSERT INTO kids_category (id, code, name_en, name_hi, subject_id, group_key, icon_emoji, sort_order, is_active) VALUES
                ('cat_animals', 'animals', 'Animals & Birds', 'जानवर और पक्षी', 'subj_gk', 'animals', '🐯', 1, TRUE),
                ('cat_vehicles', 'vehicles', 'Vehicles & Rockets', 'वाहन', 'subj_art', 'draw_vehicles', '🚗', 2, TRUE),
                ('cat_houses', 'houses', 'Houses & Objects', 'घर व वस्तुएँ', 'subj_art', 'draw_houses', '🏠', 3, TRUE),
                ('cat_nature', 'nature', 'Nature, Fruits & Flowers', 'प्रकृति व फल', 'subj_art', 'draw_nature', '🌸', 4, TRUE),
                ('cat_space', 'space', 'Space, Robots & Magic', 'अंतरिक्ष व रोबोट', 'subj_science', 'draw_space_heroes', '🚀', 5, TRUE),
                ('cat_alphabets', 'alphabets', 'A to Z Alphabets', 'वर्णमाला A-Z', 'subj_english', 'alphabets_group', '🔡', 6, TRUE),
                ('cat_varnamala', 'varnamala', 'Hindi Swar & Vyanjan', 'स्वर और व्यंजन', 'subj_hindi', 'varnamala_group', '✍️', 7, TRUE),
                ('cat_counting', 'counting', 'Counting 1-100 & Tables', 'गिनती व पहाड़े', 'subj_maths', 'counting_group', '🧮', 8, TRUE),
                ('cat_weekdays', 'weekdays', 'Weekdays (Sun-Sat)', 'सप्ताह के 7 दिन', 'subj_gk', 'weekdays_group', '📅', 9, TRUE),
                ('cat_months', 'months', '12 Months & Seasons', 'साल के 12 महीने', 'subj_gk', 'months_group', '🗓️', 10, TRUE),
                ('cat_clock', 'clock_time', 'Watch & Time Reading', 'घड़ी और समय', 'subj_maths', 'clock_time_group', '⏰', 11, TRUE),
                ('cat_habits', 'habits', 'Good & Bad Habits', 'अच्छी व बुरी आदतें', 'subj_moral', 'habits_group', '🧼', 12, TRUE),
                ('cat_stories', 'stories', 'Moral Stories', 'नैतिक कहानियाँ', 'subj_moral', 'stories_group', '📖', 13, TRUE),
                ('cat_puzzles', 'puzzles', 'Jigsaw & Brain Puzzles', 'पहेलियाँ', 'subj_gk', 'puzzles_group', '🧩', 14, TRUE),
                ('cat_rhymes', 'rhymes', 'Poems & Balgeet', 'बालगीत', 'subj_music', 'rhymes_group', '🎶', 15, TRUE),
                ('cat_places', 'places', 'India & World Safari', 'प्रसिद्ध स्थान', 'subj_gk', 'places_group', '🏛️', 16, TRUE),
                ('cat_phonics', 'phonics', 'Reading & Vocabulary', 'शब्द व उच्चारण', 'subj_english', 'phonics_group', '📚', 17, TRUE),
                ('cat_quotes', 'quotes', '365 Daily Inspirations', 'दैनिक सुविचार', 'subj_moral', 'quotes_group', '💬', 18, TRUE),
                ('cat_curiosity', 'curiosity', 'Curiosity, Riddles & Roleplay', 'विज्ञान व पहेली', 'subj_science', 'curiosity_group', '🔭', 19, TRUE),
                ('cat_media', 'media', 'Videos, Instruments & Flashcards', 'वीडियो व वाद्ययंत्र', 'subj_music', 'media_group', '🎬', 20, TRUE)
            ON CONFLICT (id) DO NOTHING;

            INSERT INTO kids_course (id, code, title_en, title_hi, description, subject_id, category_id, age_group_id, difficulty, language_code, cover_emoji, sort_order, is_active) VALUES
                ('course_lkg_foundation', 'lkg_foundation', 'Nursery & LKG Foundation Pack', 'नर्सरी व एलकेजी शुरुआत', 'ABC, Swar-Vyanjan, 1-20 Counting, Weekdays & Good Habits.', 'subj_english', 'cat_alphabets', 'age_3_5', 'easy', 'bilingual', '🎒', 1, TRUE),
                ('course_class1_time_cal', 'class1_time_cal', 'Class 1 Time & Calendar Mastery', 'घड़ी और कैलेंडर मास्टरी', 'Sunday-Saturday, 12 Months, and Watch Concept to Exact AM/PM!', 'subj_maths', 'cat_clock', 'age_5_8', 'medium', 'bilingual', '⏰', 2, TRUE),
                ('course_junior_artist_100', 'junior_artist_100', 'Junior Artist — 100 Sketches', '100 ड्राइंग व रंग भराई कोर्स', 'AI-guided bucket fill, brush coloring & blank free drawing challenges.', 'subj_art', 'cat_houses', 'age_3_5', 'easy', 'hinglish', '🎨', 3, TRUE)
            ON CONFLICT (id) DO NOTHING;

            INSERT INTO kids_tag (id, slug, label, tag_group, color_hex, is_active) VALUES
                ('tag_animals', 'animals', 'Animals', 'theme', '#F59E0B', TRUE),
                ('tag_morning', 'morning', 'Morning Routine', 'habit', '#10B981', TRUE),
                ('tag_bilingual', 'bilingual', 'Hindi + English', 'language', '#3B82F6', TRUE),
                ('tag_clock', 'clock', 'Clock & Time', 'skill', '#8B5CF6', TRUE),
                ('tag_calendar', 'calendar', 'Week & Months', 'skill', '#06B6D4', TRUE),
                ('tag_drawing', 'drawing', 'Drawing & Color', 'skill', '#EC4899', TRUE),
                ('tag_moral', 'moral', 'Moral Story', 'theme', '#EAB308', TRUE),
                ('tag_india', 'india', 'India Culture', 'theme', '#F97316', TRUE),
                ('tag_science', 'science', 'Science Why?', 'theme', '#14B8A6', TRUE),
                ('tag_beginner', 'beginner', 'Beginner Friendly', 'level', '#22C55E', TRUE)
            ON CONFLICT (id) DO NOTHING;
        ");
    }

    private static async Task BackfillLegacyCatalogAsync(IDbConnection db)
    {
        var hasLegacy = await db.ExecuteScalarAsync<bool>(
            "SELECT to_regclass('public.kids_learning_resource') IS NOT NULL");
        if (!hasLegacy) return;

        var legacyRows = (await db.QueryAsync<dynamic>("SELECT * FROM kids_learning_resource ORDER BY sort_order ASC")).ToList();
        foreach (var r in legacyRows)
        {
            string id = (string)r.id;
            string rtype = ((string?)r.resource_type ?? "question").Trim().ToLowerInvariant();
            string catRaw = ((string?)r.category ?? "GK").Trim();
            string diff = (((string?)r.difficulty ?? "easy").Trim().ToLowerInvariant()) switch
            {
                "medium" or "medium_quarter" => "medium",
                "hard" or "high" => "hard",
                _ => "easy"
            };
            string lang = (((string?)r.language ?? "hinglish").Trim().ToLowerInvariant()) switch
            {
                "hindi" or "hi" => "hi",
                "english" or "en" => "en",
                "bilingual" => "bilingual",
                _ => "hinglish"
            };
            int ageMin = (int)(r.age_min ?? 3);
            int ageMax = (int)(r.age_max ?? 12);
            string ageGroupId = ageMax <= 5 ? "age_3_5" : (ageMin >= 8 ? "age_8_12" : "age_5_8");
            var (itemType, detailTable, subjectId, categoryId) = ResolveMapping(rtype, catRaw);
            string groupKey = (string?)r.group_key ?? "";
            string groupName = (string?)r.group_name ?? "";
            string title = (string?)r.title ?? id;
            string emoji = (string?)r.emoji ?? "🌟";
            string hintPersona = (string?)r.ai_persona_hint ?? "";
            string worldTag = (string?)r.world_tag ?? "general";
            int rewardStars = (int)(r.reward_stars ?? 3);
            int sortOrder = (int)(r.sort_order ?? 10);
            bool isActive = (bool)(r.is_active ?? true);

            await db.ExecuteAsync(@"
                INSERT INTO kids_study_item
                    (id, item_type, detail_table, subject_id, category_id, age_group_id, age_min, age_max,
                     difficulty, language_code, group_key, group_name, title_en, title_hi, emoji,
                     ai_persona_hint, world_tag, reward_stars, sort_order, is_active)
                VALUES
                    (@Id, @ItemType, @DetailTable, @SubjectId, @CategoryId, @AgeGroupId, @AgeMin, @AgeMax,
                     @Difficulty, @LanguageCode, @GroupKey, @GroupName, @Title, @TitleHi, @Emoji,
                     @HintPersona, @WorldTag, @RewardStars, @SortOrder, @IsActive)
                ON CONFLICT (id) DO NOTHING;",
                new
                {
                    Id = id,
                    ItemType = itemType,
                    DetailTable = detailTable,
                    SubjectId = subjectId,
                    CategoryId = categoryId,
                    AgeGroupId = ageGroupId,
                    AgeMin = ageMin,
                    AgeMax = ageMax,
                    Difficulty = diff,
                    LanguageCode = lang,
                    GroupKey = groupKey,
                    GroupName = groupName,
                    Title = title,
                    TitleHi = "",
                    Emoji = emoji,
                    HintPersona = hintPersona,
                    WorldTag = worldTag,
                    RewardStars = rewardStars,
                    SortOrder = sortOrder,
                    IsActive = isActive
                });

            await InsertDetailFromLegacyAsync(db, r, itemType, detailTable);
        }
    }

    private static (string itemType, string detailTable, string subjectId, string categoryId) ResolveMapping(string rtype, string catRaw)
    {
        var c = catRaw.ToLowerInvariant();
        return rtype switch
        {
            "story" => ("story", "kids_story_detail", "subj_moral", "cat_stories"),
            "puzzle" => ("puzzle", "kids_puzzle_detail", c.Contains("clock") ? "subj_maths" : "subj_gk", "cat_puzzles"),
            "alphabet" => ("alphabet", "kids_alphabet_detail", "subj_english", "cat_alphabets"),
            "varnamala" => ("varnamala", "kids_varnamala_detail", "subj_hindi", "cat_varnamala"),
            "counting" => ("counting", "kids_counting_detail", "subj_maths", "cat_counting"),
            "weekdays" => ("calendar", "kids_calendar_detail", "subj_gk", "cat_weekdays"),
            "months" => ("calendar", "kids_calendar_detail", "subj_gk", "cat_months"),
            "clock_time" => ("clock_lesson", "kids_clock_detail", "subj_maths", "cat_clock"),
            "quest" or "mystery_box" => ("media", "kids_media_detail", "subj_gk", "cat_media"),
            _ => ("quiz", "kids_quiz_detail", c.Contains("math") || c.Contains("clock") ? "subj_maths" : (c.Contains("science") ? "subj_science" : "subj_gk"), c.Contains("clock") ? "cat_clock" : "cat_animals"),
        };
    }

    private static async Task InsertDetailFromLegacyAsync(IDbConnection db, dynamic r, string itemType, string detailTable)
    {
        string id = (string)r.id;
        string prompt = (string?)r.prompt_text ?? "";
        string optionsJson = r.options_json?.ToString() ?? "[]";
        string optImgJson = r.option_images_json?.ToString() ?? "[]";
        string accJson = r.accepted_answers_json?.ToString() ?? "[]";
        string puzzleCfg = r.puzzle_config_json?.ToString() ?? "{}";
        string screensJson = r.screens_json?.ToString() ?? "[]";
        int corrIdx = (int)(r.correct_index ?? 0);
        string hint = (string?)r.hint_text ?? "";
        string expl = (string?)r.explanation ?? "";
        string storyContent = (string?)r.story_content ?? "";
        string moral = (string?)r.moral_text ?? "";
        string imageUrl = (string?)r.image_url ?? "";
        string title = (string?)r.title ?? id;

        if (detailTable == "kids_quiz_detail")
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_quiz_detail (item_id, question_text, options_json, option_images_json, correct_index, accepted_answers_json, explanation, hint_text, image_url)
                VALUES (@Id, @Prompt, @Opts::jsonb, @OptImgs::jsonb, @CorrIdx, @Acc::jsonb, @Expl, @Hint, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Prompt = prompt, Opts = optionsJson, OptImgs = optImgJson, CorrIdx = corrIdx, Acc = accJson, Expl = expl, Hint = hint, Img = imageUrl });
        }
        else if (detailTable == "kids_puzzle_detail")
        {
            string ptype = puzzleCfg.Contains("set_clock") ? "set_clock" : (puzzleCfg.Contains("order") ? "order_sequence" : "jigsaw");
            await db.ExecuteAsync(@"
                INSERT INTO kids_puzzle_detail (item_id, puzzle_type, prompt_text, config_json, hint_text, explanation, image_url)
                VALUES (@Id, @Ptype, @Prompt, @Cfg::jsonb, @Hint, @Expl, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Ptype = ptype, Prompt = prompt, Cfg = puzzleCfg, Hint = hint, Expl = expl, Img = imageUrl });
        }
        else if (detailTable == "kids_story_detail")
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_story_detail (item_id, moral_text, cover_image_url, summary_text)
                VALUES (@Id, @Moral, @Img, @Content)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Moral = moral, Img = imageUrl, Content = storyContent });
            await db.ExecuteAsync(@"
                INSERT INTO kids_story_scene (id, story_item_id, scene_order, scene_title, narration_hi, scene_image_url)
                VALUES (@Sid, @Id, 1, @Title, @Content, @Img)
                ON CONFLICT (id) DO NOTHING;",
                new { Sid = $"{id}_sc1", Id = id, Title = title, Content = string.IsNullOrWhiteSpace(storyContent) ? prompt : storyContent, Img = imageUrl });
        }
        else if (detailTable == "kids_alphabet_detail")
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_alphabet_detail (item_id, letter, word_en, example_sentence, image_url)
                VALUES (@Id, @Letter, @Word, @Expl, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Letter = title.Length > 0 ? title[..1] : "A", Word = prompt, Expl = expl, Img = imageUrl });
        }
        else if (detailTable == "kids_varnamala_detail")
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_varnamala_detail (item_id, letter, word_hi, pronunciation_tip, image_url)
                VALUES (@Id, @Letter, @Prompt, @Expl, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Letter = title.Length > 0 ? title[..1] : "अ", Prompt = prompt, Expl = expl, Img = imageUrl });
        }
        else if (detailTable == "kids_counting_detail")
        {
            int numVal = int.TryParse(new string(title.Where(char.IsDigit).ToArray()), out var nv) ? nv : (int)(r.sort_order ?? 1);
            await db.ExecuteAsync(@"
                INSERT INTO kids_counting_detail (item_id, num_value, word_en, word_hi)
                VALUES (@Id, @Num, @Prompt, @Expl)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Num = numVal, Prompt = prompt, Expl = expl });
        }
        else if (detailTable == "kids_calendar_detail")
        {
            string kind = ((string?)r.resource_type ?? "") == "months" ? "month" : "weekday";
            using var cfg = JsonDocument.Parse(string.IsNullOrWhiteSpace(puzzleCfg) ? "{}" : puzzleCfg);
            var root = cfg.RootElement;
            string JStr(string k, string fb = "") => root.TryGetProperty(k, out var v) ? (v.ValueKind == JsonValueKind.String ? v.GetString() ?? fb : v.ToString()) : fb;
            int JInt(string k, int fb = 1) => root.TryGetProperty(k, out var v) && v.ValueKind == JsonValueKind.Number && v.TryGetInt32(out var iv) ? iv : (int.TryParse(JStr(k), out var pv) ? pv : fb);
            await db.ExecuteAsync(@"
                INSERT INTO kids_calendar_detail (item_id, calendar_kind, order_no, name_en, name_hi, roman, spelling, days_count, season, tip, image_url)
                VALUES (@Id, @Kind, @OrderNo, @En, @Hi, @Roman, @Spell, @Days, @Season, @Tip, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new
                {
                    Id = id,
                    Kind = kind,
                    OrderNo = JInt("order", (int)(r.sort_order ?? 1)),
                    En = JStr("english", title),
                    Hi = JStr("hindi"),
                    Roman = JStr("roman"),
                    Spell = JStr("spelling"),
                    Days = JStr("days"),
                    Season = JStr("season"),
                    Tip = expl,
                    Img = imageUrl
                });
        }
        else if (detailTable == "kids_clock_detail")
        {
            using var cfg = JsonDocument.Parse(string.IsNullOrWhiteSpace(puzzleCfg) ? "{}" : puzzleCfg);
            var root = cfg.RootElement;
            string JStr(string k, string fb = "") => root.TryGetProperty(k, out var v) ? (v.ValueKind == JsonValueKind.String ? v.GetString() ?? fb : v.ToString()) : fb;
            int JInt(string k, int fb = 0) => root.TryGetProperty(k, out var v) && v.ValueKind == JsonValueKind.Number && v.TryGetInt32(out var iv) ? iv : (int.TryParse(JStr(k), out var pv) ? pv : fb);
            await db.ExecuteAsync(@"
                INSERT INTO kids_clock_detail (item_id, stage_level, hour, minute, show_seconds, rule_hi, speech_script, svg_url)
                VALUES (@Id, @Lvl, @Hr, @Min, @Sec, @Rule, @Speech, @Img)
                ON CONFLICT (item_id) DO NOTHING;",
                new
                {
                    Id = id,
                    Lvl = JStr("level", "concept"),
                    Hr = JInt("hour", 3),
                    Min = JInt("minute", 0),
                    Sec = root.TryGetProperty("show_seconds", out var sc) && sc.ValueKind == JsonValueKind.True,
                    Rule = hint,
                    Speech = expl,
                    Img = imageUrl
                });
        }
        else
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_media_detail (item_id, media_subtype, media_url, config_json)
                VALUES (@Id, @Sub, @Img, @Cfg::jsonb)
                ON CONFLICT (item_id) DO NOTHING;",
                new { Id = id, Sub = ((string?)r.resource_type ?? "mystery_box"), Img = imageUrl, Cfg = screensJson });
        }
    }

    private static async Task DropLegacyGenericTablesAsync(IDbConnection db)
    {
        // Drop obsolete generic & unused legacy tables so only typed/active tables remain
        await db.ExecuteAsync(@"
            DROP TABLE IF EXISTS learning_content_tag CASCADE;
            DROP TABLE IF EXISTS learning_content CASCADE;
            DROP TABLE IF EXISTS learning_subject CASCADE;
            DROP TABLE IF EXISTS learning_subjects CASCADE;
            DROP TABLE IF EXISTS learning_tag CASCADE;
            DROP TABLE IF EXISTS learning_tags CASCADE;
            DROP TABLE IF EXISTS learning_catalog_meta CASCADE;
            DROP TABLE IF EXISTS learning_taxonomy_item CASCADE;
            DROP TABLE IF EXISTS kids_learning_resource CASCADE;
            DROP TABLE IF EXISTS curriculum_embeddings CASCADE;
            DROP TABLE IF EXISTS memory_embeddings CASCADE;
            DROP TABLE IF EXISTS system_error_log CASCADE;
            DROP TABLE IF EXISTS wallet CASCADE;
            DROP TABLE IF EXISTS ai_settings CASCADE;
            DROP TABLE IF EXISTS tenant_user_mapping CASCADE;
        ");
    }

    internal static async Task<string> ComputeKidsVersionAsync(IDbConnection db)
    {
        var s = await db.QuerySingleAsync<dynamic>(@"
            SELECT
                COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS max_epoch,
                COUNT(*)::int AS total_count,
                COALESCE(SUM(CASE WHEN is_active THEN 1 ELSE 0 END), 0)::int AS active_count
            FROM kids_study_item");
        var k = await db.QuerySingleAsync<dynamic>(@"
            SELECT COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS k_epoch, COUNT(*)::int AS k_cnt
            FROM kids_keyword_route WHERE is_active = TRUE");
        var n = await db.QuerySingleAsync<dynamic>(@"
            SELECT COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS max_epoch, COUNT(*)::int AS total_count
            FROM kids_notification");
        return $"kt_{s.max_epoch}_{s.total_count}_{s.active_count}_{k.k_epoch}_{k.k_cnt}_{n.max_epoch}_{n.total_count}";
    }

    private static async Task EnsureVarnamalaGroupsAndTrueFalseAsync(IDbConnection db)
    {
        // Fix अ..अः (varn_01..varn_13) so Swar & Vyanjan filter cleanly
        await db.ExecuteAsync(@"
            UPDATE kids_varnamala_detail SET group_kind = 'Swar'
            WHERE item_id IN ('varn_01','varn_02','varn_03','varn_04','varn_05','varn_06','varn_07','varn_08','varn_09','varn_10','varn_11','varn_12','varn_13')
              AND LOWER(COALESCE(group_kind,'')) <> 'swar';");

        var tfCount = await db.ExecuteScalarAsync<int>(
            "SELECT COUNT(*)::int FROM kids_quiz_detail WHERE jsonb_array_length(options_json::jsonb) = 2");
        if (tfCount < 20)
        {
            var tfItems = new[]
            {
                ("tf_01", "Sun rises in the East", "Sahi ya Galat: Suraj poorab (East) disha se ugta hai?", 0, "Shabash! Sahi hai — Suraj hamesha East (Poorab) se ugta hai!"),
                ("tf_02", "Elephant is smaller than an Ant", "Sahi ya Galat: Haathi ek cheenti (ant) se chhota hota hai?", 1, "Galat! Haathi toh zameen par sabse bada jaanwar hota hai!"),
                ("tf_03", "Rainbow has 7 colors", "Sahi ya Galat: Indradhanush (Rainbow) mein 7 rang hote hain?", 0, "Bilkul Sahi! VIBGYOR ke 7 pyare rang!"),
                ("tf_04", "Fish can breathe underwater", "Sahi ya Galat: Machhli paani ke andar apne gills se saans leti hai?", 0, "Sahi jawab! Machhli paani mein hi rehti hai!"),
                ("tf_05", "Square has 5 sides", "Sahi ya Galat: Square (Chaukona) ki 5 sides hoti hain?", 1, "Galat! Square ki sirf 4 barabar sides hoti hain!"),
                ("tf_06", "Milk gives us strong bones", "Sahi ya Galat: Doodh peene se hamari haddiyan mazboot hoti hain?", 0, "Bilkul Sahi! Doodh mein calcium hota hai!"),
                ("tf_07", "Moon is bigger than the Sun", "Sahi ya Galat: Chaand Suraj se bada hota hai?", 1, "Galat! Suraj Chaand se bahut bada hai — Chaand bas paas hai isliye bada dikhta hai!"),
                ("tf_08", "Trees give us Oxygen", "Sahi ya Galat: Ped-paudhe humein saans lene ke liye Oxygen dete hain?", 0, "Bilkul Sahi! Isliye humein zyada ped lagane chahiye!"),
                ("tf_09", "A week has 7 days", "Sahi ya Galat: Ek hafte (week) mein 7 din hote hain?", 0, "Shabash! Sunday se Saturday tak 7 din hote hain!"),
                ("tf_10", "Ice is hot like fire", "Sahi ya Galat: Barf (Ice) aag ki tarah garam hoti hai?", 1, "Galat! Barf toh thandi hoti hai!"),
                ("tf_11", "Lion is called King of Jungle", "Sahi ya Galat: Sher ko Jungle ka Raja kaha jata hai?", 0, "Bilkul Sahi! Roar! Sher jungle ka raja hota hai!"),
                ("tf_12", "Humans have 3 eyes", "Sahi ya Galat: Insanon ki 3 aankhein hoti hain?", 1, "Galat! Hamari 2 pyari aankhein hoti hain!"),
                ("tf_13", "Brushing teeth daily is a good habit", "Sahi ya Galat: Roz subah-shaam daant saaf karna achhi aadat hai?", 0, "Shabash! Roz brush karne se daant chamakte hain!"),
                ("tf_14", "Birds fly with their wings", "Sahi ya Galat: Chidiya apne pankhon (wings) se udti hai?", 0, "Bilkul Sahi! Pankh chidiya ko udne mein madad karte hain!"),
                ("tf_15", "2 + 2 equals 5", "Sahi ya Galat: 2 aur 2 jodne par 5 hota hai?", 1, "Galat! 2 + 2 = 4 hota hai champ!"),
                ("tf_16", "Earth is round like a ball", "Sahi ya Galat: Hamari Prithvi (Earth) ek ball ki tarah gol hai?", 0, "Sahi jawab! Prithvi gol hai!"),
                ("tf_17", "Peacock is India's national bird", "Sahi ya Galat: Mor (Peacock) Bharat ka rashtriya pakshi hai?", 0, "Bilkul Sahi! Mor bahut sundar naachta hai!"),
                ("tf_18", "Bananas are blue in color", "Sahi ya Galat: Paka hua Kela (Banana) neele rang ka hota hai?", 1, "Galat! Paka hua kela peele (Yellow) rang ka hota hai!"),
                ("tf_19", "Red traffic light means Stop", "Sahi ya Galat: Traffic signal ki Laal batti (Red light) ka matlab rukna hota hai?", 0, "Shabash! Red = Stop, Yellow = Wait, Green = Go!"),
                ("tf_20", "1 year has 12 months", "Sahi ya Galat: Ek saal mein 12 mahine hote hain?", 0, "Bilkul Sahi! January se December tak 12 mahine hote hain!")
            };
            int order = 900;
            foreach (var (id, titleEn, qText, correctIdx, expl) in tfItems)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO kids_study_item
                        (id, item_type, detail_table, subject_id, category_id, age_group_id, age_min, age_max, difficulty, language_code, group_key, group_name, title_en, title_hi, emoji, reward_stars, sort_order, is_active)
                    VALUES
                        (@Id, 'quiz', 'kids_quiz_detail', 'subj_gk', 'cat_curiosity', 'age_3_5', 3, 12, 'easy', 'hinglish', 'true_false', 'True or False (Sahi/Galat)', @En, '', '⚖️', 3, @Sort, TRUE)
                    ON CONFLICT (id) DO NOTHING;",
                    new { Id = id, En = titleEn, Sort = order++ });
                await db.ExecuteAsync(@"
                    INSERT INTO kids_quiz_detail
                        (item_id, question_text, options_json, option_images_json, correct_index, accepted_answers_json, explanation, hint_text, image_url)
                    VALUES
                        (@Id, @QText, '[""Sahi (True)"",""Galat (False)""]'::jsonb, '[]'::jsonb, @CIdx, '[]'::jsonb, @Expl, 'Dhyan se socho — Sahi hai ya Galat?', '')
                    ON CONFLICT (item_id) DO NOTHING;",
                    new { Id = id, QText = qText, CIdx = correctIdx, Expl = expl });
            }
        }
    }
}

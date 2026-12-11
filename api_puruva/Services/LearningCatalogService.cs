using System.Data;
using Dapper;

namespace ApiPuruva.Services;

public static class LearningCatalogService
{
    public static async Task EnsureCatalogTablesAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS learning_subjects (
                id VARCHAR(64) PRIMARY KEY,
                name VARCHAR(120) NOT NULL,
                icon VARCHAR(32) NULL,
                display_order INT NOT NULL DEFAULT 0,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                created_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS learning_tags (
                id VARCHAR(64) PRIMARY KEY,
                slug VARCHAR(64) UNIQUE NOT NULL,
                name VARCHAR(120) NOT NULL,
                color VARCHAR(32) NULL DEFAULT '#4F46E5',
                created_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS learning_catalog_meta (
                id INT PRIMARY KEY DEFAULT 1,
                catalog_version BIGINT NOT NULL DEFAULT 1,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );
            INSERT INTO learning_catalog_meta (id, catalog_version) VALUES (1, 1) ON CONFLICT (id) DO NOTHING;

            CREATE TABLE IF NOT EXISTS learning_content (
                id VARCHAR(100) PRIMARY KEY,
                title VARCHAR(255) NOT NULL,
                subject_id VARCHAR(64) NOT NULL REFERENCES learning_subjects(id),
                topic VARCHAR(120) NULL,
                activity_type VARCHAR(48) NOT NULL,
                age_min INT NOT NULL DEFAULT 3,
                age_max INT NOT NULL DEFAULT 12,
                class_level VARCHAR(64) NULL,
                languages TEXT[] NOT NULL DEFAULT ARRAY['hinglish','english','hindi'],
                difficulty VARCHAR(32) NOT NULL DEFAULT 'easy',
                status VARCHAR(32) NOT NULL DEFAULT 'published',
                ownership VARCHAR(32) NOT NULL DEFAULT 'admin',
                content_version INT NOT NULL DEFAULT 1,
                payload JSONB NOT NULL DEFAULT '{}'::jsonb,
                created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS learning_content_tag (
                content_id VARCHAR(100) NOT NULL REFERENCES learning_content(id) ON DELETE CASCADE,
                tag_id VARCHAR(64) NOT NULL REFERENCES learning_tags(id) ON DELETE CASCADE,
                PRIMARY KEY (content_id, tag_id)
            );
            CREATE INDEX IF NOT EXISTS idx_learning_content_subject ON learning_content(subject_id, status);
        ");

        var subCount = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM learning_subjects");
        if (subCount == 0)
        {
            await db.ExecuteAsync(@"
                INSERT INTO learning_subjects (id, name, icon, display_order) VALUES
                ('hindi', 'Hindi', 'अ', 1),
                ('english', 'English', 'A', 2),
                ('math', 'Mathematics', '123', 3),
                ('science', 'Science', '🔬', 4),
                ('social_science', 'Social Science', '🌍', 5)
                ON CONFLICT (id) DO NOTHING;
            ");
        }
    }

    public static async Task<long> BumpCatalogVersionAsync(IDbConnection db)
    {
        return await db.ExecuteScalarAsync<long>(@"
            UPDATE learning_catalog_meta
            SET catalog_version = catalog_version + 1, updated_at = now()
            WHERE id = 1
            RETURNING catalog_version");
    }

    public static async Task<int> MigrateLegacyResourcesAsync(IDbConnection db)
    {
        await EnsureCatalogTablesAsync(db);
        var migrated = await db.ExecuteAsync(@"
            INSERT INTO learning_content (
                id, title, subject_id, topic, activity_type, age_min, age_max,
                class_level, difficulty, status, ownership, payload, updated_at
            )
            SELECT
                r.id,
                COALESCE(NULLIF(r.title, ''), r.id),
                CASE
                    WHEN LOWER(COALESCE(r.category, '')) LIKE '%hindi%' OR LOWER(COALESCE(r.language, '')) = 'hindi' THEN 'hindi'
                    WHEN LOWER(COALESCE(r.category, '')) LIKE '%math%' OR LOWER(COALESCE(r.category, '')) LIKE '%number%' THEN 'math'
                    WHEN LOWER(COALESCE(r.category, '')) LIKE '%science%' OR LOWER(COALESCE(r.category, '')) LIKE '%flower%' OR LOWER(COALESCE(r.category, '')) LIKE '%animal%' THEN 'science'
                    WHEN LOWER(COALESCE(r.category, '')) LIKE '%social%' OR LOWER(COALESCE(r.category, '')) LIKE '%india%' THEN 'social_science'
                    ELSE 'english'
                END,
                r.category,
                COALESCE(NULLIF(r.type, ''), 'flashcard'),
                COALESCE(r.age_min, 3),
                COALESCE(r.age_max, 12),
                r.class_level,
                COALESCE(NULLIF(r.difficulty, ''), 'easy'),
                CASE WHEN COALESCE(r.is_active, TRUE) THEN 'published' ELSE 'draft' END,
                'admin',
                jsonb_build_object(
                    'question', r.question_text,
                    'image_url', r.image_url,
                    'options', r.options_json,
                    'correct_answer', r.correct_answer,
                    'hint', r.hint,
                    'explanation', r.explanation
                ),
                now()
            FROM kids_resource r
            ON CONFLICT (id) DO NOTHING;");

        if (migrated > 0)
        {
            await BumpCatalogVersionAsync(db);
        }
        return migrated;
    }
}

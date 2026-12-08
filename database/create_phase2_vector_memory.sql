-- Phase 2: Scalable Vector Memory, Curriculum Embeddings & Kids Learning Progress
-- Requires PostgreSQL 16+ (with pgvector when available; falls back gracefully if extension not installed)

-- Enable pgvector if available on the Postgres server
DO $$
BEGIN
    CREATE EXTENSION IF NOT EXISTS vector;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'pgvector extension not available on this host; skipping vector extension.';
END $$;

-- 1. Persistent Kids Learning Progress (survives across all voice & 3D sessions)
CREATE TABLE IF NOT EXISTS kids_learning_progress (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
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
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(user_id)
);

CREATE INDEX IF NOT EXISTS idx_kids_progress_user ON kids_learning_progress(user_id);

-- 2. Semantic Memory & Curriculum Index (supports JSONB fallback + pgvector)
CREATE TABLE IF NOT EXISTS memory_embeddings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    persona_id TEXT NOT NULL,
    app_type TEXT NOT NULL DEFAULT 'calling_adult',
    content TEXT NOT NULL,
    embedding_json JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_memory_embeddings_user_persona ON memory_embeddings(user_id, persona_id, created_at DESC);

CREATE TABLE IF NOT EXISTS curriculum_embeddings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    topic_id TEXT NOT NULL UNIQUE,
    subject TEXT NOT NULL,
    age_band TEXT NOT NULL DEFAULT '5-8',
    language TEXT NOT NULL DEFAULT 'hinglish',
    content TEXT NOT NULL,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    embedding_json JSONB,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_curriculum_subject_age ON curriculum_embeddings(subject, age_band);

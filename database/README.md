# Puruva Kids & Voice AI Database Schema

## Canonical Schema File
- [`schema.sql`](./schema.sql): Complete PostgreSQL 16 + `pgvector` schema exported from the live verified database (`CREATE EXTENSION`, `CREATE TABLE`, constraints, and HNSW / B-Tree / GIN indexes across all runtime tables).

## Key Table Groups
1. **3-Layer Typed Kids Curriculum (`kids_*`):**
   - Master lookups: `kids_subject`, `kids_category`, `kids_age_group`, `kids_difficulty`, `kids_course`, `kids_language`, `kids_tag`, `kids_adventure_world`
   - Common envelope & routing: `kids_study_item`, `kids_content_tag_map`, `kids_course_item`, `kids_keyword_route`
   - Typed domain detail tables: `kids_alphabet_detail`, `kids_varnamala_detail`, `kids_counting_detail`, `kids_maths_table_detail`, `kids_calendar_detail`, `kids_clock_detail`, `kids_habit_detail`, `kids_puzzle_detail`, `kids_quiz_detail`, `kids_story_detail` + `kids_story_scene`, `kids_drawing_detail` + `kids_drawing_region` + `kids_drawing_submission`, `kids_rhyme_detail`, `kids_curiosity_detail`, `kids_place_detail`, `kids_reading_detail`, `kids_quote_detail`, `kids_media_detail`, `kids_mystery_boxes` + `kids_user_mystery_claims`, `kids_greeting_template` + `kids_greeting_translation`
2. **Unified Kids Timeline & AI Memory (`ai_*`):**
   - `ai_call_message`: Single unified timeline store for Voice transcripts, Bottom Sheets, Chat messages, Study Cards, Drawings, Stories, Rewards, and Admin pushes (`source`, `msg_type`, `payload_json`, `stars_delta`, telemetry).
   - `ai_user_memory` & `ai_conversation_memory` (`vector(384)`): Cross-session memory & semantic turn retrieval.
   - `ai_answer_cache` (`vector(384)` + Redis L1): Semantic answer cache.
   - `ai_knowledge_chunk` / `kids_knowledge_vectors` (`vector(384)`): Domain RAG vector chunks.
3. **Auth, Sessions & Observability:**
   - `app_user`, `user_presence`, `call_session`, `call_event`, `system_error_logs`, `admin_audit_logs`.

## Applying Manually
```bash
psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f database/schema.sql
```
*(Note: The .NET API startup seeder also applies typed migrations & seed data idempotently via `KidsTypedSchemaSeeder` and `AiCallsSchemaAndHelpers`.)*

--
-- PostgreSQL database dump
--


-- Dumped from database version 16.16 (Debian 16.16-1.pgdg12+1)
-- Dumped by pg_dump version 16.16 (Debian 16.16-1.pgdg12+1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: vector; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA public;


--
-- Name: EXTENSION vector; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION vector IS 'vector data type and ivfflat and hnsw access methods';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: admin_audit_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.admin_audit_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    actor character varying(120) DEFAULT 'admin'::character varying NOT NULL,
    action character varying(80) NOT NULL,
    target_type character varying(60) NOT NULL,
    target_id character varying(160) DEFAULT ''::character varying NOT NULL,
    details text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_answer_cache; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_answer_cache (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    scope_hash character varying(128) NOT NULL,
    question_norm text NOT NULL,
    question_hash character varying(64) NOT NULL,
    question_embedding public.vector(384) NOT NULL,
    answer_text text NOT NULL,
    source_ids text[] DEFAULT ARRAY[]::text[],
    content_version character varying(80) DEFAULT ''::character varying,
    model character varying(80) DEFAULT ''::character varying,
    hits integer DEFAULT 0 NOT NULL,
    quality character varying(20) DEFAULT 'auto'::character varying NOT NULL,
    last_hit_at timestamp with time zone,
    expires_at timestamp with time zone DEFAULT (now() + '7 days'::interval) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_call_learning_report; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_call_learning_report (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_session_id character varying(100) NOT NULL,
    caller_id character varying(100) DEFAULT ''::character varying NOT NULL,
    duration_seconds integer DEFAULT 0 NOT NULL,
    duration_formatted character varying(50) DEFAULT ''::character varying NOT NULL,
    curriculum_tier character varying(50) DEFAULT 'primary'::character varying NOT NULL,
    stars_earned integer DEFAULT 0 NOT NULL,
    words_learned jsonb DEFAULT '[]'::jsonb NOT NULL,
    topics_explored jsonb DEFAULT '[]'::jsonb NOT NULL,
    parent_tip text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    child_name character varying(200) DEFAULT ''::character varying
);


--
-- Name: ai_call_message; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_call_message (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_session_id uuid,
    user_id uuid NOT NULL,
    persona_id character varying(100) NOT NULL,
    role character varying(20) NOT NULL,
    content text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    input_tokens integer DEFAULT 0,
    output_tokens integer DEFAULT 0,
    temperature double precision DEFAULT 0.4,
    accuracy integer DEFAULT 95,
    tool_name character varying(128),
    request_payload text,
    response_payload text,
    agent_task character varying(128),
    tool_args text,
    tool_result text,
    tool_reason text,
    rag_used boolean DEFAULT false,
    embedding_info text,
    cache_hit boolean DEFAULT false,
    tools_offered text,
    tools_called text,
    memory_hits integer DEFAULT 0,
    ctx_tokens integer DEFAULT 0,
    source character varying(20) DEFAULT 'voice'::character varying NOT NULL,
    msg_type character varying(40) DEFAULT 'text'::character varying NOT NULL,
    payload_json jsonb,
    stars_delta integer DEFAULT 0 NOT NULL
);


--
-- Name: ai_call_rating; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_call_rating (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_session_id uuid NOT NULL,
    user_id uuid NOT NULL,
    persona_id character varying(100) NOT NULL,
    rating integer NOT NULL,
    takeaways text DEFAULT ''::text NOT NULL,
    feedback text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT ai_call_rating_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: ai_call_structured_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_call_structured_data (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_session_id uuid NOT NULL,
    user_id uuid NOT NULL,
    persona_id character varying(100) NOT NULL,
    data_type character varying(50) NOT NULL,
    structured_json jsonb NOT NULL,
    summary text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: ai_campaign; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_campaign (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(200),
    status character varying(40) DEFAULT 'draft'::character varying,
    telephony_provider character varying(50) DEFAULT 'livekit'::character varying,
    created_at timestamp with time zone DEFAULT now(),
    persona_id character varying(128),
    title character varying(200) DEFAULT ''::character varying NOT NULL,
    campaign_type character varying(50) DEFAULT 'general'::character varying NOT NULL,
    custom_prompt text DEFAULT ''::text NOT NULL,
    custom_questions jsonb DEFAULT '[]'::jsonb NOT NULL
);


--
-- Name: ai_campaign_lead; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_campaign_lead (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    campaign_id uuid NOT NULL,
    phone_number character varying(50) NOT NULL,
    recipient_name character varying(150) DEFAULT ''::character varying NOT NULL,
    status character varying(50) DEFAULT 'pending'::character varying NOT NULL,
    call_session_id uuid,
    duration_seconds integer DEFAULT 0 NOT NULL,
    extracted_responses jsonb DEFAULT '{}'::jsonb NOT NULL,
    call_summary text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: ai_conversation_memory; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_conversation_memory (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    persona_id character varying(100) DEFAULT 'persona_role_kids_learning'::character varying NOT NULL,
    session_key character varying(120),
    kind character varying(32) DEFAULT 'fact'::character varying NOT NULL,
    text text NOT NULL,
    text_hash character varying(64) NOT NULL,
    embedding public.vector(384) NOT NULL,
    embedding_model character varying(80) DEFAULT 'gemini-embedding-001'::character varying,
    importance double precision DEFAULT 0.5 NOT NULL,
    confidence double precision DEFAULT 0.7 NOT NULL,
    access_count integer DEFAULT 0 NOT NULL,
    last_accessed_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone DEFAULT (now() + '90 days'::interval) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_godot_event; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_godot_event (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_session_id character varying(100),
    user_id uuid,
    event_type character varying(50) NOT NULL,
    event_data jsonb NOT NULL,
    response_speech text,
    response_action jsonb,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: ai_persona_config; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_persona_config (
    id character varying(100) NOT NULL,
    name character varying(150) NOT NULL,
    subtitle character varying(255) DEFAULT ''::character varying NOT NULL,
    category character varying(100) DEFAULT 'General'::character varying NOT NULL,
    rate_per_minute numeric(10,2) DEFAULT 3.00 NOT NULL,
    system_prompt text DEFAULT ''::text NOT NULL,
    greeting_text text DEFAULT ''::text NOT NULL,
    tts_engine character varying(50) DEFAULT 'edge'::character varying NOT NULL,
    tts_voice character varying(100) DEFAULT 'hi-IN-SwaraNeural'::character varying NOT NULL,
    temperature numeric(3,2) DEFAULT 0.35 NOT NULL,
    custom_questions jsonb DEFAULT '[]'::jsonb NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: ai_persona_rag_doc; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_persona_rag_doc (
    id uuid NOT NULL,
    persona_id character varying(64) NOT NULL,
    title character varying(256) NOT NULL,
    file_name character varying(256),
    content_text text NOT NULL,
    age_min integer DEFAULT 3 NOT NULL,
    age_max integer DEFAULT 99 NOT NULL,
    language character varying(32) DEFAULT 'All'::character varying NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_persona_task; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_persona_task (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    persona_id character varying(100) NOT NULL,
    task_code character varying(100) NOT NULL,
    title character varying(255) NOT NULL,
    description text,
    system_prompt text,
    attributes jsonb DEFAULT '[]'::jsonb,
    questions jsonb DEFAULT '[]'::jsonb,
    requirement_criteria jsonb DEFAULT '{}'::jsonb,
    target_phone_numbers jsonb DEFAULT '[]'::jsonb,
    status character varying(50) DEFAULT 'active'::character varying,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    telephony_provider character varying(50) DEFAULT 'livekit'::character varying
);


--
-- Name: ai_persona_task_response; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_persona_task_response (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    task_id uuid,
    persona_id character varying(100) NOT NULL,
    task_code character varying(100),
    task_title character varying(255),
    user_id uuid,
    phone_number character varying(50) NOT NULL,
    user_name character varying(100),
    call_session_id uuid,
    call_status character varying(50) DEFAULT 'completed'::character varying,
    match_score integer DEFAULT 0,
    qualification_status character varying(50) DEFAULT 'Pending Review'::character varying,
    attributes_evaluation jsonb DEFAULT '[]'::jsonb,
    answers jsonb DEFAULT '[]'::jsonb,
    summary text,
    dialogue jsonb DEFAULT '[]'::jsonb,
    structured_json jsonb DEFAULT '{}'::jsonb,
    duration_seconds integer DEFAULT 0,
    recording_url text,
    created_at timestamp with time zone DEFAULT now(),
    telephony_provider character varying(50) DEFAULT 'livekit'::character varying
);


--
-- Name: ai_provider_pool; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_provider_pool (
    id text NOT NULL,
    service_type text NOT NULL,
    provider text NOT NULL,
    model_name text NOT NULL,
    api_key text DEFAULT ''::text NOT NULL,
    label text DEFAULT ''::text NOT NULL,
    routing_mode text DEFAULT 'priority'::text NOT NULL,
    is_default boolean DEFAULT false NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    extra_config_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_session_evaluations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_session_evaluations (
    id integer NOT NULL,
    call_session_id text NOT NULL,
    overall_score integer NOT NULL,
    stt_score integer NOT NULL,
    tool_sync_score integer NOT NULL,
    latency_p95_ms integer DEFAULT 0 NOT NULL,
    mismatch_count integer DEFAULT 0 NOT NULL,
    notes_json jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_session_evaluations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ai_session_evaluations_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ai_session_evaluations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ai_session_evaluations_id_seq OWNED BY public.ai_session_evaluations.id;


--
-- Name: ai_session_model_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_session_model_log (
    id bigint NOT NULL,
    call_id text DEFAULT ''::text NOT NULL,
    user_id text DEFAULT ''::text NOT NULL,
    llm_provider text DEFAULT ''::text NOT NULL,
    llm_model text DEFAULT ''::text NOT NULL,
    tts_provider text DEFAULT ''::text NOT NULL,
    stt_provider text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_session_model_log_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ai_session_model_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ai_session_model_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ai_session_model_log_id_seq OWNED BY public.ai_session_model_log.id;


--
-- Name: ai_user_family_member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_user_family_member (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    relation character varying(50) NOT NULL,
    name character varying(150) NOT NULL,
    nickname character varying(100),
    age integer,
    birthday character varying(50),
    favorite_color character varying(50),
    favorite_food character varying(150),
    hobbies character varying(255),
    health_notes text,
    preferences jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: ai_user_memory; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_user_memory (
    user_id uuid NOT NULL,
    persona_id character varying(100) NOT NULL,
    memory_summary text DEFAULT ''::text NOT NULL,
    last_call_at timestamp with time zone DEFAULT now(),
    total_calls integer DEFAULT 1 NOT NULL,
    updated_at timestamp with time zone DEFAULT now(),
    user_name character varying(200) DEFAULT ''::character varying,
    child_name character varying(200) DEFAULT ''::character varying,
    last_topic text DEFAULT ''::text NOT NULL,
    last_user_statement text DEFAULT ''::text NOT NULL,
    last_opening_style character varying(80) DEFAULT 'default'::character varying NOT NULL
);


--
-- Name: ai_voice_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_voice_settings (
    id integer DEFAULT 1 NOT NULL,
    turn_detector_enabled boolean DEFAULT true NOT NULL,
    tts_speed numeric(4,2) DEFAULT 1.00 NOT NULL,
    min_endpointing_delay numeric(4,2) DEFAULT 0.80 NOT NULL,
    vad_threshold numeric(4,2) DEFAULT 0.28 NOT NULL,
    min_interruption_duration numeric(4,2) DEFAULT 0.25 NOT NULL,
    allow_interruptions boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    response_length text DEFAULT 'short'::text NOT NULL,
    min_speech_duration numeric(4,2) DEFAULT 0.10 NOT NULL
);


--
-- Name: app_setting; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_setting (
    key character varying(120) NOT NULL,
    value text,
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: app_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_user (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    phone character varying(30),
    username character varying(100),
    role character varying(30) DEFAULT 'user'::character varying,
    gender character varying(20),
    language character varying(30) DEFAULT 'hinglish'::character varying,
    is_18_plus boolean DEFAULT true,
    is_blocked boolean DEFAULT false,
    assigned_persona_id character varying(100),
    age integer,
    city character varying(100),
    languages character varying(255),
    created_at timestamp with time zone DEFAULT now(),
    referral_code character varying(32),
    referred_by_user_id uuid,
    status text DEFAULT 'active'::text,
    dob date,
    display_name text,
    display_gender text,
    is_host boolean DEFAULT false NOT NULL,
    is_host_approved boolean DEFAULT false NOT NULL,
    profile_icon text DEFAULT '👤'::text,
    last_login_at timestamp with time zone
);


--
-- Name: app_user_referral; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_user_referral (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    referrer_user_id uuid NOT NULL,
    referred_user_id uuid NOT NULL,
    reward_amount numeric(12,2) DEFAULT 10.00 NOT NULL,
    reward_status character varying(32) DEFAULT 'credited'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: billing_plans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.billing_plans (
    id character varying(64) NOT NULL,
    name character varying(120) NOT NULL,
    description text,
    app_type character varying(32) DEFAULT 'all'::character varying NOT NULL,
    billing_mode character varying(32) DEFAULT 'per_minute'::character varying NOT NULL,
    quota_period character varying(16) DEFAULT 'none'::character varying NOT NULL,
    free_minutes_limit integer DEFAULT 0 NOT NULL,
    overage_rate_per_minute numeric(10,2) DEFAULT 1.00 NOT NULL,
    is_default boolean DEFAULT false NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: call_event; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.call_event (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_session_id uuid NOT NULL,
    event_type text NOT NULL,
    payload jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    actor_user_id uuid
);


--
-- Name: call_session; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.call_session (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    caller_user_id uuid,
    host_user_id uuid,
    room_name character varying(200),
    status character varying(40) DEFAULT 'ringing'::character varying,
    call_type character varying(40) DEFAULT 'audio'::character varying,
    is_outbound_ai boolean DEFAULT false,
    telephony_provider character varying(50) DEFAULT 'livekit'::character varying,
    end_reason text,
    started_at timestamp with time zone DEFAULT now(),
    ended_at timestamp with time zone,
    recording_metadata jsonb,
    crm_disposition jsonb,
    tenant_id uuid DEFAULT '00000000-0000-0000-0000-000000000001'::uuid,
    task_id uuid,
    telephony_provider_id uuid,
    provider_type character varying(50) DEFAULT 'livekit'::character varying,
    caller_number character varying(50) DEFAULT ''::character varying,
    destination_number character varying(50) DEFAULT ''::character varying,
    provider_call_sid character varying(150) DEFAULT ''::character varying,
    recording_storage_path text DEFAULT ''::text,
    structured_outcome jsonb DEFAULT '{}'::jsonb,
    sentiment_signals jsonb DEFAULT '{}'::jsonb,
    rate_per_minute numeric(10,2) DEFAULT 0,
    persona_id character varying(128),
    billable_seconds integer DEFAULT 0 NOT NULL,
    total_amount numeric(10,2) DEFAULT 0.00 NOT NULL,
    llm_provider character varying(50) DEFAULT 'groq'::character varying,
    llm_model character varying(120) DEFAULT ''::character varying,
    latency_telemetry jsonb DEFAULT '{}'::jsonb NOT NULL,
    connected_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: call_usage_ledger; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.call_usage_ledger (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    call_id uuid,
    user_id uuid NOT NULL,
    persona_id character varying(100),
    plan_id character varying(64),
    duration_seconds integer DEFAULT 0 NOT NULL,
    billed_amount numeric(10,2) DEFAULT 0 NOT NULL,
    stt_audio_seconds numeric(10,2) DEFAULT 0 NOT NULL,
    tts_characters integer DEFAULT 0 NOT NULL,
    tts_engine character varying(64),
    llm_input_tokens integer DEFAULT 0 NOT NULL,
    llm_output_tokens integer DEFAULT 0 NOT NULL,
    estimated_provider_cost numeric(10,4) DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: dashboard_campaign; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dashboard_campaign (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title character varying(256),
    subtitle text,
    image_url text,
    action_url text,
    is_active boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: integration_credential; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.integration_credential (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    provider_type text NOT NULL,
    config_json jsonb NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    provider_name text DEFAULT 'mock'::text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    display_name text DEFAULT ''::text NOT NULL,
    priority integer DEFAULT 1 NOT NULL
);


--
-- Name: kids_adventure_world; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_adventure_world (
    id text NOT NULL,
    title text NOT NULL,
    title_hi text DEFAULT ''::text NOT NULL,
    description text DEFAULT ''::text NOT NULL,
    emoji text DEFAULT '🌟'::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL,
    color_hex text DEFAULT '#10B981'::text NOT NULL,
    difficulty text DEFAULT 'Easy'::text NOT NULL,
    age_range text DEFAULT '4-12 yrs'::text NOT NULL,
    estimated_minutes integer DEFAULT 10 NOT NULL,
    scene_file text DEFAULT ''::text NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    is_godot_enabled boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_age_group; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_age_group (
    id text NOT NULL,
    label text NOT NULL,
    class_label text DEFAULT ''::text NOT NULL,
    age_min integer DEFAULT 3 NOT NULL,
    age_max integer DEFAULT 12 NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: kids_alphabet_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_alphabet_detail (
    item_id text NOT NULL,
    letter text NOT NULL,
    word_en text DEFAULT ''::text NOT NULL,
    word_hi text DEFAULT ''::text NOT NULL,
    phonics_sound text DEFAULT ''::text NOT NULL,
    example_sentence text DEFAULT ''::text NOT NULL,
    trace_path text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_answer_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_answer_history (
    id bigint NOT NULL,
    user_id text DEFAULT ''::text NOT NULL,
    call_id text DEFAULT ''::text NOT NULL,
    question_id text DEFAULT ''::text NOT NULL,
    pattern text DEFAULT ''::text NOT NULL,
    difficulty text DEFAULT 'Easy'::text NOT NULL,
    child_answer text DEFAULT ''::text NOT NULL,
    correct_answer text DEFAULT ''::text NOT NULL,
    is_correct boolean DEFAULT false NOT NULL,
    input_mode text DEFAULT 'voice'::text NOT NULL,
    stars_earned integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    session_id text,
    answer_text text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_answer_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_answer_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_answer_history_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_answer_history_id_seq OWNED BY public.kids_answer_history.id;


--
-- Name: kids_app_control; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_app_control (
    id integer DEFAULT 1 NOT NULL,
    is_app_online boolean DEFAULT true NOT NULL,
    offline_title text DEFAULT 'Puruva abhi rest kar rahi hai 🌙'::text NOT NULL,
    offline_message text DEFAULT 'Thodi der baad wapas aana champ! Tab tak apna favourite book padho.'::text NOT NULL,
    allow_offline_games boolean DEFAULT true NOT NULL,
    allow_voice_ai boolean DEFAULT true NOT NULL,
    allow_godot_3d boolean DEFAULT true NOT NULL,
    allow_social_lobby boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    offline_until timestamp with time zone
);


--
-- Name: kids_calendar_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_calendar_detail (
    item_id text NOT NULL,
    calendar_kind text DEFAULT 'weekday'::text NOT NULL,
    order_no integer DEFAULT 1 NOT NULL,
    name_en text DEFAULT ''::text NOT NULL,
    name_hi text DEFAULT ''::text NOT NULL,
    roman text DEFAULT ''::text NOT NULL,
    spelling text DEFAULT ''::text NOT NULL,
    days_count text DEFAULT ''::text NOT NULL,
    season text DEFAULT ''::text NOT NULL,
    tip text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_category; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_category (
    id text NOT NULL,
    code text DEFAULT ''::text NOT NULL,
    name_en text NOT NULL,
    name_hi text DEFAULT ''::text NOT NULL,
    subject_id text,
    group_key text DEFAULT ''::text NOT NULL,
    icon_emoji text DEFAULT '📂'::text NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_chat_messages (
    id integer NOT NULL,
    user_id text NOT NULL,
    peer_id text DEFAULT 'puruva_ai'::text NOT NULL,
    sender text NOT NULL,
    msg_type text DEFAULT 'text'::text NOT NULL,
    content text NOT NULL,
    payload_json jsonb,
    stars_delta integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_chat_messages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_chat_messages_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_chat_messages_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_chat_messages_id_seq OWNED BY public.kids_chat_messages.id;


--
-- Name: kids_clock_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_clock_detail (
    item_id text NOT NULL,
    stage_level text DEFAULT 'concept'::text NOT NULL,
    hour integer DEFAULT 3 NOT NULL,
    minute integer DEFAULT 0 NOT NULL,
    show_seconds boolean DEFAULT false NOT NULL,
    rule_hi text DEFAULT ''::text NOT NULL,
    rule_en text DEFAULT ''::text NOT NULL,
    speech_script text DEFAULT ''::text NOT NULL,
    svg_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_content_tag_map; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_content_tag_map (
    item_id text NOT NULL,
    tag_id text NOT NULL
);


--
-- Name: kids_counting_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_counting_detail (
    item_id text NOT NULL,
    num_value integer NOT NULL,
    word_en text DEFAULT ''::text NOT NULL,
    word_hi text DEFAULT ''::text NOT NULL,
    roman text DEFAULT ''::text NOT NULL,
    emoji_visual text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_course; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_course (
    id text NOT NULL,
    code text DEFAULT ''::text NOT NULL,
    title_en text NOT NULL,
    title_hi text DEFAULT ''::text NOT NULL,
    description text DEFAULT ''::text NOT NULL,
    subject_id text,
    category_id text,
    age_group_id text,
    difficulty text DEFAULT 'easy'::text NOT NULL,
    language_code text DEFAULT 'hinglish'::text NOT NULL,
    cover_emoji text DEFAULT '🎓'::text NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_course_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_course_item (
    id text NOT NULL,
    course_id text NOT NULL,
    item_id text NOT NULL,
    unit_title text DEFAULT ''::text NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL
);


--
-- Name: kids_curiosity_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_curiosity_detail (
    item_id text NOT NULL,
    item_subtype text DEFAULT 'curiosity'::text NOT NULL,
    topic_tag text DEFAULT ''::text NOT NULL,
    question_prompt text DEFAULT ''::text NOT NULL,
    answer_text text DEFAULT ''::text NOT NULL,
    hint_text text DEFAULT ''::text NOT NULL,
    fun_fact text DEFAULT ''::text NOT NULL,
    extra_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_difficulty; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_difficulty (
    code text NOT NULL,
    label text NOT NULL,
    level_order integer DEFAULT 1 NOT NULL,
    badge_color text DEFAULT '#10B981'::text NOT NULL,
    star_multiplier double precision DEFAULT 1.0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: kids_drawing_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_drawing_detail (
    item_id text NOT NULL,
    svg_url text DEFAULT ''::text NOT NULL,
    svg_markup text DEFAULT ''::text NOT NULL,
    view_box text DEFAULT '0 0 300 300'::text NOT NULL,
    default_mode text DEFAULT 'auto_rotate'::text NOT NULL,
    allowed_modes_json jsonb DEFAULT '["tap_fill", "brush_trace", "step_by_step_mixed", "blank_free_draw"]'::jsonb NOT NULL
);


--
-- Name: kids_drawing_region; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_drawing_region (
    id text NOT NULL,
    sketch_item_id text NOT NULL,
    region_id text NOT NULL,
    label_en text NOT NULL,
    label_hi text DEFAULT ''::text NOT NULL,
    shape_type text DEFAULT 'path'::text NOT NULL,
    geometry_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    target_color text DEFAULT '#EF4444'::text NOT NULL,
    color_name text DEFAULT 'Red / लाल'::text NOT NULL,
    ai_prompt text DEFAULT ''::text NOT NULL,
    step_order integer DEFAULT 1 NOT NULL,
    reward_stars integer DEFAULT 1 NOT NULL
);


--
-- Name: kids_drawing_submission; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_drawing_submission (
    id text NOT NULL,
    user_id text DEFAULT ''::text NOT NULL,
    call_id text DEFAULT ''::text NOT NULL,
    sketch_item_id text,
    mode text DEFAULT 'tap_fill'::text NOT NULL,
    steps_completed integer DEFAULT 0 NOT NULL,
    total_steps integer DEFAULT 0 NOT NULL,
    stars_earned integer DEFAULT 0 NOT NULL,
    snapshot_url text DEFAULT ''::text NOT NULL,
    ai_feedback text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_friend_link; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_friend_link (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    friend_user_id uuid NOT NULL,
    friend_name text DEFAULT 'Buddy'::text,
    parent_approved boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_friend_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_friend_requests (
    id integer NOT NULL,
    from_user_id text NOT NULL,
    to_code text NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_friend_requests_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_friend_requests_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_friend_requests_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_friend_requests_id_seq OWNED BY public.kids_friend_requests.id;


--
-- Name: kids_greeting_template; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_greeting_template (
    id integer NOT NULL,
    title character varying(150) NOT NULL,
    emotion character varying(40) DEFAULT 'happy'::character varying NOT NULL,
    suggested_tool character varying(80) DEFAULT 'narrate_story'::character varying NOT NULL,
    suggested_topic character varying(120) DEFAULT ''::character varying,
    time_slot character varying(30) DEFAULT 'any'::character varying NOT NULL,
    visit_stage character varying(30) DEFAULT 'any'::character varying NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_greeting_template_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_greeting_template_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_greeting_template_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_greeting_template_id_seq OWNED BY public.kids_greeting_template.id;


--
-- Name: kids_greeting_translation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_greeting_translation (
    id integer NOT NULL,
    greeting_id integer NOT NULL,
    language_code character varying(20) NOT NULL,
    template_text text NOT NULL
);


--
-- Name: kids_greeting_translation_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_greeting_translation_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_greeting_translation_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_greeting_translation_id_seq OWNED BY public.kids_greeting_translation.id;


--
-- Name: kids_habit_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_habit_detail (
    item_id text NOT NULL,
    topic_key text DEFAULT ''::text NOT NULL,
    good_action_en text DEFAULT ''::text NOT NULL,
    good_action_hi text DEFAULT ''::text NOT NULL,
    bad_action_en text DEFAULT ''::text NOT NULL,
    bad_action_hi text DEFAULT ''::text NOT NULL,
    moral_tip text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_keyword_route; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_keyword_route (
    id text NOT NULL,
    keyword text NOT NULL,
    normalized_keyword text NOT NULL,
    intent_hint text DEFAULT 'any'::text NOT NULL,
    target_item_id text NOT NULL,
    target_type text NOT NULL,
    target_table text NOT NULL,
    priority integer DEFAULT 10 NOT NULL,
    language_code text DEFAULT 'hinglish'::text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_knowledge_vectors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_knowledge_vectors (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    source_type character varying(64) NOT NULL,
    source_id character varying(128) NOT NULL,
    title text NOT NULL,
    content_text text NOT NULL,
    embedding public.vector(384) NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    item_id text,
    source_table character varying(64) DEFAULT 'kids_study_item'::character varying NOT NULL,
    metadata_json jsonb DEFAULT '{}'::jsonb NOT NULL
);


--
-- Name: kids_language; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_language (
    code text NOT NULL,
    name text NOT NULL,
    native_label text DEFAULT ''::text NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: kids_learning_progress; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_learning_progress (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    child_name text DEFAULT ''::text,
    age_group text DEFAULT '5-8'::text,
    preferred_language text DEFAULT 'hinglish'::text,
    total_stars integer DEFAULT 0 NOT NULL,
    current_level integer DEFAULT 1 NOT NULL,
    topics_completed jsonb DEFAULT '[]'::jsonb NOT NULL,
    topic_mastery jsonb DEFAULT '{}'::jsonb NOT NULL,
    favorite_world text DEFAULT 'zoo'::text,
    next_recommendation text DEFAULT ''::text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_maths_table_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_maths_table_detail (
    item_id text NOT NULL,
    table_number integer NOT NULL,
    steps_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    hinglish_chant text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_media_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_media_detail (
    item_id text NOT NULL,
    media_subtype text DEFAULT 'video'::text NOT NULL,
    media_url text DEFAULT ''::text NOT NULL,
    config_json jsonb DEFAULT '{}'::jsonb NOT NULL
);


--
-- Name: kids_mystery_boxes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_mystery_boxes (
    id integer NOT NULL,
    title text NOT NULL,
    reward_stars integer DEFAULT 5 NOT NULL,
    badge_emoji text DEFAULT '🎁'::text NOT NULL,
    image_url text,
    surprise_message text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    age_min integer DEFAULT 3 NOT NULL,
    age_max integer DEFAULT 12 NOT NULL,
    box_type text DEFAULT 'scratch_card'::text NOT NULL,
    outcome_type text DEFAULT 'stars'::text NOT NULL,
    rarity text DEFAULT 'rare'::text NOT NULL,
    reward_badge_title text DEFAULT 'Mystery Explorer 🏅'::text NOT NULL,
    animation_theme text DEFAULT 'golden_chest'::text NOT NULL,
    quest_question text DEFAULT ''::text NOT NULL,
    quest_options_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    quest_answer text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_mystery_boxes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_mystery_boxes_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_mystery_boxes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_mystery_boxes_id_seq OWNED BY public.kids_mystery_boxes.id;


--
-- Name: kids_notification; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_notification (
    id text NOT NULL,
    title text NOT NULL,
    body text DEFAULT ''::text NOT NULL,
    category text DEFAULT 'Daily Quest'::text NOT NULL,
    class_level text DEFAULT 'All'::text NOT NULL,
    age_min integer DEFAULT 3 NOT NULL,
    age_max integer DEFAULT 12 NOT NULL,
    emoji text DEFAULT '🔔'::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL,
    action_type text DEFAULT 'open_dashboard'::text NOT NULL,
    action_target text DEFAULT ''::text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_place_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_place_detail (
    item_id text NOT NULL,
    place_name text DEFAULT ''::text NOT NULL,
    city_state text DEFAULT ''::text NOT NULL,
    country text DEFAULT 'India'::text NOT NULL,
    fun_fact_hi text DEFAULT ''::text NOT NULL,
    fun_fact_en text DEFAULT ''::text NOT NULL,
    gallery_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_puzzle_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_puzzle_detail (
    item_id text NOT NULL,
    puzzle_type text DEFAULT 'jigsaw'::text NOT NULL,
    prompt_text text DEFAULT ''::text NOT NULL,
    config_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    hint_text text DEFAULT ''::text NOT NULL,
    explanation text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_quiz_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_quiz_detail (
    item_id text NOT NULL,
    question_text text DEFAULT ''::text NOT NULL,
    options_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    option_images_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    correct_index integer DEFAULT 0 NOT NULL,
    accepted_answers_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    explanation text DEFAULT ''::text NOT NULL,
    hint_text text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_quote_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_quote_detail (
    item_id text NOT NULL,
    day_number integer DEFAULT 1 NOT NULL,
    date_label text DEFAULT ''::text NOT NULL,
    quote_en text DEFAULT ''::text NOT NULL,
    quote_hi text DEFAULT ''::text NOT NULL,
    author text DEFAULT ''::text NOT NULL,
    theme text DEFAULT ''::text NOT NULL,
    kid_takeaway text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_reading_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_reading_detail (
    item_id text NOT NULL,
    language_tag text DEFAULT 'english'::text NOT NULL,
    curriculum_tier text DEFAULT 'nursery'::text NOT NULL,
    vowel_group text DEFAULT ''::text NOT NULL,
    word text DEFAULT ''::text NOT NULL,
    syllables text DEFAULT ''::text NOT NULL,
    phonetic_tip text DEFAULT ''::text NOT NULL,
    hindi_meaning text DEFAULT ''::text NOT NULL,
    example_sentence text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_reward_idempotency; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_reward_idempotency (
    user_id uuid NOT NULL,
    idempotency_key text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_rhyme_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_rhyme_detail (
    item_id text NOT NULL,
    language_tag text DEFAULT 'hindi'::text NOT NULL,
    lyrics_lines_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    tune_hint text DEFAULT ''::text NOT NULL,
    audio_url text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_story_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_story_detail (
    item_id text NOT NULL,
    moral_text text DEFAULT ''::text NOT NULL,
    narrator_hint text DEFAULT 'Expressive Moral Storyteller'::text NOT NULL,
    cover_image_url text DEFAULT ''::text NOT NULL,
    summary_text text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_story_scene; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_story_scene (
    id text NOT NULL,
    story_item_id text NOT NULL,
    scene_order integer DEFAULT 1 NOT NULL,
    scene_title text DEFAULT ''::text NOT NULL,
    narration_hi text DEFAULT ''::text NOT NULL,
    narration_en text DEFAULT ''::text NOT NULL,
    dialogue_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    scene_image_url text DEFAULT ''::text NOT NULL,
    sound_cue text DEFAULT ''::text NOT NULL
);


--
-- Name: kids_study_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_study_item (
    id text NOT NULL,
    item_type text NOT NULL,
    detail_table text NOT NULL,
    subject_id text,
    category_id text,
    age_group_id text,
    age_min integer DEFAULT 3 NOT NULL,
    age_max integer DEFAULT 12 NOT NULL,
    difficulty text DEFAULT 'easy'::text NOT NULL,
    course_id text,
    language_code text DEFAULT 'hinglish'::text NOT NULL,
    group_key text DEFAULT ''::text NOT NULL,
    group_name text DEFAULT ''::text NOT NULL,
    title_en text NOT NULL,
    title_hi text DEFAULT ''::text NOT NULL,
    emoji text DEFAULT '🌟'::text NOT NULL,
    ai_persona_hint text DEFAULT ''::text NOT NULL,
    world_tag text DEFAULT 'general'::text NOT NULL,
    reward_stars integer DEFAULT 3 NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_study_usage_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_study_usage_logs (
    id integer NOT NULL,
    item_id text NOT NULL,
    item_type text DEFAULT 'study'::text NOT NULL,
    domain text,
    user_id text NOT NULL,
    trigger_source text NOT NULL,
    question_or_prompt text,
    duration_seconds integer DEFAULT 0 NOT NULL,
    call_session_id text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_study_usage_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_study_usage_logs_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_study_usage_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_study_usage_logs_id_seq OWNED BY public.kids_study_usage_logs.id;


--
-- Name: kids_subject; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_subject (
    id text NOT NULL,
    code text DEFAULT ''::text NOT NULL,
    name_en text NOT NULL,
    name_hi text DEFAULT ''::text NOT NULL,
    icon_emoji text DEFAULT '📘'::text NOT NULL,
    color_hex text DEFAULT '#3B82F6'::text NOT NULL,
    sort_order integer DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_support_concern; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_support_concern (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id character varying(128) NOT NULL,
    concern_text text NOT NULL,
    contact_preference character varying(32) DEFAULT 'call'::character varying NOT NULL,
    status character varying(32) DEFAULT 'open'::character varying NOT NULL,
    notified_user boolean DEFAULT false NOT NULL,
    admin_notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_tag; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_tag (
    id text NOT NULL,
    slug text NOT NULL,
    label text NOT NULL,
    tag_group text DEFAULT 'topic'::text NOT NULL,
    color_hex text DEFAULT '#8B5CF6'::text NOT NULL,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: kids_user_mystery_claims; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_user_mystery_claims (
    id integer NOT NULL,
    user_id text NOT NULL,
    mystery_box_id integer NOT NULL,
    claimed_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_user_mystery_claims_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_user_mystery_claims_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_user_mystery_claims_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_user_mystery_claims_id_seq OWNED BY public.kids_user_mystery_claims.id;


--
-- Name: kids_user_study_cache; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_user_study_cache (
    id integer NOT NULL,
    user_id character varying(120) NOT NULL,
    item_id character varying(120) NOT NULL,
    language_code character varying(20) DEFAULT 'hinglish'::character varying NOT NULL,
    ai_response_text text NOT NULL,
    times_opened integer DEFAULT 1 NOT NULL,
    last_used_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kids_user_study_cache_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kids_user_study_cache_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kids_user_study_cache_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kids_user_study_cache_id_seq OWNED BY public.kids_user_study_cache.id;


--
-- Name: kids_varnamala_detail; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kids_varnamala_detail (
    item_id text NOT NULL,
    letter text NOT NULL,
    group_kind text DEFAULT 'Vyanjan'::text NOT NULL,
    word_hi text DEFAULT ''::text NOT NULL,
    roman text DEFAULT ''::text NOT NULL,
    pronunciation_tip text DEFAULT ''::text NOT NULL,
    trace_path text DEFAULT ''::text NOT NULL,
    image_url text DEFAULT ''::text NOT NULL
);


--
-- Name: notification_campaign; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification_campaign (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title character varying(256),
    body text,
    target_role character varying(64) DEFAULT 'all'::character varying,
    status character varying(32) DEFAULT 'sent'::character varying,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    target_user_id uuid,
    image_url text DEFAULT ''::text,
    target_type character varying(40) DEFAULT 'all'::character varying,
    schedule_time timestamp with time zone
);


--
-- Name: otp_request; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.otp_request (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    phone text NOT NULL,
    otp_hash text NOT NULL,
    purpose text DEFAULT 'login'::text NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    verified_at timestamp with time zone,
    provider text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: recharge_plan; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.recharge_plan (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    amount numeric(12,2) DEFAULT 0 NOT NULL,
    bonus_amount numeric(12,2) DEFAULT 0 NOT NULL,
    description text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: system_error_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_error_logs (
    id integer NOT NULL,
    service text NOT NULL,
    level text NOT NULL,
    message text NOT NULL,
    stack_trace text,
    call_session_id text,
    metadata_json jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: system_error_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.system_error_logs_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: system_error_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.system_error_logs_id_seq OWNED BY public.system_error_logs.id;


--
-- Name: task_campaign; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.task_campaign (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    user_id uuid,
    title character varying(255) NOT NULL,
    description text DEFAULT ''::text,
    purpose character varying(50) DEFAULT 'sales'::character varying NOT NULL,
    agent_id character varying(100) NOT NULL,
    telephony_provider_id uuid NOT NULL,
    provider_type character varying(50) NOT NULL,
    caller_number_id uuid,
    caller_number character varying(50) DEFAULT ''::character varying NOT NULL,
    schedule_config jsonb DEFAULT '{"timezone": "Asia/Kolkata", "calling_hours_end": "19:00", "calling_hours_start": "09:00", "max_concurrent_calls": 2}'::jsonb NOT NULL,
    call_rules jsonb DEFAULT '{"max_attempts": 3, "voicemail_action": "hangup", "recording_enabled": true, "retry_delay_minutes": 30, "answer_timeout_seconds": 45}'::jsonb NOT NULL,
    ai_behavior_config jsonb DEFAULT '{"language": "hinglish", "objective": "", "questions": [], "personality": "friendly", "closing_behavior": "polite", "qualification_criteria": {}}'::jsonb NOT NULL,
    status character varying(50) DEFAULT 'draft'::character varying NOT NULL,
    total_targets integer DEFAULT 0 NOT NULL,
    completed_targets integer DEFAULT 0 NOT NULL,
    successful_targets integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: task_target_contact; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.task_target_contact (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    task_id uuid NOT NULL,
    tenant_id uuid NOT NULL,
    phone_number character varying(50) NOT NULL,
    contact_name character varying(150) DEFAULT ''::character varying NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
    status character varying(50) DEFAULT 'pending'::character varying NOT NULL,
    attempts_count integer DEFAULT 0 NOT NULL,
    last_call_session_id uuid,
    last_attempt_at timestamp with time zone,
    next_retry_at timestamp with time zone,
    outcome character varying(50),
    match_score integer DEFAULT 0,
    call_summary text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: telephony_caller_number; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.telephony_caller_number (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    credential_id uuid NOT NULL,
    tenant_id uuid NOT NULL,
    phone_number character varying(50) NOT NULL,
    friendly_name character varying(150) DEFAULT ''::character varying NOT NULL,
    provider_number_id character varying(100),
    capabilities jsonb DEFAULT '{"sms": false, "voice": true}'::jsonb NOT NULL,
    is_verified boolean DEFAULT true NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: telephony_provider_credential; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.telephony_provider_credential (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    provider_type character varying(50) NOT NULL,
    display_name character varying(120),
    encrypted_config text,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT now(),
    tenant_id uuid,
    name character varying(120),
    encrypted_credentials text,
    masked_config jsonb,
    status character varying(40),
    priority integer DEFAULT 1,
    is_default boolean DEFAULT false,
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: tenant; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tenant (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(150) NOT NULL,
    status character varying(50) DEFAULT 'active'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: upi_recharge_request; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.upi_recharge_request (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    amount numeric(12,2) DEFAULT 0,
    utr_number character varying(128),
    status character varying(32) DEFAULT 'pending'::character varying,
    screenshot_url text,
    admin_notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    receipt_image_url text,
    upi_id text,
    business_name text,
    admin_note text,
    reviewed_at timestamp with time zone
);


--
-- Name: user_billing_subscriptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_billing_subscriptions (
    user_id uuid NOT NULL,
    plan_id character varying(64) NOT NULL,
    override_billing_mode character varying(32),
    override_quota_period character varying(16),
    override_free_minutes_limit integer,
    override_rate_per_minute numeric(10,2),
    period_start_at timestamp with time zone DEFAULT now() NOT NULL,
    period_end_at timestamp with time zone,
    minutes_used_in_period numeric(10,2) DEFAULT 0 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_chat_message; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_chat_message (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    sender_id uuid NOT NULL,
    recipient_id uuid NOT NULL,
    text text NOT NULL,
    message_type character varying(50) DEFAULT 'text'::character varying NOT NULL,
    is_read boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_device; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_device (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    device_id text,
    fcm_token text,
    last_seen_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_presence; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_presence (
    user_id uuid NOT NULL,
    status character varying(30) DEFAULT 'offline'::character varying,
    updated_at timestamp with time zone DEFAULT now(),
    schedule_online_at timestamp with time zone,
    schedule_offline_at timestamp with time zone,
    last_seen_at timestamp with time zone DEFAULT now(),
    online_since timestamp with time zone
);


--
-- Name: wallet_account; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.wallet_account (
    user_id uuid NOT NULL,
    balance numeric(12,2) DEFAULT 0,
    currency character varying(10) DEFAULT 'INR'::character varying,
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: wallet_transaction; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.wallet_transaction (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    amount numeric(12,2) NOT NULL,
    type character varying(40),
    description text,
    created_at timestamp with time zone DEFAULT now(),
    txn_type text,
    balance_after numeric(12,2) DEFAULT 0,
    note text
);


--
-- Name: webhook_delivery_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.webhook_delivery_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    subscription_id uuid NOT NULL,
    tenant_id uuid NOT NULL,
    event_type character varying(64) NOT NULL,
    payload jsonb NOT NULL,
    target_url text NOT NULL,
    response_status integer,
    response_body text,
    attempt_count integer DEFAULT 1 NOT NULL,
    duration_ms integer,
    delivered_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: webhook_subscription; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.webhook_subscription (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    target_url text NOT NULL,
    secret_hash text NOT NULL,
    description character varying(255),
    subscribed_events jsonb DEFAULT '["call.completed", "lead.qualified", "appointment.scheduled"]'::jsonb NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: whitelist_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.whitelist_user (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    phone text NOT NULL,
    note text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    fixed_otp text DEFAULT '1234'::text
);


--
-- Name: ai_session_evaluations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_session_evaluations ALTER COLUMN id SET DEFAULT nextval('public.ai_session_evaluations_id_seq'::regclass);


--
-- Name: ai_session_model_log id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_session_model_log ALTER COLUMN id SET DEFAULT nextval('public.ai_session_model_log_id_seq'::regclass);


--
-- Name: kids_answer_history id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_answer_history ALTER COLUMN id SET DEFAULT nextval('public.kids_answer_history_id_seq'::regclass);


--
-- Name: kids_chat_messages id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_chat_messages ALTER COLUMN id SET DEFAULT nextval('public.kids_chat_messages_id_seq'::regclass);


--
-- Name: kids_friend_requests id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_friend_requests ALTER COLUMN id SET DEFAULT nextval('public.kids_friend_requests_id_seq'::regclass);


--
-- Name: kids_greeting_template id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_greeting_template ALTER COLUMN id SET DEFAULT nextval('public.kids_greeting_template_id_seq'::regclass);


--
-- Name: kids_greeting_translation id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_greeting_translation ALTER COLUMN id SET DEFAULT nextval('public.kids_greeting_translation_id_seq'::regclass);


--
-- Name: kids_mystery_boxes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_mystery_boxes ALTER COLUMN id SET DEFAULT nextval('public.kids_mystery_boxes_id_seq'::regclass);


--
-- Name: kids_study_usage_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_usage_logs ALTER COLUMN id SET DEFAULT nextval('public.kids_study_usage_logs_id_seq'::regclass);


--
-- Name: kids_user_mystery_claims id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_mystery_claims ALTER COLUMN id SET DEFAULT nextval('public.kids_user_mystery_claims_id_seq'::regclass);


--
-- Name: kids_user_study_cache id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_study_cache ALTER COLUMN id SET DEFAULT nextval('public.kids_user_study_cache_id_seq'::regclass);


--
-- Name: system_error_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_error_logs ALTER COLUMN id SET DEFAULT nextval('public.system_error_logs_id_seq'::regclass);


--
-- Name: admin_audit_log admin_audit_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_audit_log
    ADD CONSTRAINT admin_audit_log_pkey PRIMARY KEY (id);


--
-- Name: ai_answer_cache ai_answer_cache_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_answer_cache
    ADD CONSTRAINT ai_answer_cache_pkey PRIMARY KEY (id);


--
-- Name: ai_answer_cache ai_answer_cache_scope_hash_question_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_answer_cache
    ADD CONSTRAINT ai_answer_cache_scope_hash_question_hash_key UNIQUE (scope_hash, question_hash);


--
-- Name: ai_call_learning_report ai_call_learning_report_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_call_learning_report
    ADD CONSTRAINT ai_call_learning_report_pkey PRIMARY KEY (id);


--
-- Name: ai_call_message ai_call_message_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_call_message
    ADD CONSTRAINT ai_call_message_pkey PRIMARY KEY (id);


--
-- Name: ai_call_rating ai_call_rating_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_call_rating
    ADD CONSTRAINT ai_call_rating_pkey PRIMARY KEY (id);


--
-- Name: ai_call_structured_data ai_call_structured_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_call_structured_data
    ADD CONSTRAINT ai_call_structured_data_pkey PRIMARY KEY (id);


--
-- Name: ai_campaign_lead ai_campaign_lead_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_campaign_lead
    ADD CONSTRAINT ai_campaign_lead_pkey PRIMARY KEY (id);


--
-- Name: ai_campaign ai_campaign_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_campaign
    ADD CONSTRAINT ai_campaign_pkey PRIMARY KEY (id);


--
-- Name: ai_conversation_memory ai_conversation_memory_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_conversation_memory
    ADD CONSTRAINT ai_conversation_memory_pkey PRIMARY KEY (id);


--
-- Name: ai_conversation_memory ai_conversation_memory_user_id_text_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_conversation_memory
    ADD CONSTRAINT ai_conversation_memory_user_id_text_hash_key UNIQUE (user_id, text_hash);


--
-- Name: ai_godot_event ai_godot_event_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_godot_event
    ADD CONSTRAINT ai_godot_event_pkey PRIMARY KEY (id);


--
-- Name: ai_persona_config ai_persona_config_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_persona_config
    ADD CONSTRAINT ai_persona_config_pkey PRIMARY KEY (id);


--
-- Name: ai_persona_rag_doc ai_persona_rag_doc_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_persona_rag_doc
    ADD CONSTRAINT ai_persona_rag_doc_pkey PRIMARY KEY (id);


--
-- Name: ai_persona_task ai_persona_task_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_persona_task
    ADD CONSTRAINT ai_persona_task_pkey PRIMARY KEY (id);


--
-- Name: ai_persona_task_response ai_persona_task_response_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_persona_task_response
    ADD CONSTRAINT ai_persona_task_response_pkey PRIMARY KEY (id);


--
-- Name: ai_provider_pool ai_provider_pool_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_provider_pool
    ADD CONSTRAINT ai_provider_pool_pkey PRIMARY KEY (id);


--
-- Name: ai_session_evaluations ai_session_evaluations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_session_evaluations
    ADD CONSTRAINT ai_session_evaluations_pkey PRIMARY KEY (id);


--
-- Name: ai_session_model_log ai_session_model_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_session_model_log
    ADD CONSTRAINT ai_session_model_log_pkey PRIMARY KEY (id);


--
-- Name: ai_user_family_member ai_user_family_member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_user_family_member
    ADD CONSTRAINT ai_user_family_member_pkey PRIMARY KEY (id);


--
-- Name: ai_user_memory ai_user_memory_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_user_memory
    ADD CONSTRAINT ai_user_memory_pkey PRIMARY KEY (user_id, persona_id);


--
-- Name: ai_voice_settings ai_voice_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_voice_settings
    ADD CONSTRAINT ai_voice_settings_pkey PRIMARY KEY (id);


--
-- Name: app_setting app_setting_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_setting
    ADD CONSTRAINT app_setting_pkey PRIMARY KEY (key);


--
-- Name: app_user app_user_phone_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user
    ADD CONSTRAINT app_user_phone_key UNIQUE (phone);


--
-- Name: app_user app_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user
    ADD CONSTRAINT app_user_pkey PRIMARY KEY (id);


--
-- Name: app_user_referral app_user_referral_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user_referral
    ADD CONSTRAINT app_user_referral_pkey PRIMARY KEY (id);


--
-- Name: billing_plans billing_plans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.billing_plans
    ADD CONSTRAINT billing_plans_pkey PRIMARY KEY (id);


--
-- Name: call_event call_event_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.call_event
    ADD CONSTRAINT call_event_pkey PRIMARY KEY (id);


--
-- Name: call_session call_session_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.call_session
    ADD CONSTRAINT call_session_pkey PRIMARY KEY (id);


--
-- Name: call_usage_ledger call_usage_ledger_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.call_usage_ledger
    ADD CONSTRAINT call_usage_ledger_pkey PRIMARY KEY (id);


--
-- Name: dashboard_campaign dashboard_campaign_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dashboard_campaign
    ADD CONSTRAINT dashboard_campaign_pkey PRIMARY KEY (id);


--
-- Name: integration_credential integration_credential_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.integration_credential
    ADD CONSTRAINT integration_credential_pkey PRIMARY KEY (id);


--
-- Name: kids_adventure_world kids_adventure_world_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_adventure_world
    ADD CONSTRAINT kids_adventure_world_pkey PRIMARY KEY (id);


--
-- Name: kids_age_group kids_age_group_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_age_group
    ADD CONSTRAINT kids_age_group_pkey PRIMARY KEY (id);


--
-- Name: kids_alphabet_detail kids_alphabet_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_alphabet_detail
    ADD CONSTRAINT kids_alphabet_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_answer_history kids_answer_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_answer_history
    ADD CONSTRAINT kids_answer_history_pkey PRIMARY KEY (id);


--
-- Name: kids_app_control kids_app_control_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_app_control
    ADD CONSTRAINT kids_app_control_pkey PRIMARY KEY (id);


--
-- Name: kids_calendar_detail kids_calendar_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_calendar_detail
    ADD CONSTRAINT kids_calendar_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_category kids_category_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_category
    ADD CONSTRAINT kids_category_pkey PRIMARY KEY (id);


--
-- Name: kids_chat_messages kids_chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_chat_messages
    ADD CONSTRAINT kids_chat_messages_pkey PRIMARY KEY (id);


--
-- Name: kids_clock_detail kids_clock_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_clock_detail
    ADD CONSTRAINT kids_clock_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_content_tag_map kids_content_tag_map_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_content_tag_map
    ADD CONSTRAINT kids_content_tag_map_pkey PRIMARY KEY (item_id, tag_id);


--
-- Name: kids_counting_detail kids_counting_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_counting_detail
    ADD CONSTRAINT kids_counting_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_course_item kids_course_item_course_id_item_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course_item
    ADD CONSTRAINT kids_course_item_course_id_item_id_key UNIQUE (course_id, item_id);


--
-- Name: kids_course_item kids_course_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course_item
    ADD CONSTRAINT kids_course_item_pkey PRIMARY KEY (id);


--
-- Name: kids_course kids_course_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course
    ADD CONSTRAINT kids_course_pkey PRIMARY KEY (id);


--
-- Name: kids_curiosity_detail kids_curiosity_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_curiosity_detail
    ADD CONSTRAINT kids_curiosity_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_difficulty kids_difficulty_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_difficulty
    ADD CONSTRAINT kids_difficulty_pkey PRIMARY KEY (code);


--
-- Name: kids_drawing_detail kids_drawing_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_detail
    ADD CONSTRAINT kids_drawing_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_drawing_region kids_drawing_region_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_region
    ADD CONSTRAINT kids_drawing_region_pkey PRIMARY KEY (id);


--
-- Name: kids_drawing_region kids_drawing_region_sketch_item_id_region_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_region
    ADD CONSTRAINT kids_drawing_region_sketch_item_id_region_id_key UNIQUE (sketch_item_id, region_id);


--
-- Name: kids_drawing_submission kids_drawing_submission_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_submission
    ADD CONSTRAINT kids_drawing_submission_pkey PRIMARY KEY (id);


--
-- Name: kids_friend_link kids_friend_link_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_friend_link
    ADD CONSTRAINT kids_friend_link_pkey PRIMARY KEY (id);


--
-- Name: kids_friend_link kids_friend_link_user_id_friend_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_friend_link
    ADD CONSTRAINT kids_friend_link_user_id_friend_user_id_key UNIQUE (user_id, friend_user_id);


--
-- Name: kids_friend_requests kids_friend_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_friend_requests
    ADD CONSTRAINT kids_friend_requests_pkey PRIMARY KEY (id);


--
-- Name: kids_greeting_template kids_greeting_template_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_greeting_template
    ADD CONSTRAINT kids_greeting_template_pkey PRIMARY KEY (id);


--
-- Name: kids_greeting_translation kids_greeting_translation_greeting_id_language_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_greeting_translation
    ADD CONSTRAINT kids_greeting_translation_greeting_id_language_code_key UNIQUE (greeting_id, language_code);


--
-- Name: kids_greeting_translation kids_greeting_translation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_greeting_translation
    ADD CONSTRAINT kids_greeting_translation_pkey PRIMARY KEY (id);


--
-- Name: kids_habit_detail kids_habit_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_habit_detail
    ADD CONSTRAINT kids_habit_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_keyword_route kids_keyword_route_normalized_keyword_target_type_target_it_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_keyword_route
    ADD CONSTRAINT kids_keyword_route_normalized_keyword_target_type_target_it_key UNIQUE (normalized_keyword, target_type, target_item_id);


--
-- Name: kids_keyword_route kids_keyword_route_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_keyword_route
    ADD CONSTRAINT kids_keyword_route_pkey PRIMARY KEY (id);


--
-- Name: kids_knowledge_vectors kids_knowledge_vectors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_knowledge_vectors
    ADD CONSTRAINT kids_knowledge_vectors_pkey PRIMARY KEY (id);


--
-- Name: kids_knowledge_vectors kids_knowledge_vectors_source_type_source_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_knowledge_vectors
    ADD CONSTRAINT kids_knowledge_vectors_source_type_source_id_key UNIQUE (source_type, source_id);


--
-- Name: kids_language kids_language_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_language
    ADD CONSTRAINT kids_language_pkey PRIMARY KEY (code);


--
-- Name: kids_learning_progress kids_learning_progress_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_learning_progress
    ADD CONSTRAINT kids_learning_progress_pkey PRIMARY KEY (id);


--
-- Name: kids_learning_progress kids_learning_progress_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_learning_progress
    ADD CONSTRAINT kids_learning_progress_user_id_key UNIQUE (user_id);


--
-- Name: kids_maths_table_detail kids_maths_table_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_maths_table_detail
    ADD CONSTRAINT kids_maths_table_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_media_detail kids_media_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_media_detail
    ADD CONSTRAINT kids_media_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_mystery_boxes kids_mystery_boxes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_mystery_boxes
    ADD CONSTRAINT kids_mystery_boxes_pkey PRIMARY KEY (id);


--
-- Name: kids_notification kids_notification_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_notification
    ADD CONSTRAINT kids_notification_pkey PRIMARY KEY (id);


--
-- Name: kids_place_detail kids_place_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_place_detail
    ADD CONSTRAINT kids_place_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_puzzle_detail kids_puzzle_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_puzzle_detail
    ADD CONSTRAINT kids_puzzle_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_quiz_detail kids_quiz_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_quiz_detail
    ADD CONSTRAINT kids_quiz_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_quote_detail kids_quote_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_quote_detail
    ADD CONSTRAINT kids_quote_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_reading_detail kids_reading_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_reading_detail
    ADD CONSTRAINT kids_reading_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_reward_idempotency kids_reward_idempotency_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_reward_idempotency
    ADD CONSTRAINT kids_reward_idempotency_pkey PRIMARY KEY (user_id, idempotency_key);


--
-- Name: kids_rhyme_detail kids_rhyme_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_rhyme_detail
    ADD CONSTRAINT kids_rhyme_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_story_detail kids_story_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_story_detail
    ADD CONSTRAINT kids_story_detail_pkey PRIMARY KEY (item_id);


--
-- Name: kids_story_scene kids_story_scene_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_story_scene
    ADD CONSTRAINT kids_story_scene_pkey PRIMARY KEY (id);


--
-- Name: kids_study_item kids_study_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_pkey PRIMARY KEY (id);


--
-- Name: kids_study_usage_logs kids_study_usage_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_usage_logs
    ADD CONSTRAINT kids_study_usage_logs_pkey PRIMARY KEY (id);


--
-- Name: kids_subject kids_subject_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_subject
    ADD CONSTRAINT kids_subject_pkey PRIMARY KEY (id);


--
-- Name: kids_support_concern kids_support_concern_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_support_concern
    ADD CONSTRAINT kids_support_concern_pkey PRIMARY KEY (id);


--
-- Name: kids_tag kids_tag_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_tag
    ADD CONSTRAINT kids_tag_pkey PRIMARY KEY (id);


--
-- Name: kids_tag kids_tag_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_tag
    ADD CONSTRAINT kids_tag_slug_key UNIQUE (slug);


--
-- Name: kids_user_mystery_claims kids_user_mystery_claims_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_mystery_claims
    ADD CONSTRAINT kids_user_mystery_claims_pkey PRIMARY KEY (id);


--
-- Name: kids_user_mystery_claims kids_user_mystery_claims_user_id_mystery_box_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_mystery_claims
    ADD CONSTRAINT kids_user_mystery_claims_user_id_mystery_box_id_key UNIQUE (user_id, mystery_box_id);


--
-- Name: kids_user_study_cache kids_user_study_cache_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_study_cache
    ADD CONSTRAINT kids_user_study_cache_pkey PRIMARY KEY (id);


--
-- Name: kids_user_study_cache kids_user_study_cache_user_id_item_id_language_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_study_cache
    ADD CONSTRAINT kids_user_study_cache_user_id_item_id_language_code_key UNIQUE (user_id, item_id, language_code);


--
-- Name: kids_varnamala_detail kids_varnamala_detail_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_varnamala_detail
    ADD CONSTRAINT kids_varnamala_detail_pkey PRIMARY KEY (item_id);


--
-- Name: notification_campaign notification_campaign_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_campaign
    ADD CONSTRAINT notification_campaign_pkey PRIMARY KEY (id);


--
-- Name: otp_request otp_request_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.otp_request
    ADD CONSTRAINT otp_request_pkey PRIMARY KEY (id);


--
-- Name: recharge_plan recharge_plan_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.recharge_plan
    ADD CONSTRAINT recharge_plan_pkey PRIMARY KEY (id);


--
-- Name: system_error_logs system_error_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_error_logs
    ADD CONSTRAINT system_error_logs_pkey PRIMARY KEY (id);


--
-- Name: task_campaign task_campaign_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_campaign
    ADD CONSTRAINT task_campaign_pkey PRIMARY KEY (id);


--
-- Name: task_target_contact task_target_contact_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_target_contact
    ADD CONSTRAINT task_target_contact_pkey PRIMARY KEY (id);


--
-- Name: telephony_caller_number telephony_caller_number_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.telephony_caller_number
    ADD CONSTRAINT telephony_caller_number_pkey PRIMARY KEY (id);


--
-- Name: telephony_provider_credential telephony_provider_credential_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.telephony_provider_credential
    ADD CONSTRAINT telephony_provider_credential_pkey PRIMARY KEY (id);


--
-- Name: tenant tenant_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tenant
    ADD CONSTRAINT tenant_pkey PRIMARY KEY (id);


--
-- Name: upi_recharge_request upi_recharge_request_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.upi_recharge_request
    ADD CONSTRAINT upi_recharge_request_pkey PRIMARY KEY (id);


--
-- Name: telephony_caller_number uq_caller_number_cred; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.telephony_caller_number
    ADD CONSTRAINT uq_caller_number_cred UNIQUE (credential_id, phone_number);


--
-- Name: user_billing_subscriptions user_billing_subscriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_billing_subscriptions
    ADD CONSTRAINT user_billing_subscriptions_pkey PRIMARY KEY (user_id);


--
-- Name: user_chat_message user_chat_message_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_chat_message
    ADD CONSTRAINT user_chat_message_pkey PRIMARY KEY (id);


--
-- Name: user_device user_device_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_device
    ADD CONSTRAINT user_device_pkey PRIMARY KEY (id);


--
-- Name: user_presence user_presence_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_presence
    ADD CONSTRAINT user_presence_pkey PRIMARY KEY (user_id);


--
-- Name: wallet_account wallet_account_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.wallet_account
    ADD CONSTRAINT wallet_account_pkey PRIMARY KEY (user_id);


--
-- Name: wallet_transaction wallet_transaction_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.wallet_transaction
    ADD CONSTRAINT wallet_transaction_pkey PRIMARY KEY (id);


--
-- Name: webhook_delivery_log webhook_delivery_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.webhook_delivery_log
    ADD CONSTRAINT webhook_delivery_log_pkey PRIMARY KEY (id);


--
-- Name: webhook_subscription webhook_subscription_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.webhook_subscription
    ADD CONSTRAINT webhook_subscription_pkey PRIMARY KEY (id);


--
-- Name: whitelist_user whitelist_user_phone_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.whitelist_user
    ADD CONSTRAINT whitelist_user_phone_key UNIQUE (phone);


--
-- Name: whitelist_user whitelist_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.whitelist_user
    ADD CONSTRAINT whitelist_user_pkey PRIMARY KEY (id);


--
-- Name: idx_admin_audit_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_admin_audit_created ON public.admin_audit_log USING btree (created_at DESC);


--
-- Name: idx_ai_ans_cache_scope; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_ans_cache_scope ON public.ai_answer_cache USING btree (scope_hash, quality, expires_at);


--
-- Name: idx_ai_ans_cache_vec; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_ans_cache_vec ON public.ai_answer_cache USING hnsw (question_embedding public.vector_cosine_ops);


--
-- Name: idx_ai_call_msg_session; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_call_msg_session ON public.ai_call_message USING btree (call_session_id, created_at);


--
-- Name: idx_ai_call_msg_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_call_msg_user ON public.ai_call_message USING btree (user_id, persona_id, created_at DESC);


--
-- Name: idx_ai_call_msg_user_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_call_msg_user_created ON public.ai_call_message USING btree (user_id, created_at DESC);


--
-- Name: idx_ai_call_rating_call; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_call_rating_call ON public.ai_call_rating USING btree (call_session_id);


--
-- Name: idx_ai_call_structured_call; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_call_structured_call ON public.ai_call_structured_data USING btree (call_session_id);


--
-- Name: idx_ai_conv_mem_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_conv_mem_user ON public.ai_conversation_memory USING btree (user_id, kind, created_at DESC);


--
-- Name: idx_ai_conv_mem_vec; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_conv_mem_vec ON public.ai_conversation_memory USING hnsw (embedding public.vector_cosine_ops);


--
-- Name: idx_ai_godot_event_session; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_godot_event_session ON public.ai_godot_event USING btree (call_session_id, created_at DESC);


--
-- Name: idx_ai_learning_report_call; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_learning_report_call ON public.ai_call_learning_report USING btree (call_session_id);


--
-- Name: idx_ai_session_eval_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ai_session_eval_created ON public.ai_session_evaluations USING btree (created_at DESC);


--
-- Name: idx_app_user_refcode; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_app_user_refcode ON public.app_user USING btree (referral_code) WHERE (referral_code IS NOT NULL);


--
-- Name: idx_call_session_task; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_call_session_task ON public.call_session USING btree (task_id);


--
-- Name: idx_call_usage_ledger_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_call_usage_ledger_user ON public.call_usage_ledger USING btree (user_id, created_at DESC);


--
-- Name: idx_caller_number_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_caller_number_tenant ON public.telephony_caller_number USING btree (tenant_id, is_active);


--
-- Name: idx_drawing_region_order; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_drawing_region_order ON public.kids_drawing_region USING btree (sketch_item_id, step_order);


--
-- Name: idx_keyword_route_norm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_keyword_route_norm ON public.kids_keyword_route USING btree (normalized_keyword, is_active, priority DESC);


--
-- Name: idx_kids_chat_user_peer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_chat_user_peer ON public.kids_chat_messages USING btree (user_id, peer_id, created_at DESC);


--
-- Name: idx_kids_knowledge_vectors_embedding; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_knowledge_vectors_embedding ON public.kids_knowledge_vectors USING hnsw (embedding public.vector_cosine_ops);


--
-- Name: idx_kids_progress_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_progress_user ON public.kids_learning_progress USING btree (user_id);


--
-- Name: idx_kids_usage_item_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_usage_item_created ON public.kids_study_usage_logs USING btree (item_id, created_at DESC);


--
-- Name: idx_kids_usage_source_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_usage_source_created ON public.kids_study_usage_logs USING btree (trigger_source, created_at DESC);


--
-- Name: idx_kids_usage_user_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_usage_user_created ON public.kids_study_usage_logs USING btree (user_id, created_at DESC);


--
-- Name: idx_kids_vectors_item; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_kids_vectors_item ON public.kids_knowledge_vectors USING btree (item_id);


--
-- Name: idx_story_scene_order; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_story_scene_order ON public.kids_story_scene USING btree (story_item_id, scene_order);


--
-- Name: idx_study_item_group; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_study_item_group ON public.kids_study_item USING btree (group_key, sort_order);


--
-- Name: idx_study_item_taxonomy; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_study_item_taxonomy ON public.kids_study_item USING btree (subject_id, category_id, age_group_id, difficulty, language_code);


--
-- Name: idx_study_item_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_study_item_type ON public.kids_study_item USING btree (item_type, is_active, sort_order);


--
-- Name: idx_system_error_logs_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_system_error_logs_created ON public.system_error_logs USING btree (created_at DESC);


--
-- Name: idx_system_error_logs_svc_lvl; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_system_error_logs_svc_lvl ON public.system_error_logs USING btree (service, level);


--
-- Name: idx_task_campaign_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_task_campaign_tenant ON public.task_campaign USING btree (tenant_id, status);


--
-- Name: idx_task_target_task; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_task_target_task ON public.task_target_contact USING btree (task_id, status, next_retry_at);


--
-- Name: idx_telephony_cred_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_telephony_cred_tenant ON public.telephony_provider_credential USING btree (tenant_id, provider_type, is_active);


--
-- Name: idx_user_family_rel; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_family_rel ON public.ai_user_family_member USING btree (user_id, relation);


--
-- Name: idx_user_family_uid; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_family_uid ON public.ai_user_family_member USING btree (user_id);


--
-- Name: idx_user_ref_referred; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_ref_referred ON public.app_user_referral USING btree (referred_user_id);


--
-- Name: idx_user_ref_referrer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_ref_referrer ON public.app_user_referral USING btree (referrer_user_id);


--
-- Name: idx_webhook_log_sub; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_webhook_log_sub ON public.webhook_delivery_log USING btree (subscription_id);


--
-- Name: idx_webhook_log_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_webhook_log_tenant ON public.webhook_delivery_log USING btree (tenant_id, delivered_at DESC);


--
-- Name: idx_webhook_sub_tenant; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_webhook_sub_tenant ON public.webhook_subscription USING btree (tenant_id);


--
-- Name: ai_persona_task_response ai_persona_task_response_task_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_persona_task_response
    ADD CONSTRAINT ai_persona_task_response_task_id_fkey FOREIGN KEY (task_id) REFERENCES public.ai_persona_task(id) ON DELETE SET NULL;


--
-- Name: app_user_referral app_user_referral_referred_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user_referral
    ADD CONSTRAINT app_user_referral_referred_user_id_fkey FOREIGN KEY (referred_user_id) REFERENCES public.app_user(id);


--
-- Name: app_user_referral app_user_referral_referrer_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user_referral
    ADD CONSTRAINT app_user_referral_referrer_user_id_fkey FOREIGN KEY (referrer_user_id) REFERENCES public.app_user(id);


--
-- Name: app_user app_user_referred_by_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_user
    ADD CONSTRAINT app_user_referred_by_user_id_fkey FOREIGN KEY (referred_by_user_id) REFERENCES public.app_user(id);


--
-- Name: kids_alphabet_detail kids_alphabet_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_alphabet_detail
    ADD CONSTRAINT kids_alphabet_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_calendar_detail kids_calendar_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_calendar_detail
    ADD CONSTRAINT kids_calendar_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_category kids_category_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_category
    ADD CONSTRAINT kids_category_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.kids_subject(id) ON DELETE SET NULL;


--
-- Name: kids_clock_detail kids_clock_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_clock_detail
    ADD CONSTRAINT kids_clock_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_content_tag_map kids_content_tag_map_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_content_tag_map
    ADD CONSTRAINT kids_content_tag_map_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_content_tag_map kids_content_tag_map_tag_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_content_tag_map
    ADD CONSTRAINT kids_content_tag_map_tag_id_fkey FOREIGN KEY (tag_id) REFERENCES public.kids_tag(id) ON DELETE CASCADE;


--
-- Name: kids_counting_detail kids_counting_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_counting_detail
    ADD CONSTRAINT kids_counting_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_course kids_course_age_group_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course
    ADD CONSTRAINT kids_course_age_group_id_fkey FOREIGN KEY (age_group_id) REFERENCES public.kids_age_group(id) ON DELETE SET NULL;


--
-- Name: kids_course kids_course_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course
    ADD CONSTRAINT kids_course_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.kids_category(id) ON DELETE SET NULL;


--
-- Name: kids_course kids_course_difficulty_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course
    ADD CONSTRAINT kids_course_difficulty_fkey FOREIGN KEY (difficulty) REFERENCES public.kids_difficulty(code);


--
-- Name: kids_course_item kids_course_item_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course_item
    ADD CONSTRAINT kids_course_item_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.kids_course(id) ON DELETE CASCADE;


--
-- Name: kids_course_item kids_course_item_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course_item
    ADD CONSTRAINT kids_course_item_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_course kids_course_language_code_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course
    ADD CONSTRAINT kids_course_language_code_fkey FOREIGN KEY (language_code) REFERENCES public.kids_language(code);


--
-- Name: kids_course kids_course_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_course
    ADD CONSTRAINT kids_course_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.kids_subject(id) ON DELETE SET NULL;


--
-- Name: kids_curiosity_detail kids_curiosity_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_curiosity_detail
    ADD CONSTRAINT kids_curiosity_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_drawing_detail kids_drawing_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_detail
    ADD CONSTRAINT kids_drawing_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_drawing_region kids_drawing_region_sketch_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_region
    ADD CONSTRAINT kids_drawing_region_sketch_item_id_fkey FOREIGN KEY (sketch_item_id) REFERENCES public.kids_drawing_detail(item_id) ON DELETE CASCADE;


--
-- Name: kids_drawing_submission kids_drawing_submission_sketch_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_drawing_submission
    ADD CONSTRAINT kids_drawing_submission_sketch_item_id_fkey FOREIGN KEY (sketch_item_id) REFERENCES public.kids_drawing_detail(item_id) ON DELETE SET NULL;


--
-- Name: kids_greeting_translation kids_greeting_translation_greeting_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_greeting_translation
    ADD CONSTRAINT kids_greeting_translation_greeting_id_fkey FOREIGN KEY (greeting_id) REFERENCES public.kids_greeting_template(id) ON DELETE CASCADE;


--
-- Name: kids_habit_detail kids_habit_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_habit_detail
    ADD CONSTRAINT kids_habit_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_keyword_route kids_keyword_route_target_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_keyword_route
    ADD CONSTRAINT kids_keyword_route_target_item_id_fkey FOREIGN KEY (target_item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_knowledge_vectors kids_knowledge_vectors_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_knowledge_vectors
    ADD CONSTRAINT kids_knowledge_vectors_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_maths_table_detail kids_maths_table_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_maths_table_detail
    ADD CONSTRAINT kids_maths_table_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_media_detail kids_media_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_media_detail
    ADD CONSTRAINT kids_media_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_place_detail kids_place_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_place_detail
    ADD CONSTRAINT kids_place_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_puzzle_detail kids_puzzle_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_puzzle_detail
    ADD CONSTRAINT kids_puzzle_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_quiz_detail kids_quiz_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_quiz_detail
    ADD CONSTRAINT kids_quiz_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_quote_detail kids_quote_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_quote_detail
    ADD CONSTRAINT kids_quote_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_reading_detail kids_reading_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_reading_detail
    ADD CONSTRAINT kids_reading_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_rhyme_detail kids_rhyme_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_rhyme_detail
    ADD CONSTRAINT kids_rhyme_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_story_detail kids_story_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_story_detail
    ADD CONSTRAINT kids_story_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: kids_story_scene kids_story_scene_story_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_story_scene
    ADD CONSTRAINT kids_story_scene_story_item_id_fkey FOREIGN KEY (story_item_id) REFERENCES public.kids_story_detail(item_id) ON DELETE CASCADE;


--
-- Name: kids_study_item kids_study_item_age_group_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_age_group_id_fkey FOREIGN KEY (age_group_id) REFERENCES public.kids_age_group(id) ON DELETE SET NULL;


--
-- Name: kids_study_item kids_study_item_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.kids_category(id) ON DELETE SET NULL;


--
-- Name: kids_study_item kids_study_item_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.kids_course(id) ON DELETE SET NULL;


--
-- Name: kids_study_item kids_study_item_difficulty_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_difficulty_fkey FOREIGN KEY (difficulty) REFERENCES public.kids_difficulty(code);


--
-- Name: kids_study_item kids_study_item_language_code_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_language_code_fkey FOREIGN KEY (language_code) REFERENCES public.kids_language(code);


--
-- Name: kids_study_item kids_study_item_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_study_item
    ADD CONSTRAINT kids_study_item_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.kids_subject(id) ON DELETE SET NULL;


--
-- Name: kids_user_mystery_claims kids_user_mystery_claims_mystery_box_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_user_mystery_claims
    ADD CONSTRAINT kids_user_mystery_claims_mystery_box_id_fkey FOREIGN KEY (mystery_box_id) REFERENCES public.kids_mystery_boxes(id) ON DELETE CASCADE;


--
-- Name: kids_varnamala_detail kids_varnamala_detail_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kids_varnamala_detail
    ADD CONSTRAINT kids_varnamala_detail_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.kids_study_item(id) ON DELETE CASCADE;


--
-- Name: task_campaign task_campaign_caller_number_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_campaign
    ADD CONSTRAINT task_campaign_caller_number_id_fkey FOREIGN KEY (caller_number_id) REFERENCES public.telephony_caller_number(id) ON DELETE SET NULL;


--
-- Name: task_campaign task_campaign_telephony_provider_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_campaign
    ADD CONSTRAINT task_campaign_telephony_provider_id_fkey FOREIGN KEY (telephony_provider_id) REFERENCES public.telephony_provider_credential(id);


--
-- Name: task_campaign task_campaign_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_campaign
    ADD CONSTRAINT task_campaign_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenant(id) ON DELETE CASCADE;


--
-- Name: task_campaign task_campaign_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_campaign
    ADD CONSTRAINT task_campaign_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.app_user(id) ON DELETE SET NULL;


--
-- Name: task_target_contact task_target_contact_task_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_target_contact
    ADD CONSTRAINT task_target_contact_task_id_fkey FOREIGN KEY (task_id) REFERENCES public.task_campaign(id) ON DELETE CASCADE;


--
-- Name: task_target_contact task_target_contact_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_target_contact
    ADD CONSTRAINT task_target_contact_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenant(id) ON DELETE CASCADE;


--
-- Name: telephony_caller_number telephony_caller_number_credential_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.telephony_caller_number
    ADD CONSTRAINT telephony_caller_number_credential_id_fkey FOREIGN KEY (credential_id) REFERENCES public.telephony_provider_credential(id) ON DELETE CASCADE;


--
-- Name: telephony_caller_number telephony_caller_number_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.telephony_caller_number
    ADD CONSTRAINT telephony_caller_number_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenant(id) ON DELETE CASCADE;


--
-- Name: user_billing_subscriptions user_billing_subscriptions_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_billing_subscriptions
    ADD CONSTRAINT user_billing_subscriptions_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.billing_plans(id);


--
-- Name: webhook_delivery_log webhook_delivery_log_subscription_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.webhook_delivery_log
    ADD CONSTRAINT webhook_delivery_log_subscription_id_fkey FOREIGN KEY (subscription_id) REFERENCES public.webhook_subscription(id) ON DELETE CASCADE;


--
-- Name: webhook_delivery_log webhook_delivery_log_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.webhook_delivery_log
    ADD CONSTRAINT webhook_delivery_log_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenant(id) ON DELETE CASCADE;


--
-- Name: webhook_subscription webhook_subscription_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.webhook_subscription
    ADD CONSTRAINT webhook_subscription_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.tenant(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--



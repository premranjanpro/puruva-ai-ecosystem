using System.Data;
using System.Text.Json;
using Dapper;

namespace PruvaVoice.Api.Endpoints.AiCalls;

internal static class AiCallsSchemaAndHelpers
{
    internal static async Task EnsureTablesAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS ai_campaign (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                name VARCHAR(200),
                status VARCHAR(40) DEFAULT 'draft',
                telephony_provider VARCHAR(50) DEFAULT 'livekit',
                created_at TIMESTAMPTZ DEFAULT NOW()
            );
            CREATE TABLE IF NOT EXISTS task_campaign (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                name VARCHAR(200),
                status VARCHAR(40) DEFAULT 'draft',
                created_at TIMESTAMPTZ DEFAULT NOW()
            );
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS telephony_provider VARCHAR(50) DEFAULT 'livekit';
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS billable_seconds INT NOT NULL DEFAULT 0;
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS total_amount NUMERIC(10,2) NOT NULL DEFAULT 0.00;
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS llm_provider VARCHAR(50) DEFAULT 'groq';
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS llm_model VARCHAR(120) DEFAULT '';
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS latency_telemetry JSONB NOT NULL DEFAULT '{}'::jsonb;
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS connected_at TIMESTAMPTZ NULL;
            ALTER TABLE call_session ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT NOW();
            ALTER TABLE ai_campaign ADD COLUMN IF NOT EXISTS telephony_provider VARCHAR(50) DEFAULT 'livekit';
            ALTER TABLE ai_campaign ADD COLUMN IF NOT EXISTS title VARCHAR(200) NOT NULL DEFAULT '';
            ALTER TABLE ai_campaign ADD COLUMN IF NOT EXISTS persona_id VARCHAR(100) NOT NULL DEFAULT '';
            ALTER TABLE ai_campaign ADD COLUMN IF NOT EXISTS campaign_type VARCHAR(50) NOT NULL DEFAULT 'general';
            ALTER TABLE ai_campaign ADD COLUMN IF NOT EXISTS custom_prompt TEXT NOT NULL DEFAULT '';
            ALTER TABLE ai_campaign ADD COLUMN IF NOT EXISTS custom_questions JSONB NOT NULL DEFAULT '[]'::jsonb;

            CREATE TABLE IF NOT EXISTS ai_call_message (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                call_session_id UUID NULL,
                user_id UUID NOT NULL,
                persona_id VARCHAR(100) NOT NULL,
                role VARCHAR(20) NOT NULL,
                content TEXT NOT NULL,
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS input_tokens INT NOT NULL DEFAULT 0;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS output_tokens INT NOT NULL DEFAULT 0;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS temperature DOUBLE PRECISION NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS accuracy INT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_name VARCHAR(120) NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS request_payload TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS response_payload TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS agent_task VARCHAR(80) NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_args TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_result TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_reason TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS rag_used BOOLEAN NOT NULL DEFAULT FALSE;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS embedding_info TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS cache_hit BOOLEAN NOT NULL DEFAULT FALSE;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tools_offered TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tools_called TEXT NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS memory_hits INT NOT NULL DEFAULT 0;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS ctx_tokens INT NOT NULL DEFAULT 0;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS source VARCHAR(20) NOT NULL DEFAULT 'voice';
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS msg_type VARCHAR(40) NOT NULL DEFAULT 'text';
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS payload_json JSONB NULL;
            ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS stars_delta INT NOT NULL DEFAULT 0;
            CREATE INDEX IF NOT EXISTS idx_ai_call_msg_user ON ai_call_message(user_id, persona_id, created_at DESC);
            CREATE INDEX IF NOT EXISTS idx_ai_call_msg_user_created ON ai_call_message(user_id, created_at DESC);

            CREATE TABLE IF NOT EXISTS ai_user_memory (
                user_id UUID NOT NULL,
                persona_id VARCHAR(100) NOT NULL,
                memory_summary TEXT NOT NULL DEFAULT '',
                last_topic TEXT NOT NULL DEFAULT '',
                last_user_statement TEXT NOT NULL DEFAULT '',
                last_opening_style VARCHAR(80) NOT NULL DEFAULT 'default',
                user_name VARCHAR(150) NOT NULL DEFAULT '',
                child_name VARCHAR(150) NOT NULL DEFAULT '',
                last_call_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
                total_calls INT NOT NULL DEFAULT 1,
                updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
                PRIMARY KEY (user_id, persona_id)
            );
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS last_topic TEXT NOT NULL DEFAULT '';
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS last_user_statement TEXT NOT NULL DEFAULT '';
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS last_opening_style VARCHAR(80) NOT NULL DEFAULT 'default';
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS user_name VARCHAR(150) NOT NULL DEFAULT '';
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS child_name VARCHAR(150) NOT NULL DEFAULT '';

            CREATE TABLE IF NOT EXISTS ai_call_rating (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                call_session_id UUID NOT NULL,
                user_id UUID NOT NULL,
                persona_id VARCHAR(100) NOT NULL,
                rating INT NOT NULL CHECK (rating >= 1 AND rating <= 5),
                takeaways TEXT NOT NULL DEFAULT '',
                feedback TEXT NOT NULL DEFAULT '',
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_ai_call_rating_call ON ai_call_rating(call_session_id);

            CREATE TABLE IF NOT EXISTS ai_call_structured_data (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                call_session_id UUID NOT NULL,
                user_id UUID NOT NULL,
                persona_id VARCHAR(100) NOT NULL,
                data_type VARCHAR(50) NOT NULL,
                structured_json JSONB NOT NULL,
                summary TEXT NOT NULL DEFAULT '',
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_ai_call_structured_call ON ai_call_structured_data(call_session_id);

            CREATE TABLE IF NOT EXISTS ai_user_family_member (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                user_id UUID NOT NULL,
                relation VARCHAR(50) NOT NULL,
                name VARCHAR(150) NOT NULL,
                nickname VARCHAR(100) NULL,
                age INT NULL,
                birthday VARCHAR(50) NULL,
                favorite_color VARCHAR(50) NULL,
                favorite_food VARCHAR(150) NULL,
                hobbies VARCHAR(255) NULL,
                health_notes TEXT NULL,
                preferences JSONB NOT NULL DEFAULT '{}'::jsonb,
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
                updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_user_family_uid ON ai_user_family_member(user_id);
            CREATE INDEX IF NOT EXISTS idx_user_family_rel ON ai_user_family_member(user_id, relation);

            CREATE TABLE IF NOT EXISTS ai_call_learning_report (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                call_session_id VARCHAR(100) NOT NULL,
                caller_id VARCHAR(100) NOT NULL DEFAULT '',
                duration_seconds INT NOT NULL DEFAULT 0,
                duration_formatted VARCHAR(50) NOT NULL DEFAULT '',
                curriculum_tier VARCHAR(50) NOT NULL DEFAULT 'primary',
                stars_earned INT NOT NULL DEFAULT 0,
                words_learned JSONB NOT NULL DEFAULT '[]'::jsonb,
                topics_explored JSONB NOT NULL DEFAULT '[]'::jsonb,
                parent_tip TEXT NOT NULL DEFAULT '',
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_ai_learning_report_call ON ai_call_learning_report(call_session_id);

            CREATE TABLE IF NOT EXISTS ai_godot_event (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                call_session_id VARCHAR(100) NULL,
                user_id UUID NULL,
                event_type VARCHAR(50) NOT NULL,
                event_data JSONB NOT NULL,
                response_speech TEXT NULL,
                response_action JSONB NULL,
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_ai_godot_event_session ON ai_godot_event(call_session_id, created_at DESC);

            ALTER TABLE app_user ADD COLUMN IF NOT EXISTS referral_code VARCHAR(32);
            ALTER TABLE app_user ADD COLUMN IF NOT EXISTS referred_by_user_id UUID REFERENCES app_user(id);
            ALTER TABLE app_user ADD COLUMN IF NOT EXISTS assigned_persona_id VARCHAR(100) DEFAULT 'persona_role_kids_learning';
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS user_name VARCHAR(200) DEFAULT '';
            ALTER TABLE ai_user_memory ADD COLUMN IF NOT EXISTS child_name VARCHAR(200) DEFAULT '';
            ALTER TABLE ai_call_learning_report ADD COLUMN IF NOT EXISTS child_name VARCHAR(200) DEFAULT '';
            CREATE UNIQUE INDEX IF NOT EXISTS idx_app_user_refcode ON app_user(referral_code) WHERE referral_code IS NOT NULL;

            CREATE TABLE IF NOT EXISTS app_user_referral (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                referrer_user_id UUID NOT NULL REFERENCES app_user(id),
                referred_user_id UUID NOT NULL REFERENCES app_user(id),
                reward_amount NUMERIC(12,2) NOT NULL DEFAULT 10.00,
                reward_status VARCHAR(32) NOT NULL DEFAULT 'credited',
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_user_ref_referrer ON app_user_referral(referrer_user_id);
            CREATE INDEX IF NOT EXISTS idx_user_ref_referred ON app_user_referral(referred_user_id);

            INSERT INTO app_setting(key, value, updated_at) VALUES ('referral_bonus_amount', '10.00', NOW()) ON CONFLICT (key) DO NOTHING;
            INSERT INTO app_setting(key, value, updated_at) VALUES ('referred_user_bonus_amount', '5.00', NOW()) ON CONFLICT (key) DO NOTHING;
            INSERT INTO app_setting(key, value, updated_at) VALUES ('referral_program_active', 'true', NOW()) ON CONFLICT (key) DO NOTHING;

            UPDATE app_user
            SET referral_code = 'REF' || UPPER(SUBSTRING(REPLACE(id::text, '-', ''), 1, 6))
            WHERE referral_code IS NULL OR referral_code = '';
        ");

        try
        {
            await db.ExecuteAsync("ALTER TABLE call_session ADD COLUMN IF NOT EXISTS is_outbound_ai BOOLEAN NOT NULL DEFAULT FALSE;");
        }
        catch (Exception ex)
        {
            Console.WriteLine($"[AiCallEndpoints] Note on is_outbound_ai column: {ex.Message}");
        }

        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS ai_persona_config (
                id VARCHAR(100) PRIMARY KEY,
                name VARCHAR(150) NOT NULL,
                subtitle VARCHAR(255) NOT NULL DEFAULT '',
                category VARCHAR(100) NOT NULL DEFAULT 'General',
                rate_per_minute NUMERIC(10,2) NOT NULL DEFAULT 3.00,
                system_prompt TEXT NOT NULL DEFAULT '',
                greeting_text TEXT NOT NULL DEFAULT '',
                tts_engine VARCHAR(50) NOT NULL DEFAULT 'edge',
                tts_voice VARCHAR(100) NOT NULL DEFAULT 'hi-IN-SwaraNeural',
                temperature NUMERIC(3,2) NOT NULL DEFAULT 0.35,
                custom_questions JSONB NOT NULL DEFAULT '[]'::jsonb,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
                updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );

            CREATE TABLE IF NOT EXISTS ai_campaign (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                title VARCHAR(200) NOT NULL,
                persona_id VARCHAR(100) NOT NULL,
                campaign_type VARCHAR(50) NOT NULL DEFAULT 'general',
                custom_prompt TEXT NOT NULL DEFAULT '',
                custom_questions JSONB NOT NULL DEFAULT '[]'::jsonb,
                status VARCHAR(50) NOT NULL DEFAULT 'active',
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );

            CREATE TABLE IF NOT EXISTS ai_campaign_lead (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                campaign_id UUID NOT NULL,
                phone_number VARCHAR(50) NOT NULL,
                recipient_name VARCHAR(150) NOT NULL DEFAULT '',
                status VARCHAR(50) NOT NULL DEFAULT 'pending',
                call_session_id UUID NULL,
                duration_seconds INT NOT NULL DEFAULT 0,
                extracted_responses JSONB NOT NULL DEFAULT '{}'::jsonb,
                call_summary TEXT NOT NULL DEFAULT '',
                created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
            );
        ");

        await db.ExecuteAsync(@"
            INSERT INTO ai_persona_config (id, name, subtitle, category, rate_per_minute, greeting_text, tts_engine, tts_voice, custom_questions)
            VALUES
            ('persona_role_cab_booking', 'Cab Booking Assistant', 'Voice Cab Booking & Live Rate Card', 'Cab Booking', 2.00, 'Namaste! Cab booking service mein aapka swagat hai. Aapko kahan se kahan jaana hai?', 'edge', 'hi-IN-SwaraNeural', '[{""id"":""pickup"",""label"":""Pickup Location""},{""id"":""dropoff"",""label"":""Drop Location""},{""id"":""cab_type"",""label"":""Cab Type""}]'::jsonb),
            ('persona_role_software_sales', 'Software Sales Consultant', 'Cab Fleet & Travel CRM SaaS', 'Sales & B2B', 3.00, 'Namaste! Main Travel aur Cab Software Solutions se baat kar rahi hoon. Kya aap apne cab fleet ya travel agency ke liye software dekh rahe hain?', 'edge', 'hi-IN-SwaraNeural', '[{""id"":""fleet_size"",""label"":""Fleet Size""},{""id"":""current_software"",""label"":""Current System""},{""id"":""demo_time"",""label"":""Demo Time""}]'::jsonb),
            ('persona_role_hr_interview', 'HR Mock Interviewer', 'Mock Interviews & Candidate Feedback', 'Hiring', 5.00, 'Hello! Welcome to your HR screening round. Please introduce yourself briefly.', 'edge', 'hi-IN-SwaraNeural', '[{""id"":""experience"",""label"":""Total Experience""},{""id"":""notice_period"",""label"":""Notice Period""},{""id"":""expected_ctc"",""label"":""Expected CTC""}]'::jsonb),
            ('persona_role_software_developer', 'Senior Tech Interviewer', 'Software Developer & Engineering Screening', 'Hiring', 6.00, 'Hi there! I am your Technical Assessment Interviewer for the Software Developer role. Tell me about your primary tech stack.', 'edge', 'hi-IN-SwaraNeural', '[{""id"":""tech_stack"",""label"":""Core Tech Stack""},{""id"":""system_design"",""label"":""System Design Experience""},{""id"":""notice_period"",""label"":""Notice Period""}]'::jsonb),
            ('persona_role_sales_office', 'Sales Office Executive', 'Inbound Fleet & Travel Agency Sales', 'Sales & B2B', 3.50, 'Hello! Main Sales Office se baat raha hoon. Travel packages aur fleet solutions ki details ke liye bataiye.', 'edge', 'hi-IN-MadhurNeural', '[{""id"":""lead_type"",""label"":""Customer Type""},{""id"":""destinations"",""label"":""Key Routes""}]'::jsonb),
            ('persona_role_hr_job', 'HR Job Screening Officer', 'Job Inquiries & Screening', 'Hiring', 4.00, 'Namaste! Job screening desk par swagat hai. Aap kis role ke liye apply kar rahe hain?', 'edge', 'hi-IN-SwaraNeural', '[{""id"":""role_applied"",""label"":""Role Applied""},{""id"":""experience"",""label"":""Experience""}]'::jsonb),
            ('persona_role_kids_learning', 'Kids Learning Buddy', 'Stories, Rhymes & Curiosity', 'Education', 2.50, 'Yaaay! Hello superstar! Main hoon aapki pyari Puruva AI! Aaj kya masti karein?', 'edge', 'hi-IN-SwaraNeural', '[]'::jsonb),
            ('persona_role_kids_game', 'Kids Game & Quiz Master', 'Interactive 10s Voice Game & Trivia', 'Games & Fun', 2.00, 'Welcome to the Live Quiz Arena! Ready for our first 10-second trivia challenge?', 'edge', 'hi-IN-MadhurNeural', '[]'::jsonb),
            ('persona_role_romantic_chat', 'Romantic Companion', 'Sweet, Caring & Comforting', 'Companionship', 5.00, 'Hey there! How was your day today? I was waiting to talk to you.', 'edge', 'hi-IN-SwaraNeural', '[]'::jsonb),
            ('persona_role_parents_care', 'Parents Care Assistant', 'Health, Routine & Daily Checks', 'Family & Health', 3.00, 'Pranam! Aapki sehat kaisi hai? Aaj ki dawai le li aapne?', 'edge', 'hi-IN-SwaraNeural', '[{""id"":""medicine_taken"",""label"":""Medicine Status""},{""id"":""bp_sugar"",""label"":""BP/Sugar Check""}]'::jsonb),
            ('persona_role_english_tutor', 'Spoken English Coach', 'Practice English with Hinglish guidance', 'Learning', 4.00, 'Hello! Ready to practice your spoken English today? Speak in English and I will guide you.', 'edge', 'hi-IN-SwaraNeural', '[]'::jsonb)
            ON CONFLICT (id) DO NOTHING;
        ");
    }

    internal static async Task<(string apiKey, string apiSecret, string url)> GetLiveKitConfigAsync(IDbConnection db)
    {
        var fallbackUrl = Environment.GetEnvironmentVariable("LiveKit__Url") ?? "ws://livekit:7880";
        var fallbackKey = Environment.GetEnvironmentVariable("LiveKit__ApiKey") ?? "devkey";
        var fallbackSecret = Environment.GetEnvironmentVariable("LiveKit__ApiSecret") ?? "devsecretkeyshouldbe48characterslongforsecurity!";
        try
        {
            var credJson = await db.ExecuteScalarAsync<string?>(
                "SELECT config_json::text FROM integration_credential WHERE provider_type='livekit' AND is_active=true LIMIT 1");
            if (!string.IsNullOrWhiteSpace(credJson))
            {
                var config = JsonSerializer.Deserialize<Dictionary<string, string>>(credJson);
                if (config != null)
                {
                    var key = config.TryGetValue("apiKey", out var ak) && !string.IsNullOrWhiteSpace(ak) ? ak : fallbackKey;
                    var sec = config.TryGetValue("apiSecret", out var asec) && !string.IsNullOrWhiteSpace(asec) ? asec : fallbackSecret;
                    var url = config.TryGetValue("url", out var u) && !string.IsNullOrWhiteSpace(u) ? u : fallbackUrl;
                    return (key, sec, url);
                }
            }
        }
        catch { /* integration_credential table may not exist; use env/default fallback */ }
        return (fallbackKey, fallbackSecret, fallbackUrl);
    }

    internal static string ResolvePublicLiveKitUrl(string rawUrl, string? requestHost)
    {
        if (string.IsNullOrWhiteSpace(rawUrl) || string.IsNullOrWhiteSpace(requestHost))
            return rawUrl;

        if (Uri.TryCreate(rawUrl, UriKind.Absolute, out var uri))
        {
            var host = uri.Host.ToLowerInvariant();
            if (host == "localhost" || host == "127.0.0.1" || host == "livekit")
            {
                var builder = new UriBuilder(uri) { Host = requestHost };
                return builder.Uri.ToString().TrimEnd('/');
            }
        }
        return rawUrl;
    }
}

public record StartAiCallDto(string PersonaId, string Language, string Gender, string? TtsProvider = null, string? Pitch = null, string? Rate = null);
public record EndAiCallDto(int DurationSeconds, string? RecordingFile, string? LlmProvider = null, string? LlmModel = null, string? LatencyTelemetry = null);
public record AiSettingsDto(string Mode, string? Whitelist, string? Blacklist);
public record AiTurnDto(string Role, string Content);
public record AppendTurnDto(
    string? CallId,
    string? UserId,
    string PersonaId,
    string Role,
    string Content,
    int InputTokens = 0,
    int OutputTokens = 0,
    double? Temperature = null,
    int? Accuracy = null,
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
    int CtxTokens = 0,
    string? Source = "voice",
    string? MsgType = "text",
    string? PayloadJson = null,
    int StarsDelta = 0
);
public record SaveAiMemoryDto(string? CallId, string? UserId, string PersonaId, List<AiTurnDto>? Turns, string? MemorySummary, string? LastTopic = null, string? LastUserStatement = null, string? LastOpeningStyle = null, string? UserName = null);
public record RateAiCallDto(int Rating, string? PersonaId, string? Takeaways, string? Feedback);
public record SaveStructuredDataDto(string? CallSessionId, string? UserId, string? PersonaId, string? DataType, string? StructuredJson, string? Summary);
public record UpdateAiPersonaDto(string? Name, string? Subtitle, string? Category, decimal? RatePerMinute, string? SystemPrompt, string? GreetingText, string? TtsEngine, string? TtsVoice, string? CustomQuestionsJson, bool? IsActive);
public record CreateAiPersonaDto(string Id, string Name, string Subtitle, string Category, decimal RatePerMinute, string? SystemPrompt, string? GreetingText, string? TtsEngine, string? TtsVoice, string? CustomQuestionsJson, bool? IsActive);
public record TriggerAiCallDto(string TargetPhoneOrUsername, string PersonaId, string? CampaignId = null, string? LeadId = null);
public record CreateAiCampaignDto(string Title, string PersonaId, string? CampaignType, string? CustomPrompt, string? CustomQuestionsJson, List<string> PhoneNumbers, string? TelephonyProvider = "livekit");
public record BridgeAiCallDto(string RoomName, string? DesiredGender = "female", string? Requirement = null, string? CallerUserId = null, string? City = null, string? Language = null, string? ConfirmedHostId = null, bool ForceConnectAlternate = false, string? TargetUsername = null);
public record SendChatRestDto(Guid RecipientId, string Text, string? MessageType = "text");
public record UpsertFamilyMemberDto(Guid? Id, string? UserId, string Relation, string Name, string? Nickname = null, int? Age = null, string? Birthday = null, string? FavoriteColor = null, string? FavoriteFood = null, string? Hobbies = null, string? HealthNotes = null, string? PreferencesJson = null);
public record KidsProgressUpsertDto(Guid UserId, string? ChildName = null, string? AgeGroup = null, string? PreferredLanguage = null, int StarsDelta = 0, int CurrentLevel = 1, string? TopicsCompletedJson = null, string? TopicMasteryJson = null, string? FavoriteWorld = null, string? NextRecommendation = null, string? IdempotencyKey = null);

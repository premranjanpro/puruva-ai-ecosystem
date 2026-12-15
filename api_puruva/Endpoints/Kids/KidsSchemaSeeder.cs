using System.Data;
using Dapper;

namespace PruvaVoice.Api.Endpoints.Kids;

internal static class KidsSchemaSeeder
{
    private static bool _adventureTableReady = false;
    private static bool _kidsContentTablesReady = false;

    internal static async Task EnsureSocialTablesAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS kids_friend_link (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                user_id UUID NOT NULL,
                friend_user_id UUID NOT NULL,
                friend_name TEXT DEFAULT 'Buddy',
                parent_approved BOOLEAN NOT NULL DEFAULT TRUE,
                created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                UNIQUE(user_id, friend_user_id)
            );");
    }

    internal static async Task EnsureAdventureWorldsSeededAsync(IDbConnection db)
    {
        if (!_adventureTableReady)
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_adventure_world (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    title_hi TEXT NOT NULL DEFAULT '',
                    description TEXT NOT NULL DEFAULT '',
                    emoji TEXT NOT NULL DEFAULT '🌟',
                    image_url TEXT NOT NULL DEFAULT '',
                    color_hex TEXT NOT NULL DEFAULT '#10B981',
                    difficulty TEXT NOT NULL DEFAULT 'Easy',
                    age_range TEXT NOT NULL DEFAULT '4-12 yrs',
                    estimated_minutes INT NOT NULL DEFAULT 10,
                    scene_file TEXT NOT NULL DEFAULT '',
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    is_godot_enabled BOOLEAN NOT NULL DEFAULT TRUE,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );");
            _adventureTableReady = true;
        }

        var count = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_adventure_world");
        if (count == 0)
        {
            var seeds = new[]
            {
                new { Id = "jungle_mystery_01", Title = "Jungle Mystery", TitleHi = "जंगल रहस्य", Description = "Chhota haathi bachao aur bandar ke saath rahasya kholo!", Emoji = "🌴", ImageUrl = "", ColorHex = "#10B981", Difficulty = "Easy", AgeRange = "4-8 yrs", EstimatedMinutes = 12, SceneFile = "JungleMystery.tscn", SortOrder = 1, IsActive = true, IsGodotEnabled = true },
                new { Id = "solar_system_01", Title = "Space Adventure", TitleHi = "अंतरिक्ष यात्रा", Description = "Rocket mein udke grahon aur sitaron ki sair karo!", Emoji = "🚀", ImageUrl = "", ColorHex = "#8B5CF6", Difficulty = "Easy", AgeRange = "5-10 yrs", EstimatedMinutes = 10, SceneFile = "SpaceAdventure.tscn", SortOrder = 2, IsActive = true, IsGodotEnabled = true },
                new { Id = "zoo_explorer_01", Title = "3D Zoo", TitleHi = "3D चिड़ियाघर", Description = "Sher, haathi aur giraffe ke baare mein mazedaar baatein seekho!", Emoji = "🦁", ImageUrl = "", ColorHex = "#F59E0B", Difficulty = "Easy", AgeRange = "3-8 yrs", EstimatedMinutes = 10, SceneFile = "ZooAdventure.tscn", SortOrder = 3, IsActive = true, IsGodotEnabled = true },
                new { Id = "science_museum_01", Title = "Science World", TitleHi = "विज्ञान जगत", Description = "Volcano aur magnet experiments khud karke dekho!", Emoji = "🔬", ImageUrl = "", ColorHex = "#06B6D4", Difficulty = "Medium", AgeRange = "6-12 yrs", EstimatedMinutes = 12, SceneFile = "ScienceWorld.tscn", SortOrder = 4, IsActive = true, IsGodotEnabled = true },
                new { Id = "museum_adventure", Title = "Museum Adventure", TitleHi = "संग्रहालय यात्रा", Description = "Dinosaur fossils aur purani duniya ke raaz khojo!", Emoji = "🏛️", ImageUrl = "", ColorHex = "#A855F7", Difficulty = "Medium", AgeRange = "6-11 yrs", EstimatedMinutes = 12, SceneFile = "MuseumAdventure.tscn", SortOrder = 5, IsActive = true, IsGodotEnabled = true },
                new { Id = "water_park", Title = "Water Park", TitleHi = "जल उद्यान", Description = "Water slides aur paani ke vigyan ke saath khelo!", Emoji = "💦", ImageUrl = "", ColorHex = "#0EA5E9", Difficulty = "Easy", AgeRange = "4-9 yrs", EstimatedMinutes = 8, SceneFile = "WaterPark.tscn", SortOrder = 6, IsActive = true, IsGodotEnabled = true },
                new { Id = "india_adventure", Title = "India Adventure", TitleHi = "भारत यात्रा", Description = "Taj Mahal se Himalayas tak Bharat ki yatra karo!", Emoji = "🇮🇳", ImageUrl = "", ColorHex = "#F97316", Difficulty = "Easy", AgeRange = "5-12 yrs", EstimatedMinutes = 15, SceneFile = "IndiaAdventure.tscn", SortOrder = 7, IsActive = true, IsGodotEnabled = true },
                new { Id = "puruva_school", Title = "Puruva School", TitleHi = "पुरुवा स्कूल", Description = "ABC, ginti aur drawing mazedaar class mein seekho!", Emoji = "🏫", ImageUrl = "", ColorHex = "#EC4899", Difficulty = "Easy", AgeRange = "3-7 yrs", EstimatedMinutes = 10, SceneFile = "SchoolAdventure.tscn", SortOrder = 8, IsActive = true, IsGodotEnabled = true },
                new { Id = "park_adventure", Title = "3D Park", TitleHi = "3D पार्क", Description = "Jhoolon aur pedon ke beech प्रकृति ko samjho!", Emoji = "🌳", ImageUrl = "", ColorHex = "#22C55E", Difficulty = "Easy", AgeRange = "3-8 yrs", EstimatedMinutes = 8, SceneFile = "ParkAdventure.tscn", SortOrder = 9, IsActive = true, IsGodotEnabled = true },
                new { Id = "city_adventure", Title = "3D City", TitleHi = "3D शहर", Description = "Traffic rules, fire station aur city helpers se milo!", Emoji = "🏙️", ImageUrl = "", ColorHex = "#6366F1", Difficulty = "Medium", AgeRange = "5-10 yrs", EstimatedMinutes = 10, SceneFile = "CityAdventure.tscn", SortOrder = 10, IsActive = true, IsGodotEnabled = true },
                new { Id = "hill_station_adventure", Title = "3D Hill Station", TitleHi = "हिल स्टेशन", Description = "Pahadon, baadalon aur toy train ki yatra karo!", Emoji = "⛰️", ImageUrl = "", ColorHex = "#14B8A6", Difficulty = "Easy", AgeRange = "4-11 yrs", EstimatedMinutes = 10, SceneFile = "HillStationAdventure.tscn", SortOrder = 11, IsActive = true, IsGodotEnabled = true },
            };

            foreach (var s in seeds)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO kids_adventure_world
                        (id, title, title_hi, description, emoji, image_url, color_hex,
                         difficulty, age_range, estimated_minutes, scene_file, sort_order, is_active, is_godot_enabled)
                    VALUES
                        (@Id, @Title, @TitleHi, @Description, @Emoji, @ImageUrl, @ColorHex,
                         @Difficulty, @AgeRange, @EstimatedMinutes, @SceneFile, @SortOrder, @IsActive, @IsGodotEnabled)
                    ON CONFLICT (id) DO NOTHING", s);
            }
        }
    }

    internal static async Task<string> ComputeAdventureWorldsVersionAsync(IDbConnection db)
    {
        var row = await db.QuerySingleAsync<dynamic>(@"
            SELECT
                COALESCE(MAX(EXTRACT(EPOCH FROM updated_at))::bigint, 0) AS max_epoch,
                COUNT(*)::int AS total_count,
                COALESCE(SUM(CASE WHEN is_active THEN 1 ELSE 0 END), 0)::int AS active_count,
                COALESCE(SUM(sort_order), 0)::int AS sort_sum
            FROM kids_adventure_world");
        return $"v_{row.max_epoch}_{row.total_count}_{row.active_count}_{row.sort_sum}";
    }

    internal static async Task EnsureEmbeddingProviderSeedAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            INSERT INTO ai_provider_pool (id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, is_active, extra_config_json)
            VALUES ('embed_gemini_1', 'embedding', 'gemini', 'gemini-embedding-001', '', 'Gemini Embeddings 768-d (Add Key)', 'priority', TRUE, 1, TRUE, '{""dim"":768}'::jsonb)
            ON CONFLICT (id) DO NOTHING;");
    }

    internal static async Task EnsureKidsContentSeededAsync(IDbConnection db)
    {
        if (!_kidsContentTablesReady)
        {
            await db.ExecuteAsync(@"
                CREATE TABLE IF NOT EXISTS kids_notification (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    body TEXT NOT NULL DEFAULT '',
                    category TEXT NOT NULL DEFAULT 'Daily Quest',
                    class_level TEXT NOT NULL DEFAULT 'All',
                    age_min INT NOT NULL DEFAULT 3,
                    age_max INT NOT NULL DEFAULT 12,
                    emoji TEXT NOT NULL DEFAULT '🔔',
                    image_url TEXT NOT NULL DEFAULT '',
                    action_type TEXT NOT NULL DEFAULT 'open_dashboard',
                    action_target TEXT NOT NULL DEFAULT '',
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS kids_answer_history (
                    id BIGSERIAL PRIMARY KEY,
                    user_id TEXT NOT NULL DEFAULT '',
                    call_id TEXT NOT NULL DEFAULT '',
                    question_id TEXT NOT NULL DEFAULT '',
                    session_id TEXT NULL,
                    answer_text TEXT NOT NULL DEFAULT '',
                    pattern TEXT NOT NULL DEFAULT '',
                    difficulty TEXT NOT NULL DEFAULT 'Easy',
                    child_answer TEXT NOT NULL DEFAULT '',
                    correct_answer TEXT NOT NULL DEFAULT '',
                    is_correct BOOLEAN NOT NULL DEFAULT FALSE,
                    input_mode TEXT NOT NULL DEFAULT 'voice',
                    stars_earned INT NOT NULL DEFAULT 0,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS ai_provider_pool (
                    id TEXT PRIMARY KEY,
                    service_type TEXT NOT NULL,
                    provider TEXT NOT NULL,
                    model_name TEXT NOT NULL,
                    api_key TEXT NOT NULL DEFAULT '',
                    label TEXT NOT NULL DEFAULT '',
                    routing_mode TEXT NOT NULL DEFAULT 'priority',
                    is_default BOOLEAN NOT NULL DEFAULT FALSE,
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE,
                    extra_config_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS ai_session_model_log (
                    id BIGSERIAL PRIMARY KEY,
                    call_id TEXT NOT NULL DEFAULT '',
                    user_id TEXT NOT NULL DEFAULT '',
                    llm_provider TEXT NOT NULL DEFAULT '',
                    llm_model TEXT NOT NULL DEFAULT '',
                    tts_provider TEXT NOT NULL DEFAULT '',
                    stt_provider TEXT NOT NULL DEFAULT '',
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS kids_age_group (
                    id TEXT PRIMARY KEY,
                    label TEXT NOT NULL,
                    class_label TEXT NOT NULL DEFAULT '',
                    age_min INT NOT NULL DEFAULT 3,
                    age_max INT NOT NULL DEFAULT 12,
                    sort_order INT NOT NULL DEFAULT 10,
                    is_active BOOLEAN NOT NULL DEFAULT TRUE
                );

                ALTER TABLE user_presence ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ DEFAULT now();
                ALTER TABLE user_presence ADD COLUMN IF NOT EXISTS online_since TIMESTAMPTZ NULL;

                CREATE TABLE IF NOT EXISTS user_device (
                    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                    user_id UUID NOT NULL,
                    device_id TEXT,
                    fcm_token TEXT,
                    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                CREATE TABLE IF NOT EXISTS kids_app_control (
                    id INT PRIMARY KEY DEFAULT 1,
                    is_app_online BOOLEAN NOT NULL DEFAULT TRUE,
                    offline_title TEXT NOT NULL DEFAULT 'Puruva abhi rest kar rahi hai 🌙',
                    offline_message TEXT NOT NULL DEFAULT 'Thodi der baad wapas aana champ! Tab tak apna favourite book padho.',
                    offline_until TIMESTAMPTZ NULL,
                    allow_offline_games BOOLEAN NOT NULL DEFAULT TRUE,
                    allow_voice_ai BOOLEAN NOT NULL DEFAULT TRUE,
                    allow_godot_3d BOOLEAN NOT NULL DEFAULT TRUE,
                    allow_social_lobby BOOLEAN NOT NULL DEFAULT TRUE,
                    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );

                ALTER TABLE kids_app_control ADD COLUMN IF NOT EXISTS offline_until TIMESTAMPTZ NULL;
                ALTER TABLE kids_answer_history ADD COLUMN IF NOT EXISTS session_id TEXT NULL;
                ALTER TABLE kids_answer_history ADD COLUMN IF NOT EXISTS answer_text TEXT NOT NULL DEFAULT '';

                INSERT INTO kids_app_control (id) VALUES (1) ON CONFLICT (id) DO NOTHING;");
            _kidsContentTablesReady = true;
        }

        await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);

        var notifCount = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM kids_notification");
        if (notifCount == 0)
        {
            await db.ExecuteAsync(@"
                INSERT INTO kids_notification
                    (id, title, body, category, class_level, age_min, age_max, emoji, action_type, action_target, is_active)
                VALUES
                    ('notif_daily_mystery', '🎁 Aaj ka Mystery Box Khulo!', 'Sahi jawab do aur 5 bonus stars jeeto!', 'Mystery Alert', 'All', 3, 12, '🎁', 'open_mystery_box', '', TRUE),
                    ('notif_jungle_story', '🌴 Jungle Mystery Adventure Ready!', 'Chhote Haathi ko dhoondhne Puruva ke saath chalo!', 'Daily Quest', 'All', 4, 10, '🌴', 'open_adventure', 'jungle_mystery_01', TRUE)
                ON CONFLICT (id) DO NOTHING");
        }
    }

    internal static async Task<dynamic> GetAndAutoResumeAppControlAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            UPDATE kids_app_control
            SET is_app_online = TRUE,
                offline_until = NULL,
                updated_at = now()
            WHERE id = 1
              AND is_app_online = FALSE
              AND offline_until IS NOT NULL
              AND offline_until <= now()");
        return await db.QuerySingleAsync<dynamic>("SELECT * FROM kids_app_control WHERE id = 1");
    }

    internal static Task<string> ComputeKidsContentVersionAsync(IDbConnection db)
        => KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
}

public record KidsMatchmakingDto(Guid UserId, string? ChildName = "Champion", string? AgeBand = "6-8", string? GameId = "memory_match", string? CallMode = "audio_video");
public record KidsAddFriendDto(Guid UserId, Guid FriendUserId, string? FriendName = "Buddy");
public record KidsFriendCallDto(Guid UserId, Guid FriendUserId, string? CallMode = "audio_video", string? GameId = "memory_match");
public record UpsertKidsAdventureDto(
    string? Id = null,
    string? Title = null,
    string? TitleHi = null,
    string? Description = null,
    string? Emoji = null,
    string? ImageUrl = null,
    string? ColorHex = null,
    string? Difficulty = null,
    string? AgeRange = null,
    int EstimatedMinutes = 0,
    string? SceneFile = null,
    int SortOrder = -1,
    bool? IsActive = null,
    bool? IsGodotEnabled = null
);
public record ReorderKidsAdventureItemDto(string Id, int SortOrder);
public record ReorderKidsAdventuresDto(List<ReorderKidsAdventureItemDto> Items);
public record UpsertKidsResourceDto(
    string? Id = null,
    string? ResourceType = null,
    string? Category = null,
    string? ClassLevel = null,
    string? AgeGroupId = null,
    int AgeMin = 0,
    int AgeMax = 0,
    string? Language = null,
    string? Difficulty = null,
    string? Tags = null,
    string? AiPersonaHint = null,
    string? Title = null,
    string? PromptText = null,
    string? OptionsJson = null,
    string? OptionImagesJson = null,
    string? PuzzleConfigJson = null,
    string? ScreensJson = null,
    string? AcceptedAnswersJson = null,
    int? CorrectIndex = null,
    string? HintText = null,
    string? Explanation = null,
    string? StoryContent = null,
    string? MoralText = null,
    string? ImageUrl = null,
    string? Emoji = null,
    int RewardStars = 0,
    string? WorldTag = null,
    int? SortOrder = null,
    bool? IsActive = null,
    string? GroupKey = null,
    string? GroupName = null
);
public record UpsertKidsNotificationDto(
    string? Id = null,
    string? Title = null,
    string? Body = null,
    string? Category = null,
    string? ClassLevel = null,
    int AgeMin = 0,
    int AgeMax = 0,
    string? Emoji = null,
    string? ImageUrl = null,
    string? ActionType = null,
    string? ActionTarget = null,
    bool? IsActive = null,
    bool? SendPush = false
);
public record UpsertKidsAgeGroupDto(
    string? Id = null,
    string? Label = null,
    string? ClassLabel = null,
    int AgeMin = 3,
    int AgeMax = 12,
    int? SortOrder = 10,
    bool? IsActive = true
);
public record UpdateKidsAppControlDto(
    bool? IsAppOnline = null,
    string? OfflineTitle = null,
    string? OfflineMessage = null,
    DateTimeOffset? OfflineUntil = null,
    int? DurationMinutes = null,
    bool? ClearOfflineUntil = null,
    bool? AllowOfflineGames = null,
    bool? AllowVoiceAi = null,
    bool? AllowGodot3d = null,
    bool? AllowSocialLobby = null
);
public record AdminKidsCallDto(
    string TargetType = "all",
    Guid? TargetUserId = null,
    string? AgeGroup = null,
    string? CallMode = "video",
    string? CallerName = "Puruva Admin"
);
public record RecordKidsAnswerDto(
    string? UserId = "",
    string? CallId = "",
    string? QuestionId = "",
    string? Pattern = "quiz",
    string? Difficulty = "Easy",
    string? ChildAnswer = "",
    string? CorrectAnswer = "",
    bool IsCorrect = false,
    string? InputMode = "voice",
    int StarsEarned = 0
);
public record UpsertAiProviderDto(
    string? Id = null,
    string? ServiceType = "llm",
    string? Provider = "groq",
    string? ModelName = "",
    string? ApiKey = "",
    string? Label = "",
    string? RoutingMode = "priority",
    bool? IsDefault = false,
    int? SortOrder = 10,
    bool? IsActive = true,
    string? ExtraConfigJson = "{}"
);
public record SessionModelLogDto(
    string? CallId = "",
    string? UserId = "",
    string? LlmProvider = "",
    string? LlmModel = "",
    string? TtsProvider = "",
    string? SttProvider = ""
);
public record KidsPresenceHeartbeatDto(
    string? UserId = "",
    string? Status = "online",
    string? Name = null,
    int? Age = null,
    string? City = null,
    string? Language = null,
    string? Gender = null
);
public record AdminUpdateKidUserDto(
    string? Name = null,
    int? Age = null,
    string? City = null,
    string? Language = null,
    string? Gender = null,
    string? Status = null
);
public record KidsConcernCreateDto(string UserId, string ConcernText, string? ContactPreference = "call");
public record KidsDailyClaimDto(string UserId);
public record KidsMemoryUpsertDto(string UserId, string FactKey, string FactValue);

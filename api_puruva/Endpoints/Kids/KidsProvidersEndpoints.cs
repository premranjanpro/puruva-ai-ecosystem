using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsProvidersEndpoints
{
    public static void MapKidsProvidersEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        admin.MapGet("/api/admin/ai-providers", async (string? service_type, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var cnt = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM ai_provider_pool");
            if (cnt == 0)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO ai_provider_pool (id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, is_active, extra_config_json) VALUES
                    ('llm_groq_1', 'llm', 'groq', 'qwen/qwen3.8-27b', '', 'Groq Qwen 3.8 (Default Free)', 'priority', TRUE, 1, TRUE, '{""max_tokens"":250}'::jsonb),
                    ('llm_groq_2', 'llm', 'groq', 'openai/gpt-oss-20b', '', 'Groq GPT-OSS 20B (Failover)', 'priority', FALSE, 2, TRUE, '{""max_tokens"":650}'::jsonb),
                    ('llm_gemini_1', 'llm', 'gemini', 'gemini-2.5-flash', '', 'Gemini 2.5 Flash (Add Key to Enable)', 'priority', FALSE, 3, FALSE, '{""live_audio"":true}'::jsonb),
                    ('tts_edge_1', 'tts', 'edge', 'hi-IN-SwaraNeural', '', 'Microsoft Edge-TTS Hindi (Default Free)', 'priority', TRUE, 1, TRUE, '{""pitch"":""+20Hz"",""rate"":""+18%"",""streaming"":true}'::jsonb),
                    ('tts_sarvam_1', 'tts', 'sarvam', 'bulbul:v2', '', 'Sarvam AI Bulbul Hindi (Add Key)', 'priority', FALSE, 2, FALSE, '{""speaker"":""meera"",""streaming"":true}'::jsonb),
                    ('tts_cartesia_1', 'tts', 'cartesia', 'sonic-2', '', 'Cartesia Sonic-2 Ultra-Low Latency', 'priority', FALSE, 3, FALSE, '{""streaming"":true}'::jsonb),
                    ('stt_groq_1', 'stt', 'groq', 'whisper-large-v3-turbo', '', 'Groq Whisper Turbo (Default Free)', 'priority', TRUE, 1, TRUE, '{""language"":""hi""}'::jsonb),
                    ('stt_deepgram_1', 'stt', 'deepgram', 'nova-3', '', 'Deepgram Nova-3 Streaming (Add Key)', 'priority', FALSE, 2, FALSE, '{""streaming"":true,""language"":""multi""}'::jsonb),
                    ('stt_sarvam_1', 'stt', 'sarvam', 'saarika:v2', '', 'Sarvam Saarika v2 Indian STT (Add Key)', 'priority', FALSE, 3, FALSE, '{""streaming"":true}'::jsonb)
                    ON CONFLICT (id) DO NOTHING;");
            }
            await KidsSchemaSeeder.EnsureEmbeddingProviderSeedAsync(db);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, service_type, provider, model_name,
                       CASE WHEN length(api_key) > 8 THEN left(api_key, 4) || '••••' || right(api_key, 4) ELSE '' END AS api_key_masked,
                       (length(api_key) > 0) AS has_api_key,
                       label, routing_mode, is_default, sort_order, is_active, extra_config_json::text AS extra_config_json, updated_at
                FROM ai_provider_pool
                WHERE (@Svc IS NULL OR @Svc = '' OR service_type = @Svc)
                ORDER BY service_type ASC, is_default DESC, sort_order ASC",
                new { Svc = service_type });
            return Results.Ok(new { success = true, providers = rows });
        });

        admin.MapPost("/api/admin/ai-providers", async (UpsertAiProviderDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"{dto.ServiceType}_{dto.Provider}_{Guid.NewGuid().ToString("N")[..6]}" : dto.Id.Trim();
            if (dto.IsDefault == true)
            {
                await db.ExecuteAsync("UPDATE ai_provider_pool SET is_default = FALSE WHERE service_type = @Svc", new { Svc = dto.ServiceType });
            }
            await db.ExecuteAsync(@"
                INSERT INTO ai_provider_pool (id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, is_active, extra_config_json, updated_at)
                VALUES (@Id, @ServiceType, @Provider, @ModelName, @ApiKey, @Label, @RoutingMode, @IsDefault, @SortOrder, @IsActive, @ExtraJson::jsonb, now())
                ON CONFLICT (id) DO UPDATE SET
                    provider = EXCLUDED.provider,
                    model_name = EXCLUDED.model_name,
                    api_key = CASE WHEN EXCLUDED.api_key <> '' THEN EXCLUDED.api_key ELSE ai_provider_pool.api_key END,
                    label = EXCLUDED.label,
                    routing_mode = EXCLUDED.routing_mode,
                    is_default = EXCLUDED.is_default,
                    sort_order = EXCLUDED.sort_order,
                    is_active = EXCLUDED.is_active,
                    extra_config_json = EXCLUDED.extra_config_json,
                    updated_at = now()",
                new
                {
                    Id = id,
                    ServiceType = dto.ServiceType ?? "llm",
                    Provider = dto.Provider ?? "groq",
                    ModelName = dto.ModelName ?? "",
                    ApiKey = dto.ApiKey ?? "",
                    Label = dto.Label ?? "",
                    RoutingMode = string.IsNullOrWhiteSpace(dto.RoutingMode) ? "priority" : dto.RoutingMode,
                    IsDefault = dto.IsDefault ?? false,
                    SortOrder = dto.SortOrder ?? 10,
                    IsActive = dto.IsActive ?? true,
                    ExtraJson = string.IsNullOrWhiteSpace(dto.ExtraConfigJson) ? "{}" : dto.ExtraConfigJson
                });
            return Results.Ok(new { success = true, id });
        });

        admin.MapDelete("/api/admin/ai-providers/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM ai_provider_pool WHERE id = @Id", new { Id = id });
            return Results.Ok(new { success = true });
        });

        app.MapGet("/api/ai/providers/resolve", async (string? service_type, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            var expectedToken = config["AI_SERVICE_TOKEN"];
            if (!string.IsNullOrWhiteSpace(expectedToken))
            {
                var provided = ctx.Request.Headers["X-Service-Token"].FirstOrDefault();
                var isAdmin = ctx.User?.IsInRole("admin") == true;
                if (!isAdmin && !string.Equals(provided, expectedToken, StringComparison.Ordinal))
                    return Results.Unauthorized();
            }
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            await KidsSchemaSeeder.EnsureEmbeddingProviderSeedAsync(db);
            var rows = (await db.QueryAsync<dynamic>(@"
                SELECT id, service_type, provider, model_name, api_key, label, routing_mode, is_default, sort_order, extra_config_json::text AS extra_config_json
                FROM ai_provider_pool
                WHERE is_active = TRUE AND (@Svc IS NULL OR @Svc = '' OR service_type = @Svc)
                ORDER BY is_default DESC, sort_order ASC",
                new { Svc = service_type })).ToList();
            return Results.Ok(new { success = true, providers = rows });
        });

        app.MapPost("/api/ai/sessions/model-log", async (SessionModelLogDto dto, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            await db.ExecuteAsync(@"
                INSERT INTO ai_session_model_log (call_id, user_id, llm_provider, llm_model, tts_provider, stt_provider)
                VALUES (@CallId, @UserId, @LlmProvider, @LlmModel, @TtsProvider, @SttProvider)",
                new { dto.CallId, dto.UserId, dto.LlmProvider, dto.LlmModel, dto.TtsProvider, dto.SttProvider });
            return Results.Ok(new { success = true });
        });

        admin.MapGet("/api/admin/ai-sessions/models", async (int? limit, IDbConnection db) =>
        {
            await KidsSchemaSeeder.EnsureKidsContentSeededAsync(db);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, call_id, user_id, llm_provider, llm_model, tts_provider, stt_provider, created_at
                FROM ai_session_model_log
                ORDER BY created_at DESC
                LIMIT @Lim",
                new { Lim = Math.Clamp(limit ?? 50, 1, 200) });
            return Results.Ok(new { success = true, logs = rows });
        });
    }
}

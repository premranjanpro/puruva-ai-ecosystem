using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace PruvaVoice.Api.Endpoints;

public static class KidsRagEndpoints
{
    internal static async Task EnsureVectorSchemaAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE EXTENSION IF NOT EXISTS vector;
            CREATE TABLE IF NOT EXISTS kids_knowledge_vectors (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                source_type VARCHAR(64) NOT NULL,
                source_id VARCHAR(128) NOT NULL,
                title TEXT NOT NULL,
                content_text TEXT NOT NULL,
                embedding vector(384) NOT NULL,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                UNIQUE (source_type, source_id)
            );
            CREATE INDEX IF NOT EXISTS idx_kids_knowledge_vectors_embedding
                ON kids_knowledge_vectors USING hnsw (embedding vector_cosine_ops);
        ");
    }

    public static void MapKidsRagEndpoints(this WebApplication app)
    {
        static bool IsAuthorizedServiceOrAdmin(HttpContext ctx, IConfiguration config)
        {
            if (ctx.User?.IsInRole("admin") == true) return true;
            var expected = config["AI_SERVICE_TOKEN"];
            if (string.IsNullOrWhiteSpace(expected)) return true;
            var provided = ctx.Request.Headers["X-Service-Token"].FirstOrDefault();
            return string.Equals(provided, expected, StringComparison.Ordinal);
        }

        app.MapPost("/api/kids/rag/index", async (KidsRagIndexDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (dto.Embedding == null || dto.Embedding.Length == 0)
                return Results.BadRequest(new { error = "Embedding vector is required." });

            var vecStr = "[" + string.Join(",", dto.Embedding.Select(v => v.ToString(System.Globalization.CultureInfo.InvariantCulture))) + "]";

            await db.ExecuteAsync(@"
                INSERT INTO kids_knowledge_vectors (source_type, source_id, title, content_text, embedding, updated_at)
                VALUES (@SourceType, @SourceId, @Title, @ContentText, @Vec::vector, now())
                ON CONFLICT (source_type, source_id) DO UPDATE
                SET title = EXCLUDED.title,
                    content_text = EXCLUDED.content_text,
                    embedding = EXCLUDED.embedding,
                    updated_at = now();",
                new
                {
                    dto.SourceType,
                    dto.SourceId,
                    dto.Title,
                    dto.ContentText,
                    Vec = vecStr
                });

            return Results.Ok(new { success = true, source_type = dto.SourceType, source_id = dto.SourceId });
        });

        app.MapPost("/api/kids/rag/search", async (KidsRagSearchDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (dto.QueryEmbedding == null || dto.QueryEmbedding.Length == 0)
                return Results.BadRequest(new { error = "QueryEmbedding is required." });

            var vecStr = "[" + string.Join(",", dto.QueryEmbedding.Select(v => v.ToString(System.Globalization.CultureInfo.InvariantCulture))) + "]";
            var topK = Math.Clamp(dto.TopK <= 0 ? 3 : dto.TopK, 1, 20);
            var minScore = dto.MinScore <= 0 ? 0.45 : dto.MinScore;

            var rows = (await db.QueryAsync(@"
                SELECT item_id, source_table, source_type, source_id, title, content_text, metadata_json::text AS metadata_json,
                       1 - (embedding <=> @Vec::vector) AS score
                FROM kids_knowledge_vectors
                WHERE (1 - (embedding <=> @Vec::vector)) >= @MinScore
                ORDER BY embedding <=> @Vec::vector ASC
                LIMIT @TopK;",
                new { Vec = vecStr, MinScore = minScore, TopK = topK })).ToList();

            return Results.Ok(new { matches = rows });
        });

        app.MapGet("/api/kids/rag/stats", async (IDbConnection db) =>
        {
            try
            {
                var byType = (await db.QueryAsync(@"
                    SELECT source_type, COUNT(*)::int AS count, MAX(updated_at) AS last_updated
                    FROM kids_knowledge_vectors
                    GROUP BY source_type
                    ORDER BY source_type;")).ToList();
                var total = byType.Sum(r => (int)r.count);
                return Results.Ok(new { total, by_type = byType });
            }
            catch (Exception ex)
            {
                return Results.Problem(ex.Message, statusCode: 500);
            }
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/kids/rag/reindex-all", async (IDbConnection db) =>
        {
          try
          {
            int indexed = 0;
            int failed = 0;

            await Kids.KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);

            // Embedding provider + API key come from the DB (Admin -> AI Models -> RAG Embeddings).
            var providers = (await db.QueryAsync(@"
                SELECT provider, model_name, api_key
                FROM ai_provider_pool
                WHERE service_type = 'embedding' AND is_active = TRUE AND COALESCE(api_key, '') <> ''
                ORDER BY is_default DESC, sort_order ASC;")).ToList();
            if (providers.Count == 0)
                return Results.BadRequest(new { success = false, error = "No active embedding provider with an API key. Add one in Admin > AI Models > RAG Embeddings." });

            var corpus = new List<(string? itemId, string sourceTable, string sourceType, string sourceId, string title, string content, string metaJson)>();

            // 1. All Typed Study Items via kids_study_item + domain summary
            var items = (await db.QueryAsync<dynamic>(@"
                SELECT s.id, s.item_type, s.detail_table, s.subject_id, s.category_id, s.age_group_id, s.age_min, s.age_max,
                       s.difficulty, s.language_code, s.group_name, s.title_en, s.title_hi,
                       COALESCE((SELECT string_agg(k.keyword, ', ') FROM kids_keyword_route k WHERE k.target_item_id = s.id), '') AS kw,
                       COALESCE((SELECT q.question_text || ' ' || q.explanation FROM kids_quiz_detail q WHERE q.item_id = s.id),
                                (SELECT st.moral_text || ' ' || st.summary_text FROM kids_story_detail st WHERE st.item_id = s.id),
                                (SELECT h.good_action_en || ' ' || h.good_action_hi || ' ' || h.bad_action_hi || ' ' || h.moral_tip FROM kids_habit_detail h WHERE h.item_id = s.id),
                                (SELECT c.rule_hi || ' ' || c.speech_script FROM kids_clock_detail c WHERE c.item_id = s.id),
                                (SELECT cal.name_en || ' ' || cal.name_hi || ' ' || cal.tip FROM kids_calendar_detail cal WHERE cal.item_id = s.id),
                                (SELECT al.word_en || ' ' || al.phonics_sound || ' ' || al.example_sentence FROM kids_alphabet_detail al WHERE al.item_id = s.id),
                                (SELECT va.word_hi || ' ' || va.pronunciation_tip FROM kids_varnamala_detail va WHERE va.item_id = s.id),
                                (SELECT pl.city_state || ' ' || pl.fun_fact_hi FROM kids_place_detail pl WHERE pl.item_id = s.id),
                                (SELECT cu.question_prompt || ' ' || cu.answer_text FROM kids_curiosity_detail cu WHERE cu.item_id = s.id),
                                (SELECT qt.quote_en || ' ' || qt.quote_hi || ' ' || qt.kid_takeaway FROM kids_quote_detail qt WHERE qt.item_id = s.id),
                                (SELECT rd.word || ' ' || rd.hindi_meaning || ' ' || rd.example_sentence FROM kids_reading_detail rd WHERE rd.item_id = s.id),
                                '') AS detail_body
                FROM kids_study_item s
                WHERE s.is_active = TRUE
                  AND NOT EXISTS (SELECT 1 FROM kids_knowledge_vectors v WHERE v.item_id = s.id)
                LIMIT 50;")).ToList();

            foreach (var it in items)
            {
                string title = $"{it.title_en} {it.title_hi}".Trim();
                string content = $"{it.item_type} {it.group_name}: {it.detail_body} Keywords: {it.kw}".Trim();
                string meta = System.Text.Json.JsonSerializer.Serialize(new
                {
                    subject_id = (string?)it.subject_id,
                    category_id = (string?)it.category_id,
                    age_group_id = (string?)it.age_group_id,
                    difficulty = (string?)it.difficulty,
                    language_code = (string?)it.language_code,
                    detail_table = (string)it.detail_table
                });
                corpus.Add(((string)it.id, (string)it.detail_table, (string)it.item_type, (string)it.id, title, content, meta));
            }

            // 2. Story Multi-Scene Chunks (1:N per story)
            var scenes = (await db.QueryAsync<dynamic>(@"
                SELECT sc.id, sc.story_item_id, sc.scene_order, sc.scene_title, sc.narration_hi, sc.narration_en
                FROM kids_story_scene sc
                JOIN kids_study_item s ON s.id = sc.story_item_id AND s.is_active = TRUE;")).ToList();
            foreach (var sc in scenes)
            {
                corpus.Add(((string)sc.story_item_id, "kids_story_scene", "story_scene", (string)sc.id,
                    $"Scene {sc.scene_order}: {sc.scene_title}", $"{sc.narration_hi} {sc.narration_en}".Trim(), "{}"));
            }

            // 3. Adventure Worlds
            var worlds = (await db.QueryAsync<dynamic>(
                "SELECT id, title, title_hi, description, age_range FROM kids_adventure_world WHERE is_active = TRUE;")).ToList();
            foreach (var w in worlds)
            {
                corpus.Add((null, "kids_adventure_world", "adventure_world", (string)w.id,
                    $"{w.title} ({w.title_hi})", $"{w.description} Age: {w.age_range}", "{}"));
            }

            foreach (var chunk in corpus)
            {
                string? vecStr = null;
                foreach (var p in providers)
                {
                    vecStr = await EmbedAsync((string)p.provider, (string?)p.model_name, (string)p.api_key, $"{chunk.title}\n{chunk.content}");
                    if (vecStr != null) break;
                }
                if (vecStr == null) { failed++; continue; }
                await db.ExecuteAsync(@"
                    INSERT INTO kids_knowledge_vectors (item_id, source_table, source_type, source_id, title, content_text, metadata_json, embedding, updated_at)
                    VALUES (@ItemId, @SourceTable, @SourceType, @SourceId, @Title, @ContentText, @Meta::jsonb, @Vec::vector, now())
                    ON CONFLICT (source_type, source_id) DO UPDATE
                    SET item_id = EXCLUDED.item_id,
                        source_table = EXCLUDED.source_table,
                        title = EXCLUDED.title,
                        content_text = EXCLUDED.content_text,
                        metadata_json = EXCLUDED.metadata_json,
                        embedding = EXCLUDED.embedding,
                        updated_at = now();",
                    new { ItemId = chunk.itemId, SourceTable = chunk.sourceTable, SourceType = chunk.sourceType, SourceId = chunk.sourceId, Title = chunk.title, ContentText = chunk.content, Meta = chunk.metaJson, Vec = vecStr });
                indexed++;
            }

            return Results.Ok(new { success = failed == 0, indexed, failed });
          }
          catch (Exception ex)
          {
            return Results.Json(new { success = false, error = ex.Message }, statusCode: 500);
          }
        }).RequireAuthorization("AdminOnly");
    }

    private static readonly HttpClient EmbedHttp = new() { Timeout = TimeSpan.FromSeconds(10) };

    // Returns a pgvector literal "[..768 floats..]" or null on failure. Never fabricates fake vectors.
    private static async Task<string?> EmbedAsync(string provider, string? model, string apiKey, string text)
    {
        if (string.IsNullOrWhiteSpace(text))
            return null;

        if (string.Equals(provider, "local", StringComparison.OrdinalIgnoreCase))
        {
            try
            {
                var brainUrl = (Environment.GetEnvironmentVariable("AI_AGENT_HTTP_URL")
                    ?? Environment.GetEnvironmentVariable("AI_BRAIN_URL")
                    ?? "http://ai-brain:8090").TrimEnd('/');
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
                var reqBody = new { text = text.Length > 4000 ? text[..4000] : text };
                using var resp = await http.PostAsJsonAsync($"{brainUrl}/embed", reqBody);
                if (!resp.IsSuccessStatusCode) return null;
                var json = await resp.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>();
                if (json.TryGetProperty("embedding", out var emb) || json.TryGetProperty("vector", out emb))
                {
                    var vals = emb.EnumerateArray().Select(x => x.GetDouble().ToString(System.Globalization.CultureInfo.InvariantCulture));
                    return "[" + string.Join(",", vals) + "]";
                }
            }
            catch { }
            return null;
        }

        if (!string.Equals(provider, "gemini", StringComparison.OrdinalIgnoreCase))
            return null;

        var m = string.IsNullOrWhiteSpace(model) ? "intfloat/multilingual-e5-small" : model.Replace("models/", "");
        var body = new Dictionary<string, object?>
        {
            ["model"] = $"models/{m}",
            ["content"] = new { parts = new[] { new { text = text.Length > 4000 ? text[..4000] : text } } },
        };
        if (m != "text-embedding-004") body["outputDimensionality"] = 384;

        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post,
                $"https://generativelanguage.googleapis.com/v1beta/models/{m}:embedContent")
            {
                Content = new StringContent(System.Text.Json.JsonSerializer.Serialize(body), System.Text.Encoding.UTF8, "application/json")
            };
            req.Headers.Add("x-goog-api-key", apiKey);
            using var resp = await EmbedHttp.SendAsync(req);
            if (!resp.IsSuccessStatusCode) return null;

            using var doc = System.Text.Json.JsonDocument.Parse(await resp.Content.ReadAsStringAsync());
            var values = doc.RootElement.GetProperty("embedding").GetProperty("values")
                .EnumerateArray().Select(v => v.GetDouble()).ToArray();
            if (values.Length != 384) return null;

            var norm = Math.Sqrt(values.Sum(v => v * v));
            if (norm <= 0) norm = 1.0;
            return "[" + string.Join(",", values.Select(v => (v / norm).ToString("G9", System.Globalization.CultureInfo.InvariantCulture))) + "]";
        }
        catch
        {
            return null;
        }
    }
}

public record KidsRagIndexDto(
    string SourceType,
    string SourceId,
    string Title,
    string ContentText,
    double[] Embedding
);

public record KidsRagSearchDto(
    double[] QueryEmbedding,
    int TopK = 3,
    double MinScore = 0.45
);

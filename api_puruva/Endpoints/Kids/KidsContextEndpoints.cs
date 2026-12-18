using System.Data;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;

namespace PruvaVoice.Api.Endpoints.Kids;

public static class KidsContextEndpoints
{
    internal static async Task EnsureContextTablesAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE EXTENSION IF NOT EXISTS vector;

            CREATE TABLE IF NOT EXISTS ai_conversation_memory (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                user_id UUID NOT NULL,
                persona_id VARCHAR(100) NOT NULL DEFAULT 'persona_role_kids_learning',
                session_key VARCHAR(120),
                kind VARCHAR(32) NOT NULL DEFAULT 'fact',
                text TEXT NOT NULL,
                text_hash VARCHAR(64) NOT NULL,
                embedding vector(384) NOT NULL,
                embedding_model VARCHAR(80) DEFAULT 'intfloat/multilingual-e5-small',
                importance DOUBLE PRECISION NOT NULL DEFAULT 0.5,
                confidence DOUBLE PRECISION NOT NULL DEFAULT 0.7,
                access_count INT NOT NULL DEFAULT 0,
                last_accessed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '90 days'),
                created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                UNIQUE (user_id, text_hash)
            );
            CREATE INDEX IF NOT EXISTS idx_ai_conv_mem_user
                ON ai_conversation_memory(user_id, kind, created_at DESC);
            CREATE INDEX IF NOT EXISTS idx_ai_conv_mem_vec
                ON ai_conversation_memory USING hnsw (embedding vector_cosine_ops);

            CREATE TABLE IF NOT EXISTS ai_answer_cache (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                scope_hash VARCHAR(128) NOT NULL,
                question_norm TEXT NOT NULL,
                question_hash VARCHAR(64) NOT NULL,
                question_embedding vector(384) NOT NULL,
                answer_text TEXT NOT NULL,
                source_ids TEXT[] DEFAULT ARRAY[]::TEXT[],
                content_version VARCHAR(80) DEFAULT '',
                model VARCHAR(80) DEFAULT '',
                hits INT NOT NULL DEFAULT 0,
                quality VARCHAR(20) NOT NULL DEFAULT 'auto',
                last_hit_at TIMESTAMPTZ,
                expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '7 days'),
                created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                UNIQUE (scope_hash, question_hash)
            );
            CREATE INDEX IF NOT EXISTS idx_ai_ans_cache_scope
                ON ai_answer_cache(scope_hash, quality, expires_at);
            CREATE INDEX IF NOT EXISTS idx_ai_ans_cache_vec
                ON ai_answer_cache USING hnsw (question_embedding vector_cosine_ops);

            CREATE TABLE IF NOT EXISTS admin_audit_log (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                actor VARCHAR(120) NOT NULL DEFAULT 'admin',
                action VARCHAR(80) NOT NULL,
                target_type VARCHAR(60) NOT NULL,
                target_id VARCHAR(160) NOT NULL DEFAULT '',
                details TEXT DEFAULT '',
                created_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );
            CREATE INDEX IF NOT EXISTS idx_admin_audit_created
                ON admin_audit_log(created_at DESC);
        ");
    }

    internal static async Task LogAuditAsync(IDbConnection db, HttpContext? ctx, string action, string targetType, string targetId, string details = "")
    {
        try
        {
            var actor = ctx?.User?.Identity?.Name
                ?? ctx?.User?.FindFirst("phone")?.Value
                ?? ctx?.User?.FindFirst(System.Security.Claims.ClaimTypes.Role)?.Value
                ?? "admin";
            await db.ExecuteAsync(@"
                INSERT INTO admin_audit_log (actor, action, target_type, target_id, details)
                VALUES (@Actor, @Action, @TargetType, @TargetId, @Details);",
                new { Actor = actor, Action = action, TargetType = targetType, TargetId = targetId, Details = details });
        }
        catch
        {
            // never fail caller if audit write encounters transient issue
        }
    }

    private static string ToVectorLiteral(double[] vec) =>
        "[" + string.Join(",", vec.Select(v => v.ToString("G9", CultureInfo.InvariantCulture))) + "]";

    private static string Sha256Hex(string text)
    {
        var bytes = SHA256.HashData(Encoding.UTF8.GetBytes(text.Trim().ToLowerInvariant()));
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }

    private static bool IsAuthorizedServiceOrAdmin(HttpContext ctx, IConfiguration config)
    {
        if (ctx.User?.IsInRole("admin") == true) return true;
        var expected = config["AI_SERVICE_TOKEN"];
        if (string.IsNullOrWhiteSpace(expected)) return true;
        var provided = ctx.Request.Headers["X-Service-Token"].FirstOrDefault();
        return string.Equals(provided, expected, StringComparison.Ordinal);
    }

    public static void MapKidsContextEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // ── Conversation Memory (Vector Search, strictly scoped per user_id) ──
        app.MapPost("/api/ai/memory/vector/search", async (VectorMemorySearchDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (!Guid.TryParse(dto.UserId, out var userGuid))
                return Results.BadRequest(new { error = "Valid userId is required" });
            if (dto.QueryEmbedding == null || dto.QueryEmbedding.Length != 384)
                return Results.BadRequest(new { error = "384-dim QueryEmbedding is required" });

            var vecStr = ToVectorLiteral(dto.QueryEmbedding);
            var topK = Math.Clamp(dto.TopK <= 0 ? 3 : dto.TopK, 1, 10);
            var minScore = dto.MinScore <= 0 ? 0.55 : dto.MinScore;

            var rows = (await db.QueryAsync<dynamic>(@"
                SELECT id, kind, text, importance, confidence, created_at,
                       (1 - (embedding <=> @Vec::vector)) AS similarity,
                       (0.6 * (1 - (embedding <=> @Vec::vector))
                        + 0.2 * EXP(-EXTRACT(EPOCH FROM (now() - created_at)) / 2592000.0)
                        + 0.2 * importance) AS rank_score
                FROM ai_conversation_memory
                WHERE user_id = @UserId
                  AND expires_at > now()
                  AND (1 - (embedding <=> @Vec::vector)) >= @MinScore
                ORDER BY rank_score DESC
                LIMIT @TopK;",
                new { UserId = userGuid, Vec = vecStr, MinScore = minScore, TopK = topK })).ToList();

            if (rows.Count > 0)
            {
                var ids = rows.Select(r => (Guid)r.id).ToArray();
                await db.ExecuteAsync(
                    "UPDATE ai_conversation_memory SET access_count = access_count + 1, last_accessed_at = now() WHERE id = ANY(@Ids);",
                    new { Ids = ids });
            }

            return Results.Ok(new { success = true, memories = rows });
        });

        app.MapPost("/api/ai/memory/vector/upsert", async (VectorMemoryUpsertDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (!Guid.TryParse(dto.UserId, out var userGuid))
                return Results.BadRequest(new { error = "Valid userId is required" });
            if (string.IsNullOrWhiteSpace(dto.Text) || dto.Embedding == null || dto.Embedding.Length != 384)
                return Results.BadRequest(new { error = "Text and 384-dim Embedding are required" });

            var cleanText = dto.Text.Trim();
            var vecStr = ToVectorLiteral(dto.Embedding);
            var textHash = Sha256Hex(cleanText);
            var ttlDays = Math.Clamp(dto.TtlDays <= 0 ? 90 : dto.TtlDays, 1, 365);

            // Dedupe near-identical memories (cosine >= 0.92) for the same user
            var dupId = await db.ExecuteScalarAsync<Guid?>(@"
                SELECT id FROM ai_conversation_memory
                WHERE user_id = @UserId AND expires_at > now()
                  AND (1 - (embedding <=> @Vec::vector)) >= 0.92
                ORDER BY embedding <=> @Vec::vector ASC
                LIMIT 1;",
                new { UserId = userGuid, Vec = vecStr });

            if (dupId.HasValue)
            {
                await db.ExecuteAsync(@"
                    UPDATE ai_conversation_memory
                    SET last_accessed_at = now(),
                        access_count = access_count + 1,
                        importance = GREATEST(importance, @Imp),
                        expires_at = now() + (@Ttl || ' days')::interval
                    WHERE id = @Id;",
                    new { Id = dupId.Value, Imp = dto.Importance, Ttl = ttlDays });
                return Results.Ok(new { success = true, id = dupId.Value, deduplicated = true });
            }

            var insertedId = await db.ExecuteScalarAsync<Guid>(@"
                INSERT INTO ai_conversation_memory
                    (user_id, persona_id, session_key, kind, text, text_hash, embedding, embedding_model, importance, confidence, expires_at)
                VALUES
                    (@UserId, @PersonaId, @SessionKey, @Kind, @Text, @TextHash, @Vec::vector, @Model, @Imp, @Conf, now() + (@Ttl || ' days')::interval)
                ON CONFLICT (user_id, text_hash) DO UPDATE SET
                    last_accessed_at = now(),
                    access_count = ai_conversation_memory.access_count + 1,
                    importance = GREATEST(ai_conversation_memory.importance, EXCLUDED.importance),
                    expires_at = EXCLUDED.expires_at
                RETURNING id;",
                new
                {
                    UserId = userGuid,
                    PersonaId = string.IsNullOrWhiteSpace(dto.PersonaId) ? "persona_role_kids_learning" : dto.PersonaId,
                    dto.SessionKey,
                    Kind = string.IsNullOrWhiteSpace(dto.Kind) ? "fact" : dto.Kind,
                    Text = cleanText,
                    TextHash = textHash,
                    Vec = vecStr,
                    Model = string.IsNullOrWhiteSpace(dto.EmbeddingModel) ? "intfloat/multilingual-e5-small" : dto.EmbeddingModel,
                    Imp = Math.Clamp(dto.Importance, 0.1, 1.0),
                    Conf = Math.Clamp(dto.Confidence, 0.1, 1.0),
                    Ttl = ttlDays
                });

            return Results.Ok(new { success = true, id = insertedId, deduplicated = false });
        });

        // ── Semantic Answer Cache ──
        app.MapPost("/api/ai/cache/search", async (AnswerCacheSearchDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (string.IsNullOrWhiteSpace(dto.ScopeHash) || dto.QueryEmbedding == null || dto.QueryEmbedding.Length != 384)
                return Results.BadRequest(new { error = "ScopeHash and 384-dim QueryEmbedding are required" });

            var vecStr = ToVectorLiteral(dto.QueryEmbedding);
            var minScore = dto.MinScore <= 0 ? 0.92 : dto.MinScore;

            var hit = await db.QueryFirstOrDefaultAsync<dynamic>(@"
                SELECT id, question_norm, answer_text, source_ids, content_version, model, quality,
                       (1 - (question_embedding <=> @Vec::vector)) AS score
                FROM ai_answer_cache
                WHERE scope_hash = @ScopeHash
                  AND quality <> 'blocked'
                  AND expires_at > now()
                  AND (@ContentVersion = '' OR content_version = @ContentVersion OR content_version = '')
                  AND (1 - (question_embedding <=> @Vec::vector)) >= @MinScore
                ORDER BY question_embedding <=> @Vec::vector ASC
                LIMIT 1;",
                new
                {
                    dto.ScopeHash,
                    ContentVersion = dto.ContentVersion ?? "",
                    Vec = vecStr,
                    MinScore = minScore
                });

            if (hit != null && dto.RecordHit)
            {
                await db.ExecuteAsync(
                    "UPDATE ai_answer_cache SET hits = hits + 1, last_hit_at = now() WHERE id = @Id;",
                    new { Id = (Guid)hit.id });
            }

            return Results.Ok(new { hit = hit != null, entry = hit });
        });

        app.MapPost("/api/ai/cache/upsert", async (AnswerCacheUpsertDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (string.IsNullOrWhiteSpace(dto.ScopeHash) || string.IsNullOrWhiteSpace(dto.QuestionNorm) ||
                string.IsNullOrWhiteSpace(dto.AnswerText) || dto.QuestionEmbedding == null || dto.QuestionEmbedding.Length != 384)
                return Results.BadRequest(new { error = "ScopeHash, QuestionNorm, AnswerText, and 384-dim QuestionEmbedding are required" });

            var qNorm = dto.QuestionNorm.Trim().ToLowerInvariant();
            var qHash = Sha256Hex(qNorm);
            var vecStr = ToVectorLiteral(dto.QuestionEmbedding);
            var ttlDays = Math.Clamp(dto.TtlDays <= 0 ? 7 : dto.TtlDays, 1, 90);

            var id = await db.ExecuteScalarAsync<Guid?>(@"
                INSERT INTO ai_answer_cache
                    (scope_hash, question_norm, question_hash, question_embedding, answer_text, source_ids, content_version, model, expires_at)
                VALUES
                    (@ScopeHash, @QNorm, @QHash, @Vec::vector, @Answer, @Sources, @Ver, @Model, now() + (@Ttl || ' days')::interval)
                ON CONFLICT (scope_hash, question_hash) DO UPDATE SET
                    answer_text = CASE WHEN ai_answer_cache.quality = 'blocked' THEN ai_answer_cache.answer_text ELSE EXCLUDED.answer_text END,
                    question_embedding = CASE WHEN ai_answer_cache.quality = 'blocked' THEN ai_answer_cache.question_embedding ELSE EXCLUDED.question_embedding END,
                    content_version = EXCLUDED.content_version,
                    expires_at = EXCLUDED.expires_at
                RETURNING id;",
                new
                {
                    dto.ScopeHash,
                    QNorm = qNorm,
                    QHash = qHash,
                    Vec = vecStr,
                    Answer = dto.AnswerText.Trim(),
                    Sources = dto.SourceIds ?? Array.Empty<string>(),
                    Ver = dto.ContentVersion ?? "",
                    Model = dto.Model ?? "",
                    Ttl = ttlDays
                });

            return Results.Ok(new { success = true, id });
        });

        app.MapPost("/api/ai/cache/record-hit", async (AnswerCacheRecordHitDto dto, HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            if (string.IsNullOrWhiteSpace(dto.ScopeHash) || string.IsNullOrWhiteSpace(dto.QuestionNorm))
                return Results.BadRequest(new { error = "ScopeHash and QuestionNorm are required" });

            var qNorm = dto.QuestionNorm.Trim().ToLowerInvariant();
            var qHash = Sha256Hex(qNorm);
            var updated = await db.ExecuteAsync(
                @"UPDATE ai_answer_cache
                  SET hits = hits + 1, last_hit_at = now()
                  WHERE scope_hash = @ScopeHash AND question_hash = @QHash;",
                new { dto.ScopeHash, QHash = qHash });
            return Results.Ok(new { success = true, updated });
        });

        // ── Admin Governance: Per-Child Memories & Answer Cache ──
        admin.MapGet("/api/admin/kids/memories/{userId:guid}", async (Guid userId, IDbConnection db) =>
        {
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, user_id, persona_id, session_key, kind, text, importance, confidence,
                       access_count, last_accessed_at, expires_at, created_at
                FROM ai_conversation_memory
                WHERE user_id = @UserId
                ORDER BY created_at DESC
                LIMIT 100;",
                new { UserId = userId });
            return Results.Ok(new { success = true, memories = rows });
        });

        admin.MapDelete("/api/admin/kids/memories/{memoryId:guid}", async (Guid memoryId, HttpContext ctx, IDbConnection db) =>
        {
            var deleted = await db.ExecuteAsync("DELETE FROM ai_conversation_memory WHERE id = @Id;", new { Id = memoryId });
            await LogAuditAsync(db, ctx, "delete_memory", "ai_conversation_memory", memoryId.ToString(), $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        admin.MapDelete("/api/admin/kids/memories/user/{userId:guid}", async (Guid userId, HttpContext ctx, IDbConnection db) =>
        {
            var deleted = await db.ExecuteAsync("DELETE FROM ai_conversation_memory WHERE user_id = @UserId;", new { UserId = userId });
            await LogAuditAsync(db, ctx, "forget_child_memories", "user", userId.ToString(), $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        admin.MapGet("/api/admin/ai-cache", async (IDbConnection db) =>
        {
            var entries = (await db.QueryAsync<dynamic>(@"
                SELECT id, scope_hash, question_norm, answer_text, content_version, model,
                       hits, quality, last_hit_at, expires_at, created_at
                FROM ai_answer_cache
                ORDER BY hits DESC, created_at DESC
                LIMIT 50;")).ToList();
            var totalHits = entries.Sum(e => (int)e.hits);
            return Results.Ok(new { success = true, total_entries = entries.Count, total_hits = totalHits, entries });
        });

        admin.MapPost("/api/admin/ai-cache/{id:guid}/block", async (Guid id, HttpContext ctx, IDbConnection db) =>
        {
            var updated = await db.ExecuteAsync("UPDATE ai_answer_cache SET quality = 'blocked' WHERE id = @Id;", new { Id = id });
            await LogAuditAsync(db, ctx, "block_cached_answer", "ai_answer_cache", id.ToString(), $"updated={updated}");
            return Results.Ok(new { success = true, updated });
        });

        admin.MapDelete("/api/admin/ai-cache", async (HttpContext ctx, IDbConnection db) =>
        {
            var deleted = await db.ExecuteAsync("DELETE FROM ai_answer_cache WHERE quality <> 'blocked';");
            await LogAuditAsync(db, ctx, "flush_answer_cache", "ai_answer_cache", "all_auto", $"deleted={deleted}");
            return Results.Ok(new { success = true, deleted });
        });

        admin.MapGet("/api/admin/audit-logs", async (int? limit, IDbConnection db) =>
        {
            var lim = Math.Clamp(limit ?? 50, 1, 200);
            var rows = await db.QueryAsync<dynamic>(@"
                SELECT id, actor, action, target_type, target_id, details, created_at
                FROM admin_audit_log
                ORDER BY created_at DESC
                LIMIT @Lim;",
                new { Lim = lim });
            return Results.Ok(new { success = true, logs = rows });
        });

        static async Task<Dictionary<string, string>> ReadContextFlagsAsync(IDbConnection db)
        {
            var rows = await db.QueryAsync<(string key, string value)>(@"
                SELECT key, value FROM app_setting
                WHERE key IN ('ctx_tool_select', 'ctx_memory', 'ctx_answer_cache');");
            var map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                ["ctx_tool_select"] = "on",
                ["ctx_memory"] = "on",
                ["ctx_answer_cache"] = "shadow",
            };
            foreach (var (k, v) in rows)
            {
                if (v is "off" or "shadow" or "on") map[k] = v;
            }
            return map;
        }

        admin.MapGet("/api/admin/context-flags", async (IDbConnection db) =>
        {
            var flags = await ReadContextFlagsAsync(db);
            return Results.Ok(new { success = true, flags });
        });

        admin.MapPost("/api/admin/context-flags", async (ContextFlagsUpdateDto dto, HttpContext ctx, IDbConnection db) =>
        {
            static string Norm(string? v, string def) => (v ?? def).Trim().ToLowerInvariant() is var x && (x is "off" or "shadow" or "on") ? x : def;
            var updates = new Dictionary<string, string>
            {
                ["ctx_tool_select"] = Norm(dto.CtxToolSelect, "on"),
                ["ctx_memory"] = Norm(dto.CtxMemory, "on"),
                ["ctx_answer_cache"] = Norm(dto.CtxAnswerCache, "shadow"),
            };
            foreach (var kv in updates)
            {
                await db.ExecuteAsync(@"
                    INSERT INTO app_setting (key, value, updated_at)
                    VALUES (@K, @V, now())
                    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();",
                    new { K = kv.Key, V = kv.Value });
            }
            await LogAuditAsync(db, ctx, "update_context_flags", "app_setting", "context_flags",
                $"tool={updates["ctx_tool_select"]},mem={updates["ctx_memory"]},cache={updates["ctx_answer_cache"]}");
            return Results.Ok(new { success = true, flags = updates });
        });

        app.MapGet("/api/ai/context-flags", async (HttpContext ctx, IConfiguration config, IDbConnection db) =>
        {
            if (!IsAuthorizedServiceOrAdmin(ctx, config)) return Results.Unauthorized();
            var flags = await ReadContextFlagsAsync(db);
            return Results.Ok(new { success = true, flags });
        });
    }
}

public record VectorMemorySearchDto(
    string UserId,
    double[] QueryEmbedding,
    int TopK = 3,
    double MinScore = 0.55
);

public record VectorMemoryUpsertDto(
    string UserId,
    string Text,
    double[] Embedding,
    string? PersonaId = null,
    string? SessionKey = null,
    string? Kind = "fact",
    string? EmbeddingModel = "intfloat/multilingual-e5-small",
    double Importance = 0.5,
    double Confidence = 0.7,
    int TtlDays = 90
);

public record AnswerCacheSearchDto(
    string ScopeHash,
    double[] QueryEmbedding,
    string? ContentVersion = "",
    double MinScore = 0.92,
    bool RecordHit = true
);

public record ContextFlagsUpdateDto(
    string? CtxToolSelect = "on",
    string? CtxMemory = "on",
    string? CtxAnswerCache = "shadow"
);

public record AnswerCacheUpsertDto(
    string ScopeHash,
    string QuestionNorm,
    double[] QuestionEmbedding,
    string AnswerText,
    string[]? SourceIds = null,
    string? ContentVersion = "",
    string? Model = "",
    int TtlDays = 7
);

public record AnswerCacheRecordHitDto(
    string ScopeHash,
    string QuestionNorm
);

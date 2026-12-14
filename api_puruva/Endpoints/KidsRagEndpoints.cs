using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace PruvaVoice.Api.Endpoints;

public static class KidsRagEndpoints
{
    private static async Task EnsureVectorSchemaAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE EXTENSION IF NOT EXISTS vector;
            CREATE TABLE IF NOT EXISTS kids_knowledge_vectors (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                source_type VARCHAR(64) NOT NULL,
                source_id VARCHAR(128) NOT NULL,
                title TEXT NOT NULL,
                content_text TEXT NOT NULL,
                embedding vector(768) NOT NULL,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                UNIQUE (source_type, source_id)
            );
            CREATE INDEX IF NOT EXISTS idx_kids_knowledge_vectors_embedding
                ON kids_knowledge_vectors USING hnsw (embedding vector_cosine_ops);
        ");
    }

    public static void MapKidsRagEndpoints(this WebApplication app)
    {
        app.MapPost("/api/kids/rag/index", async (KidsRagIndexDto dto, IDbConnection db) =>
        {
            if (dto.Embedding == null || dto.Embedding.Length == 0)
                return Results.BadRequest(new { error = "Embedding vector is required." });

            await EnsureVectorSchemaAsync(db);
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

        app.MapPost("/api/kids/rag/search", async (KidsRagSearchDto dto, IDbConnection db) =>
        {
            if (dto.QueryEmbedding == null || dto.QueryEmbedding.Length == 0)
                return Results.BadRequest(new { error = "QueryEmbedding is required." });

            await EnsureVectorSchemaAsync(db);
            var vecStr = "[" + string.Join(",", dto.QueryEmbedding.Select(v => v.ToString(System.Globalization.CultureInfo.InvariantCulture))) + "]";
            var topK = Math.Clamp(dto.TopK <= 0 ? 3 : dto.TopK, 1, 20);
            var minScore = dto.MinScore <= 0 ? 0.45 : dto.MinScore;

            var rows = (await db.QueryAsync(@"
                SELECT source_type, source_id, title, content_text,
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
                await EnsureVectorSchemaAsync(db);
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
                return Results.Ok(new { total = 0, by_type = Array.Empty<object>(), note = ex.Message });
            }
        });

        app.MapPost("/api/kids/rag/reindex-all", async (IDbConnection db) =>
        {
            await EnsureVectorSchemaAsync(db);
            int indexed = 0;

            var materials = (await db.QueryAsync(@"
                SELECT id::text AS id, COALESCE(category, 'study_material') AS source_type,
                       COALESCE(title, '') AS title,
                       CONCAT_WS(' ', title, description, keywords, subject, age_group) AS content_text
                FROM kids_study_material
                WHERE COALESCE(is_active, true) = true;")).ToList();

            foreach (var item in materials)
            {
                string title = item.title ?? "";
                string content = item.content_text ?? "";
                string vecStr = BuildDeterministicVectorString($"{title}\n{content}");
                await db.ExecuteAsync(@"
                    INSERT INTO kids_knowledge_vectors (source_type, source_id, title, content_text, embedding, updated_at)
                    VALUES (@SourceType, @SourceId, @Title, @ContentText, @Vec::vector, now())
                    ON CONFLICT (source_type, source_id) DO UPDATE
                    SET title = EXCLUDED.title,
                        content_text = EXCLUDED.content_text,
                        embedding = EXCLUDED.embedding,
                        updated_at = now();",
                    new { SourceType = (string)item.source_type, SourceId = (string)item.id, Title = title, ContentText = content, Vec = vecStr });
                indexed++;
            }

            return Results.Ok(new { success = true, indexed });
        });
    }

    private static string BuildDeterministicVectorString(string text, int dim = 768)
    {
        var vec = new double[dim];
        var tokens = text.ToLowerInvariant().Split(new[] { ' ', '\n', '\r', '\t', ',' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (var tok in tokens)
        {
            var bytes = System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(tok));
            int idx = ((bytes[0] << 8) | bytes[1]) % dim;
            double sign = (bytes[2] % 2 == 0) ? 1.0 : -1.0;
            vec[idx] += sign;
        }
        double norm = Math.Sqrt(vec.Sum(v => v * v));
        if (norm <= 0) norm = 1.0;
        return "[" + string.Join(",", vec.Select(v => Math.Round(v / norm, 6).ToString(System.Globalization.CultureInfo.InvariantCulture))) + "]";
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

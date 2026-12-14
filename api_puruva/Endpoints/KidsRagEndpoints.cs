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

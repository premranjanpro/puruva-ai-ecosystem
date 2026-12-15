using Npgsql;

namespace PruvaVoice.Api.Endpoints;

public static class KidsGreetingEndpoints
{
    public static void MapKidsGreetingEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("/api/admin/kids/greetings");

        admin.MapGet("/", async (IConfiguration config) =>
        {
            await using var conn = await OpenConnAsync(config);

            const string sql = @"
                SELECT g.id, g.title, g.emotion, g.suggested_tool, g.suggested_topic,
                       g.time_slot, g.visit_stage, g.is_active,
                       COALESCE(
                         json_agg(
                           json_build_object('language_code', t.language_code, 'template_text', t.template_text)
                         ) FILTER (WHERE t.id IS NOT NULL), '[]'
                       ) AS translations
                FROM kids_greeting_template g
                LEFT JOIN kids_greeting_translation t ON t.greeting_id = g.id
                GROUP BY g.id
                ORDER BY g.id ASC;";

            var items = new List<object>();
            await using var cmd = new NpgsqlCommand(sql, conn);
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync())
            {
                items.Add(new
                {
                    id = r.GetInt32(0),
                    title = r.GetString(1),
                    emotion = r.GetString(2),
                    suggested_tool = r.GetString(3),
                    suggested_topic = r.IsDBNull(4) ? "" : r.GetString(4),
                    time_slot = r.GetString(5),
                    visit_stage = r.GetString(6),
                    is_active = r.GetBoolean(7),
                    translations_json = r.GetString(8)
                });
            }
            return Results.Ok(new { items });
        });

        admin.MapPost("/", async (IConfiguration config, GreetingUpsertDto dto) =>
        {
            await using var conn = await OpenConnAsync(config);

            const string ins = @"
                INSERT INTO kids_greeting_template (title, emotion, suggested_tool, suggested_topic, time_slot, visit_stage, is_active)
                VALUES (@title, @emotion, @tool, @topic, @slot, @stage, @active)
                RETURNING id;";
            await using var cmd = new NpgsqlCommand(ins, conn);
            cmd.Parameters.AddWithValue("title", dto.Title ?? "Greeting");
            cmd.Parameters.AddWithValue("emotion", dto.Emotion ?? "happy");
            cmd.Parameters.AddWithValue("tool", dto.SuggestedTool ?? "narrate_story");
            cmd.Parameters.AddWithValue("topic", dto.SuggestedTopic ?? "");
            cmd.Parameters.AddWithValue("slot", dto.TimeSlot ?? "any");
            cmd.Parameters.AddWithValue("stage", dto.VisitStage ?? "any");
            cmd.Parameters.AddWithValue("active", dto.IsActive);
            var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());

            await UpsertTranslationsAsync(conn, id, dto.Translations);
            return Results.Ok(new { ok = true, id });
        });

        admin.MapPut("/{id:int}", async (int id, IConfiguration config, GreetingUpsertDto dto) =>
        {
            await using var conn = await OpenConnAsync(config);

            const string upd = @"
                UPDATE kids_greeting_template
                SET title=@title, emotion=@emotion, suggested_tool=@tool, suggested_topic=@topic,
                    time_slot=@slot, visit_stage=@stage, is_active=@active, updated_at=NOW()
                WHERE id=@id;";
            await using var cmd = new NpgsqlCommand(upd, conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("title", dto.Title ?? "Greeting");
            cmd.Parameters.AddWithValue("emotion", dto.Emotion ?? "happy");
            cmd.Parameters.AddWithValue("tool", dto.SuggestedTool ?? "narrate_story");
            cmd.Parameters.AddWithValue("topic", dto.SuggestedTopic ?? "");
            cmd.Parameters.AddWithValue("slot", dto.TimeSlot ?? "any");
            cmd.Parameters.AddWithValue("stage", dto.VisitStage ?? "any");
            cmd.Parameters.AddWithValue("active", dto.IsActive);
            await cmd.ExecuteNonQueryAsync();

            await UpsertTranslationsAsync(conn, id, dto.Translations);
            return Results.Ok(new { ok = true, id });
        });

        admin.MapDelete("/{id:int}", async (int id, IConfiguration config) =>
        {
            await using var conn = await OpenConnAsync(config);
            await using var cmd = new NpgsqlCommand("DELETE FROM kids_greeting_template WHERE id=@id;", conn);
            cmd.Parameters.AddWithValue("id", id);
            await cmd.ExecuteNonQueryAsync();
            return Results.Ok(new { ok = true });
        });

        // Public/Agent endpoint: pick next non-repeating greeting
        app.MapGet("/api/kids/greetings/next", async (IConfiguration config, string? visit_stage, string? time_slot, string? lang, string? exclude_ids) =>
        {
            await using var conn = await OpenConnAsync(config);

            var stage = string.IsNullOrWhiteSpace(visit_stage) ? "any" : visit_stage;
            var slot = string.IsNullOrWhiteSpace(time_slot) ? "any" : time_slot;
            var language = string.IsNullOrWhiteSpace(lang) ? "hinglish" : lang;
            var excluded = (exclude_ids ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries)
                .Select(s => int.TryParse(s.Trim(), out var v) ? v : -1).Where(v => v > 0).ToArray();

            const string sql = @"
                SELECT g.id, g.emotion, g.suggested_tool, g.suggested_topic,
                       COALESCE(t.template_text, t_fallback.template_text, g.title) AS text
                FROM kids_greeting_template g
                LEFT JOIN kids_greeting_translation t ON t.greeting_id = g.id AND t.language_code = @lang
                LEFT JOIN kids_greeting_translation t_fallback ON t_fallback.greeting_id = g.id AND t_fallback.language_code = 'hinglish'
                WHERE g.is_active = TRUE
                  AND (g.visit_stage = @stage OR g.visit_stage = 'any')
                  AND (g.time_slot = @slot OR g.time_slot = 'any')
                  AND NOT (g.id = ANY(@excluded))
                ORDER BY RANDOM()
                LIMIT 1;";

            await using var cmd = new NpgsqlCommand(sql, conn);
            cmd.Parameters.AddWithValue("lang", language);
            cmd.Parameters.AddWithValue("stage", stage);
            cmd.Parameters.AddWithValue("slot", slot);
            cmd.Parameters.AddWithValue("excluded", excluded);
            await using var r = await cmd.ExecuteReaderAsync();
            if (await r.ReadAsync())
            {
                return Results.Ok(new
                {
                    id = r.GetInt32(0),
                    emotion = r.GetString(1),
                    suggested_tool = r.GetString(2),
                    suggested_topic = r.IsDBNull(3) ? "" : r.GetString(3),
                    template_text = r.GetString(4)
                });
            }
            return Results.NotFound(new { error = "No matching greeting found" });
        });
    }

    private static async Task<NpgsqlConnection> OpenConnAsync(IConfiguration config)
    {
        var cs = config.GetConnectionString("Postgres")
            ?? config.GetConnectionString("DefaultConnection")
            ?? config.GetConnectionString("Default")
            ?? Environment.GetEnvironmentVariable("ConnectionStrings__Postgres")
            ?? Environment.GetEnvironmentVariable("ConnectionStrings__DefaultConnection")
            ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";
        var conn = new NpgsqlConnection(cs);
        await conn.OpenAsync();
        return conn;
    }

    private static async Task UpsertTranslationsAsync(NpgsqlConnection conn, int greetingId, List<GreetingTranslationDto>? translations)
    {
        if (translations == null) return;
        foreach (var t in translations)
        {
            if (string.IsNullOrWhiteSpace(t.LanguageCode) || string.IsNullOrWhiteSpace(t.TemplateText)) continue;
            const string sql = @"
                INSERT INTO kids_greeting_translation (greeting_id, language_code, template_text)
                VALUES (@gid, @lang, @txt)
                ON CONFLICT (greeting_id, language_code)
                DO UPDATE SET template_text = EXCLUDED.template_text;";
            await using var cmd = new NpgsqlCommand(sql, conn);
            cmd.Parameters.AddWithValue("gid", greetingId);
            cmd.Parameters.AddWithValue("lang", t.LanguageCode.Trim().ToLowerInvariant());
            cmd.Parameters.AddWithValue("txt", t.TemplateText);
            await cmd.ExecuteNonQueryAsync();
        }
    }

    public record GreetingTranslationDto(string LanguageCode, string TemplateText);
    public record GreetingUpsertDto(
        string? Title,
        string? Emotion,
        string? SuggestedTool,
        string? SuggestedTopic,
        string? TimeSlot,
        string? VisitStage,
        bool IsActive,
        List<GreetingTranslationDto>? Translations
    );
}

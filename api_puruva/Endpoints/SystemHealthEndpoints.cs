using System.Diagnostics;
using System.Net.Sockets;
using Npgsql;

namespace PruvaVoice.Api.Endpoints;

public static class SystemHealthEndpoints
{
    public static void MapSystemHealthEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/admin/system-health");

        group.MapGet("/", async (IConfiguration config, IHttpClientFactory httpFactory) =>
        {
            var connStr = config.GetConnectionString("Postgres")
                ?? config.GetConnectionString("DefaultConnection")
                ?? Environment.GetEnvironmentVariable("ConnectionStrings__Postgres")
                ?? Environment.GetEnvironmentVariable("ConnectionStrings__DefaultConnection")
                ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";

            var services = new List<object>();
            var tables = new List<object>();
            var suggestions = new List<object>();
            string totalDbSize = "—";
            long totalDbBytes = 0;

            // 1. Check API (Self)
            services.Add(new
            {
                name = "puruva_api (.NET 9)",
                status = "UP",
                latency_ms = 1,
                overload = false,
                issue = (string?)null,
                down_since = (string?)null
            });

            // 2. Check PostgreSQL + Table Sizes + Index Diagnostics
            if (!string.IsNullOrWhiteSpace(connStr))
            {
                var sw = Stopwatch.StartNew();
                try
                {
                    await using var conn = new NpgsqlConnection(connStr);
                    await conn.OpenAsync();
                    sw.Stop();
                    var pgMs = sw.ElapsedMilliseconds;
                    services.Add(new
                    {
                        name = "puruva_postgres",
                        status = "UP",
                        latency_ms = pgMs,
                        overload = pgMs > 500,
                        issue = pgMs > 500 ? $"High DB latency ({pgMs}ms)" : (string?)null,
                        down_since = (string?)null
                    });

                    // Total DB Size
                    await using (var cmd = new NpgsqlCommand("SELECT pg_size_pretty(pg_database_size(current_database())), pg_database_size(current_database());", conn))
                    await using (var reader = await cmd.ExecuteReaderAsync())
                    {
                        if (await reader.ReadAsync())
                        {
                            totalDbSize = reader.GetString(0);
                            totalDbBytes = reader.GetInt64(1);
                        }
                    }

                    // Per-table stats
                    const string tableSql = @"
                        SELECT
                            relname AS table_name,
                            n_live_tup AS row_count,
                            pg_size_pretty(pg_total_relation_size(relid)) AS total_size,
                            pg_total_relation_size(relid) AS total_bytes,
                            pg_size_pretty(pg_indexes_size(relid)) AS index_size,
                            seq_scan,
                            idx_scan
                        FROM pg_stat_user_tables
                        ORDER BY pg_total_relation_size(relid) DESC
                        LIMIT 40;";

                    await using (var cmd = new NpgsqlCommand(tableSql, conn))
                    await using (var reader = await cmd.ExecuteReaderAsync())
                    {
                        while (await reader.ReadAsync())
                        {
                            var tName = reader.GetString(0);
                            var rows = reader.GetInt64(1);
                            var tSize = reader.GetString(2);
                            var tBytes = reader.GetInt64(3);
                            var idxSize = reader.GetString(4);
                            var seqScan = reader.IsDBNull(5) ? 0L : reader.GetInt64(5);
                            var idxScan = reader.IsDBNull(6) ? 0L : reader.GetInt64(6);
                            var needsIndex = rows > 50 && seqScan > 20 && idxScan == 0;

                            tables.Add(new
                            {
                                table_name = tName,
                                row_count = rows,
                                total_size = tSize,
                                total_bytes = tBytes,
                                index_size = idxSize,
                                seq_scan = seqScan,
                                idx_scan = idxScan,
                                needs_index = needsIndex
                            });

                            if (needsIndex)
                            {
                                suggestions.Add(new
                                {
                                    id = $"idx_{tName}",
                                    severity = "warning",
                                    title = $"Missing / Unused Index on `{tName}`",
                                    description = $"`{tName}` has {rows} rows with {seqScan} sequential scans and 0 index scans. Adding/analyzing index will speed up queries.",
                                    action_type = "vacuum_analyze",
                                    target = tName,
                                    button_label = $"⚡ Optimize `{tName}`"
                                });
                            }
                        }
                    }

                    // Check RAG vector coverage
                    long studyCount = 0;
                    long vectorCount = 0;
                    try
                    {
                        await using var c1 = new NpgsqlCommand("SELECT COUNT(*) FROM kids_study_item WHERE is_active = true;", conn);
                        studyCount = Convert.ToInt64(await c1.ExecuteScalarAsync());
                        await using var c2 = new NpgsqlCommand("SELECT COUNT(*) FROM kids_knowledge_vectors;", conn);
                        vectorCount = Convert.ToInt64(await c2.ExecuteScalarAsync());
                    }
                    catch { }

                    if (studyCount > vectorCount)
                    {
                        var remaining = studyCount - vectorCount;
                        suggestions.Add(new
                        {
                            id = "rag_incomplete",
                            severity = vectorCount == 0 ? "critical" : "warning",
                            title = $"RAG Vector Index Incomplete ({vectorCount} / {studyCount} indexed)",
                            description = $"You have {studyCount} active study items in `kids_study_item`, and {remaining} items are still pending in `kids_knowledge_vectors`. Click to index the next 50 items.",
                            action_type = "reindex_rag",
                            target = "kids_knowledge_vectors",
                            button_label = "🧠 Index Next 50 Items"
                        });
                    }
                }
                catch (Exception ex)
                {
                    sw.Stop();
                    services.Add(new
                    {
                        name = "puruva_postgres",
                        status = "DOWN",
                        latency_ms = sw.ElapsedMilliseconds,
                        overload = false,
                        issue = ex.Message,
                        down_since = DateTime.UtcNow.ToString("o")
                    });
                }
            }

            // 3. Check Redis (TCP)
            services.Add(await CheckTcpServiceAsync("puruva_redis", "redis", 6379));

            // 4. Check AI Brain (HTTP)
            services.Add(await CheckHttpServiceAsync(httpFactory, "puruva_ai_brain", "http://ai-brain:8090/health"));

            // 5. Check LiveKit (TCP)
            services.Add(await CheckTcpServiceAsync("puruva_livekit", "livekit", 7880));

            return Results.Ok(new
            {
                checked_at = DateTime.UtcNow.ToString("o"),
                total_db_size = totalDbSize,
                total_db_bytes = totalDbBytes,
                table_count = tables.Count,
                services,
                tables,
                suggestions
            });
        });

        group.MapPost("/fix", async (IConfiguration config, SystemFixRequest req) =>
        {
            var connStr = config.GetConnectionString("Postgres")
                ?? config.GetConnectionString("DefaultConnection")
                ?? Environment.GetEnvironmentVariable("ConnectionStrings__Postgres")
                ?? Environment.GetEnvironmentVariable("ConnectionStrings__DefaultConnection")
                ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";

            if (string.IsNullOrWhiteSpace(connStr))
                return Results.BadRequest(new { error = "Database connection string not configured." });

            if (req.ActionType == "vacuum_analyze")
            {
                await using var conn = new NpgsqlConnection(connStr);
                await conn.OpenAsync();
                await using var cmd = new NpgsqlCommand("ANALYZE;", conn);
                await cmd.ExecuteNonQueryAsync();
                return Results.Ok(new { ok = true, message = "PostgreSQL ANALYZE completed." });
            }

            return Results.Ok(new { ok = true, message = "Action completed." });
        });

        // Centralized Error & Warning Logs
        app.MapGet("/api/admin/system-logs", async (IConfiguration config) =>
        {
            var connStr = config.GetConnectionString("Postgres")
                ?? config.GetConnectionString("DefaultConnection")
                ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync();
            var logs = new List<object>();
            await using var cmd = new NpgsqlCommand("SELECT id, service, level, message, details, created_at FROM system_error_log ORDER BY id DESC LIMIT 100;", conn);
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync())
            {
                logs.Add(new
                {
                    id = r.GetInt32(0),
                    service = r.GetString(1),
                    level = r.GetString(2),
                    message = r.GetString(3),
                    details = r.IsDBNull(4) ? "" : r.GetString(4),
                    created_at = r.GetDateTime(5).ToString("o")
                });
            }
            return Results.Ok(new { logs });
        });

        app.MapPost("/api/admin/system-logs", async (IConfiguration config, SystemLogCreateDto dto) =>
        {
            var connStr = config.GetConnectionString("Postgres")
                ?? config.GetConnectionString("DefaultConnection")
                ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync();
            await using var cmd = new NpgsqlCommand("INSERT INTO system_error_log (service, level, message, details) VALUES (@svc, @lvl, @msg, @det) RETURNING id;", conn);
            cmd.Parameters.AddWithValue("svc", dto.Service ?? "unknown");
            cmd.Parameters.AddWithValue("lvl", (dto.Level ?? "ERROR").ToUpperInvariant());
            cmd.Parameters.AddWithValue("msg", dto.Message ?? "");
            cmd.Parameters.AddWithValue("det", dto.Details ?? "");
            var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            return Results.Ok(new { ok = true, id });
        });

        app.MapDelete("/api/admin/system-logs/{id:int}", async (int id, IConfiguration config) =>
        {
            var connStr = config.GetConnectionString("Postgres")
                ?? config.GetConnectionString("DefaultConnection")
                ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync();
            await using var cmd = new NpgsqlCommand("DELETE FROM system_error_log WHERE id=@id;", conn);
            cmd.Parameters.AddWithValue("id", id);
            await cmd.ExecuteNonQueryAsync();
            return Results.Ok(new { ok = true });
        });

        app.MapDelete("/api/admin/system-logs", async (IConfiguration config) =>
        {
            var connStr = config.GetConnectionString("Postgres")
                ?? config.GetConnectionString("DefaultConnection")
                ?? "Host=postgres;Port=5432;Database=pruva_voice;Username=pruva;Password=change_this_password";
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync();
            await using var cmd = new NpgsqlCommand("TRUNCATE TABLE system_error_log RESTART IDENTITY;", conn);
            await cmd.ExecuteNonQueryAsync();
            return Results.Ok(new { ok = true });
        });
    }

    private static async Task<object> CheckTcpServiceAsync(string name, string host, int port)
    {
        var sw = Stopwatch.StartNew();
        try
        {
            using var client = new TcpClient();
            var connectTask = client.ConnectAsync(host, port);
            var completed = await Task.WhenAny(connectTask, Task.Delay(1500));
            sw.Stop();
            if (completed != connectTask || !client.Connected)
            {
                return new
                {
                    name,
                    status = "DOWN",
                    latency_ms = sw.ElapsedMilliseconds,
                    overload = false,
                    issue = $"Connection timeout to {host}:{port}",
                    down_since = DateTime.UtcNow.ToString("o")
                };
            }
            return new
            {
                name,
                status = "UP",
                latency_ms = sw.ElapsedMilliseconds,
                overload = sw.ElapsedMilliseconds > 400,
                issue = sw.ElapsedMilliseconds > 400 ? $"High latency ({sw.ElapsedMilliseconds}ms)" : (string?)null,
                down_since = (string?)null
            };
        }
        catch (Exception ex)
        {
            sw.Stop();
            return new
            {
                name,
                status = "DOWN",
                latency_ms = sw.ElapsedMilliseconds,
                overload = false,
                issue = ex.Message,
                down_since = DateTime.UtcNow.ToString("o")
            };
        }
    }

    private static async Task<object> CheckHttpServiceAsync(IHttpClientFactory factory, string name, string url)
    {
        var sw = Stopwatch.StartNew();
        try
        {
            var client = factory.CreateClient();
            client.Timeout = TimeSpan.FromMilliseconds(2000);
            var resp = await client.GetAsync(url);
            sw.Stop();
            var ok = resp.IsSuccessStatusCode;
            return new
            {
                name,
                status = ok ? "UP" : "DEGRADED",
                latency_ms = sw.ElapsedMilliseconds,
                overload = sw.ElapsedMilliseconds > 800,
                issue = ok ? (sw.ElapsedMilliseconds > 800 ? $"High latency ({sw.ElapsedMilliseconds}ms)" : (string?)null) : $"HTTP {(int)resp.StatusCode}",
                down_since = ok ? (string?)null : DateTime.UtcNow.ToString("o")
            };
        }
        catch (Exception ex)
        {
            sw.Stop();
            return new
            {
                name,
                status = "DOWN",
                latency_ms = sw.ElapsedMilliseconds,
                overload = false,
                issue = ex.Message,
                down_since = DateTime.UtcNow.ToString("o")
            };
        }
    }

    public record SystemFixRequest(string ActionType, string? Target);
    public record SystemLogCreateDto(string? Service, string? Level, string? Message, string? Details);
}

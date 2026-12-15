using System.Data;
using Dapper;

namespace PruvaVoice.Api.Services;

/// <summary>
/// Periodically purges expired rows from ai_conversation_memory and ai_answer_cache
/// to enforce data retention policies for kids' conversation data.
/// </summary>
public class RetentionPurgeService : BackgroundService
{
    private readonly IServiceProvider _services;
    private readonly ILogger<RetentionPurgeService> _logger;

    public RetentionPurgeService(IServiceProvider services, ILogger<RetentionPurgeService> logger)
    {
        _services = services;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // Delay briefly so startup table creation finishes first
        await Task.Delay(TimeSpan.FromSeconds(15), stoppingToken);

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = _services.CreateScope();
                var db = scope.ServiceProvider.GetRequiredService<IDbConnection>();
                var memDeleted = await db.ExecuteAsync(
                    "DELETE FROM ai_conversation_memory WHERE expires_at <= now();");
                var cacheDeleted = await db.ExecuteAsync(
                    "DELETE FROM ai_answer_cache WHERE quality <> 'blocked' AND expires_at <= now();");

                if (memDeleted > 0 || cacheDeleted > 0)
                {
                    _logger.LogInformation(
                        "[RetentionPurge] Purged {MemCount} expired memories and {CacheCount} expired cache entries",
                        memDeleted, cacheDeleted);
                }
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "[RetentionPurge] Purge cycle failed");
            }

            await Task.Delay(TimeSpan.FromHours(6), stoppingToken);
        }
    }
}

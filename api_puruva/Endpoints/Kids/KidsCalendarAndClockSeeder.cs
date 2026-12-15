using System.Data;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Compatibility stub retained only so callers don't break; seeding now runs through KidsTypedSchemaSeeder + KidsSeedDataMigration.
/// </summary>
internal static class KidsCalendarAndClockSeeder
{
    internal static Task EnsureCalendarAndClockSeededAsync(IDbConnection db)
        => KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
}

using System.Data;

namespace ApiPuruva.Services;

/// <summary>
/// Legacy LearningCatalogService retired in favor of the 3-Layer typed schema (KidsTypedSchemaSeeder).
/// </summary>
public static class LearningCatalogService
{
    public static Task EnsureCatalogTablesAsync(IDbConnection db)
        => PruvaVoice.Api.Endpoints.Kids.KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db);
}

using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Caching.Memory;

namespace PruvaVoice.Api.Endpoints.Kids;

/// <summary>
/// Admin Taxonomy & Course Hub for http://localhost:3000/#/settings/learning_catalog
/// Manages all 7 Layer-1 Master Lookups + Course Playlists:
///   kids_subject, kids_category, kids_age_group, kids_difficulty, kids_course (+ kids_course_item), kids_language, kids_tag
/// </summary>
public static class KidsTaxonomyEndpoints
{
    public static void MapKidsTaxonomyEndpoints(this WebApplication app)
    {
        var admin = app.MapGroup("").RequireAuthorization("AdminOnly");

        // Single bundle call for dropdowns & filters across Admin + Flutter
        app.MapGet("/api/kids/taxonomy", async (IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var subjects = await db.QueryAsync<dynamic>("SELECT * FROM kids_subject WHERE is_active = TRUE ORDER BY sort_order ASC, name_en ASC");
            var categories = await db.QueryAsync<dynamic>("SELECT * FROM kids_category WHERE is_active = TRUE ORDER BY sort_order ASC, name_en ASC");
            var ageGroups = await db.QueryAsync<dynamic>("SELECT * FROM kids_age_group WHERE is_active = TRUE ORDER BY sort_order ASC, age_min ASC");
            var difficulties = await db.QueryAsync<dynamic>("SELECT * FROM kids_difficulty WHERE is_active = TRUE ORDER BY level_order ASC");
            var languages = await db.QueryAsync<dynamic>("SELECT * FROM kids_language WHERE is_active = TRUE ORDER BY sort_order ASC");
            var courses = await db.QueryAsync<dynamic>("SELECT * FROM kids_course WHERE is_active = TRUE ORDER BY sort_order ASC, title_en ASC");
            var tags = await db.QueryAsync<dynamic>("SELECT * FROM kids_tag WHERE is_active = TRUE ORDER BY label ASC");
            return Results.Ok(new { success = true, subjects, categories, age_groups = ageGroups, difficulties, languages, courses, tags });
        });

        admin.MapGet("/api/admin/kids/taxonomy/all", async (IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var subjects = await db.QueryAsync<dynamic>("SELECT * FROM kids_subject ORDER BY sort_order ASC, name_en ASC");
            var categories = await db.QueryAsync<dynamic>("SELECT * FROM kids_category ORDER BY sort_order ASC, name_en ASC");
            var ageGroups = await db.QueryAsync<dynamic>("SELECT * FROM kids_age_group ORDER BY sort_order ASC, age_min ASC");
            var difficulties = await db.QueryAsync<dynamic>("SELECT * FROM kids_difficulty ORDER BY level_order ASC");
            var languages = await db.QueryAsync<dynamic>("SELECT * FROM kids_language ORDER BY sort_order ASC");
            var courses = await db.QueryAsync<dynamic>("SELECT * FROM kids_course ORDER BY sort_order ASC, title_en ASC");
            var tags = await db.QueryAsync<dynamic>("SELECT * FROM kids_tag ORDER BY label ASC");
            var version = await KidsTypedSchemaSeeder.ComputeKidsVersionAsync(db);
            return Results.Ok(new { success = true, version, subjects, categories, age_groups = ageGroups, difficulties, languages, courses, tags });
        });

        // 1. Subjects CRUD
        admin.MapPost("/api/admin/kids/taxonomy/subjects", async (UpsertSubjectDto dto, IDbConnection db, IMemoryCache cache, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"subj_{Guid.NewGuid().ToString("N")[..6]}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_subject (id, code, name_en, name_hi, icon_emoji, color_hex, sort_order, is_active, updated_at)
                VALUES (@Id, @Code, @En, @Hi, @Emoji, @Color, @Sort, @Active, now())
                ON CONFLICT (id) DO UPDATE SET
                    code = EXCLUDED.code, name_en = EXCLUDED.name_en, name_hi = EXCLUDED.name_hi,
                    icon_emoji = EXCLUDED.icon_emoji, color_hex = EXCLUDED.color_hex,
                    sort_order = EXCLUDED.sort_order, is_active = EXCLUDED.is_active, updated_at = now()",
                new { Id = id, Code = dto.Code ?? id, En = dto.NameEn ?? "Subject", Hi = dto.NameHi ?? "", Emoji = dto.IconEmoji ?? "📘", Color = dto.ColorHex ?? "#3B82F6", Sort = dto.SortOrder ?? 10, Active = dto.IsActive ?? true });
            return Results.Ok(new { success = true, id });
        });

        admin.MapDelete("/api/admin/kids/taxonomy/subjects/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_subject WHERE id = @Id", new { Id = id });
            return Results.Ok(new { success = true, id });
        });

        // 2. Categories CRUD
        admin.MapPost("/api/admin/kids/taxonomy/categories", async (UpsertCategoryDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"cat_{Guid.NewGuid().ToString("N")[..6]}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_category (id, code, name_en, name_hi, subject_id, group_key, icon_emoji, sort_order, is_active, updated_at)
                VALUES (@Id, @Code, @En, @Hi, NULLIF(@SubjId, ''), @GroupKey, @Emoji, @Sort, @Active, now())
                ON CONFLICT (id) DO UPDATE SET
                    code = EXCLUDED.code, name_en = EXCLUDED.name_en, name_hi = EXCLUDED.name_hi,
                    subject_id = EXCLUDED.subject_id, group_key = EXCLUDED.group_key,
                    icon_emoji = EXCLUDED.icon_emoji, sort_order = EXCLUDED.sort_order, is_active = EXCLUDED.is_active, updated_at = now()",
                new { Id = id, Code = dto.Code ?? id, En = dto.NameEn ?? "Category", Hi = dto.NameHi ?? "", SubjId = dto.SubjectId ?? "", GroupKey = dto.GroupKey ?? id, Emoji = dto.IconEmoji ?? "📂", Sort = dto.SortOrder ?? 10, Active = dto.IsActive ?? true });
            return Results.Ok(new { success = true, id });
        });

        admin.MapDelete("/api/admin/kids/taxonomy/categories/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_category WHERE id = @Id", new { Id = id });
            return Results.Ok(new { success = true, id });
        });

        // 3. Difficulties CRUD
        admin.MapPost("/api/admin/kids/taxonomy/difficulties", async (UpsertDifficultyDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var code = string.IsNullOrWhiteSpace(dto.Code) ? "easy" : dto.Code.Trim().ToLowerInvariant();
            await db.ExecuteAsync(@"
                INSERT INTO kids_difficulty (code, label, level_order, badge_color, star_multiplier, is_active)
                VALUES (@Code, @Label, @Lvl, @Color, @Mult, @Active)
                ON CONFLICT (code) DO UPDATE SET
                    label = EXCLUDED.label, level_order = EXCLUDED.level_order,
                    badge_color = EXCLUDED.badge_color, star_multiplier = EXCLUDED.star_multiplier, is_active = EXCLUDED.is_active",
                new { Code = code, Label = dto.Label ?? code, Lvl = dto.LevelOrder ?? 1, Color = dto.BadgeColor ?? "#10B981", Mult = dto.StarMultiplier ?? 1.0, Active = dto.IsActive ?? true });
            return Results.Ok(new { success = true, code });
        });

        // 4. Languages CRUD
        admin.MapPost("/api/admin/kids/taxonomy/languages", async (UpsertLanguageDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var code = string.IsNullOrWhiteSpace(dto.Code) ? "hinglish" : dto.Code.Trim().ToLowerInvariant();
            await db.ExecuteAsync(@"
                INSERT INTO kids_language (code, name, native_label, sort_order, is_active)
                VALUES (@Code, @Name, @Native, @Sort, @Active)
                ON CONFLICT (code) DO UPDATE SET
                    name = EXCLUDED.name, native_label = EXCLUDED.native_label,
                    sort_order = EXCLUDED.sort_order, is_active = EXCLUDED.is_active",
                new { Code = code, Name = dto.Name ?? code, Native = dto.NativeLabel ?? "", Sort = dto.SortOrder ?? 10, Active = dto.IsActive ?? true });
            return Results.Ok(new { success = true, code });
        });

        // 5. Tags CRUD
        admin.MapPost("/api/admin/kids/taxonomy/tags", async (UpsertTagDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var slug = (dto.Slug ?? dto.Label ?? "tag").Trim().ToLowerInvariant().Replace(" ", "_");
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"tag_{slug}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_tag (id, slug, label, tag_group, color_hex, is_active)
                VALUES (@Id, @Slug, @Label, @Grp, @Color, @Active)
                ON CONFLICT (id) DO UPDATE SET
                    slug = EXCLUDED.slug, label = EXCLUDED.label, tag_group = EXCLUDED.tag_group,
                    color_hex = EXCLUDED.color_hex, is_active = EXCLUDED.is_active",
                new { Id = id, Slug = slug, Label = dto.Label ?? slug, Grp = dto.TagGroup ?? "topic", Color = dto.ColorHex ?? "#8B5CF6", Active = dto.IsActive ?? true });
            return Results.Ok(new { success = true, id });
        });

        admin.MapDelete("/api/admin/kids/taxonomy/tags/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_tag WHERE id = @Id", new { Id = id });
            return Results.Ok(new { success = true, id });
        });

        // 6. Courses & Playlist Builder CRUD
        admin.MapPost("/api/admin/kids/taxonomy/courses", async (UpsertCourseDto dto, IDbConnection db, IWebHostEnvironment env) =>
        {
            await KidsTypedSchemaSeeder.EnsureTypedSchemaAndSeedAsync(db, env.WebRootPath);
            var id = string.IsNullOrWhiteSpace(dto.Id) ? $"course_{Guid.NewGuid().ToString("N")[..6]}" : dto.Id.Trim();
            await db.ExecuteAsync(@"
                INSERT INTO kids_course (id, code, title_en, title_hi, description, subject_id, category_id, age_group_id, difficulty, language_code, cover_emoji, sort_order, is_active, updated_at)
                VALUES (@Id, @Code, @En, @Hi, @Desc, NULLIF(@SubjId,''), NULLIF(@CatId,''), NULLIF(@AgeId,''), @Diff, @Lang, @Emoji, @Sort, @Active, now())
                ON CONFLICT (id) DO UPDATE SET
                    code = EXCLUDED.code, title_en = EXCLUDED.title_en, title_hi = EXCLUDED.title_hi,
                    description = EXCLUDED.description, subject_id = EXCLUDED.subject_id,
                    category_id = EXCLUDED.category_id, age_group_id = EXCLUDED.age_group_id,
                    difficulty = EXCLUDED.difficulty, language_code = EXCLUDED.language_code,
                    cover_emoji = EXCLUDED.cover_emoji, sort_order = EXCLUDED.sort_order, is_active = EXCLUDED.is_active, updated_at = now()",
                new
                {
                    Id = id, Code = dto.Code ?? id, En = dto.TitleEn ?? "New Course", Hi = dto.TitleHi ?? "", Desc = dto.Description ?? "",
                    SubjId = dto.SubjectId ?? "", CatId = dto.CategoryId ?? "", AgeId = dto.AgeGroupId ?? "",
                    Diff = string.IsNullOrWhiteSpace(dto.Difficulty) ? "easy" : dto.Difficulty.Trim().ToLowerInvariant(),
                    Lang = string.IsNullOrWhiteSpace(dto.LanguageCode) ? "hinglish" : dto.LanguageCode.Trim().ToLowerInvariant(),
                    Emoji = dto.CoverEmoji ?? "🎓", Sort = dto.SortOrder ?? 10, Active = dto.IsActive ?? true
                });
            return Results.Ok(new { success = true, id });
        });

        admin.MapGet("/api/admin/kids/taxonomy/courses/{courseId}/items", async (string courseId, IDbConnection db) =>
        {
            var items = await db.QueryAsync<dynamic>(@"
                SELECT ci.id, ci.course_id, ci.item_id, ci.unit_title, ci.sort_order,
                       si.item_type, si.title_en, si.title_hi, si.emoji, si.difficulty
                FROM kids_course_item ci
                JOIN kids_study_item si ON si.id = ci.item_id
                WHERE ci.course_id = @CourseId
                ORDER BY ci.sort_order ASC", new { CourseId = courseId });
            return Results.Ok(new { success = true, items });
        });

        admin.MapPost("/api/admin/kids/taxonomy/courses/{courseId}/items", async (string courseId, AddCourseItemDto dto, IDbConnection db) =>
        {
            var id = $"ci_{Guid.NewGuid().ToString("N")[..8]}";
            await db.ExecuteAsync(@"
                INSERT INTO kids_course_item (id, course_id, item_id, unit_title, sort_order)
                VALUES (@Id, @CourseId, @ItemId, @UnitTitle, @SortOrder)
                ON CONFLICT (course_id, item_id) DO UPDATE SET unit_title = EXCLUDED.unit_title, sort_order = EXCLUDED.sort_order",
                new { Id = id, CourseId = courseId, dto.ItemId, UnitTitle = dto.UnitTitle ?? "", SortOrder = dto.SortOrder });
            return Results.Ok(new { success = true, id });
        });

        admin.MapDelete("/api/admin/kids/taxonomy/courses/{id}", async (string id, IDbConnection db) =>
        {
            await db.ExecuteAsync("DELETE FROM kids_course WHERE id = @Id", new { Id = id });
            return Results.Ok(new { success = true, id });
        });
    }
}

public record UpsertSubjectDto(string? Id = null, string? Code = null, string? NameEn = null, string? NameHi = null, string? IconEmoji = null, string? ColorHex = null, int? SortOrder = null, bool? IsActive = null);
public record UpsertCategoryDto(string? Id = null, string? Code = null, string? NameEn = null, string? NameHi = null, string? SubjectId = null, string? GroupKey = null, string? IconEmoji = null, int? SortOrder = null, bool? IsActive = null);
public record UpsertDifficultyDto(string Code, string? Label = null, int? LevelOrder = null, string? BadgeColor = null, double? StarMultiplier = null, bool? IsActive = null);
public record UpsertLanguageDto(string Code, string? Name = null, string? NativeLabel = null, int? SortOrder = null, bool? IsActive = null);
public record UpsertTagDto(string? Id = null, string? Slug = null, string? Label = null, string? TagGroup = null, string? ColorHex = null, bool? IsActive = null);
public record UpsertCourseDto(string? Id = null, string? Code = null, string? TitleEn = null, string? TitleHi = null, string? Description = null, string? SubjectId = null, string? CategoryId = null, string? AgeGroupId = null, string? Difficulty = null, string? LanguageCode = null, string? CoverEmoji = null, int? SortOrder = null, bool? IsActive = null);
public record AddCourseItemDto(string ItemId, string? UnitTitle = null, int SortOrder = 10);

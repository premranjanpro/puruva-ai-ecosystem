using System.Data;
using System.Security.Claims;
using ApiPuruva.Services;
using Dapper;

namespace PruvaVoice.Api.Endpoints;

public sealed record UpsertBillingPlanDto(
    string Id,
    string Name,
    string? Description,
    string AppType,
    string BillingMode,
    string QuotaPeriod,
    int FreeMinutesLimit,
    decimal OverageRatePerMinute,
    bool IsDefault,
    bool IsActive
);

public sealed record UpdateUserBillingDto(
    string? PlanId,
    string? OverrideBillingMode,
    string? OverrideQuotaPeriod,
    int? OverrideFreeMinutesLimit,
    decimal? OverrideRatePerMinute,
    bool ResetPeriodUsage = false
);

public sealed record RecordCallUsageDto(
    Guid? CallId,
    Guid UserId,
    string? PersonaId,
    int DurationSeconds,
    decimal BilledAmount,
    decimal SttAudioSeconds,
    int TtsCharacters,
    string? TtsEngine,
    int LlmInputTokens,
    int LlmOutputTokens,
    decimal EstimatedProviderCost
);

public static class BillingEndpoints
{
    public static void MapBillingEndpoints(this WebApplication app)
    {
        app.MapGet("/api/admin/billing/plans", async (IDbConnection db) =>
        {
            await BillingService.EnsureBillingTablesAsync(db);
            var plans = await db.QueryAsync("SELECT * FROM billing_plans ORDER BY app_type, is_default DESC, name");
            return Results.Ok(plans);
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/billing/plans", async (UpsertBillingPlanDto dto, IDbConnection db) =>
        {
            await BillingService.EnsureBillingTablesAsync(db);
            if (string.IsNullOrWhiteSpace(dto.Id) || string.IsNullOrWhiteSpace(dto.Name))
                return Results.BadRequest(new { error = "Plan id and name are required." });

            var appType = string.IsNullOrWhiteSpace(dto.AppType) ? "all" : dto.AppType.Trim().ToLowerInvariant();
            if (dto.IsDefault)
            {
                await db.ExecuteAsync("UPDATE billing_plans SET is_default = FALSE WHERE app_type = @appType", new { appType });
            }

            await db.ExecuteAsync(@"
                INSERT INTO billing_plans (id, name, description, app_type, billing_mode, quota_period, free_minutes_limit, overage_rate_per_minute, is_default, is_active, updated_at)
                VALUES (@Id, @Name, @Description, @appType, @BillingMode, @QuotaPeriod, @FreeMinutesLimit, @OverageRatePerMinute, @IsDefault, @IsActive, now())
                ON CONFLICT (id) DO UPDATE SET
                    name = EXCLUDED.name,
                    description = EXCLUDED.description,
                    app_type = EXCLUDED.app_type,
                    billing_mode = EXCLUDED.billing_mode,
                    quota_period = EXCLUDED.quota_period,
                    free_minutes_limit = EXCLUDED.free_minutes_limit,
                    overage_rate_per_minute = EXCLUDED.overage_rate_per_minute,
                    is_default = EXCLUDED.is_default,
                    is_active = EXCLUDED.is_active,
                    updated_at = now()",
                new { dto.Id, dto.Name, dto.Description, appType, dto.BillingMode, dto.QuotaPeriod, dto.FreeMinutesLimit, dto.OverageRatePerMinute, dto.IsDefault, dto.IsActive });

            return Results.Ok(new { ok = true, id = dto.Id });
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/admin/billing/users/{userId:guid}", async (Guid userId, IDbConnection db) =>
        {
            var rule = await BillingService.ResolveEffectiveBillingAsync(db, userId, "puruva_kids", 3.00m);
            var sub = await db.QueryFirstOrDefaultAsync("SELECT * FROM user_billing_subscriptions WHERE user_id = @userId", new { userId });
            return Results.Ok(new { effective = rule, subscription = sub });
        }).RequireAuthorization("AdminOnly");

        app.MapPut("/api/admin/billing/users/{userId:guid}", async (Guid userId, UpdateUserBillingDto dto, IDbConnection db) =>
        {
            await BillingService.AssignDefaultPlanAsync(db, userId, "puruva_kids");

            if (!string.IsNullOrWhiteSpace(dto.PlanId))
            {
                await db.ExecuteAsync("UPDATE user_billing_subscriptions SET plan_id = @PlanId, updated_at = now() WHERE user_id = @userId",
                    new { userId, dto.PlanId });
            }

            await db.ExecuteAsync(@"
                UPDATE user_billing_subscriptions SET
                    override_billing_mode = @OverrideBillingMode,
                    override_quota_period = @OverrideQuotaPeriod,
                    override_free_minutes_limit = @OverrideFreeMinutesLimit,
                    override_rate_per_minute = @OverrideRatePerMinute,
                    minutes_used_in_period = CASE WHEN @ResetPeriodUsage THEN 0 ELSE minutes_used_in_period END,
                    updated_at = now()
                WHERE user_id = @userId",
                new { userId, dto.OverrideBillingMode, dto.OverrideQuotaPeriod, dto.OverrideFreeMinutesLimit, dto.OverrideRatePerMinute, dto.ResetPeriodUsage });

            var rule = await BillingService.ResolveEffectiveBillingAsync(db, userId, "puruva_kids", 3.00m);
            return Results.Ok(new { ok = true, effective = rule });
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/admin/billing/usage-summary", async (IDbConnection db) =>
        {
            await BillingService.EnsureBillingTablesAsync(db);
            var rows = await db.QueryAsync(@"
                SELECT
                    user_id,
                    COUNT(*) AS total_calls,
                    ROUND(SUM(duration_seconds) / 60.0, 2) AS total_minutes,
                    SUM(stt_audio_seconds) AS total_stt_seconds,
                    SUM(tts_characters) AS total_tts_chars,
                    SUM(llm_input_tokens + llm_output_tokens) AS total_llm_tokens,
                    SUM(billed_amount) AS total_billed_inr,
                    SUM(estimated_provider_cost) AS total_provider_cost_inr
                FROM call_usage_ledger
                GROUP BY user_id
                ORDER BY total_provider_cost_inr DESC
                LIMIT 100");
            return Results.Ok(rows);
        }).RequireAuthorization("AdminOnly");

        app.MapGet("/api/billing/my-plan", async (ClaimsPrincipal cp, HttpContext http, IDbConnection db) =>
        {
            var idStr = cp.FindFirstValue(ClaimTypes.NameIdentifier) ?? cp.FindFirstValue("sub");
            if (!Guid.TryParse(idStr, out var userId) || userId == Guid.Empty) return Results.Unauthorized();
            var appType = (http.Request.Headers["X-App-Type"].FirstOrDefault() ?? "puruva_kids").Trim().ToLowerInvariant();
            var rule = await BillingService.ResolveEffectiveBillingAsync(db, userId, appType, 3.00m);
            return Results.Ok(rule);
        }).RequireAuthorization();

        app.MapPost("/api/billing/usage", async (RecordCallUsageDto dto, IDbConnection db) =>
        {
            await BillingService.EnsureBillingTablesAsync(db);
            var minutes = Math.Round(dto.DurationSeconds / 60.0m, 2);

            await db.ExecuteAsync(@"
                UPDATE user_billing_subscriptions
                SET minutes_used_in_period = minutes_used_in_period + @minutes, updated_at = now()
                WHERE user_id = @UserId", new { dto.UserId, minutes });

            var planId = await db.ExecuteScalarAsync<string?>("SELECT plan_id FROM user_billing_subscriptions WHERE user_id = @UserId", new { dto.UserId });

            await db.ExecuteAsync(@"
                INSERT INTO call_usage_ledger (
                    call_id, user_id, persona_id, plan_id, duration_seconds, billed_amount,
                    stt_audio_seconds, tts_characters, tts_engine, llm_input_tokens, llm_output_tokens, estimated_provider_cost
                ) VALUES (
                    @CallId, @UserId, @PersonaId, @planId, @DurationSeconds, @BilledAmount,
                    @SttAudioSeconds, @TtsCharacters, @TtsEngine, @LlmInputTokens, @LlmOutputTokens, @EstimatedProviderCost
                )",
                new
                {
                    dto.CallId, dto.UserId, dto.PersonaId, planId, dto.DurationSeconds, dto.BilledAmount,
                    dto.SttAudioSeconds, dto.TtsCharacters, dto.TtsEngine, dto.LlmInputTokens, dto.LlmOutputTokens, dto.EstimatedProviderCost
                });

            return Results.Ok(new { ok = true, minutesRecorded = minutes });
        });

        app.MapPost("/api/billing/tick", async (RecordCallTickDto dto, IDbConnection db) =>
        {
            await BillingService.EnsureBillingTablesAsync(db);
            var tickMinutes = Math.Round(dto.ElapsedSeconds / 60.0m, 4);

            await db.ExecuteAsync(@"
                UPDATE user_billing_subscriptions
                SET minutes_used_in_period = minutes_used_in_period + @tickMinutes, updated_at = now()
                WHERE user_id = @UserId", new { dto.UserId, tickMinutes });

            var rule = await BillingService.ResolveEffectiveBillingAsync(db, dto.UserId, "puruva_kids", 3.00m);
            if (rule.BillingMode == "unlimited")
                return Results.Ok(new { shouldDisconnect = false, reason = "OK", remainingFreeMinutes = 999999m });

            if (rule.BillingMode == "quota_hard_stop" && rule.RemainingFreeMinutes <= 0)
                return Results.Ok(new { shouldDisconnect = true, reason = "QUOTA_EXHAUSTED", remainingFreeMinutes = 0m });

            if (rule.BillingMode == "per_minute" || (rule.BillingMode == "quota_then_per_minute" && rule.RemainingFreeMinutes <= 0))
            {
                var charge = Math.Round(tickMinutes * rule.OverageRatePerMinute, 2);
                if (charge > 0)
                {
                    await db.ExecuteAsync(@"
                        UPDATE wallet_account SET balance = GREATEST(0, balance - @charge), updated_at = now()
                        WHERE user_id = @UserId", new { dto.UserId, charge });
                }
                var bal = await db.ExecuteScalarAsync<decimal?>("SELECT balance FROM wallet_account WHERE user_id = @UserId", new { dto.UserId }) ?? 0m;
                if (bal <= 0)
                    return Results.Ok(new { shouldDisconnect = true, reason = "LOW_BALANCE", remainingFreeMinutes = 0m, balance = bal });
            }

            return Results.Ok(new { shouldDisconnect = false, reason = "OK", remainingFreeMinutes = rule.RemainingFreeMinutes });
        });
    }
}

public sealed record RecordCallTickDto(Guid UserId, int ElapsedSeconds);

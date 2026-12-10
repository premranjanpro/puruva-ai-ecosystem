using System.Data;
using Dapper;

namespace ApiPuruva.Services;

public sealed record EffectiveBillingRule(
    string PlanId,
    string PlanName,
    string BillingMode,
    string QuotaPeriod,
    int FreeMinutesLimit,
    decimal MinutesUsedInPeriod,
    decimal OverageRatePerMinute,
    decimal RemainingFreeMinutes
);

public static class BillingService
{
    public static async Task EnsureBillingTablesAsync(IDbConnection db)
    {
        await db.ExecuteAsync(@"
            CREATE TABLE IF NOT EXISTS billing_plans (
                id VARCHAR(64) PRIMARY KEY,
                name VARCHAR(120) NOT NULL,
                description TEXT NULL,
                app_type VARCHAR(32) NOT NULL DEFAULT 'all',
                billing_mode VARCHAR(32) NOT NULL DEFAULT 'per_minute',
                quota_period VARCHAR(16) NOT NULL DEFAULT 'none',
                free_minutes_limit INT NOT NULL DEFAULT 0,
                overage_rate_per_minute NUMERIC(10,2) NOT NULL DEFAULT 1.00,
                is_default BOOLEAN NOT NULL DEFAULT FALSE,
                is_active BOOLEAN NOT NULL DEFAULT TRUE,
                created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS user_billing_subscriptions (
                user_id UUID PRIMARY KEY,
                plan_id VARCHAR(64) NOT NULL REFERENCES billing_plans(id),
                override_billing_mode VARCHAR(32) NULL,
                override_quota_period VARCHAR(16) NULL,
                override_free_minutes_limit INT NULL,
                override_rate_per_minute NUMERIC(10,2) NULL,
                period_start_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                period_end_at TIMESTAMPTZ NULL,
                minutes_used_in_period NUMERIC(10,2) NOT NULL DEFAULT 0,
                updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );

            CREATE TABLE IF NOT EXISTS call_usage_ledger (
                id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
                call_id UUID NULL,
                user_id UUID NOT NULL,
                persona_id VARCHAR(100) NULL,
                plan_id VARCHAR(64) NULL,
                duration_seconds INT NOT NULL DEFAULT 0,
                billed_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
                stt_audio_seconds NUMERIC(10,2) NOT NULL DEFAULT 0,
                tts_characters INT NOT NULL DEFAULT 0,
                tts_engine VARCHAR(64) NULL,
                llm_input_tokens INT NOT NULL DEFAULT 0,
                llm_output_tokens INT NOT NULL DEFAULT 0,
                estimated_provider_cost NUMERIC(10,4) NOT NULL DEFAULT 0,
                created_at TIMESTAMPTZ NOT NULL DEFAULT now()
            );
            CREATE INDEX IF NOT EXISTS idx_call_usage_ledger_user ON call_usage_ledger(user_id, created_at DESC);
        ");

        var count = await db.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM billing_plans");
        if (count == 0)
        {
            await db.ExecuteAsync(@"
                INSERT INTO billing_plans (id, name, description, app_type, billing_mode, quota_period, free_minutes_limit, overage_rate_per_minute, is_default, is_active)
                VALUES
                ('plan_kids_default', 'Kids Monthly 200m + ₹1/min', 'Default kids plan: 200 free minutes per month, then ₹1/min.', 'puruva_kids', 'quota_then_per_minute', 'monthly', 200, 1.00, TRUE, TRUE),
                ('plan_kids_unlimited', 'Kids Unlimited Free', 'Unlimited free AI voice calls for VIP/approved kids.', 'puruva_kids', 'unlimited', 'none', 0, 0.00, FALSE, TRUE),
                ('plan_main_payg', 'Standard Pay-As-You-Go', 'Standard per-minute wallet billing.', 'puruva_main', 'per_minute', 'none', 0, 3.00, TRUE, TRUE)
                ON CONFLICT (id) DO NOTHING;
            ");
        }
    }

    public static DateTime? ComputePeriodEnd(string quotaPeriod, DateTime startUtc)
    {
        return quotaPeriod.ToLowerInvariant() switch
        {
            "daily" => startUtc.AddDays(1),
            "weekly" => startUtc.AddDays(7),
            "monthly" => startUtc.AddMonths(1),
            _ => null
        };
    }

    public static async Task AssignDefaultPlanAsync(IDbConnection db, Guid userId, string appType = "puruva_kids")
    {
        await EnsureBillingTablesAsync(db);
        var normalizedApp = string.IsNullOrWhiteSpace(appType) ? "puruva_kids" : appType.Trim().ToLowerInvariant();

        var plan = await db.QueryFirstOrDefaultAsync<(string Id, string QuotaPeriod)>(@"
            SELECT id, quota_period AS QuotaPeriod
            FROM billing_plans
            WHERE is_active = TRUE AND is_default = TRUE AND (app_type = @normalizedApp OR app_type = 'all')
            ORDER BY CASE WHEN app_type = @normalizedApp THEN 0 ELSE 1 END
            LIMIT 1", new { normalizedApp });

        if (string.IsNullOrEmpty(plan.Id))
        {
            plan = await db.QueryFirstOrDefaultAsync<(string Id, string QuotaPeriod)>(@"
                SELECT id, quota_period AS QuotaPeriod FROM billing_plans WHERE is_active = TRUE LIMIT 1");
        }

        if (string.IsNullOrEmpty(plan.Id)) return;

        var now = DateTime.UtcNow;
        var periodEnd = ComputePeriodEnd(plan.QuotaPeriod, now);

        await db.ExecuteAsync(@"
            INSERT INTO user_billing_subscriptions (user_id, plan_id, period_start_at, period_end_at, minutes_used_in_period, updated_at)
            VALUES (@userId, @planId, @now, @periodEnd, 0, now())
            ON CONFLICT (user_id) DO NOTHING",
            new { userId, planId = plan.Id, now, periodEnd });
    }

    public static async Task<EffectiveBillingRule> ResolveEffectiveBillingAsync(
        IDbConnection db,
        Guid userId,
        string appType,
        decimal personaFallbackRate)
    {
        await AssignDefaultPlanAsync(db, userId, appType);

        var row = await db.QueryFirstOrDefaultAsync<dynamic>(@"
            SELECT
                s.plan_id,
                p.name AS plan_name,
                COALESCE(s.override_billing_mode, p.billing_mode) AS billing_mode,
                COALESCE(s.override_quota_period, p.quota_period) AS quota_period,
                COALESCE(s.override_free_minutes_limit, p.free_minutes_limit) AS free_minutes_limit,
                COALESCE(s.override_rate_per_minute, p.overage_rate_per_minute) AS overage_rate_per_minute,
                s.period_start_at,
                s.period_end_at,
                s.minutes_used_in_period
            FROM user_billing_subscriptions s
            JOIN billing_plans p ON p.id = s.plan_id
            WHERE s.user_id = @userId", new { userId });

        if (row == null)
        {
            return new EffectiveBillingRule("fallback", "Fallback", "per_minute", "none", 0, 0m, personaFallbackRate, 0m);
        }

        string quotaPeriod = (string)row.quota_period;
        DateTime? periodEnd = row.period_end_at;
        decimal minutesUsed = (decimal)row.minutes_used_in_period;

        // Reset period if expired
        if (quotaPeriod != "none" && periodEnd.HasValue && DateTime.UtcNow > periodEnd.Value)
        {
            var newStart = DateTime.UtcNow;
            var newEnd = ComputePeriodEnd(quotaPeriod, newStart);
            minutesUsed = 0m;
            await db.ExecuteAsync(@"
                UPDATE user_billing_subscriptions
                SET period_start_at = @newStart, period_end_at = @newEnd, minutes_used_in_period = 0, updated_at = now()
                WHERE user_id = @userId", new { userId, newStart, newEnd });
        }

        int freeLimit = (int)row.free_minutes_limit;
        decimal remaining = Math.Max(0m, freeLimit - minutesUsed);

        return new EffectiveBillingRule(
            (string)row.plan_id,
            (string)row.plan_name,
            (string)row.billing_mode,
            quotaPeriod,
            freeLimit,
            minutesUsed,
            (decimal)row.overage_rate_per_minute,
            remaining
        );
    }
}

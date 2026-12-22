using System.Data;
using BCrypt.Net;
using Dapper;
using PruvaVoice.Api.Models;
using PruvaVoice.Api.Services;

namespace PruvaVoice.Api.Endpoints;

public static class AuthEndpoints
{
    public static void MapAuthEndpoints(this WebApplication app)
    {
        app.MapPost("/api/auth/request-otp", async (OtpRequestDto dto, IDbConnection db, OtpService otp) =>
        {
            if (string.IsNullOrWhiteSpace(dto.Phone) || dto.Phone.Length < 10) return Results.BadRequest("Invalid phone");

            // 1. Check if the user is currently suspended or deactivated
            var existingUser = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT status, is_blocked FROM app_user WHERE phone=@Phone", new { Phone = dto.Phone });
            if (existingUser != null && (((string?)existingUser.status ?? "active") != "active" || (bool?)existingUser.is_blocked == true))
            {
                return Results.BadRequest("This account has been deactivated/suspended. Please contact admin.");
            }

            // 2. Check 5 times limit window
            var requestCount = await db.ExecuteScalarAsync<int>(
                "SELECT count(1) FROM otp_request WHERE phone=@Phone AND created_at > now() - interval '1 hour'", new { Phone = dto.Phone });
            if (requestCount >= 5)
            {
                if (existingUser != null)
                {
                    await db.ExecuteAsync("UPDATE app_user SET status='suspended' WHERE phone=@Phone", new { Phone = dto.Phone });
                }
                else
                {
                    await db.ExecuteAsync("INSERT INTO app_user(phone, status) VALUES(@Phone, 'suspended') ON CONFLICT(phone) DO UPDATE SET status='suspended'", new { Phone = dto.Phone });
                }
                return Results.BadRequest("Too many OTP requests. Your account has been suspended for security. Please contact support.");
            }

            // 3. Check 1 minute resend cooldown
            var lastReq = await db.QueryFirstOrDefaultAsync<dynamic>(
                "SELECT created_at FROM otp_request WHERE phone=@Phone ORDER BY created_at DESC LIMIT 1", new { Phone = dto.Phone });
            if (lastReq != null)
            {
                DateTime lastTime = lastReq.created_at;
                if (DateTime.UtcNow - lastTime < TimeSpan.FromMinutes(1))
                {
                    return Results.BadRequest("Please wait 1 minute before resending OTP.");
                }
            }

            var generated = await otp.GenerateAndSendAsync(db, dto.Phone);
            var hash = BCrypt.Net.BCrypt.HashPassword(generated.code);
            await db.ExecuteAsync("INSERT INTO otp_request(phone, otp_hash, purpose, expires_at, provider) VALUES(@Phone,@Hash,'login',now()+ interval '5 minutes',@Provider)", new { dto.Phone, Hash = hash, Provider = generated.provider });
            return Results.Ok(new { message = "OTP sent", dev_otp = generated.returnInResponse ? generated.code : null });
        });

        app.MapPost("/api/auth/verify-otp", async (VerifyOtpDto dto, HttpContext http, IDbConnection db, JwtService jwt) =>
        {
            if (string.IsNullOrWhiteSpace(dto.Phone) || dto.Phone.Trim().Length < 10)
                return Results.BadRequest("Invalid phone number");

            var staticOtp = Environment.GetEnvironmentVariable("STATIC_DEV_OTP") ?? "1234";
            var isStaticBypass = !string.IsNullOrEmpty(staticOtp) && dto.Otp?.Trim() == staticOtp;

            if (!isStaticBypass)
            {
                var req = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT * FROM otp_request WHERE phone=@Phone AND verified_at IS NULL AND expires_at > now() ORDER BY created_at DESC LIMIT 1", new { dto.Phone });
                if (req == null) return Results.BadRequest("OTP expired");
                if (!BCrypt.Net.BCrypt.Verify(dto.Otp, (string)req.otp_hash)) return Results.BadRequest("Invalid OTP");
                await db.ExecuteAsync("UPDATE otp_request SET verified_at=now() WHERE id=@Id", new { Id = req.id });
            }

            var user = await db.QueryFirstOrDefaultAsync<AppUser>("SELECT id,phone,username,dob,display_name AS DisplayName,display_gender AS DisplayGender,role,status,is_host AS IsHost,is_host_approved AS IsHostApproved,referral_code AS ReferralCode,referred_by_user_id AS ReferredByUserId FROM app_user WHERE phone=@Phone", new { dto.Phone });
            bool isNew = false;
            if (user == null)
            {
                isNew = true;
                var bonusVal = await db.QueryFirstOrDefaultAsync<string>("SELECT value FROM app_setting WHERE key='welcome_bonus_amount'");
                decimal bonus = 5;
                if (!string.IsNullOrEmpty(bonusVal) && decimal.TryParse(bonusVal, out decimal parsedBonus))
                {
                    bonus = parsedBonus;
                }

                // Check Referral Code
                Guid? referrerId = null;
                string? refCode = dto.ReferralCode?.Trim().ToUpperInvariant();
                decimal referralReward = 10m;
                if (!string.IsNullOrEmpty(refCode))
                {
                    var refUser = await db.QueryFirstOrDefaultAsync<dynamic>("SELECT id, username FROM app_user WHERE UPPER(referral_code) = @refCode", new { refCode });
                    if (refUser != null)
                    {
                        referrerId = (Guid)refUser.id;
                        var refBonusVal = await db.QueryFirstOrDefaultAsync<string>("SELECT value FROM app_setting WHERE key='referral_bonus_amount'");
                        if (!string.IsNullOrEmpty(refBonusVal) && decimal.TryParse(refBonusVal, out decimal parsedRefBonus))
                        {
                            referralReward = parsedRefBonus;
                        }

                        var refereeBonusVal = await db.QueryFirstOrDefaultAsync<string>("SELECT value FROM app_setting WHERE key='referred_user_bonus_amount'");
                        if (!string.IsNullOrEmpty(refereeBonusVal) && decimal.TryParse(refereeBonusVal, out decimal parsedRefereeBonus))
                        {
                            bonus += parsedRefereeBonus;
                        }
                    }
                }

                string newRefCode = "REF" + Guid.NewGuid().ToString("N")[..6].ToUpperInvariant();

                user = await db.QueryFirstAsync<AppUser>(@"
                    INSERT INTO app_user(phone, profile_icon, last_login_at, referral_code, referred_by_user_id, assigned_persona_id) 
                    VALUES(@Phone, '👤', now(), @newRefCode, @referrerId, 'persona_role_kids_learning') 
                    RETURNING id, phone, username, dob, display_name AS DisplayName, display_gender AS DisplayGender, role, status, is_host AS IsHost, is_host_approved AS IsHostApproved, referral_code AS ReferralCode, referred_by_user_id AS ReferredByUserId", 
                    new { dto.Phone, newRefCode, referrerId });

                await ApiPuruva.Services.BillingService.AssignDefaultPlanAsync(db, user.Id, "puruva_kids");

                await db.ExecuteAsync("INSERT INTO wallet_account(user_id, balance, currency, updated_at) VALUES(@UserId, @Balance, 'INR', now())", new { UserId = user.Id, Balance = bonus });
                if (bonus > 0)
                {
                    string note = referrerId.HasValue ? "Welcome bonus & referral sign-up reward" : "Welcome bonus credit";
                    await db.ExecuteAsync("INSERT INTO wallet_transaction(user_id, txn_type, amount, balance_after, note) VALUES(@UserId, 'recharge', @Balance, @Balance, @note)", new { UserId = user.Id, Balance = bonus, note });
                }

                // Credit Referrer
                if (referrerId.HasValue)
                {
                    await db.ExecuteAsync(@"
                        INSERT INTO wallet_account(user_id, balance, currency, updated_at) 
                        VALUES (@referrerId, @referralReward, 'INR', now()) 
                        ON CONFLICT (user_id) DO UPDATE SET balance = wallet_account.balance + @referralReward, updated_at = now();

                        INSERT INTO wallet_transaction(user_id, txn_type, amount, note) 
                        VALUES (@referrerId, 'referral_bonus', @referralReward, 'Referral bonus for inviting new user');

                        INSERT INTO app_user_referral(referrer_user_id, referred_user_id, reward_amount, reward_status)
                        VALUES (@referrerId, @newUserId, @referralReward, 'credited');
                    ", new { referrerId = referrerId.Value, referralReward, newUserId = user.Id });
                }
            }
            else
            {
                if (!string.Equals(user.Status, "active", StringComparison.OrdinalIgnoreCase))
                {
                    return Results.Problem("Your account is deactivated/suspended by Admin.", statusCode: 403);
                }
                await db.ExecuteAsync("UPDATE app_user SET last_login_at=now() WHERE id=@Id", new { user.Id });
                if (string.IsNullOrEmpty(user.ReferralCode))
                {
                    string genCode = "REF" + Guid.NewGuid().ToString("N")[..6].ToUpperInvariant();
                    await db.ExecuteAsync("UPDATE app_user SET referral_code=@genCode WHERE id=@Id", new { genCode, user.Id });
                    user.ReferralCode = genCode;
                }
            }

            if (user.Status != "active") return Results.Forbid();

            var accBal = await db.ExecuteScalarAsync<decimal?>("SELECT balance FROM wallet_account WHERE user_id=@id", new { id = user.Id }) ?? 0m;
            var txnBal = await db.ExecuteScalarAsync<decimal?>("SELECT COALESCE(SUM(amount), 0) FROM wallet_transaction WHERE user_id=@id", new { id = user.Id }) ?? 0m;
            var userBalance = Math.Max(accBal, txnBal);

            var userResponse = new
            {
                user.Id,
                user.Phone,
                user.Username,
                user.Dob,
                DisplayName = user.DisplayName,
                DisplayGender = user.DisplayGender,
                Role = user.Role,
                Status = user.Status,
                IsHost = user.IsHost,
                IsHostApproved = user.IsHostApproved,
                ReferralCode = user.ReferralCode,
                wallet_balance = userBalance
            };

            var sid = await IssueRefreshCookieAsync(http, db, user.Id, user.Role);
            return Results.Ok(new { token = jwt.Create(user.Id, user.Phone, user.Role, sid, 60), user = userResponse, isNew });
        });

        app.MapPost("/api/auth/admin-login", async (AdminLoginDto dto, HttpContext http, IConfiguration config, IDbConnection db, JwtService jwt) =>
        {
            var expectedUser = config["Admin:Username"] ?? "admin";
            var expectedPass = config["Admin:Password"] ?? "1234";
            if (!string.Equals(dto.Username?.Trim(), expectedUser, StringComparison.Ordinal) ||
                !string.Equals(dto.Password, expectedPass, StringComparison.Ordinal))
            {
                return Results.Unauthorized();
            }

            var sid = await IssueRefreshCookieAsync(http, db, Guid.Empty, "admin");
            var token = jwt.Create(Guid.Empty, "admin", "admin", sid, 60);
            return Results.Ok(new { token, username = expectedUser, role = "admin" });
        });

        app.MapPost("/api/auth/refresh-token", async (HttpContext http, IDbConnection db, JwtService jwt) =>
        {
            var rawToken = http.Request.Cookies["puruva_refresh"];
            if (string.IsNullOrWhiteSpace(rawToken))
                return Results.Unauthorized();

            var deviceId = http.Request.Headers["X-Device-Id"].FirstOrDefault() ?? "unknown";
            var hash = HashToken(rawToken);
            var row = await db.QuerySingleOrDefaultAsync<RefreshTokenRow>(
                @"SELECT id, user_id, role, device_id, refresh_count, expires_at, revoked_at, access_ttl_minutes
                  FROM public.user_refresh_tokens
                  WHERE token_hash = @Hash",
                new { Hash = hash });

            if (row is null || row.revoked_at is not null || row.expires_at <= DateTimeOffset.UtcNow)
                return Results.Unauthorized();

            if (!string.Equals(row.device_id, deviceId, StringComparison.Ordinal))
            {
                await db.ExecuteAsync("UPDATE public.user_refresh_tokens SET revoked_at = NOW(), last_seen_at = NOW() WHERE id = @Id", new { row.id });
                http.Response.Cookies.Delete("puruva_refresh", BuildRefreshCookieOptions(http));
                return Results.Unauthorized();
            }

            await db.ExecuteAsync("UPDATE public.user_refresh_tokens SET revoked_at = NOW(), last_seen_at = NOW() WHERE id = @Id", new { row.id });
            var mux = http.RequestServices.GetService<StackExchange.Redis.IConnectionMultiplexer>();
            if (mux is not null && mux.IsConnected)
                await mux.GetDatabase().KeyDeleteAsync($"puruva:sid:{row.id}");
            var newSid = await IssueRefreshCookieAsync(http, db, row.user_id, row.role, row.refresh_count + 1, row.access_ttl_minutes);
            var newJwt = jwt.Create(row.user_id, row.role == "admin" ? "admin" : row.user_id.ToString(), row.role, newSid, row.access_ttl_minutes);
            return Results.Ok(new { token = newJwt, accessTtlMinutes = row.access_ttl_minutes });
        });

        app.MapPost("/api/auth/logout", async (HttpContext http, IDbConnection db) =>
        {
            var rawToken = http.Request.Cookies["puruva_refresh"];
            if (!string.IsNullOrWhiteSpace(rawToken))
            {
                var revokedId = await db.ExecuteScalarAsync<Guid?>(
                    "UPDATE public.user_refresh_tokens SET revoked_at = NOW() WHERE token_hash = @Hash RETURNING id",
                    new { Hash = HashToken(rawToken) });
                if (revokedId.HasValue)
                {
                    var mux = http.RequestServices.GetService<StackExchange.Redis.IConnectionMultiplexer>();
                    if (mux is not null && mux.IsConnected)
                        await mux.GetDatabase().KeyDeleteAsync($"puruva:sid:{revokedId.Value}");
                }
            }
            http.Response.Cookies.Delete("puruva_refresh", BuildRefreshCookieOptions(http));
            return Results.Ok(new { success = true });
        });

        app.MapGet("/api/admin/sessions", async (
            int? page,
            int? pageSize,
            string? platform,
            string? role,
            string? status,
            string? search,
            IDbConnection db) =>
        {
            var p = Math.Max(1, page ?? 1);
            var ps = Math.Clamp(pageSize ?? 50, 1, 100);
            var offset = (p - 1) * ps;

            var where = new List<string>();
            if (!string.IsNullOrWhiteSpace(platform)) where.Add("platform = @Platform");
            if (!string.IsNullOrWhiteSpace(role)) where.Add("role = @Role");
            if (status == "active") where.Add("revoked_at IS NULL AND expires_at > NOW()");
            else if (status == "revoked") where.Add("revoked_at IS NOT NULL");
            else if (status == "expired") where.Add("revoked_at IS NULL AND expires_at <= NOW()");
            if (!string.IsNullOrWhiteSpace(search))
                where.Add("(device_id ILIKE @Search OR COALESCE(ip_address,'') ILIKE @Search OR COALESCE(os_version,'') ILIKE @Search OR COALESCE(browser_name,'') ILIKE @Search)");

            var whereSql = where.Count > 0 ? "WHERE " + string.Join(" AND ", where) : "";
            var param = new
            {
                Platform = platform?.Trim(),
                Role = role?.Trim(),
                Search = string.IsNullOrWhiteSpace(search) ? null : $"%{search.Trim()}%",
                Limit = ps,
                Offset = offset,
            };

            var total = await db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM public.user_refresh_tokens {whereSql}", param);
            var items = await db.QueryAsync(
                $@"SELECT id, user_id AS ""userId"", role, device_id AS ""deviceId"", platform,
                          os_version AS ""osVersion"", browser_name AS ""browserName"", app_version AS ""appVersion"",
                          device_model AS ""deviceModel"", ip_address AS ""ipAddress"", last_seen_at AS ""lastSeenAt"",
                          refresh_count AS ""refreshCount"", last_refreshed_at AS ""lastRefreshedAt"",
                          access_ttl_minutes AS ""accessTtlMinutes"", expires_at AS ""expiresAt"",
                          revoked_at AS ""revokedAt"", created_at AS ""createdAt""
                   FROM public.user_refresh_tokens
                   {whereSql}
                   ORDER BY created_at DESC
                   LIMIT @Limit OFFSET @Offset",
                param);

            return Results.Ok(new
            {
                items,
                total,
                page = p,
                pageSize = ps,
                totalPages = (int)Math.Ceiling(total / (double)ps),
            });
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/sessions/{id:guid}/revoke", async (Guid id, HttpContext http, IDbConnection db) =>
        {
            await db.ExecuteAsync("UPDATE public.user_refresh_tokens SET revoked_at = NOW() WHERE id = @Id", new { Id = id });
            var mux = http.RequestServices.GetService<StackExchange.Redis.IConnectionMultiplexer>();
            if (mux is not null && mux.IsConnected)
                await mux.GetDatabase().KeyDeleteAsync($"puruva:sid:{id}");
            return Results.Ok(new { success = true });
        }).RequireAuthorization("AdminOnly");

        app.MapPost("/api/admin/sessions/{id:guid}/extend", async (Guid id, ExtendSessionDto dto, IDbConnection db) =>
        {
            var days = Math.Clamp(dto.ExtendDays ?? 7, 1, 90);
            var ttl = Math.Clamp(dto.AccessTtlMinutes ?? 60, 5, 1440);
            await db.ExecuteAsync(
                @"UPDATE public.user_refresh_tokens
                  SET expires_at = GREATEST(expires_at, NOW()) + (@Days || ' days')::interval,
                      access_ttl_minutes = @Ttl
                  WHERE id = @Id AND revoked_at IS NULL",
                new { Id = id, Days = days, Ttl = ttl });
            return Results.Ok(new { success = true, extendDays = days, accessTtlMinutes = ttl });
        }).RequireAuthorization("AdminOnly");
    }

    private static CookieOptions BuildRefreshCookieOptions(HttpContext http, DateTimeOffset? expires = null)
    {
        var isHttps = http.Request.IsHttps ||
            string.Equals(http.Request.Headers["X-Forwarded-Proto"].FirstOrDefault(), "https", StringComparison.OrdinalIgnoreCase);
        return new CookieOptions
        {
            HttpOnly = true,
            Secure = isHttps,
            SameSite = isHttps ? SameSiteMode.None : SameSiteMode.Lax,
            Path = "/api/auth",
            Expires = expires,
        };
    }

    private static string HashToken(string raw)
    {
        var bytes = System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(raw));
        return Convert.ToHexString(bytes);
    }

    private static async Task<Guid> IssueRefreshCookieAsync(
        HttpContext http,
        IDbConnection db,
        Guid userId,
        string role,
        int refreshCount = 0,
        int accessTtlMinutes = 60)
    {
        var sid = Guid.NewGuid();
        var raw = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(64));
        var hash = HashToken(raw);
        var deviceId = http.Request.Headers["X-Device-Id"].FirstOrDefault() ?? "unknown";
        var platform = http.Request.Headers["X-Platform"].FirstOrDefault() ?? "web";
        var osVersion = http.Request.Headers["X-Os-Version"].FirstOrDefault();
        var browserName = http.Request.Headers["X-Browser-Name"].FirstOrDefault();
        var appVersion = http.Request.Headers["X-App-Version"].FirstOrDefault();
        var deviceModel = http.Request.Headers["X-Device-Model"].FirstOrDefault();
        var ip = http.Connection.RemoteIpAddress?.ToString();
        var ua = http.Request.Headers.UserAgent.ToString();

        await db.ExecuteAsync(
            @"INSERT INTO public.user_refresh_tokens
                (id, user_id, role, token_hash, device_id, platform, os_version, browser_name, app_version, device_model,
                 ip_address, user_agent, refresh_count, last_refreshed_at, access_ttl_minutes, expires_at)
              VALUES
                (@Sid, @UserId, @Role, @Hash, @DeviceId, @Platform, @OsVersion, @BrowserName, @AppVersion, @DeviceModel,
                 @Ip, @Ua, @RefreshCount, CASE WHEN @RefreshCount > 0 THEN NOW() ELSE NULL END, @Ttl, NOW() + INTERVAL '30 days')",
            new
            {
                Sid = sid,
                UserId = userId,
                Role = role,
                Hash = hash,
                DeviceId = deviceId,
                Platform = platform,
                OsVersion = osVersion,
                BrowserName = browserName,
                AppVersion = appVersion,
                DeviceModel = deviceModel,
                Ip = ip,
                Ua = ua,
                RefreshCount = refreshCount,
                Ttl = accessTtlMinutes,
            });

        http.Response.Cookies.Append("puruva_refresh", raw, BuildRefreshCookieOptions(http, DateTimeOffset.UtcNow.AddDays(30)));

        var mux = http.RequestServices.GetService<StackExchange.Redis.IConnectionMultiplexer>();
        if (mux is not null && mux.IsConnected)
            await mux.GetDatabase().StringSetAsync($"puruva:sid:{sid}", "1", TimeSpan.FromMinutes(accessTtlMinutes));

        return sid;
    }
}

public record AdminLoginDto(string Username, string Password);
public record ExtendSessionDto(int? ExtendDays, int? AccessTtlMinutes);
public sealed class RefreshTokenRow
{
    public Guid id { get; set; }
    public Guid user_id { get; set; }
    public string role { get; set; } = "";
    public string device_id { get; set; } = "";
    public int refresh_count { get; set; }
    public DateTimeOffset expires_at { get; set; }
    public DateTimeOffset? revoked_at { get; set; }
    public int access_ttl_minutes { get; set; }
}

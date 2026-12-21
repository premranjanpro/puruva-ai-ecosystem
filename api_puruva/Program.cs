using System.Data;
using System.Text;
using Dapper;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using Npgsql;
using PruvaVoice.Api.Services;
using PruvaVoice.Api.Endpoints;
using PruvaVoice.Api.Hubs;

var builder = WebApplication.CreateBuilder(args);
var urls = Environment.GetEnvironmentVariable("ASPNETCORE_URLS") ?? Environment.GetEnvironmentVariable("URLS") ?? "http://0.0.0.0:5063";
builder.WebHost.UseUrls(urls);

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.ResolveConflictingActions(apiDescriptions => apiDescriptions.First());
});
var redisConfig = builder.Configuration["Redis:Configuration"]
    ?? Environment.GetEnvironmentVariable("Redis__Configuration")
    ?? Environment.GetEnvironmentVariable("REDIS_URL");
if (!string.IsNullOrWhiteSpace(redisConfig))
{
    var cleanRedis = redisConfig.Replace("redis://", "", StringComparison.OrdinalIgnoreCase).Split('/')[0];
    var muxOptions = StackExchange.Redis.ConfigurationOptions.Parse(cleanRedis);
    muxOptions.AbortOnConnectFail = false;
    muxOptions.ConnectTimeout = 5000;
    try
    {
        var mux = StackExchange.Redis.ConnectionMultiplexer.Connect(muxOptions);
        builder.Services.AddSingleton<StackExchange.Redis.IConnectionMultiplexer>(mux);
        builder.Services.AddSignalR().AddStackExchangeRedis(cleanRedis, opts =>
        {
            opts.Configuration.ChannelPrefix = StackExchange.Redis.RedisChannel.Literal("puruva_signalr");
            opts.Configuration.AbortOnConnectFail = false;
        });
        Console.WriteLine($"[Redis] Connected IConnectionMultiplexer & SignalR backplane to {cleanRedis}");
    }
    catch (Exception ex)
    {
        Console.Error.WriteLine($"[Redis WARNING] Failed to connect to {cleanRedis}: {ex.Message}. Falling back to in-memory SignalR.");
        builder.Services.AddSignalR();
    }
}
else
{
    Console.Error.WriteLine("[Redis WARNING] Redis:Configuration not set. Session revocation & SignalR backplane disabled.");
    builder.Services.AddSignalR();
}
builder.Services.AddMemoryCache();
builder.Services.AddScoped<CallNotifier>();
var allowedOrigins = (builder.Configuration["Cors:AllowedOrigins"]
    ?? Environment.GetEnvironmentVariable("Cors__AllowedOrigins")
    ?? "http://localhost:3000,http://127.0.0.1:3000,http://localhost:5173,http://localhost:8085,http://127.0.0.1:8085")
    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
builder.Services.AddCors(o => o.AddDefaultPolicy(p => p
    .SetIsOriginAllowed(origin =>
        allowedOrigins.Contains(origin, StringComparer.OrdinalIgnoreCase)
        || origin.StartsWith("http://localhost:", StringComparison.OrdinalIgnoreCase)
        || origin.StartsWith("http://127.0.0.1:", StringComparison.OrdinalIgnoreCase))
    .AllowAnyHeader()
    .AllowAnyMethod()
    .AllowCredentials()));
builder.Services.AddScoped<IDbConnection>(_ => new NpgsqlConnection(builder.Configuration.GetConnectionString("Default")));
builder.Services.AddSingleton<JwtService>();
builder.Services.AddSingleton<OtpService>();
builder.Services.AddSingleton<LiveKitTokenService>();
builder.Services.AddSingleton<FcmService>();
builder.Services.AddSingleton<PaymentService>();
builder.Services.AddHostedService<PresenceSchedulerWorker>();

builder.Services.AddHttpClient();
builder.Services.AddSingleton<CredentialEncryptionService>();
builder.Services.AddSingleton<PruvaVoice.Api.Telephony.MediaStream.TelephonyMediaStreamHandler>();
builder.Services.AddScoped<PruvaVoice.Api.Telephony.Adapters.LiveKitTelephonyAdapter>();
builder.Services.AddScoped<PruvaVoice.Api.Telephony.Adapters.TwilioTelephonyAdapter>();
builder.Services.AddScoped<PruvaVoice.Api.Telephony.Adapters.ExotelTelephonyAdapter>();
builder.Services.AddScoped<PruvaVoice.Api.Telephony.Adapters.SipTrunkTelephonyAdapter>();
builder.Services.AddSingleton<PruvaVoice.Api.Telephony.TelephonyProviderFactory>();
builder.Services.AddSingleton<IAudioStorageService, LocalStorageAudioService>();
builder.Services.AddScoped<ICallAnalyticsService, CallAnalyticsService>();
builder.Services.AddSingleton<WebhookDispatcherService>();
builder.Services.AddSingleton<IWebhookDispatcherService>(sp => sp.GetRequiredService<WebhookDispatcherService>());
builder.Services.AddHostedService(sp => sp.GetRequiredService<WebhookDispatcherService>());
builder.Services.AddHostedService<CallOrchestratorService>();
builder.Services.AddHostedService<RetentionPurgeService>();

var secret = builder.Configuration["Jwt:Secret"]!;
if (!builder.Environment.IsDevelopment() && secret == "change_this_very_long_secret_32_chars_minimum")
{
    Console.Error.WriteLine("[SECURITY WARNING] Default Jwt:Secret is in use in Production! Set JWT_SECRET in .env.");
}
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer(o =>
{
    o.TokenValidationParameters = new TokenValidationParameters {
        ValidateIssuer = false,
        ValidateAudience = false,
        ValidateIssuerSigningKey = true,
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secret)),
        ValidateLifetime = true
    };
    o.Events = new JwtBearerEvents
    {
        OnTokenValidated = async ctx =>
        {
            var sid = ctx.Principal?.FindFirst("sid")?.Value;
            if (!string.IsNullOrEmpty(sid))
            {
                var mux = ctx.HttpContext.RequestServices.GetService<StackExchange.Redis.IConnectionMultiplexer>();
                if (mux is not null && mux.IsConnected)
                {
                    var dbRedis = mux.GetDatabase();
                    var exists = await dbRedis.KeyExistsAsync($"puruva:sid:{sid}");
                    if (!exists)
                    {
                        ctx.Fail("Session revoked or expired");
                        return;
                    }
                    _ = dbRedis.StringSetAsync($"puruva:lastseen:{sid}", DateTimeOffset.UtcNow.ToString("O"), TimeSpan.FromDays(1));
                }
            }
        },
        OnMessageReceived = context =>
        {
            var accessToken = context.Request.Query["access_token"];
            var path = context.HttpContext.Request.Path;
            if (!string.IsNullOrEmpty(accessToken) && path.StartsWithSegments("/hubs"))
            {
                context.Token = accessToken;
            }
            return Task.CompletedTask;
        }
    };
});
builder.Services.AddAuthorization(o =>
{
    o.AddPolicy("AdminOnly", p => p.RequireRole("admin"));
});

var app = builder.Build();
app.UseExceptionHandler(errApp =>
{
    errApp.Run(async context =>
    {
        var feature = context.Features.Get<Microsoft.AspNetCore.Diagnostics.IExceptionHandlerFeature>();
        var logger = context.RequestServices.GetRequiredService<ILoggerFactory>().CreateLogger("GlobalException");
        if (feature?.Error != null)
        {
            logger.LogError(feature.Error, "Unhandled exception for {Method} {Path}", context.Request.Method, context.Request.Path);
            try
            {
                using var errScope = app.Services.CreateScope();
                var errDb = errScope.ServiceProvider.GetRequiredService<IDbConnection>();
                await Dapper.SqlMapper.ExecuteAsync(
                    errDb,
                    @"INSERT INTO system_error_logs (service, level, message, stack_trace, metadata_json)
                      VALUES ('api_puruva', 'ERROR', @Msg, @Stack, @Meta::jsonb)",
                    new
                    {
                        Msg = $"{context.Request.Method} {context.Request.Path}: {feature.Error.Message}",
                        Stack = feature.Error.ToString(),
                        Meta = System.Text.Json.JsonSerializer.Serialize(new { traceId = context.TraceIdentifier, path = context.Request.Path.ToString() })
                    });
            }
            catch { }
        }
        context.Response.StatusCode = 500;
        context.Response.ContentType = "application/problem+json";
        await context.Response.WriteAsJsonAsync(new
        {
            type = "https://tools.ietf.org/html/rfc7231#section-6.6.1",
            title = "An unexpected error occurred.",
            status = 500,
            traceId = context.TraceIdentifier
        });
    });
});
app.UseCors();
app.UseStaticFiles();
var enableSwagger = !string.Equals(
    Environment.GetEnvironmentVariable("ENABLE_SWAGGER"),
    "false",
    StringComparison.OrdinalIgnoreCase);
if (app.Environment.IsDevelopment() || enableSwagger)
{
    app.UseSwagger();
    app.UseSwaggerUI();
}
app.UseAuthentication();
app.UseAuthorization();

using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<IDbConnection>();
    await PruvaVoice.Api.Endpoints.KidsRagEndpoints.EnsureVectorSchemaAsync(db);
    await PruvaVoice.Api.Endpoints.Kids.KidsContextEndpoints.EnsureContextTablesAsync(db);
    await PruvaVoice.Api.Endpoints.ObservabilityAndEvaluationEndpoints.EnsureKidsExtensionsSchemaAsync(db);
    db.Execute(@"
        CREATE TABLE IF NOT EXISTS app_user (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            phone VARCHAR(30) UNIQUE,
            username VARCHAR(100),
            role VARCHAR(30) DEFAULT 'user',
            gender VARCHAR(20),
            language VARCHAR(30) DEFAULT 'hinglish',
            is_18_plus BOOLEAN DEFAULT TRUE,
            is_blocked BOOLEAN DEFAULT FALSE,
            assigned_persona_id VARCHAR(100),
            age INT,
            city VARCHAR(100),
            languages VARCHAR(255),
            created_at TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS user_presence (
            user_id UUID PRIMARY KEY,
            status VARCHAR(30) DEFAULT 'offline',
            schedule_online_at TIMESTAMPTZ,
            schedule_offline_at TIMESTAMPTZ,
            updated_at TIMESTAMPTZ DEFAULT NOW()
        );
        ALTER TABLE user_presence ADD COLUMN IF NOT EXISTS schedule_online_at TIMESTAMPTZ;
        ALTER TABLE user_presence ADD COLUMN IF NOT EXISTS schedule_offline_at TIMESTAMPTZ;
        CREATE TABLE IF NOT EXISTS call_session (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            caller_user_id UUID,
            host_user_id UUID,
            room_name VARCHAR(200),
            status VARCHAR(40) DEFAULT 'ringing',
            call_type VARCHAR(40) DEFAULT 'audio',
            is_outbound_ai BOOLEAN DEFAULT FALSE,
            telephony_provider VARCHAR(50) DEFAULT 'livekit',
            end_reason TEXT,
            started_at TIMESTAMPTZ DEFAULT NOW(),
            ended_at TIMESTAMPTZ
        );
        CREATE TABLE IF NOT EXISTS ai_call_message (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            call_session_id UUID NULL,
            user_id UUID NOT NULL,
            persona_id VARCHAR(100) NOT NULL,
            role VARCHAR(20) NOT NULL,
            content TEXT NOT NULL,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        );
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS input_tokens INT DEFAULT 0;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS output_tokens INT DEFAULT 0;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS temperature DOUBLE PRECISION DEFAULT 0.4;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS accuracy INT DEFAULT 95;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_name VARCHAR(128);
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS request_payload TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS response_payload TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS agent_task VARCHAR(128);
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_args TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_result TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tool_reason TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS rag_used BOOLEAN DEFAULT FALSE;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS embedding_info TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS cache_hit BOOLEAN DEFAULT FALSE;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tools_offered TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS tools_called TEXT;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS memory_hits INT DEFAULT 0;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS ctx_tokens INT DEFAULT 0;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS source VARCHAR(20) NOT NULL DEFAULT 'voice';
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS msg_type VARCHAR(40) NOT NULL DEFAULT 'text';
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS payload_json JSONB NULL;
        ALTER TABLE ai_call_message ADD COLUMN IF NOT EXISTS stars_delta INT NOT NULL DEFAULT 0;
        CREATE INDEX IF NOT EXISTS idx_ai_call_msg_user ON ai_call_message(user_id, persona_id, created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_ai_call_msg_user_created ON ai_call_message(user_id, created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_ai_call_msg_session ON ai_call_message(call_session_id, created_at);
        CREATE TABLE IF NOT EXISTS app_setting (
            key VARCHAR(120) PRIMARY KEY,
            value TEXT,
            updated_at TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS wallet_account (
            user_id UUID PRIMARY KEY,
            balance NUMERIC(12,2) DEFAULT 0,
            currency VARCHAR(10) DEFAULT 'INR',
            updated_at TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS wallet_transaction (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL,
            amount NUMERIC(12,2) NOT NULL,
            type VARCHAR(40),
            description TEXT,
            created_at TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS telephony_provider_credential (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            tenant_id UUID,
            provider_type VARCHAR(50) NOT NULL,
            name VARCHAR(120),
            display_name VARCHAR(120),
            encrypted_credentials TEXT,
            encrypted_config TEXT,
            masked_config JSONB,
            status VARCHAR(40),
            priority INT DEFAULT 1,
            is_active BOOLEAN DEFAULT TRUE,
            is_default BOOLEAN DEFAULT FALSE,
            created_at TIMESTAMPTZ DEFAULT NOW(),
            updated_at TIMESTAMPTZ DEFAULT NOW()
        );
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS tenant_id UUID;
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS name VARCHAR(120);
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS encrypted_credentials TEXT;
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS masked_config JSONB;
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS status VARCHAR(40);
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS priority INT DEFAULT 1;
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS is_default BOOLEAN DEFAULT FALSE;
        ALTER TABLE telephony_provider_credential ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();
        ALTER TABLE app_user ADD COLUMN IF NOT EXISTS age INT;
        ALTER TABLE app_user ADD COLUMN IF NOT EXISTS city VARCHAR(100);
        ALTER TABLE app_user ADD COLUMN IF NOT EXISTS languages VARCHAR(255);
        UPDATE user_presence SET status = 'offline' WHERE status = 'online';
        UPDATE call_session SET call_type = 'ai' WHERE COALESCE(call_type, '') != 'ai' AND (caller_user_id = host_user_id OR room_name LIKE 'ai_%' OR room_name LIKE 'task_%' OR is_outbound_ai = TRUE);
    ");

    // Ensure default LiveKit telephony provider credential is seeded if none exists
    var hasCred = db.ExecuteScalar<int>("SELECT COUNT(*) FROM telephony_provider_credential WHERE provider_type='livekit'");
    if (hasCred == 0)
    {
        var crypto = scope.ServiceProvider.GetRequiredService<CredentialEncryptionService>();
        var lkPlain = "{\"url\":\"ws://localhost:7880\",\"apiKey\":\"devkey\",\"apiSecret\":\"devsecretkeyshouldbe48characterslongforsecurity!\"}";
        var enc = crypto.Encrypt(lkPlain);
        var masked = crypto.MaskConfig("livekit", lkPlain).ToJsonString();

        db.Execute(@"
            INSERT INTO telephony_provider_credential (
                tenant_id, provider_type, name, encrypted_credentials, masked_config, status, priority, is_active, is_default, created_at, updated_at
            ) VALUES (
                '00000000-0000-0000-0000-000000000001', 'livekit', 'Primary LiveKit WebRTC', @enc, @masked::jsonb, 'connected', 1, true, true, now(), now()
            )", new { enc, masked });
    }
}

app.UseWebSockets();
app.Use(async (context, next) =>
{
    var appType = (context.Request.Headers["X-App-Type"].FirstOrDefault() ?? "").Trim().ToLowerInvariant();
    if (appType is "puruva_kids" or "kids")
    {
        var path = context.Request.Path.Value?.ToLowerInvariant() ?? "";
        if (path.StartsWith("/api/wallet") || path.StartsWith("/api/hosts") || path.StartsWith("/api/payments") || path.StartsWith("/api/upi"))
        {
            context.Response.StatusCode = 403;
            await context.Response.WriteAsJsonAsync(new { error = "Adult wallet, host, and payment endpoints are blocked for puruva_kids." });
            return;
        }
    }
    await next();
});
app.MapGet("/", () => Results.Ok(new { app = "Hello24", status = "running" }));
app.MapGet("/health", () => Results.Ok(new { status = "ok" }));
app.MapHub<CallHub>("/hubs/calls");

// Telephony bidirectional media stream WebSocket endpoint (Twilio Media Streams / Exotel Audio Streams)
app.Map("/api/telephony/media-stream/{callSessionId}", async (HttpContext context, string callSessionId, PruvaVoice.Api.Telephony.MediaStream.TelephonyMediaStreamHandler handler) =>
{
    await handler.HandleWebSocketAsync(context, callSessionId);
});

app.MapAuthEndpoints();
app.MapUserEndpoints();
app.MapHostEndpoints();
app.MapCallEndpoints();
app.MapAiCallEndpoints();
PruvaVoice.Api.Endpoints.AiCalls.AiMemoryAndReportsEndpoints.MapAiMemoryAndReportsEndpoints(app);
PruvaVoice.Api.Endpoints.AiCalls.AiPersonasAndCampaignsEndpoints.MapAiPersonasAndCampaignsEndpoints(app);
app.MapBillingEndpoints();
app.MapSystemHealthEndpoints();
app.MapKidsGreetingEndpoints();
app.MapLearningCatalogEndpoints();
app.MapKidsSocialEndpoints();
PruvaVoice.Api.Endpoints.Kids.KidsSessionsEndpoints.MapKidsSessionsEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsContextEndpoints.MapKidsContextEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsContentEndpoints.MapKidsContentEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsTaxonomyEndpoints.MapKidsTaxonomyEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsStudyEndpoints.MapKidsStudyEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsDrawingEndpoints.MapKidsDrawingEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsProvidersEndpoints.MapKidsProvidersEndpoints(app);
app.MapKidsRagEndpoints();
PruvaVoice.Api.Endpoints.Kids.KidsStudyCacheEndpoints.MapKidsStudyCacheEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsStudyUsageEndpoints.MapKidsStudyUsageEndpoints(app);
PruvaVoice.Api.Endpoints.Kids.KidsChatAndMysteryEndpoints.MapKidsChatAndMysteryEndpoints(app);
PruvaVoice.Api.Endpoints.ObservabilityAndEvaluationEndpoints.MapObservabilityAndEvaluationEndpoints(app);
PruvaVoice.Api.Endpoints.VoiceSettingsEndpoints.MapVoiceSettingsEndpoints(app);
app.MapWalletEndpoints();
app.MapAdminEndpoints();
app.MapAdminSettingsEndpoints();
app.MapDashboardCampaignEndpoints();
app.MapAiPersonaTaskEndpoints();
app.MapPaymentEndpoints();
app.MapUpiRechargeEndpoints();
app.MapTelephonyCredentialEndpoints();
app.MapTelephonyWebhookEndpoints();
app.MapTaskCampaignEndpoints();
app.MapWebhookManagementEndpoints();
app.MapCallAnalyticsEndpoints();

app.Run();

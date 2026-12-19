using System.Data;
using Dapper;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace PruvaVoice.Api.Endpoints;

public static class VoiceSettingsEndpoints
{
    public sealed record UpdateVoiceSettingsRequest(
        bool TurnDetectorEnabled,
        decimal TtsSpeed,
        decimal MinEndpointingDelay,
        decimal VadThreshold,
        decimal MinInterruptionDuration,
        bool AllowInterruptions,
        string? ResponseLength,
        decimal MinSpeechDuration,
        bool? LlmCacheEnabled = true,
        decimal? RagMinScore = 0.25m
    );

    public static void MapVoiceSettingsEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/admin/voice-settings").WithTags("VoiceSettings");

        group.MapGet("/", async (IDbConnection db) =>
        {
            var row = await db.QuerySingleOrDefaultAsync(
                @"SELECT
                    turn_detector_enabled AS ""turnDetectorEnabled"",
                    tts_speed AS ""ttsSpeed"",
                    min_endpointing_delay AS ""minEndpointingDelay"",
                    vad_threshold AS ""vadThreshold"",
                    min_interruption_duration AS ""minInterruptionDuration"",
                    allow_interruptions AS ""allowInterruptions"",
                    response_length AS ""responseLength"",
                    min_speech_duration AS ""minSpeechDuration"",
                    updated_at AS ""updatedAt""
                  FROM ai_voice_settings
                  WHERE id = 1");

            if (row is null)
            {
                return Results.Ok(new
                {
                    turnDetectorEnabled = true,
                    ttsSpeed = 1.00m,
                    minEndpointingDelay = 0.80m,
                    vadThreshold = 0.28m,
                    minInterruptionDuration = 0.25m,
                    allowInterruptions = true,
                    responseLength = "short",
                    minSpeechDuration = 0.10m,
                    llmCacheEnabled = true,
                    ragMinScore = 0.25m
                });
            }

            return Results.Ok(row);
        });

        group.MapPut("/", async ([FromBody] UpdateVoiceSettingsRequest req, IDbConnection db) =>
        {
            var ttsSpeed = Math.Clamp(req.TtsSpeed, 0.70m, 1.40m);
            var endpointDelay = Math.Clamp(req.MinEndpointingDelay, 0.30m, 2.50m);
            var vadThreshold = Math.Clamp(req.VadThreshold, 0.15m, 0.60m);
            var interruptDur = Math.Clamp(req.MinInterruptionDuration, 0.10m, 1.00m);
            var minSpeechDur = Math.Clamp(req.MinSpeechDuration <= 0 ? 0.10m : req.MinSpeechDuration, 0.05m, 0.40m);
            var respLen = (req.ResponseLength ?? "short").Trim().ToLowerInvariant();
            if (respLen is not ("short" or "medium" or "storyteller")) respLen = "short";

            await db.ExecuteAsync(
                @"INSERT INTO ai_voice_settings
                  (id, turn_detector_enabled, tts_speed, min_endpointing_delay, vad_threshold, min_interruption_duration, allow_interruptions, response_length, min_speech_duration, updated_at)
                  VALUES (1, @TurnDetectorEnabled, @TtsSpeed, @MinEndpointingDelay, @VadThreshold, @MinInterruptionDuration, @AllowInterruptions, @ResponseLength, @MinSpeechDuration, NOW())
                  ON CONFLICT (id) DO UPDATE SET
                      turn_detector_enabled = EXCLUDED.turn_detector_enabled,
                      tts_speed = EXCLUDED.tts_speed,
                      min_endpointing_delay = EXCLUDED.min_endpointing_delay,
                      vad_threshold = EXCLUDED.vad_threshold,
                      min_interruption_duration = EXCLUDED.min_interruption_duration,
                      allow_interruptions = EXCLUDED.allow_interruptions,
                      response_length = EXCLUDED.response_length,
                      min_speech_duration = EXCLUDED.min_speech_duration,
                      updated_at = NOW()",
                new
                {
                    req.TurnDetectorEnabled,
                    TtsSpeed = ttsSpeed,
                    MinEndpointingDelay = endpointDelay,
                    VadThreshold = vadThreshold,
                    MinInterruptionDuration = interruptDur,
                    req.AllowInterruptions,
                    ResponseLength = respLen,
                    MinSpeechDuration = minSpeechDur
                });

            return Results.Ok(new { ok = true });
        }).RequireAuthorization("AdminOnly");
    }
}

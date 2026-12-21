import React, { useEffect, useState } from 'react';

const PRESETS = [
  {
    label: '🧸 Toddler (Ages 3–5)',
    values: { turnDetectorEnabled: true, ttsSpeed: 0.85, minEndpointingDelay: 1.40, vadThreshold: 0.25, minInterruptionDuration: 0.30, allowInterruptions: true, responseLength: 'short', minSpeechDuration: 0.12 },
  },
  {
    label: '🎒 Standard Kids (Ages 6–9)',
    values: { turnDetectorEnabled: true, ttsSpeed: 1.00, minEndpointingDelay: 0.80, vadThreshold: 0.28, minInterruptionDuration: 0.25, allowInterruptions: true, responseLength: 'short', minSpeechDuration: 0.10 },
  },
  {
    label: '⚡ Fast Quiz Mode',
    values: { turnDetectorEnabled: false, ttsSpeed: 1.15, minEndpointingDelay: 0.45, vadThreshold: 0.32, minInterruptionDuration: 0.20, allowInterruptions: true, responseLength: 'short', minSpeechDuration: 0.08 },
  },
];

export default function VoiceTurnSettingsPanel() {
  const [cfg, setCfg] = useState({
    turnDetectorEnabled: true,
    ttsSpeed: 1.0,
    minEndpointingDelay: 0.8,
    vadThreshold: 0.28,
    minInterruptionDuration: 0.25,
    allowInterruptions: true,
    responseLength: 'short',
    minSpeechDuration: 0.10,
    llmCacheEnabled: true,
    ragMinScore: 0.25,
    llmRateLimitPerMin: 20,
  });
  const [saving, setSaving] = useState(false);
  const [savedMsg, setSavedMsg] = useState('');
  const [errorMsg, setErrorMsg] = useState('');

  useEffect(() => {
    fetch('/api/admin/voice-settings')
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        if (d) setCfg((prev) => ({ ...prev, ...d }));
      })
      .catch(() => {});
  }, []);

  const handleSave = async (restartNote = false) => {
    setSaving(true);
    setSavedMsg('');
    setErrorMsg('');
    try {
      const token = localStorage.getItem('admin_token') || '';
      const headers = { 'Content-Type': 'application/json' };
      if (token) headers.Authorization = `Bearer ${token}`;
      const res = await fetch('/api/admin/voice-settings', {
        method: 'PUT',
        headers,
        body: JSON.stringify(cfg),
      });
      if (res.ok) {
        setSavedMsg(
          restartNote
            ? 'Saved! New settings apply live (LLM cache/RAG/rate limit within ~15s, voice turn settings on next call).'
            : 'Voice settings saved!'
        );
      } else {
        const errText = await res.text().catch(() => '');
        setErrorMsg(`Save failed (HTTP ${res.status})${errText ? `: ${errText.slice(0, 120)}` : ' — please sign in as Admin again.'}`);
      }
    } catch (e) {
      setErrorMsg(`Network error while saving settings: ${e?.message || 'unknown error'}`);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div>
      <h3>AI Voice &amp; Semantic Turn Detection</h3>
      <p style={{ fontSize: 13, color: '#64748b', marginBottom: 14 }}>
        Configure LiveKit Semantic Turn Detection, speaking speed, listening wait time, response length, and noise filtering.
      </p>

      <div style={{ marginBottom: 16 }}>
        <div style={{ fontSize: 12, fontWeight: 700, color: '#475569', marginBottom: 6 }}>1-Click Age &amp; Mode Presets</div>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
          {PRESETS.map((p) => (
            <button
              key={p.label}
              type="button"
              onClick={() => setCfg((prev) => ({ ...prev, ...p.values }))}
              style={{ padding: '6px 12px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#f8fafc', fontWeight: 600, fontSize: 12.5, cursor: 'pointer' }}
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <label style={{ display: 'flex', alignItems: 'center', gap: 10, fontWeight: 700, cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={Boolean(cfg.turnDetectorEnabled)}
              onChange={(e) => setCfg({ ...cfg, turnDetectorEnabled: e.target.checked })}
            />
            Semantic Turn Detection (LiveKit Turn Detector)
          </label>
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            When ON, the AI uses context to detect if a child is still thinking mid-sentence instead of cutting them off. Turn OFF for fastest raw silence-based replies.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <label style={{ display: 'flex', alignItems: 'center', gap: 10, fontWeight: 700, cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={cfg.llmCacheEnabled !== false}
              onChange={(e) => setCfg({ ...cfg, llmCacheEnabled: e.target.checked })}
            />
            AI / LLM Response Caching (Study &amp; Q&amp;A Cache)
          </label>
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            <strong>Fayda (Pros):</strong> Repeated questions par instant reply (&lt;50ms) aur 0 LLM token cost.{' '}
            <strong>Nuksan (Cons):</strong> Same question par har baar wahi cached jawab aayega, naya fresh teacher phrasing nahi milega.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>768-d RAG Strictness (Min Similarity Score)</span>
            <span>{Number(cfg.ragMinScore ?? 0.25).toFixed(2)}</span>
          </div>
          <input
            type="range"
            min="0.15"
            max="0.60"
            step="0.05"
            value={cfg.ragMinScore ?? 0.25}
            onChange={(e) => setCfg({ ...cfg, ragMinScore: parseFloat(e.target.value) })}
            style={{ width: '100%', marginTop: 6 }}
          />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Higher (0.40–0.60) keeps answers strictly grounded in your curriculum DB; lower (0.15–0.25) allows broader general LLM answers.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>LLM Rate Limit (Per User / Minute)</span>
            <span>{Number(cfg.llmRateLimitPerMin ?? 20)} req/min</span>
          </div>
          <input
            type="range"
            min="5"
            max="120"
            step="5"
            value={cfg.llmRateLimitPerMin ?? 20}
            onChange={(e) => setCfg({ ...cfg, llmRateLimitPerMin: parseInt(e.target.value, 10) })}
            style={{ width: '100%', marginTop: 6 }}
          />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Protects LLM quota per kid. When reached, Puruva gives a warm, varied break message instead of crashing.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>AI Speaking Speed</span>
            <span>{Number(cfg.ttsSpeed).toFixed(2)}x</span>
          </div>
          <input type="range" min="0.70" max="1.40" step="0.05" value={cfg.ttsSpeed} onChange={(e) => setCfg({ ...cfg, ttsSpeed: parseFloat(e.target.value) })} style={{ width: '100%', marginTop: 6 }} />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Lower (0.70x–0.90x) makes the AI speak slower and clearer for younger kids; higher (1.10x–1.40x) makes replies faster and snappier.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>Listening / Silence Wait (Endpointing Delay)</span>
            <span>{Number(cfg.minEndpointingDelay).toFixed(2)}s</span>
          </div>
          <input type="range" min="0.30" max="2.50" step="0.05" value={cfg.minEndpointingDelay} onChange={(e) => setCfg({ ...cfg, minEndpointingDelay: parseFloat(e.target.value) })} style={{ width: '100%', marginTop: 6 }} />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Lower (0.30s–0.60s) gives instant replies; higher (1.00s–2.50s) gives kids more time to pause and think without being interrupted.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>VAD Speech Sensitivity</span>
            <span>{Number(cfg.vadThreshold).toFixed(2)}</span>
          </div>
          <input type="range" min="0.15" max="0.60" step="0.02" value={cfg.vadThreshold} onChange={(e) => setCfg({ ...cfg, vadThreshold: parseFloat(e.target.value) })} style={{ width: '100%', marginTop: 6 }} />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Lower values pick up soft voices easily (may trigger on background noise); higher values ignore background noise but require clearer speech.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>Background Noise Filter (Min Speech Duration)</span>
            <span>{Number(cfg.minSpeechDuration || 0.10).toFixed(2)}s</span>
          </div>
          <input type="range" min="0.05" max="0.40" step="0.01" value={cfg.minSpeechDuration || 0.10} onChange={(e) => setCfg({ ...cfg, minSpeechDuration: parseFloat(e.target.value) })} style={{ width: '100%', marginTop: 6 }} />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Minimum sound duration required before the AI starts listening. Higher values (0.15s–0.40s) block short claps, TV, or fan clicks.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
            <span>Barge-in / Interruption Delay</span>
            <span>{Number(cfg.minInterruptionDuration).toFixed(2)}s</span>
          </div>
          <input type="range" min="0.10" max="1.00" step="0.05" value={cfg.minInterruptionDuration} onChange={(e) => setCfg({ ...cfg, minInterruptionDuration: parseFloat(e.target.value) })} style={{ width: '100%', marginTop: 6 }} />
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Minimum speech duration required to interrupt the AI while it is speaking. Higher values prevent accidental coughs or background noise from stopping the AI.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <div style={{ fontWeight: 700, marginBottom: 6 }}>AI Response Length</div>
          <select
            value={cfg.responseLength || 'short'}
            onChange={(e) => setCfg({ ...cfg, responseLength: e.target.value })}
            style={{ width: '100%', padding: '8px 10px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff' }}
          >
            <option value="short">Short (1–2 crisp sentences)</option>
            <option value="medium">Medium (3–4 sentences)</option>
            <option value="storyteller">Storyteller (detailed &amp; expressive)</option>
          </select>
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            Controls how long the AI speaks per turn. Short keeps kids engaged with quick back-and-forth turns.
          </div>
        </div>

        <div style={{ padding: 12, border: '1px solid #e2e8f0', borderRadius: 10 }}>
          <label style={{ display: 'flex', alignItems: 'center', gap: 10, fontWeight: 700, cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={Boolean(cfg.allowInterruptions)}
              onChange={(e) => setCfg({ ...cfg, allowInterruptions: e.target.checked })}
            />
            Allow Kids to Interrupt AI (Barge-in)
          </label>
          <div style={{ fontSize: 12, color: '#64748b', marginTop: 4 }}>
            When ON, kids can speak anytime to stop the AI mid-sentence. When OFF, the AI finishes speaking before listening.
          </div>
        </div>
      </div>

      <div style={{ marginTop: 16, display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
        <button
          type="button"
          onClick={() => handleSave(false)}
          disabled={saving}
          style={{ padding: '10px 18px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, cursor: 'pointer' }}
        >
          {saving ? 'Saving...' : 'Save Voice Settings'}
        </button>
        <button
          type="button"
          onClick={() => handleSave(true)}
          disabled={saving}
          style={{ padding: '10px 18px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#f8fafc', color: '#0f172a', fontWeight: 700, cursor: 'pointer' }}
        >
          Save &amp; Apply to Next Call
        </button>
        {savedMsg && <span style={{ fontSize: 13, color: '#16a34a', fontWeight: 600 }}>{savedMsg}</span>}
        {errorMsg && <span style={{ fontSize: 13, color: '#dc2626', fontWeight: 600 }}>{errorMsg}</span>}
      </div>
    </div>
  );
}

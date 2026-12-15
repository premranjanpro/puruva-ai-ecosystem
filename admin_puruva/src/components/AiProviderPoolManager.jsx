import React, { useState, useEffect } from 'react';
import { Plus, Trash2, Save, RefreshCw, Star, CheckCircle2 } from 'lucide-react';
import KidsModal from './KidsModal';

const inputStyle = {
  padding: '8px 10px',
  borderRadius: '8px',
  border: '1px solid #cbd5e1',
  background: '#ffffff',
  color: '#0f172a',
  fontSize: '12.5px',
  boxSizing: 'border-box',
};

const PROVIDER_PRESETS = {
  llm: ['groq', 'gemini', 'openai'],
  tts: ['edge', 'sarvam', 'cartesia', 'elevenlabs', 'kokoro'],
  stt: ['groq', 'deepgram', 'sarvam'],
  embedding: ['gemini'],
};

export default function AiProviderPoolManager() {
  const [svcTab, setSvcTab] = useState('llm');
  const [providers, setProviders] = useState([]);
  const [sessionLogs, setSessionLogs] = useState([]);
  const [editing, setEditing] = useState(null);
  const [saving, setSaving] = useState(false);

  const loadAll = async () => {
    const [pRes, lRes] = await Promise.all([
      fetch('/api/admin/ai-providers'),
      fetch('/api/admin/ai-sessions/models?limit=40'),
    ]);
    if (pRes.ok) {
      const d = await pRes.json();
      setProviders(d.providers || []);
    }
    if (lRes.ok) {
      const d = await lRes.json();
      setSessionLogs(d.logs || []);
    }
  };

  useEffect(() => { loadAll(); }, []);

  const filtered = providers.filter((p) => p.service_type === svcTab);

  const startNew = () => {
    setEditing({
      id: '',
      service_type: svcTab,
      provider: PROVIDER_PRESETS[svcTab][0],
      model_name: svcTab === 'llm' ? 'qwen/qwen3.8-27b' : (svcTab === 'tts' ? 'bulbul:v2' : (svcTab === 'embedding' ? 'gemini-embedding-001' : 'nova-3')),
      api_key: '',
      label: '',
      routing_mode: 'priority',
      is_default: filtered.length === 0,
      sort_order: filtered.length + 1,
      is_active: true,
    });
  };

  const handleSave = async (e) => {
    e.preventDefault();
    if (!editing) return;
    setSaving(true);
    try {
      await fetch('/api/admin/ai-providers', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          id: editing.id || null,
          serviceType: editing.service_type,
          provider: editing.provider,
          modelName: editing.model_name,
          apiKey: editing.api_key || '',
          label: editing.label || `${editing.provider} ${editing.model_name}`,
          routingMode: editing.routing_mode || 'priority',
          isDefault: Boolean(editing.is_default),
          sortOrder: Number(editing.sort_order) || 10,
          isActive: Boolean(editing.is_active),
        }),
      });
      setEditing(null);
      await loadAll();
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (id) => {
    await fetch(`/api/admin/ai-providers/${encodeURIComponent(id)}`, { method: 'DELETE' });
    await loadAll();
  };

  return (
    <div style={{ display: 'grid', gap: '16px' }}>
      <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '18px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px', marginBottom: '14px' }}>
          <div>
            <h3 style={{ margin: 0, fontSize: '16px', color: '#0f172a' }}>⚙️ AI Models, Multiple Keys & TTS/STT Streaming Pool</h3>
            <div style={{ fontSize: '12px', color: '#64748b' }}>Add multiple keys per model • Default + Sort Order Failover OR Random Load-Balancing per user session</div>
          </div>
          <div style={{ display: 'flex', gap: '8px' }}>
            <button onClick={loadAll} style={{ ...inputStyle, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '4px' }}>
              <RefreshCw size={13} /> Refresh
            </button>
            <button onClick={startNew} className="btn-primary" style={{ padding: '8px 14px', borderRadius: '8px', display: 'flex', alignItems: 'center', gap: '5px', fontSize: '12.5px' }}>
              <Plus size={14} /> Add {svcTab.toUpperCase()} Key / Model
            </button>
          </div>
        </div>

        <div style={{ display: 'flex', gap: '8px', marginBottom: '14px' }}>
          {[
            { id: 'llm', label: '🧠 LLM Models (Groq / Gemini / OpenAI)' },
            { id: 'tts', label: '🔊 TTS Voices & Streaming (Edge / Sarvam / Cartesia)' },
            { id: 'stt', label: '🎙️ STT Engines (Whisper / Deepgram / Sarvam)' },
            { id: 'embedding', label: '📚 RAG Embeddings (Gemini)' },
          ].map((t) => (
            <button
              key={t.id}
              onClick={() => setSvcTab(t.id)}
              style={{
                padding: '7px 14px',
                borderRadius: '8px',
                border: `1px solid ${svcTab === t.id ? '#4f46e5' : '#cbd5e1'}`,
                background: svcTab === t.id ? '#eef2ff' : '#ffffff',
                color: svcTab === t.id ? '#3730a3' : '#475569',
                fontWeight: 700,
                fontSize: '12px',
                cursor: 'pointer',
              }}
            >
              {t.label}
            </button>
          ))}
        </div>

        <div style={{ display: 'grid', gap: '8px' }}>
          {filtered.map((p) => (
            <div key={p.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '12px', borderRadius: '10px', background: p.is_default ? '#f0fdf4' : '#f8fafc', border: `1px solid ${p.is_default ? '#86efac' : '#e2e8f0'}` }}>
              <div>
                <div style={{ fontWeight: 700, fontSize: '13.5px', color: '#0f172a', display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <span>#{p.sort_order}</span>
                  <span>{p.label || p.model_name}</span>
                  {p.is_default && <span style={{ background: '#dcfce7', color: '#15803d', fontSize: '10.5px', padding: '2px 7px', borderRadius: '999px' }}>DEFAULT</span>}
                  <span style={{ background: '#e0e7ff', color: '#3730a3', fontSize: '10.5px', padding: '2px 7px', borderRadius: '999px' }}>{p.routing_mode}</span>
                </div>
                <div style={{ fontSize: '12px', color: '#64748b', marginTop: '3px' }}>
                  Provider: <strong>{p.provider}</strong> • Model: <code>{p.model_name}</code> • Key: {p.has_api_key ? p.api_key_masked : 'Using .env / Free'} • Status: {p.is_active ? 'Active' : 'Disabled'}
                </div>
              </div>
              <div style={{ display: 'flex', gap: '6px' }}>
                <button onClick={() => setEditing({ ...p, api_key: '' })} style={{ ...inputStyle, cursor: 'pointer', fontSize: '12px' }}>Edit</button>
                <button onClick={() => handleDelete(p.id)} style={{ padding: '6px 8px', borderRadius: '6px', background: '#fef2f2', color: '#dc2626', border: '1px solid #fecaca', cursor: 'pointer' }}>
                  <Trash2 size={13} />
                </button>
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* Session Model Attribution Log */}
      <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '18px' }}>
        <h3 style={{ margin: '0 0 10px', fontSize: '15px', color: '#0f172a' }}>📊 Session Model Attribution (Kis Session Mein Kaunsa Model Chala)</h3>
        {sessionLogs.length === 0 ? (
          <div style={{ fontSize: '12.5px', color: '#64748b' }}>No session model logs yet — live calls will appear here automatically with exact LLM, TTS & STT attribution.</div>
        ) : (
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12px' }}>
            <thead>
              <tr style={{ background: '#f1f5f9', textAlign: 'left' }}>
                <th style={{ padding: '8px' }}>Call ID</th>
                <th style={{ padding: '8px' }}>LLM Provider / Model</th>
                <th style={{ padding: '8px' }}>TTS</th>
                <th style={{ padding: '8px' }}>STT</th>
                <th style={{ padding: '8px' }}>Time</th>
              </tr>
            </thead>
            <tbody>
              {sessionLogs.map((l) => (
                <tr key={l.id} style={{ borderBottom: '1px solid #e2e8f0' }}>
                  <td style={{ padding: '8px' }}><code>{l.call_id}</code></td>
                  <td style={{ padding: '8px' }}><strong>{l.llm_provider}</strong> / {l.llm_model}</td>
                  <td style={{ padding: '8px' }}>{l.tts_provider}</td>
                  <td style={{ padding: '8px' }}>{l.stt_provider}</td>
                  <td style={{ padding: '8px', color: '#64748b' }}>{new Date(l.created_at).toLocaleString()}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <KidsModal open={Boolean(editing)} onClose={() => setEditing(null)} title={editing?.id ? 'Edit AI Provider / Key' : 'Add AI Provider / Key'} width="560px">
        {editing && (
          <form onSubmit={handleSave} style={{ display: 'grid', gap: '10px' }}>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px' }}>
              <select value={editing.provider} onChange={(e) => setEditing({ ...editing, provider: e.target.value })} style={inputStyle}>
                {(PROVIDER_PRESETS[editing.service_type] || ['groq']).map((pr) => (
                  <option key={pr} value={pr}>{pr.toUpperCase()}</option>
                ))}
              </select>
              <input required value={editing.model_name} onChange={(e) => setEditing({ ...editing, model_name: e.target.value })} placeholder="Model / Voice (e.g. gemini-2.5-flash)" style={inputStyle} />
            </div>
            <input required value={editing.label} onChange={(e) => setEditing({ ...editing, label: e.target.value })} placeholder="Display Label (e.g. Groq Key #2 Backup)" style={inputStyle} />
            <input value={editing.api_key} onChange={(e) => setEditing({ ...editing, api_key: e.target.value })} placeholder="API Key (leave blank to keep existing or use .env)" style={inputStyle} />
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 90px', gap: '8px' }}>
              <select value={editing.routing_mode} onChange={(e) => setEditing({ ...editing, routing_mode: e.target.value })} style={inputStyle}>
                <option value="priority">Failover by Sort Order (Default First)</option>
                <option value="random">Random / Load-Balance Across Users</option>
              </select>
              <input type="number" min="1" max="99" value={editing.sort_order} onChange={(e) => setEditing({ ...editing, sort_order: e.target.value })} title="Sort Order" style={inputStyle} />
            </div>
            <div style={{ display: 'flex', gap: '16px', fontSize: '12.5px' }}>
              <label><input type="checkbox" checked={Boolean(editing.is_default)} onChange={(e) => setEditing({ ...editing, is_default: e.target.checked })} /> Set as Default</label>
              <label><input type="checkbox" checked={Boolean(editing.is_active)} onChange={(e) => setEditing({ ...editing, is_active: e.target.checked })} /> Active</label>
            </div>
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '8px' }}>
              <button type="button" onClick={() => setEditing(null)} style={{ ...inputStyle, cursor: 'pointer' }}>Cancel</button>
              <button type="submit" disabled={saving} className="btn-primary" style={{ padding: '8px 16px', borderRadius: '8px', display: 'flex', alignItems: 'center', gap: '5px' }}>
                <Save size={13} /> {saving ? 'Saving...' : 'Save Provider'}
              </button>
            </div>
          </form>
        )}
      </KidsModal>
    </div>
  );
}

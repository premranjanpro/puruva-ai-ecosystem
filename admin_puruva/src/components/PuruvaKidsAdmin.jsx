import React, { useState, useEffect } from 'react';
import { Sparkles, Shield, BookOpen, Globe, Star, Search, MessageSquare, RefreshCw, Mic, MessageCircle } from 'lucide-react';

export default function PuruvaKidsAdmin() {
  const [userIdInput, setUserIdInput] = useState('');
  const [progress, setProgress] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  // Session-wise Kids Conversations (Kid Said <-> AI Replied)
  const [sessions, setSessions] = useState([]);
  const [sessionsLoading, setSessionsLoading] = useState(false);
  const [selectedSession, setSelectedSession] = useState(null);
  const [messages, setMessages] = useState([]);
  const [messagesLoading, setMessagesLoading] = useState(false);

  // AI Adventure Creator Studio
  const [advIdInput, setAdvIdInput] = useState('dino_island');
  const [advTitleInput, setAdvTitleInput] = useState('Dinosaur Island');
  const [advAgeBand, setAdvAgeBand] = useState('6-8');
  const [advEnv, setAdvEnv] = useState('tropical_jungle');
  const [createdManifest, setCreatedManifest] = useState(null);
  const [creatingAdv, setCreatingAdv] = useState(false);

  const generateAdventureManifest = async (e) => {
    e.preventDefault();
    setCreatingAdv(true);
    try {
      const res = await fetch('http://localhost:8090/adventure/create', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          adventure_id: advIdInput.trim() || 'custom_adventure',
          title: advTitleInput.trim() || 'Custom Adventure',
          age_group: advAgeBand,
          environment: advEnv,
        }),
      });
      if (res.ok) {
        const data = await res.json();
        setCreatedManifest(data);
      }
    } catch {
      // ignore if AI Brain is offline
    } finally {
      setCreatingAdv(false);
    }
  };

  const loadSessions = async () => {
    setSessionsLoading(true);
    try {
      const res = await fetch('/api/admin/kids/sessions');
      if (res.ok) {
        const data = await res.json();
        const list = data.sessions || [];
        setSessions(list);
        if (list.length > 0 && !selectedSession) {
          selectSession(list[0]);
        }
      }
    } catch {
      // ignore transient network errors
    } finally {
      setSessionsLoading(false);
    }
  };

  const selectSession = async (session) => {
    setSelectedSession(session);
    setMessagesLoading(true);
    try {
      const res = await fetch(`/api/admin/kids/sessions/${encodeURIComponent(session.session_key)}/messages`);
      if (res.ok) {
        const data = await res.json();
        setMessages(data.messages || []);
      } else {
        setMessages([]);
      }
    } catch {
      setMessages([]);
    } finally {
      setMessagesLoading(false);
    }
  };

  useEffect(() => {
    loadSessions();
  }, []);

  const fetchChildProgress = async (e) => {
    e.preventDefault();
    const uid = userIdInput.trim();
    if (!uid) return;
    setLoading(true);
    setError('');
    setProgress(null);
    try {
      const res = await fetch(`/api/kids/progress/${encodeURIComponent(uid)}`);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const data = await res.json();
      setProgress(data.progress || data);
    } catch (err) {
      setError(`Could not load progress: ${err.message}`);
    } finally {
      setLoading(false);
    }
  };

  const worlds = [
    { id: 'zoo_explorer_01', name: 'Puruva Zoo (3D)', scene: 'ZooAdventure.tscn', status: 'Active' },
    { id: 'puruva_school', name: 'Puruva School (3D)', scene: 'SchoolAdventure.tscn', status: 'Active' },
    { id: 'park_adventure', name: '3D Park', scene: 'ParkAdventure.tscn', status: 'Active' },
    { id: 'city_adventure', name: '3D City', scene: 'CityAdventure.tscn', status: 'Active' },
    { id: 'hill_station_adventure', name: '3D Hill Station', scene: 'HillStationAdventure.tscn', status: 'Active' },
    { id: 'jungle_mystery_01', name: 'Jungle Mystery (3D)', scene: 'JungleMystery.tscn', status: 'Active' },
  ];

  return (
    <div style={{ padding: '24px', maxWidth: '1280px', margin: '0 auto', color: '#e2e8f0' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px', flexWrap: 'wrap', gap: '12px' }}>
        <div>
          <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '10px', fontSize: '22px' }}>
            <Sparkles size={22} color="#f59e0b" />
            Puruva Kids Admin Workspace
          </h2>
          <p style={{ margin: '6px 0 0', color: '#94a3b8', fontSize: '13px' }}>
            Session-Wise Kids Conversations • Unified Persona: <code>persona_role_kids_learning</code> • Strict <code>app_type = puruva_kids</code>
          </p>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: 'rgba(16, 185, 129, 0.12)', border: '1px solid rgba(16, 185, 129, 0.35)', padding: '8px 14px', borderRadius: '10px', fontSize: '12px', color: '#34d399' }}>
          <Shield size={15} />
          Adult Personas, Wallet &amp; Host Calling Blocked
        </div>
      </div>

      {/* Session-Wise Kids AI Conversation Viewer (Kid Said <-> AI Replied) */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px', marginBottom: '24px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '14px' }}>
          <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
            <MessageSquare size={18} color="#a78bfa" />
            Session-Wise Kids Conversations (Kid Said ↔ AI Replied)
          </h3>
          <button onClick={loadSessions} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '6px 12px', borderRadius: '8px', fontSize: '12px' }}>
            <RefreshCw size={13} />
            {sessionsLoading ? 'Refreshing...' : 'Refresh Sessions'}
          </button>
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: '320px 1fr', gap: '16px', minHeight: '320px' }}>
          {/* Left: Sessions List */}
          <div style={{ background: '#0f172a', borderRadius: '10px', border: '1px solid #1e293b', overflowY: 'auto', maxHeight: '400px', padding: '8px' }}>
            {sessions.length === 0 && (
              <div style={{ padding: '20px', color: '#64748b', fontSize: '13px', textAlign: 'center' }}>
                No kids AI sessions recorded yet.
              </div>
            )}
            {sessions.map((s) => {
              const active = selectedSession?.session_key === s.session_key;
              return (
                <div
                  key={s.session_key}
                  onClick={() => selectSession(s)}
                  style={{
                    padding: '10px 12px',
                    borderRadius: '8px',
                    marginBottom: '6px',
                    cursor: 'pointer',
                    background: active ? 'rgba(99, 102, 241, 0.22)' : 'transparent',
                    border: active ? '1px solid rgba(99, 102, 241, 0.5)' : '1px solid transparent',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <strong style={{ fontSize: '13px', color: '#f8fafc' }}>{s.child_name || 'Child'}</strong>
                    <span style={{ fontSize: '11px', color: s.session_type === 'voice' ? '#34d399' : '#38bdf8', display: 'flex', alignItems: 'center', gap: '4px' }}>
                      {s.session_type === 'voice' ? <Mic size={11} /> : <MessageCircle size={11} />}
                      {s.session_type}
                    </span>
                  </div>
                  <div style={{ fontSize: '11px', color: '#94a3b8', marginTop: '4px' }}>
                    Messages: {s.message_count} • {s.last_activity ? new Date(s.last_activity).toLocaleString() : ''}
                  </div>
                </div>
              );
            })}
          </div>

          {/* Right: Turn-by-Turn Transcript */}
          <div style={{ background: '#0f172a', borderRadius: '10px', border: '1px solid #1e293b', padding: '14px', overflowY: 'auto', maxHeight: '400px' }}>
            {!selectedSession && (
              <div style={{ color: '#64748b', fontSize: '13px' }}>Select a session on the left to inspect what the child said and how Puruva AI replied.</div>
            )}
            {selectedSession && messagesLoading && (
              <div style={{ color: '#94a3b8', fontSize: '13px' }}>Loading conversation transcript...</div>
            )}
            {selectedSession && !messagesLoading && messages.length === 0 && (
              <div style={{ color: '#64748b', fontSize: '13px' }}>No messages saved for this session yet.</div>
            )}
            {!messagesLoading && messages.map((m, idx) => {
              const isKid = m.role === 'user';
              return (
                <div
                  key={m.id || idx}
                  style={{
                    marginBottom: '10px',
                    padding: '10px 12px',
                    borderRadius: '10px',
                    background: isKid ? 'rgba(56, 189, 248, 0.12)' : 'rgba(167, 139, 250, 0.12)',
                    border: `1px solid ${isKid ? 'rgba(56, 189, 248, 0.3)' : 'rgba(167, 139, 250, 0.3)'}`,
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '11px', marginBottom: '4px', color: isKid ? '#7dd3fc' : '#c4b5fd', fontWeight: 700 }}>
                    <span>{isKid ? '👧 Kid Said' : '🤖 Puruva AI Replied'}</span>
                    <span style={{ color: '#64748b', fontWeight: 400 }}>
                      {m.created_at ? new Date(m.created_at).toLocaleTimeString() : ''}
                    </span>
                  </div>
                  <div style={{ fontSize: '13.5px', color: '#f1f5f9', lineHeight: 1.45 }}>{m.content}</div>
                </div>
              );
            })}
          </div>
        </div>
      </div>

      {/* Godot 3D Worlds */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px', marginBottom: '24px' }}>
        <h3 style={{ margin: '0 0 14px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
          <Globe size={18} color="#38bdf8" />
          Godot 4.3 3D Worlds Registry
        </h3>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))', gap: '12px' }}>
          {worlds.map((w) => (
            <div key={w.id} style={{ padding: '14px', borderRadius: '10px', background: '#0f172a', border: '1px solid #1e293b' }}>
              <div style={{ fontWeight: 600, fontSize: '14px', color: '#f8fafc' }}>{w.name}</div>
              <div style={{ fontSize: '12px', color: '#94a3b8', marginTop: '4px' }}>{w.scene}</div>
              <div style={{ fontSize: '11px', color: '#34d399', marginTop: '8px', fontWeight: 600 }}>{w.status}</div>
            </div>
          ))}
        </div>
      </div>

      {/* Child Learning Progress Lookup */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px' }}>
        <h3 style={{ margin: '0 0 12px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
          <BookOpen size={18} color="#f59e0b" />
          Child Learning Progress Lookup (PostgreSQL)
        </h3>
        <form onSubmit={fetchChildProgress} style={{ display: 'flex', gap: '10px', marginBottom: '14px' }}>
          <input
            type="text"
            value={userIdInput}
            onChange={(e) => setUserIdInput(e.target.value)}
            placeholder="Enter Child User UUID..."
            style={{ flex: 1, padding: '10px 12px', borderRadius: '8px', border: '1px solid #334155', background: '#0f172a', color: '#fff', fontSize: '13px' }}
          />
          <button type="submit" disabled={loading} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '10px 16px', borderRadius: '8px' }}>
            <Search size={14} />
            {loading ? 'Loading...' : 'Fetch Progress'}
          </button>
        </form>
        {error && <div style={{ color: '#f87171', fontSize: '13px' }}>{error}</div>}
        {progress && (
          <div style={{ padding: '14px', borderRadius: '10px', background: '#0f172a', border: '1px solid #1e293b', display: 'flex', gap: '24px', flexWrap: 'wrap' }}>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Stars:</span> <strong style={{ color: '#fbbf24' }}><Star size={13} style={{ verticalAlign: 'middle' }} /> {progress.total_stars ?? 0}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Level:</span> <strong>{progress.current_level ?? 1}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Age Group:</span> <strong>{progress.age_group ?? '5-8'}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Favorite World:</span> <strong>{progress.favorite_world ?? 'zoo'}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Next Recommendation:</span> <strong>{progress.next_recommendation || 'zoo_lion_safari'}</strong></div>
          </div>
        )}
      </div>

      {/* AI Adventure Creator Studio */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px', marginTop: '24px' }}>
        <h3 style={{ margin: '0 0 12px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
          <Sparkles size={18} color="#a78bfa" />
          AI Adventure Creator Studio (Manifest & Asset Audit)
        </h3>
        <form onSubmit={generateAdventureManifest} style={{ display: 'flex', gap: '10px', flexWrap: 'wrap', marginBottom: '12px' }}>
          <input value={advIdInput} onChange={(e) => setAdvIdInput(e.target.value)} placeholder="adventure_id" style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #334155', background: '#0f172a', color: '#fff', fontSize: '13px' }} />
          <input value={advTitleInput} onChange={(e) => setAdvTitleInput(e.target.value)} placeholder="Adventure Title" style={{ flex: 1, minWidth: '180px', padding: '8px 10px', borderRadius: '8px', border: '1px solid #334155', background: '#0f172a', color: '#fff', fontSize: '13px' }} />
          <select value={advAgeBand} onChange={(e) => setAdvAgeBand(e.target.value)} style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #334155', background: '#0f172a', color: '#fff', fontSize: '13px' }}>
            <option value="3-5">Age 3-5</option>
            <option value="5-8">Age 5-8</option>
            <option value="9-12">Age 9-12</option>
          </select>
          <select value={advEnv} onChange={(e) => setAdvEnv(e.target.value)} style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #334155', background: '#0f172a', color: '#fff', fontSize: '13px' }}>
            <option value="tropical_jungle">Tropical Jungle</option>
            <option value="safari_zoo">Safari Zoo</option>
            <option value="outer_space">Outer Space</option>
            <option value="kids_school">Kids School</option>
            <option value="city_park">City Park</option>
          </select>
          <button type="submit" disabled={creatingAdv} className="btn-primary" style={{ padding: '8px 16px', borderRadius: '8px' }}>
            {creatingAdv ? 'Generating...' : 'Generate Manifest'}
          </button>
        </form>
        {createdManifest?.manifest && (
          <div style={{ padding: '12px', borderRadius: '10px', background: '#0f172a', border: '1px solid #1e293b', fontSize: '12.5px', color: '#cbd5e1' }}>
            <div><strong>{createdManifest.manifest.title}</strong> ({createdManifest.manifest.story?.chapters?.length || 0} chapters) • Scene: <code>{createdManifest.manifest.world?.scene}</code></div>
            <div style={{ marginTop: '6px', color: '#34d399' }}>Verified Present Assets: {(createdManifest.asset_audit?.present || []).join(', ')}</div>
          </div>
        )}
      </div>
    </div>
  );
}

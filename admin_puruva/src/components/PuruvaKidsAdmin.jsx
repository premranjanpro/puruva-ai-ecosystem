import React, { useState, useEffect } from 'react';
import { Sparkles, Shield, BookOpen, Globe, Star, Search, MessageSquare, RefreshCw, Mic, MessageCircle, ArrowUp, ArrowDown, Save, CheckCircle2, XCircle, Plus, HelpCircle, Puzzle, Gift, Bell } from 'lucide-react';
import KidsResourceManager from './KidsResourceManager';
import KidsNotificationsManager from './KidsNotificationsManager';
import KidsAppControlPanel from './KidsAppControlPanel';
import KidsModal from './KidsModal';

const ADMIN_TABS = [
  { id: 'control', label: 'App Control & Live Call', icon: '📡' },
  { id: 'sessions', label: 'Sessions & Progress', icon: '💬' },
  { id: 'worlds', label: 'Adventure Worlds', icon: '🌍' },
  { id: 'question', label: 'Questions', icon: '❓' },
  { id: 'puzzle', label: 'Puzzles & Quests', icon: '🧩' },
  { id: 'story', label: 'Stories', icon: '📖' },
  { id: 'mystery_box', label: 'Mystery Box', icon: '🎁' },
  { id: 'notifications', label: 'Notifications', icon: '🔔' },
  { id: 'creator', label: 'AI Creator', icon: '✨' },
];

export default function PuruvaKidsAdmin() {
  const [activeTab, setActiveTab] = useState('control');
  const [contentSyncVersion, setContentSyncVersion] = useState('');
  const [ageGroups, setAgeGroups] = useState([]);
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

  // Admin-Managed Adventure Worlds
  const [adventures, setAdventures] = useState([]);
  const [adventuresVersion, setAdventuresVersion] = useState('');
  const [adventuresLoading, setAdventuresLoading] = useState(false);
  const [editingAdv, setEditingAdv] = useState(null);
  const [savingAdvId, setSavingAdvId] = useState('');
  const [advStatusMsg, setAdvStatusMsg] = useState('');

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

  const loadAdventures = async () => {
    setAdventuresLoading(true);
    try {
      const res = await fetch('/api/admin/kids/adventures');
      if (res.ok) {
        const data = await res.json();
        setAdventures(data.adventures || []);
        setAdventuresVersion(data.version || '');
      }
    } catch {
      // ignore transient errors
    } finally {
      setAdventuresLoading(false);
    }
  };

  const toggleAdventureFlag = async (adv, field) => {
    setSavingAdvId(adv.id);
    setAdvStatusMsg('');
    try {
      const payload = {
        ...adv,
        [field]: !adv[field],
      };
      const res = await fetch(`/api/admin/kids/adventures/${encodeURIComponent(adv.id)}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        const data = await res.json();
        setAdventuresVersion(data.version || '');
        setAdvStatusMsg(`Updated ${adv.title} (${data.version || ''})`);
        await loadAdventures();
      }
    } finally {
      setSavingAdvId('');
    }
  };

  const saveEditedAdventure = async (e) => {
    e.preventDefault();
    if (!editingAdv) return;
    setSavingAdvId(editingAdv.id);
    setAdvStatusMsg('');
    try {
      const res = await fetch(`/api/admin/kids/adventures/${encodeURIComponent(editingAdv.id)}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title: editingAdv.title,
          title_hi: editingAdv.title_hi,
          description: editingAdv.description,
          emoji: editingAdv.emoji,
          image_url: editingAdv.image_url,
          color_hex: editingAdv.color_hex,
          difficulty: editingAdv.difficulty,
          age_range: editingAdv.age_range,
          estimated_minutes: Number(editingAdv.estimated_minutes) || 10,
          scene_file: editingAdv.scene_file,
          sort_order: Number(editingAdv.sort_order) || 0,
          is_active: Boolean(editingAdv.is_active),
          is_godot_enabled: Boolean(editingAdv.is_godot_enabled),
        }),
      });
      if (res.ok) {
        const data = await res.json();
        setAdventuresVersion(data.version || '');
        setAdvStatusMsg(`Saved ${editingAdv.title} ✓`);
        setEditingAdv(null);
        await loadAdventures();
      }
    } finally {
      setSavingAdvId('');
    }
  };

  const moveAdventureOrder = async (index, direction) => {
    const targetIdx = index + direction;
    if (targetIdx < 0 || targetIdx >= adventures.length) return;
    const reordered = [...adventures];
    const temp = reordered[index];
    reordered[index] = reordered[targetIdx];
    reordered[targetIdx] = temp;
    const items = reordered.map((item, idx) => ({ id: item.id, sort_order: idx + 1 }));
    setAdventures(reordered.map((item, idx) => ({ ...item, sort_order: idx + 1 })));
    try {
      const res = await fetch('/api/admin/kids/adventures/reorder', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ items }),
      });
      if (res.ok) {
        const data = await res.json();
        setAdventuresVersion(data.version || '');
        setAdvStatusMsg(`Order saved (${data.version || ''})`);
      }
    } catch {
      await loadAdventures();
    }
  };

  const loadAgeGroups = async () => {
    try {
      const res = await fetch('/api/admin/kids/age-groups');
      if (res.ok) {
        const data = await res.json();
        setAgeGroups(data.age_groups || []);
      }
    } catch {}
  };

  useEffect(() => {
    loadSessions();
    loadAdventures();
    loadAgeGroups();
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

  return (
    <div style={{ padding: '22px 24px 40px', maxWidth: '1360px', margin: '12px auto', background: '#0b1120', borderRadius: '16px', minHeight: '85vh', color: '#f8fafc', border: '1px solid #1e293b' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px', flexWrap: 'wrap', gap: '12px', paddingBottom: '14px', borderBottom: '1px solid #1e293b' }}>
        <div>
          <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '10px', fontSize: '22px', color: '#f8fafc' }}>
            <Sparkles size={22} color="#f59e0b" />
            Puruva Kids Admin Workspace
          </h2>
          <p style={{ margin: '6px 0 0', color: '#cbd5e1', fontSize: '13px' }}>
            Session-Wise Kids Conversations • Unified Persona: <code style={{ color: '#38bdf8' }}>persona_role_kids_learning</code> • Strict <code style={{ color: '#38bdf8' }}>app_type = puruva_kids</code>
          </p>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
          {contentSyncVersion && (
            <div style={{ background: 'rgba(56, 189, 248, 0.12)', border: '1px solid rgba(56, 189, 248, 0.35)', padding: '7px 12px', borderRadius: '10px', fontSize: '12px', color: '#38bdf8' }}>
              Content Sync: <code>{contentSyncVersion}</code>
            </div>
          )}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: 'rgba(16, 185, 129, 0.12)', border: '1px solid rgba(16, 185, 129, 0.35)', padding: '8px 14px', borderRadius: '10px', fontSize: '12px', color: '#34d399' }}>
            <Shield size={15} />
            Adult Personas, Wallet &amp; Host Calling Blocked
          </div>
        </div>
      </div>

      {/* Easy-to-Use Tab Navigation */}
      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', marginBottom: '20px', padding: '6px', background: '#0f172a', borderRadius: '12px', border: '1px solid #1e293b' }}>
        {ADMIN_TABS.map((tab) => {
          const isActive = activeTab === tab.id;
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              style={{
                padding: '9px 14px',
                borderRadius: '8px',
                border: 'none',
                cursor: 'pointer',
                fontSize: '13px',
                fontWeight: isActive ? 700 : 500,
                background: isActive ? 'linear-gradient(135deg, #2563eb, #7c3aed)' : 'transparent',
                color: isActive ? '#ffffff' : '#94a3b8',
                display: 'flex',
                alignItems: 'center',
                gap: '6px',
              }}
            >
              <span>{tab.icon}</span>
              <span>{tab.label}</span>
            </button>
          );
        })}
      </div>

      {activeTab === 'control' && (
        <KidsAppControlPanel ageGroups={ageGroups} />
      )}

      {activeTab === 'sessions' && (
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
      )}

      {activeTab === 'worlds' && (
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px', marginBottom: '24px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px', marginBottom: '14px' }}>
          <div>
            <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
              <Globe size={18} color="#38bdf8" />
              Adventure Worlds &amp; Godot 4.3 Registry
            </h3>
            <div style={{ fontSize: '12px', color: '#94a3b8', marginTop: '4px' }}>
              App fetches only on version change • Current Sync Version: <code style={{ color: '#38bdf8' }}>{adventuresVersion || 'loading...'}</code>
              {advStatusMsg && <span style={{ marginLeft: '10px', color: '#34d399' }}>• {advStatusMsg}</span>}
            </div>
          </div>
          <button onClick={loadAdventures} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '6px 12px', borderRadius: '8px', fontSize: '12px' }}>
            <RefreshCw size={13} />
            {adventuresLoading ? 'Loading...' : 'Refresh Worlds'}
          </button>
        </div>

        <KidsModal
          open={Boolean(editingAdv)}
          onClose={() => setEditingAdv(null)}
          title={editingAdv ? `Edit Adventure World • ${editingAdv.title}` : ''}
          width="680px"
        >
          {editingAdv && (
            <form onSubmit={saveEditedAdventure}>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: '10px' }}>
                <input value={editingAdv.title || ''} onChange={(e) => setEditingAdv({ ...editingAdv, title: e.target.value })} placeholder="Title" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
                <input value={editingAdv.title_hi || ''} onChange={(e) => setEditingAdv({ ...editingAdv, title_hi: e.target.value })} placeholder="Title (Hindi)" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
                <input value={editingAdv.emoji || ''} onChange={(e) => setEditingAdv({ ...editingAdv, emoji: e.target.value })} placeholder="Icon Emoji" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
                <input value={editingAdv.image_url || ''} onChange={(e) => setEditingAdv({ ...editingAdv, image_url: e.target.value })} placeholder="Image URL (optional)" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
                <select value={editingAdv.difficulty || 'Easy'} onChange={(e) => setEditingAdv({ ...editingAdv, difficulty: e.target.value })} style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }}>
                  <option value="Easy">Easy</option>
                  <option value="Medium">Medium</option>
                  <option value="Hard">Hard</option>
                </select>
                <input value={editingAdv.age_range || '4-10 yrs'} onChange={(e) => setEditingAdv({ ...editingAdv, age_range: e.target.value })} placeholder="Age Range (e.g. 4-8 yrs)" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
                <input type="number" value={editingAdv.estimated_minutes ?? 10} onChange={(e) => setEditingAdv({ ...editingAdv, estimated_minutes: e.target.value })} placeholder="Duration (min)" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
                <input type="number" value={editingAdv.sort_order ?? 1} onChange={(e) => setEditingAdv({ ...editingAdv, sort_order: e.target.value })} placeholder="Sort Order" style={{ padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px' }} />
              </div>
              <input value={editingAdv.description || ''} onChange={(e) => setEditingAdv({ ...editingAdv, description: e.target.value })} placeholder="Description" style={{ width: '100%', marginTop: '10px', padding: '8px', borderRadius: '6px', border: '1px solid #334155', background: '#020617', color: '#fff', fontSize: '12.5px', boxSizing: 'border-box' }} />
              <div style={{ display: 'flex', gap: '10px', marginTop: '14px', justifyContent: 'flex-end' }}>
                <button type="button" onClick={() => setEditingAdv(null)} style={{ padding: '8px 14px', borderRadius: '6px', fontSize: '12.5px', background: '#1e293b', color: '#cbd5e1', border: '1px solid #334155', cursor: 'pointer' }}>
                  Cancel
                </button>
                <button type="submit" disabled={savingAdvId === editingAdv.id} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '8px 16px', borderRadius: '6px', fontSize: '12.5px' }}>
                  <Save size={13} /> Save Changes
                </button>
              </div>
            </form>
          )}
        </KidsModal>

        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px' }}>
            <thead>
              <tr style={{ textAlign: 'left', color: '#94a3b8', borderBottom: '1px solid #1e293b' }}>
                <th style={{ padding: '8px 6px' }}>Order</th>
                <th style={{ padding: '8px 6px' }}>World</th>
                <th style={{ padding: '8px 6px' }}>Description</th>
                <th style={{ padding: '8px 6px' }}>Difficulty / Age / Time</th>
                <th style={{ padding: '8px 6px' }}>App Visible</th>
                <th style={{ padding: '8px 6px' }}>Godot 3D</th>
                <th style={{ padding: '8px 6px' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {adventures.map((w, idx) => (
                <tr key={w.id} style={{ borderBottom: '1px solid #1e293b', opacity: w.is_active ? 1 : 0.55 }}>
                  <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                    <span style={{ fontWeight: 700, marginRight: '6px' }}>#{w.sort_order}</span>
                    <button onClick={() => moveAdventureOrder(idx, -1)} disabled={idx === 0} title="Move Up" style={{ background: '#1e293b', border: '1px solid #334155', color: '#cbd5e1', borderRadius: '4px', padding: '2px 4px', marginRight: '3px', cursor: idx === 0 ? 'not-allowed' : 'pointer' }}>
                      <ArrowUp size={12} />
                    </button>
                    <button onClick={() => moveAdventureOrder(idx, 1)} disabled={idx === adventures.length - 1} title="Move Down" style={{ background: '#1e293b', border: '1px solid #334155', color: '#cbd5e1', borderRadius: '4px', padding: '2px 4px', cursor: idx === adventures.length - 1 ? 'not-allowed' : 'pointer' }}>
                      <ArrowDown size={12} />
                    </button>
                  </td>
                  <td style={{ padding: '10px 6px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      {w.image_url ? (
                        <img src={w.image_url} alt={w.title} style={{ width: '32px', height: '32px', borderRadius: '8px', objectFit: 'cover' }} />
                      ) : (
                        <span style={{ fontSize: '20px' }}>{w.emoji || '🌟'}</span>
                      )}
                      <div>
                        <div style={{ fontWeight: 600, color: '#f8fafc' }}>{w.title}</div>
                        <div style={{ fontSize: '11px', color: '#94a3b8' }}>{w.title_hi} • <code>{w.id}</code></div>
                      </div>
                    </div>
                  </td>
                  <td style={{ padding: '10px 6px', maxWidth: '280px', color: '#cbd5e1' }}>
                    {w.description}
                  </td>
                  <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                    <span style={{ background: '#1e293b', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{w.difficulty}</span>
                    <span style={{ background: '#1e293b', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{w.age_range}</span>
                    <span style={{ background: '#1e293b', padding: '2px 7px', borderRadius: '6px' }}>{w.estimated_minutes} min</span>
                  </td>
                  <td style={{ padding: '10px 6px' }}>
                    <button onClick={() => toggleAdventureFlag(w, 'is_active')} disabled={savingAdvId === w.id} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: w.is_active ? 'rgba(16,185,129,0.18)' : 'rgba(239,68,68,0.18)', color: w.is_active ? '#34d399' : '#f87171' }}>
                      {w.is_active ? <CheckCircle2 size={12} /> : <XCircle size={12} />}
                      {w.is_active ? 'Active' : 'Hidden'}
                    </button>
                  </td>
                  <td style={{ padding: '10px 6px' }}>
                    <button onClick={() => toggleAdventureFlag(w, 'is_godot_enabled')} disabled={savingAdvId === w.id} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: w.is_godot_enabled ? 'rgba(56,189,248,0.18)' : 'rgba(148,163,184,0.15)', color: w.is_godot_enabled ? '#38bdf8' : '#94a3b8' }}>
                      {w.is_godot_enabled ? 'Godot On' : 'Godot Off'}
                    </button>
                  </td>
                  <td style={{ padding: '10px 6px' }}>
                    <button onClick={() => setEditingAdv({ ...w })} style={{ padding: '4px 10px', borderRadius: '6px', background: '#1e293b', color: '#e2e8f0', border: '1px solid #334155', cursor: 'pointer', fontSize: '11.5px' }}>
                      Edit
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
      )}

      {activeTab === 'control' && (
        <KidsAppControlPanel ageGroups={ageGroups} />
      )}

      {activeTab === 'sessions' && (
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
      )}

      {activeTab === 'question' && (
        <KidsResourceManager
          activeTypes={['question']}
          heading="Questions & Quizzes (Age Group → Language/Category → Difficulty → Tags)"
          icon={<HelpCircle size={18} color="#38bdf8" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'puzzle' && (
        <KidsResourceManager
          activeTypes={['puzzle', 'quest']}
          heading="Puzzles & Adventure Quests"
          icon={<Puzzle size={18} color="#a78bfa" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'story' && (
        <KidsResourceManager
          activeTypes={['story']}
          heading="Moral & Interactive Stories"
          icon={<BookOpen size={18} color="#34d399" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'mystery_box' && (
        <KidsResourceManager
          activeTypes={['mystery_box']}
          heading="Mystery Box Challenges"
          icon={<Gift size={18} color="#f59e0b" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'notifications' && (
        <KidsNotificationsManager onVersionChange={setContentSyncVersion} />
      )}

      {activeTab === 'creator' && (
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px' }}>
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
      )}
    </div>
  );
}

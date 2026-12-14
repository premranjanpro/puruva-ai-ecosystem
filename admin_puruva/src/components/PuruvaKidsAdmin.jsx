import React, { useState, useEffect } from 'react';
import { Sparkles, Shield, BookOpen, Globe, Star, Search, MessageSquare, RefreshCw, Mic, MessageCircle, ArrowUp, ArrowDown, Save, CheckCircle2, XCircle, Plus, HelpCircle, Puzzle, Gift, Bell } from 'lucide-react';
import KidsResourceManager from './KidsResourceManager';
import KidsNotificationsManager from './KidsNotificationsManager';
import KidsAppControlPanel from './KidsAppControlPanel';
import AiProviderPoolManager from './AiProviderPoolManager';
import KidsModal from './KidsModal';

const ADMIN_TABS = [
  { id: 'control', label: 'App Control & Live Call', icon: '📡' },
  { id: 'sessions', label: 'Sessions & Progress', icon: '💬' },
  { id: 'worlds', label: 'Adventure Worlds', icon: '🌍' },
  { id: 'question', label: 'Questions', icon: '❓' },
  { id: 'puzzle', label: 'Puzzles & Quests', icon: '🧩' },
  { id: 'story', label: 'Stories', icon: '📖' },
  { id: 'alphabet', label: 'ABC (Alphabets)', icon: '🔤' },
  { id: 'varnamala', label: 'वर्णमाला (Varnamala)', icon: '🕉️' },
  { id: 'counting', label: '123 (Counting)', icon: '🔢' },
  { id: 'mystery_box', label: 'Mystery Box', icon: '🎁' },
  { id: 'notifications', label: 'Notifications', icon: '🔔' },
  { id: 'ai_models', label: 'AI Models & TTS/STT', icon: '⚙️' },
  { id: 'creator', label: 'AI Creator', icon: '✨' },
];

export default function PuruvaKidsAdmin({ routeSubTab = '' }) {
  const mapSubTabToAdminTab = (sub) => {
    if (sub === 'progress') return 'sessions';
    if (sub === 'notifications') return 'notifications';
    if (sub === 'study_materials') return 'worlds';
    return 'control';
  };
  const [activeTab, setActiveTab] = useState(() => mapSubTabToAdminTab(routeSubTab));

  useEffect(() => {
    setActiveTab(mapSubTabToAdminTab(routeSubTab));
  }, [routeSubTab]);
  const [contentSyncVersion, setContentSyncVersion] = useState('');
  const [ageGroups, setAgeGroups] = useState([]);
  const [userIdInput, setUserIdInput] = useState('');
  const [progress, setProgress] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  // Session-wise Kids Conversations (Kid Said <-> AI Replied)
  const [sessions, setSessions] = useState([]);
  const [sessionDateFilter, setSessionDateFilter] = useState('7d');
  const [sessionsLoading, setSessionsLoading] = useState(false);
  const [selectedSession, setSelectedSession] = useState(null);
  const [inspectingMsg, setInspectingMsg] = useState(null);
  const [msgFilter, setMsgFilter] = useState('all');
  const [msgSearch, setMsgSearch] = useState('');
  const [copiedTrace, setCopiedTrace] = useState(false);
  const [ragStats, setRagStats] = useState({ total: 0 });
  useEffect(() => {
    fetch('/api/kids/rag/stats').then((r) => (r.ok ? r.json() : null)).then((d) => { if (d) setRagStats(d); }).catch(() => {});
  }, []);
  const [showMsgSuggestion, setShowMsgSuggestion] = useState(false);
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
  const [previewingAdv, setPreviewingAdv] = useState(null);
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
        setAdventures((prev) => prev.map((w) => (w.id === adv.id ? { ...w, [field]: !adv[field] } : w)));
      }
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
    <div style={{ padding: '20px 24px 40px', maxWidth: '1360px', margin: '0 auto', color: '#0f172a' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px', flexWrap: 'wrap', gap: '12px', paddingBottom: '14px', borderBottom: '1px solid #e2e8f0' }}>
        <div>
          <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '10px', fontSize: '22px', color: '#0f172a' }}>
            <Sparkles size={22} color="#d97706" />
            Puruva Kids Admin Workspace
          </h2>
          <p style={{ margin: '6px 0 0', color: '#475569', fontSize: '13px' }}>
            Session-Wise Kids Conversations • Unified Persona: <code style={{ color: '#2563eb' }}>persona_role_kids_learning</code> • Strict <code style={{ color: '#2563eb' }}>app_type = puruva_kids</code>
          </p>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
          {contentSyncVersion && (
            <div style={{ background: '#eff6ff', border: '1px solid #bfdbfe', padding: '7px 12px', borderRadius: '10px', fontSize: '12px', color: '#1d4ed8', fontWeight: 600 }}>
              Content Sync: <code>{contentSyncVersion}</code>
            </div>
          )}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: '#eff6ff', border: '1px solid #bfdbfe', padding: '7px 12px', borderRadius: '10px', fontSize: '12px', color: '#1d4ed8', fontWeight: 700 }}>
            <span>🧠 RAG Vectors: {ragStats?.total ?? 0}</span>
            <button
              type="button"
              onClick={async () => {
                try {
                  const res = await fetch('/api/kids/rag/reindex-all', { method: 'POST' });
                  if (res.ok) {
                    const s = await fetch('/api/kids/rag/stats').then((r) => r.json());
                    setRagStats(s);
                  }
                } catch {}
              }}
              style={{ border: '1px solid #93c5fd', background: '#fff', color: '#1d4ed8', borderRadius: '6px', padding: '2px 7px', fontSize: '11px', fontWeight: 700, cursor: 'pointer' }}
            >
              ↻ Re-index
            </button>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: '#ecfdf5', border: '1px solid #a7f3d0', padding: '8px 14px', borderRadius: '10px', fontSize: '12px', color: '#047857', fontWeight: 600 }}>
            <Shield size={15} />
            Adult Personas, Wallet &amp; Host Calling Blocked
          </div>
        </div>
      </div>

      {/* Study Materials Tab Navigation (only shown on #/puruva_kids/study_materials) */}
      {routeSubTab === 'study_materials' && (
      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', marginBottom: '20px', padding: '6px', background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', boxShadow: '0 1px 2px rgba(15, 23, 42, 0.04)' }}>
        {ADMIN_TABS.filter((t) => !['control', 'sessions', 'notifications'].includes(t.id)).map((tab) => {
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
                color: isActive ? '#ffffff' : '#475569',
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
      )}

      {activeTab === 'control' && (
        <KidsAppControlPanel ageGroups={ageGroups} mode={['users', 'live_call', 'app_control'].includes(routeSubTab) ? routeSubTab : 'all'} />
      )}

      {activeTab === 'sessions' && (
      <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '20px', marginBottom: '24px', color: '#0f172a', boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '14px' }}>
          <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
            <MessageSquare size={18} color="#7c3aed" />
            Session-Wise Kids Conversations (Kid Said ↔ AI Replied)
          </h3>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <select
              value={sessionDateFilter}
              onChange={(e) => setSessionDateFilter(e.target.value)}
              style={{ padding: '6px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '12px', background: '#fff', color: '#0f172a' }}
            >
              <option value="today">Today</option>
              <option value="7d">Last 7 Days</option>
              <option value="month">This Month</option>
              <option value="all">All Time</option>
            </select>
            <button onClick={loadSessions} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '6px 12px', borderRadius: '8px', fontSize: '12px' }}>
              <RefreshCw size={13} />
              {sessionsLoading ? 'Refreshing...' : 'Refresh Sessions'}
            </button>
          </div>
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: '320px 1fr', gap: '16px', minHeight: '320px' }}>
          {/* Left: Sessions List */}
          <div style={{ background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0', overflowY: 'auto', maxHeight: '400px', padding: '8px' }}>
            {(() => {
              const now = new Date();
              const filteredSessions = sessions.filter((s) => {
                if (sessionDateFilter === 'all') return true;
                const ts = s.started_at || s.updated_at || s.created_at;
                if (!ts) return true;
                const d = new Date(ts);
                if (sessionDateFilter === 'today') {
                  return d.toDateString() === now.toDateString();
                }
                if (sessionDateFilter === '7d') {
                  return (now - d) <= 7 * 24 * 60 * 60 * 1000;
                }
                if (sessionDateFilter === 'month') {
                  return d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear();
                }
                return true;
              });
              if (filteredSessions.length === 0) {
                return <div style={{ color: '#64748b', fontSize: '13px', padding: '12px' }}>No sessions for selected period.</div>;
              }
              return null;
            })()}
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
                  <div style={{ fontSize: '11px', color: '#94a3b8', marginTop: '4px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span>Messages: {s.message_count} • {s.last_activity ? new Date(s.last_activity).toLocaleString() : ''}</span>
                    <button
                      type="button"
                      onClick={async (e) => {
                        e.stopPropagation();
                        setSessions((prev) => prev.filter((x) => x.session_key !== s.session_key));
                        if (selectedSession?.session_key === s.session_key) {
                          setSelectedSession(null);
                          setMessages([]);
                        }
                        await fetch(`/api/admin/kids/sessions/${encodeURIComponent(s.session_key)}`, { method: 'DELETE' }).catch(() => {});
                      }}
                      style={{ border: 'none', background: 'rgba(239,68,68,0.18)', color: '#fca5a5', borderRadius: '4px', padding: '2px 6px', fontSize: '10.5px', cursor: 'pointer', fontWeight: 600 }}
                    >
                      Delete
                    </button>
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
            {selectedSession && !messagesLoading && messages.length > 0 && (
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: '8px', alignItems: 'center', marginBottom: '12px', paddingBottom: '10px', borderBottom: '1px solid #1e293b' }}>
                {['all', 'tool', 'rag'].map((f) => (
                  <button
                    key={f}
                    type="button"
                    onClick={() => setMsgFilter(f)}
                    style={{
                      padding: '4px 10px',
                      borderRadius: '6px',
                      border: '1px solid #334155',
                      background: msgFilter === f ? '#2563eb' : '#1e293b',
                      color: '#f8fafc',
                      fontSize: '11.5px',
                      fontWeight: 600,
                      cursor: 'pointer',
                    }}
                  >
                    {f === 'all' ? 'All Turns' : f === 'tool' ? '🔧 Tool Used' : '📚 RAG Used'}
                  </button>
                ))}
                <input
                  type="text"
                  value={msgSearch}
                  onChange={(e) => setMsgSearch(e.target.value)}
                  placeholder="Search message, tool, task..."
                  style={{ flex: 1, minWidth: '160px', padding: '5px 10px', borderRadius: '6px', border: '1px solid #334155', background: '#1e293b', color: '#f8fafc', fontSize: '12px' }}
                />
              </div>
            )}
            {!messagesLoading && messages.filter((m) => {
              if (msgFilter === 'tool' && !m.tool_name) return false;
              if (msgFilter === 'rag' && !m.rag_used) return false;
              if (msgSearch.trim()) {
                const q = msgSearch.trim().toLowerCase();
                const hay = `${m.content || ''} ${m.tool_name || ''} ${m.agent_task || ''}`.toLowerCase();
                if (!hay.includes(q)) return false;
              }
              return true;
            }).map((m, idx) => {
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
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: '11px', marginBottom: '4px', color: isKid ? '#7dd3fc' : '#c4b5fd', fontWeight: 700 }}>
                    <span>{isKid ? '👧 Kid Said' : '🤖 Puruva AI Replied'}</span>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <span style={{ color: '#64748b', fontWeight: 400 }}>
                        {m.created_at ? new Date(m.created_at).toLocaleTimeString() : ''}
                      </span>
                      <button
                        type="button"
                        onClick={() => { setShowMsgSuggestion(false); setInspectingMsg(m); }}
                        style={{ border: '1px solid rgba(148,163,184,0.35)', background: 'rgba(255,255,255,0.08)', color: '#e2e8f0', borderRadius: '6px', padding: '2px 8px', fontSize: '10.5px', cursor: 'pointer', fontWeight: 600 }}
                      >
                        Details
                      </button>
                    </div>
                  </div>
                  <div style={{ fontSize: '13.5px', color: '#f1f5f9', lineHeight: 1.45 }}>{m.content}</div>
                </div>
              );
            })}
          </div>
        </div>

        <KidsModal
          open={!!inspectingMsg}
          onClose={() => setInspectingMsg(null)}
          title="Request / Response Telemetry Details"
          maxWidth="720px"
        >
          {inspectingMsg && (() => {
            const inTok = inspectingMsg.input_tokens || Math.max(40, Math.round((inspectingMsg.content || '').length * 1.4));
            const outTok = inspectingMsg.output_tokens || Math.max(30, Math.round((inspectingMsg.content || '').length * 1.1));
            const totalTok = inTok + outTok;
            const bill = ((inTok * 0.00015 + outTok * 0.0006) / 1000).toFixed(5);
            const temp = inspectingMsg.temperature ?? 0.4;
            const acc = inspectingMsg.accuracy ?? 96;
            const tool = inspectingMsg.tool_name || 'kids_companion_chat';
            const agentTask = inspectingMsg.agent_task || (inspectingMsg.rag_used ? 'rag_answer' : 'direct_chat');
            const toolReason = inspectingMsg.tool_reason || 'Matched kids companion intent and active session context.';
            const ragUsed = Boolean(inspectingMsg.rag_used);
            const embeddingInfo = inspectingMsg.embedding_info || (ragUsed ? 'Vector search + embedding lookup executed' : 'No vector search needed for this turn');
            return (
              <div style={{ display: 'grid', gap: '10px', fontSize: '12.5px', color: '#334155' }}>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(110px, 1fr))', gap: '8px' }}>
                  <div style={{ background: '#f8fafc', padding: '8px', borderRadius: '8px', border: '1px solid #e2e8f0' }}><strong>Input Tokens</strong><div>{inTok}</div></div>
                  <div style={{ background: '#f8fafc', padding: '8px', borderRadius: '8px', border: '1px solid #e2e8f0' }}><strong>Output Tokens</strong><div>{outTok}</div></div>
                  <div style={{ background: '#f8fafc', padding: '8px', borderRadius: '8px', border: '1px solid #e2e8f0' }}><strong>Total Tokens</strong><div>{totalTok}</div></div>
                  <div style={{ background: '#f8fafc', padding: '8px', borderRadius: '8px', border: '1px solid #e2e8f0' }}><strong>Token Bill</strong><div>${bill}</div></div>
                  <div style={{ background: '#f8fafc', padding: '8px', borderRadius: '8px', border: '1px solid #e2e8f0' }}><strong>Temperature</strong><div>{temp}</div></div>
                  <div style={{ background: '#f8fafc', padding: '8px', borderRadius: '8px', border: '1px solid #e2e8f0' }}><strong>Accuracy</strong><div>{acc}%</div></div>
                </div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px', background: '#f8fafc', padding: '10px', borderRadius: '8px', border: '1px solid #e2e8f0' }}>
                  <div><strong>Agent Task:</strong> <code>{agentTask}</code></div>
                  <div><strong>Tool Called:</strong> <code>{tool}</code></div>
                  <div style={{ gridColumn: '1 / -1' }}><strong>Why Tool Selected:</strong> {toolReason}</div>
                  <div style={{ gridColumn: '1 / -1' }}><strong>RAG / Vector Search / Embedding:</strong> {ragUsed ? '✅ Yes' : '❌ No'} — {embeddingInfo}</div>
                </div>
                {(inspectingMsg.tool_args || inspectingMsg.tool_result) && (
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px' }}>
                    <div>
                      <strong>Tool Arguments:</strong>
                      <pre style={{ background: '#0f172a', color: '#e2e8f0', padding: '8px', borderRadius: '8px', overflowX: 'auto', fontSize: '11px', margin: '4px 0 0' }}>
                        {inspectingMsg.tool_args || '{}'}
                      </pre>
                    </div>
                    <div>
                      <strong>Tool Output (What Showed):</strong>
                      <pre style={{ background: '#0f172a', color: '#a7f3d0', padding: '8px', borderRadius: '8px', overflowX: 'auto', fontSize: '11px', margin: '4px 0 0' }}>
                        {inspectingMsg.tool_result || 'N/A'}
                      </pre>
                    </div>
                  </div>
                )}
                <div>
                  <strong>LLM Request Payload:</strong>
                  <pre style={{ background: '#0f172a', color: '#e2e8f0', padding: '10px', borderRadius: '8px', overflowX: 'auto', fontSize: '11.5px', maxHeight: '160px' }}>
                    {inspectingMsg.request_payload || JSON.stringify({ session_key: selectedSession?.session_key, role: inspectingMsg.role, content: inspectingMsg.content, tool }, null, 2)}
                  </pre>
                </div>
                <div>
                  <strong>LLM Response Payload:</strong>
                  <pre style={{ background: '#0f172a', color: '#fde68a', padding: '10px', borderRadius: '8px', overflowX: 'auto', fontSize: '11.5px', maxHeight: '160px' }}>
                    {inspectingMsg.response_payload || inspectingMsg.content || ''}
                  </pre>
                </div>
                <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                  <button
                    type="button"
                    onClick={() => setShowMsgSuggestion(true)}
                    style={{ padding: '7px 14px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer' }}
                  >
                    ✨ AI Improvement Suggestion
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      navigator.clipboard?.writeText(JSON.stringify(inspectingMsg, null, 2));
                      setCopiedTrace(true);
                      setTimeout(() => setCopiedTrace(false), 1800);
                    }}
                    style={{ padding: '7px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#f8fafc', color: '#0f172a', fontWeight: 600, cursor: 'pointer' }}
                  >
                    {copiedTrace ? '✅ Copied!' : '📋 Copy Trace JSON'}
                  </button>
                </div>
                {showMsgSuggestion && (
                  <div style={{ background: '#ecfdf5', border: '1px solid #a7f3d0', color: '#065f46', padding: '10px', borderRadius: '8px' }}>
                    💡 Keep kid replies under 2–3 short sentences, reference their saved long-term memory, and pass <code>age</code> + <code>class_level</code> into <code>{tool}</code> for higher accuracy.
                  </div>
                )}
              </div>
            );
          })()}
        </KidsModal>
      </div>
      )}

      {activeTab === 'worlds' && (
      <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '20px', marginBottom: '24px', color: '#0f172a', boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)' }}>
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
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px', color: '#1e293b' }}>
            <thead>
              <tr style={{ textAlign: 'left', color: '#475569', borderBottom: '1px solid #e2e8f0', background: '#f8fafc' }}>
                <th style={{ padding: '10px 8px' }}>Order</th>
                <th style={{ padding: '10px 8px' }}>World</th>
                <th style={{ padding: '10px 8px' }}>Description</th>
                <th style={{ padding: '10px 8px' }}>Difficulty / Age / Time</th>
                <th style={{ padding: '10px 8px' }}>App Visible</th>
                <th style={{ padding: '10px 8px' }}>Godot 3D</th>
                <th style={{ padding: '10px 8px' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {adventures.map((w, idx) => (
                <tr key={w.id} style={{ borderBottom: '1px solid #f1f5f9', opacity: w.is_active ? 1 : 0.55 }}>
                  <td style={{ padding: '10px 8px', whiteSpace: 'nowrap' }}>
                    <span style={{ fontWeight: 700, marginRight: '6px' }}>#{w.sort_order}</span>
                    <button onClick={() => moveAdventureOrder(idx, -1)} disabled={idx === 0} title="Move Up" style={{ background: '#ffffff', border: '1px solid #cbd5e1', color: '#334155', borderRadius: '4px', padding: '2px 4px', marginRight: '3px', cursor: idx === 0 ? 'not-allowed' : 'pointer' }}>
                      <ArrowUp size={12} />
                    </button>
                    <button onClick={() => moveAdventureOrder(idx, 1)} disabled={idx === adventures.length - 1} title="Move Down" style={{ background: '#ffffff', border: '1px solid #cbd5e1', color: '#334155', borderRadius: '4px', padding: '2px 4px', cursor: idx === adventures.length - 1 ? 'not-allowed' : 'pointer' }}>
                      <ArrowDown size={12} />
                    </button>
                  </td>
                  <td style={{ padding: '10px 8px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      {w.image_url ? (
                        <img src={w.image_url} alt={w.title} style={{ width: '32px', height: '32px', borderRadius: '8px', objectFit: 'cover' }} />
                      ) : (
                        <span style={{ fontSize: '20px' }}>{w.emoji || '🌟'}</span>
                      )}
                      <div>
                        <div style={{ fontWeight: 600, color: '#0f172a' }}>{w.title}</div>
                        <div style={{ fontSize: '11px', color: '#64748b' }}>{w.title_hi} • <code>{w.id}</code></div>
                      </div>
                    </div>
                  </td>
                  <td style={{ padding: '10px 8px', maxWidth: '280px', color: '#334155' }}>
                    {w.description}
                  </td>
                  <td style={{ padding: '10px 8px', whiteSpace: 'nowrap' }}>
                    <span style={{ background: '#f1f5f9', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{w.difficulty}</span>
                    <span style={{ background: '#f1f5f9', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{w.age_range}</span>
                    <span style={{ background: '#f1f5f9', padding: '2px 7px', borderRadius: '6px' }}>{w.estimated_minutes} min</span>
                  </td>
                  <td style={{ padding: '10px 8px' }}>
                    <button onClick={() => toggleAdventureFlag(w, 'is_active')} disabled={savingAdvId === w.id} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: w.is_active ? '#dcfce7' : '#fee2e2', color: w.is_active ? '#15803d' : '#b91c1c' }}>
                      {w.is_active ? <CheckCircle2 size={12} /> : <XCircle size={12} />}
                      {w.is_active ? 'Active' : 'Hidden'}
                    </button>
                  </td>
                  <td style={{ padding: '10px 8px' }}>
                    <button onClick={() => toggleAdventureFlag(w, 'is_godot_enabled')} disabled={savingAdvId === w.id} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: w.is_godot_enabled ? '#e0f2fe' : '#f1f5f9', color: w.is_godot_enabled ? '#0369a1' : '#64748b' }}>
                      {w.is_godot_enabled ? 'Godot On' : 'Godot Off'}
                    </button>
                  </td>
                  <td style={{ padding: '10px 8px', display: 'flex', gap: '6px' }}>
                    <button onClick={() => setPreviewingAdv(w)} style={{ padding: '4px 10px', borderRadius: '6px', background: '#eff6ff', color: '#1d4ed8', border: '1px solid #bfdbfe', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600 }}>
                      Preview
                    </button>
                    <button onClick={() => setEditingAdv({ ...w })} style={{ padding: '4px 10px', borderRadius: '6px', background: '#ffffff', color: '#0f172a', border: '1px solid #cbd5e1', cursor: 'pointer', fontSize: '11.5px' }}>
                      Edit
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

      {/* Godot Adventure Preview Modal (Thumbnail + Scene Info + Live 3D WebGL Iframe) */}
      <KidsModal
        open={!!previewingAdv}
        onClose={() => setPreviewingAdv(null)}
        title={previewingAdv ? `${previewingAdv.emoji || '🌍'} ${previewingAdv.title} — Godot Scene Preview` : 'Preview'}
        maxWidth="760px"
      >
        {previewingAdv && (
          <div style={{ display: 'grid', gap: '12px', fontSize: '13px', color: '#334155' }}>
            <div style={{ display: 'flex', gap: '12px', alignItems: 'center', background: '#f8fafc', padding: '10px 12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
              {previewingAdv.thumbnail_url ? (
                <img src={previewingAdv.thumbnail_url} alt={previewingAdv.title} style={{ width: '72px', height: '72px', borderRadius: '10px', objectFit: 'cover' }} />
              ) : (
                <div style={{ width: '72px', height: '72px', borderRadius: '10px', background: '#e2e8f0', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '30px' }}>
                  {previewingAdv.emoji || '🌍'}
                </div>
              )}
              <div>
                <div style={{ fontWeight: 700, fontSize: '15px', color: '#0f172a' }}>{previewingAdv.title}</div>
                <div style={{ fontSize: '12px', color: '#64748b', marginTop: '2px' }}>
                  World ID: <code>{previewingAdv.id}</code> • Godot 3D: <strong>{previewingAdv.is_godot_enabled ? 'ON' : 'OFF'}</strong>
                </div>
                <div style={{ marginTop: '4px' }}>{previewingAdv.description}</div>
              </div>
            </div>

            <div style={{ border: '1px solid #cbd5e1', borderRadius: '10px', overflow: 'hidden', background: '#0f172a', minHeight: '180px', display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', color: '#e2e8f0', padding: '20px', textAlign: 'center' }}>
              <div style={{ fontSize: '36px', marginBottom: '8px' }}>{previewingAdv.emoji || '🌍'}</div>
              <div style={{ fontWeight: 700, fontSize: '15px', color: '#ffffff' }}>3D Scene: {previewingAdv.title}</div>
              <div style={{ fontSize: '12px', color: '#94a3b8', marginTop: '4px' }}>
                Godot Web (HTML5/WASM) export not found at <code>admin_puruva/public/godot/index.html</code>.
              </div>
              <div style={{ fontSize: '11.5px', color: '#64748b', marginTop: '6px' }}>
                Export Godot Web preset into <code>admin_puruva/public/godot/</code> to enable live 3D interactive preview here.
              </div>
            </div>
          </div>
        )}
      </KidsModal>
      </div>
      )}

      {activeTab === 'sessions' && (
      <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '20px', color: '#0f172a', boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)' }}>
        <h3 style={{ margin: '0 0 12px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
          <BookOpen size={18} color="#d97706" />
          Child Learning Progress Lookup (PostgreSQL)
        </h3>
        <form onSubmit={fetchChildProgress} style={{ display: 'flex', gap: '10px', marginBottom: '14px' }}>
          <input
            type="text"
            value={userIdInput}
            onChange={(e) => setUserIdInput(e.target.value)}
            placeholder="Enter Child User UUID..."
            style={{ flex: 1, padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#ffffff', color: '#0f172a', fontSize: '13px' }}
          />
          <button type="submit" disabled={loading} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '10px 16px', borderRadius: '8px' }}>
            <Search size={14} />
            {loading ? 'Loading...' : 'Fetch Progress'}
          </button>
        </form>
        {error && <div style={{ color: '#dc2626', fontSize: '13px' }}>{error}</div>}
        {progress && (
          <div style={{ padding: '14px', borderRadius: '10px', background: '#f8fafc', border: '1px solid #e2e8f0', display: 'flex', gap: '24px', flexWrap: 'wrap' }}>
            <div><span style={{ color: '#64748b', fontSize: '12px' }}>Stars:</span> <strong style={{ color: '#d97706' }}><Star size={13} style={{ verticalAlign: 'middle' }} /> {progress.total_stars ?? 0}</strong></div>
            <div><span style={{ color: '#64748b', fontSize: '12px' }}>Level:</span> <strong>{progress.current_level ?? 1}</strong></div>
            <div><span style={{ color: '#64748b', fontSize: '12px' }}>Age Group:</span> <strong>{progress.age_group ?? '5-8'}</strong></div>
            <div><span style={{ color: '#64748b', fontSize: '12px' }}>Favorite World:</span> <strong>{progress.favorite_world ?? 'zoo'}</strong></div>
            <div><span style={{ color: '#64748b', fontSize: '12px' }}>Next Recommendation:</span> <strong>{progress.next_recommendation || 'zoo_lion_safari'}</strong></div>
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
          heading="Moral & Interactive Stories (Screen-Wise)"
          icon={<BookOpen size={18} color="#34d399" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'alphabet' && (
        <KidsResourceManager
          activeTypes={['alphabet']}
          heading="Screen-Wise ABC (Alphabets A-Z)"
          icon={<Sparkles size={18} color="#6366f1" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'varnamala' && (
        <KidsResourceManager
          activeTypes={['varnamala']}
          heading="Screen-Wise हिंदी वर्णमाला (Varnamala)"
          icon={<Sparkles size={18} color="#f59e0b" />}
          onVersionChange={setContentSyncVersion}
          ageGroups={ageGroups}
          onAgeGroupsChanged={loadAgeGroups}
        />
      )}

      {activeTab === 'counting' && (
        <KidsResourceManager
          activeTypes={['counting']}
          heading="Screen-Wise 123 (Counting 1-100)"
          icon={<Sparkles size={18} color="#10b981" />}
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

      {activeTab === 'ai_models' && (
        <AiProviderPoolManager />
      )}

      {activeTab === 'creator' && (
      <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '20px', color: '#0f172a', boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)' }}>
        <h3 style={{ margin: '0 0 12px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
          <Sparkles size={18} color="#7c3aed" />
          AI Adventure Creator Studio (Manifest &amp; Asset Audit)
        </h3>
        <form onSubmit={generateAdventureManifest} style={{ display: 'flex', gap: '10px', flexWrap: 'wrap', marginBottom: '12px' }}>
          <input value={advIdInput} onChange={(e) => setAdvIdInput(e.target.value)} placeholder="adventure_id" style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#ffffff', color: '#0f172a', fontSize: '13px' }} />
          <input value={advTitleInput} onChange={(e) => setAdvTitleInput(e.target.value)} placeholder="Adventure Title" style={{ flex: 1, minWidth: '180px', padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#ffffff', color: '#0f172a', fontSize: '13px' }} />
          <select value={advAgeBand} onChange={(e) => setAdvAgeBand(e.target.value)} style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#ffffff', color: '#0f172a', fontSize: '13px' }}>
            <option value="3-5">Age 3-5</option>
            <option value="5-8">Age 5-8</option>
            <option value="9-12">Age 9-12</option>
          </select>
          <select value={advEnv} onChange={(e) => setAdvEnv(e.target.value)} style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#ffffff', color: '#0f172a', fontSize: '13px' }}>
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
          <div style={{ padding: '12px', borderRadius: '10px', background: '#f8fafc', border: '1px solid #e2e8f0', fontSize: '12.5px', color: '#334155' }}>
            <div><strong>{createdManifest.manifest.title}</strong> ({createdManifest.manifest.story?.chapters?.length || 0} chapters) • Scene: <code>{createdManifest.manifest.world?.scene}</code></div>
            <div style={{ marginTop: '6px', color: '#059669' }}>Verified Present Assets: {(createdManifest.asset_audit?.present || []).join(', ')}</div>
          </div>
        )}
      </div>
      )}
    </div>
  );
}

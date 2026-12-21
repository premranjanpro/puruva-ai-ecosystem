import React, { useState, useEffect, useRef, useCallback } from 'react';
import { Sparkles, Shield, BookOpen, Globe, Star, Search, MessageSquare, RefreshCw, Mic, MessageCircle, ArrowUp, ArrowDown, Save, CheckCircle2, XCircle, Plus, HelpCircle, Puzzle, Gift, Bell } from 'lucide-react';
import KidsResourceManager from './KidsResourceManager';
import KidsNotificationsManager from './KidsNotificationsManager';
import { AI_BRAIN_URL } from '../api/client';
import KidsAppControlPanel from './KidsAppControlPanel';
import AiProviderPoolManager from './AiProviderPoolManager';
import KidsModal from './KidsModal';
import DrawingStudioPage from './kids/DrawingStudioPage';
import StoriesScenesPage from './kids/StoriesScenesPage';
import MysteryBoxesPage from './kids/MysteryBoxesPage';
import { GenericTypedStudyPage, KeywordRouterPage } from './kids/TypedStudyPages';
import TelemetryDetailsModal from './kids/TelemetryDetailsModal';
import TimelineCardPreview from './kids/TimelineCardPreview';
import TimelineComposer from './kids/TimelineComposer';
import RagCacheActionModal from './kids/RagCacheActionModal';
import GreetingsPage from './kids/GreetingsPage';
import { subscribeKidsTimeline } from '../api/kidsSignalR';

const STUDY_MENU_ITEMS = [
  { id: 'greetings', label: 'Greetings & Openers (100+)', icon: '👋' },
  { id: 'mystery_box', label: 'Mystery Box', icon: '🎁' },
  { id: 'drawings', label: 'Drawing Studio (100+)', icon: '🎨' },
  { id: 'stories', label: 'Stories & Scenes', icon: '📖' },
  { id: 'quizzes', label: 'All Quizzes', icon: '❓' },
  { id: 'true_false', label: 'True / False', icon: '⚖️' },
  { id: 'puzzles', label: 'Puzzles', icon: '🧩' },
  { id: 'habits', label: 'Good & Bad Habits', icon: '🌟' },
  { id: 'alphabets', label: 'ABC (Alphabets)', icon: '🔤' },
  { id: 'varnamala', label: 'वर्णमाला (52)', icon: '🕉️' },
  { id: 'counting', label: 'Counting (1–100)', icon: '🔢' },
  { id: 'maths_tables', label: 'Maths Tables (1–20)', icon: '🧮' },
  { id: 'calendar', label: 'Weekdays & Months', icon: '📅' },
  { id: 'clock', label: 'Clock & Time', icon: '🕰️' },
  { id: 'curiosity', label: 'Curiosity & Riddles', icon: '🔬' },
  { id: 'rhymes', label: 'Rhymes & Poems (100)', icon: '🎵' },
  { id: 'places', label: 'Places & Safari (62)', icon: '🏛️' },
  { id: 'reading', label: 'Phonics & Reading', icon: '📚' },
  { id: 'quotes', label: '365 Daily Quotes', icon: '💬' },
  { id: 'media', label: 'Videos & Instruments', icon: '🎬' },
];

const ADMIN_TABS = [
  { id: 'worlds', label: 'Adventure Worlds', icon: '🌍' },
  { id: 'study_hub', label: 'Study Materials', icon: '📚' },
  { id: 'keywords', label: 'Keyword Router', icon: '🔑' },
  { id: 'ai_models', label: 'AI Models & TTS/STT', icon: '⚙️' },
  { id: 'creator', label: 'AI Creator', icon: '✨' },
];

export default function PuruvaKidsAdmin({ routeSubTab = '' }) {
  const mapSubTabToAdminTab = (sub) => {
    if (sub === 'progress') return 'sessions';
    if (sub === 'notifications') return 'notifications';
    if (sub === 'study_materials') return 'study_hub';
    return 'control';
  };
  const [activeTab, setActiveTab] = useState(() => mapSubTabToAdminTab(routeSubTab));
  const [activeStudyDomain, setActiveStudyDomain] = useState(() => {
    const m = window.location.hash.match(/study_materials\/([a-z0-9_]+)/i);
    return m ? m[1] : 'greetings';
  });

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
  const [evalMap, setEvalMap] = useState({});
  useEffect(() => {
    fetch('/api/admin/evaluations?range=all')
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        if (d && Array.isArray(d.items)) {
          const m = {};
          for (const it of d.items) {
            if (it.callSessionId) m[it.callSessionId] = it;
          }
          setEvalMap(m);
        }
      })
      .catch(() => {});
  }, []);
  const [sessionDateFilter, setSessionDateFilter] = useState('7d');
  const [sessionsLoading, setSessionsLoading] = useState(false);
  const [selectedSession, setSelectedSession] = useState(null);
  const [inspectingMsg, setInspectingMsg] = useState(null);
  const [ragCacheModal, setRagCacheModal] = useState(null);
  const [msgFilter, setMsgFilter] = useState('all');
  const [msgSearch, setMsgSearch] = useState('');
  const [copiedTrace, setCopiedTrace] = useState(false);
  const [ragStats, setRagStats] = useState({ total: 0 });
  const [cacheStats, setCacheStats] = useState({ total_entries: 0, total_hits: 0, entries: [] });
  const [govModalOpen, setGovModalOpen] = useState(false);
  const [govTab, setGovTab] = useState('cache');
  const [ctxFlags, setCtxFlags] = useState({ ctx_tool_select: 'on', ctx_memory: 'on', ctx_answer_cache: 'shadow' });
  const [childMemories, setChildMemories] = useState([]);
  const [memoryUserId, setMemoryUserId] = useState('');
  const [auditLogs, setAuditLogs] = useState([]);

  const loadGovernanceData = async (uid) => {
    try {
      const [cRes, fRes, aRes] = await Promise.all([
        fetch('/api/admin/ai-cache'),
        fetch('/api/admin/context-flags'),
        fetch('/api/admin/audit-logs?limit=40'),
      ]);
      if (cRes.ok) setCacheStats(await cRes.json());
      if (fRes.ok) {
        const fd = await fRes.json();
        if (fd.flags) setCtxFlags(fd.flags);
      }
      if (aRes.ok) {
        const ad = await aRes.json();
        setAuditLogs(ad.logs || []);
      }
      const targetUid = uid || memoryUserId || selectedSession?.user_id || '';
      if (targetUid) {
        setMemoryUserId(targetUid);
        const mRes = await fetch(`/api/admin/kids/memories/${encodeURIComponent(targetUid)}`);
        if (mRes.ok) {
          const md = await mRes.json();
          setChildMemories(md.memories || []);
        }
      }
    } catch {}
  };

  useEffect(() => {
    fetch('/api/kids/rag/stats').then((r) => (r.ok ? r.json() : null)).then((d) => { if (d) setRagStats(d); }).catch(() => {});
    fetch('/api/admin/ai-cache').then((r) => (r.ok ? r.json() : null)).then((d) => { if (d) setCacheStats(d); }).catch(() => {});
  }, []);
  const [showMsgSuggestion, setShowMsgSuggestion] = useState(false);
  const [messages, setMessages] = useState([]);
  const [messagesLoading, setMessagesLoading] = useState(false);
  const [hasMoreMsgs, setHasMoreMsgs] = useState(false);
  const [nextCursor, setNextCursor] = useState(null);
  const [loadingMoreMsgs, setLoadingMoreMsgs] = useState(false);
  const [sourceFilter, setSourceFilter] = useState('all');
  const [clearingAll, setClearingAll] = useState(false);
  const [previewImage, setPreviewImage] = useState(null);
  const [deletingSessionKey, setDeletingSessionKey] = useState('');
  const [deletingMsgId, setDeletingMsgId] = useState('');
  const [liveStatus, setLiveStatus] = useState('connecting');
  const [unseenLiveCount, setUnseenLiveCount] = useState(0);

  const selectedSessionRef = useRef(null);
  const sourceFilterRef = useRef('all');
  const timelineScrollRef = useRef(null);
  const messagesEndRef = useRef(null);

  useEffect(() => {
    selectedSessionRef.current = selectedSession;
  }, [selectedSession]);

  useEffect(() => {
    sourceFilterRef.current = sourceFilter;
  }, [sourceFilter]);

  const scrollTimelineToBottom = useCallback((behavior = 'smooth') => {
    requestAnimationFrame(() => {
      const el = timelineScrollRef.current;
      if (el) {
        el.scrollTo({ top: el.scrollHeight, behavior });
      }
      setUnseenLiveCount(0);
    });
  }, []);

  const msgMatchesSource = (m, src) => {
    if (!src || src === 'all') return true;
    if (src === 'voice') return m.source === 'voice' || Boolean(m.call_session_id);
    if (src === 'chat') return m.source === 'chat';
    if (src === 'admin') return m.source === 'admin';
    if (src === 'cards') return ['study_card', 'bottom_sheet', 'quiz_question', 'quiz_answer', 'mystery_box', 'reward_stars', 'greeting'].includes(m.msg_type);
    if (src === 'media') return ['drawing_submission', 'story_card', 'image'].includes(m.msg_type);
    return true;
  };

  const applyIncomingLiveMessage = useCallback((msg) => {
    if (!msg?.id) return;
    const msgUid = String(msg.user_id || '').toLowerCase();
    const curSess = selectedSessionRef.current;
    const curUid = String(curSess?.user_id || '').toLowerCase();
    const isForActive = curUid && msgUid && curUid === msgUid;

    let inserted = false;
    if (isForActive && msgMatchesSource(msg, sourceFilterRef.current)) {
      setMessages((prev) => {
        const idx = prev.findIndex((x) => String(x.id) === String(msg.id));
        if (idx >= 0) {
          const copy = [...prev];
          copy[idx] = { ...copy[idx], ...msg };
          return copy;
        }
        inserted = true;
        return [...prev, msg];
      });
    }

    if (msgUid) {
      setSessions((prev) => {
        const key = `user_${msgUid}`;
        const exists = prev.some((s) => String(s.session_key).toLowerCase() === key);
        if (!exists) return prev;
        return prev
          .map((s) => {
            if (String(s.session_key).toLowerCase() !== key) return s;
            const isVoice = msg.source === 'voice' || Boolean(msg.call_session_id);
            const isChat = msg.source === 'chat';
            const isCard = ['study_card', 'bottom_sheet', 'quiz_question', 'quiz_answer', 'mystery_box', 'reward_stars', 'greeting'].includes(msg.msg_type);
            const isMedia = ['drawing_submission', 'story_card', 'image'].includes(msg.msg_type);
            return {
              ...s,
              last_activity: msg.created_at || new Date().toISOString(),
              message_count: Number(s.message_count || 0) + 1,
              voice_count: Number(s.voice_count || 0) + (isVoice ? 1 : 0),
              chat_count: Number(s.chat_count || 0) + (isChat ? 1 : 0),
              cards_count: Number(s.cards_count || 0) + (isCard ? 1 : 0),
              media_count: Number(s.media_count || 0) + (isMedia ? 1 : 0),
            };
          })
          .sort((a, b) => new Date(b.last_activity || 0) - new Date(a.last_activity || 0));
      });
    }

    if (isForActive) {
      requestAnimationFrame(() => {
        const el = timelineScrollRef.current;
        if (!el) return;
        const nearBottom = el.scrollHeight - el.scrollTop - el.clientHeight < 150;
        if (nearBottom) {
          el.scrollTo({ top: el.scrollHeight, behavior: 'smooth' });
          setUnseenLiveCount(0);
        } else if (inserted) {
          setUnseenLiveCount((n) => n + 1);
        }
      });
    }
  }, []);

  useEffect(() => {
    const unsub = subscribeKidsTimeline((evType, payload) => {
      if (evType === 'state') {
        setLiveStatus(payload);
      } else if (evType === 'message' && payload) {
        applyIncomingLiveMessage(payload);
      }
    });
    return unsub;
  }, [applyIncomingLiveMessage]);

  // Lightweight fallback tail-sync if SignalR WebSocket is temporarily disconnected
  const latestMsgTsRef = useRef(null);
  useEffect(() => {
    if (messages.length > 0) {
      latestMsgTsRef.current = messages[messages.length - 1]?.created_at || null;
    } else {
      latestMsgTsRef.current = null;
    }
  }, [messages]);

  useEffect(() => {
    if (liveStatus === 'connected') return;
    const id = setInterval(async () => {
      const sess = selectedSessionRef.current;
      if (!sess?.session_key || !latestMsgTsRef.current) return;
      try {
        const res = await fetch(
          `/api/admin/kids/sessions/${encodeURIComponent(sess.session_key)}/messages?limit=30&after=${encodeURIComponent(latestMsgTsRef.current)}&source=${encodeURIComponent(sourceFilterRef.current)}`
        );
        if (res.ok) {
          const data = await res.json();
          for (const m of data.messages || []) {
            applyIncomingLiveMessage(m);
          }
        }
      } catch {
        // ignore transient errors
      }
    }, 5000);
    return () => clearInterval(id);
  }, [liveStatus, applyIncomingLiveMessage]);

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
      const res = await fetch(`${AI_BRAIN_URL}/adventure/create`, {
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

  const loadSessions = async (filterOverride) => {
    setSessionsLoading(true);
    try {
      const f = filterOverride ?? sessionDateFilter;
      const days = f === 'today' ? 1 : f === '7d' ? 7 : f === 'month' ? 30 : 0;
      const res = await fetch(`/api/admin/kids/sessions?days=${days}&limit=100`);
      if (res.ok) {
        const data = await res.json();
        const list = data.sessions || [];
        setSessions(list);
        if (list.length > 0 && !selectedSession) {
          selectSession(list[0]);
        } else if (selectedSession) {
          const updatedSel = list.find((x) => x.session_key === selectedSession.session_key);
          if (updatedSel) {
            selectSession(updatedSel);
          }
        }
      }
    } catch {
      // ignore transient network errors
    } finally {
      setSessionsLoading(false);
    }
  };

  const selectSession = async (session, srcOverride) => {
    setSelectedSession(session);
    if (session?.user_id) {
      setUserIdInput(String(session.user_id));
    }
    setMessagesLoading(true);
    setHasMoreMsgs(false);
    setNextCursor(null);
    const src = srcOverride ?? sourceFilter;
    try {
      const res = await fetch(
        `/api/admin/kids/sessions/${encodeURIComponent(session.session_key)}/messages?limit=40&source=${encodeURIComponent(src)}`
      );
      if (res.ok) {
        const data = await res.json();
        setMessages(data.messages || []);
        setHasMoreMsgs(Boolean(data.hasMore));
        setNextCursor(data.nextCursor || null);
        setUnseenLiveCount(0);
        scrollTimelineToBottom('auto');
      } else {
        setMessages([]);
      }
    } catch {
      setMessages([]);
    } finally {
      setMessagesLoading(false);
    }
  };

  const loadOlderMessages = async () => {
    if (!selectedSession || !hasMoreMsgs || !nextCursor || loadingMoreMsgs) return;
    setLoadingMoreMsgs(true);
    try {
      const res = await fetch(
        `/api/admin/kids/sessions/${encodeURIComponent(selectedSession.session_key)}/messages?limit=40&before=${encodeURIComponent(nextCursor)}&source=${encodeURIComponent(sourceFilter)}`
      );
      if (res.ok) {
        const data = await res.json();
        const older = data.messages || [];
        setMessages((prev) => [...older, ...prev]);
        setHasMoreMsgs(Boolean(data.hasMore));
        setNextCursor(data.nextCursor || null);
      }
    } catch {
      // ignore
    } finally {
      setLoadingMoreMsgs(false);
    }
  };

  const clearAllKidsSessions = async () => {
    if (clearingAll) return;
    if (!window.confirm('Clear ALL Kids test sessions, chat messages, voice transcripts, and drawings?')) return;
    setClearingAll(true);
    setError('');
    try {
      const res = await fetch('/api/admin/kids/sessions/clear-all', { method: 'DELETE' });
      if (!res.ok) {
        setError(`Failed to clear sessions (${res.status})`);
        return;
      }
      setSessions([]);
      setSelectedSession(null);
      setMessages([]);
      setHasMoreMsgs(false);
      setNextCursor(null);
      setInspectingMsg(null);
    } catch (err) {
      setError(`Failed to clear sessions: ${err?.message || 'Network error'}`);
    } finally {
      setClearingAll(false);
    }
  };

  const deleteSession = async (sessionKey) => {
    if (!sessionKey || deletingSessionKey) return;
    if (!window.confirm('Permanently delete this entire session and all its chat messages?')) return;
    setDeletingSessionKey(sessionKey);
    setError('');
    try {
      const res = await fetch(`/api/admin/kids/sessions/${encodeURIComponent(sessionKey)}`, { method: 'DELETE' });
      if (!res.ok) {
        const errText = await res.text().catch(() => '');
        setError(`Failed to delete session (${res.status})${errText ? `: ${errText}` : ''}`);
        return;
      }
      setSessions((prev) => prev.filter((x) => x.session_key !== sessionKey));
      if (selectedSession?.session_key === sessionKey) {
        setSelectedSession(null);
        setMessages([]);
        setInspectingMsg(null);
      }
    } catch (err) {
      setError(`Failed to delete session: ${err?.message || 'Network error'}`);
    } finally {
      setDeletingSessionKey('');
    }
  };

  const deleteMessage = async (msg) => {
    const msgId = msg?.id;
    if (!msgId || deletingMsgId) return;
    if (!window.confirm('Permanently delete this message line from the database?')) return;
    setDeletingMsgId(String(msgId));
    setError('');
    try {
      const res = await fetch(`/api/admin/kids/messages/${encodeURIComponent(msgId)}`, { method: 'DELETE' });
      if (!res.ok) {
        const errText = await res.text().catch(() => '');
        setError(`Failed to delete message (${res.status})${errText ? `: ${errText}` : ''}`);
        return;
      }
      setMessages((prev) => prev.filter((x) => x.id !== msgId));
      if (inspectingMsg?.id === msgId) {
        setInspectingMsg(null);
      }
      if (selectedSession?.session_key) {
        const targetKey = selectedSession.session_key;
        setSessions((prev) =>
          prev.map((s) =>
            s.session_key === targetKey
              ? { ...s, message_count: Math.max(0, Number(s.message_count || 0) - 1) }
              : s
          )
        );
        setSelectedSession((prev) =>
          prev && prev.session_key === targetKey
            ? { ...prev, message_count: Math.max(0, Number(prev.message_count || 0) - 1) }
            : prev
        );
      }
    } catch (err) {
      setError(`Failed to delete message: ${err?.message || 'Network error'}`);
    } finally {
      setDeletingMsgId('');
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

  const isProgressFull = routeSubTab === 'progress';

  return (
    <div style={{
      padding: isProgressFull ? 0 : '20px 24px 40px',
      maxWidth: isProgressFull ? '100%' : '1360px',
      margin: isProgressFull ? 0 : '0 auto',
      height: isProgressFull ? 'calc(100vh - 56px)' : undefined,
      display: isProgressFull ? 'flex' : undefined,
      flexDirection: isProgressFull ? 'column' : undefined,
      overflow: isProgressFull ? 'hidden' : undefined,
      color: '#0f172a',
    }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: isProgressFull ? 0 : '20px', flexWrap: 'wrap', gap: '8px', padding: isProgressFull ? '6px 12px' : '0 0 14px 0', borderBottom: '1px solid #e2e8f0', background: isProgressFull ? '#f8fafc' : undefined }}>
        {!isProgressFull && (
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
          <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '22px', color: '#0f172a' }}>
            <Sparkles size={22} color="#d97706" />
            Puruva Kids Admin Workspace
          </h2>
          <p style={{ margin: 0, color: '#475569', fontSize: '13px' }}>
            Session-Wise Kids Conversations • Unified Persona: <code style={{ color: '#2563eb' }}>persona_role_kids_learning</code> • Strict <code style={{ color: '#2563eb' }}>app_type = puruva_kids</code>
          </p>
        </div>
        )}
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
              onClick={() => setRagCacheModal('reindex')}
              style={{ border: '1px solid #93c5fd', background: '#fff', color: '#1d4ed8', borderRadius: '6px', padding: '2px 7px', fontSize: '11px', fontWeight: 700, cursor: 'pointer' }}
            >
              ↻ Re-index
            </button>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: '#fefce8', border: '1px solid #fde68a', padding: '7px 12px', borderRadius: '10px', fontSize: '12px', color: '#854d0e', fontWeight: 700 }}>
            <span>⚡ Cache: {cacheStats?.total_entries ?? 0} ({cacheStats?.total_hits ?? 0} hits)</span>
            <button
              type="button"
              onClick={() => setRagCacheModal('manage')}
              style={{ border: '1px solid #fcd34d', background: '#fff', color: '#854d0e', borderRadius: '6px', padding: '2px 7px', fontSize: '11px', fontWeight: 700, cursor: 'pointer' }}
            >
              Manage
            </button>
            <button
              type="button"
              onClick={() => setRagCacheModal('flush')}
              style={{ border: '1px solid #fcd34d', background: '#fff', color: '#854d0e', borderRadius: '6px', padding: '2px 7px', fontSize: '11px', fontWeight: 700, cursor: 'pointer' }}
            >
              Flush
            </button>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: '#ecfdf5', border: '1px solid #a7f3d0', padding: '6px 12px', borderRadius: '10px', fontSize: '12px', color: '#047857', fontWeight: 600 }}>
            <Shield size={15} />
            Adult Personas, Wallet &amp; Host Calling Blocked
          </div>
          {isProgressFull && (
            <>
              <input
                type="text"
                value={userIdInput}
                onChange={(e) => setUserIdInput(e.target.value)}
                placeholder="Child User UUID..."
                style={{ padding: '6px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', color: '#0f172a', fontSize: '12px', width: '160px' }}
              />
              <button
                type="button"
                onClick={fetchChildProgress}
                style={{ padding: '6px 12px', borderRadius: '8px', border: 'none', background: '#0f766e', color: '#fff', fontSize: '12px', fontWeight: 600, cursor: 'pointer' }}
              >
                Fetch Progress
              </button>
              <select
                value={sessionDateFilter}
                onChange={(e) => {
                  const v = e.target.value;
                  setSessionDateFilter(v);
                  loadKidsSessions(v);
                }}
                style={{ padding: '6px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', color: '#0f172a', fontSize: '12px', width: '120px' }}
              >
                <option value="today">Today</option>
                <option value="7d">Last 7 Days</option>
                <option value="30d">Last 30 Days</option>
                <option value="all">All Time</option>
              </select>
              <button
                type="button"
                onClick={() => loadKidsSessions()}
                style={{ display: 'inline-flex', alignItems: 'center', gap: '5px', padding: '6px 12px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '12px', fontWeight: 600, cursor: 'pointer' }}
              >
                <RefreshCw size={13} />
                {sessionsLoading ? 'Refreshing...' : 'Refresh'}
              </button>
            </>
          )}
        </div>
      </div>

      {/* Top Workspace Tabs when on #/puruva_kids/study_materials */}
      {routeSubTab === 'study_materials' && (
      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', alignItems: 'center', marginBottom: '20px', padding: '6px', background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', boxShadow: '0 1px 2px rgba(15, 23, 42, 0.04)' }}>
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
        <a
          href="#/settings/learning_catalog"
          style={{
            marginLeft: 'auto',
            padding: '8px 14px',
            borderRadius: '8px',
            background: '#eff6ff',
            border: '1px solid #bfdbfe',
            color: '#1d4ed8',
            fontSize: '12.5px',
            fontWeight: 700,
            textDecoration: 'none',
          }}
        >
          🏷️ Master Taxonomy (Subjects/Class/Courses/Tags)
        </a>
      </div>
      )}

      {activeTab === 'control' && (
        <KidsAppControlPanel ageGroups={ageGroups} mode={['users', 'live_call', 'app_control'].includes(routeSubTab) ? routeSubTab : 'all'} />
      )}

      {activeTab === 'sessions' && (
      <div style={{
        background: '#ffffff',
        borderRadius: isProgressFull ? 0 : '12px',
        border: isProgressFull ? 'none' : '1px solid #e2e8f0',
        padding: isProgressFull ? 0 : '20px',
        marginBottom: isProgressFull ? 0 : '24px',
        flex: isProgressFull ? 1 : undefined,
        display: isProgressFull ? 'flex' : undefined,
        flexDirection: isProgressFull ? 'column' : undefined,
        minHeight: isProgressFull ? 0 : undefined,
        color: '#0f172a',
        boxShadow: isProgressFull ? 'none' : '0 1px 3px rgba(15, 23, 42, 0.05)',
      }}>
        <div style={{ display: isProgressFull ? 'none' : 'flex', justifyContent: 'flex-end', alignItems: 'center', marginBottom: isProgressFull ? 0 : '14px', padding: isProgressFull ? '6px 12px' : 0, borderBottom: isProgressFull ? '1px solid #e2e8f0' : 'none', background: isProgressFull ? '#ffffff' : undefined }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <input
              type="text"
              value={userIdInput}
              onChange={(e) => setUserIdInput(e.target.value)}
              placeholder="Child User UUID..."
              style={{ padding: '6px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', color: '#0f172a', fontSize: '12px', width: '180px' }}
            />
            <button
              type="button"
              onClick={fetchChildProgress}
              style={{ padding: '6px 12px', borderRadius: '8px', border: 'none', background: '#0f766e', color: '#fff', fontSize: '12px', fontWeight: 600, cursor: 'pointer' }}
            >
              Fetch Progress
            </button>
            <select
              value={sessionDateFilter}
              onChange={(e) => {
                const v = e.target.value;
                setSessionDateFilter(v);
                loadSessions(v);
              }}
              style={{ padding: '6px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '12px', background: '#fff', color: '#0f172a' }}
            >
              <option value="today">Today</option>
              <option value="7d">Last 7 Days</option>
              <option value="month">This Month</option>
              <option value="all">All Time</option>
            </select>
            <button onClick={() => loadSessions()} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '6px 12px', borderRadius: '8px', fontSize: '12px' }}>
              <RefreshCw size={13} />
              {sessionsLoading ? 'Refreshing...' : 'Refresh'}
            </button>
          </div>
        </div>
        {error && (
          <div style={{ marginBottom: '12px', padding: '8px 12px', borderRadius: '8px', background: '#fef2f2', border: '1px solid #fecaca', color: '#dc2626', fontSize: '12.5px' }}>
            {error}
          </div>
        )}

        <div style={{ display: 'grid', gridTemplateColumns: '320px 1fr', gap: '16px', minHeight: '520px' }}>
          {/* Left: Unified User Timelines */}
          <div style={{ background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0', overflowY: 'auto', minHeight: '520px', maxHeight: '600px', padding: '8px' }}>
            {(() => {
              const now = new Date();
              const filteredSessions = sessions.filter((s) => {
                if (sessionDateFilter === 'all') return true;
                const ts = s.last_activity || s.started_at || s.updated_at || s.created_at;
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
              if (sessions.length === 0) {
                return (
                  <div style={{ padding: '20px', color: '#64748b', fontSize: '13px', textAlign: 'center' }}>
                    No kids AI conversations recorded yet.
                  </div>
                );
              }
              if (filteredSessions.length === 0) {
                return <div style={{ color: '#64748b', fontSize: '13px', padding: '12px' }}>No activity for selected period.</div>;
              }
              return filteredSessions.map((s) => {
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
                      background: active ? '#eef2ff' : '#ffffff',
                      border: active ? '1.5px solid #4f46e5' : '1px solid #e2e8f0',
                      boxShadow: active ? '0 2px 8px rgba(79, 70, 229, 0.14)' : 'none',
                    }}
                  >
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                      <strong style={{ fontSize: '13.5px', color: active ? '#312e81' : '#0f172a' }}>
                        {s.child_name || 'Child'}
                        {s.child_phone && !String(s.child_name || '').includes(s.child_phone) && (
                          <span style={{ fontWeight: 500, fontSize: '11.5px', color: '#64748b', marginLeft: '5px' }}>
                            ({s.child_phone})
                          </span>
                        )}
                      </strong>
                      <span style={{ fontSize: '10.5px', fontWeight: 700, color: '#4f46e5', display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <Mic size={11} />
                        {s.voice_count ?? 0} •
                        <MessageCircle size={11} />
                        {s.chat_count ?? 0}
                      </span>
                    </div>
                    <div style={{ fontSize: '11px', color: '#64748b', marginTop: '3px' }}>
                      Total: {s.message_count} • Cards: {s.cards_count ?? 0} • Art/Story: {s.media_count ?? 0}
                    </div>
                    <div style={{ fontSize: '11px', color: '#475569', marginTop: '4px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                      <span>
                        {s.last_activity ? new Date(s.last_activity).toLocaleString() : ''}
                        {(() => {
                          const ev = evalMap[s.latest_call_session_id || s.session_id || s.id];
                          if (!ev) return null;
                          const bg = ev.overallScore >= 85 ? '#dcfce7' : ev.overallScore >= 60 ? '#fef3c7' : '#fee2e2';
                          const fg = ev.overallScore >= 85 ? '#166534' : ev.overallScore >= 60 ? '#92400e' : '#991b1b';
                          return (
                            <span
                              title={`STT: ${ev.sttScore}% | ToolSync: ${ev.toolSyncScore}% | P95: ${ev.latencyP95Ms}ms | Mismatches: ${ev.mismatchCount}`}
                              style={{ marginLeft: '6px', padding: '1px 6px', borderRadius: '999px', background: bg, color: fg, fontWeight: 700, fontSize: '10.5px' }}
                            >
                              Eval: {ev.overallScore}%
                            </span>
                          );
                        })()}
                      </span>
                      <button
                        type="button"
                        disabled={deletingSessionKey === s.session_key}
                        onClick={(e) => {
                          e.stopPropagation();
                          deleteSession(s.session_key);
                        }}
                        style={{
                          border: '1px solid rgba(239,68,68,0.35)',
                          background: 'rgba(239,68,68,0.12)',
                          color: '#dc2626',
                          borderRadius: '4px',
                          padding: '2px 6px',
                          fontSize: '10.5px',
                          cursor: deletingSessionKey === s.session_key ? 'not-allowed' : 'pointer',
                          fontWeight: 600,
                          opacity: deletingSessionKey === s.session_key ? 0.6 : 1,
                        }}
                      >
                        {deletingSessionKey === s.session_key ? 'Clearing...' : 'Clear'}
                      </button>
                    </div>
                  </div>
                );
              });
            })()}
          </div>

          {/* Right: Fixed Header + Scrollable Transcript + Fixed Composer */}
          <div style={{ position: 'relative', background: '#ffffff', borderRadius: 0, border: '1px solid #e2e8f0', display: 'flex', flexDirection: 'column', height: 'calc(100vh - 110px)', overflow: 'hidden', color: '#0f172a' }}>
            {/* FIXED TOP HEADER (Never scrolls away) */}
            {selectedSession && (
              <div style={{ flexShrink: 0, padding: '10px 14px', background: '#1e293b', borderBottom: '1px solid #334155', zIndex: 10 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px', flexWrap: 'wrap', gap: '8px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '12.5px', color: '#e2e8f0', fontWeight: 700 }}>
                    <span>👤 {selectedSession.child_name || 'Child'}</span>
                    {selectedSession.child_phone && (
                      <span style={{ color: '#94a3b8', fontWeight: 500, fontSize: '11.5px' }}>({selectedSession.child_phone})</span>
                    )}
                    <span style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '5px',
                      padding: '2px 8px',
                      borderRadius: '999px',
                      fontSize: '10.5px',
                      fontWeight: 700,
                      background: liveStatus === 'connected' ? 'rgba(16,185,129,0.16)' : 'rgba(245,158,11,0.16)',
                      color: liveStatus === 'connected' ? '#6ee7b7' : '#fcd34d',
                      border: `1px solid ${liveStatus === 'connected' ? 'rgba(16,185,129,0.38)' : 'rgba(245,158,11,0.38)'}`,
                    }}>
                      <span style={{ width: '6px', height: '6px', borderRadius: '50%', background: liveStatus === 'connected' ? '#10b981' : '#f59e0b' }} />
                      {liveStatus === 'connected' ? 'Live Sync ON' : 'Sync Reconnecting...'}
                    </span>
                  </div>
                  <div style={{ fontSize: '11px', color: '#94a3b8' }}>
                    Showing {messages.length} turns
                  </div>
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', alignItems: 'center' }}>
                  {[
                    ['all', 'All'],
                    ['voice', '🎙️ Voice'],
                    ['chat', '💬 Chat'],
                    ['cards', '📱 Cards & Sheets'],
                    ['media', '🎨 Art & Stories'],
                    ['admin', '👨‍🏫 Admin'],
                  ].map(([val, lbl]) => (
                    <button
                      key={val}
                      type="button"
                      onClick={() => {
                        setSourceFilter(val);
                        selectSession(selectedSession, val);
                      }}
                      style={{
                        padding: '4px 9px',
                        borderRadius: '6px',
                        border: '1px solid #334155',
                        background: sourceFilter === val ? '#7c3aed' : '#1e293b',
                        color: '#f8fafc',
                        fontSize: '11px',
                        fontWeight: 600,
                        cursor: 'pointer',
                      }}
                    >
                      {lbl}
                    </button>
                  ))}
                  {(() => {
                    const isLlmMsg = (m) => {
                      const task = m.agent_task || '';
                      const isCache = Boolean(m.cache_hit || task === 'text_chat_cache_hit');
                      const isLocal = ['local_greeting', 'inactivity_nudge', 'direct_tts', 'voice_control', 'text_chat_fallback', 'safety_blocked', 'admin_push'].includes(task);
                      return m.role !== 'user' && !isCache && !isLocal && (Number(m.input_tokens || 0) + Number(m.output_tokens || 0) > 0);
                    };
                    const isCacheMsg = (m) => Boolean(m.cache_hit || m.agent_task === 'text_chat_cache_hit');
                    const counts = {
                      all: messages.length,
                      llm: messages.filter(isLlmMsg).length,
                      cache: messages.filter(isCacheMsg).length,
                      tool: messages.filter((m) => m.tool_name && m.tool_name !== 'none').length,
                      rag: messages.filter((m) => m.rag_used).length,
                    };
                    return [
                      ['all', `All Turns (${counts.all})`],
                      ['llm', `🤖 LLM (${counts.llm})`],
                      ['cache', `⚡ Cache (${counts.cache})`],
                      ['tool', `🔧 Tool (${counts.tool})`],
                      ['rag', `📚 RAG (${counts.rag})`],
                    ].map(([f, lbl]) => (
                      <button
                        key={f}
                        type="button"
                        onClick={() => setMsgFilter(f)}
                        style={{
                          padding: '4px 9px',
                          borderRadius: '6px',
                          border: '1px solid #334155',
                          background: msgFilter === f ? (f === 'cache' ? '#d97706' : f === 'llm' ? '#7c3aed' : '#2563eb') : '#1e293b',
                          color: '#f8fafc',
                          fontSize: '11px',
                          fontWeight: 600,
                          cursor: 'pointer',
                        }}
                      >
                        {lbl}
                      </button>
                    ));
                  })()}
                  <input
                    type="text"
                    value={msgSearch}
                    onChange={(e) => setMsgSearch(e.target.value)}
                    placeholder="Search message, tool, task..."
                    style={{ flex: 1, minWidth: '150px', padding: '5px 10px', borderRadius: '6px', border: '1px solid #334155', background: '#1e293b', color: '#f8fafc', fontSize: '12px' }}
                  />
                </div>
              </div>
            )}

            {/* SCROLLABLE MIDDLE CHAT FEED ONLY */}
            <div ref={timelineScrollRef} style={{ flex: 1, overflowY: 'auto', minHeight: 0, padding: '14px' }}>
              {!selectedSession && (
                <div style={{ color: '#64748b', fontSize: '13px' }}>Select a child on the left to inspect conversation &amp; chat live.</div>
              )}
              {selectedSession && messagesLoading && (
                <div style={{ color: '#94a3b8', fontSize: '13px' }}>Loading conversation transcript...</div>
              )}
              {selectedSession && !messagesLoading && messages.length === 0 && (
                <div style={{ color: '#64748b', fontSize: '13px' }}>No messages saved for this session yet. Send a message or study card below!</div>
              )}
            {selectedSession && !messagesLoading && hasMoreMsgs && (
              <div style={{ textAlign: 'center', marginBottom: '12px' }}>
                <button
                  type="button"
                  disabled={loadingMoreMsgs}
                  onClick={loadOlderMessages}
                  style={{
                    padding: '5px 14px',
                    borderRadius: '999px',
                    border: '1px solid #334155',
                    background: '#1e293b',
                    color: '#93c5fd',
                    fontSize: '12px',
                    fontWeight: 600,
                    cursor: loadingMoreMsgs ? 'not-allowed' : 'pointer',
                  }}
                >
                  {loadingMoreMsgs ? 'Loading older messages...' : '⬆ Load Older Messages'}
                </button>
              </div>
            )}
            {!messagesLoading && messages.filter((m) => {
              const task = m.agent_task || '';
              const isCache = Boolean(m.cache_hit || task === 'text_chat_cache_hit');
              const isLocal = ['local_greeting', 'inactivity_nudge', 'direct_tts', 'voice_control', 'text_chat_fallback', 'safety_blocked'].includes(task);
              const isLlm = m.role !== 'user' && !isCache && !isLocal && (Number(m.input_tokens || 0) + Number(m.output_tokens || 0) > 0);
              if (msgFilter === 'llm' && !isLlm) return false;
              if (msgFilter === 'cache' && !isCache) return false;
              if (msgFilter === 'tool' && (!m.tool_name || m.tool_name === 'none')) return false;
              if (msgFilter === 'rag' && !m.rag_used) return false;
              if (msgSearch.trim()) {
                const q = msgSearch.trim().toLowerCase();
                const hay = `${m.content || ''} ${m.tool_name || ''} ${m.agent_task || ''}`.toLowerCase();
                if (!hay.includes(q)) return false;
              }
              return true;
            }).map((m, idx) => {
              const isKid = m.role === 'user';
              const task = m.agent_task || '';
              const isLocalNonLlm = !isKid && ['local_greeting', 'inactivity_nudge', 'direct_tts', 'voice_control'].includes(task);
              const isCacheHit = Boolean(m.cache_hit || task === 'text_chat_cache_hit');
              const isFallback = task === 'text_chat_fallback';
              const realTotalTok = Number(m.input_tokens || 0) + Number(m.output_tokens || 0);
              const badgeLabel = isKid
                ? null
                : isLocalNonLlm
                  ? (task === 'local_greeting' ? '👋 Local Greeting (No LLM • 0 tok)' : task === 'inactivity_nudge' ? '⏱️ Nudge (Direct TTS • 0 tok)' : '🔊 Direct TTS (No LLM)')
                  : isCacheHit
                    ? '⚡ Cache Hit (0 LLM tok)'
                    : isFallback
                      ? '🛡️ Fallback (0 LLM tok)'
                      : realTotalTok > 0
                        ? `🤖 LLM • ${realTotalTok} tok`
                        : (task === 'safety_blocked' ? '🚫 Blocked Pre-LLM' : null);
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
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: '11px', marginBottom: '4px', color: isKid ? '#7dd3fc' : '#c4b5fd', fontWeight: 700, gap: '8px', flexWrap: 'wrap' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '6px', flexWrap: 'wrap' }}>
                      <span>{isKid ? '👧 Kid Said' : (m.source === 'admin' ? '👨‍🏫 Admin Sent' : '🤖 Puruva AI Replied')}</span>
                      <span style={{
                        padding: '1px 6px',
                        borderRadius: '999px',
                        fontSize: '10px',
                        fontWeight: 700,
                        background: m.source === 'voice' ? 'rgba(16, 185, 129, 0.16)' : m.source === 'admin' ? 'rgba(244, 114, 182, 0.18)' : 'rgba(56, 189, 248, 0.16)',
                        color: m.source === 'voice' ? '#6ee7b7' : m.source === 'admin' ? '#fbcfe8' : '#7dd3fc',
                        border: `1px solid ${m.source === 'voice' ? 'rgba(16,185,129,0.35)' : m.source === 'admin' ? 'rgba(244,114,182,0.4)' : 'rgba(56,189,248,0.35)'}`,
                      }}>
                        {m.source === 'voice' ? '🎙️ Voice' : m.source === 'admin' ? '👨‍🏫 Admin' : '💬 Chat'}
                      </span>
                      {m.msg_type && m.msg_type !== 'text' && (
                        <span style={{
                          padding: '1px 6px',
                          borderRadius: '999px',
                          fontSize: '10px',
                          fontWeight: 700,
                          background: 'rgba(245, 158, 11, 0.18)',
                          color: '#fcd34d',
                          border: '1px solid rgba(245,158,11,0.35)',
                        }}>
                          {m.msg_type}
                        </span>
                      )}
                      {badgeLabel && (
                        <span style={{
                          padding: '1px 7px',
                          borderRadius: '999px',
                          fontSize: '10px',
                          fontWeight: 700,
                          background: isLocalNonLlm || isCacheHit ? 'rgba(16, 185, 129, 0.18)' : isFallback ? 'rgba(245, 158, 11, 0.2)' : 'rgba(99, 102, 241, 0.25)',
                          color: isLocalNonLlm || isCacheHit ? '#6ee7b7' : isFallback ? '#fcd34d' : '#c7d2fe',
                          border: `1px solid ${isLocalNonLlm || isCacheHit ? 'rgba(16,185,129,0.4)' : isFallback ? 'rgba(245,158,11,0.4)' : 'rgba(99,102,241,0.45)'}`,
                        }}>
                          {badgeLabel}
                        </span>
                      )}
                      {m.tool_name && m.tool_name !== 'none' && (
                        <span style={{ padding: '1px 7px', borderRadius: '999px', fontSize: '10px', fontWeight: 700, background: 'rgba(59,130,246,0.2)', color: '#93c5fd', border: '1px solid rgba(59,130,246,0.4)' }}>
                          🔧 {m.tool_name}
                        </span>
                      )}
                    </div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <span style={{ color: '#64748b', fontWeight: 400 }}>
                        {m.created_at ? new Date(m.created_at).toLocaleTimeString() : ''}
                      </span>
                      <button
                        type="button"
                        onClick={() => { setShowMsgSuggestion(false); setInspectingMsg(m); }}
                        style={{ border: '1px solid #cbd5e1', background: '#f8fafc', color: '#334155', borderRadius: '6px', padding: '2px 8px', fontSize: '10.5px', cursor: 'pointer', fontWeight: 600 }}
                      >
                        Details
                      </button>
                      {m.id && (
                        <button
                          type="button"
                          disabled={deletingMsgId === String(m.id)}
                          onClick={(e) => {
                            e.stopPropagation();
                            deleteMessage(m);
                          }}
                          style={{
                            border: '1px solid rgba(239,68,68,0.4)',
                            background: 'rgba(239,68,68,0.16)',
                            color: '#fca5a5',
                            borderRadius: '6px',
                            padding: '2px 8px',
                            fontSize: '10.5px',
                            cursor: deletingMsgId === String(m.id) ? 'not-allowed' : 'pointer',
                            fontWeight: 600,
                            opacity: deletingMsgId === String(m.id) ? 0.6 : 1,
                          }}
                        >
                          {deletingMsgId === String(m.id) ? 'Deleting...' : 'Delete'}
                        </button>
                      )}
                    </div>
                  </div>
                  <div style={{ fontSize: '13.5px', color: '#0f172a', lineHeight: 1.45 }}>{m.content}</div>
                  <TimelineCardPreview
                    msg={m}
                    onPreviewImage={(url, title) => setPreviewImage({ url, title })}
                  />
                </div>
              );
            })}
              <div ref={messagesEndRef} />
            </div>

            {unseenLiveCount > 0 && (
              <button
                type="button"
                onClick={() => scrollTimelineToBottom('smooth')}
                style={{
                  position: 'absolute',
                  right: '22px',
                  bottom: '108px',
                  padding: '6px 12px',
                  borderRadius: '999px',
                  border: '1px solid #6366f1',
                  background: '#4f46e5',
                  color: '#fff',
                  fontSize: '11.5px',
                  fontWeight: 700,
                  cursor: 'pointer',
                  boxShadow: '0 4px 14px rgba(0,0,0,0.4)',
                  zIndex: 20,
                }}
              >
                ↓ {unseenLiveCount} new live {unseenLiveCount === 1 ? 'message' : 'messages'}
              </button>
            )}

            {/* FIXED BOTTOM ADMIN COMPOSER */}
            <TimelineComposer session={selectedSession} onSent={applyIncomingLiveMessage} />
          </div>
        </div>

        <KidsModal
          open={govModalOpen}
          onClose={() => setGovModalOpen(false)}
          title="🛡️ Context Engine, Cache, Child Memories & Audit Log"
          maxWidth="1050px"
        >
          <div style={{ display: 'grid', gap: '14px', fontSize: '12.5px', color: '#0f172a' }}>
            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', alignItems: 'center', background: '#f8fafc', padding: '10px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
              <strong>Runtime Flags:</strong>
              {[
                ['ctx_tool_select', 'Tool Select'],
                ['ctx_memory', 'Vector Memory'],
                ['ctx_answer_cache', 'Answer Cache'],
              ].map(([k, lbl]) => (
                <label key={k} style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                  <span>{lbl}:</span>
                  <select
                    value={ctxFlags[k] || 'on'}
                    onChange={(e) => setCtxFlags((p) => ({ ...p, [k]: e.target.value }))}
                    style={{ padding: '3px 6px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '12px' }}
                  >
                    <option value="off">off</option>
                    <option value="shadow">shadow</option>
                    <option value="on">on</option>
                  </select>
                </label>
              ))}
              <button
                type="button"
                onClick={async () => {
                  const res = await fetch('/api/admin/context-flags', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({
                      ctxToolSelect: ctxFlags.ctx_tool_select,
                      ctxMemory: ctxFlags.ctx_memory,
                      ctxAnswerCache: ctxFlags.ctx_answer_cache,
                    }),
                  });
                  if (res.ok) window.alert('Context Engine flags saved (takes effect within 60s).');
                }}
                style={{ padding: '4px 10px', borderRadius: '6px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, cursor: 'pointer' }}
              >
                Save Flags
              </button>
            </div>

            <div style={{ display: 'flex', gap: '8px' }}>
              {[
                { id: 'cache', label: `⚡ Answer Cache (${cacheStats?.entries?.length ?? 0})` },
                { id: 'memories', label: `🧠 Child Memories (${childMemories.length})` },
                { id: 'audit', label: `📜 Audit Log (${auditLogs.length})` },
              ].map((t) => (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => setGovTab(t.id)}
                  style={{
                    padding: '6px 12px',
                    borderRadius: '8px',
                    border: `1px solid ${govTab === t.id ? '#4f46e5' : '#cbd5e1'}`,
                    background: govTab === t.id ? '#eef2ff' : '#fff',
                    color: govTab === t.id ? '#312e81' : '#334155',
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  {t.label}
                </button>
              ))}
            </div>

            {govTab === 'cache' && (
              <div style={{ maxHeight: '360px', overflowY: 'auto', border: '1px solid #e2e8f0', borderRadius: '8px', padding: '8px' }}>
                {(cacheStats?.entries || []).length === 0 ? (
                  <div style={{ color: '#64748b', padding: '12px' }}>No cached answers yet.</div>
                ) : (cacheStats.entries || []).map((e) => (
                  <div key={e.id} style={{ padding: '8px', borderBottom: '1px solid #f1f5f9', display: 'flex', justifyContent: 'space-between', gap: '10px', alignItems: 'center' }}>
                    <div style={{ flex: 1 }}>
                      <div><strong>Q:</strong> {e.question_norm} <span style={{ color: '#64748b', fontSize: '11px' }}>• hits: {e.hits} • status: {e.quality}</span></div>
                      <div style={{ color: '#334155', marginTop: '2px' }}><strong>A:</strong> {e.answer_text}</div>
                    </div>
                    {e.quality !== 'blocked' && (
                      <button
                        type="button"
                        onClick={async () => {
                          await fetch(`/api/admin/ai-cache/${e.id}/block`, { method: 'POST' });
                          loadGovernanceData();
                        }}
                        style={{ padding: '4px 8px', borderRadius: '6px', border: '1px solid #fecaca', background: '#fef2f2', color: '#dc2626', fontWeight: 700, cursor: 'pointer' }}
                      >
                        Block
                      </button>
                    )}
                  </div>
                ))}
              </div>
            )}

            {govTab === 'memories' && (
              <div style={{ display: 'grid', gap: '8px' }}>
                <div style={{ display: 'flex', gap: '8px' }}>
                  <input
                    type="text"
                    value={memoryUserId}
                    onChange={(e) => setMemoryUserId(e.target.value)}
                    placeholder="Child User UUID..."
                    style={{ flex: 1, padding: '6px 10px', borderRadius: '6px', border: '1px solid #cbd5e1' }}
                  />
                  <button
                    type="button"
                    onClick={() => loadGovernanceData(memoryUserId)}
                    style={{ padding: '6px 12px', borderRadius: '6px', border: 'none', background: '#0f766e', color: '#fff', fontWeight: 700, cursor: 'pointer' }}
                  >
                    Load Memories
                  </button>
                  {memoryUserId && (
                    <button
                      type="button"
                      onClick={async () => {
                        if (!window.confirm('Forget ALL stored memories for this child permanently?')) return;
                        await fetch(`/api/admin/kids/memories/user/${encodeURIComponent(memoryUserId)}`, { method: 'DELETE' });
                        loadGovernanceData(memoryUserId);
                      }}
                      style={{ padding: '6px 12px', borderRadius: '6px', border: '1px solid #fecaca', background: '#fef2f2', color: '#dc2626', fontWeight: 700, cursor: 'pointer' }}
                    >
                      Forget Child
                    </button>
                  )}
                </div>
                <div style={{ maxHeight: '320px', overflowY: 'auto', border: '1px solid #e2e8f0', borderRadius: '8px', padding: '8px' }}>
                  {childMemories.length === 0 ? (
                    <div style={{ color: '#64748b', padding: '12px' }}>No stored vector memories for this child.</div>
                  ) : childMemories.map((m) => (
                    <div key={m.id} style={{ padding: '8px', borderBottom: '1px solid #f1f5f9', display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '8px' }}>
                      <div>
                        <span style={{ background: '#eef2ff', color: '#3730a3', padding: '1px 6px', borderRadius: '4px', fontSize: '11px', fontWeight: 700, marginRight: '6px' }}>{m.kind}</span>
                        <span>{m.text}</span>
                      </div>
                      <button
                        type="button"
                        onClick={async () => {
                          await fetch(`/api/admin/kids/memories/${m.id}`, { method: 'DELETE' });
                          loadGovernanceData(memoryUserId);
                        }}
                        style={{ padding: '3px 8px', borderRadius: '6px', border: '1px solid #fecaca', background: '#fef2f2', color: '#dc2626', fontWeight: 700, cursor: 'pointer' }}
                      >
                        Delete
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {govTab === 'audit' && (
              <div style={{ maxHeight: '360px', overflowY: 'auto', border: '1px solid #e2e8f0', borderRadius: '8px', padding: '8px' }}>
                {auditLogs.length === 0 ? (
                  <div style={{ color: '#64748b', padding: '12px' }}>No audit entries recorded yet.</div>
                ) : auditLogs.map((l) => (
                  <div key={l.id} style={{ padding: '6px 8px', borderBottom: '1px solid #f1f5f9', fontSize: '12px' }}>
                    <strong>{l.action}</strong> • <code>{l.target_type}:{l.target_id}</code> • <span style={{ color: '#64748b' }}>{l.details} ({l.created_at ? new Date(l.created_at).toLocaleString() : ''})</span>
                  </div>
                ))}
              </div>
            )}
          </div>
        </KidsModal>

        <TelemetryDetailsModal inspectingMsg={inspectingMsg} onClose={() => setInspectingMsg(null)} />
        {previewImage && (
          <div
            onClick={() => setPreviewImage(null)}
            style={{
              position: 'fixed',
              inset: 0,
              backgroundColor: 'rgba(15, 23, 42, 0.8)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              zIndex: 10000,
              padding: 20,
            }}
          >
            <div
              onClick={(e) => e.stopPropagation()}
              style={{
                background: '#0f172a',
                borderRadius: 12,
                padding: 16,
                maxWidth: 640,
                width: '100%',
                border: '1px solid #334155',
              }}
            >
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 10, color: '#f8fafc', fontWeight: 700 }}>
                <span>{previewImage.title || 'Preview'}</span>
                <button
                  type="button"
                  onClick={() => setPreviewImage(null)}
                  style={{ border: '1px solid #475569', background: '#1e293b', color: '#f8fafc', borderRadius: 6, padding: '2px 8px', cursor: 'pointer' }}
                >
                  ✕
                </button>
              </div>
              <img
                src={previewImage.url}
                alt={previewImage.title || 'Preview'}
                style={{ width: '100%', maxHeight: '72vh', objectFit: 'contain', borderRadius: 8, background: '#020617' }}
              />
            </div>
          </div>
        )}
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
                <input
              type="text"
              value={userIdInput}
              onChange={(e) => setUserIdInput(e.target.value)}
              placeholder="Child User UUID..."
              style={{ padding: '6px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', color: '#0f172a', fontSize: '12px', width: '180px' }}
            />
            <button
              type="button"
              onClick={fetchChildProgress}
              style={{ padding: '6px 12px', borderRadius: '8px', border: 'none', background: '#0f766e', color: '#fff', fontSize: '12px', fontWeight: 600, cursor: 'pointer' }}
            >
              Fetch Progress
            </button>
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

      {activeTab === 'sessions' && !isProgressFull && (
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

      {activeTab === 'study_hub' && (
        <div style={{ display: 'grid', gridTemplateColumns: '235px 1fr', gap: '16px', alignItems: 'start' }}>
          <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '10px', position: 'sticky', top: '12px', maxHeight: 'calc(100vh - 110px)', overflowY: 'auto' }}>
            <div style={{ fontSize: '11.5px', fontWeight: 800, color: '#64748b', padding: '4px 8px 8px', textTransform: 'uppercase' }}>
              📚 Study Categories ({STUDY_MENU_ITEMS.length})
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '3px' }}>
              {STUDY_MENU_ITEMS.map((item) => {
                const selected = activeStudyDomain === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      setActiveStudyDomain(item.id);
                      window.location.hash = `#/puruva_kids/study_materials/${item.id}`;
                    }}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: '8px',
                      padding: '8px 10px',
                      borderRadius: '8px',
                      border: 'none',
                      cursor: 'pointer',
                      textAlign: 'left',
                      fontSize: '13px',
                      fontWeight: selected ? 700 : 500,
                      background: selected ? 'linear-gradient(135deg, #2563eb, #7c3aed)' : 'transparent',
                      color: selected ? '#ffffff' : '#334155',
                    }}
                  >
                    <span>{item.icon}</span>
                    <span>{item.label}</span>
                  </button>
                );
              })}
            </div>
          </div>

          <div style={{ minWidth: 0 }}>
            {activeStudyDomain === 'greetings' && <GreetingsPage />}
            {activeStudyDomain === 'drawings' && <DrawingStudioPage onVersionChange={setContentSyncVersion} />}
            {activeStudyDomain === 'stories' && <StoriesScenesPage onVersionChange={setContentSyncVersion} />}
            {activeStudyDomain === 'mystery_box' && <MysteryBoxesPage />}
            {!['greetings', 'drawings', 'stories', 'mystery_box'].includes(activeStudyDomain) && (
              <GenericTypedStudyPage domain={activeStudyDomain} onVersionChange={setContentSyncVersion} />
            )}
          </div>
        </div>
      )}

      {activeTab === 'keywords' && (
        <KeywordRouterPage onVersionChange={setContentSyncVersion} />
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
      <RagCacheActionModal
        actionType={ragCacheModal}
        ragCount={ragStats?.total ?? 0}
        cacheCount={cacheStats?.total_entries ?? 0}
        cacheHits={cacheStats?.total_hits ?? 0}
        onClose={() => setRagCacheModal(null)}
        onConfirm={async (type) => {
          const token = localStorage.getItem('admin_token') || localStorage.getItem('token') || '';
          const headers = { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) };
          if (type === 'reindex') {
            const res = await fetch('/api/kids/rag/reindex-all', { method: 'POST', headers, body: '{}' });
            const s = await fetch('/api/kids/rag/stats').then((r) => r.json());
            setRagStats(s);
            if (!res.ok) throw new Error(`Re-index failed (${res.status})`);
          } else if (type === 'manage') {
            const c = await fetch('/api/admin/ai-cache', { headers }).then((r) => r.json());
            setCacheStats(c);
          } else if (type === 'flush') {
            const res = await fetch('/api/admin/ai-cache', { method: 'DELETE', headers });
            if (!res.ok) throw new Error(`Flush failed (${res.status})`);
            const c = await fetch('/api/admin/ai-cache', { headers }).then((r) => r.json());
            setCacheStats(c);
          }
        }}
      />
    </div>
  );
}

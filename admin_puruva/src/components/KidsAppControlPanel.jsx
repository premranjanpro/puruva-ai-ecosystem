import React, { useState, useEffect, useRef } from 'react';
import { Room, RoomEvent, Track } from 'livekit-client';
import { Power, Phone, Video, Users, RefreshCw, Mic, MicOff, VideoOff, PhoneOff, Radio, Clock, Edit3, ShieldOff, ShieldCheck } from 'lucide-react';
import KidsModal from './KidsModal';

const inputStyle = {
  padding: '9px 11px',
  borderRadius: '8px',
  border: '1px solid #cbd5e1',
  background: '#ffffff',
  color: '#0f172a',
  fontSize: '13px',
  boxSizing: 'border-box',
};

const cardStyle = {
  background: '#ffffff',
  borderRadius: '12px',
  border: '1px solid #e2e8f0',
  padding: '20px',
  color: '#0f172a',
  boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)',
};

export default function KidsAppControlPanel({ ageGroups = [], mode = 'all' }) {
  const [config, setConfig] = useState(null);
  const [savingCfg, setSavingCfg] = useState(false);
  const [cfgMsg, setCfgMsg] = useState('');

  // Offline Schedule Modal
  const [showOfflineModal, setShowOfflineModal] = useState(false);
  const [offlineMode, setOfflineMode] = useState('1h'); // '1h' | '5h' | 'custom' | 'indefinite'
  const [customDateTime, setCustomDateTime] = useState('');
  const [modalTitle, setModalTitle] = useState('');
  const [modalMessage, setModalMessage] = useState('');

  const [users, setUsers] = useState([]);
  const [loadingUsers, setLoadingUsers] = useState(false);
  const [filterAge, setFilterAge] = useState('');
  const [filterStatus, setFilterStatus] = useState('');
  const [callStatusMsg, setCallStatusMsg] = useState('');
  const [nowTick, setNowTick] = useState(Date.now());
  const [editingKid, setEditingKid] = useState(null);
  const [kidForm, setKidForm] = useState({ name: '', age: 6, city: '', language: 'hinglish', gender: 'male', status: 'active' });
  const [savingKid, setSavingKid] = useState(false);

  // Active LiveKit Admin Call Modal state
  const [activeCall, setActiveCall] = useState(null);
  const [micMuted, setMicMuted] = useState(false);
  const [camOff, setCamOff] = useState(false);
  const [remoteCount, setRemoteCount] = useState(0);
  const roomRef = useRef(null);
  const localVideoRef = useRef(null);
  const remoteContainerRef = useRef(null);

  const loadConfig = async () => {
    const res = await fetch('/api/admin/kids/app-control');
    if (res.ok) {
      const data = await res.json();
      setConfig(data.config || null);
    }
  };

  const loadUsers = async () => {
    setLoadingUsers(true);
    try {
      const params = new URLSearchParams();
      if (filterAge) params.set('age_group', filterAge);
      if (filterStatus) params.set('status', filterStatus);
      const res = await fetch(`/api/admin/kids/users?${params.toString()}`);
      if (res.ok) {
        const data = await res.json();
        setUsers(data.users || []);
      }
    } finally {
      setLoadingUsers(false);
    }
  };

  useEffect(() => {
    loadConfig();
    loadUsers();
    const tSec = setInterval(() => setNowTick(Date.now()), 1000);
    const tPoll = setInterval(() => loadUsers(), 10000);
    return () => {
      clearInterval(tSec);
      clearInterval(tPoll);
      if (roomRef.current) roomRef.current.disconnect();
    };
  }, []);

  const formatOnlineDuration = (secs) => {
    const s = Math.max(1, Math.floor(Number(secs) || 0));
    if (s < 60) return `${s} sec`;
    const m = Math.floor(s / 60);
    const rs = s % 60;
    if (m < 60) return rs > 0 ? `${m}m ${rs}s` : `${m}m`;
    const h = Math.floor(m / 60);
    return `${h}h ${m % 60}m`;
  };

  const formatLastSeen = (dateStr) => {
    if (!dateStr) return 'Never online';
    const d = new Date(dateStr);
    if (isNaN(d.getTime())) return 'Never online';
    const diff = Math.max(0, Math.floor((nowTick - d.getTime()) / 1000));
    let rel = `${diff}s ago`;
    if (diff >= 86400) rel = `${Math.floor(diff / 86400)}d ago`;
    else if (diff >= 3600) rel = `${Math.floor(diff / 3600)}h ago`;
    else if (diff >= 60) rel = `${Math.floor(diff / 60)}m ago`;
    const day = String(d.getDate()).padStart(2, '0');
    const mon = String(d.getMonth() + 1).padStart(2, '0');
    const hr = String(d.getHours()).padStart(2, '0');
    const min = String(d.getMinutes()).padStart(2, '0');
    return `${rel} (${day}/${mon} ${hr}:${min})`;
  };

  const openEditKidModal = (u) => {
    setEditingKid(u);
    setKidForm({
      name: u.child_name || '',
      age: u.age ?? 6,
      city: u.city || '',
      language: u.language || 'hinglish',
      gender: u.gender || 'neutral',
      status: u.account_status || 'active',
    });
  };

  const saveKidModal = async (e) => {
    e.preventDefault();
    if (!editingKid) return;
    setSavingKid(true);
    try {
      const res = await fetch(`/api/admin/kids/users/${editingKid.user_id}/update`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          Name: kidForm.name,
          Age: kidForm.age ? parseInt(kidForm.age, 10) : null,
          City: kidForm.city,
          Language: kidForm.language,
          Gender: kidForm.gender,
          Status: kidForm.status,
        }),
      });
      if (res.ok) {
        setEditingKid(null);
        await loadUsers();
      } else {
        alert('Failed to update kid profile.');
      }
    } finally {
      setSavingKid(false);
    }
  };

  const toggleKidStatus = async (u) => {
    const nextStatus = (u.account_status || 'active') === 'active' ? 'deactivated' : 'active';
    const res = await fetch(`/api/admin/kids/users/${u.user_id}/status`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ Status: nextStatus }),
    });
    if (res.ok) {
      await loadUsers();
    } else {
      alert('Failed to update account status.');
    }
  };

  useEffect(() => {
    loadUsers();
  }, [filterAge, filterStatus]);

  const openOfflineScheduleModal = () => {
    setModalTitle(config?.offline_title || 'Puruva abhi rest kar rahi hai 🌙');
    setModalMessage(config?.offline_message || 'Thodi der baad wapas aana champ! Tab tak apna favourite book padho.');
    setOfflineMode('1h');
    setCustomDateTime('');
    setShowOfflineModal(true);
  };

  const confirmOfflineModal = async (e) => {
    e.preventDefault();
    let durationMinutes = null;
    let offlineUntil = null;
    let clearOfflineUntil = false;

    if (offlineMode === '1h') durationMinutes = 60;
    else if (offlineMode === '5h') durationMinutes = 300;
    else if (offlineMode === 'custom' && customDateTime) {
      offlineUntil = new Date(customDateTime).toISOString();
    } else {
      clearOfflineUntil = true;
    }

    await saveAppControl({
      is_app_online: false,
      offline_title: modalTitle,
      offline_message: modalMessage,
      durationMinutes,
      offlineUntil,
      clearOfflineUntil,
    });
    setShowOfflineModal(false);
  };

  const saveAppControl = async (patch = {}) => {
    if (!config) return;
    setSavingCfg(true);
    setCfgMsg('');
    const next = { ...config, ...patch };
    setConfig(next);
    try {
      const res = await fetch('/api/admin/kids/app-control', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          isAppOnline: Boolean(next.is_app_online),
          offlineTitle: next.offline_title,
          offlineMessage: next.offline_message,
          durationMinutes: patch.durationMinutes ?? null,
          offlineUntil: patch.offlineUntil ?? null,
          clearOfflineUntil: Boolean(patch.clearOfflineUntil || next.is_app_online),
          allowOfflineGames: Boolean(next.allow_offline_games),
          allowVoiceAi: Boolean(next.allow_voice_ai),
          allowGodot3d: Boolean(next.allow_godot_3d),
          allowSocialLobby: Boolean(next.allow_social_lobby),
        }),
      });
      if (res.ok) {
        const data = await res.json();
        setConfig(data.config);
        setCfgMsg(
          data.config?.is_app_online
            ? 'App is ONLINE for all kids ✓'
            : (data.config?.offline_until
                ? `App OFFLINE until ${new Date(data.config.offline_until).toLocaleString()} ⏱️`
                : 'App switched to OFFLINE (Manual Resume) 🌙')
        );
      }
    } finally {
      setSavingCfg(false);
    }
  };

  const startCall = async ({ targetType, targetUserId = null, ageGroup = null, callMode = 'video', label = 'Kids' }) => {
    setCallStatusMsg(`Dialing ${label} (${callMode.toUpperCase()})...`);
    try {
      const res = await fetch('/api/admin/kids/call', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          targetType,
          targetUserId,
          ageGroup,
          callMode,
          callerName: 'Puruva Teacher / Admin',
        }),
      });
      if (!res.ok) {
        setCallStatusMsg('Failed to initiate call');
        return;
      }
      const data = await res.json();
      setCallStatusMsg(
        `Room ${data.room_name} active • Online direct-opened: ${data.online_direct_count} • Offline ringing: ${data.offline_ring_count}`
      );
      await joinLiveKitRoom(data);
    } catch (e) {
      setCallStatusMsg(`Call error: ${e.message}`);
    }
  };

  const joinLiveKitRoom = async (callData) => {
    if (roomRef.current) await roomRef.current.disconnect();
    const room = new Room();
    roomRef.current = room;
    setActiveCall(callData);
    setMicMuted(false);
    setCamOff(callData.call_mode === 'audio');
    setRemoteCount(0);

    room.on(RoomEvent.TrackSubscribed, (track) => {
      if (track.kind === Track.Kind.Video || track.kind === Track.Kind.Audio) {
        const el = track.attach();
        if (track.kind === Track.Kind.Video) {
          el.style.width = '100%';
          el.style.borderRadius = '10px';
          el.style.maxHeight = '220px';
          el.style.objectFit = 'cover';
        }
        remoteContainerRef.current?.appendChild(el);
        setRemoteCount(room.remoteParticipants.size);
      }
    });

    room.on(RoomEvent.ParticipantConnected, () => setRemoteCount(room.remoteParticipants.size));
    room.on(RoomEvent.ParticipantDisconnected, () => setRemoteCount(room.remoteParticipants.size));

    try {
      await room.connect(callData.livekit_url, callData.admin_token);
      await room.localParticipant.setMicrophoneEnabled(true);
      if (callData.call_mode === 'video') {
        await room.localParticipant.setCameraEnabled(true);
        const camPub = Array.from(room.localParticipant.videoTrackPublications.values())[0];
        if (camPub?.track && localVideoRef.current) {
          camPub.track.attach(localVideoRef.current);
        }
      }
    } catch (err) {
      setCallStatusMsg(`LiveKit browser connect warning: ${err.message}`);
    }
  };

  const endLiveCall = async () => {
    if (roomRef.current) {
      await roomRef.current.disconnect();
      roomRef.current = null;
    }
    setActiveCall(null);
  };

  const toggleMic = async () => {
    if (!roomRef.current) return;
    const next = !micMuted;
    await roomRef.current.localParticipant.setMicrophoneEnabled(!next);
    setMicMuted(next);
  };

  const toggleCam = async () => {
    if (!roomRef.current) return;
    const next = !camOff;
    await roomRef.current.localParticipant.setCameraEnabled(!next);
    setCamOff(next);
  };

  return (
    <div style={{ display: 'grid', gap: '20px' }}>
      {/* 1. Master App Control / Scheduled Offline Switch */}
      {mode !== 'users' && (
      <div style={cardStyle}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '14px' }}>
          <div>
            <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
              <Power size={18} color={config?.is_app_online ? '#10b981' : '#ef4444'} />
              Master App Control ({config?.is_app_online ? 'ONLINE 🟢' : 'OFFLINE 🌙'})
            </h3>
            <div style={{ fontSize: '12.5px', color: '#475569', marginTop: '4px' }}>
              {config && !config.is_app_online && config.offline_until
                ? `Auto-resumes at: ${new Date(config.offline_until).toLocaleString()} (Live countdown shown to kids)`
                : 'Schedule a 1h / 5h / custom date-time offline window or toggle manually.'}
              {cfgMsg && <span style={{ color: '#059669', fontWeight: 600, marginLeft: '10px' }}>• {cfgMsg}</span>}
            </div>
          </div>

          {config && (
            config.is_app_online ? (
              <button
                onClick={openOfflineScheduleModal}
                disabled={savingCfg}
                style={{
                  padding: '9px 16px',
                  borderRadius: '8px',
                  border: 'none',
                  cursor: 'pointer',
                  fontWeight: 700,
                  fontSize: '13px',
                  background: '#ef4444',
                  color: '#fff',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                }}
              >
                <Clock size={15} />
                Set App OFFLINE...
              </button>
            ) : (
              <button
                onClick={() => saveAppControl({ is_app_online: true, clearOfflineUntil: true })}
                disabled={savingCfg}
                style={{
                  padding: '9px 16px',
                  borderRadius: '8px',
                  border: 'none',
                  cursor: 'pointer',
                  fontWeight: 700,
                  fontSize: '13px',
                  background: '#10b981',
                  color: '#fff',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                }}
              >
                <Power size={15} />
                Turn App ONLINE Now
              </button>
            )
          )}
        </div>

        {config && (
          <div style={{ display: 'flex', gap: '18px', flexWrap: 'wrap', alignItems: 'center', fontSize: '13px', color: '#1e293b', paddingTop: '8px', borderTop: '1px solid #f1f5f9' }}>
            <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer', color: '#0f172a', fontWeight: 500 }}>
              <input type="checkbox" checked={Boolean(config.allow_voice_ai)} onChange={(e) => setConfig({ ...config, allow_voice_ai: e.target.checked })} />
              Voice AI Enabled
            </label>
            <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer', color: '#0f172a', fontWeight: 500 }}>
              <input type="checkbox" checked={Boolean(config.allow_godot_3d)} onChange={(e) => setConfig({ ...config, allow_godot_3d: e.target.checked })} />
              3D Godot Worlds Enabled
            </label>
            <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer', color: '#0f172a', fontWeight: 500 }}>
              <input type="checkbox" checked={Boolean(config.allow_social_lobby)} onChange={(e) => setConfig({ ...config, allow_social_lobby: e.target.checked })} />
              Friends &amp; Social Lobby Enabled
            </label>
            <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer', color: '#0f172a', fontWeight: 500 }}>
              <input type="checkbox" checked={Boolean(config.allow_offline_games)} onChange={(e) => setConfig({ ...config, allow_offline_games: e.target.checked })} />
              Offline Games Allowed
            </label>
            <button onClick={() => saveAppControl()} disabled={savingCfg} className="btn-primary" style={{ padding: '7px 14px', borderRadius: '8px', fontSize: '12.5px' }}>
              Save Feature Toggles
            </button>
          </div>
        )}
      </div>
      )}

      {/* 2. Admin Live Audio / Video Calling */}
      {mode !== 'app_control' && (
      <div style={cardStyle}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '14px' }}>
          <div>
            <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
              <Radio size={18} color="#2563eb" />
              Live Admin Audio / Video Calling (Online = Direct Open • Offline = Ring)
            </h3>
            {callStatusMsg && <div style={{ color: '#2563eb', fontSize: '12.5px', fontWeight: 600, marginTop: '4px' }}>{callStatusMsg}</div>}
          </div>

          <div style={{ display: 'flex', gap: '8px', flexWrap: 'nowrap', alignItems: 'center' }}>
            <select value={filterAge} onChange={(e) => setFilterAge(e.target.value)} style={{ ...inputStyle, width: 'auto', minWidth: '140px' }}>
              <option value="">All Age Groups</option>
              <option value="3-5">3-5 yrs</option>
              <option value="5-8">5-8 yrs</option>
              <option value="8-12">8-12 yrs</option>
              {ageGroups.map((g) => <option key={g.id} value={`${g.age_min}-${g.age_max}`}>{g.label}</option>)}
            </select>
            <select value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)} style={{ ...inputStyle, width: 'auto', minWidth: '130px' }}>
              <option value="">All Status</option>
              <option value="online">Online Only 🟢</option>
              <option value="offline">Offline Only ⚫</option>
            </select>
            <button onClick={loadUsers} style={{ ...inputStyle, width: 'auto', whiteSpace: 'nowrap', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}>
              <RefreshCw size={13} /> {loadingUsers ? '...' : 'Refresh'}
            </button>
          </div>
        </div>

        <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap', padding: '12px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0', marginBottom: '16px', alignItems: 'center' }}>
          <span style={{ fontSize: '12.5px', fontWeight: 600, color: '#334155', display: 'flex', alignItems: 'center', gap: '6px' }}>
            <Users size={15} color="#7c3aed" /> Quick Group Call:
          </span>
          <button
            onClick={() => startCall({ targetType: filterAge ? 'age_group' : 'all', ageGroup: filterAge || null, callMode: 'audio', label: filterAge ? `Age ${filterAge}` : 'All Kids' })}
            style={{ padding: '7px 12px', borderRadius: '8px', border: 'none', background: '#0284c7', color: '#fff', fontWeight: 600, fontSize: '12px', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}
          >
            <Phone size={13} /> Audio Call {filterAge ? `(${filterAge})` : 'All'}
          </button>
          <button
            onClick={() => startCall({ targetType: filterAge ? 'age_group' : 'all', ageGroup: filterAge || null, callMode: 'video', label: filterAge ? `Age ${filterAge}` : 'All Kids' })}
            style={{ padding: '7px 12px', borderRadius: '8px', border: 'none', background: '#7c3aed', color: '#fff', fontWeight: 600, fontSize: '12px', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}
          >
            <Video size={13} /> Video Call {filterAge ? `(${filterAge})` : 'All'}
          </button>
        </div>

        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px', color: '#1e293b' }}>
            <thead>
              <tr style={{ textAlign: 'left', color: '#475569', borderBottom: '1px solid #e2e8f0', background: '#f8fafc' }}>
                <th style={{ padding: '10px 8px' }}>Kid Name & Contact</th>
                <th style={{ padding: '10px 8px' }}>Age / City / Lang / Gender</th>
                <th style={{ padding: '10px 8px' }}>Online / Last Online</th>
                <th style={{ padding: '10px 8px' }}>Account</th>
                <th style={{ padding: '10px 8px' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {users.map((u) => {
                const isOnline = u.presence_status === 'online';
                const isActiveAcct = (u.account_status || 'active') === 'active';
                const liveSecs = isOnline && u.online_since
                  ? Math.max(1, Math.floor((nowTick - new Date(u.online_since).getTime()) / 1000))
                  : (u.online_seconds || 0);
                return (
                  <tr key={u.user_id} style={{ borderBottom: '1px solid #f1f5f9', opacity: isActiveAcct ? 1 : 0.72 }}>
                    <td style={{ padding: '10px 8px' }}>
                      <div style={{ fontWeight: 700, color: '#0f172a' }}>{u.child_name}</div>
                      <div style={{ fontSize: '11px', color: '#64748b' }}>{u.phone || u.user_id}</div>
                    </td>
                    <td style={{ padding: '10px 8px', fontSize: '11.5px', color: '#334155' }}>
                      <div style={{ display: 'flex', flexWrap: 'wrap', gap: '4px', marginBottom: '3px' }}>
                        <span style={{ background: '#f1f5f9', padding: '2px 7px', borderRadius: '6px', color: '#334155', fontWeight: 600 }}>
                          {u.age ? `${u.age} yrs (${u.age_group})` : u.age_group}
                        </span>
                        <span style={{ background: '#eef2ff', padding: '2px 7px', borderRadius: '6px', color: '#4338ca', fontWeight: 600, textTransform: 'capitalize' }}>
                          {u.language || 'hinglish'}
                        </span>
                        <span style={{ background: u.gender === 'female' ? '#fce7f3' : '#dbeafe', padding: '2px 7px', borderRadius: '6px', color: u.gender === 'female' ? '#9d174d' : '#1e40af', fontWeight: 600, textTransform: 'capitalize' }}>
                          {u.gender || 'neutral'}
                        </span>
                        <span style={{ color: '#d97706', fontWeight: 700, padding: '2px 4px' }}>⭐ {u.total_stars}</span>
                      </div>
                      <div style={{ fontSize: '11px', color: '#64748b' }}>City: <strong style={{ color: '#334155' }}>{u.city || 'Not set'}</strong></div>
                    </td>
                    <td style={{ padding: '10px 8px' }}>
                      <div style={{
                        display: 'inline-block',
                        padding: '3px 9px',
                        borderRadius: '999px',
                        fontSize: '11px',
                        fontWeight: 700,
                        background: isOnline ? '#dcfce7' : '#f1f5f9',
                        color: isOnline ? '#15803d' : '#475569',
                      }}>
                        {isOnline ? `🟢 Online • ${formatOnlineDuration(liveSecs)} se` : (u.has_fcm ? '⚫ Offline (Will Ring)' : '⚫ Offline')}
                      </div>
                      <div style={{ fontSize: '11px', color: '#64748b', marginTop: '4px' }}>
                        {isOnline ? 'Active now' : `Last: ${formatLastSeen(u.last_seen_at)}`}
                      </div>
                    </td>
                    <td style={{ padding: '10px 8px', whiteSpace: 'nowrap' }}>
                      <button
                        onClick={() => toggleKidStatus(u)}
                        title={isActiveAcct ? 'Click to Deactivate account' : 'Click to Activate account'}
                        style={{
                          padding: '4px 9px',
                          borderRadius: '999px',
                          border: isActiveAcct ? '1px solid #bbf7d0' : '1px solid #fecaca',
                          background: isActiveAcct ? '#dcfce7' : '#fee2e2',
                          color: isActiveAcct ? '#15803d' : '#b91c1c',
                          fontSize: '11px',
                          fontWeight: 700,
                          cursor: 'pointer',
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px',
                        }}
                      >
                        {isActiveAcct ? <ShieldCheck size={12} /> : <ShieldOff size={12} />}
                        {isActiveAcct ? 'Active' : 'Deactive'}
                      </button>
                    </td>
                    <td style={{ padding: '10px 8px', whiteSpace: 'nowrap' }}>
                      <button
                        onClick={() => startCall({ targetType: 'user', targetUserId: u.user_id, callMode: 'audio', label: u.child_name })}
                        style={{ padding: '5px 9px', borderRadius: '6px', border: 'none', background: '#0284c7', color: '#fff', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer', marginRight: '5px', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                      >
                        <Phone size={12} /> Audio
                      </button>
                      <button
                        onClick={() => startCall({ targetType: 'user', targetUserId: u.user_id, callMode: 'video', label: u.child_name })}
                        style={{ padding: '5px 9px', borderRadius: '6px', border: 'none', background: '#7c3aed', color: '#fff', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer', marginRight: '5px', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                      >
                        <Video size={12} /> Video
                      </button>
                      <button
                        onClick={() => openEditKidModal(u)}
                        style={{ padding: '5px 9px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#f8fafc', color: '#0f172a', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                      >
                        <Edit3 size={12} /> Edit
                      </button>
                    </td>
                  </tr>
                );
              })}
              {users.length === 0 && (
                <tr><td colSpan={5} style={{ padding: '16px', textAlign: 'center', color: '#64748b' }}>No kids users found.</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </div>
      )}

      {/* Scheduled Offline Modal */}
      <KidsModal
        open={showOfflineModal}
        onClose={() => setShowOfflineModal(false)}
        title="Take Puruva Kids App Offline"
        subtitle="Choose how long the app stays offline. Timed durations show a live countdown & auto-resume!"
        width="560px"
      >
        <form onSubmit={confirmOfflineModal} style={{ display: 'grid', gap: '14px' }}>
          <div>
            <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
              Offline Duration
            </label>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px' }}>
              {[
                { id: '1h', label: '⏱️ 1 Hour (Auto-Online)' },
                { id: '5h', label: '⏱️ 5 Hours (Auto-Online)' },
                { id: 'custom', label: '📅 Custom Date & Time' },
                { id: 'indefinite', label: '🌙 Until I Turn It Online (No Timer)' },
              ].map((opt) => (
                <button
                  type="button"
                  key={opt.id}
                  onClick={() => setOfflineMode(opt.id)}
                  style={{
                    padding: '10px',
                    borderRadius: '8px',
                    textAlign: 'left',
                    fontSize: '12.5px',
                    fontWeight: 600,
                    cursor: 'pointer',
                    border: offlineMode === opt.id ? '2px solid #2563eb' : '1px solid #cbd5e1',
                    background: offlineMode === opt.id ? '#eff6ff' : '#ffffff',
                    color: offlineMode === opt.id ? '#1d4ed8' : '#334155',
                  }}
                >
                  {opt.label}
                </button>
              ))}
            </div>
          </div>

          {offlineMode === 'custom' && (
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                Resume Date &amp; Time
              </label>
              <input
                type="datetime-local"
                required
                value={customDateTime}
                onChange={(e) => setCustomDateTime(e.target.value)}
                style={{ ...inputStyle, width: '100%' }}
              />
            </div>
          )}

          <div>
            <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
              Title Shown to Kids
            </label>
            <input required value={modalTitle} onChange={(e) => setModalTitle(e.target.value)} style={{ ...inputStyle, width: '100%' }} />
          </div>

          <div>
            <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
              Message Shown to Kids
            </label>
            <textarea rows={3} required value={modalMessage} onChange={(e) => setModalMessage(e.target.value)} style={{ ...inputStyle, width: '100%', fontFamily: 'inherit' }} />
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '4px' }}>
            <button type="button" onClick={() => setShowOfflineModal(false)} style={{ ...inputStyle, cursor: 'pointer', padding: '8px 14px' }}>Cancel</button>
            <button type="submit" disabled={savingCfg} style={{ padding: '8px 18px', borderRadius: '8px', border: 'none', background: '#ef4444', color: '#fff', fontWeight: 700, cursor: 'pointer' }}>
              {savingCfg ? 'Applying...' : 'Confirm App Offline'}
            </button>
          </div>
        </form>
      </KidsModal>

      {/* LiveKit Admin Call Modal */}
      <KidsModal
        open={Boolean(activeCall)}
        onClose={endLiveCall}
        title={`Live ${activeCall?.call_mode?.toUpperCase() || 'VIDEO'} Call • ${activeCall?.room_name || ''}`}
        subtitle={`Connected Participants: ${remoteCount} • Online Direct: ${activeCall?.online_direct_count || 0} • Offline Ringing: ${activeCall?.offline_ring_count || 0}`}
        width="760px"
      >
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px', marginBottom: '16px' }}>
          <div style={{ background: '#0f172a', borderRadius: '10px', padding: '10px' }}>
            <div style={{ fontSize: '11.5px', color: '#cbd5e1', marginBottom: '6px' }}>Admin Camera</div>
            <video ref={localVideoRef} autoPlay muted playsInline style={{ width: '100%', borderRadius: '8px', maxHeight: '220px', objectFit: 'cover', background: '#020617' }} />
          </div>
          <div style={{ background: '#0f172a', borderRadius: '10px', padding: '10px' }}>
            <div style={{ fontSize: '11.5px', color: '#cbd5e1', marginBottom: '6px' }}>Kids Stream(s)</div>
            <div ref={remoteContainerRef} style={{ minHeight: '160px', display: 'grid', gap: '8px' }} />
          </div>
        </div>
        <div style={{ display: 'flex', justifyContent: 'center', gap: '12px' }}>
          <button onClick={toggleMic} style={{ padding: '9px 16px', borderRadius: '8px', border: '1px solid #cbd5e1', background: micMuted ? '#ef4444' : '#f8fafc', color: micMuted ? '#fff' : '#0f172a', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
            {micMuted ? <MicOff size={15} /> : <Mic size={15} />} {micMuted ? 'Unmute' : 'Mute'}
          </button>
          <button onClick={toggleCam} style={{ padding: '9px 16px', borderRadius: '8px', border: '1px solid #cbd5e1', background: camOff ? '#ef4444' : '#f8fafc', color: camOff ? '#fff' : '#0f172a', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
            {camOff ? <VideoOff size={15} /> : <Video size={15} />} {camOff ? 'Cam On' : 'Cam Off'}
          </button>
          <button onClick={endLiveCall} style={{ padding: '9px 18px', borderRadius: '8px', border: 'none', background: '#dc2626', color: '#fff', fontWeight: 700, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
            <PhoneOff size={15} /> End Call
          </button>
        </div>
      </KidsModal>
      {/* Edit Kid Profile & Status Modal */}
      <KidsModal
        open={Boolean(editingKid)}
        onClose={() => setEditingKid(null)}
        title={`Edit Kid Profile • ${editingKid?.child_name || ''}`}
        subtitle={`Last online: ${editingKid ? formatLastSeen(editingKid.last_seen_at) : ''}`}
        width="540px"
      >
        <form onSubmit={saveKidModal} style={{ display: 'grid', gap: '12px' }}>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 120px', gap: '10px' }}>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Name</label>
              <input value={kidForm.name} onChange={(e) => setKidForm({ ...kidForm, name: e.target.value })} required style={{ ...inputStyle, width: '100%' }} />
            </div>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Age</label>
              <input type="number" min="2" max="18" value={kidForm.age} onChange={(e) => setKidForm({ ...kidForm, age: e.target.value })} required style={{ ...inputStyle, width: '100%' }} />
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>City</label>
              <input value={kidForm.city} placeholder="Delhi, Patna..." onChange={(e) => setKidForm({ ...kidForm, city: e.target.value })} style={{ ...inputStyle, width: '100%' }} />
            </div>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Language</label>
              <select value={kidForm.language} onChange={(e) => setKidForm({ ...kidForm, language: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                <option value="hinglish">Hinglish</option>
                <option value="hindi">Hindi</option>
                <option value="english">English</option>
              </select>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Gender</label>
              <select value={kidForm.gender} onChange={(e) => setKidForm({ ...kidForm, gender: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                <option value="male">Boy (Male)</option>
                <option value="female">Girl (Female)</option>
                <option value="neutral">Neutral</option>
              </select>
            </div>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Class</label>
              <select value={kidForm.class_level || 'Nursery'} onChange={(e) => setKidForm({ ...kidForm, class_level: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                <option value="Playgroup">Playgroup</option>
                <option value="Nursery">Nursery</option>
                <option value="LKG">LKG</option>
                <option value="UKG">UKG</option>
                <option value="Class 1">Class 1</option>
                <option value="Class 2">Class 2</option>
                <option value="Class 3">Class 3</option>
                <option value="Class 4">Class 4</option>
                <option value="Class 5">Class 5</option>
              </select>
            </div>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Account Status</label>
              <select value={kidForm.status} onChange={(e) => setKidForm({ ...kidForm, status: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                <option value="active">Active</option>
                <option value="deactivated">Deactivated</option>
              </select>
            </div>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '6px' }}>
            <button type="button" onClick={() => setEditingKid(null)} style={{ ...inputStyle, cursor: 'pointer', padding: '8px 14px' }}>Cancel</button>
            <button type="submit" disabled={savingKid} style={{ padding: '8px 18px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, cursor: 'pointer' }}>
              {savingKid ? 'Saving...' : 'Save Kid Details'}
            </button>
          </div>
        </form>
      </KidsModal>
    </div>
  );
}

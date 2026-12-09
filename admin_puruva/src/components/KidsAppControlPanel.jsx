import React, { useState, useEffect, useRef } from 'react';
import { Room, RoomEvent, Track } from 'livekit-client';
import { Power, Phone, Video, Users, RefreshCw, Mic, MicOff, VideoOff, PhoneOff, ShieldAlert, Radio } from 'lucide-react';
import KidsModal from './KidsModal';

const inputStyle = {
  padding: '9px 11px',
  borderRadius: '8px',
  border: '1px solid #334155',
  background: '#0f172a',
  color: '#f8fafc',
  fontSize: '13px',
  boxSizing: 'border-box',
};

export default function KidsAppControlPanel({ ageGroups = [] }) {
  const [config, setConfig] = useState(null);
  const [savingCfg, setSavingCfg] = useState(false);
  const [cfgMsg, setCfgMsg] = useState('');

  const [users, setUsers] = useState([]);
  const [loadingUsers, setLoadingUsers] = useState(false);
  const [filterAge, setFilterAge] = useState('');
  const [filterStatus, setFilterStatus] = useState('');
  const [callStatusMsg, setCallStatusMsg] = useState('');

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
    return () => {
      if (roomRef.current) {
        roomRef.current.disconnect();
      }
    };
  }, []);

  useEffect(() => {
    loadUsers();
  }, [filterAge, filterStatus]);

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
          allowOfflineGames: Boolean(next.allow_offline_games),
          allowVoiceAi: Boolean(next.allow_voice_ai),
          allowGodot3d: Boolean(next.allow_godot_3d),
          allowSocialLobby: Boolean(next.allow_social_lobby),
        }),
      });
      if (res.ok) {
        const data = await res.json();
        setConfig(data.config);
        setCfgMsg(data.config?.is_app_online ? 'App is ONLINE for all kids ✓' : 'App switched to OFFLINE / Sleep Mode 🌙');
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
    if (roomRef.current) {
      await roomRef.current.disconnect();
    }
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
      {/* 1. Master App Control / Kill Switch */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '14px' }}>
          <div>
            <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#f8fafc' }}>
              <Power size={18} color={config?.is_app_online ? '#34d399' : '#f87171'} />
              Master App Control (Online / Offline Kill-Switch)
            </h3>
            <div style={{ fontSize: '12px', color: '#94a3b8', marginTop: '4px' }}>
              Instantly lock/unlock the Kids App in real time via SignalR + API.
              {cfgMsg && <span style={{ color: '#34d399', marginLeft: '10px' }}>• {cfgMsg}</span>}
            </div>
          </div>

          {config && (
            <button
              onClick={() => saveAppControl({ is_app_online: !config.is_app_online })}
              disabled={savingCfg}
              style={{
                padding: '10px 18px',
                borderRadius: '10px',
                border: 'none',
                cursor: 'pointer',
                fontWeight: 700,
                fontSize: '13.5px',
                background: config.is_app_online ? '#ef4444' : '#10b981',
                color: '#fff',
                display: 'flex',
                alignItems: 'center',
                gap: '7px',
              }}
            >
              <Power size={15} />
              {config.is_app_online ? 'Turn App OFFLINE Now' : 'Turn App ONLINE Now'}
            </button>
          )}
        </div>

        {config && (
          <div style={{ display: 'grid', gap: '12px' }}>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 2fr', gap: '10px' }}>
              <input
                value={config.offline_title || ''}
                onChange={(e) => setConfig({ ...config, offline_title: e.target.value })}
                placeholder="Offline Screen Title"
                style={inputStyle}
              />
              <input
                value={config.offline_message || ''}
                onChange={(e) => setConfig({ ...config, offline_message: e.target.value })}
                placeholder="Offline Message shown to kids..."
                style={inputStyle}
              />
            </div>
            <div style={{ display: 'flex', gap: '18px', flexWrap: 'wrap', alignItems: 'center', fontSize: '13px', color: '#cbd5e1' }}>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer' }}>
                <input type="checkbox" checked={Boolean(config.allow_voice_ai)} onChange={(e) => setConfig({ ...config, allow_voice_ai: e.target.checked })} />
                Voice AI Enabled
              </label>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer' }}>
                <input type="checkbox" checked={Boolean(config.allow_godot_3d)} onChange={(e) => setConfig({ ...config, allow_godot_3d: e.target.checked })} />
                3D Godot Worlds Enabled
              </label>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer' }}>
                <input type="checkbox" checked={Boolean(config.allow_social_lobby)} onChange={(e) => setConfig({ ...config, allow_social_lobby: e.target.checked })} />
                Friends &amp; Social Lobby Enabled
              </label>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer' }}>
                <input type="checkbox" checked={Boolean(config.allow_offline_games)} onChange={(e) => setConfig({ ...config, allow_offline_games: e.target.checked })} />
                Offline Games Allowed
              </label>
              <button onClick={() => saveAppControl()} disabled={savingCfg} className="btn-primary" style={{ padding: '7px 14px', borderRadius: '8px', fontSize: '12.5px' }}>
                Save Control Settings
              </button>
            </div>
          </div>
        )}
      </div>

      {/* 2. Admin Live Audio / Video Calling (Individual, Age Group, or All Kids) */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '14px' }}>
          <div>
            <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#f8fafc' }}>
              <Radio size={18} color="#38bdf8" />
              Live Admin Audio / Video Calling (Online = Direct Open • Offline = Ring)
            </h3>
            {callStatusMsg && <div style={{ color: '#38bdf8', fontSize: '12.5px', marginTop: '4px' }}>{callStatusMsg}</div>}
          </div>

          <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
            <select value={filterAge} onChange={(e) => setFilterAge(e.target.value)} style={inputStyle}>
              <option value="">All Age Groups</option>
              <option value="3-5">3-5 yrs</option>
              <option value="5-8">5-8 yrs</option>
              <option value="8-12">8-12 yrs</option>
              {ageGroups.map((g) => <option key={g.id} value={`${g.age_min}-${g.age_max}`}>{g.label}</option>)}
            </select>
            <select value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)} style={inputStyle}>
              <option value="">All Status</option>
              <option value="online">Online Only 🟢</option>
              <option value="offline">Offline Only ⚫</option>
            </select>
            <button onClick={loadUsers} style={{ ...inputStyle, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}>
              <RefreshCw size={13} /> {loadingUsers ? '...' : 'Refresh'}
            </button>
          </div>
        </div>

        {/* Group / Broadcast Call Buttons */}
        <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap', padding: '12px', background: '#0f172a', borderRadius: '10px', border: '1px solid #1e293b', marginBottom: '16px', alignItems: 'center' }}>
          <span style={{ fontSize: '12.5px', fontWeight: 600, color: '#cbd5e1', display: 'flex', alignItems: 'center', gap: '6px' }}>
            <Users size={15} color="#a78bfa" /> Quick Group Call:
          </span>
          <button
            onClick={() => startCall({ targetType: filterAge ? 'age_group' : 'all', ageGroup: filterAge || null, callMode: 'audio', label: filterAge ? `Age ${filterAge}` : 'All Kids' })}
            style={{ padding: '7px 12px', borderRadius: '8px', border: 'none', background: '#0ea5e9', color: '#fff', fontWeight: 600, fontSize: '12px', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}
          >
            <Phone size={13} /> Audio Call {filterAge ? `(${filterAge})` : 'All'}
          </button>
          <button
            onClick={() => startCall({ targetType: filterAge ? 'age_group' : 'all', ageGroup: filterAge || null, callMode: 'video', label: filterAge ? `Age ${filterAge}` : 'All Kids' })}
            style={{ padding: '7px 12px', borderRadius: '8px', border: 'none', background: '#8b5cf6', color: '#fff', fontWeight: 600, fontSize: '12px', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}
          >
            <Video size={13} /> Video Call {filterAge ? `(${filterAge})` : 'All'}
          </button>
        </div>

        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px', color: '#e2e8f0' }}>
            <thead>
              <tr style={{ textAlign: 'left', color: '#94a3b8', borderBottom: '1px solid #1e293b' }}>
                <th style={{ padding: '8px 6px' }}>Kid Name</th>
                <th style={{ padding: '8px 6px' }}>Age Group / Stars</th>
                <th style={{ padding: '8px 6px' }}>Status</th>
                <th style={{ padding: '8px 6px' }}>Direct Call Actions</th>
              </tr>
            </thead>
            <tbody>
              {users.map((u) => {
                const isOnline = u.presence_status === 'online';
                return (
                  <tr key={u.user_id} style={{ borderBottom: '1px solid #1e293b' }}>
                    <td style={{ padding: '10px 6px' }}>
                      <div style={{ fontWeight: 600, color: '#f8fafc' }}>{u.child_name}</div>
                      <div style={{ fontSize: '11px', color: '#94a3b8' }}>{u.phone || u.user_id}</div>
                    </td>
                    <td style={{ padding: '10px 6px' }}>
                      <span style={{ background: '#1e293b', padding: '2px 7px', borderRadius: '6px', marginRight: '6px' }}>{u.age_group}</span>
                      <span style={{ color: '#fbbf24' }}>⭐ {u.total_stars}</span>
                    </td>
                    <td style={{ padding: '10px 6px' }}>
                      <span style={{
                        padding: '3px 8px',
                        borderRadius: '999px',
                        fontSize: '11px',
                        fontWeight: 700,
                        background: isOnline ? 'rgba(16,185,129,0.18)' : 'rgba(148,163,184,0.16)',
                        color: isOnline ? '#34d399' : '#94a3b8',
                      }}>
                        {isOnline ? '🟢 Online (Auto-Open)' : (u.has_fcm ? '⚫ Offline (Will Ring)' : '⚫ Offline')}
                      </span>
                    </td>
                    <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                      <button
                        onClick={() => startCall({ targetType: 'user', targetUserId: u.user_id, callMode: 'audio', label: u.child_name })}
                        style={{ padding: '5px 10px', borderRadius: '6px', border: 'none', background: '#0ea5e9', color: '#fff', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer', marginRight: '6px', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                      >
                        <Phone size={12} /> Audio
                      </button>
                      <button
                        onClick={() => startCall({ targetType: 'user', targetUserId: u.user_id, callMode: 'video', label: u.child_name })}
                        style={{ padding: '5px 10px', borderRadius: '6px', border: 'none', background: '#8b5cf6', color: '#fff', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                      >
                        <Video size={12} /> Video
                      </button>
                    </td>
                  </tr>
                );
              })}
              {users.length === 0 && (
                <tr><td colSpan={4} style={{ padding: '16px', textAlign: 'center', color: '#94a3b8' }}>No kids users found.</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* LiveKit Admin Call Modal */}
      <KidsModal
        open={Boolean(activeCall)}
        onClose={endLiveCall}
        title={`Live ${activeCall?.call_mode?.toUpperCase() || 'VIDEO'} Call • ${activeCall?.room_name || ''}`}
        subtitle={`Connected Participants: ${remoteCount} • Online Direct: ${activeCall?.online_direct_count || 0} • Offline Ringing: ${activeCall?.offline_ring_count || 0}`}
        width="760px"
      >
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px', marginBottom: '16px' }}>
          <div style={{ background: '#020617', borderRadius: '10px', padding: '10px', border: '1px solid #1e293b' }}>
            <div style={{ fontSize: '11.5px', color: '#94a3b8', marginBottom: '6px' }}>Admin Camera</div>
            <video ref={localVideoRef} autoPlay muted playsInline style={{ width: '100%', borderRadius: '8px', maxHeight: '220px', objectFit: 'cover', background: '#0f172a' }} />
          </div>
          <div style={{ background: '#020617', borderRadius: '10px', padding: '10px', border: '1px solid #1e293b' }}>
            <div style={{ fontSize: '11.5px', color: '#94a3b8', marginBottom: '6px' }}>Kids Stream(s)</div>
            <div ref={remoteContainerRef} style={{ minHeight: '160px', display: 'grid', gap: '8px' }} />
          </div>
        </div>
        <div style={{ display: 'flex', justifyContent: 'center', gap: '12px' }}>
          <button onClick={toggleMic} style={{ padding: '9px 16px', borderRadius: '8px', border: '1px solid #334155', background: micMuted ? '#ef4444' : '#1e293b', color: '#fff', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
            {micMuted ? <MicOff size={15} /> : <Mic size={15} />} {micMuted ? 'Unmute' : 'Mute'}
          </button>
          <button onClick={toggleCam} style={{ padding: '9px 16px', borderRadius: '8px', border: '1px solid #334155', background: camOff ? '#ef4444' : '#1e293b', color: '#fff', cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
            {camOff ? <VideoOff size={15} /> : <Video size={15} />} {camOff ? 'Cam On' : 'Cam Off'}
          </button>
          <button onClick={endLiveCall} style={{ padding: '9px 18px', borderRadius: '8px', border: 'none', background: '#dc2626', color: '#fff', fontWeight: 700, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
            <PhoneOff size={15} /> End Call
          </button>
        </div>
      </KidsModal>
    </div>
  );
}

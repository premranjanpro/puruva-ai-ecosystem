import React, { useState, useEffect, useRef } from 'react';
import { Room, RoomEvent } from 'livekit-client';
import { 
  PhoneCall, PhoneOff, Mic, MicOff, Volume2, 
  X, Loader2, ShieldCheck, UserCheck, AlertCircle, Clock, User
} from 'lucide-react';

export default function AdminUserCallModal({ isOpen, onClose, targetUser, onCallEnded }) {
  const [callState, setCallState] = useState('idle'); // 'idle' | 'calling' | 'connected' | 'ended'
  const [callDuration, setCallDuration] = useState(0);
  const [isMuted, setIsMuted] = useState(false);
  const [errorMessage, setErrorMessage] = useState('');
  const [activeCallInfo, setActiveCallInfo] = useState(null);
  const [audioBars, setAudioBars] = useState([12, 18, 14, 22, 16, 26, 12, 20]);
  const [remoteParticipantConnected, setRemoteParticipantConnected] = useState(false);

  const roomRef = useRef(null);
  const timerRef = useRef(null);
  const audioContainerRef = useRef(null);
  const callDurationRef = useRef(0);
  const activeCallInfoRef = useRef(null);

  useEffect(() => {
    callDurationRef.current = callDuration;
  }, [callDuration]);

  // Clean up when modal closes or unmounts
  useEffect(() => {
    return () => {
      cleanupCallSession();
    };
  }, []);

  // When modal is opened with a target user, initiate call automatically
  useEffect(() => {
    if (isOpen && targetUser && callState === 'idle') {
      startAdminCall();
    }
    if (!isOpen) {
      cleanupCallSession();
      setCallState('idle');
      setCallDuration(0);
      setErrorMessage('');
      setActiveCallInfo(null);
      setRemoteParticipantConnected(false);
    }
  }, [isOpen, targetUser]);

  const cleanupCallSession = () => {
    if (timerRef.current) {
      clearInterval(timerRef.current);
      timerRef.current = null;
    }
    if (roomRef.current) {
      try {
        roomRef.current.disconnect();
      } catch (e) {
        console.warn('Error disconnecting LiveKit room:', e);
      }
      roomRef.current = null;
    }
    if (audioContainerRef.current) {
      audioContainerRef.current.innerHTML = '';
    }
  };

  const startAdminCall = async () => {
    if (!targetUser) return;
    setCallState('calling');
    setErrorMessage('');
    setCallDuration(0);
    setRemoteParticipantConnected(false);

    try {
      const apiUrl = window.location.hostname === 'localhost' 
        ? 'http://localhost:5063' 
        : `http://${window.location.hostname}:5063`;

      console.log(`[AdminUserCall] Starting call to user: ${targetUser.id} (${targetUser.name || targetUser.phone})`);
      
      const res = await fetch(`${apiUrl}/api/admin/calls/start-user-call`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${localStorage.getItem('admin_token') || 'ADMIN_SUPER_DEV_SECRET'}`
        },
        body: JSON.stringify({
          TargetUserId: targetUser.id
        })
      });

      if (!res.ok) {
        const errorText = await res.text();
        throw new Error(errorText || `Failed to initiate call (${res.status})`);
      }

      const sessionData = await res.json();
      console.log('[AdminUserCall] Session created:', sessionData);
      setActiveCallInfo(sessionData);
      activeCallInfoRef.current = sessionData;

      // Determine LiveKit WebSocket URL
      let wsUrl = sessionData.liveKitUrl;
      if (wsUrl.includes('localhost') && window.location.hostname !== 'localhost') {
        wsUrl = wsUrl.replace('localhost', window.location.hostname);
      }

      // Initialize LiveKit WebRTC Room
      const room = new Room({
        adaptiveStream: true,
        dynacast: true,
      });
      roomRef.current = room;

      // Handle incoming audio tracks from the remote user
      room.on(RoomEvent.TrackSubscribed, (track, publication, participant) => {
        if (track.kind === 'audio') {
          console.log(`[AdminUserCall] Subscribed to Audio Track from: ${participant.identity}`);
          const element = track.attach();
          element.autoplay = true;
          if (audioContainerRef.current) {
            audioContainerRef.current.appendChild(element);
          }
          setRemoteParticipantConnected(true);
        }
      });

      room.on(RoomEvent.TrackUnsubscribed, (track) => {
        track.detach();
      });

      room.on(RoomEvent.ParticipantConnected, (participant) => {
        console.log(`[AdminUserCall] Remote participant joined: ${participant.identity}`);
        setRemoteParticipantConnected(true);
      });

      room.on(RoomEvent.ParticipantDisconnected, (participant) => {
        console.log(`[AdminUserCall] Remote participant left: ${participant.identity}`);
        handleCallDisconnectedCleanly();
      });

      // Dynamic Audio Amplitude Reaction
      room.on(RoomEvent.ActiveSpeakersChanged, (speakers) => {
        if (speakers && speakers.length > 0) {
          const maxLevel = Math.max(...speakers.map(s => s.audioLevel || 0));
          const factor = Math.min(1, maxLevel * 3.5);
          setAudioBars([
            Math.floor(10 + factor * 26),
            Math.floor(14 + factor * 32),
            Math.floor(8 + factor * 20),
            Math.floor(16 + factor * 36),
            Math.floor(12 + factor * 28),
            Math.floor(18 + factor * 34),
            Math.floor(10 + factor * 22),
            Math.floor(15 + factor * 30),
          ]);
        } else {
          setAudioBars([10, 14, 8, 14, 10, 16, 10, 12]);
        }
      });

      room.on(RoomEvent.Disconnected, () => {
        console.log('[AdminUserCall] LiveKit room disconnected');
        handleCallDisconnectedCleanly();
      });

      console.log(`[AdminUserCall] Connecting to WebRTC Room: ${sessionData.roomName}...`);
      await room.connect(wsUrl, sessionData.token);

      // Publish local mic
      await room.localParticipant.setMicrophoneEnabled(true);
      setIsMuted(false);

      setCallState('connected');

      // Start call duration timer
      timerRef.current = setInterval(() => {
        setCallDuration(prev => prev + 1);
      }, 1000);

    } catch (err) {
      console.error('[AdminUserCall] Call error:', err);
      setErrorMessage(err.message || 'Could not connect call. Check microphone access or server status.');
      setCallState('idle');
      cleanupCallSession();
    }
  };

  const handleToggleMute = async () => {
    if (!roomRef.current) return;
    try {
      const nextMuted = !isMuted;
      await roomRef.current.localParticipant.setMicrophoneEnabled(!nextMuted);
      setIsMuted(nextMuted);
    } catch (err) {
      console.error('Failed to toggle mute:', err);
    }
  };

  const handleEndCall = async () => {
    setCallState('ended');
    const finalDuration = callDurationRef.current;
    const session = activeCallInfoRef.current;

    cleanupCallSession();

    if (session && session.sessionId) {
      try {
        const apiUrl = window.location.hostname === 'localhost' 
          ? 'http://localhost:5063' 
          : `http://${window.location.hostname}:5063`;

        await fetch(`${apiUrl}/api/calls/end`, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${localStorage.getItem('admin_token') || 'ADMIN_SUPER_DEV_SECRET'}`
          },
          body: JSON.stringify({
            sessionId: session.sessionId,
            reason: 'admin_ended_call',
            durationSeconds: finalDuration
          })
        });
      } catch (err) {
        console.warn('Could not post end-call telemetry:', err);
      }
    }

    if (onCallEnded) {
      onCallEnded(finalDuration);
    }
  };

  const handleCallDisconnectedCleanly = () => {
    if (callState === 'ended') return;
    setCallState('ended');
    cleanupCallSession();
    if (onCallEnded) {
      onCallEnded(callDurationRef.current);
    }
  };

  const formatTime = (seconds) => {
    const mins = Math.floor(seconds / 60);
    const secs = seconds % 60;
    return `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
  };

  if (!isOpen) return null;

  return (
    <div style={{
      position: 'fixed',
      inset: 0,
      zIndex: 99999,
      backgroundColor: 'rgba(15, 23, 42, 0.75)',
      backdropFilter: 'blur(8px)',
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      padding: '1rem',
      animation: 'fadeIn 0.2s ease-out'
    }}>
      {/* Hidden audio element container for incoming stream */}
      <div ref={audioContainerRef} style={{ display: 'none' }} />

      <div style={{
        background: 'linear-gradient(135deg, #1E293B 0%, #0F172A 100%)',
        borderRadius: '24px',
        border: '1px solid rgba(255, 255, 255, 0.1)',
        boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.5), 0 0 40px rgba(59, 130, 246, 0.15)',
        width: '100%',
        maxWidth: '460px',
        color: '#FFFFFF',
        position: 'relative',
        overflow: 'hidden',
        padding: '2rem 1.75rem'
      }}>
        {/* Top Header */}
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1.5rem' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <span style={{
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              width: '28px',
              height: '28px',
              borderRadius: '8px',
              background: 'rgba(59, 130, 246, 0.2)',
              color: '#60A5FA'
            }}>
              <ShieldCheck size={16} />
            </span>
            <span style={{ fontSize: '13px', fontWeight: 600, letterSpacing: '0.04em', textTransform: 'uppercase', color: '#94A3B8' }}>
              Admin Direct Voice Dispatch
            </span>
          </div>

          <button 
            onClick={() => {
              if (callState === 'connected' || callState === 'calling') {
                handleEndCall();
              }
              onClose();
            }}
            style={{
              background: 'rgba(255, 255, 255, 0.08)',
              border: 'none',
              borderRadius: '50%',
              width: '32px',
              height: '32px',
              color: '#94A3B8',
              cursor: 'pointer',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              transition: 'all 0.2s'
            }}
            onMouseOver={(e) => e.currentTarget.style.color = '#FFFFFF'}
            onMouseOut={(e) => e.currentTarget.style.color = '#94A3B8'}
          >
            <X size={18} />
          </button>
        </div>

        {/* User Profile Spotlight */}
        <div style={{ textAlign: 'center', margin: '1rem 0 1.5rem' }}>
          <div style={{ position: 'relative', display: 'inline-block' }}>
            {/* Animated Glow Rings when in call */}
            {callState === 'connected' && (
              <div style={{
                position: 'absolute',
                inset: '-12px',
                borderRadius: '50%',
                background: 'radial-gradient(circle, rgba(16, 185, 129, 0.35) 0%, rgba(16, 185, 129, 0) 70%)',
                animation: 'pulseGlow 2s infinite ease-in-out',
                zIndex: 0
              }} />
            )}
            {callState === 'calling' && (
              <div style={{
                position: 'absolute',
                inset: '-12px',
                borderRadius: '50%',
                background: 'radial-gradient(circle, rgba(59, 130, 246, 0.35) 0%, rgba(59, 130, 246, 0) 70%)',
                animation: 'pulseGlow 1.5s infinite ease-in-out',
                zIndex: 0
              }} />
            )}

            <div style={{
              position: 'relative',
              zIndex: 1,
              width: '84px',
              height: '84px',
              borderRadius: '50%',
              background: 'linear-gradient(135deg, #3B82F6 0%, #1D4ED8 100%)',
              border: '3px solid rgba(255, 255, 255, 0.2)',
              boxShadow: '0 8px 24px rgba(0,0,0,0.3)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              overflow: 'hidden',
              flexShrink: 0
            }}>
              {(!targetUser?.profile_icon || targetUser.profile_icon === 'neutral_voice' || targetUser.profile_icon === 'admin_shield' || targetUser.profile_icon.length > 4) 
                ? (targetUser?.role === 'admin' ? '🛡️' : (targetUser?.gender === 'female' ? '👩' : (targetUser?.gender === 'male' ? '👨' : '👤'))) 
                : targetUser.profile_icon}
            </div>
          </div>

          <h3 style={{ fontSize: '20px', fontWeight: 700, margin: '1rem 0 0.25rem', color: '#F8FAFC' }}>
            {targetUser?.name || targetUser?.full_name || 'App User'}
          </h3>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px', color: '#94A3B8', fontSize: '13px' }}>
            <span>{targetUser?.phone || targetUser?.mobile || 'No Phone Registered'}</span>
            <span>•</span>
            <span style={{
              background: targetUser?.role === 'host' ? 'rgba(236, 72, 153, 0.2)' : 'rgba(59, 130, 246, 0.2)',
              color: targetUser?.role === 'host' ? '#F472B6' : '#60A5FA',
              padding: '2px 8px',
              borderRadius: '999px',
              fontSize: '11px',
              fontWeight: 600,
              textTransform: 'uppercase'
            }}>
              {targetUser?.role || 'user'}
            </span>
          </div>
        </div>

        {/* Call State / Timer Display */}
        <div style={{
          background: 'rgba(255, 255, 255, 0.04)',
          border: '1px solid rgba(255, 255, 255, 0.08)',
          borderRadius: '16px',
          padding: '1.25rem',
          textAlign: 'center',
          marginBottom: '1.5rem'
        }}>
          {callState === 'calling' && (
            <div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px', color: '#60A5FA', fontWeight: 600, marginBottom: '6px' }}>
                <Loader2 size={16} className="animate-spin" />
                <span>Ringing User Device...</span>
              </div>
              <p style={{ fontSize: '12px', color: '#94A3B8', margin: 0 }}>
                Dispatched high-priority push & SignalR wake-up notice to app
              </p>
            </div>
          )}

          {callState === 'connected' && (
            <div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px', color: '#34D399', fontSize: '12px', fontWeight: 600, marginBottom: '6px' }}>
                <span style={{ width: '8px', height: '8px', borderRadius: '50%', background: '#10B981', display: 'inline-block' }} />
                <span>{remoteParticipantConnected ? 'Live 2-Way WebRTC Audio' : 'Waiting for User to Answer...'}</span>
              </div>
              <div style={{ fontSize: '32px', fontWeight: 700, fontFamily: 'monospace', letterSpacing: '2px', color: '#FFFFFF', margin: '4px 0 10px' }}>
                {formatTime(callDuration)}
              </div>

              {/* Dynamic Sound Waveform Bars */}
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '5px', height: '36px' }}>
                {audioBars.map((height, idx) => (
                  <div 
                    key={idx}
                    style={{
                      width: '4px',
                      height: `${Math.max(6, height)}px`,
                      background: isMuted ? '#64748B' : 'linear-gradient(180deg, #60A5FA 0%, #3B82F6 100%)',
                      borderRadius: '999px',
                      transition: 'height 0.1s ease-in-out'
                    }}
                  />
                ))}
              </div>
            </div>
          )}

          {callState === 'ended' && (
            <div>
              <div style={{ color: '#F87171', fontWeight: 600, fontSize: '15px', marginBottom: '4px' }}>
                Call Ended
              </div>
              <p style={{ fontSize: '13px', color: '#94A3B8', margin: 0 }}>
                Total Duration: <strong style={{ color: '#FFFFFF' }}>{formatTime(callDuration)}</strong> (Zero charge admin dispatch)
              </p>
            </div>
          )}

          {callState === 'idle' && (
            <div style={{ color: '#94A3B8', fontSize: '13px' }}>
              Ready to initiate WebRTC voice session
            </div>
          )}
        </div>

        {/* Error Alert if any */}
        {errorMessage && (
          <div style={{
            background: 'rgba(239, 68, 68, 0.15)',
            border: '1px solid rgba(239, 68, 68, 0.3)',
            borderRadius: '12px',
            padding: '10px 12px',
            marginBottom: '1.25rem',
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            color: '#FCA5A5',
            fontSize: '12px'
          }}>
            <AlertCircle size={16} style={{ flexShrink: 0 }} />
            <span>{errorMessage}</span>
          </div>
        )}

        {/* Call Action Controls */}
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '16px' }}>
          {callState === 'connected' && (
            <button
              onClick={handleToggleMute}
              style={{
                background: isMuted ? 'rgba(239, 68, 68, 0.2)' : 'rgba(255, 255, 255, 0.1)',
                border: isMuted ? '1px solid #EF4444' : '1px solid rgba(255, 255, 255, 0.15)',
                color: isMuted ? '#F87171' : '#FFFFFF',
                borderRadius: '50%',
                width: '56px',
                height: '56px',
                cursor: 'pointer',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                transition: 'all 0.2s',
                boxShadow: '0 4px 12px rgba(0,0,0,0.2)'
              }}
              title={isMuted ? 'Unmute Microphone' : 'Mute Microphone'}
            >
              {isMuted ? <MicOff size={22} /> : <Mic size={22} />}
            </button>
          )}

          {(callState === 'connected' || callState === 'calling') && (
            <button
              onClick={handleEndCall}
              style={{
                background: 'linear-gradient(135deg, #EF4444 0%, #DC2626 100%)',
                border: 'none',
                borderRadius: '50%',
                width: '64px',
                height: '64px',
                color: '#FFFFFF',
                cursor: 'pointer',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                boxShadow: '0 8px 24px rgba(239, 68, 68, 0.4)',
                transition: 'transform 0.15s ease, box-shadow 0.15s ease'
              }}
              onMouseDown={(e) => e.currentTarget.style.transform = 'scale(0.94)'}
              onMouseUp={(e) => e.currentTarget.style.transform = 'scale(1)'}
              title="Hang Up"
            >
              <PhoneOff size={26} />
            </button>
          )}

          {callState === 'ended' && (
            <div style={{ display: 'flex', gap: '12px', width: '100%' }}>
              <button
                onClick={startAdminCall}
                style={{
                  flex: 1,
                  background: 'linear-gradient(135deg, #3B82F6 0%, #2563EB 100%)',
                  border: 'none',
                  borderRadius: '12px',
                  padding: '12px',
                  color: '#FFFFFF',
                  fontWeight: 600,
                  fontSize: '14px',
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '8px'
                }}
              >
                <PhoneCall size={16} />
                Call Again
              </button>
              <button
                onClick={onClose}
                style={{
                  flex: 1,
                  background: 'rgba(255, 255, 255, 0.08)',
                  border: '1px solid rgba(255, 255, 255, 0.15)',
                  borderRadius: '12px',
                  padding: '12px',
                  color: '#FFFFFF',
                  fontWeight: 600,
                  fontSize: '14px',
                  cursor: 'pointer'
                }}
              >
                Close Window
              </button>
            </div>
          )}

          {callState === 'idle' && (
            <button
              onClick={startAdminCall}
              style={{
                width: '100%',
                background: 'linear-gradient(135deg, #10B981 0%, #059669 100%)',
                border: 'none',
                borderRadius: '14px',
                padding: '14px',
                color: '#FFFFFF',
                fontWeight: 600,
                fontSize: '15px',
                cursor: 'pointer',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                gap: '8px',
                boxShadow: '0 4px 16px rgba(16, 185, 129, 0.3)'
              }}
            >
              <PhoneCall size={18} />
              Start Voice Call Now
            </button>
          )}
        </div>
      </div>
    </div>
  );
}

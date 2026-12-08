import React, { useState, useEffect, useRef } from 'react';
import { Room, RoomEvent } from 'livekit-client';
import { 
  Bot, PhoneCall, PhoneOff, Mic, MicOff, Volume2, 
  Sparkles, X, Loader2, CheckCircle2, ShieldAlert
} from 'lucide-react';

const PERSONAS = [
  {
    id: 'persona_role_cab_booking',
    name: 'Cab Booking Assistant',
    subtitle: 'Voice Cab Booking & Live Rate Card Fare Estimate',
    icon: '🚕',
    badge: 'Travel & Cab',
    color: '#F59E0B',
    bgLight: '#FFFBEB',
  },
  {
    id: 'persona_role_hr_job',
    name: 'HR Job Screening Officer',
    subtitle: 'Candidate Role, Location & Salary Screening',
    icon: '💼',
    badge: 'Hiring & Jobs',
    color: '#0284C7',
    bgLight: '#F0F9FF',
  },
  {
    id: 'persona_role_hr_interview',
    name: 'HR Job Interviewer',
    subtitle: 'Mock Interviews & Behavioral Feedback',
    icon: '👔',
    badge: 'Career',
    color: '#3B82F6',
    bgLight: '#EFF6FF',
  },
  {
    id: 'persona_role_kids_learning',
    name: 'Kids Learning Buddy',
    subtitle: 'Bedtime Stories, Rhymes & Science Curiosity',
    icon: '🧸',
    badge: 'Education',
    color: '#F59E0B',
    bgLight: '#FFFBEB',
  },
  {
    id: 'persona_role_romantic_chat',
    name: 'Romantic Companion',
    subtitle: 'Sweet, Emotionally Caring & Late-Night Talks',
    icon: '💖',
    badge: 'Companionship',
    color: '#EC4899',
    bgLight: '#FDF2F8',
  },
  {
    id: 'persona_role_parents_care',
    name: 'Parents Care Assistant',
    subtitle: 'Health, Blood Pressure, Routine & Medicine Checks',
    icon: '🩺',
    badge: 'Family & Health',
    color: '#10B981',
    bgLight: '#ECFDF5',
  },
  {
    id: 'persona_role_english_tutor',
    name: 'Spoken English Coach',
    subtitle: 'Fluency practice with helpful Hinglish tips',
    icon: '🎓',
    badge: 'Learning',
    color: '#8B5CF6',
    bgLight: '#F5F3FF',
  }
];

const LANGUAGES = [
  { id: 'hindi', label: 'हिन्दी (Hindi)', flag: '🇮🇳' },
  { id: 'hinglish', label: 'Hinglish', flag: '🗣️' },
  { id: 'english', label: 'English (India)', flag: '🇬🇧' }
];

const GENDERS = [
  { id: 'female', label: 'Female Character', voiceDesc: 'Swara / Neerja', icon: '👩' },
  { id: 'male', label: 'Male Character', voiceDesc: 'Madhur / Prabhat', icon: '👨' }
];

export default function AdminAiCallModal({ isOpen, onClose, onCallCompleted }) {
  // Selection states
  const [selectedPersonaId, setSelectedPersonaId] = useState('persona_role_hr_interview');
  const [selectedLanguage, setSelectedLanguage] = useState('hinglish');
  const [selectedGender, setSelectedGender] = useState('female');

  // Call states: 'idle' | 'connecting' | 'connected' | 'rating' | 'disconnecting'
  const [callState, setCallState] = useState('idle');
  const [callDuration, setCallDuration] = useState(0);
  const [isMuted, setIsMuted] = useState(false);
  const [errorMessage, setErrorMessage] = useState('');
  const [activeCallInfo, setActiveCallInfo] = useState(null);

  // Subtitles & Audio reactive states
  const [liveSubtitle, setLiveSubtitle] = useState('');
  const [subtitleSpeaker, setSubtitleSpeaker] = useState('ai');
  const [audioBars, setAudioBars] = useState([12, 20, 15, 28, 18, 24, 14, 22]);

  // Post-call rating state
  const [starRating, setStarRating] = useState(5);
  const [feedbackNote, setFeedbackNote] = useState('');
  const [isSubmittingRating, setIsSubmittingRating] = useState(false);

  // References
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
    if (!isOpen && roomRef.current) {
      handleEndCall();
    }
  }, [isOpen]);

  const handleStartCall = async () => {
    setErrorMessage('');
    setCallState('connecting');
    setCallDuration(0);

    try {
      // 1. Request room credentials from backend
      const res = await fetch('/api/admin/ai/calls/start', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          PersonaId: selectedPersonaId,
          Language: selectedLanguage,
          Gender: selectedGender,
        })
      });

      if (!res.ok) {
        const errorText = await res.text();
        throw new Error(errorText || `Failed to initiate call (${res.status})`);
      }

      const sessionData = await res.json();
      setActiveCallInfo(sessionData);
      activeCallInfoRef.current = sessionData;
      setLiveSubtitle('');

      // Determine LiveKit WebSocket URL (replace localhost if accessing from local network)
      let wsUrl = sessionData.liveKitUrl;
      if (wsUrl.includes('localhost') && window.location.hostname !== 'localhost') {
        wsUrl = wsUrl.replace('localhost', window.location.hostname);
      }

      // 2. Initialize LiveKit WebRTC Room
      const room = new Room({
        adaptiveStream: true,
        dynacast: true,
      });
      roomRef.current = room;

      // Handle incoming audio tracks from the AI Agent
      room.on(RoomEvent.TrackSubscribed, (track, publication, participant) => {
        if (track.kind === 'audio') {
          console.log('[LiveKit Web] Subscribed to AI Audio Track');
          const element = track.attach();
          element.autoplay = true;
          if (audioContainerRef.current) {
            audioContainerRef.current.appendChild(element);
          }
        }
      });

      room.on(RoomEvent.TrackUnsubscribed, (track) => {
        track.detach();
      });

      // Listen for Live Subtitles & Call Control Signals from Data Channel
      room.on(RoomEvent.DataReceived, (payload) => {
        try {
          const str = new TextDecoder().decode(payload);
          const data = JSON.parse(str);
          if (data.type === 'caption' && data.text) {
            setLiveSubtitle(data.text);
            setSubtitleSpeaker(data.speaker || 'ai');
          } else if (data.type === 'call_ended') {
            console.log('[LiveKit Web] Call ended signal received from AI Agent toolchain.');
            handleCallDisconnectedCleanly();
          }
        } catch (e) {
          console.warn('[LiveKit Web] Error decoding data channel packet:', e);
        }
      });

      // Dynamic Audio Amplitude Reaction
      room.on(RoomEvent.ActiveSpeakersChanged, (speakers) => {
        if (speakers && speakers.length > 0) {
          const maxLevel = Math.max(...speakers.map(s => s.audioLevel || 0));
          const heightFactor = Math.min(1, maxLevel * 3.5);
          setAudioBars([
            Math.floor(10 + heightFactor * 26),
            Math.floor(14 + heightFactor * 32),
            Math.floor(8 + heightFactor * 20),
            Math.floor(16 + heightFactor * 36),
            Math.floor(12 + heightFactor * 28),
            Math.floor(18 + heightFactor * 34),
            Math.floor(10 + heightFactor * 22),
            Math.floor(15 + heightFactor * 30),
          ]);
        } else {
          setAudioBars([10, 14, 8, 14, 10, 16, 10, 12]);
        }
      });

      room.on(RoomEvent.Disconnected, () => {
        console.log('[LiveKit Web] Room disconnected');
        handleCallDisconnectedCleanly();
      });

      // 3. Connect to room
      console.log(`[LiveKit Web] Connecting to ${wsUrl}...`);
      await room.connect(wsUrl, sessionData.token);

      // 4. Publish Microphone
      await room.localParticipant.setMicrophoneEnabled(true);
      setIsMuted(false);

      setCallState('connected');

      // Start call timer
      timerRef.current = setInterval(() => {
        setCallDuration((prev) => prev + 1);
      }, 1000);

    } catch (err) {
      console.error('[AdminAiCallModal] Error starting call:', err);
      setErrorMessage(err.message || 'Could not connect to AI Voice Agent. Check microphone permissions.');
      setCallState('idle');
      if (roomRef.current) {
        try { roomRef.current.disconnect(); } catch (e) {}
        roomRef.current = null;
      }
    }
  };

  const handleToggleMute = async () => {
    if (!roomRef.current) return;
    try {
      const nextMuted = !isMuted;
      await roomRef.current.localParticipant.setMicrophoneEnabled(!nextMuted);
      setIsMuted(nextMuted);
    } catch (e) {
      console.error('Failed to toggle mic mute:', e);
    }
  };

  const handleEndCall = async () => {
    if (callState === 'disconnecting' || callState === 'idle') {
      onClose();
      return;
    }

    if (timerRef.current) {
      clearInterval(timerRef.current);
      timerRef.current = null;
    }

    const duration = callDurationRef.current;
    const callId = activeCallInfo?.callId || activeCallInfoRef.current?.callId;

    // Disconnect room
    if (roomRef.current) {
      try {
        roomRef.current.disconnect();
      } catch (e) {
        console.error('Error disconnecting room:', e);
      }
      roomRef.current = null;
    }

    // Clean up audio elements
    if (audioContainerRef.current) {
      audioContainerRef.current.innerHTML = '';
    }

    // Notify backend
    if (callId) {
      try {
        await fetch(`/api/ai/calls/${callId}/end`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            DurationSeconds: duration,
            RecordingFile: `${callId}.wav`
          })
        });
      } catch (e) {
        console.error('Failed to notify backend of call end:', e);
      }
    }

    // Move to rating card experience
    setCallState('rating');
  };

  const handleSubmitRating = async () => {
    const callId = activeCallInfo?.callId || activeCallInfoRef.current?.callId;
    setIsSubmittingRating(true);
    if (callId) {
      try {
        await fetch(`/api/ai/calls/${callId}/rate`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            Rating: starRating,
            Takeaways: liveSubtitle ? `Last interaction: "${liveSubtitle.slice(0, 120)}"` : 'Engaging AI conversation session',
            Feedback: feedbackNote || 'Smooth interactive call via Admin Dashboard'
          })
        });
      } catch (e) {
        console.error('Error submitting call rating:', e);
      }
    }
    setIsSubmittingRating(false);
    setCallState('idle');
    setActiveCallInfo(null);
    if (onCallCompleted) {
      onCallCompleted();
    }
    onClose();
  };

  const handleSkipRating = () => {
    setCallState('idle');
    setActiveCallInfo(null);
    if (onCallCompleted) {
      onCallCompleted();
    }
    onClose();
  };

  const handleCallDisconnectedCleanly = () => {
    if (timerRef.current) {
      clearInterval(timerRef.current);
      timerRef.current = null;
    }
    setCallState('idle');
    setActiveCallInfo(null);
    if (onCallCompleted) {
      onCallCompleted();
    }
  };

  const formatTimer = (secs) => {
    const m = Math.floor(secs / 60).toString().padStart(2, '0');
    const s = (secs % 60).toString().padStart(2, '0');
    return `${m}:${s}`;
  };

  if (!isOpen) return null;

  const currentPersona = PERSONAS.find(p => p.id === selectedPersonaId) || PERSONAS[0];

  return (
    <div style={{
      position: 'fixed',
      top: 0,
      left: 0,
      right: 0,
      bottom: 0,
      backgroundColor: 'rgba(15, 23, 42, 0.75)',
      backdropFilter: 'blur(8px)',
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      zIndex: 9999,
      padding: '20px'
    }}>
      {/* Hidden audio element container for incoming AI Voice */}
      <div ref={audioContainerRef} style={{ display: 'none' }} />

      <div style={{
        background: '#ffffff',
        borderRadius: '24px',
        width: '100%',
        maxWidth: callState === 'connected' || callState === 'connecting' ? '540px' : '680px',
        boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
        overflow: 'hidden',
        border: '1px solid #e2e8f0',
        transition: 'all 0.3s cubic-bezier(0.4, 0, 0.2, 1)'
      }}>
        {/* Modal Header */}
        <div style={{
          padding: '20px 24px',
          borderBottom: '1px solid #f1f5f9',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          background: 'linear-gradient(to right, #f8fafc, #ffffff)'
        }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div style={{
              width: '42px',
              height: '42px',
              borderRadius: '12px',
              background: 'linear-gradient(135deg, #3b82f6, #1d4ed8)',
              color: '#ffffff',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: '0 4px 12px rgba(59, 130, 246, 0.3)'
            }}>
              <Bot size={22} />
            </div>
            <div>
              <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 700, color: '#0f172a' }}>
                Admin AI Voice Call
              </h3>
              <p style={{ margin: '2px 0 0', fontSize: '12px', color: '#64748b' }}>
                Ultra-fast WebRTC voice calling via Groq Whisper & Edge-TTS
              </p>
            </div>
          </div>
          {callState === 'idle' && (
            <button
              onClick={onClose}
              style={{
                background: '#f1f5f9',
                border: 'none',
                borderRadius: '10px',
                width: '36px',
                height: '36px',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: 'pointer',
                color: '#64748b'
              }}
            >
              <X size={18} />
            </button>
          )}
        </div>

        {/* Modal Content */}
        {callState === 'idle' ? (
          /* ================= STEP 1: CONFIGURATION & SELECTION ================= */
          <div style={{ padding: '24px', maxHeight: '75vh', overflowY: 'auto' }}>
            {errorMessage && (
              <div style={{
                marginBottom: '18px',
                padding: '12px 16px',
                borderRadius: '12px',
                background: '#FEF2F2',
                border: '1px solid #FCA5A5',
                color: '#991B1B',
                fontSize: '13px',
                display: 'flex',
                alignItems: 'center',
                gap: '10px'
              }}>
                <ShieldAlert size={18} />
                <span>{errorMessage}</span>
              </div>
            )}

            {/* Persona Selection */}
            <div style={{ marginBottom: '22px' }}>
              <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '10px' }}>
                1. Select AI Persona Character
              </label>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))', gap: '10px' }}>
                {PERSONAS.map((p) => {
                  const isSelected = selectedPersonaId === p.id;
                  return (
                    <div
                      key={p.id}
                      onClick={() => setSelectedPersonaId(p.id)}
                      style={{
                        padding: '14px',
                        borderRadius: '14px',
                        border: isSelected ? `2px solid ${p.color}` : '1px solid #e2e8f0',
                        background: isSelected ? p.bgLight : '#ffffff',
                        cursor: 'pointer',
                        transition: 'all 0.15s ease',
                        position: 'relative'
                      }}
                    >
                      <div style={{ display: 'flex', alignItems: 'flex-start', gap: '12px' }}>
                        <span style={{ fontSize: '26px' }}>{p.icon}</span>
                        <div style={{ flex: 1 }}>
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                            <span style={{ fontSize: '14px', fontWeight: 700, color: '#0f172a' }}>{p.name}</span>
                            <span style={{
                              fontSize: '10px',
                              fontWeight: 700,
                              color: p.color,
                              background: '#ffffff',
                              padding: '2px 8px',
                              borderRadius: '20px',
                              border: `1px solid ${p.color}33`
                            }}>
                              {p.badge}
                            </span>
                          </div>
                          <p style={{ margin: '4px 0 0', fontSize: '12px', color: '#64748b', lineHeight: '1.4' }}>
                            {p.subtitle}
                          </p>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            {/* Language & Gender Selection in 2 columns */}
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '18px', marginBottom: '24px' }}>
              {/* Language */}
              <div>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '8px' }}>
                  2. Speaking Language
                </label>
                <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                  {LANGUAGES.map((lang) => {
                    const isSelected = selectedLanguage === lang.id;
                    return (
                      <button
                        key={lang.id}
                        type="button"
                        onClick={() => setSelectedLanguage(lang.id)}
                        style={{
                          padding: '10px 14px',
                          borderRadius: '10px',
                          border: isSelected ? '2px solid #3b82f6' : '1px solid #e2e8f0',
                          background: isSelected ? '#eff6ff' : '#f8fafc',
                          color: isSelected ? '#1e40af' : '#334155',
                          fontSize: '13px',
                          fontWeight: isSelected ? 700 : 500,
                          cursor: 'pointer',
                          display: 'flex',
                          alignItems: 'center',
                          gap: '10px',
                          textAlign: 'left'
                        }}
                      >
                        <span style={{ fontSize: '18px' }}>{lang.flag}</span>
                        <span>{lang.label}</span>
                      </button>
                    );
                  })}
                </div>
              </div>

              {/* Character Voice Gender */}
              <div>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '8px' }}>
                  3. AI Character Voice
                </label>
                <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                  {GENDERS.map((g) => {
                    const isSelected = selectedGender === g.id;
                    return (
                      <button
                        key={g.id}
                        type="button"
                        onClick={() => setSelectedGender(g.id)}
                        style={{
                          padding: '10px 14px',
                          borderRadius: '10px',
                          border: isSelected ? '2px solid #3b82f6' : '1px solid #e2e8f0',
                          background: isSelected ? '#eff6ff' : '#f8fafc',
                          color: isSelected ? '#1e40af' : '#334155',
                          fontSize: '13px',
                          fontWeight: isSelected ? 700 : 500,
                          cursor: 'pointer',
                          display: 'flex',
                          alignItems: 'center',
                          gap: '10px',
                          textAlign: 'left'
                        }}
                      >
                        <span style={{ fontSize: '18px' }}>{g.icon}</span>
                        <div>
                          <div style={{ fontWeight: 700 }}>{g.label}</div>
                          <div style={{ fontSize: '11px', color: '#64748b' }}>{g.voiceDesc}</div>
                        </div>
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>

            {/* Action Footer */}
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '12px', borderTop: '1px solid #f1f5f9', paddingTop: '18px' }}>
              <button
                type="button"
                onClick={onClose}
                style={{
                  padding: '10px 20px',
                  borderRadius: '10px',
                  border: '1px solid #cbd5e1',
                  background: '#ffffff',
                  color: '#475569',
                  fontSize: '14px',
                  fontWeight: 600,
                  cursor: 'pointer'
                }}
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={handleStartCall}
                style={{
                  padding: '10px 24px',
                  borderRadius: '10px',
                  border: 'none',
                  background: 'linear-gradient(135deg, #2563eb, #1d4ed8)',
                  color: '#ffffff',
                  fontSize: '14px',
                  fontWeight: 700,
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '8px',
                  boxShadow: '0 4px 14px rgba(37, 99, 235, 0.4)'
                }}
              >
                <PhoneCall size={16} />
                Connect AI Voice Call
              </button>
            </div>
          </div>
        ) : callState === 'rating' ? (
          /* ================= STEP 3: POST-CALL SUMMARY & RATING CARD ================= */
          <div style={{
            padding: '32px 28px',
            textAlign: 'center',
            background: 'linear-gradient(180deg, #f8fafc 0%, #ffffff 100%)'
          }}>
            <div style={{
              width: '64px',
              height: '64px',
              margin: '0 auto 16px',
              borderRadius: '50%',
              background: '#ecfdf5',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#10b981',
              boxShadow: '0 4px 12px rgba(16, 185, 129, 0.2)'
            }}>
              <CheckCircle2 size={36} />
            </div>

            <h3 style={{ margin: '0 0 6px', fontSize: '20px', fontWeight: 800, color: '#0f172a' }}>
              Call Completed Successfully
            </h3>
            <p style={{ margin: '0 0 20px', fontSize: '13px', color: '#64748b' }}>
              Conversation with {currentPersona.name} ({selectedLanguage.toUpperCase()})
            </p>

            {/* Duration & Takeaways Info */}
            <div style={{
              background: '#f1f5f9',
              borderRadius: '14px',
              padding: '14px 18px',
              textAlign: 'left',
              marginBottom: '20px',
              fontSize: '13px',
              display: 'flex',
              flexDirection: 'column',
              gap: '6px'
            }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', color: '#334155' }}>
                <span style={{ fontWeight: 600 }}>⏱️ Call Duration:</span>
                <span style={{ fontWeight: 800, color: '#0f172a' }}>{formatTimer(callDurationRef.current)} Mins</span>
              </div>
              <div style={{ display: 'flex', justifyContent: 'space-between', color: '#334155' }}>
                <span style={{ fontWeight: 600 }}>💡 Conversation Takeaways:</span>
                <span style={{ color: '#2563eb', fontWeight: 600, maxWidth: '60%', textAlign: 'right', whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                  {liveSubtitle ? `"${liveSubtitle.slice(0, 45)}..."` : 'AI Voice Session'}
                </span>
              </div>
            </div>

            {/* 5-Star Interactive Rating */}
            <div style={{ marginBottom: '20px' }}>
              <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '8px' }}>
                ⭐ How was the call quality & AI response?
              </label>
              <div style={{ display: 'flex', justifyContent: 'center', gap: '8px' }}>
                {[1, 2, 3, 4, 5].map((star) => (
                  <button
                    key={star}
                    type="button"
                    onClick={() => setStarRating(star)}
                    style={{
                      background: 'none',
                      border: 'none',
                      fontSize: '32px',
                      cursor: 'pointer',
                      color: star <= starRating ? '#f59e0b' : '#cbd5e1',
                      transition: 'transform 0.15s ease',
                      padding: '2px'
                    }}
                    onMouseEnter={(e) => (e.currentTarget.style.transform = 'scale(1.2)')}
                    onMouseLeave={(e) => (e.currentTarget.style.transform = 'scale(1)')}
                  >
                    ★
                  </button>
                ))}
              </div>
            </div>

            {/* Optional Feedback Input */}
            <div style={{ marginBottom: '24px', textAlign: 'left' }}>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#64748b', marginBottom: '6px' }}>
                Feedback / Notes (Optional)
              </label>
              <input
                type="text"
                value={feedbackNote}
                onChange={(e) => setFeedbackNote(e.target.value)}
                placeholder="e.g., Ultra-clear audio, fast Hindi response..."
                style={{
                  width: '100%',
                  padding: '10px 14px',
                  borderRadius: '10px',
                  border: '1px solid #cbd5e1',
                  fontSize: '13px',
                  outline: 'none',
                  boxSizing: 'border-box'
                }}
              />
            </div>

            {/* Action Buttons */}
            <div style={{ display: 'flex', gap: '12px', justifyContent: 'flex-end' }}>
              <button
                type="button"
                onClick={handleSkipRating}
                style={{
                  padding: '10px 18px',
                  borderRadius: '10px',
                  border: '1px solid #cbd5e1',
                  background: '#ffffff',
                  color: '#64748b',
                  fontSize: '13px',
                  fontWeight: 600,
                  cursor: 'pointer'
                }}
              >
                Skip
              </button>
              <button
                type="button"
                onClick={handleSubmitRating}
                disabled={isSubmittingRating}
                style={{
                  padding: '10px 22px',
                  borderRadius: '10px',
                  border: 'none',
                  background: 'linear-gradient(135deg, #2563eb, #1d4ed8)',
                  color: '#ffffff',
                  fontSize: '13px',
                  fontWeight: 700,
                  cursor: isSubmittingRating ? 'not-allowed' : 'pointer',
                  boxShadow: '0 4px 12px rgba(37, 99, 235, 0.35)',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '8px'
                }}
              >
                {isSubmittingRating ? <Loader2 size={15} className="spin" /> : <CheckCircle2 size={16} />}
                Submit Rating & Done
              </button>
            </div>
          </div>
        ) : callState === 'connected' || callState === 'connecting' ? (
          /* ================= STEP 2: ACTIVE LIVEKIT WEBRTC CALL ================= */
          <div style={{
            padding: '36px 24px',
            textAlign: 'center',
            background: 'linear-gradient(180deg, #f8fafc 0%, #ffffff 100%)'
          }}>
            {/* Persona Avatar */}
            <div style={{
              width: '90px',
              height: '90px',
              margin: '0 auto 16px',
              borderRadius: '50%',
              background: currentPersona.bgLight,
              border: `3px solid ${currentPersona.color}`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontSize: '44px',
              boxShadow: `0 8px 24px ${currentPersona.color}33`,
              position: 'relative'
            }}>
              {currentPersona.icon}
              {callState === 'connected' && (
                <span style={{
                  position: 'absolute',
                  bottom: '2px',
                  right: '2px',
                  width: '18px',
                  height: '18px',
                  borderRadius: '50%',
                  background: '#10b981',
                  border: '3px solid #ffffff'
                }} />
              )}
            </div>

            <h3 style={{ margin: '0 0 4px', fontSize: '20px', fontWeight: 800, color: '#0f172a' }}>
              {currentPersona.name}
            </h3>
            <p style={{ margin: '0 0 16px', fontSize: '13px', color: '#64748b' }}>
              Speaking in {selectedLanguage.toUpperCase()} ({selectedGender})
            </p>

            {/* Status / Live Timer */}
            {callState === 'connecting' ? (
              <div style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                padding: '6px 16px',
                borderRadius: '20px',
                background: '#eff6ff',
                color: '#2563eb',
                fontSize: '13px',
                fontWeight: 600,
                marginBottom: '28px'
              }}>
                <Loader2 size={16} className="spin" style={{ animation: 'spin 1s linear infinite' }} />
                Establishing WebRTC Voice Link...
              </div>
            ) : (
              <div style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px',
                padding: '6px 18px',
                borderRadius: '20px',
                background: '#ecfdf5',
                color: '#059669',
                fontSize: '16px',
                fontWeight: 800,
                fontVariantNumeric: 'tabular-nums',
                marginBottom: '20px',
                border: '1px solid #a7f3d0'
              }}>
                <span style={{
                  width: '8px',
                  height: '8px',
                  borderRadius: '50%',
                  background: '#10b981',
                  animation: 'pulse 1.5s infinite'
                }} />
                {formatTimer(callDuration)}
              </div>
            )}

            {/* Live Subtitles / Captions Banner */}
            {liveSubtitle && (
              <div style={{
                background: 'rgba(15, 23, 42, 0.85)',
                color: '#ffffff',
                padding: '10px 18px',
                borderRadius: '12px',
                fontSize: '13px',
                lineHeight: '1.4',
                maxWidth: '85%',
                margin: '0 auto 20px',
                boxShadow: '0 4px 14px rgba(0, 0, 0, 0.2)',
                border: '1px solid rgba(255, 255, 255, 0.1)',
                display: 'flex',
                alignItems: 'center',
                gap: '10px',
                textAlign: 'left'
              }}>
                <span style={{
                  fontSize: '10px',
                  fontWeight: 700,
                  textTransform: 'uppercase',
                  padding: '2px 6px',
                  borderRadius: '4px',
                  background: subtitleSpeaker === 'ai' ? '#3b82f6' : '#10b981',
                  color: '#ffffff',
                  flexShrink: 0
                }}>
                  {subtitleSpeaker === 'ai' ? 'AI' : 'YOU'}
                </span>
                <span style={{ fontStyle: 'italic' }}>{liveSubtitle}</span>
              </div>
            )}

            {/* Dynamic Sound Waveform (reactive to audioBars) */}
            <div style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: '6px',
              height: '48px',
              marginBottom: '32px'
            }}>
              {audioBars.map((height, idx) => (
                <div
                  key={idx}
                  style={{
                    width: '6px',
                    height: `${callState === 'connected' ? height : 8}px`,
                    borderRadius: '4px',
                    background: callState === 'connected'
                      ? 'linear-gradient(to top, #3b82f6, #60a5fa)'
                      : '#cbd5e1',
                    transition: 'height 0.1s ease'
                  }}
                />
              ))}
            </div>

            {/* In-Call Controls Toolbar */}
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '24px' }}>
              {/* Mic Mute / Unmute */}
              <button
                type="button"
                onClick={handleToggleMute}
                disabled={callState !== 'connected'}
                style={{
                  width: '56px',
                  height: '56px',
                  borderRadius: '50%',
                  border: 'none',
                  background: isMuted ? '#ef4444' : '#f1f5f9',
                  color: isMuted ? '#ffffff' : '#334155',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  cursor: callState === 'connected' ? 'pointer' : 'not-allowed',
                  boxShadow: '0 4px 12px rgba(0, 0, 0, 0.08)',
                  transition: 'all 0.15s ease'
                }}
                title={isMuted ? 'Unmute Mic' : 'Mute Mic'}
              >
                {isMuted ? <MicOff size={22} /> : <Mic size={22} />}
              </button>

              {/* End Call Button */}
              <button
                type="button"
                onClick={handleEndCall}
                style={{
                  width: '64px',
                  height: '64px',
                  borderRadius: '50%',
                  border: 'none',
                  background: '#dc2626',
                  color: '#ffffff',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  cursor: 'pointer',
                  boxShadow: '0 6px 20px rgba(220, 38, 38, 0.4)',
                  transition: 'transform 0.15s ease'
                }}
                title="End Call"
              >
                <PhoneOff size={26} />
              </button>
            </div>
          </div>
        ) : null}
      </div>

      <style>{`
        @keyframes soundWave {
          0% { height: 8px; }
          100% { height: 42px; }
        }
        @keyframes pulse {
          0%, 100% { opacity: 1; transform: scale(1); }
          50% { opacity: 0.4; transform: scale(1.2); }
        }
      `}</style>
    </div>
  );
}

import React, { useState, useEffect } from 'react';
import { 
  Bot, PhoneCall, Radio, Zap, CheckCircle2, ArrowRight, ArrowLeft, 
  Sparkles, Users, Clock, Settings2, Sliders, Check, AlertCircle, 
  HelpCircle, Plus, Trash2, ShieldCheck, X
} from 'lucide-react';

const API_BASE = 'http://localhost:5063';

export const TASK_PURPOSES = [
  { id: 'sales', name: 'AI Sales Calls', icon: '💼', desc: 'Outbound sales pitches, product demonstrations, demo bookings' },
  { id: 'lead_generation', name: 'AI Lead Generation', icon: '🎯', desc: 'Qualification of cold & inbound leads, budget & intent check' },
  { id: 'interview', name: 'AI Job Interviews', icon: '💻', desc: 'Candidate screening, STAR questions, scoring & recommendations' },
  { id: 'recruitment', name: 'AI Recruitment Sourcing', icon: '👥', desc: 'Pre-screening, notice period, compensation, availability' },
  { id: 'support', name: 'AI Customer Support', icon: '🎧', desc: 'VIP support, problem resolution, ticket creation' },
  { id: 'follow_up', name: 'AI Follow-up Calls', icon: '📞', desc: 'Nurture previous interactions, feedback, re-engagement' },
  { id: 'appointment', name: 'AI Appointment Booking', icon: '📅', desc: 'Schedule discovery meetings and doctor/service appointments' },
  { id: 'survey', name: 'AI Survey Calls', icon: '📊', desc: 'CSAT, market feedback, post-purchase experience' },
  { id: 'reminder', name: 'AI Reminder Calls', icon: '⏰', desc: 'Payment reminders, renewal notices, event confirmations' },
  { id: 'general', name: 'General Calling & Companion', icon: '🗣️', desc: 'Interactive chat, casual conversations, custom assistant' }
];

export const AI_AGENTS_CATALOG = [
  {
    id: 'persona_role_software_sales',
    name: 'Enterprise Sales Executive',
    role: 'Senior Solutions Consultant',
    voice: 'Swara (Female) / Madhur (Male)',
    flow: 'Introduction → Permission → Discovery → Need ID → Product Value → Objection Handling → CTA / Demo Booking',
    personality: 'Friendly, persuasive, short responses, asks one question at a time'
  },
  {
    id: 'persona_role_hr_interview',
    name: 'Senior Technical Interviewer',
    role: 'HR Technical Recruiter',
    voice: 'Neerja (Female) / Prabhat (Male)',
    flow: 'Icebreaker → Project Experience → Technical Challenge → STAR Behavioral → Salary/Notice → Structured Scoring',
    personality: 'Professional, objective, structured, dynamic follow-ups'
  },
  {
    id: 'persona_role_lead_gen',
    name: 'Lead Qualifier & Discovery Specialist',
    role: 'Inbound / Outbound Lead Specialist',
    voice: 'Swara (Female) / Madhur (Male)',
    flow: 'Greeting → Requirement Verification → Budget & Timeline → Authority Check → Qualification Tagging',
    personality: 'Energetic, helpful, concise, qualification-focused'
  },
  {
    id: 'persona_role_customer_support',
    name: 'Customer Support Representative',
    role: 'Support & Retention Specialist',
    voice: 'Swara (Female) / Madhur (Male)',
    flow: 'Empathetic Greeting → Problem Diagnosis → Solution Step-by-Step → Verification → CSAT Wrap-up',
    personality: 'Empathetic, calm, solution-oriented, active listener'
  }
];

export default function TaskCampaignWizard({ onTaskCreated, onCancel }) {
  const [step, setStep] = useState(1);
  const [providers, setProviders] = useState([]);
  const [callerNumbers, setCallerNumbers] = useState([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState(null);

  // Wizard State
  const [taskData, setTaskData] = useState({
    title: '',
    description: '',
    purpose: 'sales',
    agentId: 'persona_role_software_sales',
    telephonyProviderId: '',
    callerNumberId: null,
    callerNumber: '',
    rawTargets: '',
    targets: [],
    scheduleConfig: {
      calling_hours_start: '09:30',
      calling_hours_end: '18:30',
      timezone: 'Asia/Kolkata',
      max_concurrent_calls: 2
    },
    callRules: {
      max_attempts: 3,
      retry_delay_minutes: 30,
      answer_timeout_seconds: 40,
      recording_enabled: true,
      voicemail_action: 'hangup'
    },
    aiBehavior: {
      language: 'hinglish',
      personality: 'Friendly',
      response_length: 'short',
      objective: 'Qualify lead and book a 15-minute screen share demo this week',
      questions: [
        { id: 'q1', text: 'What is your current requirement or biggest challenge with your existing process?', required: true },
        { id: 'q2', text: 'What is your estimated timeline for implementing an automated solution?', required: true },
        { id: 'q3', text: 'Can we schedule a 15-minute live screen walkthrough tomorrow?', required: true }
      ]
    }
  });

  // Fetch available and active providers for this user/tenant
  useEffect(() => {
    async function loadProviders() {
      try {
        const res = await fetch(`${API_BASE}/api/telephony/credentials`);
        if (res.ok) {
          const data = await res.json();
          const activeOnly = data.filter(p => p.is_active && p.status === 'connected');
          setProviders(activeOnly);

          if (activeOnly.length > 0 && !taskData.telephonyProviderId) {
            setTaskData(prev => ({
              ...prev,
              telephonyProviderId: activeOnly[0].id,
              callerNumber: activeOnly[0].masked_config?.phoneNumber || activeOnly[0].masked_config?.virtualNumber || ''
            }));
            loadNumbersForProvider(activeOnly[0].id);
          }
        }
      } catch (e) {
        console.error(e);
      }
    }
    loadProviders();
  }, []);

  const loadNumbersForProvider = async (providerId) => {
    try {
      const res = await fetch(`${API_BASE}/api/telephony/credentials/${providerId}/numbers`);
      if (res.ok) {
        const data = await res.json();
        setCallerNumbers(data);
        if (data.length > 0) {
          setTaskData(prev => ({
            ...prev,
            callerNumberId: data[0].id,
            callerNumber: data[0].phone_number
          }));
        }
      }
    } catch (e) {
      console.error(e);
    }
  };

  const handleProviderSelect = (pId) => {
    const p = providers.find(item => item.id === pId);
    setTaskData(prev => ({
      ...prev,
      telephonyProviderId: pId,
      callerNumber: p?.masked_config?.phoneNumber || p?.masked_config?.virtualNumber || ''
    }));
    loadNumbersForProvider(pId);
  };

  // Parse raw targets into array
  const parseTargets = () => {
    const lines = taskData.rawTargets.split('\n').map(l => l.trim()).filter(Boolean);
    const parsed = lines.map(line => {
      // Supports "Name, Phone, Company" or "+91XXXXXXXXXX"
      const parts = line.split(',').map(p => p.trim());
      if (parts.length >= 2) {
        return { contactName: parts[0], phoneNumber: parts[1], metadata: { company: parts[2] || '' } };
      }
      return { contactName: 'Lead', phoneNumber: parts[0], metadata: {} };
    });
    setTaskData(prev => ({ ...prev, targets: parsed }));
    return parsed;
  };

  const handleNextStep = () => {
    setError(null);
    if (step === 1) {
      if (!taskData.title.trim()) {
        setError('Please enter a Task Name');
        return;
      }
    }
    if (step === 3) {
      if (!taskData.telephonyProviderId) {
        setError('Please select an active Telephony Provider');
        return;
      }
    }
    if (step === 4) {
      const parsed = parseTargets();
      if (parsed.length === 0) {
        setError('Please enter at least 1 target contact phone number');
        return;
      }
    }
    setStep(prev => Math.min(prev + 1, 7));
  };

  const handleCreateTask = async (startImmediately = false) => {
    setLoading(true);
    setError(null);
    try {
      const payload = {
        title: taskData.title,
        description: taskData.description,
        purpose: taskData.purpose,
        agentId: taskData.agentId,
        telephonyProviderId: taskData.telephonyProviderId,
        callerNumberId: taskData.callerNumberId,
        callerNumber: taskData.callerNumber,
        scheduleConfig: taskData.scheduleConfig,
        callRules: taskData.callRules,
        aiBehaviorConfig: taskData.aiBehavior,
        targets: taskData.targets
      };

      const res = await fetch(`${API_BASE}/api/tasks`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload)
      });

      if (!res.ok) {
        const errData = await res.json();
        throw new Error(errData.message || 'Failed to create task');
      }

      const created = await res.json();

      if (startImmediately && created.id) {
        await fetch(`${API_BASE}/api/tasks/${created.id}/status`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ status: 'running' })
        });
      }

      if (onTaskCreated) onTaskCreated(created);
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  };

  const selectedProviderObj = providers.find(p => p.id === taskData.telephonyProviderId);
  const selectedAgentObj = AI_AGENTS_CATALOG.find(a => a.id === taskData.agentId);

  return (
    <div style={{
      background: '#FFFFFF',
      borderRadius: '20px',
      border: '1px solid #E2E8F0',
      boxShadow: '0 20px 40px -10px rgba(0,0,0,0.06)',
      overflow: 'hidden',
      fontFamily: 'Inter, system-ui, sans-serif'
    }}>
      {/* Wizard Header Bar */}
      <div style={{
        background: 'linear-gradient(135deg, #0F172A 0%, #1E293B 100%)',
        padding: '24px 30px',
        color: '#FFFFFF',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center'
      }}>
        <div>
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px', padding: '3px 10px', borderRadius: '999px', background: 'rgba(59, 130, 246, 0.2)', color: '#93C5FD', fontSize: '11px', fontWeight: 700, marginBottom: '6px' }}>
            <Sparkles size={12} />
            <span>AI VOICE CAMPAIGN CREATOR</span>
          </div>
          <h2 style={{ margin: '0 0 4px 0', fontSize: '20px', fontWeight: 800 }}>
            Create AI Voice Calling Task
          </h2>
          <span style={{ fontSize: '12.5px', color: '#94A3B8' }}>
            Configure task objective, bound telephony carrier, AI behavior, and schedule.
          </span>
        </div>

        {onCancel && (
          <button
            onClick={onCancel}
            style={{ background: 'rgba(255,255,255,0.1)', border: 'none', borderRadius: '10px', padding: '8px', color: '#FFFFFF', cursor: 'pointer' }}
          >
            <X size={18} />
          </button>
        )}
      </div>

      {/* Progress Stepper Tabs */}
      <div style={{
        display: 'grid',
        gridTemplateColumns: 'repeat(7, 1fr)',
        borderBottom: '1px solid #E2E8F0',
        background: '#F8FAFC'
      }}>
        {[
          { num: 1, label: 'Task Details' },
          { num: 2, label: 'AI Agent' },
          { num: 3, label: 'Telephony' },
          { num: 4, label: 'Targets' },
          { num: 5, label: 'Call Rules' },
          { num: 6, label: 'AI Behavior' },
          { num: 7, label: 'Review' }
        ].map(s => {
          const isCurrent = step === s.num;
          const isDone = step > s.num;
          return (
            <div
              key={s.num}
              onClick={() => s.num < step && setStep(s.num)}
              style={{
                padding: '12px 10px',
                textAlign: 'center',
                borderBottom: isCurrent ? '3px solid #3B82F6' : '3px solid transparent',
                background: isCurrent ? '#FFFFFF' : 'transparent',
                cursor: s.num < step ? 'pointer' : 'default',
                transition: 'all 0.2s'
              }}
            >
              <div style={{
                width: '22px',
                height: '22px',
                borderRadius: '50%',
                background: isDone ? '#10B981' : isCurrent ? '#3B82F6' : '#E2E8F0',
                color: isDone || isCurrent ? '#FFFFFF' : '#64748B',
                fontSize: '11px',
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                justifyContent: 'center',
                marginBottom: '4px'
              }}>
                {isDone ? <Check size={13} /> : s.num}
              </div>
              <span style={{ display: 'block', fontSize: '11.5px', fontWeight: isCurrent ? 800 : 600, color: isCurrent ? '#1E3A8A' : '#64748B' }}>
                {s.label}
              </span>
            </div>
          );
        })}
      </div>

      {/* Error Banner */}
      {error && (
        <div style={{ margin: '20px 30px 0', padding: '12px 16px', borderRadius: '10px', background: '#FEE2E2', border: '1px solid #FCA5A5', color: '#B91C1C', fontSize: '13px', fontWeight: 600, display: 'flex', alignItems: 'center', gap: '8px' }}>
          <AlertCircle size={18} />
          {error}
        </div>
      )}

      {/* Wizard Step Body */}
      <div style={{ padding: '30px', minHeight: '380px' }}>

        {/* STEP 1: TASK DETAILS */}
        {step === 1 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <div>
              <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                Campaign / Task Name *
              </label>
              <input
                type="text"
                required
                placeholder="e.g. Q3 Enterprise B2B Demo Booking"
                value={taskData.title}
                onChange={e => setTaskData({ ...taskData, title: e.target.value })}
                style={{ width: '100%', padding: '12px 16px', borderRadius: '10px', border: '1.5px solid #CBD5E1', fontSize: '14px', boxSizing: 'border-box' }}
              />
            </div>

            <div>
              <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                Task Description
              </label>
              <textarea
                rows={2}
                placeholder="Brief summary of why this campaign is being called and intended goals."
                value={taskData.description}
                onChange={e => setTaskData({ ...taskData, description: e.target.value })}
                style={{ width: '100%', padding: '10px 14px', borderRadius: '10px', border: '1.5px solid #CBD5E1', fontSize: '13.5px', boxSizing: 'border-box' }}
              />
            </div>

            <div>
              <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '10px' }}>
                Select Calling Purpose
              </label>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '12px' }}>
                {TASK_PURPOSES.map(p => {
                  const isSel = taskData.purpose === p.id;
                  return (
                    <div
                      key={p.id}
                      onClick={() => setTaskData({ ...taskData, purpose: p.id })}
                      style={{
                        padding: '14px',
                        borderRadius: '12px',
                        border: isSel ? '2px solid #3B82F6' : '1px solid #E2E8F0',
                        background: isSel ? '#EFF6FF' : '#FFFFFF',
                        cursor: 'pointer',
                        display: 'flex',
                        gap: '12px',
                        alignItems: 'flex-start',
                        transition: 'all 0.15s'
                      }}
                    >
                      <span style={{ fontSize: '24px' }}>{p.icon}</span>
                      <div>
                        <strong style={{ fontSize: '13px', color: isSel ? '#1E3A8A' : '#0F172A', display: 'block' }}>
                          {p.name}
                        </strong>
                        <span style={{ fontSize: '11.5px', color: '#64748B', lineHeight: 1.3, display: 'block', marginTop: '2px' }}>
                          {p.desc}
                        </span>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>
        )}

        {/* STEP 2: AI AGENT */}
        {step === 2 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            <h3 style={{ margin: '0 0 6px 0', fontSize: '16px', fontWeight: 800, color: '#0F172A' }}>
              Choose AI Calling Agent
            </h3>
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', gap: '16px' }}>
              {AI_AGENTS_CATALOG.map(agent => {
                const isSel = taskData.agentId === agent.id;
                return (
                  <div
                    key={agent.id}
                    onClick={() => setTaskData({ ...taskData, agentId: agent.id })}
                    style={{
                      padding: '20px',
                      borderRadius: '16px',
                      border: isSel ? '2px solid #3B82F6' : '1px solid #E2E8F0',
                      background: isSel ? '#F8FAFC' : '#FFFFFF',
                      boxShadow: isSel ? '0 8px 20px -4px rgba(59, 130, 246, 0.15)' : 'none',
                      cursor: 'pointer',
                      display: 'flex',
                      flexDirection: 'column',
                      gap: '12px',
                      position: 'relative'
                    }}
                  >
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <div style={{ width: '36px', height: '36px', borderRadius: '10px', background: isSel ? '#3B82F6' : '#F1F5F9', color: isSel ? '#FFFFFF' : '#475569', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                          <Bot size={20} />
                        </div>
                        <div>
                          <strong style={{ fontSize: '15px', color: '#0F172A', display: 'block' }}>{agent.name}</strong>
                          <span style={{ fontSize: '12px', color: '#64748B' }}>{agent.role}</span>
                        </div>
                      </div>
                      {isSel && <CheckCircle2 size={20} color="#3B82F6" />}
                    </div>

                    <div style={{ background: '#FFFFFF', padding: '10px 12px', borderRadius: '10px', border: '1px solid #E2E8F0', fontSize: '12px' }}>
                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>CONVERSATION FLOW</span>
                      <span style={{ color: '#334155' }}>{agent.flow}</span>
                    </div>

                    <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '11.5px', color: '#64748B' }}>
                      <span>Voice: <strong>{agent.voice}</strong></span>
                      <span>Style: <strong>{agent.personality.split(',')[0]}</strong></span>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}

        {/* STEP 3: TELEPHONY PROVIDER & CALLER NUMBER */}
        {step === 3 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <div style={{ background: '#EFF6FF', borderRadius: '12px', padding: '14px 18px', border: '1px solid #BFDBFE', display: 'flex', alignItems: 'center', gap: '10px', color: '#1E40AF', fontSize: '13px' }}>
              <ShieldCheck size={20} />
              <span><strong>Provider-Locking Architecture:</strong> The telephony carrier and caller ID are bound strictly at task creation so calls never accidentally cross carriers or leak credentials.</span>
            </div>

            <div>
              <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '10px' }}>
                Select Connected Telephony Provider *
              </label>

              {providers.length === 0 ? (
                <div style={{ padding: '24px', background: '#FEF2F2', borderRadius: '12px', border: '1px solid #FECACA', color: '#B91C1C', fontSize: '13.5px' }}>
                  No active/connected telephony providers found. Please connect your LiveKit, Twilio, or Exotel credentials first under <strong>Settings ➔ Credential Keys</strong>.
                </div>
              ) : (
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))', gap: '14px' }}>
                  {providers.map(p => {
                    const isSel = taskData.telephonyProviderId === p.id;
                    return (
                      <div
                        key={p.id}
                        onClick={() => handleProviderSelect(p.id)}
                        style={{
                          padding: '16px',
                          borderRadius: '14px',
                          border: isSel ? '2px solid #3B82F6' : '1px solid #E2E8F0',
                          background: isSel ? '#F8FAFC' : '#FFFFFF',
                          cursor: 'pointer',
                          display: 'flex',
                          flexDirection: 'column',
                          gap: '10px'
                        }}
                      >
                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                          <strong style={{ fontSize: '14.5px', color: '#0F172A' }}>{p.name}</strong>
                          <span style={{ fontSize: '11px', fontWeight: 700, padding: '2px 8px', borderRadius: '6px', background: '#DCFCE7', color: '#15803D' }}>
                            CONNECTED
                          </span>
                        </div>
                        <span style={{ fontSize: '12px', color: '#64748B' }}>
                          Provider: <strong>{p.provider_type.toUpperCase()}</strong>
                        </span>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            {selectedProviderObj?.provider_type !== 'livekit' && (
              <div>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Select Outbound Caller ID / Number *
                </label>
                {callerNumbers.length > 0 ? (
                  <select
                    value={taskData.callerNumberId || ''}
                    onChange={e => {
                      const num = callerNumbers.find(n => n.id === e.target.value);
                      setTaskData(prev => ({
                        ...prev,
                        callerNumberId: e.target.value,
                        callerNumber: num?.phone_number || ''
                      }));
                    }}
                    style={{ width: '100%', maxWidth: '400px', padding: '10px 14px', borderRadius: '10px', border: '1.5px solid #CBD5E1', fontSize: '13.5px' }}
                  >
                    {callerNumbers.map(n => (
                      <option key={n.id} value={n.id}>
                        {n.phone_number} {n.friendly_name ? `(${n.friendly_name})` : ''}
                      </option>
                    ))}
                  </select>
                ) : (
                  <input
                    type="text"
                    required
                    placeholder="+15550192834 or +91XXXXXXXXXX"
                    value={taskData.callerNumber}
                    onChange={e => setTaskData({ ...taskData, callerNumber: e.target.value })}
                    style={{ width: '100%', maxWidth: '400px', padding: '10px 14px', borderRadius: '10px', border: '1.5px solid #CBD5E1', fontSize: '13.5px' }}
                  />
                )}
              </div>
            )}
          </div>
        )}

        {/* STEP 4: TARGETS */}
        {step === 4 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            <div>
              <h3 style={{ margin: '0 0 6px 0', fontSize: '16px', fontWeight: 800, color: '#0F172A' }}>
                Import Target Contacts / Leads
              </h3>
              <p style={{ margin: 0, fontSize: '13px', color: '#64748B' }}>
                Paste phone numbers and names (one per line, format: <code>Contact Name, Phone Number, Organization</code>).
              </p>
            </div>

            <textarea
              rows={8}
              placeholder={`Prem Ranjan, +919876543210, Tech Corp\nAnanya Sharma, +919811223344, Retail Hub\nRahul Verma, +919988776655, Digital Media`}
              value={taskData.rawTargets}
              onChange={e => setTaskData({ ...taskData, rawTargets: e.target.value })}
              style={{
                width: '100%',
                padding: '12px 16px',
                borderRadius: '12px',
                border: '1.5px solid #CBD5E1',
                fontSize: '13.5px',
                fontFamily: 'monospace',
                boxSizing: 'border-box'
              }}
            />

            <div style={{ fontSize: '12.5px', color: '#64748B' }}>
              Contacts count: <strong>{taskData.rawTargets.split('\n').filter(l => l.trim()).length}</strong>
            </div>
          </div>
        )}

        {/* STEP 5: CALL RULES */}
        {step === 5 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <h3 style={{ margin: 0, fontSize: '16px', fontWeight: 800, color: '#0F172A' }}>
              Execution & Retry Rules
            </h3>

            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '16px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Max Retry Attempts
                </label>
                <select
                  value={taskData.callRules.max_attempts}
                  onChange={e => setTaskData({
                    ...taskData,
                    callRules: { ...taskData.callRules, max_attempts: parseInt(e.target.value, 10) }
                  })}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                >
                  <option value={1}>1 attempt (No retries)</option>
                  <option value={2}>2 attempts</option>
                  <option value={3}>3 attempts (Recommended)</option>
                  <option value={5}>5 attempts</option>
                </select>
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Retry Delay (Minutes)
                </label>
                <input
                  type="number"
                  min={5}
                  value={taskData.callRules.retry_delay_minutes}
                  onChange={e => setTaskData({
                    ...taskData,
                    callRules: { ...taskData.callRules, retry_delay_minutes: parseInt(e.target.value, 10) }
                  })}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Max Concurrent Lines
                </label>
                <input
                  type="number"
                  min={1}
                  max={20}
                  value={taskData.scheduleConfig.max_concurrent_calls}
                  onChange={e => setTaskData({
                    ...taskData,
                    scheduleConfig: { ...taskData.scheduleConfig, max_concurrent_calls: parseInt(e.target.value, 10) }
                  })}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Calling Window
                </label>
                <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
                  <input
                    type="time"
                    value={taskData.scheduleConfig.calling_hours_start}
                    onChange={e => setTaskData({
                      ...taskData,
                      scheduleConfig: { ...taskData.scheduleConfig, calling_hours_start: e.target.value }
                    })}
                    style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                  />
                  <span>to</span>
                  <input
                    type="time"
                    value={taskData.scheduleConfig.calling_hours_end}
                    onChange={e => setTaskData({
                      ...taskData,
                      scheduleConfig: { ...taskData.scheduleConfig, calling_hours_end: e.target.value }
                    })}
                    style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                  />
                </div>
              </div>
            </div>
          </div>
        )}

        {/* STEP 6: AI BEHAVIOR */}
        {step === 6 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
            <h3 style={{ margin: 0, fontSize: '16px', fontWeight: 800, color: '#0F172A' }}>
              AI Conversation Behavior & Questions
            </h3>

            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '16px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Language
                </label>
                <select
                  value={taskData.aiBehavior.language}
                  onChange={e => setTaskData({
                    ...taskData,
                    aiBehavior: { ...taskData.aiBehavior, language: e.target.value }
                  })}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                >
                  <option value="hinglish">Hinglish (Natural conversational Hindi-English)</option>
                  <option value="english">Indian English</option>
                  <option value="hindi">Pure Hindi (Formal & Polite)</option>
                </select>
              </div>

              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Personality Tone
                </label>
                <select
                  value={taskData.aiBehavior.personality}
                  onChange={e => setTaskData({
                    ...taskData,
                    aiBehavior: { ...taskData.aiBehavior, personality: e.target.value }
                  })}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
                >
                  <option value="Friendly">Friendly & Enthusiastic</option>
                  <option value="Professional">Professional & Formal</option>
                  <option value="Teacher">Supportive / Counselor</option>
                  <option value="Direct">Concise & Direct</option>
                </select>
              </div>
            </div>

            <div>
              <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                Primary Conversation Objective
              </label>
              <input
                type="text"
                value={taskData.aiBehavior.objective}
                onChange={e => setTaskData({
                  ...taskData,
                  aiBehavior: { ...taskData.aiBehavior, objective: e.target.value }
                })}
                placeholder="e.g. Qualify budget and book a 15-minute live screen demo this week"
                style={{ width: '100%', padding: '10px 14px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
              />
            </div>
          </div>
        )}

        {/* STEP 7: REVIEW & LAUNCH */}
        {step === 7 && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <h3 style={{ margin: 0, fontSize: '17px', fontWeight: 800, color: '#0F172A' }}>
              Review Task Configuration
            </h3>

            <div style={{
              background: '#F8FAFC',
              borderRadius: '16px',
              padding: '20px',
              border: '1px solid #E2E8F0',
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
              gap: '16px',
              fontSize: '13px'
            }}>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>TASK NAME</span>
                <strong style={{ color: '#0F172A' }}>{taskData.title}</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>PURPOSE</span>
                <strong>{TASK_PURPOSES.find(p => p.id === taskData.purpose)?.name}</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>AI AGENT</span>
                <strong style={{ color: '#2563EB' }}>{selectedAgentObj?.name}</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>TELEPHONY PROVIDER</span>
                <strong style={{ color: '#16A34A' }}>{selectedProviderObj?.name} ({selectedProviderObj?.provider_type?.toUpperCase()})</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>CALLER NUMBER</span>
                <strong>{taskData.callerNumber || 'Default Provider Trunk'}</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>TARGET AUDIENCE</span>
                <strong>{taskData.targets.length} Contact(s)</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>CONCURRENCY</span>
                <strong>{taskData.scheduleConfig.max_concurrent_calls} Concurrent Lines</strong>
              </div>
              <div>
                <span style={{ color: '#64748B', display: 'block', fontSize: '11px', fontWeight: 700 }}>LANGUAGE</span>
                <strong>{taskData.aiBehavior.language.toUpperCase()}</strong>
              </div>
            </div>
          </div>
        )}

      </div>

      {/* Wizard Footer Controls */}
      <div style={{
        padding: '18px 30px',
        borderTop: '1px solid #E2E8F0',
        background: '#F8FAFC',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center'
      }}>
        <button
          disabled={step === 1}
          onClick={() => setStep(prev => Math.max(prev - 1, 1))}
          style={{
            padding: '9px 18px',
            borderRadius: '10px',
            background: '#FFFFFF',
            border: '1px solid #CBD5E1',
            color: step === 1 ? '#CBD5E1' : '#475569',
            fontWeight: 700,
            fontSize: '13px',
            cursor: step === 1 ? 'not-allowed' : 'pointer',
            display: 'inline-flex',
            alignItems: 'center',
            gap: '6px'
          }}
        >
          <ArrowLeft size={15} /> Back
        </button>

        <div style={{ display: 'flex', gap: '12px' }}>
          {step < 7 ? (
            <button
              onClick={handleNextStep}
              style={{
                padding: '9px 24px',
                borderRadius: '10px',
                background: '#2563EB',
                color: '#FFFFFF',
                border: 'none',
                fontWeight: 700,
                fontSize: '13px',
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px'
              }}
            >
              Continue <ArrowRight size={15} />
            </button>
          ) : (
            <>
              <button
                disabled={loading}
                onClick={() => handleCreateTask(false)}
                style={{
                  padding: '9px 20px',
                  borderRadius: '10px',
                  background: '#FFFFFF',
                  border: '1.5px solid #CBD5E1',
                  color: '#334155',
                  fontWeight: 700,
                  fontSize: '13px',
                  cursor: 'pointer'
                }}
              >
                Save as Draft
              </button>
              <button
                disabled={loading}
                onClick={() => handleCreateTask(true)}
                style={{
                  padding: '9px 26px',
                  borderRadius: '10px',
                  background: 'linear-gradient(135deg, #10B981 0%, #059669 100%)',
                  color: '#FFFFFF',
                  border: 'none',
                  fontWeight: 800,
                  fontSize: '13.5px',
                  cursor: 'pointer',
                  boxShadow: '0 8px 18px -4px rgba(16, 185, 129, 0.4)',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '8px'
                }}
              >
                <PhoneCall size={16} />
                {loading ? 'Launching...' : 'Create & Launch Campaign'}
              </button>
            </>
          )}
        </div>
      </div>

    </div>
  );
}

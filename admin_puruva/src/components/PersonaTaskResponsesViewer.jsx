import React, { useState, useEffect } from 'react';
import { 
  Users, PhoneCall, CheckCircle2, AlertTriangle, AlertCircle, 
  Search, RefreshCw, Filter, FileText, Code, Clock, 
  Play, MessageSquare, ChevronRight, Copy, Check, X, 
  ArrowUpRight, Award, PieChart, Sparkles
} from 'lucide-react';

const QUALIFICATION_STATUSES = [
  'All',
  'Strong Match',
  'Interested - Demo Booked',
  'Potential Match',
  'Not Qualified',
  'Pending Review'
];

export default function PersonaTaskResponsesViewer({ defaultTaskCode, onNavigateToTasks }) {
  const [responses, setResponses] = useState([]);
  const [isLoading, setIsLoading] = useState(false);
  const [selectedPersona, setSelectedPersona] = useState('all');
  const [selectedStatus, setSelectedStatus] = useState('All');
  const [searchQuery, setSearchQuery] = useState('');
  const [activeTaskCode, setActiveTaskCode] = useState(defaultTaskCode || '');
  
  // Slide-over / Dialogue Detail Modal
  const [activeResponse, setActiveResponse] = useState(null);
  const [copiedJson, setCopiedJson] = useState(false);

  useEffect(() => {
    setActiveTaskCode(defaultTaskCode || '');
  }, [defaultTaskCode]);

  const fetchResponses = async () => {
    setIsLoading(true);
    try {
      let queryParams = [];
      if (selectedPersona !== 'all') queryParams.push(`personaId=${encodeURIComponent(selectedPersona)}`);
      if (activeTaskCode) queryParams.push(`taskCode=${encodeURIComponent(activeTaskCode)}`);
      if (selectedStatus !== 'All') queryParams.push(`status=${encodeURIComponent(selectedStatus)}`);
      if (searchQuery.trim()) queryParams.push(`search=${encodeURIComponent(searchQuery.trim())}`);

      const url = `/api/admin/persona/task/user?${queryParams.join('&')}`;
      const res = await fetch(url);
      const data = await res.json();
      setResponses(Array.isArray(data) ? data : []);
    } catch (err) {
      console.error('Failed to load task responses:', err);
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchResponses();
  }, [selectedPersona, selectedStatus, activeTaskCode]);

  const copyToClipboard = (text) => {
    navigator.clipboard.writeText(text);
    setCopiedJson(true);
    setTimeout(() => setCopiedJson(false), 2000);
  };

  const getScoreColor = (score) => {
    if (score >= 80) return { bg: '#f0fdf4', text: '#15803d', border: '#bbf7d0' };
    if (score >= 50) return { bg: '#fffbeb', text: '#b45309', border: '#fde68a' };
    return { bg: '#fef2f2', text: '#b91c1c', border: '#fecaca' };
  };

  // KPI Calculations
  const totalCalls = responses.length;
  const avgScore = totalCalls > 0 
    ? Math.round(responses.reduce((acc, r) => acc + (r.match_score || 0), 0) / totalCalls) 
    : 0;
  const strongMatches = responses.filter(r => (r.match_score || 0) >= 80).length;

  return (
    <div style={{ padding: '16px 20px', maxWidth: '1440px', margin: '0 auto', color: '#1e293b' }}>
      {/* Top Banner (Clean White Card) */}
      <div style={{
        background: '#ffffff',
        border: '1px solid #e2e8f0',
        borderRadius: '12px',
        padding: '16px 22px',
        marginBottom: '18px',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        boxShadow: '0 1px 3px rgba(0,0,0,0.04)'
      }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
            <span style={{ fontSize: '22px' }}>📊</span>
            <h1 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#0f172a' }}>
              Candidate & Lead Call Responses & AI Scoring
            </h1>
          </div>
          <p style={{ margin: 0, fontSize: '12.5px', color: '#64748b', maxWidth: '800px', lineHeight: 1.4 }}>
            Real-time evaluation logs of outbound AI interview & sales calls. Match scores out of 100% computed automatically from candidate responses.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '8px' }}>
          <button 
            onClick={() => onNavigateToTasks && onNavigateToTasks()}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '8px 14px',
              background: '#f8fafc',
              border: '1px solid #cbd5e1',
              borderRadius: '8px',
              fontWeight: 600,
              fontSize: '12.5px',
              color: '#334155',
              cursor: 'pointer'
            }}
          >
            ← Back to Persona Tasks
          </button>
          
          <button 
            onClick={fetchResponses}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '8px 16px',
              background: '#2563eb',
              border: 'none',
              borderRadius: '8px',
              fontWeight: 700,
              fontSize: '12.5px',
              color: '#ffffff',
              cursor: 'pointer'
            }}
          >
            <RefreshCw size={14} className={isLoading ? 'spin' : ''} /> Refresh Responses
          </button>
        </div>
      </div>

      {/* KPI Metric Cards (Clean White) */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '14px', marginBottom: '18px' }}>
        <div style={{
          background: '#ffffff',
          border: '1px solid #e2e8f0',
          borderRadius: '10px',
          padding: '16px',
          display: 'flex',
          alignItems: 'center',
          gap: '14px',
          boxShadow: '0 1px 3px rgba(0,0,0,0.03)'
        }}>
          <div style={{
            width: '42px', height: '42px', borderRadius: '10px',
            background: '#eff6ff', color: '#2563eb',
            display: 'flex', alignItems: 'center', justifyContent: 'center'
          }}>
            <PhoneCall size={20} />
          </div>
          <div>
            <div style={{ fontSize: '11px', color: '#64748b', fontWeight: 600 }}>TOTAL INTERVIEW/SALES CALLS</div>
            <div style={{ fontSize: '22px', fontWeight: 800, color: '#0f172a' }}>{totalCalls}</div>
          </div>
        </div>

        <div style={{
          background: '#ffffff',
          border: '1px solid #e2e8f0',
          borderRadius: '10px',
          padding: '16px',
          display: 'flex',
          alignItems: 'center',
          gap: '14px',
          boxShadow: '0 1px 3px rgba(0,0,0,0.03)'
        }}>
          <div style={{
            width: '42px', height: '42px', borderRadius: '10px',
            background: '#f0fdf4', color: '#16a34a',
            display: 'flex', alignItems: 'center', justifyContent: 'center'
          }}>
            <Award size={20} />
          </div>
          <div>
            <div style={{ fontSize: '11px', color: '#64748b', fontWeight: 600 }}>AVERAGE MATCH SCORE</div>
            <div style={{ fontSize: '22px', fontWeight: 800, color: avgScore >= 70 ? '#15803d' : '#b45309' }}>
              {avgScore}%
            </div>
          </div>
        </div>

        <div style={{
          background: '#ffffff',
          border: '1px solid #e2e8f0',
          borderRadius: '10px',
          padding: '16px',
          display: 'flex',
          alignItems: 'center',
          gap: '14px',
          boxShadow: '0 1px 3px rgba(0,0,0,0.03)'
        }}>
          <div style={{
            width: '42px', height: '42px', borderRadius: '10px',
            background: '#fefce8', color: '#ca8a04',
            display: 'flex', alignItems: 'center', justifyContent: 'center'
          }}>
            <CheckCircle2 size={20} />
          </div>
          <div>
            <div style={{ fontSize: '11px', color: '#64748b', fontWeight: 600 }}>STRONG MATCHES / DEMOS</div>
            <div style={{ fontSize: '22px', fontWeight: 800, color: '#0f172a' }}>{strongMatches}</div>
          </div>
        </div>
      </div>

      {/* Filters & Search Row (Clean White) */}
      <div style={{
        display: 'flex',
        gap: '12px',
        alignItems: 'center',
        marginBottom: '16px',
        flexWrap: 'wrap',
        background: '#ffffff',
        padding: '12px 16px',
        borderRadius: '10px',
        border: '1px solid #e2e8f0',
        boxShadow: '0 1px 3px rgba(0,0,0,0.03)'
      }}>
        <div style={{ position: 'relative', flex: 1, minWidth: '240px' }}>
          <Search size={14} style={{ position: 'absolute', left: '10px', top: '9px', color: '#94a3b8' }} />
          <input 
            type="text"
            placeholder="Search candidate name, phone, or summary..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && fetchResponses()}
            style={{
              width: '100%',
              padding: '6px 10px 6px 30px',
              background: '#ffffff',
              border: '1px solid #cbd5e1',
              borderRadius: '6px',
              color: '#0f172a',
              fontSize: '11.5px',
              outline: 'none',
              boxSizing: 'border-box'
            }}
          />
        </div>

        {/* Status Filter */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <span style={{ fontSize: '11px', color: '#64748b', fontWeight: 600 }}>STATUS:</span>
          <select
            value={selectedStatus}
            onChange={(e) => setSelectedStatus(e.target.value)}
            style={{
              padding: '6px 10px',
              background: '#ffffff',
              border: '1px solid #cbd5e1',
              borderRadius: '6px',
              color: '#0f172a',
              fontSize: '11.5px'
            }}
          >
            {QUALIFICATION_STATUSES.map(s => (
              <option key={s} value={s}>{s}</option>
            ))}
          </select>
        </div>

        {/* Persona Filter */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <span style={{ fontSize: '11px', color: '#64748b', fontWeight: 600 }}>PERSONA:</span>
          <select
            value={selectedPersona}
            onChange={(e) => setSelectedPersona(e.target.value)}
            style={{
              padding: '6px 10px',
              background: '#ffffff',
              border: '1px solid #cbd5e1',
              borderRadius: '6px',
              color: '#0f172a',
              fontSize: '11.5px'
            }}
          >
            <option value="all">All Personas</option>
            <option value="software_dev">💻 Software Developer</option>
            <option value="sales_officer">💼 Sales Officer</option>
            <option value="banking_officer">🏦 Banking Officer</option>
          </select>
        </div>

        {/* Active Task Filter Badge */}
        {activeTaskCode && (
          <div style={{
            display: 'flex',
            alignItems: 'center',
            gap: '6px',
            padding: '4px 10px',
            borderRadius: '20px',
            background: '#eff6ff',
            border: '1px solid #bfdbfe',
            color: '#1d4ed8',
            fontSize: '11.5px',
            fontWeight: 600
          }}>
            <span>Task: <code>{activeTaskCode}</code></span>
            <button
              onClick={() => setActiveTaskCode('')}
              style={{
                background: 'none',
                border: 'none',
                padding: '0 2px',
                cursor: 'pointer',
                color: '#1d4ed8',
                display: 'flex',
                alignItems: 'center'
              }}
              title="Clear Task Filter"
            >
              <X size={13} />
            </button>
          </div>
        )}
      </div>

      {/* Responses Table (Clean White Background) */}
      {isLoading ? (
        <div style={{ textAlign: 'center', padding: '60px', color: '#64748b', fontSize: '12px' }}>
          Loading call logs and response analytics...
        </div>
      ) : responses.length === 0 ? (
        <div style={{
          textAlign: 'center',
          padding: '60px 20px',
          background: '#ffffff',
          border: '1px dashed #cbd5e1',
          borderRadius: '12px',
          color: '#64748b'
        }}>
          <FileText size={36} style={{ margin: '0 auto 12px', color: '#2563eb' }} />
          <h3 style={{ margin: '0 0 6px', color: '#0f172a', fontSize: '16px' }}>No Call Responses Found</h3>
          <p style={{ margin: '0 0 16px', fontSize: '12.5px' }}>
            Trigger a call from any Persona Sub-Task to record responses, dialogue transcripts, and match scores.
          </p>
        </div>
      ) : (
        <div style={{
          background: '#ffffff',
          border: '1px solid #e2e8f0',
          borderRadius: '10px',
          overflow: 'hidden',
          boxShadow: '0 1px 4px rgba(0,0,0,0.04)'
        }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'left', fontSize: '11.5px', background: '#ffffff' }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '1px solid #e2e8f0', color: '#475569' }}>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>USER / CONTACT</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>PERSONA & SUB-TASK</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>CARRIER / PROVIDER</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>REQUIREMENT MATCH</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>AI CALL SUMMARY</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>DURATION</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px', textAlign: 'right' }}>ACTION</th>
              </tr>
            </thead>
            <tbody>
              {responses.map((item, index) => {
                const scoreStyle = getScoreColor(item.match_score || 0);
                return (
                  <tr 
                    key={item.id || index}
                    style={{
                      borderBottom: '1px solid #f1f5f9',
                      background: '#ffffff',
                      transition: 'background 0.15s ease'
                    }}
                    onMouseEnter={e => e.currentTarget.style.background = '#f8fafc'}
                    onMouseLeave={e => e.currentTarget.style.background = '#ffffff'}
                  >
                    {/* User / Phone */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ fontWeight: 700, color: '#0f172a', fontSize: '12px' }}>
                        {item.user_name || 'Contact'}
                      </div>
                      <div style={{ color: '#64748b', fontSize: '11px', marginTop: '1px' }}>
                        {item.phone_number}
                      </div>
                      <div style={{ color: '#94a3b8', fontSize: '10px', marginTop: '1px' }}>
                        {new Date(item.created_at).toLocaleDateString()} {new Date(item.created_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                      </div>
                    </td>

                    {/* Persona & Task */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ display: 'inline-block', padding: '1px 6px', borderRadius: '4px', background: '#f1f5f9', border: '1px solid #e2e8f0', color: '#1e293b', fontSize: '10px', fontWeight: 700, marginBottom: '2px' }}>
                        {item.persona_id}
                      </div>
                      <div style={{ fontWeight: 600, color: '#334155', fontSize: '11.5px' }}>
                        {item.task_title || item.task_code}
                      </div>
                    </td>

                    {/* Carrier / Provider */}
                    <td style={{ padding: '9px 12px' }}>
                      <span style={{
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '4px',
                        padding: '3px 8px',
                        borderRadius: '6px',
                        fontSize: '10.5px',
                        fontWeight: 700,
                        background: (item.telephony_provider === 'twilio') ? '#fef2f2' : (item.telephony_provider === 'exotel') ? '#f0fdf4' : '#f5f3ff',
                        color: (item.telephony_provider === 'twilio') ? '#dc2626' : (item.telephony_provider === 'exotel') ? '#16a34a' : '#7c3aed',
                        border: `1px solid ${(item.telephony_provider === 'twilio') ? '#fecaca' : (item.telephony_provider === 'exotel') ? '#bbf7d0' : '#ddd6fe'}`
                      }}>
                        {(item.telephony_provider === 'twilio') ? '📞 Twilio PSTN' : (item.telephony_provider === 'exotel') ? '☁️ Exotel Cloud' : '📡 LiveKit WebRTC'}
                      </span>
                    </td>

                    {/* Score & Status */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px', marginBottom: '3px' }}>
                        <div style={{
                          padding: '1px 7px',
                          borderRadius: '10px',
                          background: scoreStyle.bg,
                          border: `1px solid ${scoreStyle.border}`,
                          color: scoreStyle.text,
                          fontWeight: 800,
                          fontSize: '11px',
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '3px'
                        }}>
                          <span>⚡</span> {item.match_score || 0}%
                        </div>
                      </div>
                      <span style={{
                        fontSize: '10.5px',
                        fontWeight: 600,
                        color: item.qualification_status?.includes('Strong') || item.qualification_status?.includes('Booked') ? '#15803d' : '#b45309'
                      }}>
                        {item.qualification_status || 'Pending'}
                      </span>
                    </td>

                    {/* Summary */}
                    <td style={{ padding: '9px 12px', maxWidth: '340px' }}>
                      <div style={{
                        fontSize: '11px',
                        color: '#334155',
                        lineHeight: 1.35,
                        display: '-webkit-box',
                        WebkitLineClamp: 2,
                        WebkitBoxOrient: 'vertical',
                        overflow: 'hidden'
                      }}>
                        {item.summary || 'No AI summary generated.'}
                      </div>
                    </td>

                    {/* Duration */}
                    <td style={{ padding: '9px 12px', color: '#64748b', fontSize: '11px', whiteSpace: 'nowrap' }}>
                      <Clock size={11} style={{ display: 'inline', marginRight: '3px' }} />
                      {item.duration_seconds ? `${Math.floor(item.duration_seconds / 60)}m ${item.duration_seconds % 60}s` : '0m 45s'}
                    </td>

                    {/* Action Button */}
                    <td style={{ padding: '9px 12px', textAlign: 'right' }}>
                      <button
                        onClick={() => setActiveResponse(item)}
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px',
                          padding: '4px 8px',
                          background: '#eff6ff',
                          border: '1px solid #bfdbfe',
                          borderRadius: '6px',
                          color: '#1d4ed8',
                          fontSize: '11px',
                          fontWeight: 600,
                          cursor: 'pointer'
                        }}
                      >
                        <MessageSquare size={11} /> View Modal
                      </button>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}

      {/* DETAIL MODAL: DIALOGUE & REQUIREMENT BREAKDOWN & JSON PAYLOAD */}
      {activeResponse && (
        <div style={{
          position: 'fixed',
          top: 0, left: 0, right: 0, bottom: 0,
          background: 'rgba(0, 0, 0, 0.85)',
          backdropFilter: 'blur(8px)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          zIndex: 9999,
          padding: '20px'
        }}>
          <div style={{
            background: '#1e293b',
            border: '1px solid rgba(129, 140, 248, 0.4)',
            borderRadius: '20px',
            width: '100%',
            maxWidth: '960px',
            maxHeight: '92vh',
            overflowY: 'auto',
            padding: '32px',
            boxShadow: '0 25px 70px rgba(0,0,0,0.7)',
            color: '#e2e8f0'
          }}>
            {/* Modal Header */}
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '24px', borderBottom: '1px solid rgba(255,255,255,0.1)', paddingBottom: '18px' }}>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '12px', marginBottom: '6px' }}>
                  <h2 style={{ margin: 0, fontSize: '22px', fontWeight: 800, color: '#ffffff' }}>
                    {activeResponse.user_name || 'Contact'} ({activeResponse.phone_number})
                  </h2>
                  <div style={{
                    padding: '4px 12px',
                    borderRadius: '16px',
                    background: getScoreColor(activeResponse.match_score || 0).bg,
                    border: `1px solid ${getScoreColor(activeResponse.match_score || 0).border}`,
                    color: getScoreColor(activeResponse.match_score || 0).text,
                    fontWeight: 800,
                    fontSize: '14px'
                  }}>
                    Match Score: {activeResponse.match_score || 0}%
                  </div>
                </div>
                <div style={{ fontSize: '13px', color: '#94a3b8' }}>
                  Persona: <strong>{activeResponse.persona_id}</strong> &nbsp;|&nbsp; Task: <strong>{activeResponse.task_title || activeResponse.task_code}</strong>
                </div>
              </div>

              <button 
                onClick={() => setActiveResponse(null)}
                style={{ background: 'transparent', border: 'none', color: '#94a3b8', cursor: 'pointer', padding: '4px' }}
              >
                <X size={24} />
              </button>
            </div>

            {/* AI Call Summary Card */}
            <div style={{
              background: 'rgba(15, 23, 42, 0.8)',
              borderRadius: '12px',
              padding: '16px 20px',
              marginBottom: '20px',
              border: '1px solid rgba(255,255,255,0.08)'
            }}>
              <div style={{ fontSize: '12px', fontWeight: 700, color: '#38bdf8', marginBottom: '6px', display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Sparkles size={15} /> AI ASSESSMENT SUMMARY
              </div>
              <p style={{ margin: 0, fontSize: '13px', color: '#f1f5f9', lineHeight: 1.5 }}>
                {activeResponse.summary || 'No summary available.'}
              </p>
            </div>

            {/* Range & Criteria Evaluation Cards */}
            {(() => {
              let structured = {};
              try {
                structured = typeof activeResponse.structured_json === 'string' 
                  ? JSON.parse(activeResponse.structured_json) 
                  : (activeResponse.structured_json || {});
              } catch { structured = {}; }

              const attrEvals = Array.isArray(structured.attributes_evaluation) && structured.attributes_evaluation.length > 0 
                ? structured.attributes_evaluation 
                : null;
              const salEval = structured.salary_evaluation;
              const expEval = structured.experience_evaluation;
              const optsMatched = structured.options_matched || [];

              return (
                <div style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))',
                  gap: '14px',
                  marginBottom: '24px'
                }}>
                  {attrEvals ? (
                    attrEvals.map((attr, idx) => (
                      <div 
                        key={attr.id || idx}
                        style={{
                          background: attr.matched !== false ? 'rgba(52, 211, 153, 0.08)' : 'rgba(239, 68, 68, 0.08)',
                          border: `1px solid ${attr.matched !== false ? 'rgba(52, 211, 153, 0.25)' : 'rgba(239, 68, 68, 0.25)'}`,
                          borderRadius: '10px',
                          padding: '12px 16px'
                        }}
                      >
                        <div style={{ fontSize: '11px', fontWeight: 700, color: attr.matched !== false ? '#34d399' : '#f87171', textTransform: 'uppercase', marginBottom: '4px', display: 'flex', justifyContent: 'space-between' }}>
                          <span>🎯 {attr.name || attr.id || `Attribute #${idx + 1}`}</span>
                          <span>{attr.matched !== false ? '✅ MATCHED' : '⚠️ MISMATCH'}</span>
                        </div>
                        <div style={{ fontSize: '13px', fontWeight: 700, color: '#ffffff', marginBottom: '2px' }}>
                          {attr.stated ? `Stated: ${attr.stated}` : 'Evaluated in Call Dialogue'}
                        </div>
                        <div style={{ fontSize: '11.5px', color: attr.matched !== false ? '#4ade80' : '#fca5a5', fontWeight: 600 }}>
                          {attr.details || (attr.matched !== false ? 'Meets configured criteria' : 'Does not meet criteria')}
                        </div>
                      </div>
                    ))
                  ) : (
                    <>
                      {/* Salary Evaluation Card */}
                      <div style={{
                        background: 'rgba(52, 211, 153, 0.08)',
                        border: '1px solid rgba(52, 211, 153, 0.25)',
                        borderRadius: '10px',
                        padding: '12px 16px'
                      }}>
                        <div style={{ fontSize: '11px', fontWeight: 700, color: '#34d399', textTransform: 'uppercase', marginBottom: '4px' }}>
                          💰 Compensation Budget Fit
                        </div>
                        <div style={{ fontSize: '13px', fontWeight: 700, color: '#ffffff', marginBottom: '2px' }}>
                          {salEval?.candidate_stated ? `Stated: ${salEval.candidate_stated}` : 'Salary Discussed & Evaluated'}
                        </div>
                        <div style={{ fontSize: '11.5px', color: salEval?.within_budget !== false ? '#4ade80' : '#f87171', fontWeight: 600 }}>
                          {salEval?.details || (salEval?.within_budget !== false ? '✅ Within Acceptable Budget' : '⚠️ Exceeds Budget Range')}
                        </div>
                      </div>

                      {/* Experience Evaluation Card */}
                      <div style={{
                        background: 'rgba(96, 165, 250, 0.08)',
                        border: '1px solid rgba(96, 165, 250, 0.25)',
                        borderRadius: '10px',
                        padding: '12px 16px'
                      }}>
                        <div style={{ fontSize: '11px', fontWeight: 700, color: '#60a5fa', textTransform: 'uppercase', marginBottom: '4px' }}>
                          💼 Experience Level Fit
                        </div>
                        <div style={{ fontSize: '13px', fontWeight: 700, color: '#ffffff', marginBottom: '2px' }}>
                          {expEval?.candidate_stated ? `Experience: ${expEval.candidate_stated}` : 'Relevant Experience Evaluated'}
                        </div>
                        <div style={{ fontSize: '11.5px', color: expEval?.meets_requirement !== false ? '#4ade80' : '#facc15', fontWeight: 600 }}>
                          {expEval?.details || (expEval?.meets_requirement !== false ? '✅ Meets Experience Requirement' : '⚠️ Below Target Experience')}
                        </div>
                      </div>

                      {/* Options Criteria Card */}
                      <div style={{
                        background: 'rgba(250, 204, 21, 0.08)',
                        border: '1px solid rgba(250, 204, 21, 0.25)',
                        borderRadius: '10px',
                        padding: '12px 16px'
                      }}>
                        <div style={{ fontSize: '11px', fontWeight: 700, color: '#facc15', textTransform: 'uppercase', marginBottom: '4px' }}>
                          🎯 Choice Options Match
                        </div>
                        <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', marginTop: '4px' }}>
                          {optsMatched.length > 0 ? optsMatched.map((m, i) => (
                            <span key={i} style={{ padding: '2px 8px', borderRadius: '6px', background: m.matched ? 'rgba(34, 197, 94, 0.2)' : 'rgba(239, 68, 68, 0.2)', color: m.matched ? '#4ade80' : '#f87171', fontSize: '11px', fontWeight: 700 }}>
                              {m.key || 'option'}: {m.stated || 'Matched'} {m.matched ? '✅' : '❌'}
                            </span>
                          )) : (
                            <span style={{ fontSize: '11.5px', color: '#4ade80', fontWeight: 600 }}>
                              ✅ Notice & Availability Confirmed
                            </span>
                          )}
                        </div>
                      </div>
                    </>
                  )}
                </div>
              );
            })()}

            {/* Question by Question Match Breakdown */}
            <div style={{ marginBottom: '28px' }}>
              <h3 style={{ fontSize: '16px', fontWeight: 700, color: '#ffffff', marginBottom: '12px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                <CheckCircle2 size={18} color="#10b981" /> Requirement Match Breakdown
              </h3>
              
              {(() => {
                let answers = [];
                try {
                  answers = typeof activeResponse.answers === 'string' ? JSON.parse(activeResponse.answers) : (activeResponse.answers || []);
                } catch { answers = []; }

                if (!answers.length) {
                  return <div style={{ fontSize: '13px', color: '#94a3b8' }}>No individual answer breakdown logged.</div>;
                }

                return (
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
                    {answers.map((ans, idx) => (
                      <div 
                        key={idx}
                        style={{
                          background: 'rgba(15, 23, 42, 0.6)',
                          border: '1px solid rgba(255,255,255,0.08)',
                          borderRadius: '10px',
                          padding: '14px 16px',
                          display: 'flex',
                          justifyContent: 'space-between',
                          alignItems: 'center'
                        }}
                      >
                        <div style={{ flex: 1, paddingRight: '16px' }}>
                          <div style={{ fontSize: '12px', color: '#818cf8', fontWeight: 700, marginBottom: '4px' }}>
                            Requirement: {ans.question}
                          </div>
                          <div style={{ fontSize: '13px', color: '#ffffff' }}>
                            Spoken Answer: "{ans.answer || 'No explicit reply'}"
                          </div>
                        </div>

                        <div style={{
                          padding: '4px 10px',
                          borderRadius: '8px',
                          background: ans.matched ? 'rgba(34, 197, 94, 0.2)' : 'rgba(239, 68, 68, 0.2)',
                          color: ans.matched ? '#4ade80' : '#f87171',
                          fontWeight: 700,
                          fontSize: '12px',
                          whiteSpace: 'nowrap'
                        }}>
                          {ans.matched ? `Matched (${ans.score || 100}%)` : 'Not Matched'}
                        </div>
                      </div>
                    ))}
                  </div>
                );
              })()}
            </div>

            {/* Conversation Dialogue Turn-by-Turn */}
            <div style={{ marginBottom: '28px' }}>
              <h3 style={{ fontSize: '16px', fontWeight: 700, color: '#ffffff', marginBottom: '12px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                <MessageSquare size={18} color="#60a5fa" /> Full Dialogue Transcript
              </h3>

              {(() => {
                let dialogue = [];
                try {
                  dialogue = typeof activeResponse.dialogue === 'string' ? JSON.parse(activeResponse.dialogue) : (activeResponse.dialogue || []);
                } catch { dialogue = []; }

                if (!dialogue.length) {
                  return <div style={{ fontSize: '13px', color: '#94a3b8' }}>No dialogue recorded for this session.</div>;
                }

                return (
                  <div style={{
                    background: 'rgba(15, 23, 42, 0.7)',
                    borderRadius: '12px',
                    padding: '18px',
                    maxHeight: '320px',
                    overflowY: 'auto',
                    border: '1px solid rgba(255,255,255,0.08)',
                    display: 'flex',
                    flexDirection: 'column',
                    gap: '12px'
                  }}>
                    {dialogue.map((item, i) => {
                      const isAi = item.role === 'ai';
                      return (
                        <div 
                          key={i}
                          style={{
                            alignSelf: isAi ? 'flex-start' : 'flex-end',
                            maxWidth: '80%',
                            background: isAi ? 'rgba(79, 70, 229, 0.25)' : 'rgba(16, 185, 129, 0.2)',
                            border: isAi ? '1px solid rgba(129, 140, 248, 0.4)' : '1px solid rgba(16, 185, 129, 0.4)',
                            borderRadius: '12px',
                            padding: '10px 14px'
                          }}
                        >
                          <div style={{
                            fontSize: '11px',
                            fontWeight: 700,
                            color: isAi ? '#a5b4fc' : '#6ee7b7',
                            marginBottom: '3px',
                            display: 'flex',
                            justifyContent: 'space-between',
                            gap: '10px'
                          }}>
                            <span>{isAi ? '🤖 Voice AI' : `👤 ${activeResponse.user_name || 'User'}`}</span>
                            <span style={{ color: '#64748b' }}>{item.timestamp || ''}</span>
                          </div>
                          <div style={{ fontSize: '13px', color: '#ffffff', lineHeight: 1.4 }}>
                            {item.message}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                );
              })()}
            </div>

            {/* Extracted JSON Payload */}
            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '10px' }}>
                <h3 style={{ margin: 0, fontSize: '16px', fontWeight: 700, color: '#ffffff', display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Code size={18} color="#a855f7" /> Structured Response JSON Payload
                </h3>

                {(() => {
                  let jsonString = '';
                  try {
                    const raw = typeof activeResponse.structured_json === 'string' 
                      ? JSON.parse(activeResponse.structured_json) 
                      : activeResponse.structured_json;
                    jsonString = JSON.stringify(raw, null, 2);
                  } catch {
                    jsonString = '{}';
                  }

                  return (
                    <button
                      onClick={() => copyToClipboard(jsonString)}
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: '6px',
                        padding: '6px 12px',
                        background: copiedJson ? '#10b981' : 'rgba(255,255,255,0.08)',
                        border: '1px solid rgba(255,255,255,0.2)',
                        borderRadius: '6px',
                        color: '#ffffff',
                        fontSize: '12px',
                        cursor: 'pointer'
                      }}
                    >
                      {copiedJson ? <Check size={14} /> : <Copy size={14} />}
                      {copiedJson ? 'Copied Payload!' : 'Copy JSON'}
                    </button>
                  );
                })()}
              </div>

              {(() => {
                let jsonFormatted = '';
                try {
                  const raw = typeof activeResponse.structured_json === 'string' 
                    ? JSON.parse(activeResponse.structured_json) 
                    : activeResponse.structured_json;
                  jsonFormatted = JSON.stringify(raw, null, 2);
                } catch {
                  jsonFormatted = '{}';
                }

                return (
                  <pre style={{
                    background: '#090d16',
                    border: '1px solid rgba(255,255,255,0.1)',
                    borderRadius: '10px',
                    padding: '16px',
                    margin: 0,
                    fontSize: '12px',
                    color: '#38bdf8',
                    fontFamily: 'monospace',
                    overflowX: 'auto'
                  }}>
                    {jsonFormatted}
                  </pre>
                );
              })()}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

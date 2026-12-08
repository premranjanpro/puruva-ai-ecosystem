import React, { useState } from 'react';
import { 
  Bot, RefreshCw, PhoneCall, Edit3, Search, Settings, 
  ExternalLink, Check, X, Shield, Sparkles, HelpCircle, Layers, Volume2
} from 'lucide-react';

export default function MasterPersonasTableView({ 
  personas, 
  isLoading, 
  onRefresh, 
  onUpdatePersona, 
  onTriggerDirectCall,
  onTriggerCall,
  isCallingState = {},
  onNavigateToTasks,
  onNavigateToResponses
}) {
  const [selectedCategory, setSelectedCategory] = useState('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [editingPersona, setEditingPersona] = useState(null);
  const [modalTab, setModalTab] = useState('general'); // 'general' | 'script' | 'questions' | 'dial'
  const [targetPhone, setTargetPhone] = useState({});

  // Quick edit rate state
  const [quickRates, setQuickRates] = useState({});

  const categories = ['all', 'Sales & B2B', 'Hiring', 'Travel & Cab', 'Education', 'Games & Fun', 'Companionship', 'Family & Health', 'Learning'];

  const filteredPersonas = personas.filter(p => {
    const matchCat = selectedCategory === 'all' || p.category === selectedCategory;
    const q = searchQuery.toLowerCase();
    const matchQuery = !q || 
      p.name?.toLowerCase().includes(q) || 
      p.id?.toLowerCase().includes(q) || 
      p.role?.toLowerCase().includes(q);
    return matchCat && matchQuery;
  });

  const openModal = (p, tab = 'general') => {
    setEditingPersona({ ...p });
    setModalTab(tab);
  };

  const handleSaveModal = () => {
    if (!editingPersona) return;
    onUpdatePersona(editingPersona.id, {
      RatePerMinute: parseFloat(editingPersona.rate_per_minute) || 3.0,
      TtsEngine: editingPersona.tts_engine || 'edge',
      TtsVoice: editingPersona.tts_voice || 'hi-IN-SwaraNeural',
      GreetingText: editingPersona.greeting_text || '',
      SystemPrompt: editingPersona.system_prompt || '',
      CustomQuestionsJson: typeof editingPersona.custom_questions === 'string' 
        ? editingPersona.custom_questions 
        : JSON.stringify(editingPersona.custom_questions || [])
    });
    setEditingPersona(null);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '14px', color: '#1e293b' }}>
      {/* Top Banner (Clean White Card) */}
      <div style={{
        padding: '14px 18px',
        background: '#ffffff',
        border: '1px solid #e2e8f0',
        borderRadius: '10px',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        flexWrap: 'wrap',
        gap: '12px',
        boxShadow: '0 1px 3px rgba(0,0,0,0.04)'
      }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
            <Bot size={18} color="#2563eb" />
            <h2 style={{ margin: 0, fontSize: '15px', fontWeight: 800, color: '#0f172a' }}>
              AI Master Personas & Rate Cards
            </h2>
            <span style={{ fontSize: '11px', background: '#eff6ff', border: '1px solid #bfdbfe', padding: '2px 8px', borderRadius: '10px', color: '#1d4ed8', fontWeight: 600 }}>
              Caller-Pays Wallet Rule Active
            </span>
          </div>
          <p style={{ margin: 0, fontSize: '12px', color: '#64748b', maxWidth: '820px', lineHeight: 1.4 }}>
            Inbound user calls deduct from user wallet at ₹/min rate. Outbound Admin calls to users are <strong>100% Free</strong>.
            Click any row to open the full configuration modal.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '8px' }}>
          <button 
            onClick={onRefresh}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '6px 12px',
              background: '#f8fafc',
              border: '1px solid #cbd5e1',
              borderRadius: '6px',
              color: '#334155',
              fontSize: '12px',
              fontWeight: 600,
              cursor: 'pointer'
            }}
          >
            <RefreshCw size={13} className={isLoading ? 'spin' : ''} /> Refresh
          </button>
          
          <button 
            onClick={() => onNavigateToTasks && onNavigateToTasks()}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '6px 14px',
              background: '#2563eb',
              border: 'none',
              borderRadius: '6px',
              color: '#ffffff',
              fontSize: '12px',
              fontWeight: 700,
              cursor: 'pointer'
            }}
          >
            <Layers size={13} /> Persona Sub-Tasks →
          </button>
        </div>
      </div>

      {/* Filter & Search Toolbar (Clean White) */}
      <div style={{
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        gap: '12px',
        flexWrap: 'wrap',
        background: '#ffffff',
        padding: '10px 14px',
        borderRadius: '10px',
        border: '1px solid #e2e8f0',
        boxShadow: '0 1px 3px rgba(0,0,0,0.03)'
      }}>
        {/* Category Chips */}
        <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
          {categories.map(cat => (
            <button
              key={cat}
              onClick={() => setSelectedCategory(cat)}
              style={{
                padding: '4px 10px',
                borderRadius: '14px',
                border: selectedCategory === cat ? '1px solid #2563eb' : '1px solid #e2e8f0',
                background: selectedCategory === cat ? '#2563eb' : '#f8fafc',
                color: selectedCategory === cat ? '#ffffff' : '#475569',
                fontSize: '11px',
                fontWeight: selectedCategory === cat ? 700 : 500,
                cursor: 'pointer'
              }}
            >
              {cat === 'all' ? 'All Roles' : cat}
            </button>
          ))}
        </div>

        {/* Search */}
        <div style={{ position: 'relative', width: '220px' }}>
          <Search size={13} style={{ position: 'absolute', left: '10px', top: '9px', color: '#94a3b8' }} />
          <input 
            type="text"
            placeholder="Search personas..."
            value={searchQuery}
            onChange={e => setSearchQuery(e.target.value)}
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
      </div>

      {/* Personas Data Table (Clean White Background) */}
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
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>PERSONA NAME</th>
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>CATEGORY / ROLE</th>
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>RATE (₹/MIN)</th>
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>TTS ENGINE</th>
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>GREETING PREVIEW</th>
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>QUESTIONS</th>
              <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px', textAlign: 'right' }}>ACTIONS</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr>
                <td colSpan={7} style={{ textAlign: 'center', padding: '30px', color: '#64748b' }}>
                  Loading master personas...
                </td>
              </tr>
            ) : filteredPersonas.length === 0 ? (
              <tr>
                <td colSpan={7} style={{ textAlign: 'center', padding: '30px', color: '#64748b' }}>
                  No personas match your search.
                </td>
              </tr>
            ) : (
              filteredPersonas.map((p, idx) => {
                let questions = [];
                try {
                  questions = typeof p.custom_questions === 'string' ? JSON.parse(p.custom_questions) : (p.custom_questions || []);
                } catch { questions = []; }

                return (
                  <tr 
                    key={p.id || idx}
                    style={{
                      borderBottom: '1px solid #f1f5f9',
                      background: '#ffffff',
                      transition: 'background 0.15s ease'
                    }}
                    onMouseEnter={e => e.currentTarget.style.background = '#f8fafc'}
                    onMouseLeave={e => e.currentTarget.style.background = '#ffffff'}
                  >
                    {/* Persona Name */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span style={{ fontSize: '18px' }}>{p.icon || '🤖'}</span>
                        <div>
                          <div style={{ fontWeight: 700, color: '#0f172a', fontSize: '12px' }}>
                            {p.name}
                          </div>
                          <div style={{ color: '#64748b', fontSize: '10.5px' }}>
                            <code>{p.id}</code>
                          </div>
                        </div>
                      </div>
                    </td>

                    {/* Category / Role */}
                    <td style={{ padding: '9px 12px' }}>
                      <span style={{
                        padding: '2px 8px',
                        borderRadius: '6px',
                        background: '#f1f5f9',
                        color: '#334155',
                        border: '1px solid #e2e8f0',
                        fontSize: '10.5px',
                        fontWeight: 600
                      }}>
                        {p.category || 'General'}
                      </span>
                      <div style={{ color: '#64748b', fontSize: '10.5px', marginTop: '2px', maxWidth: '180px', textOverflow: 'ellipsis', overflow: 'hidden', whiteSpace: 'nowrap' }}>
                        {p.role}
                      </div>
                    </td>

                    {/* Rate (₹/min) */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <span style={{ color: '#15803d', fontWeight: 800, fontSize: '12px', background: '#f0fdf4', border: '1px solid #bbf7d0', padding: '1px 6px', borderRadius: '4px' }}>
                          ₹{Number(p.rate_per_minute || 3.0).toFixed(2)}
                        </span>
                        <span style={{ color: '#64748b', fontSize: '10px' }}>/min</span>
                      </div>
                    </td>

                    {/* TTS Engine */}
                    <td style={{ padding: '9px 12px' }}>
                      <span style={{
                        padding: '2px 6px',
                        borderRadius: '4px',
                        background: '#eff6ff',
                        border: '1px solid #bfdbfe',
                        color: '#1d4ed8',
                        fontWeight: 700,
                        fontSize: '10.5px'
                      }}>
                        {(p.tts_engine || 'edge').toUpperCase()}
                      </span>
                    </td>

                    {/* Greeting Preview (Click opens modal) */}
                    <td style={{ padding: '9px 12px', maxWidth: '240px' }}>
                      <div 
                        onClick={() => openModal(p, 'script')}
                        title="Click to view and edit full script"
                        style={{
                          color: '#334155',
                          textOverflow: 'ellipsis',
                          overflow: 'hidden',
                          whiteSpace: 'nowrap',
                          cursor: 'pointer'
                        }}
                      >
                        {p.greeting_text || 'Default system greeting...'}
                      </div>
                    </td>

                    {/* Questions Count */}
                    <td style={{ padding: '9px 12px' }}>
                      <span 
                        onClick={() => openModal(p, 'questions')}
                        title="Click to view questions in modal"
                        style={{
                          padding: '2px 8px',
                          borderRadius: '10px',
                          background: questions.length > 0 ? '#fefce8' : '#f8fafc',
                          border: questions.length > 0 ? '1px solid #fef08a' : '1px solid #e2e8f0',
                          color: questions.length > 0 ? '#a16207' : '#64748b',
                          fontWeight: 700,
                          fontSize: '10.5px',
                          cursor: 'pointer'
                        }}
                      >
                        {questions.length} items
                      </span>
                    </td>

                    {/* Action Buttons */}
                    <td style={{ padding: '9px 12px', textAlign: 'right' }}>
                      <div style={{ display: 'inline-flex', gap: '6px' }}>
                        <button
                          onClick={() => openModal(p, 'dial')}
                          style={{
                            padding: '4px 10px',
                            background: '#f0fdf4',
                            border: '1px solid #86efac',
                            borderRadius: '6px',
                            color: '#15803d',
                            fontSize: '11px',
                            fontWeight: 700,
                            cursor: 'pointer',
                            display: 'flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                        >
                          <PhoneCall size={12} /> Dial
                        </button>

                        <button
                          onClick={() => openModal(p, 'general')}
                          style={{
                            padding: '4px 10px',
                            background: '#f8fafc',
                            border: '1px solid #cbd5e1',
                            borderRadius: '6px',
                            color: '#334155',
                            fontSize: '11px',
                            fontWeight: 600,
                            cursor: 'pointer',
                            display: 'flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                        >
                          <Edit3 size={12} /> Edit Details
                        </button>
                      </div>
                    </td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>

      {/* DETAIL CONFIGURATION MODAL (SMALL FONT & STRUCTURED TABS) */}
      {editingPersona && (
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
            borderRadius: '16px',
            width: '100%',
            maxWidth: '720px',
            maxHeight: '90vh',
            overflowY: 'auto',
            padding: '24px',
            boxShadow: '0 20px 60px rgba(0,0,0,0.7)',
            fontSize: '12px'
          }}>
            {/* Modal Header */}
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px', borderBottom: '1px solid rgba(255,255,255,0.1)', paddingBottom: '12px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <span style={{ fontSize: '22px' }}>{editingPersona.icon || '🤖'}</span>
                <div>
                  <h3 style={{ margin: 0, fontSize: '16px', fontWeight: 800, color: '#ffffff' }}>
                    {editingPersona.name}
                  </h3>
                  <span style={{ color: '#818cf8', fontSize: '11px' }}>ID: {editingPersona.id}</span>
                </div>
              </div>

              <button 
                onClick={() => setEditingPersona(null)}
                style={{ background: 'transparent', border: 'none', color: '#94a3b8', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            {/* Modal Tabs */}
            <div style={{ display: 'flex', gap: '6px', marginBottom: '18px' }}>
              {[
                { id: 'general', label: 'Rate & Voice Engine' },
                { id: 'script', label: 'Greeting & System Prompt' },
                { id: 'questions', label: 'Custom Questions' },
                { id: 'dial', label: 'Direct Outbound Dial' }
              ].map(t => (
                <button
                  key={t.id}
                  onClick={() => setModalTab(t.id)}
                  style={{
                    padding: '6px 12px',
                    borderRadius: '8px',
                    border: modalTab === t.id ? '1px solid #818cf8' : '1px solid rgba(255,255,255,0.1)',
                    background: modalTab === t.id ? '#4f46e5' : 'rgba(255,255,255,0.05)',
                    color: '#ffffff',
                    fontSize: '11.5px',
                    fontWeight: 600,
                    cursor: 'pointer'
                  }}
                >
                  {t.label}
                </button>
              ))}
            </div>

            {/* Tab 1: General (Rate & TTS) */}
            {modalTab === 'general' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                <div>
                  <label style={{ display: 'block', fontWeight: 700, color: '#cbd5e1', marginBottom: '4px' }}>
                    Per-Minute Rate (₹/min) - Caller-Pays Rule
                  </label>
                  <input 
                    type="number"
                    step="0.5"
                    min="0"
                    value={editingPersona.rate_per_minute || 3.0}
                    onChange={e => setEditingPersona({ ...editingPersona, rate_per_minute: e.target.value })}
                    style={{
                      width: '100%',
                      padding: '8px 12px',
                      background: '#0f172a',
                      border: '1px solid rgba(255,255,255,0.2)',
                      borderRadius: '8px',
                      color: '#ffffff',
                      fontSize: '13px',
                      fontWeight: 700
                    }}
                  />
                  <span style={{ fontSize: '10.5px', color: '#94a3b8', marginTop: '2px', display: 'block' }}>
                    Deducted from app user wallet when calling this persona. 100% free when Admin dials out.
                  </span>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                  <div>
                    <label style={{ display: 'block', fontWeight: 700, color: '#cbd5e1', marginBottom: '4px' }}>
                      TTS Voice Engine
                    </label>
                    <select
                      value={editingPersona.tts_engine || 'edge'}
                      onChange={e => setEditingPersona({ ...editingPersona, tts_engine: e.target.value })}
                      style={{
                        width: '100%',
                        padding: '8px 10px',
                        background: '#0f172a',
                        border: '1px solid rgba(255,255,255,0.2)',
                        borderRadius: '8px',
                        color: '#ffffff',
                        fontSize: '12px'
                      }}
                    >
                      <option value="edge">Edge Cloud (hi-IN-SwaraNeural)</option>
                      <option value="kokoro">Kokoro 82M (Local Neural)</option>
                      <option value="sarvam">Sarvam AI (Regional Bulbul)</option>
                    </select>
                  </div>

                  <div>
                    <label style={{ display: 'block', fontWeight: 700, color: '#cbd5e1', marginBottom: '4px' }}>
                      Voice Character
                    </label>
                    <input 
                      type="text"
                      value={editingPersona.tts_voice || 'hi-IN-SwaraNeural'}
                      onChange={e => setEditingPersona({ ...editingPersona, tts_voice: e.target.value })}
                      style={{
                        width: '100%',
                        padding: '8px 10px',
                        background: '#0f172a',
                        border: '1px solid rgba(255,255,255,0.2)',
                        borderRadius: '8px',
                        color: '#ffffff',
                        fontSize: '12px'
                      }}
                    />
                  </div>
                </div>
              </div>
            )}

            {/* Tab 2: Script & System Prompt */}
            {modalTab === 'script' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                <div>
                  <label style={{ display: 'block', fontWeight: 700, color: '#cbd5e1', marginBottom: '4px' }}>
                    Greeting Opening Line
                  </label>
                  <textarea 
                    rows={2}
                    value={editingPersona.greeting_text || ''}
                    onChange={e => setEditingPersona({ ...editingPersona, greeting_text: e.target.value })}
                    style={{
                      width: '100%',
                      padding: '8px 10px',
                      background: '#0f172a',
                      border: '1px solid rgba(255,255,255,0.2)',
                      borderRadius: '8px',
                      color: '#ffffff',
                      fontSize: '12px'
                    }}
                  />
                </div>

                <div>
                  <label style={{ display: 'block', fontWeight: 700, color: '#cbd5e1', marginBottom: '4px' }}>
                    Live Persona System Prompt
                  </label>
                  <textarea 
                    rows={6}
                    value={editingPersona.system_prompt || ''}
                    onChange={e => setEditingPersona({ ...editingPersona, system_prompt: e.target.value })}
                    style={{
                      width: '100%',
                      padding: '8px 10px',
                      background: '#0f172a',
                      border: '1px solid rgba(255,255,255,0.2)',
                      borderRadius: '8px',
                      color: '#ffffff',
                      fontSize: '11px',
                      fontFamily: 'monospace'
                    }}
                  />
                </div>
              </div>
            )}

            {/* Tab 3: Custom Questions */}
            {modalTab === 'questions' && (() => {
              let qList = [];
              try {
                qList = typeof editingPersona.custom_questions === 'string' 
                  ? JSON.parse(editingPersona.custom_questions) 
                  : (editingPersona.custom_questions || []);
              } catch { qList = []; }

              return (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span style={{ fontWeight: 700, color: '#cbd5e1' }}>MANDATORY INTERVIEW / SALES QUESTIONS</span>
                    <button 
                      type="button"
                      onClick={() => {
                        const updated = [...qList, { id: `q${qList.length+1}`, question: '', weight: 25 }];
                        setEditingPersona({ ...editingPersona, custom_questions: updated });
                      }}
                      style={{
                        padding: '4px 10px',
                        background: '#4f46e5',
                        border: 'none',
                        borderRadius: '6px',
                        color: '#ffffff',
                        fontSize: '11px',
                        fontWeight: 700,
                        cursor: 'pointer'
                      }}
                    >
                      + Add Question
                    </button>
                  </div>

                  {qList.map((item, qIdx) => (
                    <div key={qIdx} style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
                      <span style={{ color: '#818cf8', fontWeight: 700, width: '24px' }}>#{qIdx+1}</span>
                      <input 
                        type="text"
                        placeholder="Enter question text..."
                        value={item.question || ''}
                        onChange={e => {
                          const updated = [...qList];
                          updated[qIdx] = { ...updated[qIdx], question: e.target.value };
                          setEditingPersona({ ...editingPersona, custom_questions: updated });
                        }}
                        style={{
                          flex: 1,
                          padding: '6px 10px',
                          background: '#0f172a',
                          border: '1px solid rgba(255,255,255,0.2)',
                          borderRadius: '6px',
                          color: '#ffffff',
                          fontSize: '11.5px'
                        }}
                      />
                      <button 
                        type="button"
                        onClick={() => {
                          const updated = qList.filter((_, i) => i !== qIdx);
                          setEditingPersona({ ...editingPersona, custom_questions: updated });
                        }}
                        style={{ background: 'transparent', border: 'none', color: '#f87171', cursor: 'pointer' }}
                      >
                        <X size={16} />
                      </button>
                    </div>
                  ))}
                </div>
              );
            })()}

            {/* Tab 4: Direct Dial Outbound */}
            {modalTab === 'dial' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                <div style={{
                  padding: '12px',
                  background: 'rgba(16, 185, 129, 0.1)',
                  border: '1px solid rgba(16, 185, 129, 0.3)',
                  borderRadius: '8px',
                  color: '#6ee7b7',
                  fontSize: '11.5px'
                }}>
                  ✅ <strong>Direct Call Mode:</strong> Calls dispatched from here to user phone numbers are <strong>100% Free</strong> for the recipient user.
                </div>

                <div>
                  <label style={{ display: 'block', fontWeight: 700, color: '#cbd5e1', marginBottom: '4px' }}>
                    Target Phone Number or User ID
                  </label>
                  <div style={{ display: 'flex', gap: '8px' }}>
                    <input 
                      type="text"
                      placeholder="+919876543210"
                      value={targetPhone[editingPersona.id] || ''}
                      onChange={e => setTargetPhone({ ...targetPhone, [editingPersona.id]: e.target.value })}
                      style={{
                        flex: 1,
                        padding: '8px 12px',
                        background: '#0f172a',
                        border: '1px solid rgba(255,255,255,0.2)',
                        borderRadius: '8px',
                        color: '#ffffff',
                        fontSize: '13px'
                      }}
                    />
                    <button 
                      onClick={() => {
                        const callFn = onTriggerDirectCall || onTriggerCall;
                        if (typeof callFn === 'function') {
                          callFn(editingPersona.id, targetPhone[editingPersona.id]);
                        } else {
                          alert('Call function is not configured.');
                        }
                      }}
                      disabled={isCallingState[editingPersona.id]}
                      style={{
                        padding: '8px 18px',
                        background: 'linear-gradient(135deg, #10b981 0%, #059669 100%)',
                        border: 'none',
                        borderRadius: '8px',
                        color: '#ffffff',
                        fontWeight: 700,
                        cursor: 'pointer',
                        display: 'flex',
                        alignItems: 'center',
                        gap: '6px'
                      }}
                    >
                      <PhoneCall size={14} /> Call Now
                    </button>
                  </div>
                </div>
              </div>
            )}

            {/* Modal Footer */}
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '20px', borderTop: '1px solid rgba(255,255,255,0.1)', paddingTop: '14px' }}>
              <button 
                type="button"
                onClick={() => setEditingPersona(null)}
                style={{
                  padding: '8px 16px',
                  background: 'rgba(255,255,255,0.08)',
                  border: '1px solid rgba(255,255,255,0.2)',
                  borderRadius: '6px',
                  color: '#cbd5e1',
                  cursor: 'pointer'
                }}
              >
                Cancel
              </button>
              <button 
                type="button"
                onClick={handleSaveModal}
                style={{
                  padding: '8px 20px',
                  background: '#4f46e5',
                  border: 'none',
                  borderRadius: '6px',
                  color: '#ffffff',
                  fontWeight: 700,
                  cursor: 'pointer'
                }}
              >
                Save Persona Settings
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

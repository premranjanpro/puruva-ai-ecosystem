import React, { useState, useEffect } from 'react';
import { 
  Webhook, Send, CheckCircle2, AlertCircle, RefreshCw, Plus, 
  Trash2, Copy, Check, Eye, EyeOff, ShieldCheck, Activity, 
  Clock, ArrowUpRight, Code, HelpCircle, ChevronRight, X
} from 'lucide-react';

const API_BASE = 'http://localhost:5063';

const AVAILABLE_EVENTS = [
  { id: 'call.completed', label: 'call.completed', desc: 'Fires when an AI voice call ends with summary & metrics' },
  { id: 'lead.qualified', label: 'lead.qualified', desc: 'Fires when BANT qualification scores a lead as Hot or Warm' },
  { id: 'appointment.scheduled', label: 'appointment.scheduled', desc: 'Fires when caller confirms an appointment date & time' },
  { id: 'call.failed', label: 'call.failed', desc: 'Fires when carrier drops call or number is unreachable' },
  { id: 'test.ping', label: 'test.ping', desc: 'Used for manual endpoint health verification' }
];

export default function WebhookManager() {
  const [subscriptions, setSubscriptions] = useState([]);
  const [logs, setLogs] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showAddModal, setShowAddModal] = useState(false);
  const [copiedId, setCopiedId] = useState(null);
  const [revealedSecrets, setRevealedSecrets] = useState({});
  const [testingSubId, setTestingSubId] = useState(null);
  const [testResult, setTestResult] = useState(null);
  const [selectedLogPayload, setSelectedLogPayload] = useState(null);

  // New Subscription Form State
  const [formData, setFormData] = useState({
    targetUrl: '',
    description: '',
    subscribedEvents: ['call.completed', 'lead.qualified', 'appointment.scheduled']
  });
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [formError, setFormError] = useState(null);

  useEffect(() => {
    fetchSubscriptions();
    fetchLogs();
    const interval = setInterval(fetchLogs, 10000);
    return () => clearInterval(interval);
  }, []);

  const fetchSubscriptions = async () => {
    try {
      const res = await fetch(`${API_BASE}/api/webhooks/subscriptions`);
      if (res.ok) {
        const data = await res.json();
        setSubscriptions(data);
      }
    } catch (err) {
      console.error('Failed to load webhook subscriptions:', err);
    } finally {
      setLoading(false);
    }
  };

  const fetchLogs = async () => {
    try {
      const res = await fetch(`${API_BASE}/api/webhooks/logs?limit=25`);
      if (res.ok) {
        const data = await res.json();
        setLogs(data);
      }
    } catch (err) {
      console.error('Failed to load delivery logs:', err);
    }
  };

  const handleCreateSubscription = async (e) => {
    e.preventDefault();
    setFormError(null);
    if (!formData.targetUrl.startsWith('http://') && !formData.targetUrl.startsWith('https://')) {
      setFormError('Target URL must start with http:// or https://');
      return;
    }

    setIsSubmitting(true);
    try {
      const res = await fetch(`${API_BASE}/api/webhooks/subscriptions`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(formData)
      });
      if (res.ok) {
        await fetchSubscriptions();
        setShowAddModal(false);
        setFormData({
          targetUrl: '',
          description: '',
          subscribedEvents: ['call.completed', 'lead.qualified', 'appointment.scheduled']
        });
      } else {
        const err = await res.json();
        setFormError(err.error || 'Failed to create subscription');
      }
    } catch (err) {
      setFormError(err.message);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleDelete = async (id) => {
    if (!window.confirm('Are you sure you want to delete this webhook subscription?')) return;
    try {
      const res = await fetch(`${API_BASE}/api/webhooks/subscriptions/${id}`, { method: 'DELETE' });
      if (res.ok) {
        setSubscriptions(prev => prev.filter(s => s.id !== id));
      }
    } catch (err) {
      alert('Delete failed: ' + err.message);
    }
  };

  const handleTestPing = async (id) => {
    setTestingSubId(id);
    setTestResult(null);
    try {
      const res = await fetch(`${API_BASE}/api/webhooks/subscriptions/${id}/test`, { method: 'POST' });
      const data = await res.json();
      setTestResult({ subId: id, ...data });
      fetchLogs();
    } catch (err) {
      setTestResult({ subId: id, success: false, status_code: 599, response_body: err.message });
    } finally {
      setTestingSubId(null);
    }
  };

  const copyToClipboard = (text, id) => {
    navigator.clipboard.writeText(text);
    setCopiedId(id);
    setTimeout(() => setCopiedId(null), 2000);
  };

  const toggleSecretReveal = (id) => {
    setRevealedSecrets(prev => ({ ...prev, [id]: !prev[id] }));
  };

  const toggleEventSelection = (eventId) => {
    setFormData(prev => {
      const exists = prev.subscribedEvents.includes(eventId);
      return {
        ...prev,
        subscribedEvents: exists 
          ? prev.subscribedEvents.filter(e => e !== eventId)
          : [...prev.subscribedEvents, eventId]
      };
    });
  };

  return (
    <div style={{ maxWidth: 1400, margin: '0 auto', padding: '24px 16px', fontFamily: 'Inter, system-ui, sans-serif' }}>
      {/* Header */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: 28 }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 10, marginBottom: 6 }}>
            <div style={{ background: '#EEF2FF', padding: 8, borderRadius: 10, color: '#4F46E5', display: 'flex' }}>
              <Webhook size={24} />
            </div>
            <h1 style={{ fontSize: 24, fontWeight: 700, margin: 0, color: '#0F172A' }}>
              Outbound Webhooks & CRM Sync
            </h1>
            <span style={{ fontSize: 12, padding: '3px 8px', borderRadius: 12, background: '#ECFDF5', color: '#059669', fontWeight: 600 }}>
              HMAC-SHA256 Active
            </span>
          </div>
          <p style={{ margin: 0, fontSize: 14, color: '#64748B' }}>
            Stream real-time call dispositions, BANT qualification answers, and recordings directly into HubSpot, Salesforce, Make, or custom webhooks.
          </p>
        </div>

        <div style={{ display: 'flex', gap: 12 }}>
          <button 
            onClick={() => { fetchSubscriptions(); fetchLogs(); }}
            style={{ 
              display: 'flex', alignItems: 'center', gap: 6, padding: '10px 14px', 
              borderRadius: 8, border: '1px solid #E2E8F0', background: '#FFF', 
              fontSize: 13, fontWeight: 600, color: '#475569', cursor: 'pointer' 
            }}
          >
            <RefreshCw size={14} className={loading ? 'animate-spin' : ''} />
            Refresh
          </button>
          <button 
            onClick={() => setShowAddModal(true)}
            style={{ 
              display: 'flex', alignItems: 'center', gap: 8, padding: '10px 18px', 
              borderRadius: 8, border: 'none', background: '#4F46E5', 
              fontSize: 14, fontWeight: 600, color: '#FFF', cursor: 'pointer',
              boxShadow: '0 2px 4px rgba(79, 70, 229, 0.2)'
            }}
          >
            <Plus size={16} />
            Register Webhook
          </button>
        </div>
      </div>

      {/* Security Architecture Callout */}
      <div style={{ 
        background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: 12, 
        padding: '16px 20px', marginBottom: 24, display: 'flex', alignItems: 'center', 
        justifyContent: 'space-between', gap: 16 
      }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <ShieldCheck size={28} color="#4F46E5" />
          <div>
            <div style={{ fontSize: 14, fontWeight: 600, color: '#1E293B' }}>
              Cryptographic Replay Prevention & Authenticity Guarantee
            </div>
            <div style={{ fontSize: 13, color: '#64748B' }}>
              All payloads are signed with header: <code style={{ background: '#EDE9FE', color: '#6D28D9', padding: '2px 6px', borderRadius: 4, fontWeight: 600 }}>X-Pruva-Signature: t=178888...,v1=hex(hmac_sha256(t + "." + payload, secret))</code>
            </div>
          </div>
        </div>
        <div style={{ fontSize: 12, color: '#64748B', display: 'flex', alignItems: 'center', gap: 4 }}>
          <Clock size={14} /> Tolerates 300s timestamp drift
        </div>
      </div>

      {/* Subscriptions Grid */}
      <div style={{ marginBottom: 32 }}>
        <h2 style={{ fontSize: 16, fontWeight: 600, color: '#334155', marginBottom: 12 }}>
          Active Subscriptions ({subscriptions.length})
        </h2>

        {subscriptions.length === 0 ? (
          <div style={{ 
            background: '#FFF', border: '1px dashed #CBD5E1', borderRadius: 12, 
            padding: 40, textAlign: 'center', color: '#64748B' 
          }}>
            <Webhook size={36} color="#94A3B8" style={{ marginBottom: 12 }} />
            <div style={{ fontSize: 15, fontWeight: 600, color: '#334155' }}>No outbound webhooks configured</div>
            <div style={{ fontSize: 13, marginTop: 4 }}>Register your CRM endpoint to start receiving real-time call events.</div>
          </div>
        ) : (
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(420px, 1fr))', gap: 16 }}>
            {subscriptions.map(sub => {
              const isTesting = testingSubId === sub.id;
              const hasTest = testResult && testResult.subId === sub.id;

              return (
                <div 
                  key={sub.id} 
                  style={{ 
                    background: '#FFF', border: '1px solid #E2E8F0', borderRadius: 12, 
                    padding: 20, boxShadow: '0 1px 3px rgba(0,0,0,0.04)', display: 'flex',
                    flexDirection: 'column', justifyContent: 'space-between'
                  }}
                >
                  <div>
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: 10 }}>
                      <div>
                        <div style={{ fontSize: 15, fontWeight: 600, color: '#0F172A' }}>
                          {sub.description || 'Custom Webhook Endpoint'}
                        </div>
                        <div style={{ 
                          fontSize: 12, color: '#475569', wordBreak: 'break-all', 
                          marginTop: 4, fontFamily: 'monospace', background: '#F1F5F9', 
                          padding: '4px 8px', borderRadius: 6 
                        }}>
                          {sub.target_url}
                        </div>
                      </div>
                      <span style={{ 
                        fontSize: 11, fontWeight: 600, padding: '2px 8px', borderRadius: 10,
                        background: sub.is_active ? '#DCFCE7' : '#F1F5F9',
                        color: sub.is_active ? '#166534' : '#64748B'
                      }}>
                        {sub.is_active ? 'ACTIVE' : 'DISABLED'}
                      </span>
                    </div>

                    {/* Subscribed Events */}
                    <div style={{ margin: '14px 0' }}>
                      <div style={{ fontSize: 12, fontWeight: 600, color: '#64748B', marginBottom: 6 }}>
                        Subscribed Events:
                      </div>
                      <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                        {sub.subscribed_events?.map(ev => (
                          <span 
                            key={ev} 
                            style={{ 
                              fontSize: 11, background: '#EEF2FF', color: '#4338CA', 
                              padding: '2px 8px', borderRadius: 6, fontWeight: 500 
                            }}
                          >
                            {ev}
                          </span>
                        ))}
                      </div>
                    </div>

                    {/* Signing Secret Box */}
                    <div style={{ background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: 8, padding: '8px 12px', marginBottom: 16 }}>
                      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                        <span style={{ fontSize: 11, fontWeight: 600, color: '#64748B' }}>Signing Secret:</span>
                        <div style={{ display: 'flex', gap: 8 }}>
                          <button 
                            onClick={() => toggleSecretReveal(sub.id)}
                            style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#64748B', display: 'flex' }}
                            title={revealedSecrets[sub.id] ? "Mask secret" : "Reveal secret"}
                          >
                            {revealedSecrets[sub.id] ? <EyeOff size={14} /> : <Eye size={14} />}
                          </button>
                          <button 
                            onClick={() => copyToClipboard(sub.secret, sub.id)}
                            style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#4F46E5', display: 'flex' }}
                            title="Copy secret"
                          >
                            {copiedId === sub.id ? <Check size={14} color="#10B981" /> : <Copy size={14} />}
                          </button>
                        </div>
                      </div>
                      <div style={{ fontSize: 12, fontFamily: 'monospace', color: '#334155', marginTop: 4 }}>
                        {revealedSecrets[sub.id] ? sub.secret : sub.secret_masked}
                      </div>
                    </div>

                    {/* Test Ping Status Box */}
                    {hasTest && (
                      <div style={{ 
                        borderRadius: 8, padding: '10px 12px', marginBottom: 16, fontSize: 12,
                        background: testResult.success ? '#F0FDF4' : '#FEF2F2',
                        border: `1px solid ${testResult.success ? '#BBF7D0' : '#FECACA'}`,
                        color: testResult.success ? '#166534' : '#991B1B'
                      }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 600 }}>
                          {testResult.success ? <CheckCircle2 size={16} /> : <AlertCircle size={16} />}
                          Ping Dispatched: HTTP {testResult.status_code}
                        </div>
                        {testResult.response_body && (
                          <div style={{ marginTop: 4, opacity: 0.85, wordBreak: 'break-all' }}>
                            {testResult.response_body}
                          </div>
                        )}
                      </div>
                    )}
                  </div>

                  {/* Actions Footer */}
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', borderTop: '1px solid #F1F5F9', paddingTop: 14 }}>
                    <button 
                      onClick={() => handleTestPing(sub.id)}
                      disabled={isTesting}
                      style={{ 
                        display: 'flex', alignItems: 'center', gap: 6, padding: '7px 12px', 
                        borderRadius: 6, border: '1px solid #C7D2FE', background: '#EEF2FF', 
                        fontSize: 12, fontWeight: 600, color: '#4338CA', cursor: 'pointer' 
                      }}
                    >
                      <Send size={13} className={isTesting ? 'animate-spin' : ''} />
                      {isTesting ? 'Testing...' : 'Send Test Ping'}
                    </button>

                    <button 
                      onClick={() => handleDelete(sub.id)}
                      style={{ 
                        display: 'flex', alignItems: 'center', gap: 4, padding: '7px 10px', 
                        borderRadius: 6, border: '1px solid #FEE2E2', background: '#FFF', 
                        fontSize: 12, fontWeight: 600, color: '#DC2626', cursor: 'pointer' 
                      }}
                    >
                      <Trash2 size={13} />
                      Delete
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Real-Time Delivery Logs Table */}
      <div>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
          <h2 style={{ fontSize: 16, fontWeight: 600, color: '#334155', margin: 0 }}>
            Recent Delivery Logs
          </h2>
          <span style={{ fontSize: 12, color: '#64748B' }}>
            Auto-refreshes every 10s
          </span>
        </div>

        <div style={{ background: '#FFF', border: '1px solid #E2E8F0', borderRadius: 12, overflow: 'hidden' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13, textAlign: 'left' }}>
            <thead style={{ background: '#F8FAFC', borderBottom: '1px solid #E2E8F0', color: '#64748B', fontWeight: 600 }}>
              <tr>
                <th style={{ padding: '12px 16px' }}>Status</th>
                <th style={{ padding: '12px 16px' }}>Event</th>
                <th style={{ padding: '12px 16px' }}>Target URL</th>
                <th style={{ padding: '12px 16px' }}>Latency</th>
                <th style={{ padding: '12px 16px' }}>Delivered At</th>
                <th style={{ padding: '12px 16px', textAlign: 'right' }}>Payload</th>
              </tr>
            </thead>
            <tbody>
              {logs.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ padding: 24, textAlign: 'center', color: '#94A3B8' }}>
                    No webhook delivery events recorded yet.
                  </td>
                </tr>
              ) : (
                logs.map(log => {
                  const isSuccess = log.response_status >= 200 && log.response_status < 300;

                  return (
                    <tr key={log.id} style={{ borderBottom: '1px solid #F1F5F9' }}>
                      <td style={{ padding: '12px 16px' }}>
                        <span style={{ 
                          display: 'inline-flex', alignItems: 'center', gap: 5, padding: '3px 8px', 
                          borderRadius: 8, fontSize: 12, fontWeight: 600,
                          background: isSuccess ? '#DCFCE7' : '#FEE2E2',
                          color: isSuccess ? '#166534' : '#991B1B'
                        }}>
                          {isSuccess ? <CheckCircle2 size={13} /> : <AlertCircle size={13} />}
                          HTTP {log.response_status}
                        </span>
                      </td>
                      <td style={{ padding: '12px 16px', fontWeight: 600, color: '#1E293B' }}>
                        {log.event_type}
                      </td>
                      <td style={{ padding: '12px 16px', color: '#475569', fontFamily: 'monospace', fontSize: 12 }}>
                        {log.target_url?.length > 40 ? log.target_url.substring(0, 40) + '...' : log.target_url}
                      </td>
                      <td style={{ padding: '12px 16px', color: '#64748B' }}>
                        {log.duration_ms}ms
                      </td>
                      <td style={{ padding: '12px 16px', color: '#64748B' }}>
                        {new Date(log.delivered_at).toLocaleTimeString()}
                      </td>
                      <td style={{ padding: '12px 16px', textAlign: 'right' }}>
                        <button 
                          onClick={() => setSelectedLogPayload(log)}
                          style={{ 
                            background: '#F1F5F9', border: 'none', padding: '4px 8px', 
                            borderRadius: 6, fontSize: 12, color: '#475569', cursor: 'pointer',
                            display: 'inline-flex', alignItems: 'center', gap: 4
                          }}
                        >
                          <Code size={13} />
                          View JSON
                        </button>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Add Webhook Modal */}
      {showAddModal && (
        <div style={{ 
          position: 'fixed', inset: 0, background: 'rgba(15, 23, 42, 0.6)', 
          display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 1000 
        }}>
          <div style={{ 
            background: '#FFF', borderRadius: 16, width: '100%', maxWidth: 540, 
            padding: 24, boxShadow: '0 20px 25px -5px rgba(0, 0, 0, 0.2)' 
          }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 20 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <Webhook size={20} color="#4F46E5" />
                <h3 style={{ fontSize: 18, fontWeight: 700, margin: 0, color: '#0F172A' }}>
                  Register Webhook Subscription
                </h3>
              </div>
              <button 
                onClick={() => setShowAddModal(false)}
                style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#94A3B8' }}
              >
                <X size={20} />
              </button>
            </div>

            {formError && (
              <div style={{ 
                background: '#FEF2F2', border: '1px solid #FECACA', color: '#991B1B', 
                borderRadius: 8, padding: '10px 14px', marginBottom: 16, fontSize: 13 
              }}>
                {formError}
              </div>
            )}

            <form onSubmit={handleCreateSubscription}>
              <div style={{ marginBottom: 16 }}>
                <label style={{ display: 'block', fontSize: 13, fontWeight: 600, color: '#334155', marginBottom: 6 }}>
                  Target Endpoint URL *
                </label>
                <input 
                  type="url" 
                  placeholder="https://api.yourcompany.com/webhooks/pruva" 
                  required
                  value={formData.targetUrl}
                  onChange={e => setFormData({ ...formData, targetUrl: e.target.value })}
                  style={{ 
                    width: '100%', padding: '10px 12px', borderRadius: 8, 
                    border: '1px solid #CBD5E1', fontSize: 14, boxSizing: 'border-box' 
                  }}
                />
              </div>

              <div style={{ marginBottom: 16 }}>
                <label style={{ display: 'block', fontSize: 13, fontWeight: 600, color: '#334155', marginBottom: 6 }}>
                  Description / CRM Identifier
                </label>
                <input 
                  type="text" 
                  placeholder="e.g. HubSpot Lead Sync or Zapier Pipeline" 
                  value={formData.description}
                  onChange={e => setFormData({ ...formData, description: e.target.value })}
                  style={{ 
                    width: '100%', padding: '10px 12px', borderRadius: 8, 
                    border: '1px solid #CBD5E1', fontSize: 14, boxSizing: 'border-box' 
                  }}
                />
              </div>

              <div style={{ marginBottom: 20 }}>
                <label style={{ display: 'block', fontSize: 13, fontWeight: 600, color: '#334155', marginBottom: 8 }}>
                  Subscribed Events:
                </label>
                <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                  {AVAILABLE_EVENTS.map(ev => {
                    const isSelected = formData.subscribedEvents.includes(ev.id);

                    return (
                      <label 
                        key={ev.id} 
                        style={{ 
                          display: 'flex', alignItems: 'center', gap: 10, padding: '8px 12px', 
                          borderRadius: 8, border: `1px solid ${isSelected ? '#C7D2FE' : '#E2E8F0'}`,
                          background: isSelected ? '#F5F3FF' : '#FFF', cursor: 'pointer' 
                        }}
                      >
                        <input 
                          type="checkbox" 
                          checked={isSelected}
                          onChange={() => toggleEventSelection(ev.id)}
                        />
                        <div>
                          <div style={{ fontSize: 13, fontWeight: 600, color: '#1E293B' }}>{ev.label}</div>
                          <div style={{ fontSize: 11, color: '#64748B' }}>{ev.desc}</div>
                        </div>
                      </label>
                    );
                  })}
                </div>
              </div>

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
                <button 
                  type="button"
                  onClick={() => setShowAddModal(false)}
                  style={{ 
                    padding: '10px 16px', borderRadius: 8, border: '1px solid #CBD5E1', 
                    background: '#FFF', fontSize: 14, color: '#475569', cursor: 'pointer' 
                  }}
                >
                  Cancel
                </button>
                <button 
                  type="submit"
                  disabled={isSubmitting}
                  style={{ 
                    padding: '10px 20px', borderRadius: 8, border: 'none', 
                    background: '#4F46E5', fontSize: 14, fontWeight: 600, 
                    color: '#FFF', cursor: 'pointer' 
                  }}
                >
                  {isSubmitting ? 'Registering...' : 'Register Webhook'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* JSON Payload Inspection Drawer */}
      {selectedLogPayload && (
        <div style={{ 
          position: 'fixed', inset: 0, background: 'rgba(15, 23, 42, 0.6)', 
          display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 1000 
        }}>
          <div style={{ 
            background: '#FFF', borderRadius: 16, width: '100%', maxWidth: 700, 
            padding: 24, maxHeight: '80vh', display: 'flex', flexDirection: 'column' 
          }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
              <div>
                <h3 style={{ fontSize: 18, fontWeight: 700, margin: 0, color: '#0F172A' }}>
                  Delivery Event: {selectedLogPayload.event_type}
                </h3>
                <div style={{ fontSize: 12, color: '#64748B', marginTop: 2 }}>
                  Status: HTTP {selectedLogPayload.response_status} | Latency: {selectedLogPayload.duration_ms}ms
                </div>
              </div>
              <button 
                onClick={() => setSelectedLogPayload(null)}
                style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#94A3B8' }}
              >
                <X size={20} />
              </button>
            </div>

            <div style={{ overflowY: 'auto', flex: 1, background: '#0F172A', color: '#38BDF8', padding: 16, borderRadius: 8, fontFamily: 'monospace', fontSize: 12 }}>
              <pre style={{ margin: 0 }}>
                {JSON.stringify(typeof selectedLogPayload.payload === 'string' ? JSON.parse(selectedLogPayload.payload) : selectedLogPayload.payload, null, 2)}
              </pre>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

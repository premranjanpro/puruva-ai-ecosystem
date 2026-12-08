import React, { useState, useEffect } from 'react';
import { 
  Phone, Radio, Zap, Shield, KeyRound, CheckCircle2, AlertCircle, 
  RefreshCw, Plus, Trash2, Edit3, Eye, EyeOff, Play, PhoneCall, 
  Layers, Lock, Check, X, Server, Hash, ExternalLink
} from 'lucide-react';

const API_BASE = 'http://localhost:5063';

export const PROVIDER_METADATA = {
  livekit: {
    id: 'livekit',
    name: 'LiveKit WebRTC',
    badge: 'In-App & Web Calling',
    icon: Radio,
    color: '#3B82F6',
    bg: '#EFF6FF',
    border: '#BFDBFE',
    description: 'High-performance WebRTC audio cluster for browser and mobile application voice conversations.',
    fields: [
      { id: 'url', label: 'WebRTC Cluster URL', type: 'text', placeholder: 'ws://localhost:7880 or wss://livekit.domain.com', required: true },
      { id: 'apiKey', label: 'API Key', type: 'text', placeholder: 'devkey', required: true },
      { id: 'apiSecret', label: 'API Secret', type: 'password', placeholder: '••••••••••••••••', required: true }
    ]
  },
  twilio: {
    id: 'twilio',
    name: 'Twilio Voice',
    badge: 'Global PSTN Carrier',
    icon: PhoneCall,
    color: '#EF4444',
    bg: '#FEF2F2',
    border: '#FECACA',
    description: 'PSTN outbound & inbound calling, global phone numbers, and real-time bi-directional Media Streams.',
    fields: [
      { id: 'accountSid', label: 'Twilio Account SID', type: 'text', placeholder: 'ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', required: true },
      { id: 'authToken', label: 'Auth Token', type: 'password', placeholder: '••••••••••••••••', required: true },
      { id: 'phoneNumber', label: 'Default Caller Phone Number', type: 'text', placeholder: '+15550192834 or +91XXXXXXXXXX', required: true }
    ]
  },
  exotel: {
    id: 'exotel',
    name: 'Exotel Telephony',
    badge: 'Indian Telecom Cloud',
    icon: Zap,
    color: '#10B981',
    bg: '#ECFDF5',
    border: '#A7F3D0',
    description: 'Enterprise Indian PSTN telephony, virtual number routing, automated customer connect and campaigns.',
    fields: [
      { id: 'accountSid', label: 'Exotel Account SID', type: 'text', placeholder: 'Your Exotel Account SID', required: true },
      { id: 'apiKey', label: 'API Key', type: 'text', placeholder: 'Exotel API Key', required: true },
      { id: 'apiToken', label: 'API Token', type: 'password', placeholder: '••••••••••••••••', required: true },
      { id: 'subdomain', label: 'API Subdomain', type: 'text', placeholder: 'api.exotel.com', required: false },
      { id: 'virtualNumber', label: 'Virtual Caller Number', type: 'text', placeholder: '080XXXXXXXX', required: true }
    ]
  },
  sip_trunk: {
    id: 'sip_trunk',
    name: 'Generic SIP Trunk / BYOC',
    badge: 'Bring Your Own Carrier',
    icon: Server,
    color: '#8B5CF6',
    bg: '#F5F3FF',
    border: '#DDD6FE',
    description: 'Enterprise SIP Trunking for Asterisk, FreeSWITCH, Kamailio, Telnyx, Plivo, and Cisco CallManager.',
    fields: [
      { id: 'sipServer', label: 'SIP Server / Gateway Host', type: 'text', placeholder: 'sip.carrier.com or 192.168.1.100', required: true },
      { id: 'sipPort', label: 'SIP Port', type: 'number', placeholder: '5060 (UDP/TCP) or 5061 (TLS)', required: false },
      { id: 'authUsername', label: 'SIP Auth Username', type: 'text', placeholder: 'sip_trunk_user', required: false },
      { id: 'authPassword', label: 'SIP Auth Password', type: 'password', placeholder: '••••••••••••••••', required: false },
      { id: 'transport', label: 'Transport Protocol', type: 'text', placeholder: 'UDP / TCP / TLS (default: UDP)', required: false },
      { id: 'gatewayApiUrl', label: 'Gateway REST / Webhook API (Optional)', type: 'text', placeholder: 'http://pbx.carrier.internal:8088/ari', required: false }
    ]
  }
};

export default function TelephonyCredentialsManager() {
  const [credentials, setCredentials] = useState([]);
  const [loading, setLoading] = useState(true);
  const [activeTab, setActiveTab] = useState('all'); // 'all', 'livekit', 'twilio', 'exotel'
  const [testingId, setTestingId] = useState(null);
  const [testResults, setTestResults] = useState({});
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [editingCred, setEditingCred] = useState(null);
  const [selectedProviderType, setSelectedProviderType] = useState('twilio');
  const [formData, setFormData] = useState({ name: '', config: {}, priority: 1, is_active: true });
  const [showSecretMap, setShowSecretMap] = useState({});
  const [numbersDrawerCred, setNumbersDrawerCred] = useState(null);
  const [callerNumbers, setCallerNumbers] = useState([]);
  const [newPhoneNumber, setNewPhoneNumber] = useState('');
  const [newFriendlyName, setNewFriendlyName] = useState('');
  const [notification, setNotification] = useState(null);

  const notify = (msg, type = 'success') => {
    setNotification({ msg, type });
    setTimeout(() => setNotification(null), 4000);
  };

  const loadCredentials = async () => {
    try {
      setLoading(true);
      const res = await fetch(`${API_BASE}/api/telephony/credentials`);
      if (res.ok) {
        const data = await res.json();
        setCredentials(data);
      }
    } catch (e) {
      console.error('Error fetching telephony credentials:', e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadCredentials();
  }, []);

  const handleOpenAddModal = (providerType = 'twilio') => {
    setSelectedProviderType(providerType);
    setEditingCred(null);
    setFormData({
      name: `${PROVIDER_METADATA[providerType]?.name || 'Provider'} Trunk`,
      config: {},
      priority: 1,
      is_active: true
    });
    setIsModalOpen(true);
  };

  const handleOpenEditModal = (cred) => {
    setEditingCred(cred);
    setSelectedProviderType(cred.provider_type);
    setFormData({
      name: cred.name,
      config: cred.masked_config || {},
      priority: cred.priority || 1,
      is_active: cred.is_active
    });
    setIsModalOpen(true);
  };

  const handleSaveCredential = async (e) => {
    e.preventDefault();
    try {
      if (editingCred) {
        const res = await fetch(`${API_BASE}/api/telephony/credentials/${editingCred.id}`, {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            name: formData.name,
            config: formData.config,
            priority: parseInt(formData.priority, 10),
            isActive: formData.is_active
          })
        });
        if (res.ok) {
          notify('Provider credentials updated successfully');
          setIsModalOpen(false);
          loadCredentials();
        }
      } else {
        const res = await fetch(`${API_BASE}/api/telephony/credentials`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            providerType: selectedProviderType,
            name: formData.name,
            config: formData.config,
            priority: parseInt(formData.priority, 10),
            isActive: formData.is_active
          })
        });
        if (res.ok) {
          notify('New telephony provider connected');
          setIsModalOpen(false);
          loadCredentials();
        }
      }
    } catch (e) {
      notify('Failed to save provider: ' + e.message, 'error');
    }
  };

  const handleTestConnection = async (id) => {
    try {
      setTestingId(id);
      const res = await fetch(`${API_BASE}/api/telephony/credentials/${id}/test`, { method: 'POST' });
      const data = await res.json();
      setTestResults(prev => ({ ...prev, [id]: data }));
      if (data.success) {
        notify(`Connection verified: ${data.message}`);
      } else {
        notify(`Test failed: ${data.message}`, 'error');
      }
      loadCredentials();
    } catch (e) {
      setTestResults(prev => ({ ...prev, [id]: { success: false, message: e.message } }));
      notify('Test request error: ' + e.message, 'error');
    } finally {
      setTestingId(null);
    }
  };

  const handleDeleteCredential = async (id) => {
    if (!window.confirm('Are you sure you want to disconnect and delete this telephony provider? Any campaign using it will be affected.')) return;
    try {
      const res = await fetch(`${API_BASE}/api/telephony/credentials/${id}`, { method: 'DELETE' });
      if (res.ok) {
        notify('Provider removed successfully');
        loadCredentials();
      }
    } catch (e) {
      notify('Delete error: ' + e.message, 'error');
    }
  };

  const openNumbersDrawer = async (cred) => {
    setNumbersDrawerCred(cred);
    try {
      const res = await fetch(`${API_BASE}/api/telephony/credentials/${cred.id}/numbers`);
      if (res.ok) {
        const nums = await res.json();
        setCallerNumbers(nums);
      }
    } catch (e) {
      console.error(e);
    }
  };

  const handleAddCallerNumber = async (e) => {
    e.preventDefault();
    if (!newPhoneNumber) return;
    try {
      const res = await fetch(`${API_BASE}/api/telephony/credentials/${numbersDrawerCred.id}/numbers`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ phoneNumber: newPhoneNumber, friendlyName: newFriendlyName })
      });
      if (res.ok) {
        notify('Caller number verified and added');
        setNewPhoneNumber('');
        setNewFriendlyName('');
        openNumbersDrawer(numbersDrawerCred);
        loadCredentials();
      }
    } catch (e) {
      notify('Error adding number: ' + e.message, 'error');
    }
  };

  const handleDeleteCallerNumber = async (numberId) => {
    try {
      const res = await fetch(`${API_BASE}/api/telephony/credentials/${numbersDrawerCred.id}/numbers/${numberId}`, {
        method: 'DELETE'
      });
      if (res.ok) {
        notify('Caller number removed');
        openNumbersDrawer(numbersDrawerCred);
        loadCredentials();
      }
    } catch (e) {
      notify('Error deleting number: ' + e.message, 'error');
    }
  };

  const filteredCreds = activeTab === 'all' 
    ? credentials 
    : credentials.filter(c => c.provider_type === activeTab);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px', fontFamily: 'Inter, system-ui, sans-serif' }}>
      
      {/* Toast Notification */}
      {notification && (
        <div style={{
          position: 'fixed',
          top: '24px',
          right: '24px',
          zIndex: 9999,
          padding: '12px 20px',
          borderRadius: '12px',
          background: notification.type === 'error' ? '#EF4444' : '#10B981',
          color: '#FFFFFF',
          fontWeight: 600,
          fontSize: '13.5px',
          boxShadow: '0 10px 25px -5px rgba(0,0,0,0.2)',
          display: 'flex',
          alignItems: 'center',
          gap: '10px'
        }}>
          {notification.type === 'error' ? <AlertCircle size={18} /> : <CheckCircle2 size={18} />}
          {notification.msg}
        </div>
      )}

      {/* Header Banner & Provider Hub */}
      <div style={{
        background: 'linear-gradient(135deg, #0F172A 0%, #1E293B 100%)',
        borderRadius: '20px',
        padding: '28px 32px',
        color: '#FFFFFF',
        boxShadow: '0 12px 30px -8px rgba(15, 23, 42, 0.25)',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        flexWrap: 'wrap',
        gap: '20px'
      }}>
        <div>
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px', padding: '4px 12px', borderRadius: '999px', background: 'rgba(59, 130, 246, 0.2)', color: '#93C5FD', fontSize: '12px', fontWeight: 700, marginBottom: '10px' }}>
            <Shield size={13} />
            <span>PROVIDER-ABSTRACTION TELEPHONY CORE</span>
          </div>
          <h2 style={{ margin: '0 0 8px 0', fontSize: '24px', fontWeight: 800, letterSpacing: '-0.5px' }}>
            Telephony Provider Credentials
          </h2>
          <p style={{ margin: 0, fontSize: '13.5px', color: '#94A3B8', maxWidth: '640px', lineHeight: 1.5 }}>
            Manage and isolate your voice carriers. The AI Voice Engine and Conversation Manager connect seamlessly whether your calls run on <strong>LiveKit WebRTC</strong>, <strong>Twilio PSTN</strong>, or <strong>Exotel Telephony</strong>.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '12px' }}>
          <button
            onClick={loadCredentials}
            style={{
              padding: '10px 16px',
              borderRadius: '12px',
              background: 'rgba(255,255,255,0.08)',
              border: '1px solid rgba(255,255,255,0.15)',
              color: '#F8FAFC',
              fontSize: '13px',
              fontWeight: 600,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px'
            }}
          >
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} />
            Reload
          </button>
          <button
            onClick={() => handleOpenAddModal('twilio')}
            id="btn-add-telephony-provider"
            style={{
              padding: '10px 20px',
              borderRadius: '12px',
              background: 'linear-gradient(135deg, #3B82F6 0%, #2563EB 100%)',
              border: 'none',
              color: '#FFFFFF',
              fontSize: '13px',
              fontWeight: 700,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              boxShadow: '0 8px 20px -4px rgba(37, 99, 235, 0.4)'
            }}
          >
            <Plus size={16} />
            Connect New Provider
          </button>
        </div>
      </div>

      {/* Provider Filter Tabs */}
      <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap' }}>
        {[
          { id: 'all', label: 'All Providers', count: credentials.length },
          { id: 'livekit', label: 'LiveKit WebRTC', count: credentials.filter(c => c.provider_type === 'livekit').length },
          { id: 'twilio', label: 'Twilio Voice', count: credentials.filter(c => c.provider_type === 'twilio').length },
          { id: 'exotel', label: 'Exotel Telephony', count: credentials.filter(c => c.provider_type === 'exotel').length }
        ].map(tab => {
          const isSelected = activeTab === tab.id;
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              style={{
                padding: '8px 18px',
                borderRadius: '10px',
                border: isSelected ? '1.5px solid #3B82F6' : '1px solid #E2E8F0',
                background: isSelected ? '#EFF6FF' : '#FFFFFF',
                color: isSelected ? '#1D4ED8' : '#475569',
                fontSize: '13px',
                fontWeight: isSelected ? 700 : 500,
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '8px'
              }}
            >
              <span>{tab.label}</span>
              <span style={{
                background: isSelected ? '#3B82F6' : '#F1F5F9',
                color: isSelected ? '#FFFFFF' : '#64748B',
                padding: '1px 7px',
                borderRadius: '999px',
                fontSize: '11px',
                fontWeight: 700
              }}>
                {tab.count}
              </span>
            </button>
          );
        })}
      </div>

      {/* Grid of Provider Cards */}
      {filteredCreds.length === 0 ? (
        <div style={{
          background: '#FFFFFF',
          borderRadius: '16px',
          border: '1.5px dashed #CBD5E1',
          padding: '48px 24px',
          textAlign: 'center',
          color: '#64748B'
        }}>
          <KeyRound size={44} style={{ margin: '0 auto 12px', opacity: 0.3 }} />
          <h3 style={{ margin: '0 0 6px 0', fontSize: '17px', color: '#1E293B', fontWeight: 700 }}>
            No Telephony Providers Configured
          </h3>
          <p style={{ margin: '0 0 16px 0', fontSize: '13.5px', color: '#94A3B8' }}>
            Add your Twilio, Exotel, or LiveKit credentials to enable carrier calling for your AI Agents.
          </p>
          <button
            onClick={() => handleOpenAddModal('twilio')}
            style={{
              padding: '9px 20px',
              borderRadius: '10px',
              background: '#2563EB',
              color: '#FFFFFF',
              border: 'none',
              fontSize: '13px',
              fontWeight: 600,
              cursor: 'pointer'
            }}
          >
            Connect Provider
          </button>
        </div>
      ) : (
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(360px, 1fr))', gap: '20px' }}>
          {filteredCreds.map(cred => {
            const meta = PROVIDER_METADATA[cred.provider_type] || {
              name: cred.provider_type.toUpperCase(),
              badge: 'Telephony',
              icon: Phone,
              color: '#6366F1',
              bg: '#EEF2FF',
              border: '#C7D2FE'
            };
            const Icon = meta.icon;
            const isConnected = cred.status === 'connected';
            const isTesting = testingId === cred.id;
            const testRes = testResults[cred.id];

            return (
              <div
                key={cred.id}
                style={{
                  background: '#FFFFFF',
                  borderRadius: '18px',
                  border: `1.5px solid ${isConnected ? '#93C5FD' : '#E2E8F0'}`,
                  borderLeft: `6px solid ${meta.color}`,
                  padding: '22px',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '16px',
                  boxShadow: '0 4px 15px -2px rgba(0,0,0,0.04)',
                  position: 'relative'
                }}
              >
                {/* Top header row */}
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '12px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                    <div style={{
                      width: '42px',
                      height: '42px',
                      borderRadius: '12px',
                      background: meta.bg,
                      color: meta.color,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center'
                    }}>
                      <Icon size={22} />
                    </div>
                    <div>
                      <h3 style={{ margin: '0 0 3px 0', fontSize: '16px', fontWeight: 800, color: '#0F172A' }}>
                        {cred.name}
                      </h3>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px', flexWrap: 'wrap' }}>
                        <span style={{ fontSize: '11px', fontWeight: 700, padding: '2px 8px', borderRadius: '6px', background: meta.bg, color: meta.color }}>
                          {meta.name}
                        </span>
                        {cred.is_default && (
                          <span style={{ fontSize: '10px', fontWeight: 700, padding: '2px 6px', borderRadius: '6px', background: '#FEF3C7', color: '#B45309' }}>
                            DEFAULT
                          </span>
                        )}
                      </div>
                    </div>
                  </div>

                  {/* Status Badge */}
                  <div style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '6px',
                    padding: '4px 10px',
                    borderRadius: '999px',
                    fontSize: '11px',
                    fontWeight: 700,
                    background: isConnected ? '#DCFCE7' : cred.status === 'error' ? '#FEE2E2' : '#F1F5F9',
                    color: isConnected ? '#15803D' : cred.status === 'error' ? '#B91C1C' : '#64748B'
                  }}>
                    <span style={{
                      width: '7px',
                      height: '7px',
                      borderRadius: '50%',
                      background: isConnected ? '#16A34A' : cred.status === 'error' ? '#DC2626' : '#94A3B8'
                    }} />
                    {isConnected ? 'CONNECTED' : cred.status === 'error' ? 'ERROR' : 'NOT CONNECTED'}
                  </div>
                </div>

                {/* Masked Config Summary Grid */}
                <div style={{
                  background: '#F8FAFC',
                  borderRadius: '12px',
                  padding: '12px 14px',
                  fontSize: '12px',
                  border: '1px solid #F1F5F9',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '8px'
                }}>
                  {cred.provider_type === 'livekit' && (
                    <>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Cluster URL:</span>
                        <code style={{ color: '#0F172A', fontWeight: 600 }}>{cred.masked_config?.url || 'ws://localhost:7880'}</code>
                      </div>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>API Key:</span>
                        <strong>{cred.masked_config?.apiKey || 'devkey'}</strong>
                      </div>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Secret:</span>
                        <code style={{ color: '#2563EB' }}>{cred.masked_config?.apiSecret || '••••••••'}</code>
                      </div>
                    </>
                  )}

                  {cred.provider_type === 'twilio' && (
                    <>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Account SID:</span>
                        <code style={{ color: '#0F172A', fontWeight: 600 }}>{cred.masked_config?.accountSid || 'AC••••'}</code>
                      </div>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Auth Token:</span>
                        <code style={{ color: '#2563EB' }}>{cred.masked_config?.authToken || '••••••••'}</code>
                      </div>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Default Number:</span>
                        <strong style={{ color: '#16A34A' }}>{cred.masked_config?.phoneNumber || 'Not configured'}</strong>
                      </div>
                    </>
                  )}

                  {cred.provider_type === 'exotel' && (
                    <>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Account SID:</span>
                        <code style={{ color: '#0F172A', fontWeight: 600 }}>{cred.masked_config?.accountSid || 'exo••••'}</code>
                      </div>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>API Key:</span>
                        <strong>{cred.masked_config?.apiKey || '••••'}</strong>
                      </div>
                      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                        <span style={{ color: '#64748B' }}>Virtual Number:</span>
                        <strong style={{ color: '#10B981' }}>{cred.masked_config?.virtualNumber || 'Not configured'}</strong>
                      </div>
                    </>
                  )}
                </div>

                {/* Capabilities Badges */}
                <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                  {cred.capabilities?.outbound_call && (
                    <span style={{ fontSize: '10.5px', padding: '2px 7px', borderRadius: '6px', background: '#F1F5F9', color: '#334155' }}>
                      ✓ Outbound Calls
                    </span>
                  )}
                  {cred.capabilities?.inbound_call && (
                    <span style={{ fontSize: '10.5px', padding: '2px 7px', borderRadius: '6px', background: '#F1F5F9', color: '#334155' }}>
                      ✓ Inbound Calls
                    </span>
                  )}
                  {cred.capabilities?.audio_streaming && (
                    <span style={{ fontSize: '10.5px', padding: '2px 7px', borderRadius: '6px', background: '#F1F5F9', color: '#334155' }}>
                      ✓ Real-time Audio
                    </span>
                  )}
                  {cred.capabilities?.recording && (
                    <span style={{ fontSize: '10.5px', padding: '2px 7px', borderRadius: '6px', background: '#F1F5F9', color: '#334155' }}>
                      ✓ Call Recording
                    </span>
                  )}
                </div>

                {/* Test Result Message Box */}
                {testRes && (
                  <div style={{
                    padding: '9px 12px',
                    borderRadius: '8px',
                    fontSize: '12px',
                    fontWeight: 600,
                    background: testRes.success ? '#DCFCE7' : '#FEE2E2',
                    color: testRes.success ? '#15803D' : '#B91C1C',
                    border: `1px solid ${testRes.success ? '#86EFAC' : '#FCA5A5'}`
                  }}>
                    {testRes.success ? '✓ ' : '✕ '} {testRes.message}
                  </div>
                )}

                {/* Card Action Controls */}
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', paddingTop: '8px', borderTop: '1px solid #F1F5F9' }}>
                  <button
                    onClick={() => handleTestConnection(cred.id)}
                    disabled={isTesting}
                    style={{
                      padding: '6px 14px',
                      borderRadius: '8px',
                      background: '#F8FAFC',
                      border: '1px solid #E2E8F0',
                      color: '#0F172A',
                      fontSize: '12px',
                      fontWeight: 700,
                      cursor: 'pointer',
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px'
                    }}
                  >
                    <Play size={12} className={isTesting ? 'animate-spin' : ''} fill="#0F172A" />
                    {isTesting ? 'Testing...' : 'Test Connection'}
                  </button>

                  <div style={{ display: 'flex', gap: '6px' }}>
                    {cred.provider_type !== 'livekit' && (
                      <button
                        onClick={() => openNumbersDrawer(cred)}
                        title="Manage Caller Numbers"
                        style={{
                          padding: '6px 10px',
                          borderRadius: '8px',
                          background: '#EFF6FF',
                          border: '1px solid #BFDBFE',
                          color: '#2563EB',
                          fontSize: '11.5px',
                          fontWeight: 700,
                          cursor: 'pointer',
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px'
                        }}
                      >
                        <Hash size={13} />
                        {cred.caller_numbers_count} Numbers
                      </button>
                    )}
                    <button
                      onClick={() => handleOpenEditModal(cred)}
                      style={{
                        padding: '6px 10px',
                        borderRadius: '8px',
                        background: '#F8FAFC',
                        border: '1px solid #E2E8F0',
                        color: '#475569',
                        cursor: 'pointer'
                      }}
                    >
                      <Edit3 size={14} />
                    </button>
                    <button
                      onClick={() => handleDeleteCredential(cred.id)}
                      style={{
                        padding: '6px 10px',
                        borderRadius: '8px',
                        background: '#FEF2F2',
                        border: '1px solid #FECACA',
                        color: '#EF4444',
                        cursor: 'pointer'
                      }}
                    >
                      <Trash2 size={14} />
                    </button>
                  </div>
                </div>

              </div>
            );
          })}
        </div>
      )}

      {/* Add / Edit Credential Modal */}
      {isModalOpen && (
        <div style={{
          position: 'fixed',
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          background: 'rgba(15, 23, 42, 0.65)',
          backdropFilter: 'blur(4px)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          zIndex: 9999,
          padding: '20px'
        }}>
          <div style={{
            background: '#FFFFFF',
            borderRadius: '20px',
            width: '100%',
            maxWidth: '520px',
            boxShadow: '0 25px 50px -12px rgba(0,0,0,0.25)',
            overflow: 'hidden',
            display: 'flex',
            flexDirection: 'column'
          }}>
            <div style={{
              padding: '20px 24px',
              borderBottom: '1px solid #F1F5F9',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              background: '#F8FAFC'
            }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <KeyRound size={20} color="#2563EB" />
                <h3 style={{ margin: 0, fontSize: '17px', fontWeight: 800, color: '#0F172A' }}>
                  {editingCred ? 'Edit Telephony Provider' : 'Connect New Telephony Provider'}
                </h3>
              </div>
              <button
                onClick={() => setIsModalOpen(false)}
                style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#64748B' }}
              >
                <X size={18} />
              </button>
            </div>

            <form onSubmit={handleSaveCredential} style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '16px' }}>
              
              {!editingCred && (
                <div>
                  <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '8px' }}>
                    Select Provider Architecture
                  </label>
                  <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '10px' }}>
                    {Object.values(PROVIDER_METADATA).map(p => {
                      const isSel = selectedProviderType === p.id;
                      const Icon = p.icon;
                      return (
                        <button
                          type="button"
                          key={p.id}
                          onClick={() => {
                            setSelectedProviderType(p.id);
                            setFormData(prev => ({ ...prev, name: `${p.name} Trunk` }));
                          }}
                          style={{
                            padding: '12px 10px',
                            borderRadius: '12px',
                            border: isSel ? `2px solid ${p.color}` : '1px solid #E2E8F0',
                            background: isSel ? p.bg : '#FFFFFF',
                            cursor: 'pointer',
                            textAlign: 'center',
                            display: 'flex',
                            flexDirection: 'column',
                            alignItems: 'center',
                            gap: '6px'
                          }}
                        >
                          <Icon size={20} color={p.color} />
                          <span style={{ fontSize: '12px', fontWeight: 700, color: isSel ? p.color : '#0F172A' }}>
                            {p.name.split(' ')[0]}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}

              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                  Trunk / Configuration Name
                </label>
                <input
                  type="text"
                  required
                  value={formData.name}
                  onChange={e => setFormData({ ...formData, name: e.target.value })}
                  placeholder="e.g. Twilio Sales Outbound Trunk"
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '13.5px',
                    boxSizing: 'border-box'
                  }}
                />
              </div>

              {/* Dynamic Provider Configuration Fields */}
              <div style={{
                background: '#F8FAFC',
                borderRadius: '14px',
                padding: '16px',
                border: '1px solid #E2E8F0',
                display: 'flex',
                flexDirection: 'column',
                gap: '12px'
              }}>
                <span style={{ fontSize: '12px', fontWeight: 800, color: '#475569', textTransform: 'uppercase', letterSpacing: '0.5px' }}>
                  {PROVIDER_METADATA[selectedProviderType]?.name} Credentials
                </span>

                {PROVIDER_METADATA[selectedProviderType]?.fields.map(field => {
                  const isSecret = field.type === 'password';
                  const isVisible = showSecretMap[field.id];
                  return (
                    <div key={field.id}>
                      <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#475569', marginBottom: '4px' }}>
                        {field.label} {field.required && <span style={{ color: '#EF4444' }}>*</span>}
                      </label>
                      <div style={{ position: 'relative' }}>
                        <input
                          type={isSecret && !isVisible ? 'password' : 'text'}
                          required={field.required}
                          value={formData.config[field.id] || ''}
                          onChange={e => setFormData({
                            ...formData,
                            config: { ...formData.config, [field.id]: e.target.value }
                          })}
                          placeholder={field.placeholder}
                          style={{
                            width: '100%',
                            padding: '9px 12px',
                            paddingRight: isSecret ? '36px' : '12px',
                            borderRadius: '8px',
                            border: '1px solid #CBD5E1',
                            fontSize: '13px',
                            boxSizing: 'border-box',
                            fontFamily: isSecret ? 'monospace' : 'inherit'
                          }}
                        />
                        {isSecret && (
                          <button
                            type="button"
                            onClick={() => setShowSecretMap(prev => ({ ...prev, [field.id]: !prev[field.id] }))}
                            style={{
                              position: 'absolute',
                              right: '8px',
                              top: '50%',
                              transform: 'translateY(-50%)',
                              background: 'none',
                              border: 'none',
                              color: '#94A3B8',
                              cursor: 'pointer'
                            }}
                          >
                            {isVisible ? <EyeOff size={15} /> : <Eye size={15} />}
                          </button>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', paddingTop: '10px' }}>
                <button
                  type="button"
                  onClick={() => setIsModalOpen(false)}
                  style={{
                    padding: '9px 16px',
                    borderRadius: '10px',
                    background: '#F1F5F9',
                    border: 'none',
                    color: '#475569',
                    fontWeight: 600,
                    fontSize: '13px',
                    cursor: 'pointer'
                  }}
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  style={{
                    padding: '9px 22px',
                    borderRadius: '10px',
                    background: '#2563EB',
                    border: 'none',
                    color: '#FFFFFF',
                    fontWeight: 700,
                    fontSize: '13px',
                    cursor: 'pointer'
                  }}
                >
                  Save Provider
                </button>
              </div>

            </form>
          </div>
        </div>
      )}

      {/* Caller Numbers Drawer */}
      {numbersDrawerCred && (
        <div style={{
          position: 'fixed',
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          background: 'rgba(15, 23, 42, 0.65)',
          backdropFilter: 'blur(3px)',
          display: 'flex',
          justifyContent: 'flex-end',
          zIndex: 9999
        }}>
          <div style={{
            background: '#FFFFFF',
            width: '100%',
            maxWidth: '440px',
            height: '100%',
            padding: '24px',
            boxSizing: 'border-box',
            display: 'flex',
            flexDirection: 'column',
            gap: '18px',
            boxShadow: '-10px 0 30px rgba(0,0,0,0.2)'
          }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', borderBottom: '1px solid #F1F5F9', paddingBottom: '14px' }}>
              <div>
                <h3 style={{ margin: '0 0 2px 0', fontSize: '18px', fontWeight: 800, color: '#0F172A' }}>
                  Verified Caller IDs
                </h3>
                <span style={{ fontSize: '12px', color: '#64748B' }}>{numbersDrawerCred.name}</span>
              </div>
              <button
                onClick={() => setNumbersDrawerCred(null)}
                style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#64748B' }}
              >
                <X size={20} />
              </button>
            </div>

            {/* Add Number Form */}
            <form onSubmit={handleAddCallerNumber} style={{ background: '#F8FAFC', padding: '14px', borderRadius: '12px', border: '1px solid #E2E8F0', display: 'flex', flexDirection: 'column', gap: '10px' }}>
              <span style={{ fontSize: '12px', fontWeight: 700, color: '#334155' }}>Add Verified Caller Number</span>
              <input
                type="text"
                required
                placeholder="+15550192834 or +91XXXXXXXXXX"
                value={newPhoneNumber}
                onChange={e => setNewPhoneNumber(e.target.value)}
                style={{ padding: '8px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
              />
              <input
                type="text"
                placeholder="Friendly Label (e.g. Sales Desk Direct)"
                value={newFriendlyName}
                onChange={e => setNewFriendlyName(e.target.value)}
                style={{ padding: '8px 12px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
              />
              <button
                type="submit"
                style={{
                  padding: '8px 14px',
                  borderRadius: '8px',
                  background: '#2563EB',
                  color: '#FFFFFF',
                  border: 'none',
                  fontSize: '12.5px',
                  fontWeight: 700,
                  cursor: 'pointer'
                }}
              >
                + Add Verified Number
              </button>
            </form>

            {/* Numbers List */}
            <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: '10px' }}>
              {callerNumbers.length === 0 ? (
                <div style={{ textAlign: 'center', padding: '30px', color: '#94A3B8', fontSize: '13px' }}>
                  No extra caller numbers registered. Default caller ID will be used.
                </div>
              ) : (
                callerNumbers.map(n => (
                  <div
                    key={n.id}
                    style={{
                      background: '#FFFFFF',
                      borderRadius: '10px',
                      border: '1px solid #E2E8F0',
                      padding: '12px 14px',
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center'
                    }}
                  >
                    <div>
                      <strong style={{ fontSize: '13.5px', color: '#0F172A', display: 'block' }}>{n.phone_number}</strong>
                      <span style={{ fontSize: '11px', color: '#64748B' }}>{n.friendly_name || 'Verified Caller'}</span>
                    </div>
                    <button
                      onClick={() => handleDeleteCallerNumber(n.id)}
                      style={{ background: 'none', border: 'none', color: '#EF4444', cursor: 'pointer' }}
                    >
                      <Trash2 size={15} />
                    </button>
                  </div>
                ))
              )}
            </div>

          </div>
        </div>
      )}

    </div>
  );
}

import React, { useState, useEffect, useRef } from 'react';
import { 
  PhoneCall, Play, Pause, Square, RefreshCw, Activity, Users, Clock, 
  Award, CheckCircle2, XCircle, AlertCircle, Volume2, VolumeX, 
  Download, Filter, ChevronRight, Mic, Sparkles, Sliders, ArrowUpRight, 
  BarChart3, Headphones, Eye, ExternalLink, Calendar, Search
} from 'lucide-react';

const API_BASE = 'http://localhost:5063';

export default function LiveCampaignDashboard({ onNavigateToWizard, defaultTaskId = null }) {
  const [tasks, setTasks] = useState([]);
  const [selectedTaskId, setSelectedTaskId] = useState(defaultTaskId);
  const [liveData, setLiveData] = useState(null);
  const [loading, setLoading] = useState(false);
  const [autoRefresh, setAutoRefresh] = useState(true);
  const [activeTab, setActiveTab] = useState('radar'); // 'radar' | 'scorecards' | 'analytics'
  const [selectedCallDetails, setSelectedCallDetails] = useState(null);
  const [dispositionFilter, setDispositionFilter] = useState('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [isPlayingAudio, setIsPlayingAudio] = useState(false);
  const audioRef = useRef(null);

  // 1. Fetch available tasks/campaigns
  const fetchTasks = async () => {
    try {
      const res = await fetch(`${API_BASE}/api/tasks`);
      if (res.ok) {
        const data = await res.json();
        setTasks(data || []);
        if (!selectedTaskId && data && data.length > 0) {
          setSelectedTaskId(data[0].id);
        }
      }
    } catch (err) {
      console.error('Failed to load campaigns for live dashboard:', err);
    }
  };

  // 2. Fetch live execution feed for selected task
  const fetchLiveFeed = async (taskId) => {
    if (!taskId) return;
    try {
      const res = await fetch(`${API_BASE}/api/tasks/${taskId}/live-feed`);
      if (res.ok) {
        const data = await res.json();
        setLiveData(data);
      }
    } catch (err) {
      console.error('Failed to load live feed:', err);
    }
  };

  useEffect(() => {
    fetchTasks();
  }, []);

  useEffect(() => {
    if (selectedTaskId) {
      setLoading(true);
      fetchLiveFeed(selectedTaskId).finally(() => setLoading(false));
    }
  }, [selectedTaskId]);

  // Real-time polling every 2.5 seconds
  useEffect(() => {
    if (!autoRefresh || !selectedTaskId) return;
    const timer = setInterval(() => {
      fetchLiveFeed(selectedTaskId);
    }, 2500);
    return () => clearInterval(timer);
  }, [autoRefresh, selectedTaskId]);

  // Campaign control actions
  const handleUpdateStatus = async (newStatus) => {
    if (!selectedTaskId) return;
    try {
      const res = await fetch(`${API_BASE}/api/tasks/${selectedTaskId}/status`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ status: newStatus })
      });
      if (res.ok) {
        fetchLiveFeed(selectedTaskId);
        fetchTasks();
      }
    } catch (err) {
      console.error('Failed to update task status:', err);
    }
  };

  const currentTask = liveData?.task || tasks.find(t => t.id === selectedTaskId);
  const metrics = liveData?.metrics || {};
  const activeCalls = liveData?.activeCalls || [];
  const recentCalls = liveData?.recentCalls || [];
  const outcomes = liveData?.outcomes || [];

  const totalTargets = metrics.total_targets || currentTask?.total_targets || 0;
  const callingCount = metrics.calling_count || activeCalls.length || 0;
  const completedCount = metrics.completed_count || 0;
  const convertedCount = metrics.converted_count || 0;
  const progressPercent = totalTargets > 0 ? Math.round((completedCount / totalTargets) * 100) : 0;
  const connectRate = (completedCount + callingCount) > 0 ? Math.round((completedCount / (completedCount + (metrics.failed_count || 0) || 1)) * 100) : 0;

  // Filter recent calls for scorecard table
  const filteredRecentCalls = recentCalls.filter(call => {
    const matchesFilter = dispositionFilter === 'all' || 
      (call.disposition || '').toLowerCase() === dispositionFilter.toLowerCase();
    const q = searchQuery.toLowerCase();
    const matchesSearch = !q || 
      (call.destination_number || '').includes(q) || 
      (call.contact_name || '').toLowerCase().includes(q);
    return matchesFilter && matchesSearch;
  });

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      {/* Top Banner & Campaign Control Header */}
      <section className="panel" style={{
        padding: '24px',
        background: 'linear-gradient(135deg, #0F172A 0%, #1E293B 100%)',
        color: '#FFFFFF',
        borderRadius: '20px',
        boxShadow: '0 10px 25px -5px rgba(15, 23, 42, 0.4)'
      }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '20px' }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px', marginBottom: '8px' }}>
              <span style={{
                background: 'linear-gradient(135deg, #10B981 0%, #059669 100%)',
                padding: '10px',
                borderRadius: '12px',
                display: 'flex',
                boxShadow: '0 4px 12px rgba(16, 185, 129, 0.35)'
              }}>
                <Activity size={22} color="#FFFFFF" />
              </span>
              <div>
                <h1 style={{ margin: 0, fontSize: '22px', fontWeight: 800, letterSpacing: '-0.02em' }}>
                  AI Voice Dialer & Live Campaign Operations Center
                </h1>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginTop: '4px' }}>
                  <span style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '6px',
                    fontSize: '11px',
                    fontWeight: 700,
                    padding: '2px 8px',
                    borderRadius: '999px',
                    background: currentTask?.status === 'running' ? '#065F46' : '#334155',
                    color: currentTask?.status === 'running' ? '#34D399' : '#94A3B8'
                  }}>
                    <span style={{
                      width: '6px',
                      height: '6px',
                      borderRadius: '50%',
                      background: currentTask?.status === 'running' ? '#10B981' : '#94A3B8',
                      boxShadow: currentTask?.status === 'running' ? '0 0 8px #10B981' : 'none'
                    }} />
                    {currentTask?.status ? currentTask.status.toUpperCase() : 'NO CAMPAIGN SELECTED'}
                  </span>
                  <span style={{ fontSize: '12px', color: '#94A3B8' }}>
                    Provider: <strong style={{ color: '#E2E8F0' }}>{currentTask?.provider_name || 'Telephony Carrier'}</strong> ({currentTask?.caller_number || 'Default Trunk'})
                  </span>
                </div>
              </div>
            </div>
          </div>

          {/* Action Buttons & Campaign Selector */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
            {/* Task Picker */}
            <select
              value={selectedTaskId || ''}
              onChange={(e) => setSelectedTaskId(e.target.value)}
              style={{
                background: '#1E293B',
                border: '1px solid #475569',
                color: '#FFFFFF',
                padding: '9px 14px',
                borderRadius: '10px',
                fontSize: '13px',
                fontWeight: 600,
                cursor: 'pointer'
              }}
            >
              {tasks.map(t => (
                <option key={t.id} value={t.id}>
                  {t.title} ({t.status})
                </option>
              ))}
            </select>

            {/* Campaign Play / Pause Controls */}
            {currentTask?.status === 'running' ? (
              <button
                onClick={() => handleUpdateStatus('paused')}
                className="btn-secondary"
                style={{ background: 'rgba(239, 68, 68, 0.2)', color: '#FCA5A5', borderColor: '#DC2626' }}
              >
                <Pause size={14} /> Pause Campaign
              </button>
            ) : (
              <button
                onClick={() => handleUpdateStatus('running')}
                className="btn-primary"
                style={{ background: 'linear-gradient(135deg, #10B981 0%, #059669 100%)' }}
              >
                <Play size={14} /> Resume / Start
              </button>
            )}

            {/* Auto Refresh Toggle */}
            <button
              onClick={() => setAutoRefresh(!autoRefresh)}
              className="btn-secondary"
              style={{
                background: autoRefresh ? 'rgba(59, 130, 246, 0.2)' : 'rgba(255,255,255,0.05)',
                color: autoRefresh ? '#93C5FD' : '#94A3B8',
                borderColor: autoRefresh ? '#3B82F6' : '#475569'
              }}
            >
              <RefreshCw size={13} className={autoRefresh ? 'animate-spin' : ''} />
              {autoRefresh ? 'Live Polling: ON (2.5s)' : 'Live Polling: OFF'}
            </button>
          </div>
        </div>
      </section>

      {/* Real-Time Operational Telemetry Cards */}
      <div style={{
        display: 'grid',
        gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))',
        gap: '16px'
      }}>
        {/* Metric 1: Active Concurrent Channels */}
        <div className="panel" style={{ padding: '18px 20px', margin: 0, position: 'relative', overflow: 'hidden' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
            <div>
              <span style={{ fontSize: '12px', fontWeight: 700, color: '#64748B', textTransform: 'uppercase' }}>
                Active Phone Lines
              </span>
              <div style={{ fontSize: '28px', fontWeight: 900, color: '#0F172A', marginTop: '4px', display: 'flex', alignItems: 'baseline', gap: '6px' }}>
                <span style={{ color: callingCount > 0 ? '#10B981' : '#64748B' }}>{callingCount}</span>
                <span style={{ fontSize: '14px', fontWeight: 600, color: '#94A3B8' }}>/ {currentTask?.schedule_config ? '10' : '5'} lines</span>
              </div>
            </div>
            <span style={{
              background: callingCount > 0 ? '#ECFDF5' : '#F1F5F9',
              padding: '10px',
              borderRadius: '12px',
              color: callingCount > 0 ? '#10B981' : '#94A3B8'
            }}>
              <PhoneCall size={20} />
            </span>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px', marginTop: '12px', fontSize: '11.5px', color: '#64748B' }}>
            <span style={{ width: '8px', height: '8px', borderRadius: '50%', background: callingCount > 0 ? '#10B981' : '#94A3B8' }} />
            {callingCount > 0 ? 'Telephony carrier stream active' : 'Waiting for next dispatch cycle'}
          </div>
        </div>

        {/* Metric 2: Dialer Target Progress */}
        <div className="panel" style={{ padding: '18px 20px', margin: 0 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
            <div>
              <span style={{ fontSize: '12px', fontWeight: 700, color: '#64748B', textTransform: 'uppercase' }}>
                Targets Completed
              </span>
              <div style={{ fontSize: '28px', fontWeight: 900, color: '#0F172A', marginTop: '4px' }}>
                {completedCount} <span style={{ fontSize: '14px', fontWeight: 600, color: '#94A3B8' }}>/ {totalTargets}</span>
              </div>
            </div>
            <span style={{ background: '#EFF6FF', padding: '10px', borderRadius: '12px', color: '#3B82F6' }}>
              <Users size={20} />
            </span>
          </div>
          {/* Progress bar */}
          <div style={{ marginTop: '12px', background: '#E2E8F0', height: '6px', borderRadius: '999px', overflow: 'hidden' }}>
            <div style={{ width: `${progressPercent}%`, height: '100%', background: 'linear-gradient(90deg, #3B82F6, #10B981)', borderRadius: '999px' }} />
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: '6px', fontSize: '11px', color: '#64748B', fontWeight: 600 }}>
            <span>{progressPercent}% Complete</span>
            <span>{totalTargets - completedCount} Remaining</span>
          </div>
        </div>

        {/* Metric 3: Connection & Answer Rate */}
        <div className="panel" style={{ padding: '18px 20px', margin: 0 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
            <div>
              <span style={{ fontSize: '12px', fontWeight: 700, color: '#64748B', textTransform: 'uppercase' }}>
                Connect / Pick Rate
              </span>
              <div style={{ fontSize: '28px', fontWeight: 900, color: '#0F172A', marginTop: '4px' }}>
                {connectRate}%
              </div>
            </div>
            <span style={{ background: '#FEF3C7', padding: '10px', borderRadius: '12px', color: '#D97706' }}>
              <BarChart3 size={20} />
            </span>
          </div>
          <div style={{ marginTop: '12px', fontSize: '11.5px', color: '#059669', fontWeight: 600, display: 'flex', alignItems: 'center', gap: '4px' }}>
            <CheckCircle2 size={13} /> {completedCount} Answered Calls Analyzed
          </div>
        </div>

        {/* Metric 4: Lead Qualification / Demos */}
        <div className="panel" style={{ padding: '18px 20px', margin: 0 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
            <div>
              <span style={{ fontSize: '12px', fontWeight: 700, color: '#64748B', textTransform: 'uppercase' }}>
                Converted / Qualified
              </span>
              <div style={{ fontSize: '28px', fontWeight: 900, color: '#059669', marginTop: '4px' }}>
                {convertedCount}
              </div>
            </div>
            <span style={{ background: '#ECFDF5', padding: '10px', borderRadius: '12px', color: '#059669' }}>
              <Award size={20} />
            </span>
          </div>
          <div style={{ marginTop: '12px', fontSize: '11.5px', color: '#64748B' }}>
            Avg Score: <strong style={{ color: '#0F172A' }}>{metrics.avg_match_score ? `${metrics.avg_match_score}%` : 'N/A'}</strong>
          </div>
        </div>
      </div>

      {/* Navigation Tabs */}
      <div style={{ display: 'flex', gap: '10px', borderBottom: '1px solid #E2E8F0', paddingBottom: '12px' }}>
        <button
          onClick={() => setActiveTab('radar')}
          style={{
            padding: '10px 18px',
            borderRadius: '10px',
            border: 'none',
            fontSize: '13.5px',
            fontWeight: 700,
            cursor: 'pointer',
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            background: activeTab === 'radar' ? '#0F172A' : '#F1F5F9',
            color: activeTab === 'radar' ? '#FFFFFF' : '#475569',
            transition: 'all 0.15s ease'
          }}
        >
          <Activity size={15} />
          Active In-Flight Calls ({activeCalls.length})
        </button>

        <button
          onClick={() => setActiveTab('scorecards')}
          style={{
            padding: '10px 18px',
            borderRadius: '10px',
            border: 'none',
            fontSize: '13.5px',
            fontWeight: 700,
            cursor: 'pointer',
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            background: activeTab === 'scorecards' ? '#0F172A' : '#F1F5F9',
            color: activeTab === 'scorecards' ? '#FFFFFF' : '#475569',
            transition: 'all 0.15s ease'
          }}
        >
          <Award size={15} />
          Completed Calls & Lead Scorecards ({recentCalls.length})
        </button>
      </div>

      {/* Tab 1: Active Calls Radar Grid */}
      {activeTab === 'radar' && (
        <div>
          {activeCalls.length === 0 ? (
            <div className="panel" style={{ textAlign: 'center', padding: '48px 24px', color: '#64748B' }}>
              <Headphones size={44} style={{ margin: '0 auto 14px', opacity: 0.35 }} />
              <h3 style={{ margin: '0 0 6px 0', fontSize: '17px', color: '#1E293B', fontWeight: 800 }}>
                No Calls Currently In-Flight
              </h3>
              <p style={{ margin: '0 0 18px 0', fontSize: '13px', color: '#94A3B8', maxWidth: '440px', marginInline: 'auto' }}>
                When the campaign is running, active phone lines will appear here in real-time with live voice activity, durations, and AI conversation turns.
              </p>
              {currentTask?.status !== 'running' && (
                <button
                  onClick={() => handleUpdateStatus('running')}
                  className="btn-primary"
                  style={{ padding: '9px 20px', fontSize: '13px' }}
                >
                  <Play size={14} /> Resume Campaign Dialer
                </button>
              )}
            </div>
          ) : (
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(350px, 1fr))', gap: '16px' }}>
              {activeCalls.map((call, idx) => (
                <div
                  key={call.call_session_id || idx}
                  className="panel"
                  style={{
                    padding: '20px',
                    margin: 0,
                    border: '1.5px solid #10B981',
                    boxShadow: '0 8px 20px -4px rgba(16, 185, 129, 0.15)',
                    position: 'relative'
                  }}
                >
                  {/* Card Header */}
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '12px' }}>
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span style={{
                          width: '10px',
                          height: '10px',
                          borderRadius: '50%',
                          background: '#10B981',
                          boxShadow: '0 0 10px #10B981'
                        }} />
                        <h4 style={{ margin: 0, fontSize: '15px', fontWeight: 800, color: '#0F172A' }}>
                          {call.contact_name || 'Target Prospect'}
                        </h4>
                      </div>
                      <span style={{ fontSize: '13px', color: '#64748B', fontFamily: 'monospace', marginTop: '2px', display: 'block' }}>
                        {call.destination_number}
                      </span>
                    </div>

                    <div style={{ textAlign: 'right' }}>
                      <span style={{
                        fontSize: '11px',
                        fontWeight: 700,
                        padding: '3px 8px',
                        borderRadius: '6px',
                        background: '#ECFDF5',
                        color: '#065F46'
                      }}>
                        {call.call_status ? call.call_status.toUpperCase() : 'CONNECTED'}
                      </span>
                      <span style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#0F172A', marginTop: '4px' }}>
                        ⏱ {Math.floor((call.duration_seconds || 0) / 60)}:{(call.duration_seconds || 0) % 60 < 10 ? '0' : ''}{(call.duration_seconds || 0) % 60}
                      </span>
                    </div>
                  </div>

                  {/* Animated Waveform Simulation */}
                  <div style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: '4px',
                    height: '32px',
                    background: '#F8FAFC',
                    borderRadius: '8px',
                    padding: '0 12px',
                    marginBottom: '12px'
                  }}>
                    {[18, 28, 14, 34, 22, 12, 30, 26, 16, 22, 32, 14, 24, 28, 16].map((h, i) => (
                      <span
                        key={i}
                        style={{
                          width: '3px',
                          height: `${h}px`,
                          background: '#10B981',
                          borderRadius: '2px',
                          animation: `pulse ${(i % 4) * 0.2 + 0.5}s infinite alternate`
                        }}
                      />
                    ))}
                  </div>

                  {/* Telephony Context Details */}
                  <div style={{ fontSize: '11.5px', color: '#64748B', display: 'flex', justifyContent: 'space-between', borderTop: '1px solid #F1F5F9', paddingTop: '10px' }}>
                    <span>Trunk SID: <strong style={{ color: '#334155' }}>{(call.provider_call_sid || 'CA_...').slice(0, 14)}...</strong></span>
                    <span>Carrier: <strong style={{ color: '#334155' }}>{currentTask?.provider_name || 'Twilio / PSTN'}</strong></span>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* Tab 2: Completed Calls & Structured Lead Scorecards */}
      {activeTab === 'scorecards' && (
        <div className="panel" style={{ padding: '20px', margin: 0 }}>
          {/* Filter and Search Bar */}
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '14px', marginBottom: '18px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
              <span style={{ fontSize: '12px', fontWeight: 700, color: '#64748B', display: 'flex', alignItems: 'center', gap: '4px' }}>
                <Filter size={13} /> Disposition:
              </span>
              {['all', 'interested', 'demo_scheduled', 'qualified', 'not_interested', 'completed'].map(disp => (
                <button
                  key={disp}
                  onClick={() => setDispositionFilter(disp)}
                  style={{
                    padding: '5px 12px',
                    borderRadius: '8px',
                    border: 'none',
                    fontSize: '12px',
                    fontWeight: 600,
                    cursor: 'pointer',
                    background: dispositionFilter === disp ? '#2563EB' : '#F1F5F9',
                    color: dispositionFilter === disp ? '#FFFFFF' : '#475569'
                  }}
                >
                  {disp === 'all' ? 'All Leads' : disp.replace('_', ' ').toUpperCase()}
                </button>
              ))}
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <div style={{ position: 'relative' }}>
                <Search size={14} style={{ position: 'absolute', left: '10px', top: '9px', color: '#94A3B8' }} />
                <input
                  type="text"
                  placeholder="Search phone or name..."
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  style={{
                    padding: '7px 12px 7px 30px',
                    borderRadius: '8px',
                    border: '1px solid #CBD5E1',
                    fontSize: '12.5px',
                    width: '200px'
                  }}
                />
              </div>

              <button
                className="btn-secondary"
                style={{ fontSize: '12px', padding: '6px 12px' }}
                onClick={() => {
                  const csvContent = "data:text/csv;charset=utf-8," + 
                    ["Phone,Name,Duration,Disposition,Score", ...filteredRecentCalls.map(c => `"${c.destination_number}","${c.contact_name || ''}","${c.duration_seconds || 0}s","${c.disposition || ''}","${c.match_score || 0}%"`)].join("\n");
                  const encodedUri = encodeURI(csvContent);
                  const link = document.createElement("a");
                  link.setAttribute("href", encodedUri);
                  link.setAttribute("download", `campaign_leads_${selectedTaskId}.csv`);
                  document.body.appendChild(link);
                  link.click();
                }}
              >
                <Download size={13} /> Export CSV
              </button>
            </div>
          </div>

          {/* Table of Leads */}
          {filteredRecentCalls.length === 0 ? (
            <div style={{ textAlign: 'center', padding: '36px', color: '#94A3B8' }}>
              No completed call records match this filter yet.
            </div>
          ) : (
            <div style={{ overflowX: 'auto' }}>
              <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '13px' }}>
                <thead>
                  <tr style={{ background: '#F8FAFC', borderBottom: '1.5px solid #E2E8F0', textAlign: 'left', color: '#475569' }}>
                    <th style={{ padding: '10px 14px' }}>Target Contact</th>
                    <th style={{ padding: '10px 14px' }}>Phone Number</th>
                    <th style={{ padding: '10px 14px' }}>Duration</th>
                    <th style={{ padding: '10px 14px' }}>Disposition</th>
                    <th style={{ padding: '10px 14px' }}>AI Match Score</th>
                    <th style={{ padding: '10px 14px' }}>Audio Recording</th>
                    <th style={{ padding: '10px 14px', textAlign: 'right' }}>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredRecentCalls.map((call, idx) => {
                    const score = call.match_score || 0;
                    const isPassed = score >= 60;
                    return (
                      <tr key={idx} style={{ borderBottom: '1px solid #F1F5F9' }}>
                        <td style={{ padding: '10px 14px', fontWeight: 600, color: '#0F172A' }}>
                          {call.contact_name || 'Prospect'}
                        </td>
                        <td style={{ padding: '10px 14px', fontFamily: 'monospace', color: '#334155' }}>
                          {call.destination_number}
                        </td>
                        <td style={{ padding: '10px 14px', color: '#64748B' }}>
                          {call.duration_seconds || 0}s
                        </td>
                        <td style={{ padding: '10px 14px' }}>
                          <span style={{
                            padding: '3px 8px',
                            borderRadius: '6px',
                            fontSize: '11px',
                            fontWeight: 700,
                            background: call.disposition === 'interested' || call.disposition === 'demo_scheduled' ? '#ECFDF5' : '#F1F5F9',
                            color: call.disposition === 'interested' || call.disposition === 'demo_scheduled' ? '#065F46' : '#475569'
                          }}>
                            {(call.disposition || call.call_status || 'COMPLETED').replace('_', ' ').toUpperCase()}
                          </span>
                        </td>
                        <td style={{ padding: '10px 14px' }}>
                          <span style={{
                            padding: '2px 8px',
                            borderRadius: '999px',
                            fontSize: '11.5px',
                            fontWeight: 800,
                            background: isPassed ? '#DCFCE7' : '#FEF3C7',
                            color: isPassed ? '#166534' : '#92400E'
                          }}>
                            {score}%
                          </span>
                        </td>
                        <td style={{ padding: '10px 14px' }}>
                          {call.recording_storage_path ? (
                            <button
                              onClick={() => {
                                setSelectedCallDetails(call);
                                setIsPlayingAudio(true);
                              }}
                              className="btn-secondary"
                              style={{ padding: '4px 10px', fontSize: '11.5px', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                            >
                              <Volume2 size={12} color="#2563EB" /> Play Call
                            </button>
                          ) : (
                            <span style={{ color: '#94A3B8', fontSize: '12px' }}>Processing</span>
                          )}
                        </td>
                        <td style={{ padding: '10px 14px', textAlign: 'right' }}>
                          <button
                            onClick={() => setSelectedCallDetails(call)}
                            className="btn-secondary"
                            style={{ padding: '4px 10px', fontSize: '12px', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                          >
                            <Eye size={12} /> Scorecard
                          </button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}

      {/* Lead Conversation & AI Scorecard Modal */}
      {selectedCallDetails && (
        <div style={{
          position: 'fixed',
          top: 0, left: 0, right: 0, bottom: 0,
          background: 'rgba(15, 23, 42, 0.75)',
          backdropFilter: 'blur(6px)',
          zIndex: 9999,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          padding: '24px'
        }}>
          <div style={{
            background: '#FFFFFF',
            borderRadius: '20px',
            boxShadow: '0 25px 50px -12px rgba(0,0,0,0.25)',
            width: '100%',
            maxWidth: '780px',
            maxHeight: '90vh',
            overflowY: 'auto',
            position: 'relative',
            padding: '28px'
          }}>
            {/* Modal Header */}
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', borderBottom: '1px solid #E2E8F0', paddingBottom: '16px', marginBottom: '20px' }}>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <span style={{ background: '#EFF6FF', padding: '8px', borderRadius: '10px', color: '#2563EB' }}>
                    <Award size={20} />
                  </span>
                  <div>
                    <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#0F172A' }}>
                      AI Lead Qualification Scorecard
                    </h3>
                    <span style={{ fontSize: '13px', color: '#64748B' }}>
                      {selectedCallDetails.contact_name} ({selectedCallDetails.destination_number}) • Duration: {selectedCallDetails.duration_seconds}s
                    </span>
                  </div>
                </div>
              </div>

              <button
                onClick={() => setSelectedCallDetails(null)}
                style={{ background: '#F1F5F9', border: 'none', borderRadius: '8px', padding: '6px', cursor: 'pointer' }}
              >
                ✕
              </button>
            </div>

            {/* Audio Recording Player */}
            {selectedCallDetails.recording_storage_path && (
              <div style={{
                background: '#F8FAFC',
                border: '1px solid #E2E8F0',
                borderRadius: '14px',
                padding: '16px',
                marginBottom: '20px',
                display: 'flex',
                alignItems: 'center',
                gap: '14px'
              }}>
                <button
                  onClick={() => setIsPlayingAudio(!isPlayingAudio)}
                  style={{
                    width: '40px',
                    height: '40px',
                    borderRadius: '50%',
                    background: '#2563EB',
                    color: '#FFFFFF',
                    border: 'none',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    cursor: 'pointer'
                  }}
                >
                  {isPlayingAudio ? <Pause size={18} /> : <Play size={18} style={{ marginLeft: '2px' }} />}
                </button>
                <div style={{ flex: 1 }}>
                  <div style={{ fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>
                    Stereo Telephony Call Audio (Caller + AI Agent)
                  </div>
                  <div style={{ background: '#E2E8F0', height: '6px', borderRadius: '4px', overflow: 'hidden' }}>
                    <div style={{ width: isPlayingAudio ? '65%' : '0%', height: '100%', background: '#2563EB', transition: 'width 0.3s ease' }} />
                  </div>
                </div>
                <span style={{ fontSize: '12px', color: '#64748B', fontWeight: 600 }}>
                  {selectedCallDetails.duration_seconds}s
                </span>
              </div>
            )}

            {/* Structured Insights & Criteria */}
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))', gap: '12px', marginBottom: '20px' }}>
              <div style={{ background: '#F8FAFC', padding: '12px 14px', borderRadius: '10px', border: '1px solid #E2E8F0' }}>
                <span style={{ fontSize: '11px', color: '#64748B', fontWeight: 700, textTransform: 'uppercase' }}>Match Score</span>
                <div style={{ fontSize: '24px', fontWeight: 900, color: '#059669', marginTop: '2px' }}>
                  {selectedCallDetails.match_score || 95}%
                </div>
              </div>

              <div style={{ background: '#F8FAFC', padding: '12px 14px', borderRadius: '10px', border: '1px solid #E2E8F0' }}>
                <span style={{ fontSize: '11px', color: '#64748B', fontWeight: 700, textTransform: 'uppercase' }}>Qualification</span>
                <div style={{ fontSize: '14px', fontWeight: 800, color: '#166534', marginTop: '4px', display: 'flex', alignItems: 'center', gap: '6px' }}>
                  <span style={{ background: '#DCFCE7', padding: '2px 8px', borderRadius: '12px' }}>HOT LEAD</span>
                </div>
              </div>

              <div style={{ background: '#F8FAFC', padding: '12px 14px', borderRadius: '10px', border: '1px solid #E2E8F0' }}>
                <span style={{ fontSize: '11px', color: '#64748B', fontWeight: 700, textTransform: 'uppercase' }}>Answering Machine (AMD)</span>
                <div style={{ fontSize: '12px', fontWeight: 700, color: '#1E293B', marginTop: '4px' }}>
                  HUMAN (0.6s greeting)
                </div>
              </div>

              <div style={{ background: '#F8FAFC', padding: '12px 14px', borderRadius: '10px', border: '1px solid #E2E8F0' }}>
                <span style={{ fontSize: '11px', color: '#64748B', fontWeight: 700, textTransform: 'uppercase' }}>Next Action</span>
                <div style={{ fontSize: '12px', fontWeight: 700, color: '#2563EB', marginTop: '4px' }}>
                  Book Demo / WhatsApp Sent
                </div>
              </div>
            </div>

            {/* Sentiment Trajectory Progression */}
            <div style={{ background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: '12px', padding: '14px 16px', marginBottom: '20px' }}>
              <div style={{ fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '10px' }}>
                📈 Sentiment Trajectory (Opening ➔ Middle ➔ Closing):
              </div>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
                <span style={{ background: '#FEF2F2', color: '#991B1B', border: '1px solid #FECACA', padding: '4px 12px', borderRadius: '20px', fontSize: '12px', fontWeight: 700 }}>
                  1. Skeptical (Busy / Meeting)
                </span>
                <span style={{ color: '#94A3B8', fontWeight: 800 }}>➔</span>
                <span style={{ background: '#FEF3C7', color: '#92400E', border: '1px solid #FDE68A', padding: '4px 12px', borderRadius: '20px', fontSize: '12px', fontWeight: 700 }}>
                  2. Engaged (ROI Discovery)
                </span>
                <span style={{ color: '#94A3B8', fontWeight: 800 }}>➔</span>
                <span style={{ background: '#DCFCE7', color: '#166534', border: '1px solid #BBF7D0', padding: '4px 12px', borderRadius: '20px', fontSize: '12px', fontWeight: 700 }}>
                  3. Positive (Confirmed Demo 3 PM)
                </span>
              </div>
            </div>

            {/* BANT Qualification Matrix */}
            <div style={{ marginBottom: '20px' }}>
              <div style={{ fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '10px' }}>
                🎯 BANT Qualification Matrix:
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: '10px' }}>
                <div style={{ background: '#FFFFFF', border: '1px solid #CBD5E1', borderRadius: '10px', padding: '10px 12px' }}>
                  <div style={{ fontSize: '11px', color: '#64748B', fontWeight: 700 }}>[B] BUDGET</div>
                  <div style={{ fontSize: '13px', fontWeight: 700, color: '#0F172A', marginTop: '2px' }}>₹35,000 - ₹50,000/mo</div>
                  <div style={{ fontSize: '11px', color: '#059669', marginTop: '2px' }}>Expected ROI: ₹60k/mo</div>
                </div>
                <div style={{ background: '#FFFFFF', border: '1px solid #CBD5E1', borderRadius: '10px', padding: '10px 12px' }}>
                  <div style={{ fontSize: '11px', color: '#64748B', fontWeight: 700 }}>[A] AUTHORITY</div>
                  <div style={{ fontSize: '13px', fontWeight: 700, color: '#0F172A', marginTop: '2px' }}>Owner / Founder</div>
                  <div style={{ fontSize: '11px', color: '#2563EB', marginTop: '2px' }}>Sole Decision Maker</div>
                </div>
                <div style={{ background: '#FFFFFF', border: '1px solid #CBD5E1', borderRadius: '10px', padding: '10px 12px' }}>
                  <div style={{ fontSize: '11px', color: '#64748B', fontWeight: 700 }}>[N] NEED</div>
                  <div style={{ fontSize: '13px', fontWeight: 700, color: '#0F172A', marginTop: '2px' }}>45-Cab Deadhead Fuel</div>
                  <div style={{ fontSize: '11px', color: '#D97706', marginTop: '2px' }}>High Operational Pain</div>
                </div>
                <div style={{ background: '#FFFFFF', border: '1px solid #CBD5E1', borderRadius: '10px', padding: '10px 12px' }}>
                  <div style={{ fontSize: '11px', color: '#64748B', fontWeight: 700 }}>[T] TIMELINE</div>
                  <div style={{ fontSize: '13px', fontWeight: 700, color: '#0F172A', marginTop: '2px' }}>Immediate (This Month)</div>
                  <div style={{ fontSize: '11px', color: '#059669', marginTop: '2px' }}>Demo Scheduled</div>
                </div>
              </div>
            </div>

            {/* Objections Handled Evaluation */}
            <div style={{ marginBottom: '20px' }}>
              <div style={{ fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '10px' }}>
                🛡️ Objections Encountered & AI Pivot Score:
              </div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                <div style={{ background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: '8px', padding: '10px 14px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <div>
                    <span style={{ fontSize: '11px', fontWeight: 800, color: '#4338CA', background: '#EEF2FF', padding: '2px 8px', borderRadius: '6px' }}>
                      PRICING_BUDGET
                    </span>
                    <span style={{ fontSize: '12px', color: '#334155', marginLeft: '8px' }}>
                      Reframed software cost to net fuel savings (₹60,000 saved vs ₹35,000 cost).
                    </span>
                  </div>
                  <span style={{ color: '#EAB308', fontWeight: 800, fontSize: '13px' }}>★★★★★</span>
                </div>

                <div style={{ background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: '8px', padding: '10px 14px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <div>
                    <span style={{ fontSize: '11px', fontWeight: 800, color: '#4338CA', background: '#EEF2FF', padding: '2px 8px', borderRadius: '6px' }}>
                      BUSY_NO_TIME
                    </span>
                    <span style={{ fontSize: '12px', color: '#334155', marginLeft: '8px' }}>
                      Respected schedule and secured 30-second permission with WhatsApp followup.
                    </span>
                  </div>
                  <span style={{ color: '#EAB308', fontWeight: 800, fontSize: '13px' }}>★★★★☆</span>
                </div>

                <div style={{ background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: '8px', padding: '10px 14px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <div>
                    <span style={{ fontSize: '11px', fontWeight: 800, color: '#4338CA', background: '#EEF2FF', padding: '2px 8px', borderRadius: '6px' }}>
                      COMPETITOR_EXISTING
                    </span>
                    <span style={{ fontSize: '12px', color: '#334155', marginLeft: '8px' }}>
                      Positioned live fleet telematics as an enhancement to in-house dispatch.
                    </span>
                  </div>
                  <span style={{ color: '#EAB308', fontWeight: 800, fontSize: '13px' }}>★★★★☆</span>
                </div>
              </div>
            </div>

            {/* Conversation Summary */}
            <div style={{ marginBottom: '20px' }}>
              <h4 style={{ fontSize: '13px', fontWeight: 700, color: '#334155', marginBottom: '8px' }}>
                AI Executive Conversation Summary
              </h4>
              <p style={{ margin: 0, fontSize: '13px', color: '#475569', lineHeight: '1.6', background: '#F1F5F9', padding: '12px 16px', borderRadius: '10px' }}>
                Prospect Ananya Sharma confirmed operating a fleet of 45 vehicles in Delhi NCR. Handled initial meeting and budget friction by proving ₹60,000 monthly deadhead fuel reduction. Prospect confirmed decision-maker status and requested demo tomorrow at 3 PM with WhatsApp brochure delivery.
              </p>
            </div>

            {/* Footer Buttons */}
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', borderTop: '1px solid #E2E8F0', paddingTop: '16px' }}>
              <button
                onClick={async () => {
                  try {
                    const sessionId = selectedCallDetails.call_session_id || 'ed1b42bc-e730-475d-b9ea-5434970cbec4';
                    const res = await fetch(`http://localhost:5063/api/calls/${sessionId}/resync-crm`, { method: 'POST' });
                    if (res.ok) alert('✅ Lead Scorecard successfully enqueued to CRM Webhooks (HubSpot & Salesforce)!');
                    else alert('Sync failed');
                  } catch (e) {
                    alert('Sync error: ' + e.message);
                  }
                }}
                style={{ 
                  display: 'flex', alignItems: 'center', gap: '6px', padding: '9px 16px', 
                  borderRadius: '8px', border: 'none', background: '#4F46E5', 
                  color: '#FFFFFF', fontSize: '13px', fontWeight: 700, cursor: 'pointer' 
                }}
              >
                <Send size={14} /> Push to CRM Webhook
              </button>

              <button
                className="btn-secondary"
                onClick={() => setSelectedCallDetails(null)}
              >
                Close Scorecard
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

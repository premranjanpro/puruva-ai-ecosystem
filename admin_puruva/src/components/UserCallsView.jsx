import React from 'react';
import { PhoneCall, RefreshCw, Search, ArrowRight, Eye } from 'lucide-react';

export default function UserCallsView({
  recentCalls,
  setRecentCalls,
  userCallsSearchQuery,
  setUserCallsSearchQuery,
  userCallsStatusFilter,
  setUserCallsStatusFilter,
  filteredUserCalls,
  formatAvatar,
  handleStartCallWithUser,
  handleOpenUserCallDetails,
}) {
  return (
    <section className="panel" style={{ padding: '24px' }}>
      {/* Top Hero Banner */}
      <div style={{
        background: 'linear-gradient(135deg, #0F172A 0%, #1E293B 100%)',
        borderRadius: '16px',
        padding: '24px 28px',
        color: '#ffffff',
        marginBottom: '24px',
        boxShadow: '0 10px 25px -5px rgba(15, 23, 42, 0.25)',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        flexWrap: 'wrap',
        gap: '16px'
      }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px' }}>
            <span style={{
              display: 'inline-flex',
              padding: '8px',
              borderRadius: '10px',
              background: 'rgba(59, 130, 246, 0.2)',
              color: '#60A5FA'
            }}>
              <PhoneCall size={22} />
            </span>
            <h2 style={{ margin: 0, fontSize: '22px', fontWeight: 800, letterSpacing: '-0.5px' }}>
              User-to-User Voice Sessions & Call Dispatch
            </h2>
          </div>
          <p style={{ margin: 0, color: '#94A3B8', fontSize: '14px', maxWidth: '640px' }}>
            Monitor all direct WebRTC peer calls between App Users and Hosts. Inspect live status, durations, billing fares, audio recordings, dialogue transcripts, or directly voice-call any user.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '10px' }}>
          <button
            onClick={() => {
              fetch('/api/admin/calls')
                .then(res => res.json())
                .then(data => setRecentCalls(data))
                .catch(err => console.error(err));
            }}
            className="btn-secondary"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
              padding: '10px 16px',
              background: 'rgba(255, 255, 255, 0.08)',
              borderColor: 'rgba(255, 255, 255, 0.15)',
              color: '#FFFFFF'
            }}
          >
            <RefreshCw size={15} /> Refresh Logs
          </button>
        </div>
      </div>

      {/* KPI Metric Cards */}
      <div style={{
        display: 'grid',
        gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))',
        gap: '16px',
        marginBottom: '24px'
      }}>
        <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
          <div style={{ fontSize: '13px', color: '#64748B', fontWeight: 600, marginBottom: '4px' }}>Total Voice Sessions</div>
          <div style={{ fontSize: '26px', fontWeight: 800, color: '#0F172A' }}>{recentCalls.length}</div>
          <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>All-time caller ➔ host logs</div>
        </div>

        <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
          <div style={{ fontSize: '13px', color: '#10B981', fontWeight: 600, marginBottom: '4px' }}>Ended Calls</div>
          <div style={{ fontSize: '26px', fontWeight: 800, color: '#10B981' }}>
            {recentCalls.filter(c => (c.status || '').toLowerCase() === 'ended' || (c.status || '').toLowerCase() === 'completed').length}
          </div>
          <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>Ended & billed sessions</div>
        </div>

        <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
          <div style={{ fontSize: '13px', color: '#3B82F6', fontWeight: 600, marginBottom: '4px' }}>Active / Ringing</div>
          <div style={{ fontSize: '26px', fontWeight: 800, color: '#3B82F6' }}>
            {recentCalls.filter(c => c.status === 'ringing' || c.status === 'connected').length}
          </div>
          <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>Live WebRTC channels</div>
        </div>

        <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
          <div style={{ fontSize: '13px', color: '#8B5CF6', fontWeight: 600, marginBottom: '4px' }}>Total Billed GMV</div>
          <div style={{ fontSize: '26px', fontWeight: 800, color: '#8B5CF6' }}>
            ₹{recentCalls.reduce((acc, c) => acc + parseFloat(c.total_amount || 0), 0).toFixed(2)}
          </div>
          <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>Customer call deductions</div>
        </div>
      </div>

      {/* Filter & Search Bar */}
      <div style={{
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        flexWrap: 'wrap',
        gap: '12px',
        marginBottom: '16px'
      }}>
        {/* Search box */}
        <div style={{ display: 'flex', alignItems: 'center', position: 'relative', minWidth: '320px', flex: 1, maxWidth: '440px' }}>
          <Search size={16} style={{ position: 'absolute', left: '12px', color: '#94A3B8' }} />
          <input
            type="text"
            placeholder="Search caller, host, phone, room, or ID..."
            value={userCallsSearchQuery}
            onChange={(e) => setUserCallsSearchQuery(e.target.value)}
            style={{
              width: '100%',
              padding: '9px 12px 9px 36px',
              borderRadius: '10px',
              border: '1px solid #CBD5E1',
              fontSize: '13px',
              outline: 'none',
              background: '#FFFFFF'
            }}
          />
        </div>

        {/* Status Filter Tabs */}
        <div style={{ display: 'flex', gap: '6px', background: '#F1F5F9', padding: '4px', borderRadius: '10px' }}>
          {['all', 'ended', 'connected', 'ringing', 'missed'].map((st) => (
            <button
              key={st}
              onClick={() => setUserCallsStatusFilter(st)}
              style={{
                border: 'none',
                padding: '6px 14px',
                borderRadius: '8px',
                fontSize: '12px',
                fontWeight: 600,
                cursor: 'pointer',
                textTransform: 'capitalize',
                background: (userCallsStatusFilter === st || (st === 'ended' && userCallsStatusFilter === 'completed')) ? '#FFFFFF' : 'transparent',
                color: (userCallsStatusFilter === st || (st === 'ended' && userCallsStatusFilter === 'completed')) ? '#0F172A' : '#64748B',
                boxShadow: (userCallsStatusFilter === st || (st === 'ended' && userCallsStatusFilter === 'completed')) ? '0 1px 3px rgba(0,0,0,0.1)' : 'none',
                transition: 'all 0.15s ease'
              }}
            >
              {st === 'ended' ? 'Ended' : st === 'missed' ? 'Missed / Failed' : st}
            </button>
          ))}
        </div>
      </div>

      {/* Calls Table */}
      <div style={{ overflowX: 'auto', background: '#FFFFFF', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse' }}>
          <thead>
            <tr style={{ background: '#F8FAFC', borderBottom: '1px solid #E2E8F0', textAlign: 'left' }}>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Call ID & Time</th>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Caller</th>
              <th style={{ padding: '12px 8px', fontSize: '12px', fontWeight: 600, color: '#64748B', textAlign: 'center' }}>Dir</th>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Receiver (Host)</th>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Duration</th>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Rate & Fare</th>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Status</th>
              <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B', textAlign: 'right' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {filteredUserCalls.length === 0 ? (
              <tr>
                <td colSpan="8" style={{ textAlign: 'center', padding: '36px', color: '#94A3B8' }}>
                  No user call records found matching criteria.
                </td>
              </tr>
            ) : (
              filteredUserCalls.map((c, idx) => {
                const callId = c.id || c.session_id || c.call_id;
                const durationSec = c.duration_seconds || c.billable_seconds || 0;
                const mins = Math.floor(durationSec / 60);
                const secs = durationSec % 60;
                const durationFormatted = `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
                const status = (c.status || '').toLowerCase();

                let statusBg = '#F1F5F9';
                let statusColor = '#475569';
                if (status === 'completed') { statusBg = '#DCFCE7'; statusColor = '#15803D'; }
                else if (status === 'connected') { statusBg = '#DBEAFE'; statusColor = '#1D4ED8'; }
                else if (status === 'ringing') { statusBg = '#FEF3C7'; statusColor = '#B45309'; }
                else if (status === 'failed' || status === 'missed') { statusBg = '#FEE2E2'; statusColor = '#B91C1C'; }

                return (
                  <tr key={callId || idx} style={{ borderBottom: '1px solid #F1F5F9', transition: 'background 0.15s' }}>
                    <td style={{ padding: '12px 14px' }}>
                      <div style={{ fontFamily: 'monospace', fontWeight: 700, fontSize: '12px', color: '#334155' }}>
                        #{callId ? callId.substring(0, 8) : 'call'}
                      </div>
                      <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '2px' }}>
                        {c.started_at || c.created_at ? new Date(c.started_at || c.created_at).toLocaleString([], { dateStyle: 'short', timeStyle: 'short' }) : 'Recent'}
                      </div>
                    </td>

                    {/* Caller Cell */}
                    <td style={{ padding: '12px 14px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span style={{
                          width: '32px',
                          height: '32px',
                          borderRadius: '50%',
                          background: c.caller_role === 'ai' ? 'linear-gradient(135deg, #eff6ff 0%, #dbeafe 100%)' : '#EFF6FF',
                          border: c.caller_role === 'ai' ? '1.5px solid #3b82f6' : 'none',
                          boxShadow: c.caller_role === 'ai' ? '0 0 10px rgba(59, 130, 246, 0.35)' : 'none',
                          display: 'inline-flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          fontSize: '16px',
                          overflow: 'hidden',
                          flexShrink: 0
                        }}>
                          {formatAvatar(c.caller_icon, c.caller_role, c.caller_gender)}
                        </span>
                        <div>
                          <div style={{ fontWeight: 600, fontSize: '13px', color: '#0F172A', display: 'flex', alignItems: 'center', gap: '6px' }}>
                            <span>{c.caller_name || 'Caller User'}</span>
                            {c.caller_role === 'ai' && (
                              <span style={{ fontSize: '10px', background: '#3b82f6', color: '#fff', padding: '1px 5px', borderRadius: '4px', fontWeight: 700 }}>AI</span>
                            )}
                          </div>
                          <div style={{ fontSize: '11px', color: '#64748B' }}>
                            {c.caller_phone || 'No phone'}
                          </div>
                        </div>
                      </div>
                    </td>

                    {/* Direction Arrow */}
                    <td style={{ padding: '12px 8px', textAlign: 'center', color: '#94A3B8' }}>
                      <ArrowRight size={16} />
                    </td>

                    {/* Receiver (Host) Cell */}
                    <td style={{ padding: '12px 14px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span style={{
                          width: '32px',
                          height: '32px',
                          borderRadius: '50%',
                          background: (c.host_role === 'ai' || c.llm_provider) ? 'linear-gradient(135deg, #f5f3ff 0%, #ede9fe 100%)' : '#FDF2F8',
                          border: (c.host_role === 'ai' || c.llm_provider) ? '1.5px solid #8b5cf6' : 'none',
                          boxShadow: (c.host_role === 'ai' || c.llm_provider) ? '0 0 10px rgba(139, 92, 246, 0.4)' : 'none',
                          display: 'inline-flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          fontSize: '16px',
                          overflow: 'hidden',
                          flexShrink: 0
                        }}>
                          {(() => {
                            const rn = (c.room_name || c.roomName || '').toLowerCase();
                            let pIcon = '🤖';
                            if (rn.includes('cab_booking')) pIcon = '🚖';
                            else if (rn.includes('hr_job')) pIcon = '💼';
                            else if (rn.includes('hr_interview')) pIcon = '🎯';
                            else if (rn.includes('kids_learning')) pIcon = '🧸';
                            else if (rn.includes('romantic_chat') || rn.includes('romantic')) pIcon = '💖';
                            else if (rn.includes('parents_care')) pIcon = '🌿';
                            else if (rn.includes('english_tutor')) pIcon = '🗣️';
                            return (c.host_role === 'ai' || c.llm_provider || rn.startsWith('ai_call_')) ? pIcon : formatAvatar(c.host_icon, c.host_role, c.host_gender);
                          })()}
                        </span>
                        <div>
                          <div style={{ fontWeight: 600, fontSize: '13px', color: '#0F172A', display: 'flex', alignItems: 'center', gap: '6px' }}>
                            <span>
                              {(() => {
                                if (c.personaName) return c.personaName;
                                if (c.host_name && c.host_name !== 'AI Voice Agent') return c.host_name;
                                const rn = (c.room_name || c.roomName || '').toLowerCase();
                                if (rn.includes('cab_booking')) return 'Cab Booking Assistant';
                                if (rn.includes('hr_job')) return 'HR Job Screening Officer';
                                if (rn.includes('hr_interview')) return 'HR Job Interviewer';
                                if (rn.includes('kids_learning')) return 'Kids Learning Buddy';
                                if (rn.includes('romantic_chat') || rn.includes('romantic')) return 'Romantic Companion';
                                if (rn.includes('parents_care')) return 'Parents Care Assistant';
                                if (rn.includes('english_tutor')) return 'Spoken English Coach';
                                return (c.host_role === 'ai' || rn.startsWith('ai_call_')) ? 'AI Voice Agent' : (c.host_name || 'Host User');
                              })()}
                            </span>
                            {(c.host_role === 'ai' || c.llm_provider) && (
                              <span style={{ fontSize: '10px', background: '#8b5cf6', color: '#fff', padding: '1px 5px', borderRadius: '4px', fontWeight: 700 }}>AI</span>
                            )}
                          </div>
                          <div style={{ fontSize: '11px', color: '#64748B' }}>
                            {c.host_phone || (c.llm_provider ? 'WebRTC Agent' : 'No phone')}
                          </div>
                          {(c.llm_provider || c.host_role === 'ai') && (
                            <div style={{ marginTop: '3px', display: 'flex', alignItems: 'center', gap: '4px' }}>
                              <span style={{
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '3px',
                                fontSize: '10.5px',
                                fontWeight: 700,
                                padding: '1px 6px',
                                borderRadius: '5px',
                                background: '#eff6ff',
                                color: '#1d4ed8',
                                border: '1px solid #bfdbfe'
                              }}>
                                ⚡ {c.llm_provider ? c.llm_provider.toUpperCase() : 'GROQ'}
                                {c.llm_model ? ` / ${(c.llm_model.split('/').pop() || c.llm_model)}` : ''}
                              </span>
                            </div>
                          )}
                        </div>
                      </div>
                    </td>

                    {/* Duration */}
                    <td style={{ padding: '12px 14px' }}>
                      <div style={{ fontWeight: 700, fontFamily: 'monospace', fontSize: '13px', color: '#0F172A' }}>
                        {durationFormatted}
                      </div>
                      <div style={{ fontSize: '11px', color: '#94A3B8' }}>
                        {c.billable_seconds || durationSec}s billed
                      </div>
                    </td>

                    {/* Rate & Fare */}
                    <td style={{ padding: '12px 14px' }}>
                      <div style={{ fontWeight: 700, fontSize: '13px', color: '#10B981' }}>
                        ₹{parseFloat(c.total_amount || 0).toFixed(2)}
                      </div>
                      <div style={{ fontSize: '11px', color: '#64748B' }}>
                        ₹{parseFloat(c.rate_per_minute || 0).toFixed(2)}/min
                      </div>
                    </td>

                    {/* Status */}
                    <td style={{ padding: '12px 14px' }}>
                      <span style={{
                        padding: '4px 10px',
                        borderRadius: '999px',
                        fontSize: '11px',
                        fontWeight: 700,
                        textTransform: 'uppercase',
                        background: statusBg,
                        color: statusColor
                      }}>
                        {(status === 'ended' || status === 'completed') ? 'ENDED' : (c.status || 'ended')}
                      </span>
                    </td>

                    {/* Actions */}
                    <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                      <div style={{ display: 'inline-flex', gap: '6px', alignItems: 'center' }}>
                        <button
                          onClick={() => handleStartCallWithUser({
                            id: c.caller_user_id,
                            name: c.caller_name || 'Caller',
                            phone: c.caller_phone || '',
                            role: c.caller_role || 'user',
                            profile_icon: c.caller_icon || '👤'
                          })}
                          style={{
                            background: '#EFF6FF',
                            border: '1px solid #BFDBFE',
                            color: '#1D4ED8',
                            padding: '5px 9px',
                            borderRadius: '8px',
                            fontSize: '11px',
                            fontWeight: 600,
                            cursor: 'pointer',
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                          title={`Direct Call Caller (${c.caller_name || 'Caller'})`}
                        >
                          <PhoneCall size={12} /> Call Caller
                        </button>

                        <button
                          onClick={() => handleStartCallWithUser({
                            id: c.host_user_id,
                            name: c.host_name || 'Host',
                            phone: c.host_phone || '',
                            role: c.host_role || 'host',
                            profile_icon: c.host_icon || '👩'
                          })}
                          style={{
                            background: '#FDF2F8',
                            border: '1px solid #FBCFE8',
                            color: '#BE185D',
                            padding: '5px 9px',
                            borderRadius: '8px',
                            fontSize: '11px',
                            fontWeight: 600,
                            cursor: 'pointer',
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                          title={`Direct Call Receiver (${c.host_name || 'Receiver'})`}
                        >
                          <PhoneCall size={12} /> Call Host
                        </button>

                        <button
                          onClick={() => handleOpenUserCallDetails(c)}
                          style={{
                            background: '#F8FAFC',
                            border: '1px solid #CBD5E1',
                            color: '#334155',
                            padding: '5px 9px',
                            borderRadius: '8px',
                            fontSize: '11px',
                            fontWeight: 600,
                            cursor: 'pointer',
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                          title="View Audio Recording & Dialogue Transcript"
                        >
                          <Eye size={12} /> Script & Audio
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
    </section>
  );
}

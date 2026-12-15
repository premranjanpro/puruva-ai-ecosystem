import React from 'react';
import { Users, UserCheck, PhoneCall, IndianRupee } from 'lucide-react';

export default function DashboardView({
  stats,
  liveCalls,
  recentCalls,
  recentRecharges,
  recentPayouts,
  formatRoomId,
}) {
  return (
    <div>
      {/* Metric KPI Cards */}
      <div className="metrics-grid">
        <div className="metric-card">
          <div className="metric-info">
            <p>Total Customers</p>
            <h2>{stats.total_users}</h2>
            <span className="metric-badge green">Marketplace Active</span>
          </div>
          <div className="metric-icon"><Users size={22} /></div>
        </div>

        <div className="metric-card">
          <div className="metric-info">
            <p>Approved Hosts</p>
            <h2>{stats.total_hosts}</h2>
            <span className="metric-badge blue">{stats.online_hosts} Online Now</span>
          </div>
          <div className="metric-icon"><UserCheck size={22} /></div>
        </div>

        <div className="metric-card">
          <div className="metric-info">
            <p>Active Calls</p>
            <h2>{stats.active_calls}</h2>
            <span className="metric-badge yellow">Live LiveKit</span>
          </div>
          <div className="metric-icon"><PhoneCall size={22} /></div>
        </div>

        <div className="metric-card">
          <div className="metric-info">
            <p>Platform Commission</p>
            <h2>₹{stats.today_commission}</h2>
            <span className="metric-badge purple">₹{stats.today_gmv} GMV Today</span>
          </div>
          <div className="metric-icon"><IndianRupee size={22} /></div>
        </div>
      </div>

      {/* Live / Ongoing Calls Grid */}
      <h3 className="section-title">
        <span className="dot"></span>
        Live / Ongoing Calls
      </h3>
      <div className="cards-container">
        {liveCalls.length === 0 ? (
          <div style={{ padding: '24px', backgroundColor: '#fff', border: '1px solid #e2e8f0', borderRadius: '16px', color: '#64748b', fontSize: '13px', gridColumn: '1 / -1', textAlign: 'center' }}>
            No ongoing voice call sessions.
          </div>
        ) : (
          liveCalls.map((call) => (
            <div className="live-card" key={call.id || call.callId}>
              <div className="live-card-header">
                <span className="session-id" title={call.room_name || call.roomName || call.id}>
                  {formatRoomId(call.room_name || call.roomName || call.id)}
                </span>
                <span className={`status-tag ${call.status}`}>{call.status}</span>
              </div>
              <div className="live-card-body">
                <div className="live-card-row">
                  <span className="label">Caller:</span>
                  <span className="val">{call.caller_username || call.callerUsername || call.caller_name || call.callerName || 'App User'}</span>
                </div>
                <div className="live-card-row">
                  <span className="label">Host:</span>
                  <span className="val">{call.host_username || call.hostUsername || call.host_name || call.hostName || 'Host'}</span>
                </div>
                <div className="live-card-row">
                  <span className="label">Rate:</span>
                  <span className="val">₹{parseFloat(call.rate_per_minute ?? call.ratePerMinute ?? 0).toFixed(2)}/min</span>
                </div>
                <div className="live-card-row">
                  <span className="label">Timeline:</span>
                  <span className="val" style={{ color: '#64748b' }}>
                    {(call.created_at || call.createdAt || call.started_at || call.startedAt)
                      ? new Date(call.created_at || call.createdAt || call.started_at || call.startedAt).toLocaleTimeString()
                      : 'Live'}
                  </span>
                </div>
              </div>
            </div>
          ))
        )}
      </div>

      {/* Three Cards in a Single Row */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(340px, 1fr))', gap: '20px', marginTop: '24px' }}>
        <section className="panel" style={{ margin: 0, overflowX: 'auto' }}>
          <div className="panel-header"><h3>Recent Calls</h3></div>
          <table>
            <thead>
              <tr><th>Room</th><th>Caller</th><th>Host</th><th>Status</th></tr>
            </thead>
            <tbody>
              {recentCalls.length === 0 ? (
                <tr><td colSpan="4" style={{ textAlign: 'center', color: '#64748b' }}>No calls logged.</td></tr>
              ) : (
                recentCalls.slice(0, 8).map((c, idx) => (
                  <tr key={c.id || c.callId || idx}>
                    <td>
                      <strong style={{ color: '#2563eb', fontSize: '12px' }} title={c.room_name || c.roomName || c.id}>
                        {formatRoomId(c.room_name || c.roomName || c.id)}
                      </strong>
                    </td>
                    <td>{c.caller_username || c.callerUsername || c.caller_name || c.callerName || 'App User'}</td>
                    <td>{c.host_username || c.hostUsername || c.host_name || c.hostName || 'Host'}</td>
                    <td><span className={`status-tag ${c.status}`} style={{ fontSize: '9px', padding: '2px 6px' }}>{c.status}</span></td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>

        <section className="panel" style={{ margin: 0, overflowX: 'auto' }}>
          <div className="panel-header"><h3>Recent Recharges</h3></div>
          <table>
            <thead>
              <tr><th>User</th><th>Amount</th><th>Date</th></tr>
            </thead>
            <tbody>
              {recentRecharges.length === 0 ? (
                <tr><td colSpan="3" style={{ textAlign: 'center', color: '#64748b' }}>No recharges logged.</td></tr>
              ) : (
                recentRecharges.slice(0, 8).map((r) => (
                  <tr key={r.id}>
                    <td><strong>{r.username || 'N/A'}</strong></td>
                    <td style={{ color: '#10b981', fontWeight: 700 }}>₹{parseFloat(r.amount).toFixed(2)}</td>
                    <td style={{ fontSize: '11px', color: '#64748b' }}>{new Date(r.created_at).toLocaleDateString()}</td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>

        <section className="panel" style={{ margin: 0, overflowX: 'auto' }}>
          <div className="panel-header"><h3>Recent Payouts</h3></div>
          <table>
            <thead>
              <tr><th>Host</th><th>Amount</th><th>Status</th></tr>
            </thead>
            <tbody>
              {recentPayouts.length === 0 ? (
                <tr><td colSpan="3" style={{ textAlign: 'center', color: '#64748b' }}>No payouts logged.</td></tr>
              ) : (
                recentPayouts.slice(0, 8).map((p) => (
                  <tr key={p.id}>
                    <td><strong>{p.username || 'N/A'}</strong></td>
                    <td style={{ color: '#b91c1c', fontWeight: 700 }}>₹{parseFloat(p.amount).toFixed(2)}</td>
                    <td><span className={`pill-badge ${p.status}`} style={{ fontSize: '10px', padding: '2px 8px' }}>{p.status}</span></td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>
      </div>
    </div>
  );
}

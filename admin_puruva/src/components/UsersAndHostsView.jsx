import React from 'react';
import {
  Gift,
  CheckCircle2,
  Ban,
  PhoneCall,
  UserX,
  UserCheck,
  Settings,
} from 'lucide-react';

export default function UsersAndHostsView({
  users,
  referralsList,
  isReferralLedgerOpen,
  setIsReferralLedgerOpen,
  userPresenceTick,
  personaOptions,
  formatDurationShort,
  formatLastSeenAgo,
  formatJoinDate,
  handleUpdateUserPersona,
  handleToggleUserStatus,
  handleStartCallWithUser,
  handleDemoteToUser,
  handlePromoteToHost,
  handleOpenUserEdit,
}) {
  return (
    <section className="panel">
      <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <div>
          <h3>User & Account Moderation</h3>
          <p style={{ margin: 0, color: '#64748b', fontSize: '12px', marginTop: '2px' }}>
            Manage customer profiles, wallet balances, caller-to-referrer mapping and host approvals
          </p>
        </div>
        <div style={{ display: 'flex', gap: '8px' }}>
          <button
            className="btn-primary"
            onClick={() => setIsReferralLedgerOpen(true)}
            style={{ display: 'inline-flex', alignItems: 'center', gap: '6px', backgroundColor: '#4f46e5', borderColor: '#4f46e5', fontSize: '12px', padding: '7px 14px' }}
          >
            <Gift size={14} /> Referrals Ledger ({referralsList.length})
          </button>
        </div>
      </div>
      <table>
        <thead>
          <tr>
            <th>Sl No</th>
            <th>User & Online Status</th>
            <th>Mobile Number</th>
            <th>Age / City / Lang</th>
            <th>Gender</th>
            <th>Wallet Balance</th>
            <th>Referral Code</th>
            <th>Referred By</th>
            <th>Invites</th>
            <th>Role</th>
            <th>AI Persona</th>
            <th>Joined At</th>
            <th>Account</th>
            <th>Actions</th>
          </tr>
        </thead>
        <tbody>
          {users.length === 0 ? (
            <tr><td colSpan="14" style={{ textAlign: 'center', color: '#64748b' }}>No users registered.</td></tr>
          ) : (
            users.map((u, idx) => {
              const isOnline = u.presence === 'online';
              const liveSecs = isOnline && u.online_since
                ? Math.max(1, Math.floor((userPresenceTick - new Date(u.online_since).getTime()) / 1000))
                : (u.online_seconds || 0);
              return (
                <tr key={u.id}>
                  <td>{idx + 1}</td>
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                      <span style={{
                        display: 'inline-block',
                        width: '8px',
                        height: '8px',
                        borderRadius: '50%',
                        backgroundColor: isOnline ? '#10b981' : (u.presence === 'busy' ? '#ef4444' : '#64748b'),
                        boxShadow: isOnline ? '0 0 8px #10b981' : (u.presence === 'busy' ? '0 0 8px #ef4444' : 'none')
                      }} />
                      <strong>{u.username || u.display_name || 'N/A'}</strong>
                    </div>
                    <div style={{ fontSize: '11px', marginTop: '3px', color: isOnline ? '#059669' : '#64748b', fontWeight: isOnline ? 700 : 500 }}>
                      {isOnline
                        ? `🟢 ${formatDurationShort(liveSecs)} se online`
                        : `⚫ Last online: ${formatLastSeenAgo(u.last_seen_at)}`}
                    </div>
                  </td>
                  <td>{u.phone || '—'}</td>
                  <td style={{ fontSize: '11.5px', color: '#334155' }}>
                    <div><strong>Age:</strong> {u.age ? `${u.age} yrs` : (u.age_group || '—')}</div>
                    <div><strong>City:</strong> {u.city || '—'}</div>
                    <div><strong>Lang:</strong> <span style={{ textTransform: 'capitalize', color: '#4f46e5', fontWeight: 600 }}>{u.language || 'hinglish'}</span></div>
                  </td>
                  <td>
                    <span className="pill-badge" style={{ backgroundColor: u.display_gender === 'male' ? '#dbeafe' : u.display_gender === 'female' ? '#fce7f3' : '#f1f5f9', color: u.display_gender === 'male' ? '#1e40af' : u.display_gender === 'female' ? '#9d174d' : '#334155', textTransform: 'capitalize', fontWeight: 700 }}>
                      {u.display_gender || 'neutral'}
                    </span>
                  </td>
                  <td style={{ fontWeight: 700, color: '#10b981' }}>₹{parseFloat(u.wallet_balance || 0).toFixed(2)}</td>
                  <td>
                    <code style={{ background: '#f1f5f9', padding: '3px 7px', borderRadius: '4px', fontSize: '11px', color: '#334155', fontWeight: 700 }}>
                      {u.referral_code || 'N/A'}
                    </code>
                  </td>
                  <td>
                    {u.referred_by_username || u.referred_by_phone ? (
                      <span className="pill-badge active" style={{ backgroundColor: '#ecfdf5', color: '#047857', fontSize: '11px', fontWeight: 600 }} title={`Phone: ${u.referred_by_phone || ''}`}>
                        👤 {u.referred_by_username || u.referred_by_phone}
                      </span>
                    ) : (
                      <span style={{ color: '#94a3b8', fontSize: '11px' }}>Direct / Organic</span>
                    )}
                  </td>
                  <td>
                    <span style={{ fontWeight: 700, color: (u.referrals_count > 0 ? '#2563eb' : '#94a3b8'), fontSize: '12px' }}>
                      {u.referrals_count || 0}
                    </span>
                  </td>
                  <td><span className="pill-badge active" style={{ backgroundColor: u.role === 'host' ? '#e0e7ff' : '#f1f5f9', color: u.role === 'host' ? '#4f46e5' : '#475569' }}>{u.role}</span></td>
                  <td>
                    <select
                      value={u.assigned_persona_id || 'persona_role_kids_learning'}
                      onChange={(e) => handleUpdateUserPersona(u.id, e.target.value)}
                      style={{
                        padding: '4px 8px',
                        fontSize: '12px',
                        fontWeight: 600,
                        borderRadius: '6px',
                        border: '1px solid #cbd5e1',
                        backgroundColor: '#f8fafc',
                        color: '#1e293b',
                        cursor: 'pointer'
                      }}
                    >
                      {personaOptions.map(opt => (
                        <option key={opt.id} value={opt.id}>{opt.label}</option>
                      ))}
                    </select>
                  </td>
                  <td>{formatJoinDate(u.created_at)}</td>
                  <td>
                    <button
                      type="button"
                      onClick={() => handleToggleUserStatus(u.id, u.status)}
                      title={u.status === 'active' ? 'Click to Deactivate' : 'Click to Activate'}
                      style={{
                        padding: '4px 12px',
                        borderRadius: '999px',
                        border: u.status === 'active' ? '1px solid #bbf7d0' : '1px solid #fecaca',
                        background: u.status === 'active' ? '#dcfce7' : '#fee2e2',
                        color: u.status === 'active' ? '#15803d' : '#b91c1c',
                        fontSize: '11px',
                        fontWeight: 700,
                        cursor: 'pointer',
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '4px',
                      }}
                    >
                      {u.status === 'active' ? <CheckCircle2 size={12} /> : <Ban size={12} />}
                      {u.status === 'active' ? 'Active' : 'Deactive'}
                    </button>
                  </td>
                  <td>
                    <div style={{ display: 'flex', gap: '6px', alignItems: 'center' }}>
                      <button
                        className="btn-primary"
                        style={{ backgroundColor: '#059669', borderColor: '#059669', color: '#ffffff', padding: '4px 9px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px', fontWeight: 600 }}
                        onClick={() => handleStartCallWithUser(u)}
                        title="Call user directly via WebRTC"
                      >
                        <PhoneCall size={12} /> Call
                      </button>
                      {u.role === 'host' ? (
                        <button className="btn-danger" style={{ backgroundColor: '#f97316', borderColor: '#f97316', color: '#ffffff', padding: '4px 8px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px' }} onClick={() => handleDemoteToUser(u.id)}><UserX size={12} /> Make User</button>
                      ) : (
                        <button className="btn-primary" style={{ backgroundColor: '#6366f1', borderColor: '#6366f1', padding: '4px 8px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px' }} onClick={() => handlePromoteToHost(u.id)}><UserCheck size={12} /> Make Host</button>
                      )}
                      <button className="btn-secondary" style={{ backgroundColor: '#e2e8f0', color: '#0f172a', borderColor: '#cbd5e1', padding: '4px 8px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px' }} onClick={() => handleOpenUserEdit(u)}><Settings size={12} /> Edit</button>
                    </div>
                  </td>
                </tr>
              );
            })
          )}
        </tbody>
      </table>

      {/* Referrals Network Ledger Modal */}
      {isReferralLedgerOpen && (
        <div style={{
          position: 'fixed',
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          backgroundColor: 'rgba(15, 23, 42, 0.75)',
          backdropFilter: 'blur(4px)',
          zIndex: 9999,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          padding: '20px'
        }}>
          <div style={{
            background: '#ffffff',
            borderRadius: '16px',
            width: '100%',
            maxWidth: '850px',
            maxHeight: '85vh',
            display: 'flex',
            flexDirection: 'column',
            boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
            overflow: 'hidden'
          }}>
            <div style={{
              padding: '20px 24px',
              borderBottom: '1px solid #e2e8f0',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              background: '#f8fafc'
            }}>
              <div>
                <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#0f172a', display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Gift size={20} color="#4f46e5" /> Referrals & Invites Network Ledger
                </h3>
                <p style={{ margin: '4px 0 0 0', color: '#64748b', fontSize: '12px' }}>
                  Live audit trace showing who referred whom and wallet credits awarded.
                </p>
              </div>
              <button
                onClick={() => setIsReferralLedgerOpen(false)}
                style={{
                  border: 'none',
                  background: '#f1f5f9',
                  borderRadius: '8px',
                  padding: '6px 10px',
                  cursor: 'pointer',
                  fontWeight: 700,
                  color: '#64748b'
                }}
              >
                ✕ Close
              </button>
            </div>

            <div style={{ padding: '20px 24px', overflowY: 'auto', flex: 1 }}>
              {referralsList.length === 0 ? (
                <div style={{ textAlign: 'center', padding: '40px 20px', color: '#94a3b8' }}>
                  <Gift size={40} style={{ opacity: 0.3, marginBottom: '12px' }} />
                  <p style={{ margin: 0, fontWeight: 600 }}>No referrals recorded yet.</p>
                  <p style={{ fontSize: '12px', margin: '4px 0 0 0' }}>When users share their referral link in Host Studio, invite activity will show up here.</p>
                </div>
              ) : (
                <table>
                  <thead>
                    <tr>
                      <th>#</th>
                      <th>Referrer (Invited By)</th>
                      <th>Referee (Joined Friend)</th>
                      <th>Reward Credited</th>
                      <th>Joined Date</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    {referralsList.map((refItem, idx) => (
                      <tr key={refItem.id || idx}>
                        <td>{idx + 1}</td>
                        <td>
                          <div>
                            <strong style={{ color: '#0f172a' }}>{refItem.referrer_username || 'Host/Caller'}</strong>
                            <span style={{ display: 'block', fontSize: '11px', color: '#64748b' }}>{refItem.referrer_phone || 'N/A'}</span>
                          </div>
                        </td>
                        <td>
                          <div>
                            <strong style={{ color: '#2563eb' }}>{refItem.referred_username || 'New User'}</strong>
                            <span style={{ display: 'block', fontSize: '11px', color: '#64748b' }}>{refItem.referred_phone || 'N/A'}</span>
                          </div>
                        </td>
                        <td>
                          <span style={{ fontWeight: 800, color: '#059669', fontSize: '13px' }}>
                            +₹{parseFloat(refItem.reward_amount || 10).toFixed(2)}
                          </span>
                        </td>
                        <td style={{ fontSize: '12px', color: '#64748b' }}>
                          {refItem.created_at ? new Date(refItem.created_at).toLocaleString() : 'Just now'}
                        </td>
                        <td>
                          <span className="pill-badge active" style={{ backgroundColor: '#ecfdf5', color: '#047857', fontSize: '10px', textTransform: 'uppercase' }}>
                            ✓ {refItem.reward_status || 'Credited'}
                          </span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          </div>
        </div>
      )}
    </section>
  );
}

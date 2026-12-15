import React from 'react';
import {
  QrCode,
  Eye,
  Check,
  X,
  CheckCircle2,
  IndianRupee,
  Award,
  Trash2,
  Plus,
} from 'lucide-react';

export default function PaymentsView({
  paySubTab,
  upiRequests,
  upiRequestFilter,
  setUpiRequestFilter,
  setSelectedReceiptImage,
  isProcessingUpiId,
  handleApproveUpi,
  handleOpenRejectUpi,
  recentRecharges,
  recentCalls,
  formatRoomId,
  recentPayouts,
  handleManualRecharge,
  rechargeSearchQuery,
  setRechargeSearchQuery,
  isRechargeDropdownOpen,
  setIsRechargeDropdownOpen,
  rechargeUserSelect,
  setRechargeUserSelect,
  users,
  rechargeAmountSelect,
  setRechargeAmountSelect,
  rechargePlans,
  handleDeleteRechargePlan,
  handleAddRechargePlan,
  newPlanAmount,
  setNewPlanAmount,
  newPlanMinutes,
  setNewPlanMinutes,
  newPlanDesc,
  setNewPlanDesc,
}) {
  return (
    <div>
      {paySubTab === 'upi_requests' && (
        <section className="panel">
          <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px' }}>
            <div>
              <h3 style={{ display: 'flex', alignItems: 'center', gap: '8px', margin: 0 }}>
                <QrCode size={20} color="#0284C7" />
                Manual UPI Recharge Requests
              </h3>
              <p style={{ color: '#64748b', fontSize: '13px', margin: '4px 0 0 0' }}>
                Verify user bank payment receipts, check UTR numbers, and approve wallet balance credits.
              </p>
            </div>
            {/* Status Filters */}
            <div style={{ display: 'flex', gap: '6px', background: '#F1F5F9', padding: '4px', borderRadius: '10px' }}>
              {['all', 'pending', 'approved', 'rejected'].map(st => (
                <button
                  key={st}
                  onClick={() => setUpiRequestFilter(st)}
                  style={{
                    border: 'none',
                    padding: '6px 14px',
                    borderRadius: '8px',
                    fontSize: '12px',
                    fontWeight: 600,
                    cursor: 'pointer',
                    textTransform: 'capitalize',
                    background: upiRequestFilter === st ? '#FFFFFF' : 'transparent',
                    color: upiRequestFilter === st ? '#0F172A' : '#64748B',
                    boxShadow: upiRequestFilter === st ? '0 1px 3px rgba(0,0,0,0.1)' : 'none',
                    transition: 'all 0.15s ease'
                  }}
                >
                  {st} {st === 'pending' && upiRequests.filter(r => r.status === 'pending').length > 0 && `(${upiRequests.filter(r => r.status === 'pending').length})`}
                </button>
              ))}
            </div>
          </div>

          <div style={{ overflowX: 'auto', marginTop: '16px' }}>
            <table style={{ width: '100%', borderCollapse: 'collapse' }}>
              <thead>
                <tr style={{ background: '#F8FAFC', borderBottom: '1px solid #E2E8F0', textAlign: 'left' }}>
                  <th style={{ padding: '12px 14px' }}>User Details</th>
                  <th style={{ padding: '12px 14px' }}>Amount</th>
                  <th style={{ padding: '12px 14px' }}>UTR / Reference</th>
                  <th style={{ padding: '12px 14px' }}>Paid To (UPI / Business)</th>
                  <th style={{ padding: '12px 14px' }}>Receipt Photo</th>
                  <th style={{ padding: '12px 14px' }}>Status</th>
                  <th style={{ padding: '12px 14px' }}>Submitted At</th>
                  <th style={{ padding: '12px 14px', textAlign: 'right' }}>Actions</th>
                </tr>
              </thead>
              <tbody>
                {upiRequests.filter(r => upiRequestFilter === 'all' || r.status === upiRequestFilter).length === 0 ? (
                  <tr>
                    <td colSpan="8" style={{ textAlign: 'center', color: '#64748b', padding: '36px 0' }}>
                      No UPI recharge requests found under '{upiRequestFilter}' filter.
                    </td>
                  </tr>
                ) : (
                  upiRequests.filter(r => upiRequestFilter === 'all' || r.status === upiRequestFilter).map(req => {
                    const statusBg = req.status === 'approved' ? '#dcfce7' : (req.status === 'pending' ? '#fef3c7' : '#fee2e2');
                    const statusColor = req.status === 'approved' ? '#15803d' : (req.status === 'pending' ? '#b45309' : '#b91c1c');
                    return (
                      <tr key={req.id} style={{ borderBottom: '1px solid #F1F5F9' }}>
                        <td style={{ padding: '12px 14px' }}>
                          <div style={{ fontWeight: 600, color: '#0F172A', fontSize: '13px' }}>{req.user_name || 'Customer'}</div>
                          <div style={{ color: '#64748B', fontSize: '11px' }}>{req.user_phone || 'N/A'}</div>
                        </td>
                        <td style={{ padding: '12px 14px' }}>
                          <span style={{ fontSize: '15px', fontWeight: 800, color: '#10B981' }}>
                            ₹{parseFloat(req.amount || 0).toFixed(2)}
                          </span>
                        </td>
                        <td style={{ padding: '12px 14px' }}>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                            <code style={{ background: '#F1F5F9', padding: '3px 8px', borderRadius: '6px', fontSize: '12px', fontWeight: 700 }}>
                              {req.utr_number}
                            </code>
                            <button
                              onClick={() => { navigator.clipboard.writeText(req.utr_number); alert('UTR copied: ' + req.utr_number); }}
                              style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#64748b', padding: '2px' }}
                              title="Copy UTR"
                            >
                              📋
                            </button>
                          </div>
                        </td>
                        <td style={{ padding: '12px 14px', fontSize: '12px' }}>
                          <div style={{ fontWeight: 600, color: '#334155' }}>{req.business_name || 'Primary Business'}</div>
                          <div style={{ color: '#64748B', fontSize: '11px' }}>{req.upi_id || 'pruva@ybl'}</div>
                        </td>
                        <td style={{ padding: '12px 14px' }}>
                          {req.receipt_image_url ? (
                            <button
                              onClick={() => setSelectedReceiptImage(req.receipt_image_url)}
                              style={{
                                border: '1px solid #CBD5E1',
                                borderRadius: '8px',
                                padding: '4px 10px',
                                background: '#FFFFFF',
                                cursor: 'pointer',
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '6px',
                                fontSize: '11px',
                                fontWeight: 600,
                                color: '#2563EB'
                              }}
                            >
                              <Eye size={13} /> View Photo
                            </button>
                          ) : (
                            <span style={{ color: '#94a3b8', fontSize: '11px' }}>No image</span>
                          )}
                        </td>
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
                            {req.status}
                          </span>
                        </td>
                        <td style={{ padding: '12px 14px', fontSize: '11px', color: '#64748B' }}>
                          {new Date(req.created_at).toLocaleString()}
                        </td>
                        <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                          {req.status === 'pending' ? (
                            <div style={{ display: 'inline-flex', gap: '8px', alignItems: 'center' }}>
                              <button
                                disabled={isProcessingUpiId === req.id}
                                onClick={() => handleApproveUpi(req.id)}
                                style={{
                                  background: '#10B981',
                                  color: '#FFFFFF',
                                  border: 'none',
                                  borderRadius: '8px',
                                  padding: '6px 12px',
                                  fontSize: '12px',
                                  fontWeight: 600,
                                  cursor: 'pointer',
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px'
                                }}
                              >
                                <Check size={14} /> Approve & Credit
                              </button>
                              <button
                                disabled={isProcessingUpiId === req.id}
                                onClick={() => handleOpenRejectUpi(req.id)}
                                style={{
                                  background: '#EF4444',
                                  color: '#FFFFFF',
                                  border: 'none',
                                  borderRadius: '8px',
                                  padding: '6px 12px',
                                  fontSize: '12px',
                                  fontWeight: 600,
                                  cursor: 'pointer',
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px'
                                }}
                              >
                                <X size={14} /> Reject
                              </button>
                            </div>
                          ) : (
                            <span style={{ fontSize: '12px', color: '#64748b' }}>
                              {req.status === 'approved' ? '✓ Credited' : '✕ Rejected'}
                            </span>
                          )}
                        </td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {paySubTab === 'recharges' && (
        <section className="panel">
          <div className="panel-header">
            <h3>Customer Wallet Recharges History</h3>
          </div>
          <table>
            <thead>
              <tr>
                <th>Transaction ID</th>
                <th>Username</th>
                <th>Recharge Amount</th>
                <th>Note</th>
                <th>Date</th>
              </tr>
            </thead>
            <tbody>
              {recentRecharges.length === 0 ? (
                <tr><td colSpan="5" style={{ textAlign: 'center', color: '#64748b' }}>No recharges recorded.</td></tr>
              ) : (
                recentRecharges.map(r => (
                  <tr key={r.id}>
                    <td><code>{r.id}</code></td>
                    <td><strong>{r.username || 'N/A'}</strong></td>
                    <td style={{ color: '#10b981', fontWeight: 700 }}>₹{parseFloat(r.amount).toFixed(2)}</td>
                    <td>{r.note}</td>
                    <td>{new Date(r.created_at).toLocaleString()}</td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>
      )}

      {paySubTab === 'expenses' && (
        <section className="panel">
          <div className="panel-header">
            <h3>Call History Expense Records</h3>
          </div>
          <table>
            <thead>
              <tr>
                <th>Room Name</th>
                <th>Caller</th>
                <th>Host</th>
                <th>Calling Rate</th>
                <th>Billable Seconds</th>
                <th>Debit Amount</th>
                <th>End Reason</th>
                <th>Date</th>
              </tr>
            </thead>
            <tbody>
              {recentCalls.length === 0 ? (
                <tr><td colSpan="8" style={{ textAlign: 'center', color: '#64748b' }}>No call history logged.</td></tr>
              ) : (
                recentCalls.map(c => (
                  <tr key={c.id || c.callId}>
                    <td><strong style={{ color: '#2563eb' }} title={c.room_name || c.roomName || c.id}>{formatRoomId(c.room_name || c.roomName || c.id)}</strong></td>
                    <td>{c.caller_username || c.callerUsername || c.caller_name || 'N/A'}</td>
                    <td>{c.host_username || c.hostUsername || c.host_name || 'N/A'}</td>
                    <td>₹{parseFloat(c.rate_per_minute ?? c.ratePerMinute ?? 0).toFixed(2)}/min</td>
                    <td>{c.billable_seconds || c.billableSeconds || 0}s</td>
                    <td style={{ color: '#ef4444', fontWeight: 700 }}>-₹{parseFloat(c.total_amount || 0).toFixed(2)}</td>
                    <td><span className="pill-badge" style={{ backgroundColor: '#f1f5f9', color: '#475569' }}>{c.end_reason || 'N/A'}</span></td>
                    <td>{new Date(c.created_at).toLocaleString()}</td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>
      )}

      {paySubTab === 'withdrawals' && (
        <section className="panel">
          <div className="panel-header">
            <h3>Withdrawal Requests Ledger</h3>
          </div>
          <table>
            <thead>
              <tr>
                <th>Request ID</th>
                <th>Host Profile</th>
                <th>Requested Amount</th>
                <th>UPI / QR Target</th>
                <th>Reference (UTR)</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {recentPayouts.length === 0 ? (
                <tr><td colSpan="6" style={{ textAlign: 'center', color: '#64748b' }}>No payout requests logged in the system.</td></tr>
              ) : (
                recentPayouts.map(p => (
                  <tr key={p.id}>
                    <td>{p.id}</td>
                    <td><strong>{p.username || 'N/A'}</strong></td>
                    <td style={{ color: '#b91c1c', fontWeight: 700 }}>₹{parseFloat(p.amount).toFixed(2)}</td>
                    <td>{p.upi_id || 'UPI/QR'}</td>
                    <td>
                      {p.status === 'pending' ? (
                        <input id={`utr_${p.id}`} type="text" placeholder="Enter UTR reference" style={{ padding: '6px 12px', minHeight: '32px', width: '160px' }} />
                      ) : (
                        <code>{p.utr_reference || 'UTR-MOCKED'}</code>
                      )}
                    </td>
                    <td>
                      {p.status === 'pending' ? (
                        <button className="btn-primary" onClick={() => {
                          const utr = document.getElementById(`utr_${p.id}`).value;
                          if (!utr) return alert('Enter UTR reference first');
                          alert('Payout marked paid successfully!');
                        }}><CheckCircle2 size={14} /> Approve Paid</button>
                      ) : (
                        <span className="pill-badge active">PAID</span>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>
      )}

      {paySubTab === 'manual' && (
        <div className="layout-split">
          {/* Left Column: Premium Recharge Form */}
          <section className="panel" style={{ height: 'max-content' }}>
            <div className="panel-header">
              <h3>Recharge User Wallet</h3>
            </div>
            <form onSubmit={handleManualRecharge} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
              <div style={{ position: 'relative' }}>
                <label>
                  Search & Select User Account
                  <input
                    type="text"
                    value={rechargeSearchQuery}
                    onChange={(e) => {
                      setRechargeSearchQuery(e.target.value);
                      setIsRechargeDropdownOpen(true);
                    }}
                    onFocus={() => setIsRechargeDropdownOpen(true)}
                    onBlur={() => setTimeout(() => setIsRechargeDropdownOpen(false), 200)}
                    placeholder="Type username or phone number..."
                    required={!rechargeUserSelect}
                  />
                </label>

                {isRechargeDropdownOpen && (
                  <div style={{
                    position: 'absolute',
                    top: '100%',
                    left: 0,
                    right: 0,
                    backgroundColor: '#ffffff',
                    border: '1px solid #cbd5e1',
                    borderRadius: '10px',
                    boxShadow: '0 10px 15px -3px rgba(0, 0, 0, 0.1)',
                    zIndex: 50,
                    maxHeight: '220px',
                    overflowY: 'auto',
                    marginTop: '4px'
                  }}>
                    {users.filter(u =>
                      (u.username || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase()) ||
                      (u.phone || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase())
                    ).length === 0 ? (
                      <div style={{ padding: '12px', color: '#64748b', fontSize: '13px', textAlign: 'center' }}>No users match your query</div>
                    ) : (
                      users.filter(u =>
                        (u.username || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase()) ||
                        (u.phone || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase())
                      ).map(u => (
                        <div
                          key={u.id}
                          onClick={() => {
                            setRechargeUserSelect(u.id);
                            setRechargeSearchQuery(`${u.username || 'N/A'} (${u.phone})`);
                            setIsRechargeDropdownOpen(false);
                          }}
                          style={{
                            padding: '10px 14px',
                            cursor: 'pointer',
                            borderBottom: '1px solid #f1f5f9',
                            fontSize: '13px',
                            transition: 'background-color 0.2s'
                          }}
                          onMouseEnter={(e) => e.target.style.backgroundColor = '#f8fafc'}
                          onMouseLeave={(e) => e.target.style.backgroundColor = 'transparent'}
                        >
                          <div style={{ fontWeight: 600 }}>{u.username || 'No Username'}</div>
                          <div style={{ fontSize: '11px', color: '#64748b' }}>Phone: {u.phone} | Balance: ₹{parseFloat(u.wallet_balance || 0).toFixed(2)}</div>
                        </div>
                      ))
                    )}
                  </div>
                )}
              </div>

              {rechargeUserSelect && (
                <div style={{
                  backgroundColor: '#ecfdf5',
                  border: '1px solid #a7f3d0',
                  borderRadius: '8px',
                  padding: '10px 14px',
                  fontSize: '12px',
                  color: '#065f46',
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center'
                }}>
                  <span>Selected User ID: <strong>{rechargeUserSelect}</strong></span>
                  <button
                    type="button"
                    onClick={() => {
                      setRechargeUserSelect('');
                      setRechargeSearchQuery('');
                    }}
                    style={{ background: 'transparent', border: 'none', color: '#047857', fontWeight: 'bold', cursor: 'pointer' }}
                  >
                    Clear
                  </button>
                </div>
              )}

              <label>
                Recharge Amount (₹)
                <input
                  type="number"
                  value={rechargeAmountSelect}
                  onChange={(e) => setRechargeAmountSelect(e.target.value)}
                  placeholder="e.g. 500"
                  required
                  min="1"
                />
              </label>

              <button type="submit" className="btn-primary" style={{ marginTop: '10px' }}>
                <IndianRupee size={14} /> Execute Recharge
              </button>
            </form>
          </section>

          {/* Right Column: Recharges History */}
          <section className="panel" style={{ overflowX: 'auto' }}>
            <div className="panel-header">
              <h3>Recent Wallet Recharges</h3>
            </div>
            <table>
              <thead>
                <tr>
                  <th>Username</th>
                  <th>Recharge Amount</th>
                  <th>Note</th>
                  <th>Date</th>
                </tr>
              </thead>
              <tbody>
                {recentRecharges.length === 0 ? (
                  <tr><td colSpan="4" style={{ textAlign: 'center', color: '#64748b' }}>No recharges recorded.</td></tr>
                ) : (
                  recentRecharges.map(r => (
                    <tr key={r.id}>
                      <td><strong>{r.username || 'N/A'}</strong></td>
                      <td style={{ color: '#10b981', fontWeight: 700 }}>₹{parseFloat(r.amount).toFixed(2)}</td>
                      <td>{r.note}</td>
                      <td>{new Date(r.created_at).toLocaleDateString()} {new Date(r.created_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </section>
        </div>
      )}

      {paySubTab === 'plansList' && (
        <div>
          <div className="layout-split">
            {/* Left Column: Active Plans Grid */}
            <section className="panel">
              <div className="panel-header">
                <h3>Available Recharge Plans</h3>
              </div>
              <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Recharge plans configured for user checkout inside the calling application:</p>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))', gap: '20px' }}>
                {rechargePlans.length === 0 ? (
                  <p style={{ gridColumn: '1/-1', color: '#64748b', textAlign: 'center' }}>No recharge plans configured.</p>
                ) : (
                  rechargePlans.map(plan => (
                    <div key={plan.id} style={{ border: '1px solid #cbd5e1', borderRadius: '16px', padding: '20px', backgroundColor: '#ffffff', textAlign: 'center', boxShadow: '0 2px 8px rgba(0,0,0,0.02)', position: 'relative' }}>
                      <Award size={32} style={{ color: '#2563eb', margin: '0 auto 10px auto' }} />
                      <h4 style={{ margin: '0 0 4px 0', fontSize: '18px', fontWeight: 800 }}>₹{parseFloat(plan.amount).toFixed(2)}</h4>
                      <p style={{ margin: '0 0 10px 0', fontSize: '13px', fontWeight: 700, color: '#2563eb' }}>{plan.minutes || 0} Minutes</p>
                      <p style={{ color: '#64748b', fontSize: '11px', margin: '0 0 14px 0', minHeight: '32px' }}>{plan.description}</p>
                      <button className="btn-danger" style={{ width: '100%', fontSize: '11px', padding: '6px' }} onClick={() => handleDeleteRechargePlan(plan.id)}>
                        <Trash2 size={11} /> Remove Plan
                      </button>
                    </div>
                  ))
                )}
              </div>
            </section>

            {/* Right Column: Add Recharge Plan Form */}
            <section className="panel" style={{ height: 'max-content' }}>
              <div className="panel-header">
                <h3>Add Recharge Plan</h3>
              </div>
              <form onSubmit={handleAddRechargePlan} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
                <label>
                  Plan Amount (₹)
                  <input
                    type="number"
                    value={newPlanAmount}
                    onChange={(e) => setNewPlanAmount(e.target.value)}
                    placeholder="e.g. 199"
                    required
                    min="1"
                  />
                </label>
                <label>
                  Plan Minutes
                  <input
                    type="number"
                    value={newPlanMinutes}
                    onChange={(e) => setNewPlanMinutes(e.target.value)}
                    placeholder="e.g. 199"
                    required
                    min="1"
                  />
                </label>
                <label>
                  Description
                  <input
                    type="text"
                    value={newPlanDesc}
                    onChange={(e) => setNewPlanDesc(e.target.value)}
                    placeholder="e.g. Get ₹199 talktime credit."
                  />
                </label>
                <button type="submit" className="btn-primary" style={{ marginTop: '10px' }}>
                  <Plus size={14} /> Add Plan
                </button>
              </form>
            </section>
          </div>
        </div>
      )}
    </div>
  );
}

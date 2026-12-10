import React, { useEffect, useState } from 'react';
import { CreditCard, Plus, Save, UserCheck, RefreshCw } from 'lucide-react';

export default function BillingPlansView({ apiFetch }) {
  const [plans, setPlans] = useState([]);
  const [loading, setLoading] = useState(false);
  const [msg, setMsg] = useState('');

  const [form, setForm] = useState({
    id: '',
    name: '',
    description: '',
    appType: 'puruva_kids',
    billingMode: 'quota_then_per_minute',
    quotaPeriod: 'monthly',
    freeMinutesLimit: 200,
    overageRatePerMinute: 1.0,
    isDefault: false,
    isActive: true,
  });

  const [userId, setUserId] = useState('');
  const [userBilling, setUserBilling] = useState(null);
  const [userForm, setUserForm] = useState({
    planId: '',
    overrideBillingMode: '',
    overrideQuotaPeriod: '',
    overrideFreeMinutesLimit: '',
    overrideRatePerMinute: '',
    resetPeriodUsage: false,
  });

  const loadPlans = async () => {
    setLoading(true);
    try {
      const data = await apiFetch('/api/admin/billing/plans');
      setPlans(Array.isArray(data) ? data : []);
    } catch (e) {
      setMsg(`Failed to load plans: ${e.message}`);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadPlans();
  }, []);

  const savePlan = async (e) => {
    e.preventDefault();
    setMsg('');
    try {
      await apiFetch('/api/admin/billing/plans', {
        method: 'POST',
        body: JSON.stringify({
          ...form,
          freeMinutesLimit: Number(form.freeMinutesLimit) || 0,
          overageRatePerMinute: Number(form.overageRatePerMinute) || 0,
        }),
      });
      setMsg(`Plan "${form.id}" saved.`);
      await loadPlans();
    } catch (err) {
      setMsg(`Error saving plan: ${err.message}`);
    }
  };

  const loadUserBilling = async () => {
    if (!userId.trim()) return;
    setMsg('');
    try {
      const data = await apiFetch(`/api/admin/billing/users/${userId.trim()}`);
      setUserBilling(data);
      const sub = data.subscription || {};
      setUserForm({
        planId: sub.plan_id || '',
        overrideBillingMode: sub.override_billing_mode || '',
        overrideQuotaPeriod: sub.override_quota_period || '',
        overrideFreeMinutesLimit: sub.override_free_minutes_limit ?? '',
        overrideRatePerMinute: sub.override_rate_per_minute ?? '',
        resetPeriodUsage: false,
      });
    } catch (err) {
      setMsg(`Error loading user billing: ${err.message}`);
    }
  };

  const saveUserBilling = async (e) => {
    e.preventDefault();
    if (!userId.trim()) return;
    setMsg('');
    try {
      const payload = {
        planId: userForm.planId || null,
        overrideBillingMode: userForm.overrideBillingMode || null,
        overrideQuotaPeriod: userForm.overrideQuotaPeriod || null,
        overrideFreeMinutesLimit:
          userForm.overrideFreeMinutesLimit === '' ? null : Number(userForm.overrideFreeMinutesLimit),
        overrideRatePerMinute:
          userForm.overrideRatePerMinute === '' ? null : Number(userForm.overrideRatePerMinute),
        resetPeriodUsage: userForm.resetPeriodUsage,
      };
      const res = await apiFetch(`/api/admin/billing/users/${userId.trim()}`, {
        method: 'PUT',
        body: JSON.stringify(payload),
      });
      setUserBilling((prev) => ({ ...prev, effective: res.effective }));
      setMsg('User billing updated.');
    } catch (err) {
      setMsg(`Error updating user billing: ${err.message}`);
    }
  };

  return (
    <div style={{ padding: 20, maxWidth: 1100 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
        <h2 style={{ display: 'flex', alignItems: 'center', gap: 8, margin: 0 }}>
          <CreditCard size={20} /> AI Billing Plans & User Quotas
        </h2>
        <button onClick={loadPlans} disabled={loading} style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          <RefreshCw size={14} /> Refresh
        </button>
      </div>

      {msg && (
        <div style={{ padding: '10px 14px', background: '#eef6ff', border: '1px solid #b6d4fe', borderRadius: 8, marginBottom: 16 }}>
          {msg}
        </div>
      )}

      {/* Existing Plans Table */}
      <div style={{ marginBottom: 24, overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr style={{ background: '#f5f7fa', textAlign: 'left' }}>
              <th style={{ padding: 8 }}>ID</th>
              <th style={{ padding: 8 }}>Name</th>
              <th style={{ padding: 8 }}>App</th>
              <th style={{ padding: 8 }}>Mode</th>
              <th style={{ padding: 8 }}>Period</th>
              <th style={{ padding: 8 }}>Free Mins</th>
              <th style={{ padding: 8 }}>Overage ₹/min</th>
              <th style={{ padding: 8 }}>Default</th>
              <th style={{ padding: 8 }}>Action</th>
            </tr>
          </thead>
          <tbody>
            {plans.map((p) => (
              <tr key={p.id} style={{ borderBottom: '1px solid #eee' }}>
                <td style={{ padding: 8, fontFamily: 'monospace' }}>{p.id}</td>
                <td style={{ padding: 8 }}>{p.name}</td>
                <td style={{ padding: 8 }}>{p.app_type}</td>
                <td style={{ padding: 8 }}>{p.billing_mode}</td>
                <td style={{ padding: 8 }}>{p.quota_period}</td>
                <td style={{ padding: 8 }}>{p.free_minutes_limit}</td>
                <td style={{ padding: 8 }}>₹{p.overage_rate_per_minute}</td>
                <td style={{ padding: 8 }}>{p.is_default ? '✅ Default' : '—'}</td>
                <td style={{ padding: 8 }}>
                  <button
                    onClick={() =>
                      setForm({
                        id: p.id,
                        name: p.name,
                        description: p.description || '',
                        appType: p.app_type,
                        billingMode: p.billing_mode,
                        quotaPeriod: p.quota_period,
                        freeMinutesLimit: p.free_minutes_limit,
                        overageRatePerMinute: p.overage_rate_per_minute,
                        isDefault: p.is_default,
                        isActive: p.is_active,
                      })
                    }
                  >
                    Edit
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {/* Create / Edit Plan Form */}
      <form onSubmit={savePlan} style={{ padding: 16, border: '1px solid #e5e7eb', borderRadius: 10, marginBottom: 24 }}>
        <h3 style={{ marginTop: 0, display: 'flex', alignItems: 'center', gap: 6 }}>
          <Plus size={16} /> Create / Update Plan
        </h3>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))', gap: 12 }}>
          <input placeholder="Plan ID (e.g. plan_kids_weekly)" value={form.id} onChange={(e) => setForm({ ...form, id: e.target.value })} required />
          <input placeholder="Plan Name" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} required />
          <select value={form.appType} onChange={(e) => setForm({ ...form, appType: e.target.value })}>
            <option value="puruva_kids">puruva_kids</option>
            <option value="puruva_main">puruva_main</option>
            <option value="all">all</option>
          </select>
          <select value={form.billingMode} onChange={(e) => setForm({ ...form, billingMode: e.target.value })}>
            <option value="unlimited">unlimited</option>
            <option value="per_minute">per_minute</option>
            <option value="quota_then_per_minute">quota_then_per_minute</option>
            <option value="quota_hard_stop">quota_hard_stop</option>
          </select>
          <select value={form.quotaPeriod} onChange={(e) => setForm({ ...form, quotaPeriod: e.target.value })}>
            <option value="none">none</option>
            <option value="daily">daily</option>
            <option value="weekly">weekly</option>
            <option value="monthly">monthly</option>
          </select>
          <input type="number" placeholder="Free Mins" value={form.freeMinutesLimit} onChange={(e) => setForm({ ...form, freeMinutesLimit: e.target.value })} />
          <input type="number" step="0.1" placeholder="Overage ₹/min" value={form.overageRatePerMinute} onChange={(e) => setForm({ ...form, overageRatePerMinute: e.target.value })} />
          <label style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
            <input type="checkbox" checked={form.isDefault} onChange={(e) => setForm({ ...form, isDefault: e.target.checked })} />
            Default on Register
          </label>
        </div>
        <button type="submit" style={{ marginTop: 12, display: 'flex', alignItems: 'center', gap: 6 }}>
          <Save size={14} /> Save Plan
        </button>
      </form>

      {/* Per-User Override */}
      <div style={{ padding: 16, border: '1px solid #e5e7eb', borderRadius: 10 }}>
        <h3 style={{ marginTop: 0, display: 'flex', alignItems: 'center', gap: 6 }}>
          <UserCheck size={16} /> Per-User Billing Override
        </h3>
        <div style={{ display: 'flex', gap: 8, marginBottom: 12 }}>
          <input
            style={{ flex: 1 }}
            placeholder="Enter User UUID"
            value={userId}
            onChange={(e) => setUserId(e.target.value)}
          />
          <button type="button" onClick={loadUserBilling}>Load User</button>
        </div>

        {userBilling && (
          <form onSubmit={saveUserBilling}>
            <div style={{ marginBottom: 10, fontSize: 13, color: '#374151' }}>
              Effective: <b>{userBilling.effective?.planName}</b> ({userBilling.effective?.billingMode}) — Used{' '}
              <b>{userBilling.effective?.minutesUsedInPeriod}</b> / {userBilling.effective?.freeMinutesLimit} mins
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))', gap: 12 }}>
              <select value={userForm.planId} onChange={(e) => setUserForm({ ...userForm, planId: e.target.value })}>
                <option value="">-- Plan --</option>
                {plans.map((p) => (
                  <option key={p.id} value={p.id}>{p.name}</option>
                ))}
              </select>
              <select value={userForm.overrideBillingMode} onChange={(e) => setUserForm({ ...userForm, overrideBillingMode: e.target.value })}>
                <option value="">No Mode Override</option>
                <option value="unlimited">unlimited</option>
                <option value="per_minute">per_minute</option>
                <option value="quota_then_per_minute">quota_then_per_minute</option>
                <option value="quota_hard_stop">quota_hard_stop</option>
              </select>
              <select value={userForm.overrideQuotaPeriod} onChange={(e) => setUserForm({ ...userForm, overrideQuotaPeriod: e.target.value })}>
                <option value="">No Period Override</option>
                <option value="daily">daily</option>
                <option value="weekly">weekly</option>
                <option value="monthly">monthly</option>
              </select>
              <input
                type="number"
                placeholder="Override Free Mins"
                value={userForm.overrideFreeMinutesLimit}
                onChange={(e) => setUserForm({ ...userForm, overrideFreeMinutesLimit: e.target.value })}
              />
              <input
                type="number"
                step="0.1"
                placeholder="Override ₹/min"
                value={userForm.overrideRatePerMinute}
                onChange={(e) => setUserForm({ ...userForm, overrideRatePerMinute: e.target.value })}
              />
              <label style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                <input
                  type="checkbox"
                  checked={userForm.resetPeriodUsage}
                  onChange={(e) => setUserForm({ ...userForm, resetPeriodUsage: e.target.checked })}
                />
                Reset Used Mins
              </label>
            </div>
            <button type="submit" style={{ marginTop: 12 }}>Update User Billing</button>
          </form>
        )}
      </div>
    </div>
  );
}

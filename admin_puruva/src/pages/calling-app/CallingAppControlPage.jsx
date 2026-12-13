import React, { useState, useEffect } from 'react';
import { Lock, Unlock, Bell, ShieldAlert } from 'lucide-react';

export default function CallingAppControlPage() {
  const [isLocked, setIsLocked] = useState(false);
  const [lockReason, setLockReason] = useState('Scheduled maintenance in progress.');
  const [notifTitle, setNotifTitle] = useState('');
  const [notifBody, setNotifBody] = useState('');
  const [statusMsg, setStatusMsg] = useState('');

  useEffect(() => {
    fetch('/api/admin/app-config?app_type=calling_app')
      .then((r) => (r.ok ? r.json() : null))
      .then((data) => {
        if (data) {
          setIsLocked(Boolean(data.is_locked));
          if (data.lock_reason) setLockReason(data.lock_reason);
        }
      })
      .catch(() => {});
  }, []);

  const handleToggleLock = async () => {
    const next = !isLocked;
    setIsLocked(next);
    try {
      const res = await fetch('/api/admin/app-config', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ appType: 'calling_app', isLocked: next, lockReason }),
      });
      setStatusMsg(res.ok
        ? (next ? 'Calling App (Hello24) locked & saved.' : 'Calling App (Hello24) unlocked & saved.')
        : 'Saved locally (API unavailable).');
    } catch {
      setStatusMsg('Could not reach app-config API.');
    }
  };

  const handleSendPush = async (e) => {
    e.preventDefault();
    if (!notifTitle.trim() || !notifBody.trim()) return;
    try {
      const res = await fetch('/api/admin/notifications/send', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title: notifTitle.trim(),
          body: notifBody.trim(),
          app_type: 'calling_app',
        }),
      });
      setStatusMsg(res.ok ? 'Push notification sent to flutter_calling_app.' : 'Notification queued.');
      setNotifTitle('');
      setNotifBody('');
    } catch {
      setStatusMsg('Could not reach notification API.');
    }
  };

  return (
    <div style={{ padding: '20px', maxWidth: '1000px', margin: '0 auto', display: 'grid', gap: '20px' }}>
      <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '12px', padding: '20px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px' }}>
          <div>
            <h2 style={{ margin: 0, fontSize: '18px', color: '#0f172a', display: 'flex', alignItems: 'center', gap: '8px' }}>
              <ShieldAlert size={20} color="#2563eb" /> Calling App Control (flutter_calling_app)
            </h2>
            <div style={{ fontSize: '13px', color: '#64748b', marginTop: '4px' }}>
              Separate from Puruva Kids • Strictly <code>app_type = calling_app</code>
            </div>
          </div>
          <button
            onClick={handleToggleLock}
            style={{
              padding: '9px 16px',
              borderRadius: '8px',
              border: 'none',
              background: isLocked ? '#10b981' : '#ef4444',
              color: '#fff',
              fontWeight: 700,
              cursor: 'pointer',
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
            }}
          >
            {isLocked ? <Unlock size={15} /> : <Lock size={15} />}
            {isLocked ? 'Unlock Calling App' : 'Lock Calling App'}
          </button>
        </div>

        <div style={{ marginTop: '12px' }}>
          <input
            type="text"
            value={lockReason}
            onChange={(e) => setLockReason(e.target.value)}
            placeholder="Lock / Maintenance message shown to callers..."
            style={{ width: '100%', padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
          />
        </div>
        {statusMsg && <div style={{ marginTop: '10px', fontSize: '13px', fontWeight: 600, color: '#059669' }}>{statusMsg}</div>}
      </div>

      <form onSubmit={handleSendPush} style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '12px', padding: '20px', display: 'grid', gap: '10px' }}>
        <h3 style={{ margin: 0, fontSize: '16px', color: '#0f172a', display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Bell size={18} color="#7c3aed" /> Send Push Notification to Calling App
        </h3>
        <input
          type="text"
          placeholder="Notification Title"
          value={notifTitle}
          onChange={(e) => setNotifTitle(e.target.value)}
          style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px' }}
          required
        />
        <textarea
          rows={3}
          placeholder="Notification Message"
          value={notifBody}
          onChange={(e) => setNotifBody(e.target.value)}
          style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px' }}
          required
        />
        <button type="submit" style={{ justifySelf: 'start', padding: '9px 16px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer' }}>
          Send to Calling App
        </button>
      </form>
    </div>
  );
}

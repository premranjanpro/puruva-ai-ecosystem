import React, { useState, useEffect } from 'react';
import { Bell, Plus, Save, Trash2, CheckCircle2, XCircle, Send } from 'lucide-react';
import KidsModal from './KidsModal';

const NOTIF_CATEGORIES = ['Daily Quest', 'New Story', 'Mystery Alert', 'Study Tip', 'Reward'];
const CLASSES = ['All', 'Nursery', 'LKG', 'UKG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5'];
const ACTIONS = [
  { value: 'open_dashboard', label: 'Open Dashboard' },
  { value: 'open_mystery_box', label: 'Open Mystery Box 🎁' },
  { value: 'open_adventure', label: 'Open 3D Adventure 🌍' },
  { value: 'open_story', label: 'Open Stories 📖' },
  { value: 'open_puzzle', label: 'Open Puzzles 🧩' },
];

const inputStyle = {
  padding: '8px 10px',
  borderRadius: '8px',
  border: '1px solid #cbd5e1',
  background: '#ffffff',
  color: '#0f172a',
  fontSize: '12.5px',
  boxSizing: 'border-box',
};

export default function KidsNotificationsManager({ onVersionChange }) {
  const [items, setItems] = useState([]);
  const [editing, setEditing] = useState(null);
  const [saving, setSaving] = useState(false);
  const [msg, setMsg] = useState('');

  const load = async () => {
    const res = await fetch('/api/admin/kids/notifications');
    if (res.ok) {
      const data = await res.json();
      setItems(data.notifications || []);
      if (onVersionChange && data.version) onVersionChange(data.version);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const startNew = () => {
    setEditing({
      id: '',
      title: '',
      body: '',
      category: 'Daily Quest',
      class_level: 'All',
      age_min: 3,
      age_max: 12,
      emoji: '🔔',
      image_url: '',
      action_type: 'open_mystery_box',
      action_target: '',
      is_active: true,
      send_push: true,
    });
  };

  const handleSave = async (e) => {
    e.preventDefault();
    if (!editing) return;
    setSaving(true);
    setMsg('');
    try {
      const res = await fetch('/api/admin/kids/notifications', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          id: editing.id || null,
          title: editing.title,
          body: editing.body,
          category: editing.category,
          classLevel: editing.class_level,
          ageMin: Number(editing.age_min) || 3,
          ageMax: Number(editing.age_max) || 12,
          emoji: editing.emoji || '🔔',
          imageUrl: editing.image_url || '',
          actionType: editing.action_type,
          actionTarget: editing.action_target || '',
          isActive: Boolean(editing.is_active),
          sendPush: Boolean(editing.send_push),
        }),
      });
      if (res.ok) {
        const data = await res.json();
        if (onVersionChange && data.version) onVersionChange(data.version);
        setMsg(`Saved notification "${editing.title}" ✓`);
        setEditing(null);
        await load();
      }
    } finally {
      setSaving(false);
    }
  };

  const toggleActive = async (n) => {
    const res = await fetch(`/api/admin/kids/notifications/${encodeURIComponent(n.id)}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ isActive: !n.is_active }),
    });
    if (res.ok) {
      const data = await res.json();
      if (onVersionChange && data.version) onVersionChange(data.version);
      await load();
    }
  };

  const remove = async (id) => {
    const res = await fetch(`/api/admin/kids/notifications/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (res.ok) {
      const data = await res.json();
      if (onVersionChange && data.version) onVersionChange(data.version);
      await load();
    }
  };

  return (
    <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '20px', color: '#0f172a', boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px', flexWrap: 'wrap', gap: '10px' }}>
        <div>
          <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
            <Bell size={18} color="#d97706" />
            Kids Notifications &amp; Daily Alerts ({items.length})
          </h3>
          {msg && <div style={{ color: '#059669', fontSize: '12px', fontWeight: 600, marginTop: '4px' }}>{msg}</div>}
        </div>
        <button onClick={startNew} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '7px 14px', borderRadius: '8px', fontSize: '12.5px' }}>
          <Plus size={14} /> New Notification
        </button>
      </div>

      <KidsModal open={Boolean(editing)} onClose={() => setEditing(null)} title="Create / Update Kids Notification" width="640px">
        {editing && (
          <form onSubmit={handleSave} style={{ display: 'grid', gap: '12px' }}>
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: '10px' }}>
              <input required value={editing.title} onChange={(e) => setEditing({ ...editing, title: e.target.value })} placeholder="Notification Title" style={inputStyle} />
              <select value={editing.category} onChange={(e) => setEditing({ ...editing, category: e.target.value })} style={inputStyle}>
                {NOTIF_CATEGORIES.map((c) => <option key={c} value={c}>{c}</option>)}
              </select>
              <select value={editing.class_level} onChange={(e) => setEditing({ ...editing, class_level: e.target.value })} style={inputStyle}>
                {CLASSES.map((c) => <option key={c} value={c}>{c}</option>)}
              </select>
              <div style={{ display: 'flex', gap: '6px' }}>
                <input type="number" min="3" max="12" value={editing.age_min} onChange={(e) => setEditing({ ...editing, age_min: e.target.value })} placeholder="Min Age" style={{ ...inputStyle, width: '50%' }} />
                <input type="number" min="3" max="14" value={editing.age_max} onChange={(e) => setEditing({ ...editing, age_max: e.target.value })} placeholder="Max Age" style={{ ...inputStyle, width: '50%' }} />
              </div>
              <select value={editing.action_type} onChange={(e) => setEditing({ ...editing, action_type: e.target.value })} style={inputStyle}>
                {ACTIONS.map((a) => <option key={a.value} value={a.value}>{a.label}</option>)}
              </select>
              <input value={editing.emoji} onChange={(e) => setEditing({ ...editing, emoji: e.target.value })} placeholder="Emoji 🔔" style={inputStyle} />
            </div>
            <textarea rows={3} required value={editing.body} onChange={(e) => setEditing({ ...editing, body: e.target.value })} placeholder="Message body for kids..." style={{ ...inputStyle, width: '100%', fontFamily: 'inherit' }} />
            <div style={{ display: 'flex', gap: '14px', alignItems: 'center', flexWrap: 'wrap', justifyContent: 'space-between' }}>
              <div style={{ display: 'flex', gap: '14px', alignItems: 'center' }}>
                <label style={{ display: 'flex', alignItems: 'center', gap: '5px', fontSize: '12.5px' }}>
                  <input type="checkbox" checked={Boolean(editing.is_active)} onChange={(e) => setEditing({ ...editing, is_active: e.target.checked })} /> Active in App
                </label>
                <label style={{ display: 'flex', alignItems: 'center', gap: '5px', fontSize: '12.5px', color: '#fbbf24' }}>
                  <input type="checkbox" checked={Boolean(editing.send_push)} onChange={(e) => setEditing({ ...editing, send_push: e.target.checked })} />
                  <Send size={12} /> Also Send Push (FCM)
                </label>
              </div>
              <div style={{ display: 'flex', gap: '10px' }}>
                <button type="button" onClick={() => setEditing(null)} style={{ ...inputStyle, cursor: 'pointer', padding: '8px 14px' }}>Cancel</button>
                <button type="submit" disabled={saving} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '8px 16px', borderRadius: '8px', fontSize: '12.5px' }}>
                  <Save size={13} /> {saving ? 'Saving...' : 'Save & Sync'}
                </button>
              </div>
            </div>
          </form>
        )}
      </KidsModal>

      <div style={{ display: 'grid', gap: '10px' }}>
        {items.map((n) => (
          <div key={n.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '12px', padding: '12px 14px', borderRadius: '10px', background: '#f8fafc', border: '1px solid #e2e8f0', opacity: n.is_active ? 1 : 0.55 }}>
            <div>
              <div style={{ fontWeight: 600, fontSize: '14px', color: '#0f172a' }}>{n.emoji || '🔔'} {n.title}</div>
              <div style={{ fontSize: '12.5px', color: '#334155', marginTop: '3px' }}>{n.body}</div>
              <div style={{ fontSize: '11px', color: '#64748b', marginTop: '5px' }}>
                {n.category} • {n.class_level} • Age {n.age_min}-{n.age_max} yrs • Action: <code>{n.action_type}</code>
              </div>
            </div>
            <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
              <button onClick={() => toggleActive(n)} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: n.is_active ? 'rgba(16,185,129,0.18)' : 'rgba(239,68,68,0.18)', color: n.is_active ? '#34d399' : '#f87171' }}>
                {n.is_active ? <CheckCircle2 size={12} /> : <XCircle size={12} />}
                {n.is_active ? 'Active' : 'Paused'}
              </button>
              <button onClick={() => remove(n.id)} style={{ padding: '4px 8px', borderRadius: '6px', background: 'rgba(239,68,68,0.15)', color: '#f87171', border: '1px solid rgba(239,68,68,0.3)', cursor: 'pointer' }}>
                <Trash2 size={12} />
              </button>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

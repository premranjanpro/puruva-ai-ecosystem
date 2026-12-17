import React, { useEffect, useState } from 'react';
import StudyItemUsageModal from './StudyItemUsageModal';

export default function MysteryBoxesPage() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(false);
  const [editing, setEditing] = useState(null);
  const [usageItem, setUsageItem] = useState(null);

  const load = async () => {
    setLoading(true);
    try {
      const res = await fetch('/api/kids/mystery-boxes');
      const data = await res.json();
      setItems(Array.isArray(data.items) ? data.items : []);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const handleSave = async () => {
    if (!editing?.title?.trim() || !editing?.surpriseMessage?.trim()) return;
    const isNew = !editing.id;
    const url = isNew ? '/api/kids/mystery-boxes' : `/api/kids/mystery-boxes/${editing.id}`;
    await fetch(url, {
      method: isNew ? 'POST' : 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: editing.title.trim(),
        rewardStars: Number(editing.rewardStars || 5),
        badgeEmoji: editing.badgeEmoji || '🎁',
        imageUrl: editing.imageUrl || null,
        surpriseMessage: editing.surpriseMessage.trim(),
        isActive: editing.isActive !== false,
        ageMin: Number(editing.ageMin || 3),
        ageMax: Number(editing.ageMax || 12),
        boxType: editing.boxType || 'scratch_card',
        outcomeType: editing.outcomeType || 'stars',
      }),
    });
    setEditing(null);
    await load();
  };

  const handleDelete = async (id) => {
    if (!window.confirm('Delete this Mystery Box?')) return;
    await fetch(`/api/kids/mystery-boxes/${id}`, { method: 'DELETE' });
    await load();
  };

  return (
    <div style={{ padding: 16 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
        <div>
          <h3 style={{ margin: 0 }}>🎁 Mystery Box Rewards (Non-Repeating Per User)</h3>
          <p style={{ margin: '4px 0 0', fontSize: 12.5, color: '#64748b' }}>
            Once a user claims a Mystery Box on Dashboard or in Chat, it never repeats for that user — the next unclaimed box is served.
          </p>
        </div>
        <button
          type="button"
          onClick={() => setEditing({ title: '', rewardStars: 5, badgeEmoji: '🎁', imageUrl: '', surpriseMessage: '', isActive: true })}
          style={{ padding: '8px 14px', borderRadius: 8, border: 'none', background: '#4f46e5', color: '#fff', fontWeight: 700, cursor: 'pointer' }}
        >
          + Add New
        </button>
      </div>

      <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: 10, overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr style={{ background: '#f8fafc', textAlign: 'left', borderBottom: '1px solid #e2e8f0' }}>
              <th style={{ padding: '10px 12px' }}>Badge</th>
              <th style={{ padding: '10px 12px' }}>Title</th>
              <th style={{ padding: '10px 12px' }}>Age / Type</th>
              <th style={{ padding: '10px 12px' }}>Stars</th>
              <th style={{ padding: '10px 12px' }}>Surprise Message</th>
              <th style={{ padding: '10px 12px', textAlign: 'right' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={5} style={{ padding: 20, textAlign: 'center' }}>Loading...</td></tr>
            ) : items.map((it) => (
              <tr key={it.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                <td style={{ padding: '10px 12px', fontSize: 22 }}>{it.badgeEmoji}</td>
                <td style={{ padding: '10px 12px', fontWeight: 600 }}>{it.title}</td>
                <td style={{ padding: '10px 12px', fontSize: 12, color: '#475569' }}>{it.ageMin || 3}–{it.ageMax || 12} yrs • {it.boxType || 'scratch_card'} • {it.outcomeType || 'stars'}</td>
                <td style={{ padding: '10px 12px', fontWeight: 700, color: '#d97706' }}>+{it.rewardStars} ⭐</td>
                <td style={{ padding: '10px 12px', maxWidth: 320 }}>{it.surpriseMessage}</td>
                <td style={{ padding: '10px 12px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                  <button type="button" onClick={() => setUsageItem({ id: `mystery_${it.id}`, title: it.title })} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#eef2ff', color: '#4338ca', fontWeight: 700, marginRight: 6, cursor: 'pointer' }}>📊 Logs</button>
                  <button type="button" onClick={() => setEditing(it)} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#e0f2fe', color: '#0369a1', fontWeight: 700, marginRight: 6, cursor: 'pointer' }}>Edit</button>
                  <button type="button" onClick={() => handleDelete(it.id)} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#fee2e2', color: '#b91c1c', fontWeight: 700, cursor: 'pointer' }}>Delete</button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <StudyItemUsageModal item={usageItem} onClose={() => setUsageItem(null)} />

      {editing && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.55)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 1200, padding: 16 }}>
          <div style={{ background: '#fff', borderRadius: 12, maxWidth: 500, width: '100%', padding: 20 }}>
            <h3 style={{ marginTop: 0 }}>{editing.id ? 'Edit Mystery Box' : 'Add Mystery Box'}</h3>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              <input placeholder="Title (e.g. Golden Star Chest)" value={editing.title || ''} onChange={(e) => setEditing({ ...editing, title: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                <input type="number" min="1" placeholder="Reward Stars" value={editing.rewardStars || 5} onChange={(e) => setEditing({ ...editing, rewardStars: parseInt(e.target.value || '5', 10) })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
                <input placeholder="Badge Emoji (e.g. 🎁)" value={editing.badgeEmoji || '🎁'} onChange={(e) => setEditing({ ...editing, badgeEmoji: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
              </div>
              <input placeholder="Optional Image URL" value={editing.imageUrl || ''} onChange={(e) => setEditing({ ...editing, imageUrl: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                <select value={`${editing.ageMin || 3}-${editing.ageMax || 12}`} onChange={(e) => { const [a, b] = e.target.value.split('-').map(Number); setEditing({ ...editing, ageMin: a, ageMax: b }); }} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
                  <option value="3-5">Ages 3–5 yrs</option>
                  <option value="6-8">Ages 6–8 yrs</option>
                  <option value="9-12">Ages 9–12 yrs</option>
                  <option value="3-12">All Ages (3–12)</option>
                </select>
                <select value={editing.boxType || 'scratch_card'} onChange={(e) => setEditing({ ...editing, boxType: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
                  <option value="scratch_card">🎫 Scratch Card</option>
                  <option value="gift_box">🎁 Gift Box</option>
                </select>
              </div>
              <select value={editing.outcomeType || 'stars'} onChange={(e) => setEditing({ ...editing, outcomeType: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
                <option value="stars">⭐ Stars Reward</option>
                <option value="badge">🏅 Badge Reward</option>
                <option value="try_later">😅 Try Later</option>
                <option value="mini_quest">🎯 Mini Quest</option>
              </select>
              <textarea rows={3} placeholder="Surprise Message" value={editing.surpriseMessage || ''} onChange={(e) => setEditing({ ...editing, surpriseMessage: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
            </div>
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8, marginTop: 14 }}>
              <button type="button" onClick={() => setEditing(null)} style={{ padding: '8px 14px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff' }}>Cancel</button>
              <button type="button" onClick={handleSave} style={{ padding: '8px 14px', borderRadius: 8, border: 'none', background: '#4f46e5', color: '#fff', fontWeight: 700 }}>Save</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

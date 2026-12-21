import React, { useEffect, useState } from 'react';
import MobileStudyPreviewModal from './MobileStudyPreviewModal';
import StudyItemUsageModal from './StudyItemUsageModal';

export default function MysteryBoxesPage() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(false);
  const [editing, setEditing] = useState(null);
  const [previewItem, setPreviewItem] = useState(null);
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

  const parseQuestOptions = (raw) => {
    if (Array.isArray(raw)) return raw.map((x) => String(x).trim()).filter(Boolean);
    if (typeof raw === 'string') {
      try {
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed)) return parsed.map((x) => String(x).trim()).filter(Boolean);
      } catch {}
      return raw.split(/[,\n]/).map((x) => x.trim()).filter(Boolean);
    }
    return [];
  };

  const openEditor = (it) => {
    const opts = parseQuestOptions(it.questOptions ?? it.questOptionsJson);
    setEditing({
      ...it,
      rarity: it.rarity || 'common',
      animationTheme: it.animationTheme || 'gold_sparkle',
      rewardBadgeTitle: it.rewardBadgeTitle || '',
      questQuestion: it.questQuestion || '',
      questOptionsText: opts.join(', '),
      questAnswer: it.questAnswer || '',
    });
  };

  const handleSave = async () => {
    if (!editing?.title?.trim() || !editing?.surpriseMessage?.trim()) return;
    const isNew = !editing.id;
    const url = isNew ? '/api/kids/mystery-boxes' : `/api/kids/mystery-boxes/${editing.id}`;
    const questOpts = parseQuestOptions(editing.questOptionsText ?? editing.questOptions ?? editing.questOptionsJson);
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
        rarity: editing.rarity || 'common',
        rewardBadgeTitle: editing.rewardBadgeTitle?.trim() || null,
        animationTheme: editing.animationTheme || 'gold_sparkle',
        questQuestion: editing.questQuestion?.trim() || null,
        questOptions: questOpts,
        questAnswer: editing.questAnswer?.trim() || null,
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
          onClick={() => openEditor({ title: '', rewardStars: 5, badgeEmoji: '🎁', imageUrl: '', surpriseMessage: '', isActive: true, ageMin: 3, ageMax: 12, boxType: 'scratch_card', outcomeType: 'stars', rarity: 'rare', animationTheme: 'galaxy', rewardBadgeTitle: '', questQuestion: '', questOptionsText: '', questAnswer: '' })}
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
              <th style={{ padding: '10px 12px' }}>Title & Rarity</th>
              <th style={{ padding: '10px 12px' }}>Age / Type / Theme</th>
              <th style={{ padding: '10px 12px' }}>Stars / Badge Reward</th>
              <th style={{ padding: '10px 12px' }}>Surprise & Mini-Quest</th>
              <th style={{ padding: '10px 12px', textAlign: 'right' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={6} style={{ padding: 20, textAlign: 'center' }}>Loading...</td></tr>
            ) : items.map((it) => (
              <tr key={it.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                <td style={{ padding: '10px 12px', fontSize: 22 }}>{it.badgeEmoji}</td>
                <td style={{ padding: '10px 12px', fontWeight: 600 }}>
                  <div>{it.title}</div>
                  <span style={{ display: 'inline-block', marginTop: 3, fontSize: 10.5, fontWeight: 700, padding: '2px 7px', borderRadius: 99, background: it.rarity === 'legendary' ? '#fef3c7' : it.rarity === 'epic' ? '#f3e8ff' : it.rarity === 'rare' ? '#e0f2fe' : '#f1f5f9', color: it.rarity === 'legendary' ? '#b45309' : it.rarity === 'epic' ? '#7e22ce' : it.rarity === 'rare' ? '#0369a1' : '#475569', textTransform: 'uppercase' }}>
                    {it.rarity || 'common'}
                  </span>
                </td>
                <td style={{ padding: '10px 12px', fontSize: 12, color: '#475569' }}>
                  <div>{it.ageMin || 3}–{it.ageMax || 12} yrs • {it.boxType || 'scratch_card'}</div>
                  <div style={{ color: '#64748b' }}>{it.outcomeType || 'stars'} • 🎨 {it.animationTheme || 'gold_sparkle'}</div>
                </td>
                <td style={{ padding: '10px 12px', fontWeight: 700, color: '#d97706' }}>
                  <div>+{it.rewardStars} ⭐</div>
                  {it.rewardBadgeTitle && <div style={{ fontSize: 11.5, color: '#4f46e5', fontWeight: 600 }}>🏅 {it.rewardBadgeTitle}</div>}
                </td>
                <td style={{ padding: '10px 12px', maxWidth: 320 }}>
                  <div>{it.surpriseMessage}</div>
                  {it.questQuestion && <div style={{ marginTop: 4, fontSize: 11.5, color: '#7c3aed' }}>🎯 Quest: {it.questQuestion}</div>}
                </td>
                <td style={{ padding: '10px 12px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                  <button type="button" onClick={() => setPreviewItem(it)} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#ede9fe', color: '#5b21b6', fontWeight: 700, marginRight: 6, cursor: 'pointer' }}>📱 View</button>
                  <button type="button" onClick={() => setUsageItem({ id: `mystery_${it.id}`, title: it.title })} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#eef2ff', color: '#4338ca', fontWeight: 700, marginRight: 6, cursor: 'pointer' }}>📊 Logs</button>
                  <button type="button" onClick={() => openEditor(it)} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#e0f2fe', color: '#0369a1', fontWeight: 700, marginRight: 6, cursor: 'pointer' }}>Edit</button>
                  <button type="button" onClick={() => handleDelete(it.id)} style={{ padding: '5px 10px', borderRadius: 6, border: 'none', background: '#fee2e2', color: '#b91c1c', fontWeight: 700, cursor: 'pointer' }}>Delete</button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <StudyItemUsageModal item={usageItem} onClose={() => setUsageItem(null)} />
      {previewItem && (
        <MobileStudyPreviewModal item={previewItem} itemType="mystery_box" onClose={() => setPreviewItem(null)} />
      )}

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
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                <select value={editing.outcomeType || 'stars'} onChange={(e) => setEditing({ ...editing, outcomeType: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
                  <option value="stars">⭐ Stars Reward</option>
                  <option value="badge">🏅 Badge Reward</option>
                  <option value="try_later">😅 Try Later</option>
                  <option value="mini_quest">🎯 Mini Quest</option>
                </select>
                <select value={editing.rarity || 'common'} onChange={(e) => setEditing({ ...editing, rarity: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
                  <option value="common">✨ Common</option>
                  <option value="rare">💎 Rare</option>
                  <option value="epic">🌟 Epic</option>
                  <option value="legendary">👑 Legendary</option>
                </select>
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                <select value={editing.animationTheme || 'gold_sparkle'} onChange={(e) => setEditing({ ...editing, animationTheme: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
                  <option value="gold_sparkle">✨ Gold Sparkle</option>
                  <option value="galaxy">🌌 Galaxy Glow</option>
                  <option value="rainbow">🌈 Rainbow Burst</option>
                  <option value="confetti">🎉 Confetti Party</option>
                </select>
                <input placeholder="Reward Badge Title (e.g. Space Captain)" value={editing.rewardBadgeTitle || ''} onChange={(e) => setEditing({ ...editing, rewardBadgeTitle: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
              </div>
              <textarea rows={2} placeholder="Surprise Message" value={editing.surpriseMessage || ''} onChange={(e) => setEditing({ ...editing, surpriseMessage: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
              <div style={{ background: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: 8, padding: 10, display: 'flex', flexDirection: 'column', gap: 8 }}>
                <div style={{ fontSize: 12, fontWeight: 700, color: '#475569' }}>🎯 Optional Mini-Quest (Unlock Before Reveal)</div>
                <input placeholder="Quest Question (e.g. Which planet has rings?)" value={editing.questQuestion || ''} onChange={(e) => setEditing({ ...editing, questQuestion: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
                  <input placeholder="Options (comma separated: Mars, Saturn, Venus)" value={editing.questOptionsText || ''} onChange={(e) => setEditing({ ...editing, questOptionsText: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
                  <input placeholder="Correct Answer (e.g. Saturn)" value={editing.questAnswer || ''} onChange={(e) => setEditing({ ...editing, questAnswer: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }} />
                </div>
              </div>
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

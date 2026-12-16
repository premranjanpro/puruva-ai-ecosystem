import React, { useEffect, useState } from 'react';

const RANGES = [
  { key: '7d', label: 'Last 7 Days' },
  { key: 'week', label: 'This Week' },
  { key: 'month', label: 'This Month' },
  { key: 'all', label: 'All Time' },
];

export default function KidsStudyCachePanel() {
  const [range, setRange] = useState('7d');
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(false);
  const [summary, setSummary] = useState({ totalEntries: 0, totalTimesOpened: 0, llmCallsSaved: 0, activeUsers: 0 });
  const [items, setItems] = useState([]);
  const [selected, setSelected] = useState(null);
  const [editText, setEditText] = useState('');
  const [saving, setSaving] = useState(false);

  const loadData = async (r = range, q = search) => {
    setLoading(true);
    try {
      const params = new URLSearchParams({ range: r });
      if (q.trim()) params.set('q', q.trim());
      const res = await fetch(`/api/kids/study-cache?${params.toString()}`);
      const data = await res.json();
      if (data.summary) setSummary(data.summary);
      setItems(Array.isArray(data.items) ? data.items : []);
    } catch (e) {
      console.error('Failed to load study cache:', e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData(range, search);
  }, [range]);

  const openModal = (item) => {
    setSelected(item);
    setEditText(item.aiResponseText || '');
  };

  const handleSave = async () => {
    if (!selected || !editText.trim()) return;
    setSaving(true);
    try {
      const res = await fetch(`/api/kids/study-cache/${selected.id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ aiResponseText: editText.trim() }),
      });
      if (res.ok) {
        setSelected(null);
        await loadData();
      }
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (id) => {
    if (!window.confirm('Delete this cached AI response? Next open will regenerate from LLM.')) return;
    await fetch(`/api/kids/study-cache/${id}`, { method: 'DELETE' });
    if (selected?.id === id) setSelected(null);
    await loadData();
  };

  const handleBulkDelete = async () => {
    if (!window.confirm(`Delete all cached entries matching "${range}" filter?`)) return;
    const params = new URLSearchParams({ range });
    if (search.trim()) params.set('q', search.trim());
    await fetch(`/api/kids/study-cache?${params.toString()}`, { method: 'DELETE' });
    await loadData();
  };

  return (
    <div style={{ padding: '20px', maxWidth: '1300px', margin: '0 auto' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px', flexWrap: 'wrap', gap: '12px' }}>
        <div>
          <h2 style={{ margin: 0, fontSize: '20px', fontWeight: 700 }}>⚡ Study Cache &amp; Reporting</h2>
          <p style={{ margin: '4px 0 0', fontSize: '13px', color: '#64748b' }}>
            Manual aur AI Agent dono opens par cached response reuse hota hai aur usage count track hota hai.
          </p>
        </div>
        <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
          {RANGES.map((r) => (
            <button
              key={r.key}
              onClick={() => setRange(r.key)}
              style={{
                padding: '6px 12px',
                borderRadius: '8px',
                border: '1px solid #cbd5e1',
                background: range === r.key ? '#4f46e5' : '#fff',
                color: range === r.key ? '#fff' : '#334155',
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              {r.label}
            </button>
          ))}
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))', gap: '12px', marginBottom: '16px' }}>
        <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '14px' }}>
          <div style={{ fontSize: '12px', color: '#64748b' }}>Cached Items</div>
          <div style={{ fontSize: '24px', fontWeight: 700, color: '#0f172a' }}>{summary.totalEntries}</div>
        </div>
        <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '14px' }}>
          <div style={{ fontSize: '12px', color: '#64748b' }}>Total Times Used</div>
          <div style={{ fontSize: '24px', fontWeight: 700, color: '#4f46e5' }}>{summary.totalTimesOpened}</div>
        </div>
        <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '14px' }}>
          <div style={{ fontSize: '12px', color: '#64748b' }}>LLM Calls Saved</div>
          <div style={{ fontSize: '24px', fontWeight: 700, color: '#16a34a' }}>{summary.llmCallsSaved}</div>
        </div>
        <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '14px' }}>
          <div style={{ fontSize: '12px', color: '#64748b' }}>Active Kids</div>
          <div style={{ fontSize: '24px', fontWeight: 700, color: '#0284c7' }}>{summary.activeUsers}</div>
        </div>
      </div>

      <div style={{ display: 'flex', gap: '10px', marginBottom: '14px', flexWrap: 'wrap' }}>
        <input
          type="text"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && loadData(range, search)}
          placeholder="Search user_id, item_id, or response text..."
          style={{ flex: 1, minWidth: '240px', padding: '8px 12px', borderRadius: '8px', border: '1px solid #cbd5e1' }}
        />
        <button onClick={() => loadData(range, search)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
          🔍 Search
        </button>
        <button onClick={handleBulkDelete} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #fecaca', background: '#fef2f2', color: '#dc2626', fontWeight: 600, cursor: 'pointer' }}>
          🗑️ Delete Filtered
        </button>
      </div>

      <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '10px', overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '13px' }}>
          <thead>
            <tr style={{ background: '#f8fafc', textAlign: 'left', borderBottom: '1px solid #e2e8f0' }}>
              <th style={{ padding: '10px 12px' }}>User ID</th>
              <th style={{ padding: '10px 12px' }}>Item ID</th>
              <th style={{ padding: '10px 12px' }}>Lang</th>
              <th style={{ padding: '10px 12px' }}>Times Used</th>
              <th style={{ padding: '10px 12px' }}>Last Used</th>
              <th style={{ padding: '10px 12px' }}>Cached AI Response</th>
              <th style={{ padding: '10px 12px', textAlign: 'right' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={7} style={{ padding: '20px', textAlign: 'center', color: '#64748b' }}>Loading...</td></tr>
            ) : items.length === 0 ? (
              <tr><td colSpan={7} style={{ padding: '20px', textAlign: 'center', color: '#64748b' }}>No cached study responses found for this filter.</td></tr>
            ) : (
              items.map((item) => (
                <tr key={item.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                  <td style={{ padding: '10px 12px', fontWeight: 600 }}>{item.userId}</td>
                  <td style={{ padding: '10px 12px' }}>{item.itemId}</td>
                  <td style={{ padding: '10px 12px' }}>{item.languageCode}</td>
                  <td style={{ padding: '10px 12px', fontWeight: 700, color: '#4f46e5' }}>{item.timesOpened}x</td>
                  <td style={{ padding: '10px 12px', color: '#64748b' }}>{new Date(item.lastUsedAt).toLocaleString()}</td>
                  <td style={{ padding: '10px 12px', maxWidth: '340px', whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                    {item.aiResponseText}
                  </td>
                  <td style={{ padding: '10px 12px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                    <button onClick={() => openModal(item)} style={{ marginRight: '6px', padding: '4px 10px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
                      👁️ View / Edit
                    </button>
                    <button onClick={() => handleDelete(item.id)} style={{ padding: '4px 10px', borderRadius: '6px', border: '1px solid #fecaca', background: '#fef2f2', color: '#dc2626', cursor: 'pointer' }}>
                      🗑️ Delete
                    </button>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      {selected && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.55)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 1000, padding: '16px' }}>
          <div style={{ background: '#fff', borderRadius: '12px', maxWidth: '640px', width: '100%', padding: '20px', boxShadow: '0 20px 40px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
              <h3 style={{ margin: 0 }}>Cached AI Response Details</h3>
              <button onClick={() => setSelected(null)} style={{ border: 'none', background: 'transparent', fontSize: '18px', cursor: 'pointer' }}>✖</button>
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px', fontSize: '13px', background: '#f8fafc', padding: '10px', borderRadius: '8px', marginBottom: '12px' }}>
              <div><strong>User ID:</strong> {selected.userId}</div>
              <div><strong>Item ID:</strong> {selected.itemId}</div>
              <div><strong>Language:</strong> {selected.languageCode}</div>
              <div><strong>Times Used:</strong> {selected.timesOpened}x</div>
              <div style={{ gridColumn: '1 / -1' }}><strong>Last Used:</strong> {new Date(selected.lastUsedAt).toLocaleString()}</div>
            </div>
            <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '6px' }}>
              AI Response Text (Edit if LLM response needs improvement):
            </label>
            <textarea
              rows={5}
              value={editText}
              onChange={(e) => setEditText(e.target.value)}
              style={{ width: '100%', padding: '10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '14px', boxSizing: 'border-box' }}
            />
            <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: '14px' }}>
              <button onClick={() => handleDelete(selected.id)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #fecaca', background: '#fef2f2', color: '#dc2626', fontWeight: 600, cursor: 'pointer' }}>
                🗑️ Delete Entry
              </button>
              <div style={{ display: 'flex', gap: '8px' }}>
                <button onClick={() => setSelected(null)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
                  Cancel
                </button>
                <button onClick={handleSave} disabled={saving} style={{ padding: '8px 14px', borderRadius: '8px', border: 'none', background: '#4f46e5', color: '#fff', fontWeight: 600, cursor: 'pointer' }}>
                  {saving ? 'Saving...' : '💾 Save Changes'}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

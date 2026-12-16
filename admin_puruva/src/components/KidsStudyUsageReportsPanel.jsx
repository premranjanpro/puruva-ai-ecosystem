import React, { useEffect, useState } from 'react';

const RANGES = [
  { key: '7d', label: 'Last 7 Days' },
  { key: 'week', label: 'This Week' },
  { key: 'month', label: 'This Month' },
  { key: 'all', label: 'All Time' },
];

const SOURCE_BADGE = {
  ai_suggested: { label: '🤖 AI Suggested', bg: '#ede9fe', fg: '#5b21b6' },
  user_manual: { label: '👆 User Manual', bg: '#e0f2fe', fg: '#0369a1' },
  user_voice: { label: '🎤 User Voice', bg: '#dcfce7', fg: '#166534' },
};

export default function KidsStudyUsageReportsPanel() {
  const [range, setRange] = useState('7d');
  const [triggerSource, setTriggerSource] = useState('');
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [total, setTotal] = useState(0);
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(false);

  const load = async (p = page) => {
    setLoading(true);
    try {
      const params = new URLSearchParams({ page: String(p), pageSize: '50', range });
      if (triggerSource) params.set('triggerSource', triggerSource);
      if (search.trim()) params.set('q', search.trim());
      const res = await fetch(`/api/kids/study-usage/reports?${params.toString()}`);
      const data = await res.json();
      setItems(Array.isArray(data.items) ? data.items : []);
      setTotal(data.total || 0);
      setTotalPages(Math.max(1, data.totalPages || 1));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    setPage(1);
    load(1);
  }, [range, triggerSource]);

  return (
    <div style={{ padding: '20px', maxWidth: '1320px', margin: '0 auto' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px', flexWrap: 'wrap', gap: '12px' }}>
        <div>
          <h2 style={{ margin: 0, fontSize: '20px', fontWeight: 700 }}>📈 Study Usage Reports (50 / Page)</h2>
          <p style={{ margin: '4px 0 0', fontSize: '13px', color: '#64748b' }}>
            AI Suggested, User Manual, aur User Voice opens with question details &amp; duration spent. Total: {total}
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

      <div style={{ display: 'flex', gap: '10px', marginBottom: '14px', flexWrap: 'wrap' }}>
        <select
          value={triggerSource}
          onChange={(e) => setTriggerSource(e.target.value)}
          style={{ padding: '8px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff' }}
        >
          <option value="">All Sources</option>
          <option value="ai_suggested">🤖 AI Suggested</option>
          <option value="user_manual">👆 User Manual</option>
          <option value="user_voice">🎤 User Voice</option>
        </select>
        <input
          type="text"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && load(1)}
          placeholder="Search item_id, user_id, or question..."
          style={{ flex: 1, minWidth: '240px', padding: '8px 12px', borderRadius: '8px', border: '1px solid #cbd5e1' }}
        />
        <button onClick={() => load(1)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
          🔍 Search
        </button>
      </div>

      <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '10px', overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '13px' }}>
          <thead>
            <tr style={{ background: '#f8fafc', textAlign: 'left', borderBottom: '1px solid #e2e8f0' }}>
              <th style={{ padding: '10px 12px' }}>User ID</th>
              <th style={{ padding: '10px 12px' }}>Item ID</th>
              <th style={{ padding: '10px 12px' }}>Type</th>
              <th style={{ padding: '10px 12px' }}>Source</th>
              <th style={{ padding: '10px 12px' }}>Question / Prompt</th>
              <th style={{ padding: '10px 12px' }}>Duration</th>
              <th style={{ padding: '10px 12px' }}>Time</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={7} style={{ padding: '20px', textAlign: 'center', color: '#64748b' }}>Loading...</td></tr>
            ) : items.length === 0 ? (
              <tr><td colSpan={7} style={{ padding: '20px', textAlign: 'center', color: '#64748b' }}>No usage logs found.</td></tr>
            ) : (
              items.map((it) => {
                const badge = SOURCE_BADGE[it.triggerSource] || SOURCE_BADGE.user_manual;
                return (
                  <tr key={it.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                    <td style={{ padding: '10px 12px', fontWeight: 600 }}>{it.userId}</td>
                    <td style={{ padding: '10px 12px' }}>{it.itemId}</td>
                    <td style={{ padding: '10px 12px' }}>{it.itemType}</td>
                    <td style={{ padding: '10px 12px' }}>
                      <span style={{ padding: '2px 8px', borderRadius: '999px', background: badge.bg, color: badge.fg, fontSize: '11.5px', fontWeight: 600 }}>
                        {badge.label}
                      </span>
                    </td>
                    <td style={{ padding: '10px 12px', maxWidth: '320px' }}>{it.questionOrPrompt || '—'}</td>
                    <td style={{ padding: '10px 12px', fontWeight: 600 }}>{it.durationSeconds}s</td>
                    <td style={{ padding: '10px 12px', color: '#64748b' }}>{new Date(it.createdAt).toLocaleString()}</td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>

      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '14px' }}>
        <span style={{ fontSize: '13px', color: '#64748b' }}>Page {page} of {totalPages}</span>
        <div style={{ display: 'flex', gap: '8px' }}>
          <button disabled={page <= 1} onClick={() => { const p = page - 1; setPage(p); load(p); }} style={{ padding: '6px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
            ← Prev
          </button>
          <button disabled={page >= totalPages} onClick={() => { const p = page + 1; setPage(p); load(p); }} style={{ padding: '6px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
            Next →
          </button>
        </div>
      </div>
    </div>
  );
}

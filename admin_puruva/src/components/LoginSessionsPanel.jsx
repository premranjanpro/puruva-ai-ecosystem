import React, { useEffect, useState, useCallback } from 'react';

export default function LoginSessionsPanel() {
  const [items, setItems] = useState([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [platform, setPlatform] = useState('');
  const [status, setStatus] = useState('');
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(false);

  const load = useCallback(async (targetPage = page) => {
    setLoading(true);
    try {
      const token = localStorage.getItem('admin_token') || '';
      const params = new URLSearchParams({ page: String(targetPage), pageSize: '50' });
      if (platform) params.set('platform', platform);
      if (status) params.set('status', status);
      if (search.trim()) params.set('search', search.trim());

      const res = await fetch(`/api/admin/sessions?${params.toString()}`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (res.ok) {
        const data = await res.json();
        setItems(data.items || []);
        setTotal(data.total || 0);
        setPage(data.page || 1);
        setTotalPages(Math.max(1, data.totalPages || 1));
      }
    } finally {
      setLoading(false);
    }
  }, [page, platform, status, search]);

  useEffect(() => {
    load(1);
  }, [platform, status]);

  const handleRevoke = async (id) => {
    const token = localStorage.getItem('admin_token') || '';
    await fetch(`/api/admin/sessions/${id}/revoke`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
    });
    load(page);
  };

  const handleExtend = async (id) => {
    const token = localStorage.getItem('admin_token') || '';
    await fetch(`/api/admin/sessions/${id}/extend`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ extendDays: 7, accessTtlMinutes: 60 }),
    });
    load(page);
  };

  return (
    <div style={{ padding: 16 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12, flexWrap: 'wrap', gap: 8 }}>
        <h3 style={{ margin: 0 }}>Login Sessions &amp; Refresh Token Report ({total})</h3>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
          <select value={platform} onChange={(e) => setPlatform(e.target.value)} style={{ padding: '6px 10px', borderRadius: 6, border: '1px solid #cbd5e1' }}>
            <option value="">All Platforms</option>
            <option value="android">Android</option>
            <option value="ios">iOS</option>
            <option value="web">Web</option>
          </select>
          <select value={status} onChange={(e) => setStatus(e.target.value)} style={{ padding: '6px 10px', borderRadius: 6, border: '1px solid #cbd5e1' }}>
            <option value="">All Status</option>
            <option value="active">Active</option>
            <option value="revoked">Revoked</option>
            <option value="expired">Expired</option>
          </select>
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search device / IP / OS..."
            style={{ padding: '6px 10px', borderRadius: 6, border: '1px solid #cbd5e1', width: 190 }}
          />
          <button type="button" onClick={() => load(1)} style={{ padding: '6px 12px', borderRadius: 6, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer' }}>
            {loading ? 'Loading...' : 'Search'}
          </button>
        </div>
      </div>

      <div style={{ overflowX: 'auto', border: '1px solid #e2e8f0', borderRadius: 8 }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 12.5 }}>
          <thead style={{ background: '#f8fafc', textAlign: 'left' }}>
            <tr>
              <th style={{ padding: 8 }}>Role / Platform</th>
              <th style={{ padding: 8 }}>OS / Browser / Model</th>
              <th style={{ padding: 8 }}>Device ID &amp; IP</th>
              <th style={{ padding: 8 }}>Refreshes</th>
              <th style={{ padding: 8 }}>Expires / TTL</th>
              <th style={{ padding: 8 }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {items.map((s) => (
              <tr key={s.id} style={{ borderTop: '1px solid #e2e8f0' }}>
                <td style={{ padding: 8 }}>
                  <strong>{s.role}</strong> · {s.platform}
                </td>
                <td style={{ padding: 8 }}>
                  {s.osVersion || '-'} · {s.browserName || s.appVersion || '-'} · {s.deviceModel || '-'}
                </td>
                <td style={{ padding: 8 }}>
                  <code>{s.deviceId}</code>
                  <div style={{ color: '#64748b', fontSize: 11 }}>{s.ipAddress || '-'}</div>
                </td>
                <td style={{ padding: 8 }}>
                  {s.refreshCount}x
                  <div style={{ color: '#64748b', fontSize: 11 }}>
                    {s.lastRefreshedAt ? new Date(s.lastRefreshedAt).toLocaleString() : 'Never'}
                  </div>
                </td>
                <td style={{ padding: 8 }}>
                  {s.revokedAt ? (
                    <span style={{ color: '#dc2626', fontWeight: 700 }}>Revoked</span>
                  ) : (
                    <span>{new Date(s.expiresAt).toLocaleDateString()} ({s.accessTtlMinutes}m)</span>
                  )}
                </td>
                <td style={{ padding: 8, display: 'flex', gap: 6 }}>
                  {!s.revokedAt && (
                    <>
                      <button type="button" onClick={() => handleExtend(s.id)} style={{ padding: '4px 8px', borderRadius: 6, border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer', fontSize: 11 }}>
                        +7d
                      </button>
                      <button type="button" onClick={() => handleRevoke(s.id)} style={{ padding: '4px 8px', borderRadius: 6, border: '1px solid #fca5a5', background: '#fef2f2', color: '#dc2626', cursor: 'pointer', fontSize: 11 }}>
                        Logout
                      </button>
                    </>
                  )}
                </td>
              </tr>
            ))}
            {items.length === 0 && (
              <tr>
                <td colSpan={6} style={{ padding: 16, textAlign: 'center', color: '#64748b' }}>
                  No sessions found.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 10, fontSize: 12 }}>
        <span>Page {page} of {totalPages} (50/page)</span>
        <div style={{ display: 'flex', gap: 6 }}>
          <button type="button" disabled={page <= 1} onClick={() => load(page - 1)} style={{ padding: '4px 10px', borderRadius: 6, border: '1px solid #cbd5e1', background: '#fff', cursor: page <= 1 ? 'not-allowed' : 'pointer' }}>
            Prev
          </button>
          <button type="button" disabled={page >= totalPages} onClick={() => load(page + 1)} style={{ padding: '4px 10px', borderRadius: 6, border: '1px solid #cbd5e1', background: '#fff', cursor: page >= totalPages ? 'not-allowed' : 'pointer' }}>
            Next
          </button>
        </div>
      </div>
    </div>
  );
}

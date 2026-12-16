import React, { useEffect, useState } from 'react';

export default function StudyItemUsageModal({ item, onClose }) {
  const [loading, setLoading] = useState(true);
  const [counts, setCounts] = useState({});
  const [recent, setRecent] = useState([]);

  useEffect(() => {
    if (!item?.id) return;
    setLoading(true);
    fetch(`/api/kids/study-usage/item/${encodeURIComponent(item.id)}`)
      .then((r) => r.json())
      .then((d) => {
        setCounts(d.counts || {});
        setRecent(Array.isArray(d.recent) ? d.recent : []);
      })
      .catch(() => {})
      .finally(() => setLoading(false));
  }, [item?.id]);

  if (!item) return null;

  return (
    <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.55)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 1200, padding: 16 }}>
      <div style={{ background: '#fff', borderRadius: 12, maxWidth: 760, width: '100%', maxHeight: '85vh', overflowY: 'auto', padding: 20, boxShadow: '0 20px 40px rgba(0,0,0,0.2)' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
          <h3 style={{ margin: 0, fontSize: 17 }}>📊 Usage Logs — {item.title || item.id} (Last 20)</h3>
          <button onClick={onClose} style={{ border: 'none', background: 'transparent', fontSize: 18, cursor: 'pointer' }}>✖</button>
        </div>
        {loading ? (
          <div style={{ padding: 20, textAlign: 'center', color: '#64748b' }}>Loading usage logs...</div>
        ) : (
          <>
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: 8, marginBottom: 14 }}>
              <div style={{ background: '#ede9fe', padding: 10, borderRadius: 8 }}>
                <div style={{ fontSize: 11, color: '#5b21b6' }}>🤖 AI Suggested</div>
                <div style={{ fontSize: 20, fontWeight: 700, color: '#5b21b6' }}>{counts.aiSuggestedCount || 0}</div>
              </div>
              <div style={{ background: '#e0f2fe', padding: 10, borderRadius: 8 }}>
                <div style={{ fontSize: 11, color: '#0369a1' }}>👆 User Manual</div>
                <div style={{ fontSize: 20, fontWeight: 700, color: '#0369a1' }}>{counts.userManualCount || 0}</div>
              </div>
              <div style={{ background: '#dcfce7', padding: 10, borderRadius: 8 }}>
                <div style={{ fontSize: 11, color: '#166534' }}>🎤 User Voice</div>
                <div style={{ fontSize: 20, fontWeight: 700, color: '#166534' }}>{counts.userVoiceCount || 0}</div>
              </div>
              <div style={{ background: '#f1f5f9', padding: 10, borderRadius: 8 }}>
                <div style={{ fontSize: 11, color: '#334155' }}>⏱️ Total Time</div>
                <div style={{ fontSize: 20, fontWeight: 700, color: '#0f172a' }}>{counts.totalDurationSeconds || 0}s</div>
              </div>
            </div>
            <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 12.5 }}>
              <thead>
                <tr style={{ background: '#f8fafc', textAlign: 'left', borderBottom: '1px solid #e2e8f0' }}>
                  <th style={{ padding: 8 }}>User</th>
                  <th style={{ padding: 8 }}>Source</th>
                  <th style={{ padding: 8 }}>Question / Prompt</th>
                  <th style={{ padding: 8 }}>Time</th>
                  <th style={{ padding: 8 }}>When</th>
                </tr>
              </thead>
              <tbody>
                {recent.length === 0 ? (
                  <tr><td colSpan={5} style={{ padding: 16, textAlign: 'center', color: '#64748b' }}>No usage logs yet for this item.</td></tr>
                ) : (
                  recent.map((r) => (
                    <tr key={r.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                      <td style={{ padding: 8, fontWeight: 600 }}>{r.userId}</td>
                      <td style={{ padding: 8 }}>{r.triggerSource}</td>
                      <td style={{ padding: 8 }}>{r.questionOrPrompt || '—'}</td>
                      <td style={{ padding: 8 }}>{r.durationSeconds}s</td>
                      <td style={{ padding: 8, color: '#64748b' }}>{new Date(r.createdAt).toLocaleString()}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
            <div style={{ marginTop: 14, textAlign: 'right' }}>
              <a href="#/puruva_kids/study_usage_reports" onClick={onClose} style={{ color: '#4f46e5', fontWeight: 600, textDecoration: 'none', fontSize: 13 }}>
                View Full Report (50 / Page) →
              </a>
            </div>
          </>
        )}
      </div>
    </div>
  );
}

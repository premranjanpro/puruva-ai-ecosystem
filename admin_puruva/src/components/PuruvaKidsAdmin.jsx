import React, { useState } from 'react';
import { Sparkles, Shield, BookOpen, Globe, Star, Search } from 'lucide-react';

export default function PuruvaKidsAdmin() {
  const [userIdInput, setUserIdInput] = useState('');
  const [progress, setProgress] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  const fetchChildProgress = async (e) => {
    e.preventDefault();
    const uid = userIdInput.trim();
    if (!uid) return;
    setLoading(true);
    setError('');
    setProgress(null);
    try {
      const res = await fetch(`/api/kids/progress/${encodeURIComponent(uid)}`);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const data = await res.json();
      setProgress(data.progress || data);
    } catch (err) {
      setError(`Could not load progress: ${err.message}`);
    } finally {
      setLoading(false);
    }
  };

  const worlds = [
    { id: 'zoo_explorer_01', name: 'Puruva Zoo (3D)', scene: 'ZooAdventure.tscn', status: 'Active (Vertical Slice)' },
    { id: 'puruva_school', name: 'Puruva School (3D)', scene: 'SchoolAdventure.tscn', status: 'Active (ABC / Hindi / Math)' },
    { id: 'jungle_mystery_01', name: 'Jungle Mystery (3D)', scene: 'JungleMystery.tscn', status: 'Bundled' },
    { id: 'solar_system_01', name: 'Space Explorer (3D)', scene: 'SpaceAdventure.tscn', status: 'Bundled' },
  ];

  return (
    <div style={{ padding: '24px', maxWidth: '1200px', margin: '0 auto', color: '#e2e8f0' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px', flexWrap: 'wrap', gap: '12px' }}>
        <div>
          <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '10px', fontSize: '22px' }}>
            <Sparkles size={22} color="#f59e0b" />
            Puruva Kids Admin Workspace
          </h2>
          <p style={{ margin: '6px 0 0', color: '#94a3b8', fontSize: '13px' }}>
            Isolated Kids Operations • Unified Persona: <code>persona_role_kids_learning</code> • Strict <code>app_type = puruva_kids</code>
          </p>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', background: 'rgba(16, 185, 129, 0.12)', border: '1px solid rgba(16, 185, 129, 0.35)', padding: '8px 14px', borderRadius: '10px', fontSize: '12px', color: '#34d399' }}>
          <Shield size={15} />
          Adult Personas, Wallet & Host Calling Blocked
        </div>
      </div>

      {/* Summary Cards */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '16px', marginBottom: '24px' }}>
        <div className="card" style={{ padding: '18px', background: '#111827', borderRadius: '12px', border: '1px solid #1f2937' }}>
          <div style={{ color: '#94a3b8', fontSize: '12px', marginBottom: '6px' }}>Unified Kids AI Character</div>
          <div style={{ fontSize: '18px', fontWeight: 700, color: '#fbbf24' }}>Puruva (Single Brain)</div>
          <div style={{ fontSize: '12px', color: '#cbd5e1', marginTop: '4px' }}>Talk • Teacher • Game • 3D Explorer</div>
        </div>

        <div className="card" style={{ padding: '18px', background: '#111827', borderRadius: '12px', border: '1px solid #1f2937' }}>
          <div style={{ color: '#94a3b8', fontSize: '12px', marginBottom: '6px' }}>Curriculum Age Bands</div>
          <div style={{ fontSize: '18px', fontWeight: 700, color: '#38bdf8' }}>3–5 • 6–8 • 9–12</div>
          <div style={{ fontSize: '12px', color: '#cbd5e1', marginTop: '4px' }}>English Phonics, Hindi Varnamala, Math, GK</div>
        </div>

        <div className="card" style={{ padding: '18px', background: '#111827', borderRadius: '12px', border: '1px solid #1f2937' }}>
          <div style={{ color: '#94a3b8', fontSize: '12px', marginBottom: '6px' }}>Godot 4.3 Engine</div>
          <div style={{ fontSize: '18px', fontWeight: 700, color: '#a78bfa' }}>LiveKit DataChannel</div>
          <div style={{ fontSize: '12px', color: '#cbd5e1', marginTop: '4px' }}>Real-time 3D ↔ Python AI Sync</div>
        </div>
      </div>

      {/* Godot 3D Worlds */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px', marginBottom: '24px' }}>
        <h3 style={{ margin: '0 0 14px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
          <Globe size={18} color="#38bdf8" />
          Godot 4.3 3D Worlds Registry
        </h3>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '12px' }}>
          {worlds.map((w) => (
            <div key={w.id} style={{ padding: '14px', borderRadius: '10px', background: '#0f172a', border: '1px solid #1e293b' }}>
              <div style={{ fontWeight: 600, fontSize: '14px', color: '#f8fafc' }}>{w.name}</div>
              <div style={{ fontSize: '12px', color: '#94a3b8', marginTop: '4px' }}>{w.scene}</div>
              <div style={{ fontSize: '11px', color: '#34d399', marginTop: '8px', fontWeight: 600 }}>{w.status}</div>
            </div>
          ))}
        </div>
      </div>

      {/* Child Learning Progress Lookup */}
      <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px' }}>
        <h3 style={{ margin: '0 0 12px', display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
          <BookOpen size={18} color="#f59e0b" />
          Child Learning Progress Lookup (PostgreSQL)
        </h3>
        <form onSubmit={fetchChildProgress} style={{ display: 'flex', gap: '10px', marginBottom: '14px' }}>
          <input
            type="text"
            value={userIdInput}
            onChange={(e) => setUserIdInput(e.target.value)}
            placeholder="Enter Child User UUID..."
            style={{ flex: 1, padding: '10px 12px', borderRadius: '8px', border: '1px solid #334155', background: '#0f172a', color: '#fff', fontSize: '13px' }}
          />
          <button type="submit" disabled={loading} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '6px', padding: '10px 16px', borderRadius: '8px' }}>
            <Search size={14} />
            {loading ? 'Loading...' : 'Fetch Progress'}
          </button>
        </form>
        {error && <div style={{ color: '#f87171', fontSize: '13px' }}>{error}</div>}
        {progress && (
          <div style={{ padding: '14px', borderRadius: '10px', background: '#0f172a', border: '1px solid #1e293b', display: 'flex', gap: '24px', flexWrap: 'wrap' }}>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Stars:</span> <strong style={{ color: '#fbbf24' }}><Star size={13} style={{ verticalAlign: 'middle' }} /> {progress.total_stars ?? 0}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Level:</span> <strong>{progress.current_level ?? 1}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Age Group:</span> <strong>{progress.age_group ?? '5-8'}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Favorite World:</span> <strong>{progress.favorite_world ?? 'zoo'}</strong></div>
            <div><span style={{ color: '#94a3b8', fontSize: '12px' }}>Next Recommendation:</span> <strong>{progress.next_recommendation || 'zoo_lion_safari'}</strong></div>
          </div>
        )}
      </div>
    </div>
  );
}

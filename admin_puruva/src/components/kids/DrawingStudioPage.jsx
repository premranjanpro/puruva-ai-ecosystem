import React, { useEffect, useState } from 'react';
import { Palette, Edit3, Trash2, Plus, Save, Image as ImageIcon } from 'lucide-react';
import { API_BASE_URL, apiJson } from '../../api/client';
import KidsModal from '../KidsModal';
import MobileStudyPreviewModal from './MobileStudyPreviewModal';
import { CommonClassificationFields, StudyPageShell, useKidsTaxonomy } from './StudyTaxonomyFields';

const MODES = [
  { value: 'auto_rotate', label: '🔄 Auto Rotate (Fill / Brush / Mixed / Blank)' },
  { value: 'tap_fill', label: '🪣 Magic Bucket Fill (Tap Regions)' },
  { value: 'brush_trace', label: '🖌️ Guided Finger Brush' },
  { value: 'step_by_step_mixed', label: '✨ Mixed AI Mission (Fill + Brush)' },
  { value: 'blank_free_draw', label: '📝 Blank Free Canvas' },
];

const BLANK_REGION = {
  region_id: 'part_1',
  label_en: 'Roof',
  label_hi: 'छत',
  shape_type: 'rect',
  geometry_json: '{"x":80,"y":80,"w":140,"h":120}',
  target_color: '#EF4444',
  color_name: 'Red / लाल',
  ai_prompt: 'Chalo is hisse mein Red color bharo!',
  step_order: 1,
  reward_stars: 1,
};

function LiveRegionSvgPreview({ regions = [], selectedRegionId, onSelectRegion }) {
  const renderShape = (r) => {
    let g = {};
    try {
      g = typeof r.geometry_json === 'string' ? JSON.parse(r.geometry_json || '{}') : (r.geometry_json || {});
    } catch { g = {}; }
    const isSel = selectedRegionId === r.region_id;
    const common = {
      key: r.region_id,
      fill: `${r.target_color || '#e2e8f0'}44`,
      stroke: isSel ? '#2563eb' : '#0f172a',
      strokeWidth: isSel ? 5 : 3,
      style: { cursor: 'pointer' },
      onClick: () => onSelectRegion && onSelectRegion(r.region_id),
    };
    if (r.shape_type === 'rect') {
      return <rect {...common} x={g.x ?? 60} y={g.y ?? 60} width={g.w ?? 100} height={g.h ?? 80} rx={8} />;
    }
    if (r.shape_type === 'circle') {
      return <circle {...common} cx={g.cx ?? 150} cy={g.cy ?? 150} r={g.r ?? 50} />;
    }
    if (r.shape_type === 'ellipse') {
      return <ellipse {...common} cx={g.cx ?? 150} cy={g.cy ?? 150} rx={g.rx ?? 50} ry={g.ry ?? 30} />;
    }
    if (r.shape_type === 'polygon' && Array.isArray(g.points)) {
      return <polygon {...common} points={g.points.map((p) => `${p[0]},${p[1]}`).join(' ')} />;
    }
    return null;
  };

  return (
    <svg viewBox="0 0 300 300" style={{ width: '100%', maxWidth: 210, height: 'auto', background: '#fff', borderRadius: 12, border: '1px solid #cbd5e1' }}>
      <rect x="0" y="0" width="300" height="300" rx="18" fill="#ffffff" />
      {(regions || []).map(renderShape)}
    </svg>
  );
}

export default function DrawingStudioPage({ onVersionChange }) {
  const taxonomy = useKidsTaxonomy();
  const [viewMode, setViewMode] = useState('sketches'); // 'sketches' | 'gallery'
  const [drawings, setDrawings] = useState([]);
  const [submissions, setSubmissions] = useState([]);
  const [filters, setFilters] = useState({});
  const [groupBy, setGroupBy] = useState(true);
  const [loading, setLoading] = useState(false);
  const [editing, setEditing] = useState(null);
  const [selRegionId, setSelRegionId] = useState('');
  const [previewItem, setPreviewItem] = useState(null);

  const loadData = async () => {
    setLoading(true);
    try {
      const qs = new URLSearchParams();
      if (filters.q) qs.set('q', filters.q);
      const data = await apiJson(`/api/admin/kids/drawings?${qs.toString()}`);
      setDrawings(data.drawings || []);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  const loadSubmissions = async () => {
    try {
      const data = await apiJson('/api/admin/kids/drawings/submissions');
      setSubmissions(data.submissions || []);
    } catch {}
  };

  useEffect(() => { loadData(); }, [filters.q]);
  useEffect(() => { if (viewMode === 'gallery') loadSubmissions(); }, [viewMode]);

  const filtered = drawings.filter((d) => {
    if (filters.subject_id && d.subject_id !== filters.subject_id) return false;
    if (filters.category_id && d.category_id !== filters.category_id) return false;
    if (filters.age_group_id && d.age_group_id !== filters.age_group_id) return false;
    if (filters.difficulty && d.difficulty !== filters.difficulty) return false;
    if (filters.language_code && d.language_code !== filters.language_code) return false;
    return true;
  });

  const grouped = filtered.reduce((acc, item) => {
    const key = groupBy ? (item.group_name || item.group_key || 'Other Sketches') : 'All Drawing Sketches (100+)';
    (acc[key] = acc[key] || []).push(item);
    return acc;
  }, {});

  const openNew = () => {
    setEditing({
      id: '',
      title_en: '',
      subject_id: 'subj_art',
      category_id: 'cat_houses',
      age_group_id: 'age_3_5',
      age_min: 3,
      age_max: 10,
      difficulty: 'easy',
      course_id: 'course_junior_artist_100',
      language_code: 'hinglish',
      group_key: 'draw_houses',
      group_name: 'House, Castle & Everyday 🏠 (20)',
      emoji: '🎨',
      reward_stars: 4,
      sort_order: 10,
      default_mode: 'auto_rotate',
      trigger_keywords: '',
      tag_ids: ['tag_drawing'],
      regions: [{ ...BLANK_REGION }],
      is_active: true,
    });
    setSelRegionId('part_1');
  };

  const openEdit = (item) => {
    const regs = Array.isArray(item.regions) ? item.regions.map((r) => ({
      ...r,
      geometry_json: typeof r.geometry_json === 'string' ? r.geometry_json : JSON.stringify(r.geometry_json || {}),
    })) : [];
    setEditing({ ...item, regions: regs });
    setSelRegionId(regs[0]?.region_id || '');
  };

  const saveDrawing = async (e) => {
    e.preventDefault();
    try {
      const payload = { ...editing };
      const res = editing.id
        ? await apiJson(`/api/admin/kids/drawings/${encodeURIComponent(editing.id)}`, { method: 'PUT', body: JSON.stringify(payload) })
        : await apiJson('/api/admin/kids/drawings', { method: 'POST', body: JSON.stringify(payload) });
      if (res.version && onVersionChange) onVersionChange(res.version);
      setEditing(null);
      fetch('/api/kids/rag/reindex-all', { method: 'POST', headers: { 'Content-Type': 'application/json', ...(localStorage.getItem('admin_token') || localStorage.getItem('token') ? { Authorization: `Bearer ${localStorage.getItem('admin_token') || localStorage.getItem('token')}` } : {}) }, body: '{}' }).catch(() => {});
      await loadData();
    } catch (err) {
      alert(`Save failed: ${err.message}`);
    }
  };

  const deleteDrawing = async (id) => {
    if (!window.confirm(`Delete sketch "${id}"?`)) return;
    const res = await apiJson(`/api/admin/kids/drawings/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (res.version && onVersionChange) onVersionChange(res.version);
    await loadData();
  };

  const updateRegion = (idx, patch) => {
    setEditing((prev) => {
      const next = [...(prev.regions || [])];
      next[idx] = { ...next[idx], ...patch };
      return { ...prev, regions: next };
    });
  };

  return (
    <div>
      <div style={{ display: 'flex', gap: 8, marginBottom: 12 }}>
        <button type="button" onClick={() => setViewMode('sketches')} style={{ padding: '7px 14px', borderRadius: 8, border: 'none', cursor: 'pointer', fontWeight: 700, fontSize: 13, background: viewMode === 'sketches' ? '#ec4899' : '#fff', color: viewMode === 'sketches' ? '#fff' : '#475569' }}>
          <Palette size={14} style={{ verticalAlign: 'middle', marginRight: 5 }} /> Sketch Library ({filtered.length})
        </button>
        <button type="button" onClick={() => setViewMode('gallery')} style={{ padding: '7px 14px', borderRadius: 8, border: 'none', cursor: 'pointer', fontWeight: 700, fontSize: 13, background: viewMode === 'gallery' ? '#7c3aed' : '#fff', color: viewMode === 'gallery' ? '#fff' : '#475569' }}>
          <ImageIcon size={14} style={{ verticalAlign: 'middle', marginRight: 5 }} /> Kids Art Gallery ({submissions.length})
        </button>
      </div>

      {viewMode === 'gallery' ? (
        <div style={{ background: '#fff', borderRadius: 12, padding: 18, border: '1px solid #e2e8f0' }}>
          <h3 style={{ marginTop: 0 }}>🖼️ Kids Drawing Submissions &amp; Stars (`kids_drawing_submission`)</h3>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(240px, 1fr))', gap: 12 }}>
            {submissions.length === 0 ? (
              <div style={{ color: '#64748b', fontSize: 13 }}>Abhi koi child artwork submit nahi hua hai.</div>
            ) : submissions.map((s) => (
              <div key={s.id} style={{ border: '1px solid #e2e8f0', borderRadius: 10, padding: 10, background: '#f8fafc' }}>
                {s.snapshot_url && <img src={`${API_BASE_URL}${s.snapshot_url}`} alt={s.sketch_title || 'Art'} style={{ width: '100%', height: 150, objectFit: 'contain', background: '#fff', borderRadius: 8, marginBottom: 8 }} />}
                <div style={{ fontWeight: 700, fontSize: 13 }}>{s.sketch_emoji || '🎨'} {s.sketch_title || 'Blank Canvas'}</div>
                <div style={{ fontSize: 12, color: '#64748b' }}>Mode: {s.mode} • ⭐ {s.stars_earned} Stars</div>
                <div style={{ fontSize: 11.5, color: '#047857', marginTop: 4 }}>{s.ai_feedback}</div>
              </div>
            ))}
          </div>
        </div>
      ) : (
        <StudyPageShell
          title="🎨 Drawing & Coloring Studio (`kids_drawing_sketch` + `kids_drawing_region`)"
          subtitle="Admin previews har sketch ke SVG parts (Door, Roof, Wheels, Stripes) aur step-by-step AI voice prompts."
          taxonomy={taxonomy}
          filters={filters}
          setFilters={setFilters}
          groupBy={groupBy}
          setGroupBy={setGroupBy}
          onAddNew={openNew}
          onRefresh={loadData}
          loading={loading}
        >
          {Object.entries(grouped).map(([gName, list]) => (
            <div key={gName} style={{ marginBottom: 18 }}>
              <div style={{ fontWeight: 800, fontSize: 14, color: '#1e293b', padding: '7px 12px', background: '#f1f5f9', borderRadius: 8, marginBottom: 8 }}>
                {gName} ({list.length})
              </div>
              <div style={{ overflowX: 'auto', border: '1px solid #e2e8f0', borderRadius: 10, background: '#fff' }}>
                <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
                  <thead>
                    <tr style={{ background: '#f8fafc', borderBottom: '2px solid #e2e8f0', textAlign: 'left', color: '#475569', fontSize: 12 }}>
                      <th style={{ padding: '10px 12px', width: 105 }}>Sketch Preview</th>
                      <th style={{ padding: '10px 12px' }}>Title (EN / HI)</th>
                      <th style={{ padding: '10px 12px' }}>Mode &amp; Colorable Parts</th>
                      <th style={{ padding: '10px 12px' }}>Difficulty / Keywords</th>
                      <th style={{ padding: '10px 12px', width: 150, textAlign: 'right' }}>Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    {list.map((sk) => (
                      <tr key={sk.id} style={{ borderBottom: '1px solid #f1f5f9', verticalAlign: 'middle' }}>
                        <td style={{ padding: '8px 12px' }}>
                          <div style={{ width: 92, height: 92, background: '#f8fafc', borderRadius: 10, border: '1px solid #e2e8f0', display: 'flex', alignItems: 'center', justifyContent: 'center', overflow: 'hidden' }}>
                            <LiveRegionSvgPreview regions={sk.regions || []} />
                          </div>
                        </td>
                        <td style={{ padding: '8px 12px' }}>
                          <div style={{ fontWeight: 700, fontSize: 14, color: '#0f172a' }}>{sk.emoji} {sk.title_en}</div>
                          <div style={{ fontSize: 11, color: '#94a3b8' }}>ID: {sk.id}</div>
                        </td>
                        <td style={{ padding: '8px 12px' }}>
                          <div style={{ fontSize: 12, color: '#7c3aed', fontWeight: 700, marginBottom: 4 }}>
                            {sk.default_mode} • {(sk.regions || []).length} parts
                          </div>
                          <div style={{ display: 'flex', gap: 4, flexWrap: 'wrap' }}>
                            {(sk.regions || []).slice(0, 6).map((r) => (
                              <span key={r.region_id} style={{ display: 'inline-flex', alignItems: 'center', gap: 3, fontSize: 11, padding: '2px 7px', borderRadius: 999, background: '#f1f5f9', border: '1px solid #cbd5e1' }}>
                                <span style={{ width: 8, height: 8, borderRadius: '50%', background: r.target_color || '#ef4444' }} />
                                {r.label_en}
                              </span>
                            ))}
                          </div>
                        </td>
                        <td style={{ padding: '8px 12px' }}>
                          <span style={{ fontSize: 11, padding: '2px 8px', borderRadius: 999, background: '#f1f5f9', color: '#334155', fontWeight: 700 }}>{sk.difficulty}</span>
                          {sk.trigger_keywords && <div style={{ fontSize: 11.5, color: '#0284c7', marginTop: 4 }}>🔑 {sk.trigger_keywords}</div>}
                        </td>
                        <td style={{ padding: '8px 12px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                          <button type="button" onClick={() => setPreviewItem(sk)} style={{ padding: '6px 10px', borderRadius: 7, border: 'none', background: '#ede9fe', color: '#5b21b6', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>
                            📱 View
                          </button>
                          <button type="button" onClick={() => openEdit(sk)} style={{ padding: '6px 11px', borderRadius: 7, border: 'none', background: '#e0f2fe', color: '#0369a1', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>
                            <Edit3 size={12} style={{ verticalAlign: 'middle' }} /> Edit
                          </button>
                          <button type="button" onClick={() => deleteDrawing(sk.id)} style={{ padding: '6px 9px', borderRadius: 7, border: 'none', background: '#fee2e2', color: '#b91c1c', cursor: 'pointer' }}>
                            <Trash2 size={12} style={{ verticalAlign: 'middle' }} />
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          ))}
        </StudyPageShell>
      )}

      {previewItem && (
        <MobileStudyPreviewModal item={previewItem} itemType="drawings" onClose={() => setPreviewItem(null)} />
      )}

      {editing && (
        <KidsModal open={true} title={editing.id ? `✏️ Edit Sketch: ${editing.title_en}` : '+ Add New Vector Sketch'} onClose={() => setEditing(null)} maxWidth="920px">
          <form onSubmit={saveDrawing}>
            <CommonClassificationFields form={editing} setForm={setEditing} taxonomy={taxonomy} />
            <div style={{ marginBottom: 10 }}>
              <label style={{ display: 'block', fontSize: 11.5, fontWeight: 700, color: '#475569', marginBottom: 4 }}>🤖 AI Micro-Persona Hint</label>
              <input
                placeholder="e.g. Friendly Artist — praise every color choice & guide next part"
                value={editing.ai_persona_hint || ''}
                onChange={(e) => setEditing({ ...editing, ai_persona_hint: e.target.value })}
                style={{ width: '100%', padding: '8px 10px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13 }}
              />
            </div>

            <div style={{ display: 'grid', gridTemplateColumns: '240px 1fr', gap: 16 }}>
              <div>
                <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 6 }}>Live Sketch Preview (Click Part):</div>
                <LiveRegionSvgPreview regions={editing.regions || []} selectedRegionId={selRegionId} onSelectRegion={setSelRegionId} />
                <div style={{ marginTop: 10 }}>
                  <label style={{ fontSize: 11, fontWeight: 700 }}>Interaction Mode</label>
                  <select value={editing.default_mode || 'auto_rotate'} onChange={(e) => setEditing({ ...editing, default_mode: e.target.value })} style={{ width: '100%', padding: 7, borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12.5 }}>
                    {MODES.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
                  </select>
                </div>
              </div>

              <div>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                  <strong style={{ fontSize: 13 }}>🎨 Interactive Colorable Regions (`kids_drawing_region`)</strong>
                  <button type="button" onClick={() => {
                    const idx = (editing.regions || []).length + 1;
                    const nid = `part_${idx}`;
                    setEditing({ ...editing, regions: [...(editing.regions || []), { ...BLANK_REGION, region_id: nid, label_en: `Part ${idx}`, step_order: idx }] });
                    setSelRegionId(nid);
                  }} style={{ padding: '4px 10px', borderRadius: 7, border: 'none', background: '#10b981', color: '#fff', fontSize: 12, fontWeight: 700, cursor: 'pointer' }}>
                    <Plus size={12} /> Add Part
                  </button>
                </div>

                <div style={{ maxHeight: 280, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 8 }}>
                  {(editing.regions || []).map((r, idx) => (
                    <div key={`${r.region_id}_${idx}`} style={{ padding: 10, borderRadius: 8, border: selRegionId === r.region_id ? '2px solid #2563eb' : '1px solid #e2e8f0', background: '#f8fafc' }}>
                      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', marginBottom: 6 }}>
                        <input placeholder="region_id" value={r.region_id || ''} onChange={(e) => updateRegion(idx, { region_id: e.target.value })} style={{ width: 90, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                        <input placeholder="Label (Door/Roof)" value={r.label_en || ''} onChange={(e) => updateRegion(idx, { label_en: e.target.value })} style={{ width: 110, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                        <input placeholder="Hindi Label" value={r.label_hi || ''} onChange={(e) => updateRegion(idx, { label_hi: e.target.value })} style={{ width: 95, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                        <select value={r.shape_type || 'rect'} onChange={(e) => updateRegion(idx, { shape_type: e.target.value })} style={{ padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }}>
                          <option value="rect">rect</option>
                          <option value="circle">circle</option>
                          <option value="ellipse">ellipse</option>
                          <option value="polygon">polygon</option>
                        </select>
                        <input type="color" value={r.target_color || '#EF4444'} onChange={(e) => updateRegion(idx, { target_color: e.target.value })} style={{ width: 38, padding: 1, borderRadius: 6 }} />
                        <input type="number" value={r.step_order ?? idx + 1} onChange={(e) => updateRegion(idx, { step_order: Number(e.target.value) })} style={{ width: 48, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                        <button type="button" onClick={() => setEditing({ ...editing, regions: editing.regions.filter((_, i) => i !== idx) })} style={{ marginLeft: 'auto', border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '3px 7px', cursor: 'pointer' }}><Trash2 size={12} /></button>
                      </div>
                      <input placeholder="AI Voice Prompt (e.g. Door mein Red color fill karo!)" value={r.ai_prompt || ''} onChange={(e) => updateRegion(idx, { ai_prompt: e.target.value })} style={{ width: '100%', padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12, marginBottom: 4, boxSizing: 'border-box' }} />
                      <input placeholder='Geometry JSON e.g. {"x":128,"y":180,"w":44,"h":80}' value={r.geometry_json || '{}'} onChange={(e) => updateRegion(idx, { geometry_json: e.target.value })} style={{ width: '100%', padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 11, fontFamily: 'monospace', boxSizing: 'border-box' }} />
                    </div>
                  ))}
                </div>
              </div>
            </div>

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 16 }}>
              <button type="button" onClick={() => setEditing(null)} style={{ padding: '8px 16px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>Cancel</button>
              <button type="submit" style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '8px 18px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, cursor: 'pointer' }}><Save size={14} /> Save Sketch &amp; Regions</button>
            </div>
          </form>
        </KidsModal>
      )}
    </div>
  );
}

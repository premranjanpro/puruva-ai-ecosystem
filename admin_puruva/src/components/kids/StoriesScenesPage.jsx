import React, { useEffect, useState } from 'react';
import { BookOpen, Edit3, Trash2, Plus, Save } from 'lucide-react';
import { apiJson } from '../../api/client';
import KidsModal from '../KidsModal';
import MobileStudyPreviewModal from './MobileStudyPreviewModal';
import StudyItemUsageModal from './StudyItemUsageModal';
import { CommonClassificationFields, StudyPageShell, useKidsTaxonomy } from './StudyTaxonomyFields';

export default function StoriesScenesPage({ onVersionChange }) {
  const taxonomy = useKidsTaxonomy();
  const [stories, setStories] = useState([]);
  const [filters, setFilters] = useState({});
  const [groupBy, setGroupBy] = useState(true);
  const [loading, setLoading] = useState(false);
  const [editing, setEditing] = useState(null);
  const [previewItem, setPreviewItem] = useState(null);
  const [usageItem, setUsageItem] = useState(null);

  const loadStories = async () => {
    setLoading(true);
    try {
      const qs = new URLSearchParams();
      if (filters.q) qs.set('q', filters.q);
      if (filters.subject_id) qs.set('subject_id', filters.subject_id);
      if (filters.age_group_id) qs.set('age_group_id', filters.age_group_id);
      const data = await apiJson(`/api/admin/kids/study/stories?${qs.toString()}`);
      setStories(data.items || []);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => { loadStories(); }, [filters.q, filters.subject_id, filters.age_group_id]);

  const openNew = () => {
    setEditing({
      id: '',
      title_en: '',
      title_hi: '',
      subject_id: 'subj_moral',
      category_id: 'cat_stories',
      age_group_id: 'age_3_5',
      difficulty: 'easy',
      language_code: 'bilingual',
      group_key: 'stories_group',
      group_name: 'Illustrated Moral Stories 📖',
      emoji: '📖',
      reward_stars: 4,
      moral_text: '',
      narrator_hint: 'Expressive Moral Storyteller',
      cover_image_url: '',
      summary_text: '',
      trigger_keywords: '',
      tag_ids: ['tag_moral'],
      scenes: [{ scene_order: 1, scene_title: 'Scene 1', narration_hi: '', narration_en: '', scene_image_url: '', sound_cue: '' }],
      is_active: true,
    });
  };

  const saveStory = async (e) => {
    e.preventDefault();
    try {
      const res = editing.id
        ? await apiJson(`/api/admin/kids/study/stories/${encodeURIComponent(editing.id)}`, { method: 'PUT', body: JSON.stringify(editing) })
        : await apiJson('/api/admin/kids/study/stories', { method: 'POST', body: JSON.stringify(editing) });
      if (res.version && onVersionChange) onVersionChange(res.version);
      setEditing(null);
      fetch('/api/kids/rag/reindex-all', { method: 'POST', headers: { 'Content-Type': 'application/json', ...(localStorage.getItem('admin_token') || localStorage.getItem('token') ? { Authorization: `Bearer ${localStorage.getItem('admin_token') || localStorage.getItem('token')}` } : {}) }, body: '{}' }).catch(() => {});
      await loadStories();
    } catch (err) {
      alert(`Save error: ${err.message}`);
    }
  };

  const deleteStory = async (id) => {
    if (!window.confirm(`Delete story "${id}" and all its scenes?`)) return;
    const res = await apiJson(`/api/admin/kids/study/stories/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (res.version && onVersionChange) onVersionChange(res.version);
    await loadStories();
  };

  const updateScene = (idx, patch) => {
    setEditing((p) => {
      const sc = [...(p.scenes || [])];
      sc[idx] = { ...sc[idx], ...patch };
      return { ...p, scenes: sc };
    });
  };

  return (
    <div>
      <StudyPageShell
        title="📖 Moral Stories &amp; Multi-Scene Builder (`kids_story_detail` + `kids_story_scene`)"
        subtitle="Har story ke multiple scenes alag table mein save hote hain (image + Hindi/English narration + moral)."
        taxonomy={taxonomy}
        filters={filters}
        setFilters={setFilters}
        groupBy={groupBy}
        setGroupBy={setGroupBy}
        onAddNew={openNew}
        onRefresh={loadStories}
        loading={loading}
      >
        <div style={{ overflowX: 'auto', border: '1px solid #e2e8f0', borderRadius: 10, background: '#fff' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '2px solid #e2e8f0', textAlign: 'left', color: '#475569', fontSize: 12 }}>
                <th style={{ padding: '10px 12px', width: 120 }}>Cover Image</th>
                <th style={{ padding: '10px 12px' }}>Story Title (EN / HI)</th>
                <th style={{ padding: '10px 12px' }}>Moral of Story</th>
                <th style={{ padding: '10px 12px' }}>Scenes Preview</th>
                <th style={{ padding: '10px 12px', width: 155, textAlign: 'right' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {stories.map((st) => (
                <tr key={st.id} style={{ borderBottom: '1px solid #f1f5f9', verticalAlign: 'middle' }}>
                  <td style={{ padding: '8px 12px' }}>
                    {st.cover_image_url ? (
                      <img
                        src={st.cover_image_url || '/kids_assets/3d/story_crow.svg'}
                        alt={st.title_en}
                        onError={(e) => {
                          if (!e.currentTarget.src.endsWith('/kids_assets/3d/story_crow.svg')) {
                            e.currentTarget.src = '/kids_assets/3d/story_crow.svg';
                          }
                        }}
                        style={{ width: 108, height: 80, objectFit: 'cover', borderRadius: 10, border: '1px solid #e2e8f0', background: '#f8fafc' }}
                      />
                    ) : (
                      <div style={{ width: 108, height: 80, borderRadius: 10, background: '#f1f5f9', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 28 }}>{st.emoji || '📖'}</div>
                    )}
                  </td>
                  <td style={{ padding: '8px 12px' }}>
                    <div style={{ fontWeight: 700, fontSize: 14, color: '#0f172a' }}>{st.emoji} {st.title_en}</div>
                    {st.title_hi && <div style={{ fontSize: 12.5, color: '#64748b' }}>{st.title_hi}</div>}
                    <div style={{ fontSize: 11, color: '#94a3b8' }}>ID: {st.id}</div>
                  </td>
                  <td style={{ padding: '8px 12px', maxWidth: 280 }}>
                    <div style={{ fontSize: 12.5, color: '#047857', fontWeight: 600 }}>{st.moral_text || '—'}</div>
                  </td>
                  <td style={{ padding: '8px 12px' }}>
                    <div style={{ fontSize: 12, color: '#7c3aed', fontWeight: 700, marginBottom: 4 }}>
                      <BookOpen size={12} style={{ verticalAlign: 'middle' }} /> {(st.scenes || []).length} Scenes
                    </div>
                    <div style={{ display: 'flex', gap: 5, flexWrap: 'wrap' }}>
                      {(st.scenes || []).slice(0, 4).map((sc, idx) => (
                        <span key={sc.id || idx} style={{ display: 'inline-flex', alignItems: 'center', gap: 4, padding: '2px 6px', borderRadius: 6, background: '#f8fafc', border: '1px solid #e2e8f0', fontSize: 11 }}>
                          {sc.scene_image_url && (
                            <img
                              src={sc.scene_image_url}
                              alt=""
                              onError={(e) => {
                                if (!e.currentTarget.src.endsWith('/kids_assets/3d/story_crow.svg')) {
                                  e.currentTarget.src = '/kids_assets/3d/story_crow.svg';
                                }
                              }}
                              style={{ width: 22, height: 22, objectFit: 'cover', borderRadius: 4 }}
                            />
                          )}
                          S{sc.scene_order ?? idx + 1}
                        </span>
                      ))}
                    </div>
                  </td>
                  <td style={{ padding: '8px 12px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                    <button type="button" onClick={() => setPreviewItem(st)} style={{ padding: '6px 10px', borderRadius: 7, border: 'none', background: '#ede9fe', color: '#5b21b6', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>
                      📱 View
                    </button>
                    <button type="button" onClick={() => setUsageItem({ id: st.id, title: st.title_en || st.title_hi || st.id })} style={{ padding: '6px 10px', borderRadius: 7, border: 'none', background: '#eef2ff', color: '#4338ca', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>
                      📊 Logs
                    </button>
                    <button type="button" onClick={() => setEditing({ ...st, scenes: st.scenes || [] })} style={{ padding: '6px 11px', borderRadius: 7, border: 'none', background: '#e0f2fe', color: '#0369a1', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>
                      <Edit3 size={12} style={{ verticalAlign: 'middle' }} /> Edit
                    </button>
                    <button type="button" onClick={() => deleteStory(st.id)} style={{ padding: '6px 9px', borderRadius: 7, border: 'none', background: '#fee2e2', color: '#b91c1c', cursor: 'pointer' }}>
                      <Trash2 size={12} style={{ verticalAlign: 'middle' }} />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </StudyPageShell>

      <StudyItemUsageModal item={usageItem} onClose={() => setUsageItem(null)} />

      {previewItem && (
        <MobileStudyPreviewModal item={previewItem} itemType="story" onClose={() => setPreviewItem(null)} />
      )}
      {editing && (
        <KidsModal open={true} title={editing.id ? `✏️ Edit Story: ${editing.title_en}` : '+ Add Multi-Scene Story'} onClose={() => setEditing(null)} maxWidth="880px">
          <form onSubmit={saveStory}>
            <CommonClassificationFields form={editing} setForm={setEditing} taxonomy={taxonomy} />
            <div style={{ marginBottom: 10 }}>
              <label style={{ display: 'block', fontSize: 11.5, fontWeight: 700, color: '#475569', marginBottom: 4 }}>🤖 AI Micro-Persona Hint</label>
              <input
                placeholder="e.g. Warm Storyteller — narrate with expression & ask moral question"
                value={editing.ai_persona_hint || ''}
                onChange={(e) => setEditing({ ...editing, ai_persona_hint: e.target.value })}
                style={{ width: '100%', padding: '8px 10px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13 }}
              />
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8, marginBottom: 12 }}>
              <input placeholder="Moral / Seekh" value={editing.moral_text || ''} onChange={(e) => setEditing({ ...editing, moral_text: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13 }} />
              <input placeholder="Cover Image URL" value={editing.cover_image_url || ''} onChange={(e) => setEditing({ ...editing, cover_image_url: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13 }} />
            </div>

            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
              <strong style={{ fontSize: 13 }}>🎬 Story Scenes (`kids_story_scene`)</strong>
              <button type="button" onClick={() => setEditing({ ...editing, scenes: [...(editing.scenes || []), { scene_order: (editing.scenes || []).length + 1, scene_title: '', narration_hi: '', narration_en: '', scene_image_url: '', sound_cue: '' }] })} style={{ padding: '4px 10px', borderRadius: 7, border: 'none', background: '#10b981', color: '#fff', fontSize: 12, fontWeight: 700, cursor: 'pointer' }}><Plus size={12} /> Add Scene</button>
            </div>

            <div style={{ maxHeight: 280, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 8 }}>
              {(editing.scenes || []).map((sc, idx) => (
                <div key={idx} style={{ padding: 10, borderRadius: 8, border: '1px solid #cbd5e1', background: '#f8fafc' }}>
                  <div style={{ display: 'flex', gap: 6, marginBottom: 6 }}>
                    <input type="number" value={sc.scene_order ?? idx + 1} onChange={(e) => updateScene(idx, { scene_order: Number(e.target.value) })} style={{ width: 55, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                    <input placeholder="Scene Title" value={sc.scene_title || ''} onChange={(e) => updateScene(idx, { scene_title: e.target.value })} style={{ flex: 1, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                    <input placeholder="Scene Image URL" value={sc.scene_image_url || ''} onChange={(e) => updateScene(idx, { scene_image_url: e.target.value })} style={{ flex: 1, padding: 5, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12 }} />
                    <button type="button" onClick={() => setEditing({ ...editing, scenes: editing.scenes.filter((_, i) => i !== idx) })} style={{ border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '3px 7px', cursor: 'pointer' }}><Trash2 size={12} /></button>
                  </div>
                  <textarea rows={2} placeholder="Hindi / Hinglish Voice Narration" value={sc.narration_hi || ''} onChange={(e) => updateScene(idx, { narration_hi: e.target.value })} style={{ width: '100%', padding: 6, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12, marginBottom: 4, boxSizing: 'border-box' }} />
                  <textarea rows={1} placeholder="English Text (optional)" value={sc.narration_en || ''} onChange={(e) => updateScene(idx, { narration_en: e.target.value })} style={{ width: '100%', padding: 6, borderRadius: 6, border: '1px solid #cbd5e1', fontSize: 12, boxSizing: 'border-box' }} />
                </div>
              ))}
            </div>

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 14 }}>
              <button type="button" onClick={() => setEditing(null)} style={{ padding: '8px 16px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>Cancel</button>
              <button type="submit" style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '8px 18px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, cursor: 'pointer' }}><Save size={14} /> Save Story</button>
            </div>
          </form>
        </KidsModal>
      )}
    </div>
  );
}

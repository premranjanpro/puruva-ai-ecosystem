import React, { useEffect, useState } from 'react';
import { BookOpen, Tag, Plus, Save } from 'lucide-react';

export default function LearningCatalogView({ apiFetch }) {
  const [activeCatalogTab, setActiveCatalogTab] = useState('content');
  const [subjects, setSubjects] = useState([]);
  const [tags, setTags] = useState([]);
  const [ageGroups, setAgeGroups] = useState([]);
  const [taxonomyItems, setTaxonomyItems] = useState([]);
  const [newTaxName, setNewTaxName] = useState('');
  const [items, setItems] = useState([]);
  const [filterSubject, setFilterSubject] = useState('');
  const [filterTag, setFilterTag] = useState('');
  const [msg, setMsg] = useState('');
  const [previewItem, setPreviewItem] = useState(null);
  const [previewSceneIdx, setPreviewSceneIdx] = useState(0);
  const [showContentModal, setShowContentModal] = useState(false);

  const [newSubject, setNewSubject] = useState({ id: '', name: '', icon: '📘' });
  const [newTag, setNewTag] = useState({ id: '', slug: '', name: '' });
  const [form, setForm] = useState({
    id: '',
    title: '',
    subjectId: 'hindi',
    topic: '',
    activityType: 'flashcard',
    ageMin: 3,
    ageMax: 8,
    classLevel: '',
    difficulty: 'easy',
    status: 'published',
    persona: 'puruva',
    aiInstruction: '',
    aiCommands: '',
    imageUrl: '',
    speechText: '',
    bodyText: '',
    moralText: '',
    moralImageUrl: '',
    scenes: [{ image_url: '', narration: '', speech: '' }],
    payloadJson: '{}',
    tagIds: [],
  });

  const loadAll = async () => {
    try {
      const [s, t, c, ag, tx] = await Promise.all([
        apiFetch('/api/admin/learning/subjects'),
        apiFetch('/api/admin/learning/tags'),
        apiFetch(`/api/admin/learning/content?subject_id=${encodeURIComponent(filterSubject)}&tag_id=${encodeURIComponent(filterTag)}`),
        apiFetch('/api/admin/kids/age-groups').catch(() => []),
        apiFetch('/api/admin/learning/taxonomy').catch(() => []),
      ]);
      setSubjects(Array.isArray(s) ? s : []);
      setTags(Array.isArray(t) ? t : []);
      setItems(Array.isArray(c) ? c : []);
      setAgeGroups(Array.isArray(ag) ? ag : (ag?.age_groups || []));
      setTaxonomyItems(Array.isArray(tx) ? tx : []);
    } catch (e) {
      setMsg(`Load error: ${e.message}`);
    }
  };

  useEffect(() => {
    loadAll();
  }, [filterSubject, filterTag]);

  const toggleTag = (tid) => {
    setForm((prev) => ({
      ...prev,
      tagIds: prev.tagIds.includes(tid) ? prev.tagIds.filter((x) => x !== tid) : [...prev.tagIds, tid],
    }));
  };

  const saveSubject = async (e) => {
    e.preventDefault();
    await apiFetch('/api/admin/learning/subjects', { method: 'POST', body: JSON.stringify(newSubject) });
    setNewSubject({ id: '', name: '', icon: '📘' });
    await loadAll();
  };

  const saveTag = async (e) => {
    e.preventDefault();
    await apiFetch('/api/admin/learning/tags', { method: 'POST', body: JSON.stringify(newTag) });
    setNewTag({ id: '', slug: '', name: '' });
    await loadAll();
  };

  const saveContent = async (e) => {
    e.preventDefault();
    const builtPayload = {
      image_url: form.imageUrl,
      speech: form.speechText,
      text: form.bodyText,
      question: form.bodyText,
      persona: form.persona,
      ai_instruction: form.aiInstruction,
      ai_commands: (form.aiCommands || '').split(',').map((s) => s.trim()).filter(Boolean),
      ...(form.activityType === 'story'
        ? {
            scenes: form.scenes,
            moral: form.moralText,
            moral_image_url: form.moralImageUrl,
          }
        : {}),
    };
    await apiFetch('/api/admin/learning/content', {
      method: 'POST',
      body: JSON.stringify({
        ...form,
        payloadJson: JSON.stringify(builtPayload),
        ageMin: Number(form.ageMin),
        ageMax: Number(form.ageMax),
      }),
    });
    setMsg('Learning content saved.');
    setShowContentModal(false);
    await loadAll();
  };

  const deleteContent = async (id) => {
    await apiFetch(`/api/admin/learning/content/${encodeURIComponent(id)}`, { method: 'DELETE' });
    setMsg(`Deleted "${id}".`);
    await loadAll();
  };

  return (
    <div style={{ padding: '20px', maxWidth: '1320px', margin: '0 auto', color: '#0f172a' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12, marginBottom: 16 }}>
        <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: 8, fontSize: 20 }}>
          <BookOpen size={20} color="#2563eb" /> Central Learning Catalog &amp; Taxonomy
        </h2>
      </div>

      {/* Theme-Matched Catalog Tabs */}
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 18, padding: 6, background: '#ffffff', borderRadius: 12, border: '1px solid #e2e8f0', boxShadow: '0 1px 2px rgba(15, 23, 42, 0.04)' }}>
        {[
          { id: 'content', label: '📚 Content & Questions' },
          { id: 'subjects', label: '📘 Subjects' },
          { id: 'tags', label: '🏷️ Tags' },
          { id: 'age_groups', label: '👶 Age Groups' },
          { id: 'classes', label: '🏫 Classes / Courses' },
          { id: 'languages', label: '🌐 Languages' },
          { id: 'difficulty', label: '⚡ Difficulty' },
        ].map((t) => {
          const active = activeCatalogTab === t.id;
          return (
            <button
              key={t.id}
              type="button"
              onClick={() => setActiveCatalogTab(t.id)}
              style={{
                padding: '8px 14px',
                borderRadius: 8,
                border: 'none',
                cursor: 'pointer',
                fontSize: 13,
                fontWeight: active ? 700 : 500,
                background: active ? 'linear-gradient(135deg, #2563eb, #7c3aed)' : 'transparent',
                color: active ? '#ffffff' : '#475569',
              }}
            >
              {t.label}
            </button>
          );
        })}
      </div>

      {msg && <div style={{ padding: 10, background: '#eef6ff', border: '1px solid #bfdbfe', borderRadius: 8, marginBottom: 12, fontSize: 13 }}>{msg}</div>}

      {activeCatalogTab === 'age_groups' && (
        <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: 12, padding: 16, marginBottom: 16 }}>
          <h4 style={{ marginTop: 0 }}>👶 Age Groups (from API)</h4>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {ageGroups.length === 0 ? (
              <span style={{ fontSize: 13, color: '#64748b' }}>No age groups found.</span>
            ) : ageGroups.map((g) => (
              <span key={g.id || g.label} style={{ padding: '6px 12px', borderRadius: 999, background: '#f1f5f9', border: '1px solid #cbd5e1', fontSize: 13, fontWeight: 600 }}>
                {g.label} {g.class_label ? `(${g.class_label})` : ''}
              </span>
            ))}
          </div>
        </div>
      )}

      {['classes', 'languages', 'difficulty'].includes(activeCatalogTab) && (() => {
        const kindMap = { classes: 'class', languages: 'language', difficulty: 'difficulty' };
        const kind = kindMap[activeCatalogTab];
        const filtered = taxonomyItems.filter((x) => x.kind === kind);
        return (
          <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: 12, padding: 16, marginBottom: 16 }}>
            <h4 style={{ marginTop: 0, textTransform: 'capitalize' }}>{activeCatalogTab} (Admin Managed)</h4>
            <form
              onSubmit={async (e) => {
                e.preventDefault();
                if (!newTaxName.trim()) return;
                await apiFetch('/api/admin/learning/taxonomy', {
                  method: 'POST',
                  body: JSON.stringify({ kind, name: newTaxName.trim() }),
                });
                setNewTaxName('');
                await loadAll();
              }}
              style={{ display: 'flex', gap: 8, marginBottom: 12 }}
            >
              <input
                placeholder={`Add ${kind}...`}
                value={newTaxName}
                onChange={(e) => setNewTaxName(e.target.value)}
                style={{ padding: '7px 10px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13 }}
                required
              />
              <button type="submit" style={{ padding: '7px 14px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer' }}>
                + Add
              </button>
            </form>
            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
              {filtered.length === 0 ? (
                <span style={{ fontSize: 13, color: '#64748b' }}>No {kind} items added yet.</span>
              ) : filtered.map((item) => (
                <span key={item.id} style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '6px 12px', borderRadius: 999, background: '#f1f5f9', border: '1px solid #cbd5e1', fontSize: 13, fontWeight: 600 }}>
                  {item.name}
                  <button
                    type="button"
                    onClick={async () => {
                      await apiFetch(`/api/admin/learning/taxonomy/${encodeURIComponent(item.id)}`, { method: 'DELETE' });
                      await loadAll();
                    }}
                    style={{ border: 'none', background: 'transparent', color: '#ef4444', cursor: 'pointer', fontWeight: 700 }}
                  >
                    ✕
                  </button>
                </span>
              ))}
            </div>
          </div>
        );
      })()}

      {(activeCatalogTab === 'subjects' || activeCatalogTab === 'tags' || activeCatalogTab === 'content') && (
      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 16, marginBottom: 20 }}>
        <form onSubmit={saveSubject} style={{ padding: 12, border: '1px solid #e5e7eb', borderRadius: 8 }}>
          <h4 style={{ marginTop: 0 }}>Add Subject</h4>
          <div style={{ display: 'flex', gap: 8 }}>
            <input placeholder="id (e.g. gk)" value={newSubject.id} onChange={(e) => setNewSubject({ ...newSubject, id: e.target.value })} required />
            <input placeholder="Name" value={newSubject.name} onChange={(e) => setNewSubject({ ...newSubject, name: e.target.value })} required />
            <button type="submit"><Plus size={14} /></button>
          </div>
        </form>

        <form onSubmit={saveTag} style={{ padding: 12, border: '1px solid #e5e7eb', borderRadius: 8 }}>
          <h4 style={{ marginTop: 0 }}>Add Tag</h4>
          <div style={{ display: 'flex', gap: 8 }}>
            <input placeholder="id/slug (e.g. flowers)" value={newTag.id} onChange={(e) => setNewTag({ ...newTag, id: e.target.value, slug: e.target.value })} required />
            <input placeholder="Tag Name" value={newTag.name} onChange={(e) => setNewTag({ ...newTag, name: e.target.value })} required />
            <button type="submit"><Tag size={14} /></button>
          </div>
        </form>
      </div>
      )}

      {/* Filter Row & Add Button (Single Horizontal Row) */}
      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr auto', gap: 12, alignItems: 'center', marginBottom: 16, padding: 12, background: '#f8fafc', borderRadius: 10, border: '1px solid #e2e8f0' }}>
        <select value={filterSubject} onChange={(e) => setFilterSubject(e.target.value)} style={{ width: '100%' }}>
          <option value="">All Subjects</option>
          {subjects.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
        </select>
        <select value={filterTag} onChange={(e) => setFilterTag(e.target.value)} style={{ width: '100%' }}>
          <option value="">All Tags</option>
          {tags.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
        </select>
        <button type="button" onClick={() => setShowContentModal(true)} style={{ padding: '8px 16px', borderRadius: 8, border: 'none', background: '#4f46e5', color: '#fff', fontWeight: 600, display: 'flex', alignItems: 'center', gap: 6, cursor: 'pointer', whiteSpace: 'nowrap' }}>
          <Plus size={14} /> Add Content
        </button>
      </div>

      {/* Create / Edit Content Modal */}
      {showContentModal && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.45)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 9998 }}>
          <form onSubmit={saveContent} style={{ width: '92%', maxWidth: 780, maxHeight: '88vh', overflowY: 'auto', background: '#fff', padding: 20, borderRadius: 12 }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
              <h3 style={{ margin: 0 }}>Create / Edit Tutorial or Question</h3>
              <button type="button" onClick={() => setShowContentModal(false)}>✕</button>
            </div>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: 10 }}>
          <input placeholder="Title" value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} required />
          <select value={form.subjectId} onChange={(e) => setForm({ ...form, subjectId: e.target.value })}>
            {subjects.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
          </select>
          <select value={form.activityType} onChange={(e) => setForm({ ...form, activityType: e.target.value })}>
            <option value="flashcard">flashcard</option>
            <option value="image_identification">image_identification</option>
            <option value="multiple_choice">multiple_choice</option>
            <option value="matching">matching</option>
            <option value="story">story</option>
            <option value="puzzle">puzzle</option>
            <option value="tracing">tracing</option>
          </select>
          <input placeholder="Topic" value={form.topic} onChange={(e) => setForm({ ...form, topic: e.target.value })} />
          <input type="number" placeholder="Age Min" value={form.ageMin} onChange={(e) => setForm({ ...form, ageMin: e.target.value })} />
          <input type="number" placeholder="Age Max" value={form.ageMax} onChange={(e) => setForm({ ...form, ageMax: e.target.value })} />
          <select value={form.persona} onChange={(e) => setForm({ ...form, persona: e.target.value })}>
            <option value="puruva">Persona: Puruva</option>
            <option value="kairi">Persona: Kairi</option>
            <option value="tray">Persona: Tray</option>
          </select>
          <input placeholder="Image URL (/media/kids/...)" value={form.imageUrl} onChange={(e) => setForm({ ...form, imageUrl: e.target.value })} />
          <input placeholder="Voice / Speech Prompt" value={form.speechText} onChange={(e) => setForm({ ...form, speechText: e.target.value })} />
          <input placeholder="Display Text / Question" value={form.bodyText} onChange={(e) => setForm({ ...form, bodyText: e.target.value })} />
          <input placeholder="AI Serving Instruction" value={form.aiInstruction} onChange={(e) => setForm({ ...form, aiInstruction: e.target.value })} />
          <input placeholder="AI Voice Commands (comma-separated, e.g. open taj mahal pic, taj mahal kholo)" value={form.aiCommands} onChange={(e) => setForm({ ...form, aiCommands: e.target.value })} />
        </div>

        {form.activityType === 'story' && (
          <div style={{ marginTop: 12, padding: 12, background: '#f8fafc', borderRadius: 8 }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
              <strong>Story Scenes ({form.scenes.length})</strong>
              <button
                type="button"
                onClick={() => setForm({ ...form, scenes: [...form.scenes, { image_url: '', narration: '', speech: '' }] })}
              >
                + Add Scene
              </button>
            </div>
            {form.scenes.map((sc, sIdx) => (
              <div key={sIdx} style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr auto', gap: 8, marginBottom: 8 }}>
                <input
                  placeholder={`Scene ${sIdx + 1} Image URL`}
                  value={sc.image_url}
                  onChange={(e) => {
                    const next = [...form.scenes];
                    next[sIdx] = { ...next[sIdx], image_url: e.target.value };
                    setForm({ ...form, scenes: next });
                  }}
                />
                <input
                  placeholder={`Scene ${sIdx + 1} Narration`}
                  value={sc.narration}
                  onChange={(e) => {
                    const next = [...form.scenes];
                    next[sIdx] = { ...next[sIdx], narration: e.target.value };
                    setForm({ ...form, scenes: next });
                  }}
                />
                <input
                  placeholder={`Scene ${sIdx + 1} AI Speech`}
                  value={sc.speech}
                  onChange={(e) => {
                    const next = [...form.scenes];
                    next[sIdx] = { ...next[sIdx], speech: e.target.value };
                    setForm({ ...form, scenes: next });
                  }}
                />
                <button
                  type="button"
                  onClick={() => setForm({ ...form, scenes: form.scenes.filter((_, i) => i !== sIdx) })}
                >
                  ✕
                </button>
              </div>
            ))}
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8, marginTop: 8 }}>
              <input placeholder="Story Moral Text" value={form.moralText} onChange={(e) => setForm({ ...form, moralText: e.target.value })} />
              <input placeholder="Moral Image URL" value={form.moralImageUrl} onChange={(e) => setForm({ ...form, moralImageUrl: e.target.value })} />
            </div>
          </div>
        )}

        <div style={{ marginTop: 10, display: 'flex', flexWrap: 'wrap', gap: 6 }}>
          {tags.map((t) => (
            <button
              type="button"
              key={t.id}
              onClick={() => toggleTag(t.id)}
              style={{
                padding: '4px 10px',
                borderRadius: 16,
                border: '1px solid #cbd5e1',
                background: form.tagIds.includes(t.id) ? '#4f46e5' : '#fff',
                color: form.tagIds.includes(t.id) ? '#fff' : '#1e293b',
              }}
            >
              #{t.name}
            </button>
          ))}
        </div>
        <button type="submit" style={{ marginTop: 12, display: 'flex', alignItems: 'center', gap: 6 }}>
          <Save size={14} /> Save Content
        </button>
          </form>
        </div>
      )}

      <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
        <thead>
          <tr style={{ background: '#f5f7fa', textAlign: 'left' }}>
            <th style={{ padding: 8 }}>Title</th>
            <th style={{ padding: 8 }}>Subject</th>
            <th style={{ padding: 8 }}>Type</th>
            <th style={{ padding: 8 }}>Tags</th>
            <th style={{ padding: 8 }}>Age</th>
            <th style={{ padding: 8 }}>Actions</th>
          </tr>
        </thead>
        <tbody>
          {items.map((it) => (
            <tr key={it.id} style={{ borderBottom: '1px solid #eee' }}>
              <td style={{ padding: 8 }}>{it.title}</td>
              <td style={{ padding: 8 }}>{it.subject_id}</td>
              <td style={{ padding: 8 }}>{it.activity_type}</td>
              <td style={{ padding: 8 }}>{(it.tag_ids || []).join(', ')}</td>
              <td style={{ padding: 8 }}>{it.age_min}–{it.age_max}</td>
              <td style={{ padding: 8, display: 'flex', gap: 6 }}>
                <button
                  type="button"
                  onClick={() => {
                    setForm({
                      id: it.id,
                      title: it.title,
                      subjectId: it.subject_id,
                      topic: it.topic || '',
                      activityType: it.activity_type,
                      ageMin: it.age_min,
                      ageMax: it.age_max,
                      classLevel: it.class_level || '',
                      difficulty: it.difficulty || 'easy',
                      status: it.status || 'published',
                      payloadJson: typeof it.payload === 'string' ? it.payload : JSON.stringify(it.payload || {}),
                      tagIds: it.tag_ids || [],
                    });
                    setShowContentModal(true);
                  }}
                >
                  Edit
                </button>
                <button type="button" onClick={() => { setPreviewItem(it); setPreviewSceneIdx(0); }}>Preview</button>
                <button type="button" onClick={() => deleteContent(it.id)}>Delete</button>
              </td>
            </tr>
          ))}
        </tbody>
      </table>

      {/* Flutter Bottom-Sheet Live Preview Modal */}
      {previewItem && (() => {
        const p = typeof previewItem.payload === 'string'
          ? (() => { try { return JSON.parse(previewItem.payload); } catch { return {}; } })()
          : (previewItem.payload || {});
        const scenes = Array.isArray(p.scenes) ? p.scenes : [];
        const isStory = previewItem.activity_type === 'story' && scenes.length > 0;
        const activeScene = isStory ? (scenes[previewSceneIdx] || {}) : p;
        const imgUrl = activeScene.image_url || p.image_url || '';

        return (
          <div style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.55)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 9999 }}>
            <div style={{ width: 340, background: '#111827', borderRadius: 28, padding: 12, boxShadow: '0 20px 50px rgba(0,0,0,0.4)' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                <button type="button" onClick={() => setPreviewItem(null)} style={{ borderRadius: 999, padding: '4px 10px' }}>← Back</button>
                <span style={{ color: '#9ca3af', fontSize: 11 }}>Flutter Sheet Preview</span>
              </div>
              <div style={{ background: '#fff', borderRadius: 20, padding: 14 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                  <strong style={{ fontSize: 15 }}>{previewItem.title}</strong>
                  <span style={{ fontSize: 11, background: '#eef2ff', color: '#4338ca', padding: '2px 8px', borderRadius: 10 }}>
                    {isStory ? `Scene ${previewSceneIdx + 1}/${scenes.length}` : previewItem.activity_type}
                  </span>
                </div>
                {imgUrl && (
                  <img src={imgUrl} alt="" style={{ width: '100%', height: 150, objectFit: 'contain', borderRadius: 12, background: '#f8fafc', marginBottom: 10 }} />
                )}
                <p style={{ fontSize: 14, color: '#1f2937', minHeight: 48 }}>
                  {activeScene.narration || p.question || p.word || previewItem.title}
                </p>
                {isStory && (
                  <div style={{ display: 'flex', gap: 8, marginTop: 10 }}>
                    <button type="button" style={{ flex: 1 }} disabled={previewSceneIdx === 0} onClick={() => setPreviewSceneIdx((i) => Math.max(0, i - 1))}>
                      Previous
                    </button>
                    <button type="button" style={{ flex: 1 }} disabled={previewSceneIdx + 1 >= scenes.length} onClick={() => setPreviewSceneIdx((i) => Math.min(scenes.length - 1, i + 1))}>
                      Next Scene
                    </button>
                  </div>
                )}
              </div>
            </div>
          </div>
        );
      })()}
    </div>
  );
}

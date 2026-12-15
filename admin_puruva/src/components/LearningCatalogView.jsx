import React, { useEffect, useState } from 'react';
import { BookOpen, Plus, Trash2, Edit3, Save, Layers, RefreshCw } from 'lucide-react';
import { apiJson } from '../api/client';

/**
 * Master Lookup Hub for http://localhost:3000/#/settings/learning_catalog
 * Manages Layer-1 tables:
 *   kids_subject, kids_category, kids_age_group, kids_difficulty,
 *   kids_course (+ kids_course_item playlists), kids_language, kids_tag
 */
export default function LearningCatalogView({ apiFetch: _legacyFetch }) {
  const [tab, setTab] = useState('subjects');
  const [tax, setTax] = useState({
    subjects: [],
    categories: [],
    age_groups: [],
    difficulties: [],
    languages: [],
    courses: [],
    tags: [],
  });
  const [msg, setMsg] = useState('');
  const [loading, setLoading] = useState(false);

  // Forms for each master table (supports Add + Update seamlessly)
  const [subjForm, setSubjForm] = useState({ id: '', code: '', name_en: '', name_hi: '', icon_emoji: '📘', color_hex: '#3B82F6', sort_order: 10, is_active: true });
  const [catForm, setCatForm] = useState({ id: '', code: '', name_en: '', name_hi: '', subject_id: '', group_key: '', icon_emoji: '📂', sort_order: 10, is_active: true });
  const [ageForm, setAgeForm] = useState({ id: '', label: '', class_label: '', age_min: 3, age_max: 6, sort_order: 10, is_active: true });
  const [diffForm, setDiffForm] = useState({ code: '', label: '', level_order: 1, badge_color: '#10B981', star_multiplier: 1.0, is_active: true });
  const [langForm, setLangForm] = useState({ code: '', name: '', native_label: '', sort_order: 10, is_active: true });
  const [tagForm, setTagForm] = useState({ id: '', slug: '', label: '', tag_group: 'topic', color_hex: '#8B5CF6', is_active: true });
  const [courseForm, setCourseForm] = useState({ id: '', code: '', title_en: '', title_hi: '', description: '', subject_id: '', category_id: '', age_group_id: '', difficulty: 'easy', language_code: 'hinglish', cover_emoji: '🎓', sort_order: 10, is_active: true });

  const [selectedCourseId, setSelectedCourseId] = useState('');
  const [courseItems, setCourseItems] = useState([]);
  const [allStudyItems, setAllStudyItems] = useState([]);
  const [newCourseItem, setNewCourseItem] = useState({ item_id: '', unit_title: '', sort_order: 10 });

  const loadAll = async () => {
    setLoading(true);
    try {
      const data = await apiJson('/api/admin/kids/taxonomy/all');
      setTax({
        subjects: data.subjects || [],
        categories: data.categories || [],
        age_groups: data.age_groups || [],
        difficulties: data.difficulties || [],
        languages: data.languages || [],
        courses: data.courses || [],
        tags: data.tags || [],
      });
      if (!selectedCourseId && (data.courses || []).length > 0) {
        setSelectedCourseId(data.courses[0].id);
      }
      const resSummary = await apiJson('/api/admin/kids/resources').catch(() => ({ resources: [] }));
      setAllStudyItems(resSummary.resources || []);
    } catch (e) {
      setMsg(`Load error: ${e.message}`);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => { loadAll(); }, []);

  useEffect(() => {
    if (!selectedCourseId) return;
    apiJson(`/api/admin/kids/taxonomy/courses/${encodeURIComponent(selectedCourseId)}/items`)
      .then((d) => setCourseItems(d.items || []))
      .catch(() => setCourseItems([]));
  }, [selectedCourseId]);

  const notify = (text) => {
    setMsg(text);
    setTimeout(() => setMsg(''), 3500);
  };

  const saveEntity = async (url, payload, resetFn, label) => {
    try {
      await apiJson(url, { method: 'POST', body: JSON.stringify(payload) });
      resetFn();
      await loadAll();
      notify(`✅ ${label} saved!`);
    } catch (e) {
      notify(`❌ ${e.message}`);
    }
  };

  const deleteEntity = async (url, label) => {
    if (!window.confirm(`Delete this ${label}?`)) return;
    try {
      await apiJson(url, { method: 'DELETE' });
      await loadAll();
      notify(`🗑️ Deleted ${label}.`);
    } catch (e) {
      notify(`❌ ${e.message}`);
    }
  };

  const TABS = [
    { id: 'subjects', label: `📘 Subjects (${tax.subjects.length})` },
    { id: 'categories', label: `📂 Categories (${tax.categories.length})` },
    { id: 'age_groups', label: `👶 Age Groups & Classes (${tax.age_groups.length})` },
    { id: 'difficulties', label: `⚡ Difficulty (${tax.difficulties.length})` },
    { id: 'courses', label: `🎓 Courses & Playlists (${tax.courses.length})` },
    { id: 'languages', label: `🌐 Languages (${tax.languages.length})` },
    { id: 'tags', label: `🏷️ Tags (${tax.tags.length})` },
  ];

  const cardStyle = { background: '#fff', border: '1px solid #e2e8f0', borderRadius: 12, padding: 18, marginBottom: 16 };
  const inputStyle = { padding: '8px 10px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13 };
  const btnPrimary = { display: 'inline-flex', alignItems: 'center', gap: 6, padding: '8px 14px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, fontSize: 13, cursor: 'pointer' };

  return (
    <div style={{ padding: 20, maxWidth: 1360, margin: '0 auto', color: '#0f172a' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12, marginBottom: 16 }}>
        <div>
          <h2 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: 8, fontSize: 20 }}>
            <BookOpen size={20} color="#2563eb" /> Master Taxonomy &amp; Curriculum Setup
          </h2>
          <p style={{ margin: '4px 0 0', fontSize: 12.5, color: '#64748b' }}>
            Single master hub powering all Study Material pages (Subjects, Categories, Age Groups &amp; Classes, Difficulty, Courses, Languages, Tags).
          </p>
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button type="button" onClick={loadAll} style={{ ...btnPrimary, background: '#f8fafc', color: '#334155', border: '1px solid #cbd5e1' }}>
            <RefreshCw size={14} className={loading ? 'spin' : ''} /> Refresh
          </button>
          <a href="#/puruva_kids/study_materials" style={{ ...btnPrimary, textDecoration: 'none', background: 'linear-gradient(135deg, #2563eb, #7c3aed)' }}>
            <Layers size={14} /> Open Study Materials
          </a>
        </div>
      </div>

      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', marginBottom: 16, padding: 6, background: '#fff', borderRadius: 12, border: '1px solid #e2e8f0' }}>
        {TABS.map((t) => {
          const active = tab === t.id;
          return (
            <button
              key={t.id}
              type="button"
              onClick={() => setTab(t.id)}
              style={{
                padding: '8px 13px',
                borderRadius: 8,
                border: 'none',
                cursor: 'pointer',
                fontSize: 13,
                fontWeight: active ? 700 : 500,
                background: active ? 'linear-gradient(135deg, #2563eb, #7c3aed)' : 'transparent',
                color: active ? '#fff' : '#475569',
              }}
            >
              {t.label}
            </button>
          );
        })}
      </div>

      {msg && <div style={{ padding: '10px 14px', background: '#eff6ff', border: '1px solid #bfdbfe', borderRadius: 8, marginBottom: 14, fontSize: 13, fontWeight: 600 }}>{msg}</div>}

      {/* 1. SUBJECTS */}
      {tab === 'subjects' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>{subjForm.id ? '✏️ Update Subject' : '+ Add Subject'} (`kids_subject`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/taxonomy/subjects', { id: subjForm.id || undefined, code: subjForm.code || subjForm.name_en.toLowerCase(), nameEn: subjForm.name_en, nameHi: subjForm.name_hi, iconEmoji: subjForm.icon_emoji, colorHex: subjForm.color_hex, sortOrder: Number(subjForm.sort_order), isActive: subjForm.is_active }, () => setSubjForm({ id: '', code: '', name_en: '', name_hi: '', icon_emoji: '📘', color_hex: '#3B82F6', sort_order: 10, is_active: true }), 'Subject'); }} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
            <input placeholder="ID (optional)" value={subjForm.id} onChange={(e) => setSubjForm({ ...subjForm, id: e.target.value })} style={{ ...inputStyle, width: 130 }} />
            <input placeholder="Subject Name (EN)" value={subjForm.name_en} onChange={(e) => setSubjForm({ ...subjForm, name_en: e.target.value })} style={inputStyle} required />
            <input placeholder="Hindi Name" value={subjForm.name_hi} onChange={(e) => setSubjForm({ ...subjForm, name_hi: e.target.value })} style={inputStyle} />
            <input placeholder="Emoji" value={subjForm.icon_emoji} onChange={(e) => setSubjForm({ ...subjForm, icon_emoji: e.target.value })} style={{ ...inputStyle, width: 65 }} />
            <input type="color" value={subjForm.color_hex} onChange={(e) => setSubjForm({ ...subjForm, color_hex: e.target.value })} style={{ ...inputStyle, width: 52, padding: 2 }} />
            <input type="number" placeholder="Order" value={subjForm.sort_order} onChange={(e) => setSubjForm({ ...subjForm, sort_order: e.target.value })} style={{ ...inputStyle, width: 70 }} />
            <button type="submit" style={btnPrimary}><Save size={14} /> {subjForm.id ? 'Update' : 'Add Subject'}</button>
            {subjForm.id && <button type="button" onClick={() => setSubjForm({ id: '', code: '', name_en: '', name_hi: '', icon_emoji: '📘', color_hex: '#3B82F6', sort_order: 10, is_active: true })} style={{ ...inputStyle, cursor: 'pointer' }}>Cancel</button>}
          </form>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: 10 }}>
            {tax.subjects.map((s) => (
              <div key={s.id} style={{ padding: 12, borderRadius: 10, border: '1px solid #e2e8f0', display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#f8fafc' }}>
                <div>
                  <div style={{ fontWeight: 700 }}>{s.icon_emoji} {s.name_en}</div>
                  <div style={{ fontSize: 12, color: '#64748b' }}>{s.name_hi} • id: <code>{s.id}</code></div>
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button type="button" onClick={() => setSubjForm({ ...s })} style={{ border: 'none', background: '#e0f2fe', color: '#0369a1', borderRadius: 6, padding: '5px 8px', cursor: 'pointer' }}><Edit3 size={13} /></button>
                  <button type="button" onClick={() => deleteEntity(`/api/admin/kids/taxonomy/subjects/${encodeURIComponent(s.id)}`, s.name_en)} style={{ border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '5px 8px', cursor: 'pointer' }}><Trash2 size={13} /></button>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* 2. CATEGORIES */}
      {tab === 'categories' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>{catForm.id ? '✏️ Update Category' : '+ Add Category'} (`kids_category`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/taxonomy/categories', { id: catForm.id || undefined, code: catForm.code || catForm.name_en.toLowerCase(), nameEn: catForm.name_en, nameHi: catForm.name_hi, subjectId: catForm.subject_id, groupKey: catForm.group_key, iconEmoji: catForm.icon_emoji, sortOrder: Number(catForm.sort_order), isActive: catForm.is_active }, () => setCatForm({ id: '', code: '', name_en: '', name_hi: '', subject_id: '', group_key: '', icon_emoji: '📂', sort_order: 10, is_active: true }), 'Category'); }} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
            <input placeholder="ID (optional)" value={catForm.id} onChange={(e) => setCatForm({ ...catForm, id: e.target.value })} style={{ ...inputStyle, width: 120 }} />
            <input placeholder="Category EN" value={catForm.name_en} onChange={(e) => setCatForm({ ...catForm, name_en: e.target.value })} style={inputStyle} required />
            <input placeholder="Hindi Name" value={catForm.name_hi} onChange={(e) => setCatForm({ ...catForm, name_hi: e.target.value })} style={inputStyle} />
            <select value={catForm.subject_id || ''} onChange={(e) => setCatForm({ ...catForm, subject_id: e.target.value })} style={inputStyle}>
              <option value="">-- Subject --</option>
              {tax.subjects.map((s) => <option key={s.id} value={s.id}>{s.icon_emoji} {s.name_en}</option>)}
            </select>
            <input placeholder="Group Key" value={catForm.group_key} onChange={(e) => setCatForm({ ...catForm, group_key: e.target.value })} style={{ ...inputStyle, width: 120 }} />
            <input placeholder="Emoji" value={catForm.icon_emoji} onChange={(e) => setCatForm({ ...catForm, icon_emoji: e.target.value })} style={{ ...inputStyle, width: 65 }} />
            <button type="submit" style={btnPrimary}><Save size={14} /> {catForm.id ? 'Update' : 'Add Category'}</button>
          </form>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: 10 }}>
            {tax.categories.map((c) => (
              <div key={c.id} style={{ padding: 12, borderRadius: 10, border: '1px solid #e2e8f0', display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#f8fafc' }}>
                <div>
                  <div style={{ fontWeight: 700 }}>{c.icon_emoji} {c.name_en}</div>
                  <div style={{ fontSize: 12, color: '#64748b' }}>{c.name_hi} • {c.subject_id || 'All Subjects'}</div>
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button type="button" onClick={() => setCatForm({ ...c })} style={{ border: 'none', background: '#e0f2fe', color: '#0369a1', borderRadius: 6, padding: '5px 8px', cursor: 'pointer' }}><Edit3 size={13} /></button>
                  <button type="button" onClick={() => deleteEntity(`/api/admin/kids/taxonomy/categories/${encodeURIComponent(c.id)}`, c.name_en)} style={{ border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '5px 8px', cursor: 'pointer' }}><Trash2 size={13} /></button>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* 3. AGE GROUPS & CLASSES */}
      {tab === 'age_groups' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>{ageForm.id ? '✏️ Update Age Group & Class' : '+ Add Age Group / Class'} (`kids_age_group`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/age-groups', { id: ageForm.id || undefined, label: ageForm.label, classLabel: ageForm.class_label, ageMin: Number(ageForm.age_min), ageMax: Number(ageForm.age_max), sortOrder: Number(ageForm.sort_order), isActive: ageForm.is_active }, () => setAgeForm({ id: '', label: '', class_label: '', age_min: 3, age_max: 6, sort_order: 10, is_active: true }), 'Age Group'); }} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
            <input placeholder="ID (optional)" value={ageForm.id} onChange={(e) => setAgeForm({ ...ageForm, id: e.target.value })} style={{ ...inputStyle, width: 120 }} />
            <input placeholder="Age Label (e.g. 3-5 yrs)" value={ageForm.label} onChange={(e) => setAgeForm({ ...ageForm, label: e.target.value })} style={inputStyle} required />
            <input placeholder="Class Label (e.g. Nursery / LKG)" value={ageForm.class_label} onChange={(e) => setAgeForm({ ...ageForm, class_label: e.target.value })} style={inputStyle} required />
            <input type="number" placeholder="Min Age" value={ageForm.age_min} onChange={(e) => setAgeForm({ ...ageForm, age_min: e.target.value })} style={{ ...inputStyle, width: 85 }} />
            <input type="number" placeholder="Max Age" value={ageForm.age_max} onChange={(e) => setAgeForm({ ...ageForm, age_max: e.target.value })} style={{ ...inputStyle, width: 85 }} />
            <button type="submit" style={btnPrimary}><Save size={14} /> Save Age/Class</button>
          </form>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(280px, 1fr))', gap: 10 }}>
            {tax.age_groups.map((ag) => (
              <div key={ag.id} style={{ padding: 12, borderRadius: 10, border: '1px solid #e2e8f0', display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#f8fafc' }}>
                <div>
                  <div style={{ fontWeight: 700 }}>👶 {ag.label}</div>
                  <div style={{ fontSize: 12, color: '#64748b' }}>Class: {ag.class_label} • Ages {ag.age_min}–{ag.age_max}</div>
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button type="button" onClick={() => setAgeForm({ ...ag })} style={{ border: 'none', background: '#e0f2fe', color: '#0369a1', borderRadius: 6, padding: '5px 8px', cursor: 'pointer' }}><Edit3 size={13} /></button>
                  <button type="button" onClick={() => deleteEntity(`/api/admin/kids/age-groups/${encodeURIComponent(ag.id)}`, ag.label)} style={{ border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '5px 8px', cursor: 'pointer' }}><Trash2 size={13} /></button>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* 4. DIFFICULTIES */}
      {tab === 'difficulties' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>⚡ Difficulty Levels (`kids_difficulty`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/taxonomy/difficulties', { code: diffForm.code, label: diffForm.label, levelOrder: Number(diffForm.level_order), badgeColor: diffForm.badge_color, starMultiplier: Number(diffForm.star_multiplier), isActive: diffForm.is_active }, () => setDiffForm({ code: '', label: '', level_order: 1, badge_color: '#10B981', star_multiplier: 1.0, is_active: true }), 'Difficulty'); }} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
            <input placeholder="Code (easy/medium/hard)" value={diffForm.code} onChange={(e) => setDiffForm({ ...diffForm, code: e.target.value })} style={inputStyle} required />
            <input placeholder="Label" value={diffForm.label} onChange={(e) => setDiffForm({ ...diffForm, label: e.target.value })} style={inputStyle} required />
            <input type="number" step="0.5" placeholder="Star x" value={diffForm.star_multiplier} onChange={(e) => setDiffForm({ ...diffForm, star_multiplier: e.target.value })} style={{ ...inputStyle, width: 90 }} />
            <input type="color" value={diffForm.badge_color} onChange={(e) => setDiffForm({ ...diffForm, badge_color: e.target.value })} style={{ ...inputStyle, width: 52, padding: 2 }} />
            <button type="submit" style={btnPrimary}><Save size={14} /> Save Difficulty</button>
          </form>
          <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
            {tax.difficulties.map((d) => (
              <div key={d.code} onClick={() => setDiffForm({ ...d })} style={{ padding: '10px 14px', borderRadius: 10, border: `2px solid ${d.badge_color || '#10B981'}`, cursor: 'pointer', background: '#f8fafc' }}>
                <strong>{d.label}</strong> <span style={{ fontSize: 12, color: '#64748b' }}>({d.code} • {d.star_multiplier}x ⭐)</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* 5. COURSES & PLAYLISTS */}
      {tab === 'courses' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>{courseForm.id ? '✏️ Update Course' : '+ Add Course'} (`kids_course`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/taxonomy/courses', { id: courseForm.id || undefined, code: courseForm.code || courseForm.title_en.toLowerCase(), titleEn: courseForm.title_en, titleHi: courseForm.title_hi, description: courseForm.description, subjectId: courseForm.subject_id, categoryId: courseForm.category_id, ageGroupId: courseForm.age_group_id, difficulty: courseForm.difficulty, languageCode: courseForm.language_code, coverEmoji: courseForm.cover_emoji, sortOrder: Number(courseForm.sort_order), isActive: courseForm.is_active }, () => setCourseForm({ id: '', code: '', title_en: '', title_hi: '', description: '', subject_id: '', category_id: '', age_group_id: '', difficulty: 'easy', language_code: 'hinglish', cover_emoji: '🎓', sort_order: 10, is_active: true }), 'Course'); }} style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(180px, 1fr))', gap: 8, marginBottom: 16 }}>
            <input placeholder="Course Title (EN)" value={courseForm.title_en} onChange={(e) => setCourseForm({ ...courseForm, title_en: e.target.value })} style={inputStyle} required />
            <input placeholder="Course Title (HI)" value={courseForm.title_hi} onChange={(e) => setCourseForm({ ...courseForm, title_hi: e.target.value })} style={inputStyle} />
            <select value={courseForm.subject_id || ''} onChange={(e) => setCourseForm({ ...courseForm, subject_id: e.target.value })} style={inputStyle}>
              <option value="">-- Subject --</option>
              {tax.subjects.map((s) => <option key={s.id} value={s.id}>{s.name_en}</option>)}
            </select>
            <select value={courseForm.age_group_id || ''} onChange={(e) => setCourseForm({ ...courseForm, age_group_id: e.target.value })} style={inputStyle}>
              <option value="">-- Class / Age --</option>
              {tax.age_groups.map((ag) => <option key={ag.id} value={ag.id}>{ag.class_label} ({ag.label})</option>)}
            </select>
            <select value={courseForm.difficulty || 'easy'} onChange={(e) => setCourseForm({ ...courseForm, difficulty: e.target.value })} style={inputStyle}>
              {tax.difficulties.map((d) => <option key={d.code} value={d.code}>{d.label}</option>)}
            </select>
            <select value={courseForm.language_code || 'hinglish'} onChange={(e) => setCourseForm({ ...courseForm, language_code: e.target.value })} style={inputStyle}>
              {tax.languages.map((l) => <option key={l.code} value={l.code}>{l.name}</option>)}
            </select>
            <input placeholder="Emoji" value={courseForm.cover_emoji} onChange={(e) => setCourseForm({ ...courseForm, cover_emoji: e.target.value })} style={inputStyle} />
            <button type="submit" style={btnPrimary}><Save size={14} /> Save Course</button>
          </form>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 16 }}>
            <div>
              <h5>All Courses</h5>
              {tax.courses.map((c) => (
                <div key={c.id} onClick={() => setSelectedCourseId(c.id)} style={{ padding: 10, marginBottom: 8, borderRadius: 10, border: selectedCourseId === c.id ? '2px solid #2563eb' : '1px solid #e2e8f0', cursor: 'pointer', display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: selectedCourseId === c.id ? '#eff6ff' : '#fff' }}>
                  <div><strong>{c.cover_emoji} {c.title_en}</strong> <div style={{ fontSize: 12, color: '#64748b' }}>{c.title_hi}</div></div>
                  <div style={{ display: 'flex', gap: 6 }}>
                    <button type="button" onClick={(e) => { e.stopPropagation(); setCourseForm({ ...c }); }} style={{ border: 'none', background: '#e0f2fe', color: '#0369a1', borderRadius: 6, padding: '4px 8px', cursor: 'pointer' }}><Edit3 size={12} /></button>
                    <button type="button" onClick={(e) => { e.stopPropagation(); deleteEntity(`/api/admin/kids/taxonomy/courses/${encodeURIComponent(c.id)}`, c.title_en); }} style={{ border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '4px 8px', cursor: 'pointer' }}><Trash2 size={12} /></button>
                  </div>
                </div>
              ))}
            </div>
            <div style={{ background: '#f8fafc', padding: 12, borderRadius: 10, border: '1px solid #e2e8f0' }}>
              <h5 style={{ marginTop: 0 }}>📚 Course Playlist Units ({selectedCourseId || 'Select course'})</h5>
              {selectedCourseId && (
                <form onSubmit={async (e) => { e.preventDefault(); if (!newCourseItem.item_id) return; await saveEntity(`/api/admin/kids/taxonomy/courses/${encodeURIComponent(selectedCourseId)}/items`, { itemId: newCourseItem.item_id, unitTitle: newCourseItem.unit_title, sortOrder: Number(newCourseItem.sort_order) }, () => setNewCourseItem({ item_id: '', unit_title: '', sort_order: 10 }), 'Playlist Item'); const d = await apiJson(`/api/admin/kids/taxonomy/courses/${encodeURIComponent(selectedCourseId)}/items`); setCourseItems(d.items || []); }} style={{ display: 'flex', gap: 6, flexWrap: 'wrap', marginBottom: 10 }}>
                  <select value={newCourseItem.item_id} onChange={(e) => setNewCourseItem({ ...newCourseItem, item_id: e.target.value })} style={{ ...inputStyle, flex: 1 }} required>
                    <option value="">-- Pick Study Material Item --</option>
                    {allStudyItems.slice(0, 200).map((it) => <option key={it.id} value={it.id}>[{it.resource_type}] {it.title}</option>)}
                  </select>
                  <input placeholder="Unit Name" value={newCourseItem.unit_title} onChange={(e) => setNewCourseItem({ ...newCourseItem, unit_title: e.target.value })} style={{ ...inputStyle, width: 120 }} />
                  <button type="submit" style={btnPrimary}><Plus size={14} /> Add</button>
                </form>
              )}
              {courseItems.map((ci) => (
                <div key={ci.id} style={{ padding: '6px 10px', marginBottom: 6, background: '#fff', borderRadius: 8, border: '1px solid #e2e8f0', fontSize: 13 }}>
                  <strong>{ci.emoji} {ci.title_en}</strong> <span style={{ color: '#64748b' }}>({ci.item_type} {ci.unit_title ? `• ${ci.unit_title}` : ''})</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* 6. LANGUAGES */}
      {tab === 'languages' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>🌐 Languages (`kids_language`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/taxonomy/languages', { code: langForm.code, name: langForm.name, nativeLabel: langForm.native_label, sortOrder: Number(langForm.sort_order), isActive: langForm.is_active }, () => setLangForm({ code: '', name: '', native_label: '', sort_order: 10, is_active: true }), 'Language'); }} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
            <input placeholder="Code (hi/en/hinglish)" value={langForm.code} onChange={(e) => setLangForm({ ...langForm, code: e.target.value })} style={inputStyle} required />
            <input placeholder="Display Name" value={langForm.name} onChange={(e) => setLangForm({ ...langForm, name: e.target.value })} style={inputStyle} required />
            <input placeholder="Native Label" value={langForm.native_label} onChange={(e) => setLangForm({ ...langForm, native_label: e.target.value })} style={inputStyle} />
            <button type="submit" style={btnPrimary}><Save size={14} /> Save Language</button>
          </form>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {tax.languages.map((l) => (
              <span key={l.code} onClick={() => setLangForm({ ...l })} style={{ padding: '8px 14px', borderRadius: 999, background: '#f1f5f9', border: '1px solid #cbd5e1', cursor: 'pointer', fontSize: 13, fontWeight: 600 }}>
                {l.name} ({l.native_label || l.code})
              </span>
            ))}
          </div>
        </div>
      )}

      {/* 7. TAGS */}
      {tab === 'tags' && (
        <div style={cardStyle}>
          <h4 style={{ marginTop: 0 }}>{tagForm.id ? '✏️ Update Tag' : '+ Add Tag'} (`kids_tag`)</h4>
          <form onSubmit={(e) => { e.preventDefault(); saveEntity('/api/admin/kids/taxonomy/tags', { id: tagForm.id || undefined, slug: tagForm.slug || tagForm.label, label: tagForm.label, tagGroup: tagForm.tag_group, colorHex: tagForm.color_hex, isActive: tagForm.is_active }, () => setTagForm({ id: '', slug: '', label: '', tag_group: 'topic', color_hex: '#8B5CF6', is_active: true }), 'Tag'); }} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
            <input placeholder="Tag Label" value={tagForm.label} onChange={(e) => setTagForm({ ...tagForm, label: e.target.value })} style={inputStyle} required />
            <input placeholder="Slug (e.g. animals)" value={tagForm.slug} onChange={(e) => setTagForm({ ...tagForm, slug: e.target.value })} style={inputStyle} />
            <input placeholder="Group (theme/skill)" value={tagForm.tag_group} onChange={(e) => setTagForm({ ...tagForm, tag_group: e.target.value })} style={inputStyle} />
            <input type="color" value={tagForm.color_hex} onChange={(e) => setTagForm({ ...tagForm, color_hex: e.target.value })} style={{ ...inputStyle, width: 52, padding: 2 }} />
            <button type="submit" style={btnPrimary}><Save size={14} /> Save Tag</button>
          </form>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {tax.tags.map((t) => (
              <span key={t.id} style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '6px 12px', borderRadius: 999, background: `${t.color_hex || '#8b5cf6'}18`, border: `1px solid ${t.color_hex || '#8b5cf6'}`, fontSize: 13, fontWeight: 600 }}>
                <span onClick={() => setTagForm({ ...t })} style={{ cursor: 'pointer' }}>#{t.label}</span>
                <button type="button" onClick={() => deleteEntity(`/api/admin/kids/taxonomy/tags/${encodeURIComponent(t.id)}`, t.label)} style={{ border: 'none', background: 'transparent', color: '#ef4444', cursor: 'pointer', fontWeight: 700 }}>✕</button>
              </span>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

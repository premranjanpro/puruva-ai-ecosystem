import React, { useEffect, useState } from 'react';
import { Plus, Search, RefreshCw, Layers } from 'lucide-react';
import { apiJson } from '../../api/client';

export function useKidsTaxonomy() {
  const [taxonomy, setTaxonomy] = useState({
    subjects: [],
    categories: [],
    age_groups: [],
    difficulties: [],
    languages: [],
    courses: [],
    tags: [],
  });

  useEffect(() => {
    apiJson('/api/admin/kids/taxonomy/all')
      .then((d) => setTaxonomy({
        subjects: d.subjects || [],
        categories: d.categories || [],
        age_groups: d.age_groups || [],
        difficulties: d.difficulties || [],
        languages: d.languages || [],
        courses: d.courses || [],
        tags: d.tags || [],
      }))
      .catch(() => {});
  }, []);

  return taxonomy;
}

const iStyle = { padding: '7px 10px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13, width: '100%', boxSizing: 'border-box' };
const inputNumberStyle = { padding: '7px 8px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 13, width: 64 };

export function CommonClassificationFields({ form, setForm, taxonomy }) {
  let parsedTags = [];
  try {
    parsedTags = Array.isArray(form.tag_ids)
      ? form.tag_ids
      : JSON.parse(form.tag_ids_json || '[]');
  } catch { parsedTags = []; }

  const toggleTag = (tid) => {
    const next = parsedTags.includes(tid) ? parsedTags.filter((x) => x !== tid) : [...parsedTags, tid];
    setForm((p) => ({ ...p, tag_ids: next, tag_ids_json: JSON.stringify(next) }));
  };

  return (
    <div style={{ background: '#f8fafc', padding: 12, borderRadius: 10, border: '1px solid #e2e8f0', marginBottom: 12 }}>
      <div style={{ fontSize: 12, fontWeight: 700, color: '#475569', marginBottom: 8 }}>
        🏷️ Common Classification (`kids_study_item` + `#/settings/learning_catalog`)
      </div>
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(175px, 1fr))', gap: 8 }}>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Title (EN)</label>
          <input value={form.title_en || ''} onChange={(e) => setForm({ ...form, title_en: e.target.value })} style={iStyle} required />
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Title (HI)</label>
          <input value={form.title_hi || ''} onChange={(e) => setForm({ ...form, title_hi: e.target.value })} style={iStyle} />
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Subject</label>
          <select value={form.subject_id || ''} onChange={(e) => setForm({ ...form, subject_id: e.target.value })} style={iStyle}>
            <option value="">-- Subject --</option>
            {(taxonomy.subjects || []).map((s) => <option key={s.id} value={s.id}>{s.icon_emoji} {s.name_en}</option>)}
          </select>
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Category</label>
          <select value={form.category_id || ''} onChange={(e) => setForm({ ...form, category_id: e.target.value })} style={iStyle}>
            <option value="">-- Category --</option>
            {(taxonomy.categories || []).map((c) => <option key={c.id} value={c.id}>{c.icon_emoji} {c.name_en}</option>)}
          </select>
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Age Group &amp; Class</label>
          <select value={form.age_group_id || ''} onChange={(e) => {
            const found = (taxonomy.age_groups || []).find((a) => a.id === e.target.value);
            setForm({ ...form, age_group_id: e.target.value, age_min: found?.age_min ?? form.age_min ?? 3, age_max: found?.age_max ?? form.age_max ?? 12 });
          }} style={iStyle}>
            <option value="">-- Age/Class --</option>
            {(taxonomy.age_groups || []).map((a) => <option key={a.id} value={a.id}>{a.class_label} ({a.label})</option>)}
          </select>
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Difficulty</label>
          <select value={form.difficulty || 'easy'} onChange={(e) => setForm({ ...form, difficulty: e.target.value })} style={iStyle}>
            {(taxonomy.difficulties || []).map((d) => <option key={d.code} value={d.code}>{d.label}</option>)}
          </select>
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Course</label>
          <select value={form.course_id || ''} onChange={(e) => setForm({ ...form, course_id: e.target.value })} style={iStyle}>
            <option value="">-- Optional Course --</option>
            {(taxonomy.courses || []).map((c) => <option key={c.id} value={c.id}>{c.cover_emoji} {c.title_en}</option>)}
          </select>
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Language</label>
          <select value={form.language_code || 'hinglish'} onChange={(e) => setForm({ ...form, language_code: e.target.value })} style={iStyle}>
            {(taxonomy.languages || []).map((l) => <option key={l.code} value={l.code}>{l.name}</option>)}
          </select>
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Group Key / Name</label>
          <input placeholder="e.g. Weekdays" value={form.group_name || ''} onChange={(e) => setForm({ ...form, group_name: e.target.value, group_key: form.group_key || e.target.value.toLowerCase().replace(/\s+/g, '_') })} style={iStyle} />
        </div>
        <div>
          <label style={{ fontSize: 11, fontWeight: 600 }}>Emoji / Stars ⭐ / Sort</label>
          <div style={{ display: 'flex', gap: 4 }}>
            <input value={form.emoji || '🌟'} onChange={(e) => setForm({ ...form, emoji: e.target.value })} style={{ ...iStyle, width: 46 }} />
            <input type="number" value={form.reward_stars ?? 3} onChange={(e) => setForm({ ...form, reward_stars: Number(e.target.value) })} style={{ ...iStyle, width: 55 }} />
            <input type="number" value={form.sort_order ?? 10} onChange={(e) => setForm({ ...form, sort_order: Number(e.target.value) })} style={{ ...inputNumberStyle }} />
          </div>
        </div>
      </div>

      <div style={{ marginTop: 8 }}>
        <label style={{ fontSize: 11, fontWeight: 700, color: '#0369a1' }}>
          🔑 Trigger Keywords (Direct O(1) Call Router — comma separated, e.g. `lion, lion pic, jungle king`):
        </label>
        <input
          placeholder="lion, sher, jungle king..."
          value={form.trigger_keywords || ''}
          onChange={(e) => setForm({ ...form, trigger_keywords: e.target.value })}
          style={iStyle}
        />
      </div>

      <div style={{ marginTop: 8, display: 'flex', gap: 6, flexWrap: 'wrap', alignItems: 'center' }}>
        <span style={{ fontSize: 11, fontWeight: 700, color: '#475569' }}>Tags:</span>
        {(taxonomy.tags || []).map((t) => {
          const active = parsedTags.includes(t.id);
          return (
            <button
              key={t.id}
              type="button"
              onClick={() => toggleTag(t.id)}
              style={{
                padding: '3px 9px',
                borderRadius: 999,
                fontSize: 11,
                fontWeight: 600,
                cursor: 'pointer',
                border: `1px solid ${active ? '#2563eb' : '#cbd5e1'}`,
                background: active ? '#dbeafe' : '#fff',
                color: active ? '#1d4ed8' : '#475569',
              }}
            >
              #{t.label}
            </button>
          );
        })}
        <label style={{ marginLeft: 'auto', fontSize: 12, fontWeight: 600, display: 'inline-flex', alignItems: 'center', gap: 4 }}>
          <input type="checkbox" checked={form.is_active !== false} onChange={(e) => setForm({ ...form, is_active: e.target.checked })} /> Active
        </label>
      </div>
    </div>
  );
}

export function StudyPageShell({ title, subtitle, taxonomy, filters, setFilters, groupBy, setGroupBy, onAddNew, onRefresh, loading, children }) {
  return (
    <div style={{ background: '#fff', borderRadius: 12, border: '1px solid #e2e8f0', padding: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10, marginBottom: 14 }}>
        <div>
          <h3 style={{ margin: 0, fontSize: 17, fontWeight: 800, color: '#0f172a' }}>{title}</h3>
          {subtitle && <div style={{ fontSize: 12.5, color: '#64748b', marginTop: 2 }}>{subtitle}</div>}
        </div>
        <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
          <button type="button" onClick={() => setGroupBy(!groupBy)} style={{ padding: '7px 12px', borderRadius: 8, border: '1px solid #cbd5e1', background: groupBy ? '#eff6ff' : '#fff', color: groupBy ? '#1d4ed8' : '#334155', fontSize: 12.5, fontWeight: 600, cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: 5 }}>
            <Layers size={14} /> {groupBy ? 'Grouped View' : 'Flat Grid'}
          </button>
          <button type="button" onClick={onRefresh} style={{ padding: '7px 10px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>
            <RefreshCw size={14} className={loading ? 'spin' : ''} />
          </button>
          {onAddNew && (
            <button type="button" onClick={onAddNew} style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '8px 14px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontSize: 13, fontWeight: 700, cursor: 'pointer' }}>
              <Plus size={15} /> Add New
            </button>
          )}
        </div>
      </div>

      {/* Unified Single-Row Multi-Filter Bar */}
      <div style={{ display: 'grid', gridTemplateColumns: 'minmax(170px, 1.5fr) repeat(5, minmax(105px, 1fr))', gap: 8, alignItems: 'center', marginBottom: 14, padding: 10, background: '#f8fafc', borderRadius: 10, border: '1px solid #e2e8f0', overflowX: 'auto' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 5, background: '#fff', border: '1px solid #cbd5e1', borderRadius: 8, padding: '5px 9px', minWidth: 150 }}>
          <Search size={14} color="#64748b" />
          <input placeholder="Search title / group..." value={filters.q || ''} onChange={(e) => setFilters({ ...filters, q: e.target.value })} style={{ border: 'none', outline: 'none', fontSize: 12, width: '100%' }} />
        </div>
        <select value={filters.subject_id || ''} onChange={(e) => setFilters({ ...filters, subject_id: e.target.value })} style={{ padding: '6px 8px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12, width: '100%', background: '#fff' }}>
          <option value="">All Subjects</option>
          {(taxonomy.subjects || []).map((s) => <option key={s.id} value={s.id}>{s.name_en}</option>)}
        </select>
        <select value={filters.category_id || ''} onChange={(e) => setFilters({ ...filters, category_id: e.target.value })} style={{ padding: '6px 8px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12, width: '100%', background: '#fff' }}>
          <option value="">All Categories</option>
          {(taxonomy.categories || []).map((c) => <option key={c.id} value={c.id}>{c.name_en}</option>)}
        </select>
        <select value={filters.age_group_id || ''} onChange={(e) => setFilters({ ...filters, age_group_id: e.target.value })} style={{ padding: '6px 8px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12, width: '100%', background: '#fff' }}>
          <option value="">All Ages/Classes</option>
          {(taxonomy.age_groups || []).map((a) => <option key={a.id} value={a.id}>{a.class_label}</option>)}
        </select>
        <select value={filters.difficulty || ''} onChange={(e) => setFilters({ ...filters, difficulty: e.target.value })} style={{ padding: '6px 8px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12, width: '100%', background: '#fff' }}>
          <option value="">All Difficulties</option>
          {(taxonomy.difficulties || []).map((d) => <option key={d.code} value={d.code}>{d.label}</option>)}
        </select>
        <select value={filters.language_code || ''} onChange={(e) => setFilters({ ...filters, language_code: e.target.value })} style={{ padding: '6px 8px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12, width: '100%', background: '#fff' }}>
          <option value="">All Languages</option>
          {(taxonomy.languages || []).map((l) => <option key={l.code} value={l.code}>{l.name}</option>)}
        </select>
      </div>

      {children}
    </div>
  );
}

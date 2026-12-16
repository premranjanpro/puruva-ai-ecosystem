import React, { useState, useEffect } from 'react';
import { Plus, Save, Trash2, CheckCircle2, XCircle, RefreshCw, Edit3, Eye, Layers } from 'lucide-react';
import KidsModal from './KidsModal';

const CATEGORIES = [
  'Weekdays', 'Months', 'Clock & Time',
  'Animals', 'Birds', 'Plants', 'Flowers', 'Vegetables', 'Fruits',
  'India Places', 'Vehicles', 'Mammals', 'Water Animals',
  'Alphabet', 'Hindi', 'Math', 'Science', 'Stories', 'GK', 'Puzzles', 'Nature',
];
const DIFFICULTIES = ['Easy', 'Medium', 'Hard'];
const LANGUAGES = [
  { value: 'hindi', label: 'Hindi' },
  { value: 'english', label: 'English' },
  { value: 'hinglish', label: 'Hinglish' },
];
const PRESET_TAGS = [
  'weekdays', 'months', 'clock_time', 'watch_parts', 'am_pm', 'hindi_english',
  'animals', 'birds', 'plants', 'flowers', 'vegetables', 'fruits',
  'india_places', 'vehicles', 'mammals', 'water_animals',
  'jungle', 'space', 'math', 'phonics', 'varnamala', 'science',
  'mystery', 'bedtime', 'daily_quest', 'colors', 'series_first', 'random_after',
];
const AI_PERSONA_TONES = [
  'Playful Phonics Teacher',
  'Warm Hindi Didi Teacher',
  'Energetic Number Coach',
  'Expressive Moral Storyteller',
  'Playful Puzzle Guide',
  'Smart Quiz Master',
  'Curious Jungle Explorer',
];

const inputStyle = {
  padding: '8px 10px',
  borderRadius: '8px',
  border: '1px solid #cbd5e1',
  background: '#ffffff',
  color: '#0f172a',
  fontSize: '12.5px',
  boxSizing: 'border-box',
};

const stepLabelStyle = {
  display: 'block',
  fontSize: '11px',
  fontWeight: 700,
  color: '#2563eb',
  marginBottom: '4px',
  textTransform: 'uppercase',
  letterSpacing: '0.4px',
};

export default function KidsResourceManager({ activeTypes, heading, icon, onVersionChange, ageGroups = [], onAgeGroupsChanged }) {
  const [resources, setResources] = useState([]);
  const [loading, setLoading] = useState(false);
  const [filterAgeGroup, setFilterAgeGroup] = useState('');
  const [filterLanguage, setFilterLanguage] = useState('');
  const [filterCategory, setFilterCategory] = useState('');
  const [filterDifficulty, setFilterDifficulty] = useState('');
  const [searchText, setSearchText] = useState('');

  const [editing, setEditing] = useState(null);
  const [draggedId, setDraggedId] = useState(null);
  const [viewing, setViewing] = useState(null);
  const [usageModal, setUsageModal] = useState(null);

  const openUsageModal = async (item) => {
    setUsageModal({ item, loading: true, counts: null, recent: [] });
    try {
      const res = await fetch(`/api/kids/study-usage/item/${encodeURIComponent(item.id)}`);
      const data = await res.json();
      setUsageModal({ item, loading: false, counts: data.counts || {}, recent: data.recent || [] });
    } catch {
      setUsageModal({ item, loading: false, counts: {}, recent: [] });
    }
  };
  const [showAgeModal, setShowAgeModal] = useState(false);
  const [newAge, setNewAge] = useState({ label: '', classLabel: '', ageMin: 3, ageMax: 6 });

  const [saving, setSaving] = useState(false);
  const [statusMsg, setStatusMsg] = useState('');
  const [groupByMode, setGroupByMode] = useState(true);
  const [collapsedGroups, setCollapsedGroups] = useState({});

  const loadResources = async () => {
    setLoading(true);
    try {
      const res = await fetch('/api/admin/kids/resources');
      if (res.ok) {
        const data = await res.json();
        setResources((data.resources || []).filter((r) => activeTypes.includes(r.resource_type)));
        if (onVersionChange && data.version) onVersionChange(data.version);
      }
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    setEditing(null);
    setViewing(null);
    loadResources();
  }, [activeTypes.join(',')]);

  const startNew = () => {
    const defaultAg = ageGroups[0] || { id: 'age_5_8', class_label: 'Class 1', age_min: 5, age_max: 8 };
    const t0 = activeTypes[0];
    const defaultCat = t0 === 'weekdays' ? 'Weekdays' : t0 === 'months' ? 'Months' : t0 === 'clock_time' ? 'Clock & Time' : t0 === 'story' ? 'Stories' : (t0 === 'puzzle' ? 'Puzzles' : 'GK');
    const defaultGKey = t0 === 'weekdays' ? 'weekdays_group' : t0 === 'months' ? 'months_group' : t0 === 'clock_time' ? 'clock_time_group' : '';
    const defaultGName = t0 === 'weekdays' ? 'Weekdays (सप्ताह के 7 दिन)' : t0 === 'months' ? 'Months (साल के 12 महीने)' : t0 === 'clock_time' ? 'Clock & Time (घड़ी और समय)' : '';
    setEditing({
      id: '',
      resource_type: t0,
      age_group_id: defaultAg.id,
      age_min: defaultAg.age_min,
      age_max: defaultAg.age_max,
      class_level: defaultAg.class_label || 'Class 1',
      language: 'hinglish',
      category: defaultCat,
      group_key: defaultGKey,
      group_name: defaultGName,
      difficulty: 'Easy',
      tags: '',
      title: '',
      prompt_text: '',
      options_list: ['Option A', 'Option B', 'Option C', 'Option D'],
      option_images_list: ['', '', '', ''],
      puzzle_mode: activeTypes[0] === 'puzzle' ? 'slide_order' : 'quiz',
      puzzle_rows: 2,
      puzzle_cols: 2,
      puzzle_slides: [
        { order: 1, label: 'Slide 1', image_url: '' },
        { order: 2, label: 'Slide 2', image_url: '' },
        { order: 3, label: 'Slide 3', image_url: '' },
        { order: 4, label: 'Slide 4', image_url: '' },
      ],
      accepted_text: '',
      correct_index: 0,
      hint_text: '',
      explanation: '',
      story_content: '',
      moral_text: '',
      image_url: '',
      emoji: activeTypes[0] === 'story' ? '📖' : (activeTypes[0] === 'mystery_box' ? '🎁' : (activeTypes[0] === 'puzzle' ? '🧩' : '❓')),
      reward_stars: 3,
      world_tag: 'general',
      sort_order: resources.length + 1,
      is_active: true,
    });
  };

  const startEdit = (item) => {
    let opts = [];
    let optImgs = [];
    let puzCfg = {};
    let screens = [];
    let acc = [];
    try { opts = JSON.parse(item.options_json || '[]'); } catch {}
    try { optImgs = JSON.parse(item.option_images_json || '[]'); } catch {}
    try { puzCfg = JSON.parse(item.puzzle_config_json || '{}'); } catch {}
    try { screens = JSON.parse(item.screens_json || '[]'); } catch {}
    try { acc = JSON.parse(item.accepted_answers_json || '[]'); } catch {}

    const normOpts = Array.isArray(opts) ? [...opts] : [];
    while (normOpts.length < 4) normOpts.push('');
    const normImgs = Array.isArray(optImgs) ? [...optImgs] : [];
    while (normImgs.length < 4) normImgs.push('');

    const rawSlides = Array.isArray(puzCfg.slides) ? puzCfg.slides : [];
    const normSlides = [0, 1, 2, 3].map((i) => ({
      order: i + 1,
      label: rawSlides[i]?.label || `Slide ${i + 1}`,
      image_url: rawSlides[i]?.image_url || '',
    }));

    setViewing(null);
    setEditing({
      ...item,
      age_group_id: item.age_group_id || '',
      group_key: item.group_key || '',
      group_name: item.group_name || '',
      tags: item.tags || '',
      raw_puzzle_config: puzCfg,
      options_list: normOpts.slice(0, 4),
      option_images_list: normImgs.slice(0, 4),
      puzzle_mode: puzCfg.mode || puzCfg.puzzle_mode || 'quiz',
      puzzle_rows: Number(puzCfg.rows) || 2,
      puzzle_cols: Number(puzCfg.cols) || 2,
      puzzle_slides: normSlides,
      screens_list: Array.isArray(screens) ? screens : [],
      accepted_text: Array.isArray(acc) ? acc.join(', ') : '',
    });
  };

  const handleAgeGroupSelect = (agId) => {
    const found = ageGroups.find((g) => g.id === agId);
    if (found) {
      setEditing({
        ...editing,
        age_group_id: found.id,
        age_min: found.age_min,
        age_max: found.age_max,
        class_level: found.class_label || editing.class_level,
      });
    } else {
      setEditing({ ...editing, age_group_id: agId });
    }
  };

  const toggleTagChip = (tag) => {
    const current = (editing.tags || '').split(',').map((s) => s.trim()).filter(Boolean);
    const exists = current.includes(tag);
    const next = exists ? current.filter((t) => t !== tag) : [...current, tag];
    setEditing({ ...editing, tags: next.join(', ') });
  };

  const handleSave = async (e) => {
    e.preventDefault();
    if (!editing) return;
    setSaving(true);
    setStatusMsg('');
    try {
      const optsArray = (editing.options_list || []).map((s) => (s || '').trim()).filter(Boolean);
      const optImgsRaw = (editing.option_images_list || []).map((s) => (s || '').trim());
      const hasAnyOptImg = optImgsRaw.some(Boolean);
      const optImgsArray = hasAnyOptImg ? optImgsRaw.slice(0, Math.max(optsArray.length, 4)) : [];
      const accArray = (editing.accepted_text || '').split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);

      const puzzleConfigObj = editing.resource_type === 'puzzle' && editing.puzzle_mode !== 'quiz'
        ? {
            ...(editing.raw_puzzle_config || {}),
            mode: editing.puzzle_mode,
            rows: Number(editing.puzzle_rows) || 2,
            cols: Number(editing.puzzle_cols) || 2,
            slides: editing.puzzle_mode === 'slide_order'
              ? (editing.puzzle_slides || []).map((sl, idx) => ({
                  order: idx + 1,
                  label: (sl.label || `Slide ${idx + 1}`).trim(),
                  image_url: (sl.image_url || '').trim(),
                })).filter((sl) => sl.image_url)
              : (editing.raw_puzzle_config?.slides || []),
          }
        : (editing.raw_puzzle_config || {});

      const payload = {
        id: editing.id || null,
        resourceType: editing.resource_type,
        ageGroupId: editing.age_group_id || '',
        ageMin: Number(editing.age_min) || 3,
        ageMax: Number(editing.age_max) || 12,
        classLevel: editing.class_level || 'Class 1',
        language: editing.language,
        category: editing.category,
        groupKey: editing.group_key || '',
        groupName: editing.group_name || '',
        difficulty: editing.difficulty,
        tags: editing.tags || '',
        aiPersonaHint: editing.ai_persona_hint || '',
        title: editing.title,
        promptText: editing.prompt_text,
        optionsJson: JSON.stringify(optsArray),
        optionImagesJson: JSON.stringify(optImgsArray),
        puzzleConfigJson: JSON.stringify(puzzleConfigObj),
        screensJson: JSON.stringify(editing.screens_list || []),
        acceptedAnswersJson: JSON.stringify(accArray),
        correctIndex: Number(editing.correct_index) || 0,
        hintText: editing.hint_text || '',
        explanation: editing.explanation || '',
        storyContent: editing.story_content || '',
        moralText: editing.moral_text || '',
        imageUrl: editing.image_url || '',
        emoji: editing.emoji || '🌟',
        rewardStars: Number(editing.reward_stars) || 3,
        worldTag: editing.world_tag || 'general',
        sortOrder: Number(editing.sort_order) || 1,
        isActive: Boolean(editing.is_active),
      };

      const res = await fetch('/api/admin/kids/resources', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        const data = await res.json();
        if (onVersionChange && data.version) onVersionChange(data.version);
        setStatusMsg(`Saved "${editing.title}" ✓`);
        setEditing(null);
        await loadResources();
      }
    } finally {
      setSaving(false);
    }
  };

  const saveAgeGroup = async (e) => {
    e.preventDefault();
    if (!newAge.label.trim()) return;
    const res = await fetch('/api/admin/kids/age-groups', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        label: newAge.label.trim(),
        classLabel: newAge.classLabel.trim(),
        ageMin: Number(newAge.ageMin) || 3,
        ageMax: Number(newAge.ageMax) || 12,
        sortOrder: ageGroups.length + 1,
        isActive: true,
      }),
    });
    if (res.ok) {
      setNewAge({ label: '', classLabel: '', ageMin: 3, ageMax: 6 });
      if (onAgeGroupsChanged) await onAgeGroupsChanged();
    }
  };

  const deleteAgeGroup = async (id) => {
    await fetch(`/api/admin/kids/age-groups/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (onAgeGroupsChanged) await onAgeGroupsChanged();
  };

  const toggleActive = async (item) => {
    const res = await fetch(`/api/admin/kids/resources/${encodeURIComponent(item.id)}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ isActive: !item.is_active }),
    });
    if (res.ok) {
      const data = await res.json();
      if (onVersionChange && data.version) onVersionChange(data.version);
      await loadResources();
    }
  };

  const handleDelete = async (id) => {
    const res = await fetch(`/api/admin/kids/resources/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (res.ok) {
      const data = await res.json();
      if (onVersionChange && data.version) onVersionChange(data.version);
      setStatusMsg('Deleted ✓');
      await loadResources();
    }
  };

  const filtered = resources.filter((r) => {
    if (filterAgeGroup && r.age_group_id !== filterAgeGroup && `${r.age_min}-${r.age_max}` !== filterAgeGroup) return false;
    if (filterLanguage && r.language !== filterLanguage) return false;
    if (filterCategory && r.category !== filterCategory) return false;
    if (filterDifficulty && r.difficulty !== filterDifficulty) return false;
    if (searchText) {
      const q = searchText.toLowerCase();
      return (
        (r.title || '').toLowerCase().includes(q) ||
        (r.prompt_text || '').toLowerCase().includes(q) ||
        (r.tags || '').toLowerCase().includes(q)
      );
    }
    return true;
  });

  const isStory = editing?.resource_type === 'story';

  return (
    <div style={{ background: '#ffffff', borderRadius: '12px', border: '1px solid #e2e8f0', padding: '20px', color: '#0f172a', boxShadow: '0 1px 3px rgba(15, 23, 42, 0.05)' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '16px' }}>
        <div>
          <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px', color: '#0f172a' }}>
            {icon}
            {heading} ({filtered.length})
          </h3>
          {statusMsg && <div style={{ color: '#059669', fontSize: '12px', fontWeight: 600, marginTop: '4px' }}>{statusMsg}</div>}
        </div>
        <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
          <button
            type="button"
            onClick={() => setGroupByMode((prev) => !prev)}
            style={{ ...inputStyle, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px', borderColor: groupByMode ? '#7c3aed' : '#cbd5e1', background: groupByMode ? '#f5f3ff' : '#ffffff', color: groupByMode ? '#6d28d9' : '#334155', fontWeight: 700 }}
          >
            {groupByMode ? '🗂️ Grouped View (On)' : '📄 Flat Table'}
          </button>
          <button onClick={() => setShowAgeModal(true)} style={{ ...inputStyle, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px', borderColor: '#2563eb', color: '#2563eb', fontWeight: 600 }}>
            <Layers size={13} /> Age Groups ({ageGroups.length})
          </button>
          <button onClick={startNew} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '7px 14px', borderRadius: '8px', fontSize: '12.5px' }}>
            <Plus size={14} /> Add New
          </button>
          <button onClick={loadResources} style={{ ...inputStyle, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}>
            <RefreshCw size={13} /> {loading ? '...' : 'Refresh'}
          </button>
        </div>
      </div>

      {/* Clean Ordered Filters: Age Group -> Language -> Category -> Difficulty -> Search (Single Row) */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(5, minmax(0, 1fr))', gap: '10px', alignItems: 'center', marginBottom: '16px', padding: '10px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
        <select value={filterAgeGroup} onChange={(e) => setFilterAgeGroup(e.target.value)} style={inputStyle}>
          <option value="">1. All Age Groups</option>
          {ageGroups.map((g) => <option key={g.id} value={g.id}>{g.label}</option>)}
        </select>
        <select value={filterLanguage} onChange={(e) => setFilterLanguage(e.target.value)} style={inputStyle}>
          <option value="">2. All Languages</option>
          {LANGUAGES.map((l) => <option key={l.value} value={l.value}>{l.label}</option>)}
        </select>
        <select value={filterCategory} onChange={(e) => setFilterCategory(e.target.value)} style={inputStyle}>
          <option value="">2b. All Categories</option>
          {CATEGORIES.map((c) => <option key={c} value={c}>{c}</option>)}
        </select>
        <select value={filterDifficulty} onChange={(e) => setFilterDifficulty(e.target.value)} style={inputStyle}>
          <option value="">3. All Difficulty</option>
          {DIFFICULTIES.map((d) => <option key={d} value={d}>{d}</option>)}
        </select>
        <input
          value={searchText}
          onChange={(e) => setSearchText(e.target.value)}
          placeholder="4. Search title or tag..."
          style={{ ...inputStyle, flex: 1, minWidth: '160px' }}
        />
      </div>

      <div style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px', color: '#1e293b' }}>
          <thead>
            <tr style={{ textAlign: 'left', color: '#475569', borderBottom: '1px solid #e2e8f0', background: '#f8fafc' }}>
              <th style={{ padding: '10px 8px', width: '90px' }}>Order</th>
              <th style={{ padding: '10px 8px' }}>Resource</th>
              <th style={{ padding: '10px 8px' }}>1. Age • 2. Lang/Cat • 3. Level</th>
              <th style={{ padding: '10px 8px' }}>4. Tags / Keywords</th>
              <th style={{ padding: '10px 8px' }}>Status</th>
              <th style={{ padding: '10px 8px' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {(() => {
              const renderRow = (item, idx) => (
              <tr
                key={item.id}
                draggable
                onDragStart={() => setDraggedId(item.id)}
                onDragOver={(e) => e.preventDefault()}
                onDrop={async () => {
                  if (!draggedId || draggedId === item.id) return;
                  const next = [...resources];
                  const fromIdx = next.findIndex((x) => x.id === draggedId);
                  const toIdx = next.findIndex((x) => x.id === item.id);
                  if (fromIdx < 0 || toIdx < 0) return;
                  const [moved] = next.splice(fromIdx, 1);
                  next.splice(toIdx, 0, moved);
                  setResources(next.map((x, i) => ({ ...x, sort_order: i + 1 })));
                  setDraggedId(null);
                  await fetch(`/api/admin/kids/resources/${moved.id}`, {
                    method: 'PUT',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ ...moved, sort_order: toIdx + 1 }),
                  }).catch(() => {});
                }}
                style={{ borderBottom: '1px solid #f1f5f9', opacity: item.is_active ? 1 : 0.55, cursor: 'grab' }}
              >
                <td style={{ padding: '10px 8px', whiteSpace: 'nowrap', color: '#64748b', fontWeight: 600 }}>
                  <span title="Drag to reorder" style={{ marginRight: '6px', cursor: 'grab' }}>⋮⋮</span>
                  #{item.sort_order ?? idx + 1}
                </td>
                <td style={{ padding: '10px 8px', maxWidth: '300px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                    {item.image_url ? (
                      <img src={item.image_url} alt={item.title} style={{ width: '34px', height: '34px', borderRadius: '8px', objectFit: 'cover' }} />
                    ) : (
                      <span style={{ fontSize: '20px' }}>{item.emoji || '🌟'}</span>
                    )}
                    <div>
                      <div style={{ fontWeight: 600, color: '#0f172a' }}>{item.title}</div>
                      <div style={{ fontSize: '11.5px', color: '#64748b', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', maxWidth: '240px' }}>
                        {item.prompt_text}
                      </div>
                    </div>
                  </div>
                </td>
                <td style={{ padding: '10px 8px', whiteSpace: 'nowrap' }}>
                  <span style={{ background: '#f1f5f9', color: '#334155', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{item.age_min}-{item.age_max} yrs ({item.class_level})</span>
                  <span style={{ background: '#eff6ff', color: '#1d4ed8', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{item.language} • {item.category}</span>
                  <span style={{ background: '#f5f3ff', color: '#6d28d9', padding: '2px 7px', borderRadius: '6px' }}>{item.difficulty}</span>
                </td>
                <td style={{ padding: '10px 8px', maxWidth: '180px', color: '#475569', fontSize: '11.5px' }}>
                  {item.tags || '—'}
                </td>
                <td style={{ padding: '10px 6px' }}>
                  <button onClick={() => toggleActive(item)} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: item.is_active ? 'rgba(16,185,129,0.18)' : 'rgba(239,68,68,0.18)', color: item.is_active ? '#34d399' : '#f87171' }}>
                    {item.is_active ? <CheckCircle2 size={12} /> : <XCircle size={12} />}
                    {item.is_active ? 'Active' : 'Hidden'}
                  </button>
                </td>
                <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                  <button onClick={() => setViewing(item)} title="View Details" style={{ ...inputStyle, padding: '4px 8px', marginRight: '5px', cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    <Eye size={12} /> View
                  </button>
                  <button onClick={() => openUsageModal(item)} title="Usage Logs (Last 20)" style={{ ...inputStyle, padding: '4px 8px', marginRight: '5px', cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px', color: '#4f46e5', fontWeight: 600 }}>
                    📊 Logs
                  </button>
                  <button onClick={() => startEdit(item)} title="Edit" style={{ ...inputStyle, padding: '4px 8px', marginRight: '5px', cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    <Edit3 size={12} /> Edit
                  </button>
                  <button onClick={() => handleDelete(item.id)} title="Delete" style={{ padding: '4px 8px', borderRadius: '6px', background: 'rgba(239,68,68,0.15)', color: '#f87171', border: '1px solid rgba(239,68,68,0.3)', cursor: 'pointer' }}>
                    <Trash2 size={12} />
                  </button>
                </td>
              </tr>
              );

              if (!groupByMode) {
                return filtered.map((item, idx) => renderRow(item, idx));
              }

              const groupsMap = {};
              filtered.forEach((item) => {
                const gLabel = (item.group_name || '').trim() || (item.category || 'General');
                if (!groupsMap[gLabel]) groupsMap[gLabel] = [];
                groupsMap[gLabel].push(item);
              });

              return Object.entries(groupsMap).map(([gLabel, gItems]) => {
                const isCollapsed = Boolean(collapsedGroups[gLabel]);
                const sortedGroup = [...gItems].sort((a, b) => (a.sort_order ?? 999) - (b.sort_order ?? 999));
                return (
                  <React.Fragment key={`grp_${gLabel}`}>
                    <tr
                      onClick={() => setCollapsedGroups((prev) => ({ ...prev, [gLabel]: !prev[gLabel] }))}
                      style={{ background: '#eef2ff', borderBottom: '1px solid #c7d2fe', cursor: 'pointer' }}
                    >
                      <td colSpan="6" style={{ padding: '9px 12px', fontWeight: 700, color: '#312e81', fontSize: '13px' }}>
                        <span style={{ marginRight: '8px' }}>{isCollapsed ? '▶' : '▼'}</span>
                        <span>{gLabel}</span>
                        <span style={{ marginLeft: '10px', background: '#c7d2fe', color: '#312e81', padding: '2px 8px', borderRadius: '999px', fontSize: '11px' }}>
                          {sortedGroup.length} items
                        </span>
                      </td>
                    </tr>
                    {!isCollapsed && sortedGroup.map((item, idx) => renderRow(item, idx))}
                  </React.Fragment>
                );
              });
            })()}
          </tbody>
        </table>
      </div>

      {/* ADD / EDIT MODAL */}
      <KidsModal
        open={Boolean(editing)}
        onClose={() => setEditing(null)}
        title={editing?.id ? `Edit Resource • ${editing.title}` : 'Add New Kids Resource'}
        subtitle="Step 1: Age Group → Step 2: Language & Category → Step 3: Difficulty → Step 4: Tags"
        width="760px"
      >
        {editing && (
          <form onSubmit={handleSave} style={{ display: 'grid', gap: '12px' }}>
            {/* Step 1: Age Group */}
            <div style={{ padding: '12px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
              <span style={stepLabelStyle}>Step 1 • Age Group &amp; Class</span>
              <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr 1fr', gap: '10px' }}>
                <select value={editing.age_group_id || ''} onChange={(e) => handleAgeGroupSelect(e.target.value)} style={inputStyle}>
                  <option value="">Custom Age Range</option>
                  {ageGroups.map((g) => (
                    <option key={g.id} value={g.id}>{g.label} ({g.class_label})</option>
                  ))}
                </select>
                <input type="number" min="3" max="12" value={editing.age_min} onChange={(e) => setEditing({ ...editing, age_min: e.target.value })} placeholder="Min Age" style={inputStyle} />
                <input type="number" min="3" max="14" value={editing.age_max} onChange={(e) => setEditing({ ...editing, age_max: e.target.value })} placeholder="Max Age" style={inputStyle} />
              </div>
            </div>

            {/* Step 2 & 3: Language, Category, Difficulty */}
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(160px, 1fr))', gap: '10px', padding: '12px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
              <div>
                <span style={stepLabelStyle}>Step 2a • Language</span>
                <select value={editing.language} onChange={(e) => setEditing({ ...editing, language: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                  {LANGUAGES.map((l) => <option key={l.value} value={l.value}>{l.label}</option>)}
                </select>
              </div>
              <div>
                <span style={stepLabelStyle}>Step 2b • Category</span>
                <select value={editing.category} onChange={(e) => setEditing({ ...editing, category: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                  {CATEGORIES.map((c) => <option key={c} value={c}>{c}</option>)}
                </select>
              </div>
              <div>
                <span style={stepLabelStyle}>Step 3 • Difficulty</span>
                <select value={editing.difficulty} onChange={(e) => setEditing({ ...editing, difficulty: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                  {DIFFICULTIES.map((d) => <option key={d} value={d}>{d}</option>)}
                </select>
              </div>
              <div>
                <span style={stepLabelStyle}>Group Key</span>
                <input value={editing.group_key || ''} onChange={(e) => setEditing({ ...editing, group_key: e.target.value })} placeholder="e.g. weekdays_group" style={{ ...inputStyle, width: '100%' }} />
              </div>
              <div>
                <span style={stepLabelStyle}>Group Name</span>
                <input value={editing.group_name || ''} onChange={(e) => setEditing({ ...editing, group_name: e.target.value })} placeholder="e.g. Weekdays (सप्ताह के 7 दिन)" style={{ ...inputStyle, width: '100%' }} />
              </div>
              {activeTypes.length > 1 && (
                <div>
                  <span style={stepLabelStyle}>Resource Type</span>
                  <select value={editing.resource_type} onChange={(e) => setEditing({ ...editing, resource_type: e.target.value })} style={{ ...inputStyle, width: '100%' }}>
                    {activeTypes.map((t) => <option key={t} value={t}>{t}</option>)}
                  </select>
                </div>
              )}
            </div>

            {/* Step 4: Tags */}
            <div style={{ padding: '12px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
              <span style={stepLabelStyle}>Step 4 • Tags (Where this resource routes)</span>
              <input value={editing.tags || ''} onChange={(e) => setEditing({ ...editing, tags: e.target.value })} placeholder="Comma-separated tags (e.g. animals, jungle, daily_quest)" style={{ ...inputStyle, width: '100%', marginBottom: '8px' }} />
              <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                {PRESET_TAGS.map((tag) => {
                  const active = (editing.tags || '').split(',').map((s) => s.trim()).includes(tag);
                  return (
                    <button
                      type="button"
                      key={tag}
                      onClick={() => toggleTagChip(tag)}
                      style={{
                        padding: '3px 8px',
                        borderRadius: '999px',
                        fontSize: '11px',
                        cursor: 'pointer',
                        border: `1px solid ${active ? '#2563eb' : '#cbd5e1'}`,
                        background: active ? '#eff6ff' : '#ffffff',
                        color: active ? '#1d4ed8' : '#475569',
                      }}
                    >
                      #{tag}
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Step 5: Content + AI Persona Tone */}
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px', alignItems: 'center' }}>
              <div>
                <span style={stepLabelStyle}>AI Persona Tone (Unified Puruva AI)</span>
                <select
                  value={editing.ai_persona_hint || ''}
                  onChange={(e) => setEditing({ ...editing, ai_persona_hint: e.target.value })}
                  style={{ ...inputStyle, width: '100%' }}
                >
                  <option value="">Default Puruva Companion</option>
                  {AI_PERSONA_TONES.map((tone) => (
                    <option key={tone} value={tone}>{tone}</option>
                  ))}
                </select>
              </div>
              <div>
                <span style={stepLabelStyle}>Resource Type</span>
                <select
                  value={editing.resource_type}
                  onChange={(e) => setEditing({ ...editing, resource_type: e.target.value })}
                  style={{ ...inputStyle, width: '100%' }}
                >
                  {activeTypes.map((t) => (
                    <option key={t} value={t}>{t.toUpperCase()}</option>
                  ))}
                </select>
              </div>
            </div>

            <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr 70px 70px', gap: '10px' }}>
              <input required value={editing.title} onChange={(e) => setEditing({ ...editing, title: e.target.value })} placeholder="Title" style={inputStyle} />
              <input value={editing.image_url || ''} onChange={(e) => setEditing({ ...editing, image_url: e.target.value })} placeholder="Image URL (optional)" style={inputStyle} />
              <input value={editing.emoji} onChange={(e) => setEditing({ ...editing, emoji: e.target.value })} placeholder="🌟" style={{ ...inputStyle, textAlign: 'center' }} />
              <input type="number" min="1" max="20" value={editing.reward_stars} onChange={(e) => setEditing({ ...editing, reward_stars: e.target.value })} title="Stars" style={inputStyle} />
            </div>

            <textarea
              rows={2}
              required
              value={editing.prompt_text}
              onChange={(e) => setEditing({ ...editing, prompt_text: e.target.value })}
              placeholder={isStory ? 'Story summary...' : 'Question / Puzzle / Mystery prompt...'}
              style={{ ...inputStyle, width: '100%', fontFamily: 'inherit' }}
            />

            {!isStory ? (
              <div style={{ display: 'grid', gap: '10px' }}>
                {editing.resource_type === 'puzzle' && (
                  <div style={{ padding: '12px', background: '#eff6ff', borderRadius: '10px', border: '1px solid #bfdbfe', display: 'grid', gap: '10px' }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '8px' }}>
                      <span style={{ ...stepLabelStyle, marginBottom: 0 }}>Puzzle Builder Mode</span>
                      <select
                        value={editing.puzzle_mode || 'quiz'}
                        onChange={(e) => setEditing({ ...editing, puzzle_mode: e.target.value })}
                        style={inputStyle}
                      >
                        <option value="slide_order">4-Slide Sequence Order Puzzle (4 Separate Images)</option>
                        <option value="jigsaw_grid">Photo Slice Jigsaw (Auto-Slice Main Image)</option>
                        <option value="quiz">Question / Riddle Puzzle (4 Options)</option>
                      </select>
                    </div>

                    {editing.puzzle_mode === 'jigsaw_grid' && (
                      <div style={{ display: 'flex', gap: '10px', alignItems: 'center' }}>
                        <label style={{ fontSize: '12px', fontWeight: 600 }}>Grid Size:</label>
                        <select
                          value={`${editing.puzzle_rows || 2}x${editing.puzzle_cols || 2}`}
                          onChange={(e) => {
                            const [r, c] = e.target.value.split('x').map(Number);
                            setEditing({ ...editing, puzzle_rows: r, puzzle_cols: c });
                          }}
                          style={inputStyle}
                        >
                          <option value="2x2">2 × 2 (4 Pieces — Easy)</option>
                          <option value="3x2">3 × 2 (6 Pieces — Medium)</option>
                        </select>
                        {editing.image_url && (
                          <img src={editing.image_url} alt="Jigsaw Preview" style={{ width: 52, height: 52, borderRadius: 8, objectFit: 'cover', border: '1px solid #93c5fd' }} />
                        )}
                      </div>
                    )}

                    {editing.puzzle_mode === 'slide_order' && (
                      <div style={{ display: 'grid', gap: '8px' }}>
                        <div style={{ fontSize: '11.5px', color: '#1e40af', fontWeight: 600 }}>
                          Add 4 distinct images in the CORRECT order (1 → 2 → 3 → 4). App will shuffle them for the child to arrange!
                        </div>
                        {(editing.puzzle_slides || []).map((sl, idx) => (
                          <div key={idx} style={{ display: 'grid', gridTemplateColumns: '64px 1fr 1.6fr 44px', gap: '8px', alignItems: 'center' }}>
                            <span style={{ fontSize: '12px', fontWeight: 700, color: '#2563eb' }}>Slide #{idx + 1}</span>
                            <input
                              value={sl.label}
                              onChange={(e) => {
                                const next = [...editing.puzzle_slides];
                                next[idx] = { ...next[idx], label: e.target.value };
                                setEditing({ ...editing, puzzle_slides: next });
                              }}
                              placeholder={`Slide ${idx + 1} title`}
                              style={inputStyle}
                            />
                            <input
                              value={sl.image_url}
                              onChange={(e) => {
                                const next = [...editing.puzzle_slides];
                                next[idx] = { ...next[idx], image_url: e.target.value };
                                setEditing({ ...editing, puzzle_slides: next });
                              }}
                              placeholder={`Slide ${idx + 1} Image URL (https://...)`}
                              style={inputStyle}
                            />
                            {sl.image_url ? (
                              <img src={sl.image_url} alt={`Slide ${idx + 1}`} style={{ width: 40, height: 40, borderRadius: 6, objectFit: 'cover', border: '1px solid #cbd5e1' }} />
                            ) : (
                              <div style={{ width: 40, height: 40, borderRadius: 6, background: '#e2e8f0', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 12 }}>🖼️</div>
                            )}
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                )}

                {(editing.resource_type !== 'puzzle' || editing.puzzle_mode === 'quiz') && (
                  <div style={{ padding: '12px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0', display: 'grid', gap: '8px' }}>
                    <span style={stepLabelStyle}>4 Options • Mark Exact Correct Answer & Set Distinct Image Per Option</span>
                    {[0, 1, 2, 3].map((idx) => {
                      const optVal = (editing.options_list || [])[idx] || '';
                      const imgVal = (editing.option_images_list || [])[idx] || '';
                      const isCorrect = Number(editing.correct_index) === idx;
                      return (
                        <div key={idx} style={{ display: 'grid', gridTemplateColumns: '86px 1fr 1.5fr 44px', gap: '8px', alignItems: 'center', padding: '6px', borderRadius: '8px', background: isCorrect ? '#ecfdf5' : '#ffffff', border: `1px solid ${isCorrect ? '#10b981' : '#e2e8f0'}` }}>
                          <label style={{ display: 'flex', alignItems: 'center', gap: '5px', fontSize: '11.5px', fontWeight: 700, color: isCorrect ? '#047857' : '#475569', cursor: 'pointer' }}>
                            <input
                              type="radio"
                              name="correct_option_radio"
                              checked={isCorrect}
                              onChange={() => setEditing({ ...editing, correct_index: idx })}
                            />
                            {isCorrect ? 'Correct ✓' : `Opt ${String.fromCharCode(65 + idx)}`}
                          </label>
                          <input
                            value={optVal}
                            onChange={(e) => {
                              const next = [...(editing.options_list || ['', '', '', ''])];
                              next[idx] = e.target.value;
                              setEditing({ ...editing, options_list: next });
                            }}
                            placeholder={`Option ${String.fromCharCode(65 + idx)} label`}
                            style={inputStyle}
                          />
                          <input
                            value={imgVal}
                            onChange={(e) => {
                              const next = [...(editing.option_images_list || ['', '', '', ''])];
                              next[idx] = e.target.value;
                              setEditing({ ...editing, option_images_list: next });
                            }}
                            placeholder={`Option ${String.fromCharCode(65 + idx)} Image URL (distinct)`}
                            style={inputStyle}
                          />
                          {imgVal ? (
                            <img src={imgVal} alt={`Opt ${idx + 1}`} style={{ width: 40, height: 40, borderRadius: 6, objectFit: 'cover', border: '1px solid #cbd5e1' }} />
                          ) : (
                            <div style={{ width: 40, height: 40, borderRadius: 6, background: '#f1f5f9', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 12 }}>🖼️</div>
                          )}
                        </div>
                      );
                    })}
                    <input value={editing.accepted_text} onChange={(e) => setEditing({ ...editing, accepted_text: e.target.value })} placeholder="Accepted voice/typed answers (comma separated, e.g. lion, sher)" style={{ ...inputStyle, width: '100%' }} />
                  </div>
                )}
              </div>
            ) : (
              <div style={{ display: 'grid', gap: '10px' }}>
                <textarea rows={3} value={editing.story_content} onChange={(e) => setEditing({ ...editing, story_content: e.target.value })} placeholder="Full Story summary..." style={{ ...inputStyle, width: '100%', fontFamily: 'inherit' }} />
                <input value={editing.moral_text} onChange={(e) => setEditing({ ...editing, moral_text: e.target.value })} placeholder="Moral of the story (shown on last screen)..." style={inputStyle} />
                <div style={{ padding: '10px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0', display: 'grid', gap: '8px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span style={{ ...stepLabelStyle, marginBottom: 0 }}>🎬 Cinematic Storyboard ({(editing.screens_list || []).length} Screens • Motion: Zoom / Slide / Fixed / GIF)</span>
                    <button
                      type="button"
                      onClick={() => {
                        const list = [...(editing.screens_list || [])];
                        list.push({ screen: list.length + 1, title: `Scene ${list.length + 1}`, text: '', image_url: editing.image_url || '', motion: 'zoom_in', is_moral: false });
                        setEditing({ ...editing, screens_list: list });
                      }}
                      style={{ ...inputStyle, cursor: 'pointer', fontSize: '11px', fontWeight: 700, color: '#2563eb' }}
                    >
                      + Add Screen
                    </button>
                  </div>
                  <div style={{ maxHeight: '240px', overflowY: 'auto', display: 'grid', gap: '6px' }}>
                    {(editing.screens_list || []).map((sc, idx) => (
                      <div key={idx} style={{ display: 'grid', gridTemplateColumns: '42px 1fr 1.2fr 105px', gap: '6px', alignItems: 'center', padding: '6px', background: sc.is_moral ? '#fffbeb' : '#ffffff', borderRadius: '8px', border: '1px solid #e2e8f0' }}>
                        {sc.image_url ? (
                          <img src={sc.image_url} alt={`S${idx + 1}`} style={{ width: 38, height: 38, borderRadius: 6, objectFit: 'cover' }} />
                        ) : (
                          <div style={{ width: 38, height: 38, borderRadius: 6, background: '#e2e8f0', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 11 }}>{idx + 1}</div>
                        )}
                        <input
                          value={sc.text || ''}
                          onChange={(e) => {
                            const next = [...editing.screens_list];
                            next[idx] = { ...next[idx], text: e.target.value };
                            setEditing({ ...editing, screens_list: next });
                          }}
                          placeholder={`Screen ${idx + 1} narration`}
                          style={inputStyle}
                        />
                        <input
                          value={sc.image_url || ''}
                          onChange={(e) => {
                            const next = [...editing.screens_list];
                            next[idx] = { ...next[idx], image_url: e.target.value };
                            setEditing({ ...editing, screens_list: next });
                          }}
                          placeholder="Image / GIF URL"
                          style={inputStyle}
                        />
                        <select
                          value={sc.motion || 'zoom_in'}
                          onChange={(e) => {
                            const next = [...editing.screens_list];
                            next[idx] = { ...next[idx], motion: e.target.value };
                            setEditing({ ...editing, screens_list: next });
                          }}
                          style={inputStyle}
                        >
                          <option value="zoom_in">Zoom In</option>
                          <option value="zoom_out">Zoom Out</option>
                          <option value="slide_left">Slide Left</option>
                          <option value="slide_right">Slide Right</option>
                          <option value="fixed">Fixed</option>
                          <option value="gif">GIF</option>
                        </select>
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            )}

            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
              <input value={editing.hint_text || ''} onChange={(e) => setEditing({ ...editing, hint_text: e.target.value })} placeholder="Hint text" style={inputStyle} />
              <input value={editing.explanation || ''} onChange={(e) => setEditing({ ...editing, explanation: e.target.value })} placeholder="Explanation / Celebration" style={inputStyle} />
            </div>

            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '6px' }}>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px', cursor: 'pointer' }}>
                <input type="checkbox" checked={Boolean(editing.is_active)} onChange={(e) => setEditing({ ...editing, is_active: e.target.checked })} />
                Active in App
              </label>
              <div style={{ display: 'flex', gap: '10px' }}>
                <button type="button" onClick={() => setEditing(null)} style={{ ...inputStyle, cursor: 'pointer', padding: '8px 16px' }}>Cancel</button>
                <button type="submit" disabled={saving} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '8px 18px', borderRadius: '8px', fontSize: '13px' }}>
                  <Save size={14} /> {saving ? 'Saving...' : 'Save Resource'}
                </button>
              </div>
            </div>
          </form>
        )}
      </KidsModal>

      {/* VIEW MODAL */}
      <KidsModal
        open={Boolean(viewing)}
        onClose={() => setViewing(null)}
        title={viewing ? `${viewing.emoji || '🌟'} ${viewing.title}` : ''}
        subtitle={viewing ? `${viewing.category} • ${viewing.language} • ${viewing.difficulty} • Age ${viewing.age_min}-${viewing.age_max} yrs (${viewing.class_level})` : ''}
        width="640px"
      >
        {viewing && (
          <div style={{ display: 'grid', gap: '12px', fontSize: '13px', color: '#0f172a' }}>
            {viewing.image_url && (
              <img src={viewing.image_url} alt={viewing.title} style={{ maxHeight: '180px', borderRadius: '10px', objectFit: 'cover' }} />
            )}
            <div style={{ background: '#f8fafc', padding: '12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
              <strong style={{ color: '#2563eb' }}>Prompt / Question:</strong>
              <div style={{ marginTop: '4px', lineHeight: 1.5 }}>{viewing.prompt_text}</div>
            </div>
            {viewing.story_content && (
              <div style={{ background: '#f8fafc', padding: '12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
                <strong style={{ color: '#059669' }}>Story Content:</strong>
                <div style={{ marginTop: '4px', lineHeight: 1.55 }}>{viewing.story_content}</div>
                {viewing.moral_text && <div style={{ marginTop: '8px', color: '#d97706', fontWeight: 600 }}>Moral: {viewing.moral_text}</div>}
              </div>
            )}
            {(() => {
              let scs = [];
              try { scs = JSON.parse(viewing.screens_json || '[]'); } catch {}
              if (!Array.isArray(scs) || scs.length <= 1) return null;
              return (
                <div style={{ background: '#f8fafc', padding: '10px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
                  <strong style={{ color: '#2563eb', fontSize: '12px' }}>🎬 Storyboard ({scs.length} Animated Screens):</strong>
                  <div style={{ display: 'grid', gridTemplateColumns: 'repeat(2, 1fr)', gap: '8px', marginTop: '8px', maxHeight: '260px', overflowY: 'auto' }}>
                    {scs.map((s, idx) => (
                      <div key={idx} style={{ display: 'flex', gap: '8px', padding: '6px', background: s.is_moral ? '#fffbeb' : '#ffffff', borderRadius: '8px', border: `1px solid ${s.is_moral ? '#f59e0b' : '#e2e8f0'}` }}>
                        {s.image_url && <img src={s.image_url} alt={`S${idx + 1}`} style={{ width: 52, height: 52, borderRadius: 6, objectFit: 'cover', flexShrink: 0 }} />}
                        <div style={{ fontSize: '11px', lineHeight: 1.35, minWidth: 0 }}>
                          <div style={{ fontWeight: 700, color: s.is_moral ? '#b45309' : '#0f172a' }}>
                            #{idx + 1} {s.motion ? `• ${s.motion}` : ''}
                          </div>
                          <div style={{ color: '#475569', overflow: 'hidden', display: '-webkit-box', WebkitLineClamp: 2, WebkitBoxOrient: 'vertical' }}>{s.text}</div>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              );
            })()}
            <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap' }}>
              <span style={{ background: '#f1f5f9', padding: '4px 10px', borderRadius: '8px' }}>Tags: {viewing.tags || 'none'}</span>
              <span style={{ background: '#f1f5f9', padding: '4px 10px', borderRadius: '8px' }}>Reward: ⭐ {viewing.reward_stars}</span>
              <span style={{ background: '#f1f5f9', padding: '4px 10px', borderRadius: '8px' }}>Options: {viewing.options_json}</span>
            </div>
            {(() => {
              let optImgs = [];
              let opts = [];
              try { optImgs = JSON.parse(viewing.option_images_json || '[]'); } catch {}
              try { opts = JSON.parse(viewing.options_json || '[]'); } catch {}
              if (!Array.isArray(optImgs) || optImgs.filter(Boolean).length === 0) return null;
              return (
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(120px, 1fr))', gap: '10px', marginTop: '4px' }}>
                  {optImgs.map((img, i) => img ? (
                    <div key={i} style={{ background: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: '8px', padding: '6px', textAlign: 'center' }}>
                      <img src={img} alt={opts[i] || `Option ${i + 1}`} style={{ width: '100%', height: '90px', objectFit: 'cover', borderRadius: '6px' }} />
                      <div style={{ fontSize: '11.5px', fontWeight: 600, color: '#334155', marginTop: '4px' }}>{opts[i] || `Option ${i + 1}`}</div>
                    </div>
                  ) : null)}
                </div>
              );
            })()}
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '8px' }}>
              <button onClick={() => setViewing(null)} style={{ ...inputStyle, cursor: 'pointer', padding: '8px 14px' }}>Close</button>
              <button onClick={() => startEdit(viewing)} className="btn-primary" style={{ padding: '8px 16px', borderRadius: '8px', display: 'flex', alignItems: 'center', gap: '5px' }}>
                <Edit3 size={13} /> Edit Resource
              </button>
            </div>
          </div>
        )}
      </KidsModal>

      {/* MANAGE AGE GROUPS MODAL */}
      <KidsModal open={showAgeModal} onClose={() => setShowAgeModal(false)} title="Manage Kids Age Groups" subtitle="Create Age Groups used across Questions, Puzzles, Stories, and Live Calling" width="600px">
        <form onSubmit={saveAgeGroup} style={{ display: 'grid', gridTemplateColumns: '2fr 1fr 70px 70px auto', gap: '8px', marginBottom: '16px' }}>
          <input required value={newAge.label} onChange={(e) => setNewAge({ ...newAge, label: e.target.value })} placeholder="Label (e.g. 5-8 yrs Juniors)" style={inputStyle} />
          <input value={newAge.classLabel} onChange={(e) => setNewAge({ ...newAge, classLabel: e.target.value })} placeholder="Class (e.g. Class 1-2)" style={inputStyle} />
          <input type="number" min="3" max="12" value={newAge.ageMin} onChange={(e) => setNewAge({ ...newAge, ageMin: e.target.value })} style={inputStyle} />
          <input type="number" min="3" max="15" value={newAge.ageMax} onChange={(e) => setNewAge({ ...newAge, ageMax: e.target.value })} style={inputStyle} />
          <button type="submit" className="btn-primary" style={{ padding: '8px 12px', borderRadius: '8px' }}>Add</button>
        </form>
        <div style={{ display: 'grid', gap: '8px' }}>
          {ageGroups.map((g) => (
            <div key={g.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '10px 12px', background: '#f8fafc', borderRadius: '8px', border: '1px solid #e2e8f0' }}>
              <div>
                <strong>{g.label}</strong> <span style={{ color: '#64748b', fontSize: '12px' }}>• {g.class_label} ({g.age_min}-{g.age_max} yrs)</span>
              </div>
              <button onClick={() => deleteAgeGroup(g.id)} style={{ padding: '4px 8px', borderRadius: '6px', background: 'rgba(239,68,68,0.15)', color: '#f87171', border: '1px solid rgba(239,68,68,0.3)', cursor: 'pointer' }}>
                <Trash2 size={12} />
              </button>
            </div>
          ))}
        </div>
      </KidsModal>

      {usageModal && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.55)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 1100, padding: '16px' }}>
          <div style={{ background: '#fff', borderRadius: '12px', maxWidth: '760px', width: '100%', maxHeight: '85vh', overflowY: 'auto', padding: '20px', boxShadow: '0 20px 40px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
              <h3 style={{ margin: 0, fontSize: '17px' }}>📊 Usage Logs — {usageModal.item?.title || usageModal.item?.id} (Last 20)</h3>
              <button onClick={() => setUsageModal(null)} style={{ border: 'none', background: 'transparent', fontSize: '18px', cursor: 'pointer' }}>✖</button>
            </div>
            {usageModal.loading ? (
              <div style={{ padding: '20px', textAlign: 'center', color: '#64748b' }}>Loading usage logs...</div>
            ) : (
              <>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: '8px', marginBottom: '14px' }}>
                  <div style={{ background: '#ede9fe', padding: '10px', borderRadius: '8px' }}>
                    <div style={{ fontSize: '11px', color: '#5b21b6' }}>🤖 AI Suggested</div>
                    <div style={{ fontSize: '20px', fontWeight: 700, color: '#5b21b6' }}>{usageModal.counts?.aiSuggestedCount || 0}</div>
                  </div>
                  <div style={{ background: '#e0f2fe', padding: '10px', borderRadius: '8px' }}>
                    <div style={{ fontSize: '11px', color: '#0369a1' }}>👆 User Manual</div>
                    <div style={{ fontSize: '20px', fontWeight: 700, color: '#0369a1' }}>{usageModal.counts?.userManualCount || 0}</div>
                  </div>
                  <div style={{ background: '#dcfce7', padding: '10px', borderRadius: '8px' }}>
                    <div style={{ fontSize: '11px', color: '#166534' }}>🎤 User Voice</div>
                    <div style={{ fontSize: '20px', fontWeight: 700, color: '#166534' }}>{usageModal.counts?.userVoiceCount || 0}</div>
                  </div>
                  <div style={{ background: '#f1f5f9', padding: '10px', borderRadius: '8px' }}>
                    <div style={{ fontSize: '11px', color: '#334155' }}>⏱️ Total Time</div>
                    <div style={{ fontSize: '20px', fontWeight: 700, color: '#0f172a' }}>{usageModal.counts?.totalDurationSeconds || 0}s</div>
                  </div>
                </div>
                <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px' }}>
                  <thead>
                    <tr style={{ background: '#f8fafc', textAlign: 'left', borderBottom: '1px solid #e2e8f0' }}>
                      <th style={{ padding: '8px' }}>User</th>
                      <th style={{ padding: '8px' }}>Source</th>
                      <th style={{ padding: '8px' }}>Question / Prompt</th>
                      <th style={{ padding: '8px' }}>Time</th>
                      <th style={{ padding: '8px' }}>When</th>
                    </tr>
                  </thead>
                  <tbody>
                    {usageModal.recent.length === 0 ? (
                      <tr><td colSpan={5} style={{ padding: '16px', textAlign: 'center', color: '#64748b' }}>No usage logs yet for this item.</td></tr>
                    ) : (
                      usageModal.recent.map((r) => (
                        <tr key={r.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                          <td style={{ padding: '8px', fontWeight: 600 }}>{r.userId}</td>
                          <td style={{ padding: '8px' }}>{r.triggerSource}</td>
                          <td style={{ padding: '8px' }}>{r.questionOrPrompt || '—'}</td>
                          <td style={{ padding: '8px' }}>{r.durationSeconds}s</td>
                          <td style={{ padding: '8px', color: '#64748b' }}>{new Date(r.createdAt).toLocaleString()}</td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
                <div style={{ marginTop: '14px', textAlign: 'right' }}>
                  <a href="#/puruva_kids/study_usage_reports" onClick={() => setUsageModal(null)} style={{ color: '#4f46e5', fontWeight: 600, textDecoration: 'none', fontSize: '13px' }}>
                    View Full Report (50 / Page) →
                  </a>
                </div>
              </>
            )}
          </div>
        </div>
      )}
    </div>
  );
}

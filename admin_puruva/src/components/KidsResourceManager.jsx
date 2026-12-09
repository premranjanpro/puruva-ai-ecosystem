import React, { useState, useEffect } from 'react';
import { Plus, Save, Trash2, CheckCircle2, XCircle, RefreshCw, Edit3, Eye, Layers } from 'lucide-react';
import KidsModal from './KidsModal';

const CATEGORIES = ['Alphabet', 'Math', 'Animals', 'Science', 'Stories', 'Hindi', 'GK', 'Puzzles', 'Nature'];
const DIFFICULTIES = ['Easy', 'Medium', 'Hard'];
const LANGUAGES = [
  { value: 'hindi', label: 'Hindi' },
  { value: 'english', label: 'English' },
  { value: 'hinglish', label: 'Hinglish' },
];
const PRESET_TAGS = ['animals', 'jungle', 'space', 'math', 'phonics', 'science', 'mystery', 'bedtime', 'daily_quest', 'colors'];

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
  const [viewing, setViewing] = useState(null);
  const [showAgeModal, setShowAgeModal] = useState(false);
  const [newAge, setNewAge] = useState({ label: '', classLabel: '', ageMin: 3, ageMax: 6 });

  const [saving, setSaving] = useState(false);
  const [statusMsg, setStatusMsg] = useState('');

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
    setEditing({
      id: '',
      resource_type: activeTypes[0],
      age_group_id: defaultAg.id,
      age_min: defaultAg.age_min,
      age_max: defaultAg.age_max,
      class_level: defaultAg.class_label || 'Class 1',
      language: 'hinglish',
      category: activeTypes[0] === 'story' ? 'Stories' : (activeTypes[0] === 'puzzle' ? 'Puzzles' : 'GK'),
      difficulty: 'Easy',
      tags: '',
      title: '',
      prompt_text: '',
      options_text: 'Option A, Option B, Option C, Option D',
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
    let acc = [];
    try { opts = JSON.parse(item.options_json || '[]'); } catch {}
    try { acc = JSON.parse(item.accepted_answers_json || '[]'); } catch {}
    setViewing(null);
    setEditing({
      ...item,
      age_group_id: item.age_group_id || '',
      tags: item.tags || '',
      options_text: Array.isArray(opts) ? opts.join(', ') : '',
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
      const optsArray = (editing.options_text || '').split(',').map((s) => s.trim()).filter(Boolean);
      const accArray = (editing.accepted_text || '').split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);

      const payload = {
        id: editing.id || null,
        resourceType: editing.resource_type,
        ageGroupId: editing.age_group_id || '',
        ageMin: Number(editing.age_min) || 3,
        ageMax: Number(editing.age_max) || 12,
        classLevel: editing.class_level || 'Class 1',
        language: editing.language,
        category: editing.category,
        difficulty: editing.difficulty,
        tags: editing.tags || '',
        title: editing.title,
        promptText: editing.prompt_text,
        optionsJson: JSON.stringify(optsArray),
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

      {/* Clean Ordered Filters: Age Group -> Language -> Category -> Difficulty -> Search */}
      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', marginBottom: '16px', padding: '10px', background: '#f8fafc', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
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
              <th style={{ padding: '10px 8px' }}>Resource</th>
              <th style={{ padding: '10px 8px' }}>1. Age • 2. Lang/Cat • 3. Level</th>
              <th style={{ padding: '10px 8px' }}>4. Tags</th>
              <th style={{ padding: '10px 8px' }}>Status</th>
              <th style={{ padding: '10px 8px' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((item) => (
              <tr key={item.id} style={{ borderBottom: '1px solid #f1f5f9', opacity: item.is_active ? 1 : 0.55 }}>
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
                  <button onClick={() => startEdit(item)} title="Edit" style={{ ...inputStyle, padding: '4px 8px', marginRight: '5px', cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    <Edit3 size={12} /> Edit
                  </button>
                  <button onClick={() => handleDelete(item.id)} title="Delete" style={{ padding: '4px 8px', borderRadius: '6px', background: 'rgba(239,68,68,0.15)', color: '#f87171', border: '1px solid rgba(239,68,68,0.3)', cursor: 'pointer' }}>
                    <Trash2 size={12} />
                  </button>
                </td>
              </tr>
            ))}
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

            {/* Step 5: Content */}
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
              <div style={{ display: 'grid', gridTemplateColumns: '2fr 100px 1fr', gap: '10px' }}>
                <input value={editing.options_text} onChange={(e) => setEditing({ ...editing, options_text: e.target.value })} placeholder="Options (comma separated)" style={inputStyle} />
                <input type="number" min="0" max="5" value={editing.correct_index} onChange={(e) => setEditing({ ...editing, correct_index: e.target.value })} title="Correct Option Index (0-based)" style={inputStyle} />
                <input value={editing.accepted_text} onChange={(e) => setEditing({ ...editing, accepted_text: e.target.value })} placeholder="Typed answers (comma sep)" style={inputStyle} />
              </div>
            ) : (
              <div style={{ display: 'grid', gap: '8px' }}>
                <textarea rows={4} value={editing.story_content} onChange={(e) => setEditing({ ...editing, story_content: e.target.value })} placeholder="Full Story text..." style={{ ...inputStyle, width: '100%', fontFamily: 'inherit' }} />
                <input value={editing.moral_text} onChange={(e) => setEditing({ ...editing, moral_text: e.target.value })} placeholder="Moral of the story..." style={inputStyle} />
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
            <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap' }}>
              <span style={{ background: '#f1f5f9', padding: '4px 10px', borderRadius: '8px' }}>Tags: {viewing.tags || 'none'}</span>
              <span style={{ background: '#f1f5f9', padding: '4px 10px', borderRadius: '8px' }}>Reward: ⭐ {viewing.reward_stars}</span>
              <span style={{ background: '#f1f5f9', padding: '4px 10px', borderRadius: '8px' }}>Options: {viewing.options_json}</span>
            </div>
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
    </div>
  );
}

import React, { useState, useEffect } from 'react';
import { Plus, Save, Trash2, CheckCircle2, XCircle, RefreshCw, Edit3 } from 'lucide-react';

const CATEGORIES = ['Alphabet', 'Math', 'Animals', 'Science', 'Stories', 'Hindi', 'GK', 'Puzzles', 'Nature'];
const CLASSES = ['Nursery', 'LKG', 'UKG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'All'];
const DIFFICULTIES = ['Easy', 'Medium', 'Hard'];
const LANGUAGES = ['hinglish', 'hindi', 'english'];

const inputStyle = {
  padding: '8px 10px',
  borderRadius: '8px',
  border: '1px solid #334155',
  background: '#0f172a',
  color: '#fff',
  fontSize: '12.5px',
  boxSizing: 'border-box',
};

export default function KidsResourceManager({ activeTypes, heading, icon, onVersionChange }) {
  const [resources, setResources] = useState([]);
  const [loading, setLoading] = useState(false);
  const [filterCategory, setFilterCategory] = useState('');
  const [filterClass, setFilterClass] = useState('');
  const [searchText, setSearchText] = useState('');
  const [editing, setEditing] = useState(null);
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
    loadResources();
  }, [activeTypes.join(',')]);

  const startNew = () => {
    setEditing({
      id: '',
      resource_type: activeTypes[0],
      category: activeTypes[0] === 'story' ? 'Stories' : (activeTypes[0] === 'puzzle' ? 'Puzzles' : 'GK'),
      class_level: 'Class 1',
      age_min: 4,
      age_max: 8,
      language: 'hinglish',
      difficulty: 'Easy',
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
    setEditing({
      ...item,
      options_text: Array.isArray(opts) ? opts.join(', ') : '',
      accepted_text: Array.isArray(acc) ? acc.join(', ') : '',
    });
  };

  const handleSave = async (e) => {
    e.preventDefault();
    if (!editing) return;
    setSaving(true);
    setStatusMsg('');
    try {
      const optsArray = (editing.options_text || '')
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);
      const accArray = (editing.accepted_text || '')
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .filter(Boolean);

      const payload = {
        id: editing.id || null,
        resourceType: editing.resource_type,
        category: editing.category,
        classLevel: editing.class_level,
        ageMin: Number(editing.age_min) || 3,
        ageMax: Number(editing.age_max) || 12,
        language: editing.language,
        difficulty: editing.difficulty,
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
        setStatusMsg(`Saved "${editing.title}" ✓ (App sync version updated)`);
        setEditing(null);
        await loadResources();
      }
    } finally {
      setSaving(false);
    }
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
    if (filterCategory && r.category !== filterCategory) return false;
    if (filterClass && r.class_level !== filterClass) return false;
    if (searchText) {
      const q = searchText.toLowerCase();
      return (
        (r.title || '').toLowerCase().includes(q) ||
        (r.prompt_text || '').toLowerCase().includes(q) ||
        (r.category || '').toLowerCase().includes(q)
      );
    }
    return true;
  });

  const isStory = editing?.resource_type === 'story';

  return (
    <div style={{ background: '#111827', borderRadius: '12px', border: '1px solid #1f2937', padding: '20px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '16px' }}>
        <div>
          <h3 style={{ margin: 0, display: 'flex', alignItems: 'center', gap: '8px', fontSize: '16px' }}>
            {icon}
            {heading} ({filtered.length})
          </h3>
          {statusMsg && <div style={{ color: '#34d399', fontSize: '12px', marginTop: '4px' }}>{statusMsg}</div>}
        </div>
        <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
          <input
            value={searchText}
            onChange={(e) => setSearchText(e.target.value)}
            placeholder="Search..."
            style={{ ...inputStyle, width: '160px' }}
          />
          <select value={filterCategory} onChange={(e) => setFilterCategory(e.target.value)} style={inputStyle}>
            <option value="">All Categories</option>
            {CATEGORIES.map((c) => <option key={c} value={c}>{c}</option>)}
          </select>
          <select value={filterClass} onChange={(e) => setFilterClass(e.target.value)} style={inputStyle}>
            <option value="">All Classes</option>
            {CLASSES.map((c) => <option key={c} value={c}>{c}</option>)}
          </select>
          <button onClick={startNew} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '7px 14px', borderRadius: '8px', fontSize: '12.5px' }}>
            <Plus size={14} /> Add New
          </button>
          <button onClick={loadResources} style={{ ...inputStyle, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '5px' }}>
            <RefreshCw size={13} /> {loading ? '...' : 'Refresh'}
          </button>
        </div>
      </div>

      {editing && (
        <form onSubmit={handleSave} style={{ background: '#0f172a', border: '1px solid #38bdf8', borderRadius: '10px', padding: '16px', marginBottom: '18px' }}>
          <div style={{ fontWeight: 700, fontSize: '13.5px', color: '#38bdf8', marginBottom: '12px' }}>
            {editing.id ? `Editing: ${editing.title || editing.id}` : 'Create New Kids Resource'}
          </div>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(160px, 1fr))', gap: '10px' }}>
            {activeTypes.length > 1 && (
              <div>
                <label style={{ fontSize: '11px', color: '#94a3b8' }}>Type</label>
                <select value={editing.resource_type} onChange={(e) => setEditing({ ...editing, resource_type: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }}>
                  {activeTypes.map((t) => <option key={t} value={t}>{t}</option>)}
                </select>
              </div>
            )}
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Category</label>
              <select value={editing.category} onChange={(e) => setEditing({ ...editing, category: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }}>
                {CATEGORIES.map((c) => <option key={c} value={c}>{c}</option>)}
              </select>
            </div>
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Class</label>
              <select value={editing.class_level} onChange={(e) => setEditing({ ...editing, class_level: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }}>
                {CLASSES.map((c) => <option key={c} value={c}>{c}</option>)}
              </select>
            </div>
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Age Min (yrs)</label>
              <input type="number" min="3" max="12" value={editing.age_min} onChange={(e) => setEditing({ ...editing, age_min: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }} />
            </div>
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Age Max (yrs)</label>
              <input type="number" min="3" max="14" value={editing.age_max} onChange={(e) => setEditing({ ...editing, age_max: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }} />
            </div>
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Difficulty</label>
              <select value={editing.difficulty} onChange={(e) => setEditing({ ...editing, difficulty: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }}>
                {DIFFICULTIES.map((d) => <option key={d} value={d}>{d}</option>)}
              </select>
            </div>
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Language</label>
              <select value={editing.language} onChange={(e) => setEditing({ ...editing, language: e.target.value })} style={{ ...inputStyle, width: '100%', marginTop: '3px' }}>
                {LANGUAGES.map((l) => <option key={l} value={l}>{l}</option>)}
              </select>
            </div>
            <div>
              <label style={{ fontSize: '11px', color: '#94a3b8' }}>Emoji / Stars / Order</label>
              <div style={{ display: 'flex', gap: '6px', marginTop: '3px' }}>
                <input value={editing.emoji} onChange={(e) => setEditing({ ...editing, emoji: e.target.value })} placeholder="🌟" style={{ ...inputStyle, width: '50px', textAlign: 'center' }} />
                <input type="number" min="1" max="20" value={editing.reward_stars} onChange={(e) => setEditing({ ...editing, reward_stars: e.target.value })} title="Reward Stars" style={{ ...inputStyle, width: '60px' }} />
                <input type="number" value={editing.sort_order} onChange={(e) => setEditing({ ...editing, sort_order: e.target.value })} title="Sort Order" style={{ ...inputStyle, width: '60px' }} />
              </div>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px', marginTop: '10px' }}>
            <input required value={editing.title} onChange={(e) => setEditing({ ...editing, title: e.target.value })} placeholder="Title (e.g. Raat ko Sooraj kahan jata hai?)" style={inputStyle} />
            <input value={editing.image_url || ''} onChange={(e) => setEditing({ ...editing, image_url: e.target.value })} placeholder="Image URL (optional)" style={inputStyle} />
          </div>

          <textarea
            rows={2}
            required
            value={editing.prompt_text}
            onChange={(e) => setEditing({ ...editing, prompt_text: e.target.value })}
            placeholder={isStory ? 'Short story summary / teaser...' : 'Question / Puzzle / Mystery prompt...'}
            style={{ ...inputStyle, width: '100%', marginTop: '10px', fontFamily: 'inherit' }}
          />

          {!isStory ? (
            <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr 1fr', gap: '10px', marginTop: '10px' }}>
              <input value={editing.options_text} onChange={(e) => setEditing({ ...editing, options_text: e.target.value })} placeholder="Options (comma separated, e.g. Lion, Elephant, Deer)" style={inputStyle} />
              <input type="number" min="0" max="5" value={editing.correct_index} onChange={(e) => setEditing({ ...editing, correct_index: e.target.value })} placeholder="Correct Index (0=1st)" style={inputStyle} />
              <input value={editing.accepted_text} onChange={(e) => setEditing({ ...editing, accepted_text: e.target.value })} placeholder="Accepted typed words (comma separated)" style={inputStyle} />
            </div>
          ) : (
            <div style={{ marginTop: '10px' }}>
              <textarea rows={4} value={editing.story_content} onChange={(e) => setEditing({ ...editing, story_content: e.target.value })} placeholder="Full Story text..." style={{ ...inputStyle, width: '100%', fontFamily: 'inherit' }} />
              <input value={editing.moral_text} onChange={(e) => setEditing({ ...editing, moral_text: e.target.value })} placeholder="Story Moral..." style={{ ...inputStyle, width: '100%', marginTop: '8px' }} />
            </div>
          )}

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px', marginTop: '10px' }}>
            <input value={editing.hint_text || ''} onChange={(e) => setEditing({ ...editing, hint_text: e.target.value })} placeholder="Hint for child" style={inputStyle} />
            <input value={editing.explanation || ''} onChange={(e) => setEditing({ ...editing, explanation: e.target.value })} placeholder="Explanation / Celebration message" style={inputStyle} />
          </div>

          <div style={{ display: 'flex', gap: '10px', marginTop: '12px', alignItems: 'center' }}>
            <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '12.5px', cursor: 'pointer' }}>
              <input type="checkbox" checked={Boolean(editing.is_active)} onChange={(e) => setEditing({ ...editing, is_active: e.target.checked })} />
              Active in App
            </label>
            <button type="submit" disabled={saving} className="btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '7px 16px', borderRadius: '8px', fontSize: '12.5px' }}>
              <Save size={13} /> {saving ? 'Saving...' : 'Save Resource'}
            </button>
            <button type="button" onClick={() => setEditing(null)} style={{ ...inputStyle, cursor: 'pointer' }}>Cancel</button>
          </div>
        </form>
      )}

      <div style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12.5px' }}>
          <thead>
            <tr style={{ textAlign: 'left', color: '#94a3b8', borderBottom: '1px solid #1e293b' }}>
              <th style={{ padding: '8px 6px' }}>Resource</th>
              <th style={{ padding: '8px 6px' }}>Category / Class / Age</th>
              <th style={{ padding: '8px 6px' }}>Difficulty / Stars</th>
              <th style={{ padding: '8px 6px' }}>Status</th>
              <th style={{ padding: '8px 6px' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((item) => (
              <tr key={item.id} style={{ borderBottom: '1px solid #1e293b', opacity: item.is_active ? 1 : 0.55 }}>
                <td style={{ padding: '10px 6px', maxWidth: '340px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                    {item.image_url ? (
                      <img src={item.image_url} alt={item.title} style={{ width: '34px', height: '34px', borderRadius: '8px', objectFit: 'cover' }} />
                    ) : (
                      <span style={{ fontSize: '20px' }}>{item.emoji || '🌟'}</span>
                    )}
                    <div>
                      <div style={{ fontWeight: 600, color: '#f8fafc' }}>{item.title}</div>
                      <div style={{ fontSize: '11.5px', color: '#94a3b8', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', maxWidth: '280px' }}>
                        {item.prompt_text}
                      </div>
                    </div>
                  </div>
                </td>
                <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                  <span style={{ background: 'rgba(56,189,248,0.15)', color: '#38bdf8', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{item.category}</span>
                  <span style={{ background: 'rgba(167,139,250,0.15)', color: '#c4b5fd', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{item.class_level}</span>
                  <span style={{ background: '#1e293b', padding: '2px 7px', borderRadius: '6px' }}>{item.age_min}-{item.age_max} yrs</span>
                </td>
                <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                  <span style={{ background: '#1e293b', padding: '2px 7px', borderRadius: '6px', marginRight: '4px' }}>{item.difficulty}</span>
                  <span style={{ color: '#fbbf24', fontWeight: 700 }}>⭐ {item.reward_stars}</span>
                </td>
                <td style={{ padding: '10px 6px' }}>
                  <button onClick={() => toggleActive(item)} style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', padding: '4px 8px', borderRadius: '6px', border: 'none', cursor: 'pointer', fontSize: '11.5px', fontWeight: 600, background: item.is_active ? 'rgba(16,185,129,0.18)' : 'rgba(239,68,68,0.18)', color: item.is_active ? '#34d399' : '#f87171' }}>
                    {item.is_active ? <CheckCircle2 size={12} /> : <XCircle size={12} />}
                    {item.is_active ? 'Active' : 'Hidden'}
                  </button>
                </td>
                <td style={{ padding: '10px 6px', whiteSpace: 'nowrap' }}>
                  <button onClick={() => startEdit(item)} style={{ ...inputStyle, padding: '4px 9px', marginRight: '6px', cursor: 'pointer', display: 'inline-flex', alignItems: 'center', gap: '4px' }}>
                    <Edit3 size={12} /> Edit
                  </button>
                  <button onClick={() => handleDelete(item.id)} style={{ padding: '4px 8px', borderRadius: '6px', background: 'rgba(239,68,68,0.15)', color: '#f87171', border: '1px solid rgba(239,68,68,0.3)', cursor: 'pointer' }}>
                    <Trash2 size={12} />
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

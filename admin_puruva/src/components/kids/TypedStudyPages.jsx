import React, { useEffect, useState } from 'react';
import { Edit3, Trash2, Save, KeyRound } from 'lucide-react';
import { apiJson } from '../../api/client';
import KidsModal from '../KidsModal';
import MobileStudyPreviewModal from './MobileStudyPreviewModal';
import StudyItemUsageModal from './StudyItemUsageModal';
import PaginationBar from './PaginationBar';
import { CommonClassificationFields, StudyPageShell, useKidsTaxonomy } from './StudyTaxonomyFields';

/**
 * Schema-exact field configurations for every typed Study Material domain.
 * Each domain renders only its own real columns inside Add/Edit modals and cards.
 */
export const DOMAIN_SCHEMAS = {
  quizzes: {
    heading: '❓ All Quizzes (`kids_quiz_detail`)',
    sub: 'GK, Animal Visual Quiz, Clock & Calendar Quizzes — ek hi normalized table with Category filter.',
    defaults: { subject_id: 'subj_gk', category_id: 'cat_animals', options_json: '["Option A","Option B","Option C","Option D"]', correct_index: 0, accepted_answers_json: '[]' },
    fields: [
      { key: 'question_text', label: 'Question Prompt', type: 'textarea', full: true },
      { key: 'options_json', label: 'Options JSON Array (["A","B","C","D"])', type: 'textarea', full: true },
      { key: 'correct_index', label: 'Correct Option Index (0-based)', type: 'number' },
      { key: 'accepted_answers_json', label: 'Accepted Voice Answers JSON', type: 'text' },
      { key: 'hint_text', label: 'Hint Clue', type: 'text' },
      { key: 'image_url', label: 'Image URL', type: 'text' },
      { key: 'explanation', label: 'Fun Fact / Explanation', type: 'textarea', full: true },
    ],
  },
  true_false: {
    heading: '⚖️ True / False (Sahi / Galat)',
    sub: '2-Option Sahi (True) vs Galat (False) questions stored in `kids_quiz_detail` with `group_key = true_false`.',
    defaults: {
      subject_id: 'subj_gk',
      category_id: 'cat_curiosity',
      group_key: 'true_false',
      group_name: 'True or False (Sahi/Galat)',
      emoji: '⚖️',
      options_json: '["Sahi (True)","Galat (False)"]',
      correct_index: 0,
      accepted_answers_json: '[]',
      hint_text: 'Dhyan se socho — Sahi hai ya Galat?',
    },
    fields: [
      { key: 'question_text', label: 'True/False Statement / Question', type: 'textarea', full: true },
      { key: 'correct_index', label: 'Correct Answer (0 = Sahi/True, 1 = Galat/False)', type: 'number' },
      { key: 'options_json', label: 'Options JSON (["Sahi (True)","Galat (False)"])', type: 'text' },
      { key: 'hint_text', label: 'Hint Clue', type: 'text' },
      { key: 'image_url', label: 'Image URL (optional)', type: 'text' },
      { key: 'explanation', label: 'Explanation (kyun Sahi ya Galat)', type: 'textarea', full: true },
    ],
  },
  puzzles: {
    heading: '🧩 Interactive Puzzles (`kids_puzzle_detail`)',
    sub: 'Jigsaw, Set Clock, Weekdays/Months ordering puzzles.',
    defaults: { subject_id: 'subj_gk', category_id: 'cat_puzzles', puzzle_type: 'jigsaw', config_json: '{}' },
    fields: [
      { key: 'puzzle_type', label: 'Puzzle Type (jigsaw / set_clock / order_sequence)', type: 'text' },
      { key: 'image_url', label: 'Image / Hint URL', type: 'text' },
      { key: 'prompt_text', label: 'Prompt Instruction', type: 'textarea', full: true },
      { key: 'config_json', label: 'Puzzle Config JSON', type: 'textarea', full: true },
      { key: 'hint_text', label: 'Hint', type: 'text' },
      { key: 'explanation', label: 'Reward Explanation', type: 'text' },
    ],
  },
  habits: {
    heading: '🌟 Good vs Bad Habits (`kids_habit_detail`)',
    sub: 'Side-by-side Good Habit vs Bad Habit lessons synced to Voice & App.',
    defaults: { subject_id: 'subj_moral', category_id: 'cat_habits', group_name: 'Good vs Bad Habits' },
    fields: [
      { key: 'topic_key', label: 'Topic Key (e.g. brush, sleep)', type: 'text' },
      { key: 'image_url', label: 'Illustration URL', type: 'text' },
      { key: 'good_action_en', label: '✅ Good Habit', type: 'textarea', full: true },
      { key: 'bad_action_en', label: '❌ Bad Habit', type: 'textarea', full: true },
      { key: 'moral_tip', label: 'Moral / Rhyme Tip', type: 'textarea', full: true },
    ],
  },
  alphabets: {
    heading: '🔤 English Alphabets A–Z (`kids_alphabet_detail`)',
    sub: 'Phonics sounds, example words & tracing letters.',
    defaults: { subject_id: 'subj_english', category_id: 'cat_alphabets', group_name: 'A to Z Alphabets' },
    fields: [
      { key: 'letter', label: 'Letter (A-Z)', type: 'text' },
      { key: 'word_en', label: 'Word (e.g. Apple)', type: 'text' },
      { key: 'word_hi', label: 'Hindi Meaning', type: 'text' },
      { key: 'phonics_sound', label: 'Phonics Sound', type: 'text' },
      { key: 'image_url', label: 'Image URL', type: 'text' },
      { key: 'example_sentence', label: 'Voice Script / Fact', type: 'textarea', full: true },
    ],
  },
  varnamala: {
    heading: '🕉️ Hindi Varnamala — 52 Swar & Vyanjan (`kids_varnamala_detail`)',
    sub: 'Complete Swar & Vyanjan cards managed in DB.',
    defaults: { subject_id: 'subj_hindi', category_id: 'cat_varnamala', language_code: 'hi' },
    fields: [
      { key: 'letter', label: 'Akshar (अ, क...)', type: 'text' },
      { key: 'group_kind', label: 'Type (Swar / Vyanjan)', type: 'text' },
      { key: 'word_hi', label: 'Hindi Word (कमल)', type: 'text' },
      { key: 'roman', label: 'English Meaning', type: 'text' },
      { key: 'image_url', label: 'Image URL', type: 'text' },
      { key: 'pronunciation_tip', label: 'Voice Pronunciation Script', type: 'textarea', full: true },
    ],
  },
  counting: {
    heading: '🔢 Counting 1–100 (`kids_counting_detail`)',
    sub: 'Grouped 1-20, 21-50, 51-100 Hindi + English number cards.',
    defaults: { subject_id: 'subj_maths', category_id: 'cat_counting' },
    fields: [
      { key: 'num_value', label: 'Number (1-100)', type: 'number' },
      { key: 'word_en', label: 'English Spelling', type: 'text' },
      { key: 'word_hi', label: 'Hindi Word', type: 'text' },
      { key: 'roman', label: 'Roman Hindi', type: 'text' },
      { key: 'emoji_visual', label: 'Voice / Visual Script', type: 'textarea', full: true },
    ],
  },
  maths_tables: {
    heading: '🧮 Maths Tables / Pahade 1–20 (`kids_maths_table_detail`)',
    sub: 'Multiplication tables with Hinglish rhythmic chants.',
    defaults: { subject_id: 'subj_maths', category_id: 'cat_counting', steps_json: '[]' },
    fields: [
      { key: 'table_number', label: 'Table Number (1-20)', type: 'number' },
      { key: 'hinglish_chant', label: 'Hinglish Voice Chant', type: 'text', full: true },
      { key: 'steps_json', label: 'Multiplication Steps JSON', type: 'textarea', full: true },
    ],
  },
  calendar: {
    heading: '📅 Weekdays (Sun–Sat) & 12 Months (`kids_calendar_detail`)',
    sub: 'Bilingual Hindi + English Weekdays & Months grouped cleanly.',
    defaults: { subject_id: 'subj_gk', category_id: 'cat_weekdays', calendar_kind: 'weekday' },
    fields: [
      { key: 'calendar_kind', label: 'Kind (weekday / month)', type: 'text' },
      { key: 'order_no', label: 'Order (1-7 / 1-12)', type: 'number' },
      { key: 'name_en', label: 'Name', type: 'text' },
      { key: 'roman', label: 'Roman Pronunciation', type: 'text' },
      { key: 'spelling', label: 'Spelling', type: 'text' },
      { key: 'days_count', label: 'Days (30/31 for Months)', type: 'text' },
      { key: 'season', label: 'Season (Months)', type: 'text' },
      { key: 'tip', label: 'Learning Tip', type: 'textarea', full: true },
    ],
  },
  clock: {
    heading: '🕰️ Watch & Clock Reading Curriculum (`kids_clock_detail`)',
    sub: 'Progressive stages: Concept -> Basic (:00) -> Medium (:30/:15/:45) -> High (AM/PM).',
    defaults: { subject_id: 'subj_maths', category_id: 'cat_clock', stage_level: 'concept', hour: 3, minute: 0 },
    fields: [
      { key: 'stage_level', label: 'Stage Level (concept / basic / medium / medium_quarter / high)', type: 'text' },
      { key: 'hour', label: 'Clock Hour (1-12)', type: 'number' },
      { key: 'minute', label: 'Clock Minute (0-59)', type: 'number' },
      { key: 'svg_url', label: 'SVG Concept Diagram URL', type: 'text' },
      { key: 'rule_hi', label: 'Clock Rule Banner', type: 'textarea', full: true },
      { key: 'speech_script', label: 'AI Voice Teaching Script', type: 'textarea', full: true },
    ],
  },
  curiosity: {
    heading: '🔬 Science Curiosity, Everyday GK, Riddles & Roleplay (`kids_curiosity_detail`)',
    sub: 'Why? questions, Everyday General Knowledge, Paheliyan riddles, and interactive roleplay missions.',
    defaults: { subject_id: 'subj_science', category_id: 'cat_curiosity', item_subtype: 'curiosity' },
    fields: [
      { key: 'item_subtype', label: 'Subtype (curiosity / everyday_knowledge / riddle / roleplay)', type: 'text' },
      { key: 'topic_tag', label: 'Topic Tag', type: 'text' },
      { key: 'question_prompt', label: 'Question / Mission Title', type: 'textarea', full: true },
      { key: 'answer_text', label: 'Simple Answer / AI Role', type: 'textarea', full: true },
      { key: 'hint_text', label: 'Hint', type: 'text' },
      { key: 'fun_fact', label: 'Fun Fact', type: 'text' },
      { key: 'image_url', label: 'Image URL', type: 'text' },
    ],
  },
  rhymes: {
    heading: '🎵 Rhymes & Nursery Poems — 100 (`kids_rhyme_detail`)',
    sub: 'Hindi Balgeet and English Nursery Rhymes.',
    defaults: { subject_id: 'subj_music', category_id: 'cat_rhymes', lyrics_lines_json: '[]' },
    fields: [
      { key: 'language_tag', label: 'Language (hindi / english)', type: 'text' },
      { key: 'audio_url', label: 'Audio URL (optional)', type: 'text' },
      { key: 'tune_hint', label: 'Recitation Voice Speech', type: 'textarea', full: true },
      { key: 'lyrics_lines_json', label: 'Lyrics Lines JSON Array', type: 'textarea', full: true },
    ],
  },
  places: {
    heading: '🏛️ India & World Landmarks Safari — 62 (`kids_place_detail`)',
    sub: 'Historical monuments, hill stations, and safari stops.',
    defaults: { subject_id: 'subj_gk', category_id: 'cat_places' },
    fields: [
      { key: 'place_name', label: 'Place Name', type: 'text' },
      { key: 'city_state', label: 'City, State', type: 'text' },
      { key: 'country', label: 'Country', type: 'text' },
      { key: 'image_url', label: 'Cover Photo URL', type: 'text' },
      { key: 'fun_fact_en', label: 'Kids Hook / Fun Fact', type: 'textarea', full: true },
    ],
  },
  reading: {
    heading: '📚 Phonics, Hindi Reading & Class 2 Vocabulary (`kids_reading_detail`)',
    sub: 'Syllables, vowel groups, phonetic tips, and Hindi meanings.',
    defaults: { subject_id: 'subj_english', category_id: 'cat_phonics' },
    fields: [
      { key: 'word', label: 'Word', type: 'text' },
      { key: 'hindi_meaning', label: 'Hindi Meaning', type: 'text' },
      { key: 'language_tag', label: 'Language (english / hindi)', type: 'text' },
      { key: 'curriculum_tier', label: 'Tier (nursery / primary)', type: 'text' },
      { key: 'vowel_group', label: 'Vowel Group', type: 'text' },
      { key: 'syllables', label: 'Syllables', type: 'text' },
      { key: 'phonetic_tip', label: 'Phonics Speech Tip', type: 'textarea', full: true },
      { key: 'example_sentence', label: 'Example Sentence', type: 'textarea', full: true },
    ],
  },
  quotes: {
    heading: '💬 365 Daily Inspirational Quotes (`kids_quote_detail`)',
    sub: 'One bilingual daily quote + kid mission for every day of the year.',
    defaults: { subject_id: 'subj_moral', category_id: 'cat_quotes', day_number: 1 },
    fields: [
      { key: 'day_number', label: 'Day of Year (1-365)', type: 'number' },
      { key: 'date_label', label: 'Date Label (Jan 01)', type: 'text' },
      { key: 'author', label: 'Author / Character', type: 'text' },
      { key: 'theme', label: 'Theme', type: 'text' },
      { key: 'quote_en', label: 'Quote (English)', type: 'textarea', full: true },
      { key: 'quote_hi', label: 'Quote (Hindi)', type: 'textarea', full: true },
      { key: 'kid_takeaway', label: 'Kid Takeaway Mission', type: 'text', full: true },
    ],
  },
  media: {
    heading: '🎬 Videos, Instruments, Flashcards, Quests & Mystery Boxes (`kids_media_detail`)',
    sub: 'Kids educational videos, musical instruments, visual flashcards, quests, and mystery boxes.',
    defaults: { subject_id: 'subj_music', category_id: 'cat_media', media_subtype: 'video', config_json: '{}' },
    fields: [
      { key: 'media_subtype', label: 'Subtype (video / instrument / flashcard / quest / mystery_box)', type: 'text' },
      { key: 'media_url', label: 'Video / Image URL', type: 'text' },
      { key: 'config_json', label: 'Config JSON', type: 'textarea', full: true },
    ],
  },
};

export function GenericTypedStudyPage({ domain, onVersionChange }) {
  const schema = DOMAIN_SCHEMAS[domain] || DOMAIN_SCHEMAS.quizzes;
  const taxonomy = useKidsTaxonomy();
  const [items, setItems] = useState([]);
  const [filters, setFilters] = useState({});
  const [groupBy, setGroupBy] = useState(true);
  const [showAll, setShowAll] = useState(false);
  const [loading, setLoading] = useState(false);
  const [editing, setEditing] = useState(null);
  const [previewItem, setPreviewItem] = useState(null);
  const [usageItem, setUsageItem] = useState(null);

  const loadItems = async () => {
    setLoading(true);
    try {
      const qs = new URLSearchParams();
      Object.entries(filters).forEach(([k, v]) => { if (v) qs.set(k, v); });
      const data = await apiJson(`/api/admin/kids/study/${domain}?${qs.toString()}`);
      setItems(data.items || []);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => { setFilters({}); setEditing(null); setShowAll(false); }, [domain]);
  useEffect(() => { loadItems(); }, [domain, filters.q, filters.subject_id, filters.category_id, filters.age_group_id, filters.difficulty, filters.language_code]);

  const openNew = () => {
    setEditing({
      id: '',
      title_en: '',
      age_group_id: 'age_3_5',
      difficulty: 'easy',
      language_code: 'hinglish',
      emoji: '🌟',
      reward_stars: 3,
      sort_order: 10,
      trigger_keywords: '',
      tag_ids: [],
      is_active: true,
      ...schema.defaults,
    });
  };

  const normalizeForEdit = (it) => {
    const copy = { ...it };
    ['options_json', 'accepted_answers_json', 'config_json', 'steps_json', 'lyrics_lines_json', 'extra_json', 'gallery_json'].forEach((k) => {
      if (copy[k] && typeof copy[k] !== 'string') copy[k] = JSON.stringify(copy[k]);
    });
    if (!Array.isArray(copy.tag_ids)) {
      try { copy.tag_ids = JSON.parse(copy.tag_ids_json || '[]'); } catch { copy.tag_ids = []; }
    }
    return copy;
  };

  const saveItem = async (e) => {
    e.preventDefault();
    try {
      const res = editing.id
        ? await apiJson(`/api/admin/kids/study/${domain}/${encodeURIComponent(editing.id)}`, { method: 'PUT', body: JSON.stringify(editing) })
        : await apiJson(`/api/admin/kids/study/${domain}`, { method: 'POST', body: JSON.stringify(editing) });
      if (res.version && onVersionChange) onVersionChange(res.version);
      setEditing(null);
      fetch('/api/kids/rag/reindex-all', { method: 'POST', headers: { 'Content-Type': 'application/json', ...(localStorage.getItem('admin_token') || localStorage.getItem('token') ? { Authorization: `Bearer ${localStorage.getItem('admin_token') || localStorage.getItem('token')}` } : {}) }, body: '{}' }).catch(() => {});
      await loadItems();
    } catch (err) {
      alert(`Save error: ${err.message}`);
    }
  };

  const deleteItem = async (id) => {
    if (!window.confirm(`Delete "${id}"?`)) return;
    const res = await apiJson(`/api/admin/kids/study/${domain}/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (res.version && onVersionChange) onVersionChange(res.version);
    await loadItems();
  };

  const grouped = items.reduce((acc, it) => {
    const key = groupBy ? (it.group_name || it.group_key || domain.toUpperCase()) : `${domain.toUpperCase()} (${items.length})`;
    (acc[key] = acc[key] || []).push(it);
    return acc;
  }, {});

  return (
    <div>
      <StudyPageShell
        title={schema.heading}
        subtitle={schema.sub}
        taxonomy={taxonomy}
        filters={filters}
        setFilters={setFilters}
        groupBy={groupBy}
        setGroupBy={setGroupBy}
        onAddNew={openNew}
        onRefresh={loadItems}
        loading={loading}
      >
        {Object.entries(grouped).map(([gName, list]) => (
          <div key={gName} style={{ marginBottom: 16 }}>
            <div style={{ fontWeight: 800, fontSize: 13.5, color: '#1e293b', padding: '6px 10px', background: '#f1f5f9', borderRadius: 8, marginBottom: 8 }}>
              {gName} ({list.length})
            </div>
            <div style={{ overflowX: 'auto', border: '1px solid #e2e8f0', borderRadius: 10, background: '#fff' }}>
              <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
                <thead>
                  <tr style={{ background: '#f8fafc', borderBottom: '2px solid #e2e8f0', textAlign: 'left', color: '#475569', fontSize: 12 }}>
                    <th style={{ padding: '10px 12px', width: 102 }}>Image</th>
                    <th style={{ padding: '10px 12px' }}>Title (EN / HI)</th>
                    <th style={{ padding: '10px 12px' }}>Details</th>
                    <th style={{ padding: '10px 12px' }}>Meta / Keywords</th>
                    <th style={{ padding: '10px 12px', width: 145, textAlign: 'right' }}>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {(showAll ? list : list.slice(0, 120)).map((it) => {
                    const imgSrc = it.image_url || it.media_url || it.svg_url || '';
                    return (
                      <tr key={it.id} style={{ borderBottom: '1px solid #f1f5f9', verticalAlign: 'middle' }}>
                        <td style={{ padding: '8px 12px' }}>
                          {(imgSrc || domain === 'counting' || domain === 'maths_tables' || domain === 'rhymes') ? (
                            <img
                              src={(() => {
                                if (domain === 'maths_tables') {
                                  const n = Number(it.table_number || String(it.title_en || it.id || '').match(/\d+/)?.[0] || 1);
                                  return `/kids_assets/3d/tables/table_${String(Math.min(20, Math.max(1, n))).padStart(2, '0')}.svg`;
                                }
                                if (domain === 'counting') {
                                  const n = Number(it.number_value || String(it.title_en || it.id || '').match(/\d+/)?.[0] || 1);
                                  return `/kids_assets/3d/counting/count_${String(Math.min(100, Math.max(1, n))).padStart(3, '0')}.svg`;
                                }
                                if (domain === 'rhymes') {
                                  const t = String(it.title_en || '').toLowerCase();
                                  const key = t.includes('machli') ? 'machli' : t.includes('chanda') ? 'chanda' : t.includes('titli') ? 'titli' : t.includes('morni') ? 'morni' : t.includes('bandar') ? 'bandar' : 'default';
                                  return `/kids_assets/3d/rhymes/${key}.svg`;
                                }
                                return imgSrc;
                              })()}
                              alt={it.title_en}
                              onError={(e) => {
                                const fb = domain === 'calendar' ? '/kids_assets/3d/weekdays.svg'
                                  : domain === 'clock' ? '/kids_assets/3d/clock_time.svg'
                                  : domain === 'counting' ? '/kids_assets/3d/counting.svg'
                                  : domain === 'maths_tables' ? '/kids_assets/3d/maths_table.svg'
                                  : domain === 'stories' ? '/kids_assets/3d/story_crow.svg'
                                  : '/kids_assets/3d/quiz_3d.svg';
                                if (!e.currentTarget.src.endsWith(fb)) e.currentTarget.src = fb;
                              }}
                              style={{ width: 88, height: 88, objectFit: 'cover', borderRadius: 10, border: '1px solid #e2e8f0', background: '#f8fafc' }}
                            />
                          ) : (
                            <div style={{ width: 88, height: 88, borderRadius: 10, background: '#eff6ff', border: '1px solid #bfdbfe', display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', fontSize: 30 }}>
                              <span>{it.emoji || '🌟'}</span>
                            </div>
                          )}
                        </td>
                        <td style={{ padding: '8px 12px' }}>
                          <div style={{ fontWeight: 700, fontSize: 13.5, color: '#0f172a' }}>{it.emoji || '🌟'} {it.title_en}</div>
                          <div style={{ fontSize: 11, color: '#94a3b8' }}>ID: {it.id}</div>
                        </td>
                        <td style={{ padding: '8px 12px', maxWidth: 320 }}>
                          {domain === 'habits' && (
                            <div style={{ fontSize: 12 }}>
                              <div style={{ color: '#047857' }}>✅ {it.good_action_en}</div>
                              {it.bad_action_en && <div style={{ color: '#b91c1c' }}>❌ {it.bad_action_en}</div>}
                            </div>
                          )}
                          {domain === 'clock' && (
                            <div style={{ fontSize: 12.5, color: '#7c3aed', fontWeight: 700 }}>⏰ {it.hour}:{String(it.minute ?? 0).padStart(2, '0')} ({it.stage_level})</div>
                          )}
                          {domain === 'calendar' && (
                            <div style={{ fontSize: 12.5, color: '#0369a1' }}>{it.name_en} • {it.name_hi} {it.days_count ? `(${it.days_count}d)` : ''}</div>
                          )}
                          {domain === 'curiosity' && (
                            <div style={{ fontSize: 12, color: '#475569' }}>
                              <span style={{ fontWeight: 700, color: '#7c3aed' }}>[{it.item_subtype || 'curiosity'}]</span> {(it.answer_text || '').slice(0, 110)}
                            </div>
                          )}
                          {domain === 'places' && it.city_state && (
                            <div style={{ fontSize: 12, color: '#0369a1' }}>📍 {it.city_state}</div>
                          )}
                          {domain === 'reading' && it.hindi_meaning && (
                            <div style={{ fontSize: 12, color: '#047857' }}>📖 {it.hindi_meaning} • {it.curriculum_tier}</div>
                          )}
                          {domain === 'media' && it.media_subtype && (
                            <div style={{ fontSize: 12, color: '#6366f1', fontWeight: 700 }}>[{it.media_subtype}]</div>
                          )}
                          {domain === 'quizzes' && it.question_text && (
                            <div style={{ fontSize: 12, color: '#334155' }}>{it.question_text.slice(0, 100)}</div>
                          )}
                          {domain === 'quotes' && it.quote_en && (
                            <div style={{ fontSize: 12, color: '#334155' }}>&ldquo;{it.quote_en.slice(0, 100)}&rdquo;</div>
                          )}
                          {domain === 'rhymes' && (it.lyrics_lines_json || it.tune_hint) && (
                            <div style={{ fontSize: 12, color: '#334155' }}>🎵 {String(it.lyrics_lines_json || it.tune_hint).replace(/^"|"$/g, '').slice(0, 100)}</div>
                          )}
                        </td>
                        <td style={{ padding: '8px 12px' }}>
                          <span style={{ fontSize: 11, padding: '2px 8px', borderRadius: 999, background: '#f1f5f9', color: '#475569', fontWeight: 700 }}>{it.difficulty}</span>
                          {it.language_code && <span style={{ fontSize: 11, marginLeft: 4, color: '#64748b' }}>• {it.language_code}</span>}
                          {it.trigger_keywords && <div style={{ fontSize: 11, color: '#0284c7', marginTop: 4 }}>🔑 {it.trigger_keywords}</div>}
                        </td>
                        <td style={{ padding: '8px 12px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                          <button type="button" onClick={() => setPreviewItem(it)} style={{ padding: '6px 10px', borderRadius: 7, border: 'none', background: '#ede9fe', color: '#5b21b6', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>📱 View</button>
                          <button type="button" onClick={() => setUsageItem({ id: it.id, title: it.title_en || it.title || it.id })} style={{ padding: '6px 10px', borderRadius: 7, border: 'none', background: '#eef2ff', color: '#4338ca', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}>📊 Logs</button>
                          <button type="button" onClick={() => setEditing(normalizeForEdit(it))} style={{ padding: '6px 11px', borderRadius: 7, border: 'none', background: '#e0f2fe', color: '#0369a1', fontWeight: 700, fontSize: 12, cursor: 'pointer', marginRight: 6 }}><Edit3 size={12} style={{ verticalAlign: 'middle' }} /> Edit</button>
                          <button type="button" onClick={() => deleteItem(it.id)} style={{ padding: '6px 9px', borderRadius: 7, border: 'none', background: '#fee2e2', color: '#b91c1c', cursor: 'pointer' }}><Trash2 size={12} style={{ verticalAlign: 'middle' }} /></button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
            {!showAll && list.length > 120 && (
              <div style={{ marginTop: 8, textAlign: 'center' }}>
                <button type="button" onClick={() => setShowAll(true)} style={{ padding: '6px 14px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff', fontSize: 12, fontWeight: 700, cursor: 'pointer' }}>
                  Show all {list.length} items (currently showing 120)
                </button>
              </div>
            )}
          </div>
        ))}
      </StudyPageShell>

      <StudyItemUsageModal item={usageItem} onClose={() => setUsageItem(null)} />
      {previewItem && (
        <MobileStudyPreviewModal item={previewItem} itemType={domain} onClose={() => setPreviewItem(null)} />
      )}
      {editing && (
        <KidsModal open={true} title={editing.id ? `✏️ Edit: ${editing.title_en}` : `+ Add ${domain}`} onClose={() => setEditing(null)} maxWidth="820px">
          <form onSubmit={saveItem}>
            <CommonClassificationFields form={editing} setForm={setEditing} taxonomy={taxonomy} />
            <div style={{ marginBottom: 10 }}>
              <div>
                <label style={{ display: 'block', fontSize: 11.5, fontWeight: 700, color: '#475569', marginBottom: 4 }}>🤖 AI Micro-Persona Hint</label>
                <input
                  placeholder="e.g. Cheerful Coach — chant & ask child to repeat"
                  value={editing.ai_persona_hint || ''}
                  onChange={(e) => setEditing({ ...editing, ai_persona_hint: e.target.value })}
                  style={{ width: '100%', padding: '7px 10px', borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12.5 }}
                />
              </div>
            </div>

            {(editing.image_url || editing.media_url || editing.svg_url) && (
              <div style={{ marginBottom: 10, display: 'flex', alignItems: 'center', gap: 12, padding: 8, background: '#f8fafc', borderRadius: 8, border: '1px solid #e2e8f0' }}>
                <img src={editing.image_url || editing.media_url || editing.svg_url} alt="Preview" style={{ width: 120, height: 120, objectFit: 'contain', borderRadius: 8, background: '#fff', border: '1px solid #cbd5e1' }} />
                <div style={{ fontSize: 12, color: '#64748b' }}>Live Image Preview (`{editing.image_url || editing.media_url || editing.svg_url}`)</div>
              </div>
            )}

            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
              {schema.fields.map((f) => (
                <div key={f.key} style={{ gridColumn: f.full ? '1 / -1' : 'auto' }}>
                  <label style={{ fontSize: 11.5, fontWeight: 700, color: '#334155' }}>{f.label}</label>
                  {f.type === 'textarea' ? (
                    <textarea rows={2} value={editing[f.key] ?? ''} onChange={(e) => setEditing({ ...editing, [f.key]: e.target.value })} style={{ width: '100%', padding: 7, borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12.5, boxSizing: 'border-box' }} />
                  ) : (
                    <input type={f.type} value={editing[f.key] ?? ''} onChange={(e) => setEditing({ ...editing, [f.key]: f.type === 'number' ? Number(e.target.value) : e.target.value })} style={{ width: '100%', padding: 7, borderRadius: 8, border: '1px solid #cbd5e1', fontSize: 12.5, boxSizing: 'border-box' }} />
                  )}
                </div>
              ))}
            </div>

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 14 }}>
              <button type="button" onClick={() => setEditing(null)} style={{ padding: '8px 16px', borderRadius: 8, border: '1px solid #cbd5e1', background: '#fff', cursor: 'pointer' }}>Cancel</button>
              <button type="submit" style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '8px 18px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, cursor: 'pointer' }}><Save size={14} /> Save</button>
            </div>
          </form>
        </KidsModal>
      )}
    </div>
  );
}

export function KeywordRouterPage({ onVersionChange }) {
  const [kwPage, setKwPage] = useState(1);
  const [keywords, setKeywords] = useState([]);
  const [allItems, setAllItems] = useState([]);
  const [form, setForm] = useState({ keyword: '', targetItemId: '', intentHint: 'any', priority: 12 });

  const load = async () => {
    const [kRes, iRes] = await Promise.all([
      apiJson('/api/admin/kids/keywords'),
      apiJson('/api/admin/kids/resources'),
    ]);
    setKeywords(kRes.keywords || []);
    setAllItems(iRes.resources || []);
  };

  useEffect(() => { load(); }, []);

  const addKeyword = async (e) => {
    e.preventDefault();
    const res = await apiJson('/api/admin/kids/keywords', { method: 'POST', body: JSON.stringify(form) });
    if (res.version && onVersionChange) onVersionChange(res.version);
    setForm({ keyword: '', targetItemId: '', intentHint: 'any', priority: 12 });
    await load();
  };

  const del = async (id) => {
    const res = await apiJson(`/api/admin/kids/keywords/${encodeURIComponent(id)}`, { method: 'DELETE' });
    if (res.version && onVersionChange) onVersionChange(res.version);
    await load();
  };

  return (
    <div style={{ background: '#fff', borderRadius: 12, border: '1px solid #e2e8f0', padding: 18 }}>
      <h3 style={{ marginTop: 0, display: 'flex', alignItems: 'center', gap: 8 }}>
        <KeyRound size={18} color="#0284c7" /> Direct Keyword Router (`kids_keyword_route`)
      </h3>
      <p style={{ fontSize: 12.5, color: '#64748b', marginTop: 0 }}>
        Jab baccha direct keyword (e.g. &ldquo;lion pic&rdquo;, &ldquo;jungle king&rdquo;, &ldquo;draw house&rdquo;) bole, system turant exact target table + ID call karega!
      </p>
      <form onSubmit={addKeyword} style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 16 }}>
        <input placeholder="Keyword (e.g. jungle king)" value={form.keyword} onChange={(e) => setForm({ ...form, keyword: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1', minWidth: 180 }} required />
        <select value={form.intentHint} onChange={(e) => setForm({ ...form, intentHint: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1' }}>
          <option value="any">Intent: Any</option>
          <option value="photo">Intent: Photo / Quiz</option>
          <option value="draw">Intent: Draw / Color</option>
          <option value="story">Intent: Story</option>
          <option value="teach">Intent: Teach / Learn</option>
        </select>
        <select value={form.targetItemId} onChange={(e) => setForm({ ...form, targetItemId: e.target.value })} style={{ padding: 8, borderRadius: 8, border: '1px solid #cbd5e1', flex: 1, minWidth: 220 }} required>
          <option value="">-- Select Target Item --</option>
          {allItems.slice(0, 350).map((it) => <option key={it.id} value={it.id}>[{it.resource_type}] {it.emoji} {it.title}</option>)}
        </select>
        <button type="submit" style={{ padding: '8px 16px', borderRadius: 8, border: 'none', background: '#0284c7', color: '#fff', fontWeight: 700, cursor: 'pointer' }}>+ Add Route</button>
      </form>

      <div style={{ overflowX: 'auto', border: '1px solid #e2e8f0', borderRadius: 10, background: '#fff' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr style={{ background: '#f8fafc', borderBottom: '2px solid #e2e8f0', textAlign: 'left', color: '#475569', fontSize: 12 }}>
              <th style={{ padding: '10px 12px' }}>Keyword</th>
              <th style={{ padding: '10px 12px' }}>Intent</th>
              <th style={{ padding: '10px 12px' }}>Target Study Item</th>
              <th style={{ padding: '10px 12px' }}>Table</th>
              <th style={{ padding: '10px 12px', width: 75 }}>Priority</th>
              <th style={{ padding: '10px 12px', width: 80, textAlign: 'right' }}>Action</th>
            </tr>
          </thead>
          <tbody>
            {keywords.slice((kwPage - 1) * 50, kwPage * 50).map((k) => (
              <tr key={k.id} style={{ borderBottom: '1px solid #f1f5f9', verticalAlign: 'middle' }}>
                <td style={{ padding: '8px 12px', fontWeight: 700, color: '#0f172a' }}>🔑 &ldquo;{k.keyword}&rdquo;</td>
                <td style={{ padding: '8px 12px', color: '#0284c7', fontWeight: 600 }}>{k.intent_hint}</td>
                <td style={{ padding: '8px 12px' }}>{k.target_emoji} {k.target_title}</td>
                <td style={{ padding: '8px 12px' }}><code style={{ fontSize: 11.5 }}>{k.target_table}</code></td>
                <td style={{ padding: '8px 12px', fontWeight: 600 }}>{k.priority}</td>
                <td style={{ padding: '8px 12px', textAlign: 'right' }}>
                  <button type="button" onClick={() => del(k.id)} style={{ border: 'none', background: '#fee2e2', color: '#b91c1c', borderRadius: 6, padding: '5px 9px', cursor: 'pointer' }}><Trash2 size={12} /></button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <PaginationBar page={kwPage} total={keywords.length} pageSize={50} onPageChange={setKwPage} />
    </div>
  );
}

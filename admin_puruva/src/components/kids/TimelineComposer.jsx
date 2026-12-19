import React, { useEffect, useRef, useState } from 'react';
import { Send, Image as ImageIcon, Gift, Star, BookOpen, Sparkles, Upload, X, Volume2 } from 'lucide-react';

/**
 * Sticky bottom composer for Unified Kids Timeline.
 * Supports @mention autocomplete (e.g. @lion), Study Card picks,
 * Image upload/gallery, Greetings, Star Rewards, and Mystery Boxes.
 */
export default function TimelineComposer({ session, onSent }) {
  const [text, setText] = useState('');
  const [speakAloud, setSpeakAloud] = useState(true);
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState('');
  const [staged, setStaged] = useState(null); // { kind, label, badge, ... }
  const [tray, setTray] = useState(''); // '' | 'image' | 'greeting' | 'reward' | 'mystery_box' | 'study'

  // @mention autocomplete state
  const [mentionQuery, setMentionQuery] = useState(null);
  const [mentionItems, setMentionItems] = useState([]);
  const [mentionIdx, setMentionIdx] = useState(0);
  const [mentionLoading, setMentionLoading] = useState(false);

  // Tray pickers
  const [galleryImages, setGalleryImages] = useState([]);
  const [artSearch, setArtSearch] = useState('');
  const [customImgUrl, setCustomImgUrl] = useState('');
  const [uploading, setUploading] = useState(false);
  const [rewardStars, setRewardStars] = useState(5);
  const [rewardBadge, setRewardBadge] = useState('Super Star Award!');
  const [trayItems, setTrayItems] = useState([]);
  const [traySearch, setTraySearch] = useState('');

  const inputRef = useRef(null);
  const fileRef = useRef(null);

  // Detect @mention token anywhere before cursor
  const updateMentionFromText = (val, cursorPos) => {
    const upto = val.slice(0, cursorPos ?? val.length);
    const m = upto.match(/(?:^|\s)@([^\s@]{0,30})$/);
    if (m) {
      setMentionQuery(m[1]);
      setMentionIdx(0);
    } else {
      setMentionQuery(null);
    }
  };

  useEffect(() => {
    if (mentionQuery === null) {
      setMentionItems([]);
      return;
    }
    let cancelled = false;
    setMentionLoading(true);
    const t = setTimeout(async () => {
      try {
        const res = await fetch(`/api/admin/kids/study-search?q=${encodeURIComponent(mentionQuery)}&limit=12`);
        if (res.ok && !cancelled) {
          const data = await res.json();
          setMentionItems(data.items || []);
        }
      } catch {
        // ignore transient search error
      } finally {
        if (!cancelled) setMentionLoading(false);
      }
    }, 160);
    return () => {
      cancelled = true;
      clearTimeout(t);
    };
  }, [mentionQuery]);

  // Load tray data cleanly when a quick-attach tray opens
  useEffect(() => {
    if (!tray) return;
    let cancelled = false;
    const t = setTimeout(async () => {
      try {
        if (tray === 'image') {
          const res = await fetch(`/api/admin/kids/art-gallery?q=${encodeURIComponent(artSearch)}`);
          if (res.ok && !cancelled) {
            const data = await res.json();
            setGalleryImages(data.images || []);
          }
        } else if (tray === 'greeting' || tray === 'mystery_box' || tray === 'study') {
          const dom = tray === 'study' ? '' : tray;
          const res = await fetch(`/api/admin/kids/study-search?domain=${encodeURIComponent(dom)}&q=${encodeURIComponent(traySearch)}&limit=16`);
          if (res.ok && !cancelled) {
            const data = await res.json();
            setTrayItems(data.items || []);
          }
        }
      } catch {
        // ignore
      }
    }, 150);
    return () => {
      cancelled = true;
      clearTimeout(t);
    };
  }, [tray, artSearch, traySearch]);

  const selectPickerItem = (item, stripAtToken = false) => {
    if (stripAtToken) {
      setText((prev) => prev.replace(/(?:^|\s)@[^\s@]*$/, '').trimStart());
    }
    setMentionQuery(null);
    setTray('');
    if (item.kind === 'mystery_box') {
      setStaged({
        kind: 'mystery_box',
        mysteryBoxId: item.mystery_box_id,
        label: `${item.emoji || '🎁'} ${item.title_en}`,
        badge: 'Mystery Box',
      });
    } else if (item.kind === 'greeting') {
      setStaged({
        kind: 'greeting',
        greetingId: item.greeting_id,
        label: `${item.emoji || '👋'} ${item.title_en}`,
        badge: 'Greeting',
      });
    } else {
      setStaged({
        kind: 'study_card',
        studyItemId: item.study_item_id || item.id,
        label: `${item.emoji || '📚'} ${item.title_en}${item.title_hi ? ` (${item.title_hi})` : ''}`,
        badge: item.item_type || 'study',
      });
    }
    inputRef.current?.focus();
  };

  const handleUploadFile = async (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploading(true);
    setSendError('');
    try {
      const fd = new FormData();
      fd.append('file', file);
      const res = await fetch('/api/admin/kids/upload-media', { method: 'POST', body: fd });
      const data = await res.json().catch(() => ({}));
      if (!res.ok || !data.url) {
        setSendError(data.error || `Upload failed (${res.status})`);
        return;
      }
      setStaged({
        kind: 'image',
        imageUrl: data.url,
        label: `🖼️ ${file.name}`,
        badge: 'Image Upload',
      });
      setTray('');
    } catch (err) {
      setSendError(err?.message || 'Upload failed');
    } finally {
      setUploading(false);
      e.target.value = '';
    }
  };

  const sendPayload = async (override = null) => {
    if (!session?.session_key || sending) return;
    const payload = override || {
      kind: staged?.kind || 'text',
      text: text.trim(),
      imageUrl: staged?.imageUrl,
      studyItemId: staged?.studyItemId,
      mysteryBoxId: staged?.mysteryBoxId,
      greetingId: staged?.greetingId,
      starsDelta: staged?.starsDelta || 0,
      badgeTitle: staged?.badgeTitle,
      speakAloud,
    };

    if (payload.kind === 'text' && !payload.text) return;

    setSending(true);
    setSendError('');
    try {
      const res = await fetch(`/api/admin/kids/sessions/${encodeURIComponent(session.session_key)}/send`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        setSendError(data.error || `Send failed (${res.status})`);
        return;
      }
      setText('');
      setStaged(null);
      setMentionQuery(null);
      setTray('');
      if (data.message && onSent) onSent(data.message);
    } catch (err) {
      setSendError(err?.message || 'Failed to send');
    } finally {
      setSending(false);
    }
  };

  const handleKeyDown = (e) => {
    if (mentionQuery !== null && mentionItems.length > 0) {
      if (e.key === 'ArrowDown') {
        e.preventDefault();
        setMentionIdx((i) => (i + 1) % mentionItems.length);
        return;
      }
      if (e.key === 'ArrowUp') {
        e.preventDefault();
        setMentionIdx((i) => (i - 1 + mentionItems.length) % mentionItems.length);
        return;
      }
      if (e.key === 'Enter' || e.key === 'Tab') {
        e.preventDefault();
        selectPickerItem(mentionItems[mentionIdx], true);
        return;
      }
      if (e.key === 'Escape') {
        setMentionQuery(null);
        return;
      }
    }
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      sendPayload();
    }
  };

  if (!session) return null;

  return (
    <div style={{ position: 'relative', flexShrink: 0, borderTop: '1px solid #1e293b', background: '#0b1120', padding: '10px 14px' }}>
      {/* @mention floating autocomplete popover */}
      {mentionQuery !== null && (
        <div style={{
          position: 'absolute',
          left: '14px',
          right: '14px',
          bottom: '100%',
          marginBottom: '6px',
          background: '#1e293b',
          border: '1px solid #4f46e5',
          borderRadius: '10px',
          boxShadow: '0 10px 30px rgba(0,0,0,0.55)',
          maxHeight: '240px',
          overflowY: 'auto',
          zIndex: 30,
          padding: '6px',
        }}>
          <div style={{ fontSize: '11px', color: '#94a3b8', padding: '2px 8px 6px', display: 'flex', justifyContent: 'space-between' }}>
            <span>@ Study / Card Quick Search {mentionQuery ? `("${mentionQuery}")` : ''}</span>
            <span>↑↓ Select • Enter Attach • Esc Close</span>
          </div>
          {mentionLoading && mentionItems.length === 0 && (
            <div style={{ fontSize: '12px', color: '#cbd5e1', padding: '8px' }}>Searching study catalog...</div>
          )}
          {!mentionLoading && mentionItems.length === 0 && (
            <div style={{ fontSize: '12px', color: '#94a3b8', padding: '8px' }}>No matching study item found. Try @lion, @apple, @puzzle, @story...</div>
          )}
          {mentionItems.map((it, i) => (
            <button
              key={it.id}
              type="button"
              onClick={() => selectPickerItem(it, true)}
              style={{
                width: '100%',
                textAlign: 'left',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: '8px',
                padding: '7px 10px',
                borderRadius: '7px',
                border: 'none',
                background: i === mentionIdx ? 'rgba(99, 102, 241, 0.35)' : 'transparent',
                color: '#f8fafc',
                cursor: 'pointer',
                fontSize: '12.5px',
              }}
            >
              <span style={{ display: 'flex', alignItems: 'center', gap: '8px', minWidth: 0 }}>
                <span style={{ fontSize: '16px' }}>{it.emoji || '🌟'}</span>
                <span style={{ fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                  {it.title_en}
                </span>
                {it.title_hi && (
                  <span style={{ color: '#94a3b8', fontSize: '11.5px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                    ({it.title_hi})
                  </span>
                )}
              </span>
              <span style={{ fontSize: '10px', fontWeight: 700, padding: '2px 7px', borderRadius: '999px', background: 'rgba(15,23,42,0.75)', color: '#a5b4fc', textTransform: 'uppercase', flexShrink: 0 }}>
                {it.item_type}
              </span>
            </button>
          ))}
        </div>
      )}

      {/* Expandable quick-attach tray */}
      {tray && (
        <div style={{ marginBottom: '8px', padding: '10px', borderRadius: '8px', background: '#111827', border: '1px solid #334155' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
            <strong style={{ fontSize: '12px', color: '#e2e8f0' }}>
              {tray === 'image' && '🖼️ Send Image (Upload, Library, or URL)'}
              {tray === 'greeting' && '👋 Send Greeting Card'}
              {tray === 'reward' && '⭐ Send Star Reward & Fireworks'}
              {tray === 'mystery_box' && '🎁 Drop Scratchable Mystery Box'}
              {tray === 'study' && '📚 Browse All Study Materials'}
            </strong>
            <button type="button" onClick={() => setTray('')} style={{ background: 'none', border: 'none', color: '#94a3b8', cursor: 'pointer' }}>
              <X size={14} />
            </button>
          </div>

          {tray === 'image' && (
            <div style={{ display: 'grid', gap: '8px' }}>
              <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap', alignItems: 'center' }}>
                <input ref={fileRef} type="file" accept="image/*" style={{ display: 'none' }} onChange={handleUploadFile} />
                <button
                  type="button"
                  disabled={uploading}
                  onClick={() => fileRef.current?.click()}
                  style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '5px 10px', borderRadius: '6px', border: '1px solid #3b82f6', background: 'rgba(59,130,246,0.18)', color: '#93c5fd', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer' }}
                >
                  <Upload size={13} />
                  {uploading ? 'Uploading...' : 'Upload Image'}
                </button>
                <input
                  type="text"
                  value={customImgUrl}
                  onChange={(e) => setCustomImgUrl(e.target.value)}
                  placeholder="Or paste https:// image URL..."
                  style={{ flex: 1, minWidth: '160px', padding: '5px 8px', borderRadius: '6px', border: '1px solid #334155', background: '#0f172a', color: '#f8fafc', fontSize: '12px' }}
                />
                <button
                  type="button"
                  disabled={!customImgUrl.trim()}
                  onClick={() => {
                    setStaged({ kind: 'image', imageUrl: customImgUrl.trim(), label: '🖼️ Custom URL Image', badge: 'Image URL' });
                    setCustomImgUrl('');
                    setTray('');
                  }}
                  style={{ padding: '5px 10px', borderRadius: '6px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '11.5px', fontWeight: 600, cursor: 'pointer' }}
                >
                  Attach URL
                </button>
              </div>
              <input
                type="text"
                value={artSearch}
                onChange={(e) => setArtSearch(e.target.value)}
                placeholder="Filter built-in Kids Art (e.g. lion, apple, mango, owl)..."
                style={{ padding: '4px 8px', borderRadius: '6px', border: '1px solid #334155', background: '#0f172a', color: '#f8fafc', fontSize: '11.5px' }}
              />
              <div style={{ display: 'flex', gap: '6px', overflowX: 'auto', paddingBottom: '4px' }}>
                {galleryImages.map((img) => (
                  <button
                    key={img.url}
                    type="button"
                    title={img.name}
                    onClick={() => {
                      setStaged({ kind: 'image', imageUrl: img.url, label: `🖼️ ${img.name}`, badge: 'Kids Art' });
                      setTray('');
                    }}
                    style={{ flexShrink: 0, width: '58px', padding: '3px', borderRadius: '6px', border: '1px solid #334155', background: '#0f172a', cursor: 'pointer' }}
                  >
                    <img src={img.url} alt={img.name} style={{ width: '50px', height: '42px', objectFit: 'contain', borderRadius: '4px' }} />
                    <div style={{ fontSize: '9px', color: '#cbd5e1', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>{img.name.replace('.png', '')}</div>
                  </button>
                ))}
              </div>
            </div>
          )}

          {tray === 'reward' && (
            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', alignItems: 'center' }}>
              {[2, 5, 10, 20].map((n) => (
                <button
                  key={n}
                  type="button"
                  onClick={() => setRewardStars(n)}
                  style={{
                    padding: '4px 10px',
                    borderRadius: '999px',
                    border: '1px solid #f59e0b',
                    background: rewardStars === n ? '#d97706' : 'rgba(245,158,11,0.14)',
                    color: '#fef3c7',
                    fontSize: '11.5px',
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  +{n} ⭐
                </button>
              ))}
              <input
                type="text"
                value={rewardBadge}
                onChange={(e) => setRewardBadge(e.target.value)}
                placeholder="Badge title..."
                style={{ flex: 1, minWidth: '140px', padding: '5px 8px', borderRadius: '6px', border: '1px solid #334155', background: '#0f172a', color: '#f8fafc', fontSize: '12px' }}
              />
              <button
                type="button"
                disabled={sending}
                onClick={() => sendPayload({
                  kind: 'reward_stars',
                  starsDelta: rewardStars,
                  badgeTitle: rewardBadge,
                  text: text.trim(),
                  speakAloud,
                })}
                style={{ padding: '5px 12px', borderRadius: '6px', border: 'none', background: '#16a34a', color: '#fff', fontSize: '11.5px', fontWeight: 700, cursor: 'pointer' }}
              >
                Award +{rewardStars} ⭐ Now
              </button>
            </div>
          )}

          {(tray === 'greeting' || tray === 'mystery_box' || tray === 'study') && (
            <div style={{ display: 'grid', gap: '6px' }}>
              <input
                type="text"
                value={traySearch}
                onChange={(e) => setTraySearch(e.target.value)}
                placeholder={`Search ${tray.replace('_', ' ')}...`}
                style={{ padding: '5px 8px', borderRadius: '6px', border: '1px solid #334155', background: '#0f172a', color: '#f8fafc', fontSize: '12px' }}
              />
              <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap', maxHeight: '115px', overflowY: 'auto' }}>
                {trayItems.map((it) => (
                  <button
                    key={it.id}
                    type="button"
                    onClick={() => selectPickerItem(it, false)}
                    style={{
                      padding: '4px 9px',
                      borderRadius: '7px',
                      border: '1px solid #334155',
                      background: '#1e293b',
                      color: '#f1f5f9',
                      fontSize: '11.5px',
                      cursor: 'pointer',
                      display: 'flex',
                      alignItems: 'center',
                      gap: '5px',
                    }}
                  >
                    <span>{it.emoji || '🌟'}</span>
                    <span>{it.title_en}</span>
                    <span style={{ fontSize: '9.5px', color: '#93c5fd' }}>({it.item_type})</span>
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>
      )}

      {/* Quick attach bar */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '6px', marginBottom: '7px', flexWrap: 'wrap' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '5px', flexWrap: 'wrap' }}>
          {[
            ['image', ImageIcon, 'Image', '#38bdf8'],
            ['greeting', Sparkles, 'Greeting', '#f472b6'],
            ['reward', Star, 'Reward', '#fbbf24'],
            ['mystery_box', Gift, 'Mystery Box', '#c084fc'],
            ['study', BookOpen, '@Study Card', '#60a5fa'],
          ].map(([id, IconComp, lbl, clr]) => (
            <button
              key={id}
              type="button"
              onClick={() => {
                setTraySearch('');
                setTray((prev) => (prev === id ? '' : id));
              }}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '4px',
                padding: '3px 8px',
                borderRadius: '6px',
                border: `1px solid ${tray === id ? clr : '#334155'}`,
                background: tray === id ? 'rgba(99,102,241,0.22)' : '#1e293b',
                color: clr,
                fontSize: '11px',
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              <IconComp size={12} />
              <span>{lbl}</span>
            </button>
          ))}
        </div>
        <button
          type="button"
          onClick={() => setSpeakAloud((v) => !v)}
          title={speakAloud ? 'Speak on Kid app: ON' : 'Speak on Kid app: OFF'}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '4px',
            padding: '4px 8px',
            borderRadius: '6px',
            border: `1px solid ${speakAloud ? '#34d399' : '#475569'}`,
            background: speakAloud ? 'rgba(16,185,129,0.18)' : 'rgba(148,163,184,0.1)',
            color: speakAloud ? '#34d399' : '#94a3b8',
            fontSize: '11px',
            fontWeight: 600,
            whiteSpace: 'nowrap',
            cursor: 'pointer',
          }}
        >
          <Volume2 size={13} />
          <span>{speakAloud ? 'Mic ON' : 'Mic OFF'}</span>
        </button>
      </div>

      {/* Staged non-text attachment chip */}
      {staged && (
        <div style={{
          display: 'inline-flex',
          alignItems: 'center',
          gap: '7px',
          marginBottom: '6px',
          padding: '4px 10px',
          borderRadius: '999px',
          background: 'rgba(79, 70, 229, 0.25)',
          border: '1px solid #6366f1',
          color: '#e0e7ff',
          fontSize: '11.5px',
          fontWeight: 600,
        }}>
          <span>{staged.label}</span>
          <code style={{ fontSize: '10px', color: '#a5b4fc' }}>{staged.badge}</code>
          <button type="button" onClick={() => setStaged(null)} style={{ background: 'none', border: 'none', color: '#fca5a5', cursor: 'pointer', padding: 0, display: 'flex' }}>
            <X size={13} />
          </button>
        </div>
      )}

      {sendError && (
        <div style={{ fontSize: '11.5px', color: '#fca5a5', marginBottom: '5px' }}>{sendError}</div>
      )}

      {/* Main message input + Send button */}
      <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
        <input
          ref={inputRef}
          type="text"
          value={text}
          onChange={(e) => {
            setText(e.target.value);
            updateMentionFromText(e.target.value, e.target.selectionStart);
          }}
          onClick={(e) => updateMentionFromText(e.target.value, e.target.selectionStart)}
          onKeyDown={handleKeyDown}
          placeholder={`Message ${session.child_name || 'Kid'}... Type @lion for study card`}
          style={{
            flex: 1,
            padding: '8px 12px',
            borderRadius: '8px',
            border: '1px solid #334155',
            background: '#1e293b',
            color: '#f8fafc',
            fontSize: '12.5px',
          }}
        />
        <button
          type="button"
          disabled={sending || (!text.trim() && !staged)}
          onClick={() => sendPayload()}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '5px',
            padding: '8px 14px',
            borderRadius: '8px',
            border: 'none',
            background: sending || (!text.trim() && !staged) ? '#334155' : 'linear-gradient(135deg, #4f46e5, #7c3aed)',
            color: '#ffffff',
            fontSize: '12.5px',
            fontWeight: 700,
            cursor: sending || (!text.trim() && !staged) ? 'not-allowed' : 'pointer',
          }}
        >
          <Send size={13} />
          <span>{sending ? 'Sending...' : 'Send'}</span>
        </button>
      </div>
    </div>
  );
}

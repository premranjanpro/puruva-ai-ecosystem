import React, { useEffect, useState } from "react";
import KidsModal from "../KidsModal";
import MobileStudyPreviewModal from "./MobileStudyPreviewModal";
import PaginationBar from "./PaginationBar";

const EMOTIONS = ["happy", "excited", "curious", "playful", "caring", "proud"];
const TOOLS = [
  "narrate_story",
  "launch_random_game",
  "start_visual_image_quiz",
  "show_alphabet_flashcard",
  "start_jigsaw_puzzle",
];
const TIME_SLOTS = ["any", "morning", "afternoon", "evening"];
const VISIT_STAGES = ["any", "first_time", "returning"];

function parseTranslations(raw) {
  try {
    const arr = typeof raw === "string" ? JSON.parse(raw) : raw;
    return Array.isArray(arr) ? arr : [];
  } catch {
    return [];
  }
}

export default function GreetingsPage() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");
  const [editing, setEditing] = useState(null);
  const [saving, setSaving] = useState(false);
  const [page, setPage] = useState(1);
  const [previewItem, setPreviewItem] = useState(null);

  const load = async () => {
    setLoading(true);
    try {
      const res = await fetch("/api/admin/kids/greetings");
      if (res.ok) {
        const data = await res.json();
        setItems(data.items || []);
      }
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const openNew = () => {
    setEditing({
      title: "",
      emotion: "happy",
      suggested_tool: "narrate_story",
      suggested_topic: "",
      time_slot: "any",
      visit_stage: "any",
      is_active: true,
      translations: [
        { language_code: "hinglish", template_text: "Namaste {name} {gender_word}! Aaj kya masti karein?" },
        { language_code: "en", template_text: "Hello {name} {gender_word}! What shall we play today?" },
      ],
    });
  };

  const openEdit = (it) => {
    setEditing({
      ...it,
      translations: parseTranslations(it.translations_json),
    });
  };

  const save = async () => {
    if (!editing) return;
    setSaving(true);
    try {
      const payload = {
        title: editing.title || "Greeting",
        emotion: editing.emotion,
        suggestedTool: editing.suggested_tool,
        suggestedTopic: editing.suggested_topic,
        timeSlot: editing.time_slot,
        visitStage: editing.visit_stage,
        isActive: editing.is_active,
        translations: (editing.translations || []).map((t) => ({
          languageCode: t.language_code,
          templateText: t.template_text,
        })),
      };
      const url = editing.id
        ? `/api/admin/kids/greetings/${editing.id}`
        : "/api/admin/kids/greetings";
      const method = editing.id ? "PUT" : "POST";
      const res = await fetch(url, {
        method,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        setEditing(null);
        await load();
      }
    } finally {
      setSaving(false);
    }
  };

  const remove = async (id) => {
    if (!window.confirm("Delete this greeting?")) return;
    await fetch(`/api/admin/kids/greetings/${id}`, { method: "DELETE" });
    await load();
  };

  const filtered = items.filter((it) => {
    if (!search.trim()) return true;
    const q = search.toLowerCase();
    return (
      (it.title || "").toLowerCase().includes(q) ||
      (it.emotion || "").toLowerCase().includes(q) ||
      (it.suggested_tool || "").toLowerCase().includes(q) ||
      (it.visit_stage || "").toLowerCase().includes(q)
    );
  });

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: 10 }}>
        <div>
          <h3 style={{ margin: 0, fontSize: 17, fontWeight: 800 }}>
            👋 Greetings &amp; Openers ({items.length})
          </h3>
          <div style={{ fontSize: 12, color: "#64748b" }}>
            Emotion-tagged openers with <code>{"{name}"}</code> &amp; <code>{"{gender_word}"}</code> placeholders, <code>visit_stage</code> &amp; linked follow-up tools (No Embeddings).
          </div>
        </div>
        <div style={{ display: "flex", gap: 8 }}>
          <input
            placeholder="Search greeting, emotion, tool..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            style={{ padding: "7px 12px", borderRadius: 8, border: "1px solid #cbd5e1", fontSize: 12.5, minWidth: 220 }}
          />
          <button
            onClick={openNew}
            style={{ padding: "8px 14px", borderRadius: 8, border: "none", background: "#2563eb", color: "#fff", fontWeight: 700, fontSize: 12.5, cursor: "pointer" }}
          >
            + Add Greeting
          </button>
        </div>
      </div>

      {loading ? (
        <div style={{ padding: 20, color: "#64748b" }}>Loading greetings...</div>
      ) : (
        <div style={{ overflowX: "auto", border: "1px solid #e2e8f0", borderRadius: 10 }}>
          <table style={{ width: "100%", borderCollapse: "collapse", fontSize: 12.5 }}>
            <thead>
              <tr style={{ background: "#f8fafc", textAlign: "left" }}>
                <th style={th}>ID</th>
                <th style={th}>Title</th>
                <th style={th}>Emotion</th>
                <th style={th}>Stage / Slot</th>
                <th style={th}>Linked Tool</th>
                <th style={th}>Sample Text</th>
                <th style={th}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {filtered.slice((page - 1) * 50, page * 50).map((it) => {
                const trs = parseTranslations(it.translations_json);
                const preview = trs[0]?.template_text || "—";
                return (
                  <tr key={it.id} style={{ borderBottom: "1px solid #e2e8f0" }}>
                    <td style={td}>#{it.id}</td>
                    <td style={td}><strong>{it.title}</strong></td>
                    <td style={td}>
                      <span style={{ background: "#fef3c7", color: "#92400e", padding: "2px 8px", borderRadius: 999, fontWeight: 700, fontSize: 11 }}>
                        {it.emotion}
                      </span>
                    </td>
                    <td style={td}>
                      <code>{it.visit_stage}</code> • <code>{it.time_slot}</code>
                    </td>
                    <td style={td}>
                      <code>{it.suggested_tool}</code>
                    </td>
                    <td style={{ ...td, maxWidth: 280, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>
                      {preview}
                    </td>
                    <td style={{ ...td, whiteSpace: "nowrap" }}>
                      <button type="button" onClick={() => setPreviewItem({ ...it, preview_text: preview })} style={{ padding: "5px 10px", borderRadius: 6, border: "none", background: "#ede9fe", color: "#5b21b6", fontWeight: 700, fontSize: 12, cursor: "pointer", marginRight: 6 }}>📱 View</button>
                      <button onClick={() => openEdit(it)} style={btnEdit}>✏️ Edit</button>
                      <button onClick={() => remove(it.id)} style={btnDel}>🗑️</button>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
      <PaginationBar page={page} total={filtered.length} pageSize={50} onPageChange={setPage} />

      {previewItem && (
        <MobileStudyPreviewModal item={previewItem} itemType="greetings" onClose={() => setPreviewItem(null)} />
      )}

      {editing && (
        <KidsModal
          open={true}
          title={editing.id ? `✏️ Edit Greeting #${editing.id}` : "+ Add Greeting"}
          onClose={() => setEditing(null)}
          maxWidth="760px"
        >
          <div style={{ display: "grid", gap: 10, fontSize: 13 }}>
            <input
              placeholder="Title"
              value={editing.title || ""}
              onChange={(e) => setEditing({ ...editing, title: e.target.value })}
              style={inp}
            />
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr 1fr", gap: 8 }}>
              <select value={editing.emotion} onChange={(e) => setEditing({ ...editing, emotion: e.target.value })} style={inp}>
                {EMOTIONS.map((em) => <option key={em} value={em}>{em}</option>)}
              </select>
              <select value={editing.visit_stage} onChange={(e) => setEditing({ ...editing, visit_stage: e.target.value })} style={inp}>
                {VISIT_STAGES.map((vs) => <option key={vs} value={vs}>{vs}</option>)}
              </select>
              <select value={editing.time_slot} onChange={(e) => setEditing({ ...editing, time_slot: e.target.value })} style={inp}>
                {TIME_SLOTS.map((ts) => <option key={ts} value={ts}>{ts}</option>)}
              </select>
              <select value={editing.suggested_tool} onChange={(e) => setEditing({ ...editing, suggested_tool: e.target.value })} style={inp}>
                {TOOLS.map((tl) => <option key={tl} value={tl}>{tl}</option>)}
              </select>
            </div>
            <input
              placeholder="Suggested Topic (e.g. jungle, space, numbers)"
              value={editing.suggested_topic || ""}
              onChange={(e) => setEditing({ ...editing, suggested_topic: e.target.value })}
              style={inp}
            />
            <div style={{ fontWeight: 700, marginTop: 4 }}>Translations (use {"{name}"} &amp; {"{gender_word}"}):</div>
            {(editing.translations || []).map((tr, idx) => (
              <div key={idx} style={{ display: "grid", gridTemplateColumns: "120px 1fr", gap: 8 }}>
                <input
                  value={tr.language_code}
                  onChange={(e) => {
                    const next = [...editing.translations];
                    next[idx] = { ...next[idx], language_code: e.target.value };
                    setEditing({ ...editing, translations: next });
                  }}
                  style={inp}
                />
                <textarea
                  rows={2}
                  value={tr.template_text}
                  onChange={(e) => {
                    const next = [...editing.translations];
                    next[idx] = { ...next[idx], template_text: e.target.value };
                    setEditing({ ...editing, translations: next });
                  }}
                  style={inp}
                />
              </div>
            ))}
            <button
              type="button"
              onClick={() =>
                setEditing({
                  ...editing,
                  translations: [...(editing.translations || []), { language_code: "hi", template_text: "" }],
                })
              }
              style={{ alignSelf: "start", padding: "5px 10px", borderRadius: 6, border: "1px solid #cbd5e1", background: "#f8fafc", cursor: "pointer", fontSize: 12 }}
            >
              + Add Language
            </button>
            <div style={{ display: "flex", justifyContent: "flex-end", gap: 8, marginTop: 8 }}>
              <button onClick={() => setEditing(null)} style={{ padding: "8px 14px", borderRadius: 8, border: "1px solid #cbd5e1", background: "#fff", cursor: "pointer" }}>
                Cancel
              </button>
              <button onClick={save} disabled={saving} style={{ padding: "8px 16px", borderRadius: 8, border: "none", background: "#2563eb", color: "#fff", fontWeight: 700, cursor: "pointer" }}>
                {saving ? "Saving..." : "💾 Save Greeting"}
              </button>
            </div>
          </div>
        </KidsModal>
      )}
    </div>
  );
}

const th = { padding: "8px 10px", borderBottom: "1px solid #cbd5e1", fontWeight: 700 };
const td = { padding: "8px 10px" };
const inp = { padding: "7px 10px", borderRadius: 8, border: "1px solid #cbd5e1", fontSize: 12.5, width: "100%" };
const btnEdit = { padding: "5px 9px", borderRadius: 6, border: "none", background: "#e0f2fe", color: "#0369a1", fontWeight: 700, fontSize: 11.5, cursor: "pointer", marginRight: 6 };
const btnDel = { padding: "5px 8px", borderRadius: 6, border: "none", background: "#fee2e2", color: "#b91c1c", cursor: "pointer", fontSize: 11.5 };

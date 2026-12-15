import React, { useState } from "react";

export default function MobileStudyPreviewModal({ item, itemType, onClose }) {
  const [sceneIdx, setSceneIdx] = useState(0);
  const [tableStep, setTableStep] = useState(1);

  if (!item) return null;

  const title = item.title_en || item.title_hi || item.title || "Study Item";
  const emoji = item.emoji || "✨";
  const rawImgUrl =
    item.image_url ||
    item.cover_image_url ||
    item.svg_url ||
    item.thumbnail_url ||
    "";
  const imgUrl = (() => {
    if (itemType === "counting" || item.item_type === "counting") {
      const n = Number(item.number_value || String(title || item.id || "").match(/\d+/)?.[0] || 1);
      return `/kids_assets/3d/counting/count_${String(Math.min(100, Math.max(1, n))).padStart(3, "0")}.svg`;
    }
    if (itemType === "maths_tables" || item.item_type === "maths_table") {
      const n = Number(item.table_number || String(title || item.id || "").match(/\d+/)?.[0] || 1);
      return `/kids_assets/3d/tables/table_${String(Math.min(20, Math.max(1, n))).padStart(2, "0")}.svg`;
    }
    if (itemType === "rhymes" || item.item_type === "rhyme") {
      const t = String(title || "").toLowerCase();
      const key = t.includes("machli") ? "machli" : t.includes("chanda") ? "chanda" : t.includes("titli") ? "titli" : t.includes("morni") ? "morni" : t.includes("bandar") ? "bandar" : "default";
      return `/kids_assets/3d/rhymes/${key}.svg`;
    }
    return rawImgUrl;
  })();
  const scenes = Array.isArray(item.scenes) ? item.scenes : [];
  const activeScene = scenes[sceneIdx] || null;

  return (
    <div
      style={{
        position: "fixed",
        inset: 0,
        backgroundColor: "rgba(15, 23, 42, 0.72)",
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        zIndex: 9999,
        padding: 16,
      }}
      onClick={onClose}
    >
      {/* Mobile Phone Frame */}
      <div
        style={{
          width: 360,
          maxWidth: "100%",
          height: 700,
          maxHeight: "92vh",
          backgroundColor: "#0f172a",
          borderRadius: 34,
          border: "6px solid #334155",
          boxShadow: "0 25px 60px rgba(0,0,0,0.45)",
          display: "flex",
          flexDirection: "column",
          overflow: "hidden",
          position: "relative",
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Top Bar */}
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            padding: "12px 16px 6px",
            color: "#e2e8f0",
            fontSize: 12,
          }}
        >
          <span style={{ background: "#1e293b", padding: "3px 10px", borderRadius: 999, fontWeight: 700, color: "#fbbf24" }}>
            ⭐ {item.reward_stars ?? 5}
          </span>
          <span style={{ fontSize: 11, color: "#94a3b8" }}>Puruva Kids App Preview</span>
          <button
            onClick={onClose}
            style={{
              background: "#1e293b",
              color: "#fff",
              border: "1px solid #475569",
              borderRadius: 999,
              padding: "3px 10px",
              cursor: "pointer",
              fontWeight: 700,
              fontSize: 11,
            }}
          >
            ✕
          </button>
        </div>

        {/* AI Agent Avatar Header */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            padding: "10px 16px 14px",
            gap: 6,
          }}
        >
          <div
            style={{
              width: 72,
              height: 72,
              borderRadius: "50%",
              background: "radial-gradient(circle, #6366f1 0%, #312e81 100%)",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              fontSize: 34,
              border: "3px solid #a5b4fc",
              boxShadow: "0 0 20px rgba(99, 102, 241, 0.5)",
            }}
          >
            🤖
          </div>
          <div style={{ color: "#5eead4", fontSize: 12, fontWeight: 600, textAlign: "center" }}>
            &ldquo;Chalo {title} dekhte hain!&rdquo;
          </div>
          <div
            style={{
              fontSize: 10.5,
              color: "#6ee7b7",
              border: "1px solid #065f46",
              background: "rgba(6, 95, 70, 0.3)",
              padding: "2px 10px",
              borderRadius: 999,
            }}
          >
            🎙️ Listening / Speaking
          </div>
        </div>

        {/* Bottom Sheet */}
        <div
          style={{
            flex: 1,
            backgroundColor: "#1e1b4b",
            borderTopLeftRadius: 24,
            borderTopRightRadius: 24,
            borderTop: "1px solid #4338ca",
            padding: 16,
            display: "flex",
            flexDirection: "column",
            gap: 10,
            overflowY: "auto",
            color: "#f8fafc",
          }}
        >
          {/* Single-line Title */}
          <div
            style={{
              fontSize: 15,
              fontWeight: 800,
              whiteSpace: "nowrap",
              overflow: "hidden",
              textOverflow: "ellipsis",
            }}
            title={title}
          >
            {emoji} {title}
          </div>

          {/* Story Scene Carousel */}
          {scenes.length > 0 ? (
            <>
              <div
                style={{
                  borderRadius: 14,
                  overflow: "hidden",
                  background: "#0f172a",
                  border: "1px solid #312e81",
                  minHeight: 150,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                }}
              >
                {activeScene?.scene_image_url || activeScene?.image_url || imgUrl ? (
                  <img
                    src={activeScene?.scene_image_url || activeScene?.image_url || imgUrl}
                    alt={title}
                    style={{ width: "100%", height: 165, objectFit: "cover" }}
                  />
                ) : (
                  <div style={{ fontSize: 48 }}>{emoji}</div>
                )}
              </div>
              <div style={{ fontSize: 12.5, lineHeight: 1.5, color: "#e2e8f0", background: "#0f172a", padding: 10, borderRadius: 10 }}>
                {activeScene?.narration_hi || activeScene?.narration_en || activeScene?.text || "Scene narration..."}
              </div>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <button
                  disabled={sceneIdx === 0}
                  onClick={() => setSceneIdx((i) => Math.max(0, i - 1))}
                  style={navBtn(sceneIdx === 0)}
                >
                  ◀ Prev
                </button>
                <span style={{ fontSize: 11, color: "#94a3b8" }}>
                  Scene {sceneIdx + 1} / {scenes.length}
                </span>
                <button
                  disabled={sceneIdx >= scenes.length - 1}
                  onClick={() => setSceneIdx((i) => Math.min(scenes.length - 1, i + 1))}
                  style={navBtn(sceneIdx >= scenes.length - 1)}
                >
                  Next ▶
                </button>
              </div>
              {(item.moral_hi || item.moral_en) && (
                <div style={{ background: "rgba(234, 179, 8, 0.14)", border: "1px solid #ca8a04", borderRadius: 10, padding: 10, fontSize: 12 }}>
                  <div style={{ fontWeight: 800, color: "#facc15", fontSize: 11 }}>⭐ SEEKH / MORAL</div>
                  <div style={{ marginTop: 3 }}>{item.moral_hi || item.moral_en}</div>
                </div>
              )}
            </>
          ) : (
            <>
              {/* Generic / Quiz / Puzzle / Drawing 3D Image */}
              <div
                style={{
                  borderRadius: 14,
                  overflow: "hidden",
                  background: "#0f172a",
                  border: "1px solid #312e81",
                  minHeight: 160,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                }}
              >
                {(itemType === "maths_tables" || item.item_type === "maths_table") ? (() => {
                  const baseNum = Number(item.table_number || String(title).match(/\d+/)?.[0] || 1);
                  const colors = ["#6366f1","#ec4899","#f59e0b","#10b981","#3b82f6","#8b5cf6","#ef4444","#14b8a6"];
                  const bg = colors[(tableStep - 1) % colors.length];
                  return (
                    <div
                      style={{
                        width: 170,
                        height: 170,
                        borderRadius: 24,
                        background: bg,
                        display: "flex",
                        flexDirection: "column",
                        alignItems: "center",
                        justifyContent: "center",
                        boxShadow: "0 10px 25px rgba(0,0,0,0.35)",
                        border: "3px solid rgba(255,255,255,0.25)",
                      }}
                    >
                      <div style={{ fontSize: 48, fontWeight: 900, color: "#fff", lineHeight: 1 }}>
                        {baseNum}×{tableStep}
                      </div>
                      <div style={{ fontSize: 20, fontWeight: 800, color: "#fef08a", marginTop: 8 }}>
                        = {baseNum * tableStep}
                      </div>
                    </div>
                  );
                })() : imgUrl ? (
                  <img src={imgUrl} alt={title} style={{ width: "100%", height: 180, objectFit: "contain" }} />
                ) : (
                  <div style={{ fontSize: 56 }}>{emoji}</div>
                )}
              </div>

              {item.title_hi && (
                <div style={{ fontSize: 13, color: "#a5b4fc", fontWeight: 600 }}>{item.title_hi}</div>
              )}

              {(itemType === "maths_tables" || item.item_type === "maths_table") && (() => {
                const baseNum = Number(item.table_number || String(title).match(/\d+/)?.[0] || 1);
                return (
                  <div style={{ background: "#0f172a", border: "1px solid #312e81", borderRadius: 12, padding: 12, display: "flex", flexDirection: "column", gap: 8 }}>
                    <div style={{ fontSize: 18, fontWeight: 800, textAlign: "center", color: "#fbbf24" }}>
                      {baseNum} × {tableStep} = {baseNum * tableStep}
                    </div>
                    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                      <button disabled={tableStep <= 1} onClick={() => setTableStep((s) => Math.max(1, s - 1))} style={navBtn(tableStep <= 1)}>
                        ◀ Prev
                      </button>
                      <span style={{ fontSize: 11, color: "#94a3b8" }}>Step {tableStep} / 10</span>
                      <button disabled={tableStep >= 10} onClick={() => setTableStep((s) => Math.min(10, s + 1))} style={navBtn(tableStep >= 10)}>
                        Next ▶
                      </button>
                    </div>
                  </div>
                );
              })()}

              {(item.question_en || item.question_hi || item.description_en) && (
                <div style={{ background: "#0f172a", padding: 10, borderRadius: 10, fontSize: 12.5, lineHeight: 1.45 }}>
                  {item.question_hi || item.question_en || item.description_en}
                </div>
              )}

              {Array.isArray(item.options) && item.options.length > 0 && (
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 6 }}>
                  {item.options.map((opt, idx) => (
                    <div
                      key={idx}
                      style={{
                        background: "#312e81",
                        border: "1px solid #4f46e5",
                        borderRadius: 8,
                        padding: "7px 10px",
                        fontSize: 12,
                        fontWeight: 600,
                        textAlign: "center",
                      }}
                    >
                      {typeof opt === "string" ? opt : opt?.label || opt?.text || JSON.stringify(opt)}
                    </div>
                  ))}
                </div>
              )}

              <div style={{ fontSize: 11, color: "#94a3b8", marginTop: "auto" }}>
                Type: <code>{itemType || item.item_type || "study"}</code> • Group: {item.group_name || "General"}
              </div>
            </>
          )}
        </div>
      </div>
    </div>
  );
}

const navBtn = (disabled) => ({
  padding: "5px 12px",
  borderRadius: 8,
  border: "1px solid #4f46e5",
  background: disabled ? "#1e293b" : "#4f46e5",
  color: disabled ? "#64748b" : "#fff",
  fontSize: 11.5,
  fontWeight: 700,
  cursor: disabled ? "not-allowed" : "pointer",
});

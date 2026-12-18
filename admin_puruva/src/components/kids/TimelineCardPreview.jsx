import React from "react";

function safeParse(val) {
  if (!val) return null;
  if (typeof val === "object") return val;
  try {
    return JSON.parse(val);
  } catch {
    return null;
  }
}

export default function TimelineCardPreview({ msg, onPreviewImage }) {
  const mType = (msg?.msg_type || "text").toLowerCase();
  const payload = safeParse(msg?.payload_json);
  if (!payload && mType === "text") return null;

  if (mType === "image" && payload?.imageUrl) {
    return (
      <div style={{ marginTop: 8 }}>
        <img
          src={payload.imageUrl}
          alt={payload.caption || "Admin Image"}
          onClick={() => onPreviewImage?.(payload.imageUrl, payload.caption || "🖼️ Pushed Image")}
          style={{
            maxWidth: 220,
            maxHeight: 160,
            objectFit: "contain",
            borderRadius: 10,
            background: "#0b1120",
            border: "1px solid #334155",
            cursor: "zoom-in",
          }}
        />
      </div>
    );
  }

  if (mType === "reward_stars" && payload) {
    return (
      <div
        style={{
          marginTop: 8,
          padding: "8px 12px",
          borderRadius: 10,
          background: "linear-gradient(135deg, rgba(245,158,11,0.18), rgba(217,119,6,0.08))",
          border: "1px solid rgba(251, 191, 36, 0.45)",
          display: "inline-flex",
          alignItems: "center",
          gap: 8,
          fontSize: 12,
          color: "#fde68a",
          fontWeight: 700,
        }}
      >
        <span>⭐ +{payload.stars ?? msg.stars_delta ?? 0} Stars</span>
        {payload.badgeTitle && (
          <code style={{ background: "rgba(15,23,42,0.7)", padding: "2px 7px", borderRadius: 6, color: "#fef08a" }}>
            🏅 {payload.badgeTitle}
          </code>
        )}
      </div>
    );
  }

  if (mType === "greeting" && payload) {
    return (
      <div
        style={{
          marginTop: 8,
          padding: "7px 11px",
          borderRadius: 10,
          background: "rgba(236, 72, 153, 0.14)",
          border: "1px solid rgba(244, 114, 182, 0.4)",
          fontSize: 12,
          color: "#fbcfe8",
          fontWeight: 600,
        }}
      >
        👋 {payload.title || "Greeting Card"}
      </div>
    );
  }

  if (mType === "drawing_submission" && payload) {
    const snap = payload.snapshot_url || "";
    const title = payload.sketch_title || "Drawing";
    const stars = payload.stars_earned ?? msg.stars_delta ?? 0;
    return (
      <div
        style={{
          marginTop: 8,
          padding: 10,
          borderRadius: 10,
          background: "rgba(99, 102, 241, 0.14)",
          border: "1px solid rgba(129, 140, 248, 0.4)",
          display: "flex",
          gap: 12,
          alignItems: "flex-start",
          flexWrap: "wrap",
        }}
      >
        {snap ? (
          <img
            src={snap}
            alt={title}
            onClick={() => onPreviewImage?.(snap, `🎨 ${title}`)}
            style={{
              width: 130,
              height: 100,
              objectFit: "contain",
              borderRadius: 8,
              background: "#0b1120",
              border: "1px solid #334155",
              cursor: "zoom-in",
            }}
          />
        ) : (
          <div
            style={{
              width: 110,
              height: 85,
              borderRadius: 8,
              background: "#1e293b",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              fontSize: 28,
            }}
          >
            🎨
          </div>
        )}
        <div style={{ flex: 1, minWidth: 180, fontSize: 12, color: "#e2e8f0" }}>
          <div style={{ fontWeight: 700, fontSize: 13, color: "#c7d2fe" }}>
            🎨 {title}
          </div>
          <div style={{ marginTop: 4, color: "#94a3b8" }}>
            Mode: <code>{payload.mode || "drawing"}</code> • Steps:{" "}
            {payload.steps_completed ?? 1}/{payload.total_steps ?? 1} •{" "}
            <strong style={{ color: "#fbbf24" }}>+{stars} ⭐</strong>
          </div>
          {payload.ai_feedback && (
            <div style={{ marginTop: 6, color: "#cbd5e1", fontStyle: "italic" }}>
              “{payload.ai_feedback}”
            </div>
          )}
        </div>
      </div>
    );
  }

  if (mType === "story_card" && payload) {
    const story = payload.story && typeof payload.story === "object" ? payload.story : payload;
    const sceneObj = payload.story_scene && typeof payload.story_scene === "object" ? payload.story_scene : null;
    const title = payload.title || story.title || sceneObj?.title || "Moral Story";
    const moral = story.moral || sceneObj?.moral || payload.moral || "";
    const scenes = Array.isArray(story.scenes)
      ? story.scenes
      : Array.isArray(story.screens)
        ? story.screens
        : Array.isArray(sceneObj?.screens)
          ? sceneObj.screens
          : Array.isArray(payload.screens)
            ? payload.screens
            : [];
    const firstScene = sceneObj || scenes[0] || {};
    const img = firstScene.image_url || firstScene.imageUrl || payload.media?.image_url || payload.image_url || payload.imageUrl || "";
    const narr = firstScene.text || firstScene.narrationHi || firstScene.narration || payload.speech_hint || payload.subtitle || "";

    return (
      <div
        style={{
          marginTop: 8,
          padding: 10,
          borderRadius: 10,
          background: "rgba(139, 92, 246, 0.14)",
          border: "1px solid rgba(167, 139, 250, 0.4)",
          fontSize: 12,
          color: "#e2e8f0",
        }}
      >
        <div style={{ display: "flex", gap: 10, alignItems: "flex-start" }}>
          {img && (
            <img
              src={img}
              alt={title}
              onClick={() => onPreviewImage?.(img, `📖 ${title}`)}
              style={{
                width: 96,
                height: 76,
                objectFit: "cover",
                borderRadius: 8,
                cursor: "zoom-in",
              }}
            />
          )}
          <div style={{ flex: 1 }}>
            <div style={{ fontWeight: 700, fontSize: 13, color: "#ddd6fe" }}>
              📖 {title} {scenes.length > 0 ? `(${scenes.length} scenes)` : ""}
            </div>
            {narr && (
              <div style={{ marginTop: 4, color: "#cbd5e1", lineHeight: 1.4 }}>
                {narr.slice(0, 220)}
                {narr.length > 220 ? "..." : ""}
              </div>
            )}
            {moral && (
              <div style={{ marginTop: 4, color: "#fde68a", fontWeight: 600 }}>
                ✨ Moral: {moral}
              </div>
            )}
          </div>
        </div>
      </div>
    );
  }

  if (mType === "quiz_answer" && payload) {
    const chosen = payload.selected_option_text || payload.option_text || payload.selected_option_id || msg.content;
    const isCorrect = payload.is_correct;
    const stars = payload.stars_earned ?? msg.stars_delta ?? 0;
    return (
      <div
        style={{
          marginTop: 6,
          padding: "7px 10px",
          borderRadius: 8,
          background: isCorrect === true
            ? "rgba(16, 185, 129, 0.14)"
            : isCorrect === false
              ? "rgba(239, 68, 68, 0.14)"
              : "rgba(56, 189, 248, 0.14)",
          border: `1px solid ${
            isCorrect === true
              ? "rgba(16, 185, 129, 0.4)"
              : isCorrect === false
                ? "rgba(239, 68, 68, 0.4)"
                : "rgba(56, 189, 248, 0.35)"
          }`,
          fontSize: 12,
          color: "#f1f5f9",
          display: "flex",
          gap: 10,
          alignItems: "center",
          flexWrap: "wrap",
        }}
      >
        <span>
          <strong>Tap / Answer:</strong> {chosen}
        </span>
        {isCorrect === true && (
          <span style={{ color: "#6ee7b7", fontWeight: 700 }}>✅ Correct (+{stars} ⭐)</span>
        )}
        {isCorrect === false && (
          <span style={{ color: "#fca5a5", fontWeight: 700 }}>
            ❌ Incorrect {payload.correct_answer ? `(Ans: ${payload.correct_answer})` : ""}
          </span>
        )}
      </div>
    );
  }

  if ((mType === "study_card" || mType === "bottom_sheet" || mType === "quiz_question" || mType === "mystery_box") && payload) {
    const inner = mType === "mystery_box" && payload.box && typeof payload.box === "object" ? payload.box : payload;
    const title = inner.title || msg.content || mType;
    const sub =
      inner.question ||
      inner.subtitle ||
      inner.dialogue ||
      inner.speech_hint ||
      inner.surpriseMessage ||
      "";
    const img =
      inner.imageUrl ||
      inner.image_url ||
      inner.media?.image_url ||
      inner.english_phonics?.image_url ||
      inner.hindi_reading?.image_url ||
      inner.learning_card?.image_url ||
      "";
    const comp = inner.component || inner.category || mType;
    const opts = Array.isArray(inner.options)
      ? inner.options.map((o) => (typeof o === "object" ? o.label || o.text || "" : String(o))).filter(Boolean)
      : [];

    return (
      <div
        style={{
          marginTop: 8,
          padding: 10,
          borderRadius: 10,
          background: mType === "mystery_box" ? "rgba(168, 85, 247, 0.14)" : "rgba(14, 165, 233, 0.12)",
          border: mType === "mystery_box" ? "1px solid rgba(192, 132, 252, 0.45)" : "1px solid rgba(56, 189, 248, 0.35)",
          fontSize: 12,
          color: "#e2e8f0",
        }}
      >
        <div style={{ display: "flex", gap: 10, alignItems: "flex-start" }}>
          {img && (
            <img
              src={img}
              alt={title}
              onClick={() => onPreviewImage?.(img, title)}
              style={{
                width: 84,
                height: 68,
                objectFit: "cover",
                borderRadius: 8,
                cursor: "zoom-in",
              }}
            />
          )}
          <div style={{ flex: 1 }}>
            <div style={{ display: "flex", justifyContent: "space-between", gap: 8, flexWrap: "wrap" }}>
              <strong style={{ fontSize: 13, color: mType === "mystery_box" ? "#fde68a" : "#bae6fd" }}>
                {mType === "mystery_box" ? (inner.badgeEmoji || "🎁") : mType === "quiz_question" ? "❓" : "📱"} {title}
                {mType === "mystery_box" && (inner.rewardStars || msg.stars_delta) ? ` (+${inner.rewardStars ?? msg.stars_delta} ⭐)` : ""}
              </strong>
              <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
                {mType === "mystery_box" && inner.rarity && (
                  <code style={{ background: "rgba(126,34,206,0.5)", padding: "1px 6px", borderRadius: 4, fontSize: 10.5, color: "#f3e8ff", textTransform: "uppercase" }}>
                    {inner.rarity}
                  </code>
                )}
                {mType === "mystery_box" && inner.rewardBadgeTitle && (
                  <code style={{ background: "rgba(217,119,6,0.35)", padding: "1px 6px", borderRadius: 4, fontSize: 10.5, color: "#fde68a" }}>
                    🏅 {inner.rewardBadgeTitle}
                  </code>
                )}
                <code style={{ background: "rgba(15,23,42,0.7)", padding: "1px 6px", borderRadius: 4, fontSize: 10.5, color: "#7dd3fc" }}>
                  {comp}
                </code>
              </div>
            </div>
            {sub && <div style={{ marginTop: 4, color: "#cbd5e1" }}>{sub}</div>}
            {opts.length > 0 && (
              <div style={{ display: "flex", flexWrap: "wrap", gap: 6, marginTop: 6 }}>
                {opts.slice(0, 6).map((o, i) => (
                  <span
                    key={i}
                    style={{
                      padding: "2px 8px",
                      borderRadius: 6,
                      background: "rgba(15,23,42,0.75)",
                      border: "1px solid #334155",
                      fontSize: 11,
                      color: "#e2e8f0",
                    }}
                  >
                    {o}
                  </span>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>
    );
  }

  return null;
}

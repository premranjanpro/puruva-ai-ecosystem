import React, { useState } from "react";

function parseJsonSafe(raw, fallback) {
  if (raw == null) return fallback;
  if (typeof raw !== "string") return raw;
  try {
    return JSON.parse(raw);
  } catch {
    return fallback;
  }
}

function AnalogClockSvg({ hour = 3, minute = 0 }) {
  const hrAngle = ((hour % 12) + minute / 60) * 30;
  const minAngle = minute * 6;
  return (
    <svg viewBox="0 0 160 160" width="150" height="150" style={{ background: "#0f172a", borderRadius: "50%", border: "4px solid #6366f1" }}>
      {[...Array(12)].map((_, i) => {
        const a = ((i + 1) * 30 * Math.PI) / 180;
        const x = 80 + Math.sin(a) * 58;
        const y = 80 - Math.cos(a) * 58;
        return (
          <text key={i} x={x} y={y + 4} textAnchor="middle" fill="#cbd5e1" fontSize="11" fontWeight="700">
            {i + 1}
          </text>
        );
      })}
      <line
        x1="80" y1="80"
        x2={80 + Math.sin((hrAngle * Math.PI) / 180) * 36}
        y2={80 - Math.cos((hrAngle * Math.PI) / 180) * 36}
        stroke="#fbbf24" strokeWidth="5" strokeLinecap="round"
      />
      <line
        x1="80" y1="80"
        x2={80 + Math.sin((minAngle * Math.PI) / 180) * 52}
        y2={80 - Math.cos((minAngle * Math.PI) / 180) * 52}
        stroke="#38bdf8" strokeWidth="3.5" strokeLinecap="round"
      />
      <circle cx="80" cy="80" r="5" fill="#fff" />
    </svg>
  );
}

export default function MobileStudyPreviewModal({ item, itemType, onClose }) {
  const [storyStage, setStoryStage] = useState("intro");
  const [sceneIdx, setSceneIdx] = useState(0);
  const [tableStep, setTableStep] = useState(1);
  const [chosenOpt, setChosenOpt] = useState(null);
  const [revealed, setRevealed] = useState(false);
  const [spokenUnlocked, setSpokenUnlocked] = useState(false);

  if (!item) return null;

  const domain = (itemType || item.item_type || "study").toLowerCase();
  const title = item.title_en || item.title || item.place_name || item.word || "Study Item";
  const emoji = item.emoji || item.badgeEmoji || "✨";
  const rawImgUrl = item.image_url || item.imageUrl || item.cover_image_url || item.svg_url || item.thumbnail_url || "";
  const imgUrl = (() => {
    if (domain === "counting") {
      const n = Number(item.num_value || item.number_value || String(title || item.id || "").match(/\d+/)?.[0] || 1);
      return `/kids_assets/3d/counting/count_${String(Math.min(100, Math.max(1, n))).padStart(3, "0")}.svg`;
    }
    if (domain === "maths_tables" || domain === "maths_table") {
      const n = Number(item.table_number || String(title || item.id || "").match(/\d+/)?.[0] || 1);
      return `/kids_assets/3d/tables/table_${String(Math.min(20, Math.max(1, n))).padStart(2, "0")}.svg`;
    }
    if (domain === "rhymes" || domain === "rhyme") {
      const t = String(title || "").toLowerCase();
      const key = t.includes("machli") ? "machli" : t.includes("chanda") ? "chanda" : t.includes("titli") ? "titli" : t.includes("morni") ? "morni" : t.includes("bandar") ? "bandar" : "default";
      return `/kids_assets/3d/rhymes/${key}.svg`;
    }
    return rawImgUrl;
  })();

  const scenes = Array.isArray(item.scenes) ? item.scenes : [];
  const activeScene = scenes[sceneIdx] || null;
  const options = parseJsonSafe(item.options_json ?? item.options, []);
  const rawLyrics = parseJsonSafe(item.lyrics_lines_json, []);
  const lyrics = Array.isArray(rawLyrics)
    ? rawLyrics
    : (typeof rawLyrics === "string" && rawLyrics.trim()
        ? rawLyrics.split(/[;\n]+/).map((s) => s.trim()).filter(Boolean)
        : []);
  const puzzleCfg = parseJsonSafe(item.config_json ?? item.config, {});
  const puzzleSlides = Array.isArray(puzzleCfg?.slides) ? puzzleCfg.slides : [];
  const regions = Array.isArray(item.regions) ? item.regions : [];

  const renderSpeechCaption = () => {
    if (domain === "greetings") return item.preview_text || `"Namaste Champ! ${title}"`;
    if (domain === "mystery_box") return `"Tap karke apna Mystery Box kholo!"`;
    if (domain === "quizzes" || domain === "quiz" || domain === "true_false") return `"${item.question_text || title}"`;
    if (domain === "puzzles" || domain === "puzzle") return `"${item.prompt_text || title}"`;
    if (domain === "habits" || domain === "habit") return `"${item.good_action_en || title} — kya ye achhi aadat hai?"`;
    if (domain === "clock" || domain === "clock_lesson") return `"${item.speech_script || `Ghadi mein ${item.hour ?? 3}:${String(item.minute ?? 0).padStart(2, "0")} baje hain!`}"`;
    if (domain === "reading" || domain === "reading_word") return `"Bolo mere saath: ${item.word || title}!"`;
    return `"Chalo ${title} dekhte hain!"`;
  };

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
      <div
        style={{
          width: 375,
          maxWidth: "100%",
          height: 720,
          maxHeight: "92vh",
          backgroundColor: "#0f172a",
          borderRadius: 34,
          border: "6px solid #334155",
          boxShadow: "0 25px 60px rgba(0,0,0,0.45)",
          display: "flex",
          flexDirection: "column",
          overflow: "hidden",
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Top Bar */}
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", padding: "12px 16px 6px", color: "#e2e8f0", fontSize: 12 }}>
          <span style={{ background: "#1e293b", padding: "3px 10px", borderRadius: 999, fontWeight: 700, color: "#fbbf24" }}>
            ⭐ {item.reward_stars ?? item.rewardStars ?? 3}
          </span>
          <span style={{ fontSize: 11, color: "#94a3b8" }}>Mobile App Preview</span>
          <button
            onClick={onClose}
            style={{ background: "#1e293b", color: "#fff", border: "1px solid #475569", borderRadius: 999, padding: "3px 10px", cursor: "pointer", fontWeight: 700, fontSize: 11 }}
          >
            ✕
          </button>
        </div>

        {/* AI Avatar + Single-line Speech Caption */}
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", padding: "8px 16px 12px", gap: 5 }}>
          <div style={{ width: 64, height: 64, borderRadius: "50%", background: "radial-gradient(circle, #6366f1 0%, #312e81 100%)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 30, border: "3px solid #a5b4fc" }}>
            🤖
          </div>
          <div style={{ color: "#5eead4", fontSize: 11.5, fontWeight: 600, maxWidth: "100%", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
            {renderSpeechCaption()}
          </div>
          <div style={{ fontSize: 10, color: "#6ee7b7", border: "1px solid #065f46", background: "rgba(6, 95, 70, 0.3)", padding: "2px 10px", borderRadius: 999 }}>
            🎙️ Listening / Speaking
          </div>
        </div>

        {/* Bottom Sheet / Chat Card Container */}
        <div style={{ flex: 1, backgroundColor: "#161b22", borderTopLeftRadius: 24, borderTopRightRadius: 24, borderTop: "1px solid #30363d", padding: 15, display: "flex", flexDirection: "column", gap: 10, overflowY: "auto", color: "#f8fafc" }}>
          <div style={{ fontSize: 15, fontWeight: 800, whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }} title={title}>
            {emoji} {title}
          </div>

          {/* 1. GREETINGS + DYNAMIC CHOICE */}
          {domain === "greetings" && (
            <>
              <div style={{ background: "#1e293b", padding: 12, borderRadius: 14, fontSize: 13, lineHeight: 1.45 }}>
                {item.preview_text || "Namaste Champ! Chalo aaj mazedar learning karte hain!"}
              </div>
              <div style={{ fontSize: 11.5, color: "#93c5fd", fontWeight: 700 }}>✨ Aaj kya karein? Tap karo ya bolo:</div>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                {["📖 Kahani Sunein", "🎮 Game Khelein", "🎯 Quiz Khelein", "🎨 Drawing Karein"].map((opt) => (
                  <div key={opt} style={{ background: "#232b45", border: "1px solid #6366f1", borderRadius: 12, padding: "9px 8px", textAlign: "center", fontSize: 12, fontWeight: 700 }}>
                    {opt}
                  </div>
                ))}
              </div>
            </>
          )}

          {/* 2. MYSTERY BOX */}
          {domain === "mystery_box" && (
            <>
              <div style={{ background: "linear-gradient(135deg, #451a03, #78350f)", border: "1.5px solid #f59e0b", borderRadius: 16, padding: 14, textAlign: "center" }}>
                <div style={{ fontSize: 40 }}>{emoji}</div>
                <div style={{ fontWeight: 800, fontSize: 14, color: "#fde68a", marginTop: 4 }}>{title}</div>
                <div style={{ fontSize: 12, color: "#fef3c7", marginTop: 4 }}>{item.surpriseMessage || "Scratch karke apna surprise kholo!"}</div>
                <div style={{ marginTop: 8, fontSize: 12, fontWeight: 800, color: "#fbbf24" }}>+{item.rewardStars ?? 5} ⭐</div>
              </div>
              {item.questQuestion && (
                <div style={{ background: "#1e1b4b", border: "1px solid #6366f1", borderRadius: 12, padding: 10, fontSize: 12 }}>
                  🎯 Quest: {item.questQuestion}
                </div>
              )}
            </>
          )}

          {/* 3. DRAWING STUDIO */}
          {(domain === "drawings" || domain === "drawing" || domain === "drawing_sketch") && (
            <>
              <div style={{ background: "#f8fafc", borderRadius: 14, padding: 10, display: "flex", justifyContent: "center" }}>
                <svg viewBox="0 0 300 220" width="220" height="160">
                  {regions.map((r, i) => {
                    const g = parseJsonSafe(r.geometry_json, {});
                    const fill = r.target_color || "#cbd5e1";
                    if (r.shape_type === "circle") return <circle key={i} cx={g.cx ?? 150} cy={g.cy ?? 110} r={g.r ?? 45} fill={fill} stroke="#1e293b" strokeWidth="2" />;
                    if (r.shape_type === "polygon") return <polygon key={i} points={g.points || "150,40 90,150 210,150"} fill={fill} stroke="#1e293b" strokeWidth="2" />;
                    return <rect key={i} x={g.x ?? 80} y={g.y ?? 60} width={g.w ?? 120} height={g.h ?? 90} rx={g.rx ?? 6} fill={fill} stroke="#1e293b" strokeWidth="2" />;
                  })}
                </svg>
              </div>
              <div style={{ display: "flex", flexWrap: "wrap", gap: 6 }}>
                {regions.slice(0, 6).map((r, i) => (
                  <span key={i} style={{ display: "inline-flex", alignItems: "center", gap: 4, fontSize: 11, padding: "3px 8px", borderRadius: 999, background: "#21262d", border: "1px solid #30363d" }}>
                    <span style={{ width: 9, height: 9, borderRadius: "50%", background: r.target_color || "#ef4444" }} />
                    {r.label_en || r.region_id}
                  </span>
                ))}
              </div>
            </>
          )}

          {/* 4. 3-STAGE STORY (INTRO -> SCENES -> MORAL) */}
          {(domain === "stories" || domain === "story") && (
            storyStage === "intro" ? (
              <>
                {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 155, objectFit: "cover", borderRadius: 12 }} />}
                <div style={{ fontSize: 12.5, color: "#cbd5e1", lineHeight: 1.45 }}>
                  {item.summary_text || `Chalo "${title}" ki ek mazedar kahani sunte hain!`}
                </div>
                <button onClick={() => { setStoryStage(scenes.length > 0 ? "scenes" : "moral"); setSceneIdx(0); }} style={primaryBtn("#6366f1")}>
                  📖 Start Story ▶
                </button>
              </>
            ) : storyStage === "scenes" && activeScene ? (
              <>
                {(activeScene.scene_image_url || activeScene.image_url) && (
                  <img src={activeScene.scene_image_url || activeScene.image_url} alt={title} style={{ width: "100%", height: 150, objectFit: "cover", borderRadius: 12 }} />
                )}
                <div style={{ fontSize: 11.5, color: "#58a6ff", fontWeight: 700 }}>
                  Scene {sceneIdx + 1} / {scenes.length} {activeScene.scene_title ? `• ${activeScene.scene_title}` : ""}
                </div>
                <div style={{ fontSize: 12.5, color: "#e2e8f0", background: "#0f172a", padding: 10, borderRadius: 10, lineHeight: 1.45 }}>
                  {activeScene.narration_hi || activeScene.narration_en || activeScene.text}
                </div>
                <div style={{ display: "flex", justifyContent: "space-between" }}>
                  <button onClick={() => sceneIdx > 0 ? setSceneIdx(sceneIdx - 1) : setStoryStage("intro")} style={navBtn(false)}>
                    {sceneIdx > 0 ? "◀ Prev" : "◀ Cover"}
                  </button>
                  <button onClick={() => sceneIdx + 1 < scenes.length ? setSceneIdx(sceneIdx + 1) : setStoryStage("moral")} style={navBtn(false)}>
                    {sceneIdx + 1 < scenes.length ? "Next ▶" : "🌟 Moral Dekhein ▶"}
                  </button>
                </div>
              </>
            ) : (
              <>
                <div style={{ background: "linear-gradient(135deg, #3b2f0b, #1e1b4b)", border: "1.5px solid #fbbf24", borderRadius: 14, padding: 14 }}>
                  <div style={{ fontWeight: 800, color: "#fde047", fontSize: 12.5 }}>🌟 Moral of the Story (Seekh)</div>
                  <div style={{ marginTop: 6, fontSize: 13 }}>{item.moral_text || "Hamesha sach bolo aur sabki madad karo!"}</div>
                </div>
                <button onClick={() => setStoryStage("intro")} style={primaryBtn("#238636")}>
                  🔄 Replay Story
                </button>
              </>
            )
          )}

          {/* 5. QUIZZES & TRUE/FALSE */}
          {(domain === "quizzes" || domain === "quiz" || domain === "true_false") && (
            <>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 140, objectFit: "cover", borderRadius: 12 }} />}
              <div style={{ background: "#0f172a", padding: 10, borderRadius: 10, fontSize: 13, fontWeight: 600 }}>
                {item.question_text || title}
              </div>
              {options.length === 2 ? (
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                  {options.map((opt, idx) => {
                    const isRight = idx === Number(item.correct_index ?? 0);
                    const isSel = chosenOpt === idx;
                    return (
                      <button
                        key={idx}
                        onClick={() => setChosenOpt(idx)}
                        style={{
                          padding: "11px 8px", borderRadius: 12, border: isSel ? "2px solid #fff" : "none",
                          background: idx === 0 ? "#16a34a" : "#dc2626", color: "#fff", fontWeight: 800, fontSize: 12.5, cursor: "pointer",
                        }}
                      >
                        {idx === 0 ? "✅ " : "❌ "}{opt}{isSel ? (isRight ? " ⭐" : " ❌") : ""}
                      </button>
                    );
                  })}
                </div>
              ) : (
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 6 }}>
                  {options.map((opt, idx) => {
                    const isSel = chosenOpt === idx;
                    const isRight = idx === Number(item.correct_index ?? 0);
                    return (
                      <button
                        key={idx}
                        onClick={() => setChosenOpt(idx)}
                        style={{
                          background: isSel ? (isRight ? "#16a34a" : "#dc2626") : "#21262d",
                          border: "1px solid #4f46e5", borderRadius: 10, padding: "8px", color: "#fff", fontSize: 12, fontWeight: 700, cursor: "pointer",
                        }}
                      >
                        {typeof opt === "string" ? opt : opt?.label || opt?.text}
                      </button>
                    );
                  })}
                </div>
              )}
              {chosenOpt !== null && item.explanation && (
                <div style={{ fontSize: 12, color: "#86efac", background: "#052e16", padding: 9, borderRadius: 10 }}>
                  💡 {item.explanation}
                </div>
              )}
            </>
          )}

          {/* 6. PUZZLES (4-Slide Order Sequence OR 2x2 Sliced Jigsaw) */}
          {(domain === "puzzles" || domain === "puzzle") && (
            <>
              <div style={{ background: "#0f172a", padding: 10, borderRadius: 10, fontSize: 12.5 }}>
                {item.prompt_text || title}
              </div>
              {puzzleSlides.length > 0 ? (
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 6 }}>
                  {puzzleSlides.slice(0, 4).map((sl, idx) => (
                    <div key={idx} style={{ background: "#1e1b4b", border: "1.5px solid #6366f1", borderRadius: 10, overflow: "hidden" }}>
                      {sl.image_url && (
                        <img src={sl.image_url} alt={sl.label || ""} style={{ width: "100%", height: 72, objectFit: "cover", display: "block" }} />
                      )}
                      <div style={{ padding: "4px 6px", fontSize: 10.5, fontWeight: 700, color: "#e2e8f0", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                        {sl.label || `#${sl.order ?? idx + 1}`}
                      </div>
                    </div>
                  ))}
                </div>
              ) : imgUrl ? (
                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 3, borderRadius: 12, overflow: "hidden", border: "2px solid #6366f1", background: "#0f172a" }}>
                  {["0% 0%", "100% 0%", "0% 100%", "100% 100%"].map((pos, tile) => (
                    <div
                      key={tile}
                      style={{
                        position: "relative",
                        height: 82,
                        backgroundImage: `url("${imgUrl}")`,
                        backgroundSize: "200% 200%",
                        backgroundPosition: pos,
                        backgroundRepeat: "no-repeat",
                      }}
                    >
                      <span style={{ position: "absolute", top: 4, left: 4, background: "rgba(0,0,0,0.68)", fontSize: 10, padding: "1px 5px", borderRadius: 6, fontWeight: 700 }}>#{tile + 1}</span>
                    </div>
                  ))}
                </div>
              ) : null}
              {item.hint_text && <div style={{ fontSize: 11.5, color: "#fde047" }}>💡 Hint: {item.hint_text}</div>}
              {item.explanation && <div style={{ fontSize: 11.5, color: "#86efac" }}>✨ {item.explanation}</div>}
            </>
          )}

          {/* 7. GOOD & BAD HABITS */}
          {(domain === "habits" || domain === "habit") && (
            <>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 130, objectFit: "cover", borderRadius: 12 }} />}
              <div style={{ background: "#052e16", border: "1px solid #22c55e", borderRadius: 10, padding: 9, fontSize: 12 }}>
                ✅ {item.good_action_en || item.good_action_hi}
              </div>
              {(item.bad_action_en || item.bad_action_hi) && (
                <div style={{ background: "#450a0a", border: "1px solid #ef4444", borderRadius: 10, padding: 9, fontSize: 12 }}>
                  ❌ {item.bad_action_en || item.bad_action_hi}
                </div>
              )}
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                <div style={{ background: "#16a34a", padding: 9, borderRadius: 10, textAlign: "center", fontWeight: 800, fontSize: 12 }}>👍 Good Habit</div>
                <div style={{ background: "#dc2626", padding: 9, borderRadius: 10, textAlign: "center", fontWeight: 800, fontSize: 12 }}>👎 Bad Habit</div>
              </div>
              {item.moral_tip && <div style={{ fontSize: 11.5, color: "#fde047" }}>🌟 {item.moral_tip}</div>}
            </>
          )}

          {/* 8 & 9. ALPHABETS & VARNAMALA */}
          {(domain === "alphabets" || domain === "alphabet" || domain === "varnamala") && (
            <>
              <div style={{ display: "flex", alignItems: "center", gap: 12, background: "#1e1b4b", padding: 12, borderRadius: 14, border: "1px solid #6366f1" }}>
                <div style={{ width: 58, height: 58, borderRadius: 14, background: "#4f46e5", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 30, fontWeight: 900 }}>
                  {item.letter || "A"}
                </div>
                <div>
                  <div style={{ fontWeight: 800, fontSize: 15 }}>{item.word_en || item.word_hi || title}</div>
                  <div style={{ fontSize: 12, color: "#a5b4fc" }}>{item.phonics_sound || item.pronunciation_tip || item.roman}</div>
                </div>
              </div>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 135, objectFit: "contain", background: "#0f172a", borderRadius: 12 }} />}
              {item.example_sentence && <div style={{ fontSize: 12, color: "#cbd5e1" }}>{item.example_sentence}</div>}
            </>
          )}

          {/* 10. COUNTING */}
          {domain === "counting" && (
            <>
              <div style={{ display: "flex", alignItems: "center", gap: 12, background: "#1e1b4b", padding: 12, borderRadius: 14 }}>
                <div style={{ width: 60, height: 60, borderRadius: 14, background: "#0ea5e9", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 28, fontWeight: 900 }}>
                  {item.num_value ?? "1"}
                </div>
                <div>
                  <div style={{ fontWeight: 800, fontSize: 15 }}>{item.word_en} {item.roman ? `(${item.roman})` : ""}</div>
                  <div style={{ fontSize: 13 }}>{item.emoji_visual || "⭐"}</div>
                </div>
              </div>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 135, objectFit: "contain", background: "#0f172a", borderRadius: 12 }} />}
            </>
          )}

          {/* 11. MATHS TABLES */}
          {(domain === "maths_tables" || domain === "maths_table") && (() => {
            const baseNum = Number(item.table_number || String(title).match(/\d+/)?.[0] || 2);
            return (
              <div style={{ background: "#0f172a", border: "1px solid #312e81", borderRadius: 14, padding: 14, textAlign: "center" }}>
                <div style={{ fontSize: 34, fontWeight: 900, color: "#fbbf24" }}>
                  {baseNum} × {tableStep} = {baseNum * tableStep}
                </div>
                {item.hinglish_chant && <div style={{ fontSize: 12, color: "#cbd5e1", marginTop: 6 }}>{item.hinglish_chant}</div>}
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginTop: 12 }}>
                  <button disabled={tableStep <= 1} onClick={() => setTableStep((s) => Math.max(1, s - 1))} style={navBtn(tableStep <= 1)}>◀ Prev</button>
                  <span style={{ fontSize: 11, color: "#94a3b8" }}>{tableStep} / 10</span>
                  <button disabled={tableStep >= 10} onClick={() => setTableStep((s) => Math.min(10, s + 1))} style={navBtn(tableStep >= 10)}>Next ▶</button>
                </div>
              </div>
            );
          })()}

          {/* 12. CALENDAR (WEEKDAYS & MONTHS) */}
          {domain === "calendar" && (
            <div style={{ background: "#1e1b4b", border: "1px solid #38bdf8", borderRadius: 14, padding: 14 }}>
              <div style={{ fontSize: 18, fontWeight: 900, color: "#38bdf8" }}>{item.name_en || title}</div>
              <div style={{ fontSize: 13, color: "#e2e8f0", marginTop: 4 }}>{item.roman || item.name_hi} {item.days_count ? `• ${item.days_count} Days` : ""}</div>
              {item.season && <div style={{ fontSize: 12, color: "#fde047", marginTop: 4 }}>🌦️ Season: {item.season}</div>}
              {item.tip && <div style={{ fontSize: 12, color: "#cbd5e1", marginTop: 8 }}>{item.tip}</div>}
            </div>
          )}

          {/* 13. CLOCK & TIME */}
          {(domain === "clock" || domain === "clock_lesson") && (
            <>
              <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 8 }}>
                <AnalogClockSvg hour={Number(item.hour ?? 3)} minute={Number(item.minute ?? 0)} />
                <div style={{ fontWeight: 800, fontSize: 16, color: "#fbbf24" }}>
                  {item.hour ?? 3}:{String(item.minute ?? 0).padStart(2, "0")} ({item.stage_level || "basic"})
                </div>
              </div>
              {item.rule_hi && <div style={{ background: "#0f172a", padding: 10, borderRadius: 10, fontSize: 12 }}>{item.rule_hi}</div>}
            </>
          )}

          {/* 14. CURIOSITY & RIDDLES */}
          {domain === "curiosity" && (
            <>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 130, objectFit: "cover", borderRadius: 12 }} />}
              <div style={{ background: "#0f172a", padding: 10, borderRadius: 10, fontSize: 13, fontWeight: 600 }}>
                {item.question_prompt || title}
              </div>
              {!revealed ? (
                <button onClick={() => setRevealed(true)} style={primaryBtn("#7209b7")}>💡 Tap to Reveal Answer!</button>
              ) : (
                <div style={{ background: "#1f2937", border: "1px solid #80ed99", padding: 10, borderRadius: 10, fontSize: 12.5, color: "#80ed99" }}>
                  💡 {item.answer_text} {item.fun_fact ? `\n✨ ${item.fun_fact}` : ""}
                </div>
              )}
            </>
          )}

          {/* 15. RHYMES & POEMS */}
          {(domain === "rhymes" || domain === "rhyme") && (
            <>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 115, objectFit: "contain", background: "#0f172a", borderRadius: 12 }} />}
              <div style={{ background: "#1e1b4b", border: "1px solid #a855f7", borderRadius: 12, padding: 12, fontSize: 12.5, lineHeight: 1.55 }}>
                {lyrics.length > 0 ? lyrics.map((l, i) => <div key={i}>🎵 {l}</div>) : (item.tune_hint || title)}
              </div>
            </>
          )}

          {/* 16. PLACES & SAFARI */}
          {(domain === "places" || domain === "place") && (
            <>
              {imgUrl && <img src={imgUrl} alt={title} style={{ width: "100%", height: 145, objectFit: "cover", borderRadius: 12 }} />}
              <div style={{ fontSize: 12.5, color: "#7dd3fc", fontWeight: 700 }}>📍 {item.city_state || item.country || "India"}</div>
              <div style={{ fontSize: 12.5, color: "#e2e8f0" }}>{item.fun_fact_en || item.fun_fact_hi}</div>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                <div style={{ background: "#16a34a", padding: 8, borderRadius: 10, textAlign: "center", fontWeight: 700, fontSize: 12 }}>👀 Dekha Hai!</div>
                <div style={{ background: "#334155", padding: 8, borderRadius: 10, textAlign: "center", fontWeight: 700, fontSize: 12 }}>🧐 Nahi Dekha</div>
              </div>
            </>
          )}

          {/* 17. PHONICS & READING (VOICE UNLOCK PREVIEW) */}
          {(domain === "reading" || domain === "reading_word") && (
            <>
              <div style={{ background: "#1e1b4b", border: "1px solid #6366f1", borderRadius: 14, padding: 12 }}>
                <div style={{ fontSize: 20, fontWeight: 900 }}>{item.word || title} {item.syllables ? `(${item.syllables})` : ""}</div>
                {item.hindi_meaning && <div style={{ fontSize: 13, color: "#a5b4fc", marginTop: 4 }}>{item.hindi_meaning}</div>}
                {item.example_sentence && <div style={{ fontSize: 12, color: "#cbd5e1", marginTop: 6 }}>{item.example_sentence}</div>}
              </div>
              {!spokenUnlocked ? (
                <button onClick={() => setSpokenUnlocked(true)} style={primaryBtn("#4f46e5")}>
                  🎙️ Bolo &ldquo;{item.word || title}&rdquo; (Tap to simulate)
                </button>
              ) : (
                <div style={{ display: "flex", justifyContent: "space-between", gap: 8 }}>
                  <div style={{ ...primaryBtn("#238636"), flex: 1, textAlign: "center" }}>✅ Got it! (+{item.reward_stars ?? 2} ⭐)</div>
                  <div style={{ padding: "9px 14px", borderRadius: 10, border: "1px solid #38bdf8", fontSize: 12, fontWeight: 700 }}>Next 👉</div>
                </div>
              )}
            </>
          )}

          {/* 18. 365 DAILY QUOTES */}
          {(domain === "quotes" || domain === "daily_quote") && (
            <div style={{ background: "linear-gradient(135deg, #1e1b4b, #312e81)", border: "1px solid #818cf8", borderRadius: 14, padding: 14 }}>
              <div style={{ fontSize: 11, color: "#fde047", fontWeight: 700 }}>Day {item.day_number ?? 1} • {item.date_label || ""}</div>
              <div style={{ fontSize: 13.5, fontWeight: 700, marginTop: 6 }}>&ldquo;{item.quote_en || item.quote_hi}&rdquo;</div>
              {item.kid_takeaway && <div style={{ fontSize: 12, color: "#86efac", marginTop: 8 }}>✨ {item.kid_takeaway}</div>}
            </div>
          )}

          {/* 19. VIDEOS & INSTRUMENTS */}
          {(domain === "media" || domain === "video" || domain === "instrument") && (
            item.media_subtype === "instrument" || domain === "instrument" ? (
              <div style={{ background: "#1e1b4b", borderRadius: 14, padding: 12 }}>
                <div style={{ fontSize: 12, color: "#fde047", fontWeight: 700, marginBottom: 8 }}>🎹 Tap Notes to Play:</div>
                <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 6 }}>
                  {["Sa", "Re", "Ga", "Ma"].map((n) => (
                    <div key={n} style={{ background: "#6366f1", padding: "14px 4px", borderRadius: 10, textAlign: "center", fontWeight: 800, fontSize: 13 }}>{n}</div>
                  ))}
                </div>
              </div>
            ) : (
              <div style={{ background: "#000", borderRadius: 14, height: 165, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", border: "1px solid #334155" }}>
                <div style={{ fontSize: 38 }}>▶️</div>
                <div style={{ fontSize: 11.5, color: "#94a3b8", marginTop: 6 }}>{item.media_url || "Kids Learning Video"}</div>
              </div>
            )
          )}

          <div style={{ fontSize: 11, color: "#94a3b8", marginTop: "auto", paddingTop: 6 }}>
            Type: <code>{domain}</code> • Group: {item.group_name || "General"}
          </div>
        </div>
      </div>
    </div>
  );
}

const primaryBtn = (bg) => ({
  padding: "9px 14px",
  borderRadius: 10,
  border: "none",
  background: bg,
  color: "#fff",
  fontSize: 12.5,
  fontWeight: 700,
  cursor: "pointer",
});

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

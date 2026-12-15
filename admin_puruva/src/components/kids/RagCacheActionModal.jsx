import React, { useState } from "react";

export default function RagCacheActionModal({
  actionType, // "reindex" | "manage" | "flush" | null
  ragCount = 0,
  cacheCount = 0,
  cacheHits = 0,
  onClose,
  onConfirm,
}) {
  const [running, setRunning] = useState(false);
  const [progress, setProgress] = useState(0);
  const [statusText, setStatusText] = useState("");
  const [done, setDone] = useState(false);

  if (!actionType) return null;

  const configs = {
    reindex: {
      title: "🧠 RAG Vector Re-Index",
      badge: "PostgreSQL • kids_knowledge_vectors",
      description:
        "Saare active study materials (curiosity, stories, alphabets, varmala, maths, GK) ko multilingual-e5-small (384-dim) embeddings me convert karke PostgreSQL ke kids_knowledge_vectors table me save karega.",
      whereSaved: "Table: kids_knowledge_vectors (384-dim pgvector)",
      impact: "📈 Performance: RAG search accuracy aur Hindi/Hinglish recall significantly improve hoga.",
      warning:
        "⚠️ Re-indexing me 10–30 seconds lag sakte hain. Is dauran existing vectors safe rahenge aur naye chunks upsert honge.",
      confirmLabel: "🚀 Start Re-Index",
      confirmColor: "#4f46e5",
    },
    manage: {
      title: "⚡ Semantic Answer Cache Manager",
      badge: "Redis • Semantic Cache",
      description:
        "Frequent kids queries ke cached answers ko inspect aur manage karein. Cache hit hone par LLM call skip hota hai (0 tokens, instant reply).",
      whereSaved: `Redis Cache • ${cacheCount} keys (${cacheHits} total hits)`,
      impact: "📈 Performance: Cache hits se response time <50ms aur LLM cost $0.00000 rehta hai.",
      warning:
        "ℹ️ Agar aapne study material update kiya hai, to purane cached answers ko refresh karne ke liye Flush use karein.",
      confirmLabel: "🔄 Refresh Cache Stats",
      confirmColor: "#0284c7",
    },
    flush: {
      title: "🧹 Flush Semantic Answer Cache",
      badge: "Redis • Clear All Cached Replies",
      description:
        "Redis me stored saare semantic answer cache entries ko permanently clear karega taaki agle questions fresh RAG + LLM se answer hon.",
      whereSaved: `Target: Redis (${cacheCount} cached entries will be removed)`,
      impact: "📉 Temporary Impact: Agle kuch turns me cache warm hone tak LLM calls honge.",
      warning:
        "⚠️ Warning: Flush karne ke baad 0-token cache hits reset ho jayenge. Sirf tab karein jab naya content ya prompt update kiya ho.",
      confirmLabel: "🗑️ Confirm Flush Cache",
      confirmColor: "#dc2626",
    },
  };

  const cfg = configs[actionType] || configs.reindex;

  const handleRun = async () => {
    setRunning(true);
    setDone(false);
    setProgress(20);
    setStatusText(
      actionType === "reindex"
        ? "Fetching active study items & generating 384-dim embeddings..."
        : actionType === "flush"
        ? "Clearing Redis semantic cache keys..."
        : "Refreshing cache metrics..."
    );

    try {
      const timer = setInterval(() => {
        setProgress((p) => (p < 85 ? p + 15 : p));
      }, 450);

      await onConfirm(actionType);
      clearInterval(timer);
      setProgress(100);
      setStatusText("✅ Completed successfully!");
      setDone(true);
    } catch (err) {
      setStatusText(`❌ Error: ${err?.message || "Action failed"}`);
    } finally {
      setRunning(false);
    }
  };

  return (
    <div
      style={{
        position: "fixed",
        inset: 0,
        backgroundColor: "rgba(15, 23, 42, 0.65)",
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        zIndex: 9999,
        padding: 16,
      }}
      onClick={!running ? onClose : undefined}
    >
      <div
        style={{
          backgroundColor: "#ffffff",
          borderRadius: 12,
          width: "100%",
          maxWidth: 540,
          boxShadow: "0 20px 50px rgba(0,0,0,0.25)",
          overflow: "hidden",
        }}
        onClick={(e) => e.stopPropagation()}
      >
        <div
          style={{
            padding: "14px 20px",
            borderBottom: "1px solid #e2e8f0",
            backgroundColor: "#f8fafc",
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
          }}
        >
          <div>
            <div style={{ fontWeight: 700, fontSize: 16, color: "#0f172a" }}>{cfg.title}</div>
            <div style={{ fontSize: 11, color: "#64748b", marginTop: 2 }}>{cfg.badge}</div>
          </div>
          {!running && (
            <button
              onClick={onClose}
              style={{
                border: "1px solid #cbd5e1",
                background: "#fff",
                borderRadius: 6,
                padding: "4px 10px",
                cursor: "pointer",
                fontWeight: 600,
              }}
            >
              ✕
            </button>
          )}
        </div>

        <div style={{ padding: 20, display: "flex", flexDirection: "column", gap: 12, fontSize: 13 }}>
          <p style={{ margin: 0, color: "#334155", lineHeight: 1.5 }}>{cfg.description}</p>

          <div style={{ background: "#f1f5f9", padding: "10px 12px", borderRadius: 8, fontSize: 12 }}>
            <div><strong>💾 Where Saved:</strong> {cfg.whereSaved}</div>
            <div style={{ marginTop: 4 }}><strong>📊 Current Vectors:</strong> {ragCount} • <strong>Cache:</strong> {cacheCount} ({cacheHits} hits)</div>
          </div>

          <div style={{ background: "#ecfdf5", border: "1px solid #a7f3d0", color: "#065f46", padding: "10px 12px", borderRadius: 8, fontSize: 12 }}>
            {cfg.impact}
          </div>

          <div style={{ background: "#fffbeb", border: "1px solid #fde68a", color: "#92400e", padding: "10px 12px", borderRadius: 8, fontSize: 12 }}>
            {cfg.warning}
          </div>

          {(running || done || statusText) && (
            <div style={{ marginTop: 4 }}>
              <div style={{ display: "flex", justifyContent: "space-between", fontSize: 12, marginBottom: 4 }}>
                <span>{statusText}</span>
                <strong>{progress}%</strong>
              </div>
              <div style={{ height: 8, background: "#e2e8f0", borderRadius: 999, overflow: "hidden" }}>
                <div
                  style={{
                    width: `${progress}%`,
                    height: "100%",
                    background: done ? "#16a34a" : "#4f46e5",
                    transition: "width 0.3s ease",
                  }}
                />
              </div>
            </div>
          )}
        </div>

        <div
          style={{
            padding: "12px 20px",
            borderTop: "1px solid #e2e8f0",
            backgroundColor: "#f8fafc",
            display: "flex",
            justifyContent: "flex-end",
            gap: 10,
          }}
        >
          <button
            disabled={running}
            onClick={onClose}
            style={{
              padding: "8px 14px",
              borderRadius: 8,
              border: "1px solid #cbd5e1",
              background: "#fff",
              cursor: running ? "not-allowed" : "pointer",
              fontWeight: 600,
              fontSize: 13,
            }}
          >
            {done ? "Close" : "Cancel"}
          </button>
          {!done && (
            <button
              disabled={running}
              onClick={handleRun}
              style={{
                padding: "8px 16px",
                borderRadius: 8,
                border: "none",
                background: running ? "#94a3b8" : cfg.confirmColor,
                color: "#fff",
                cursor: running ? "not-allowed" : "pointer",
                fontWeight: 600,
                fontSize: 13,
              }}
            >
              {running ? "Processing..." : cfg.confirmLabel}
            </button>
          )}
        </div>
      </div>
    </div>
  );
}

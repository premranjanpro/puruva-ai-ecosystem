import React, { useState, useMemo } from "react";

const TABS = [
  { id: "overview", label: "Overview" },
  { id: "stage1", label: "Vector Search (Stage 1)" },
  { id: "rerank", label: "Reranking (Stage 2)" },
  { id: "memory", label: "Memory & Cache" },
  { id: "raw", label: "Raw Payloads" },
];

function safeParseJson(val) {
  if (!val) return {};
  if (typeof val === "object") return val;
  try {
    return JSON.parse(val);
  } catch {
    return {};
  }
}

export default function TelemetryDetailsModal({ inspectingMsg, onClose }) {
  const [activeTab, setActiveTab] = useState("overview");
  const [copied, setCopied] = useState(false);

  const reqPayload = useMemo(
    () => safeParseJson(inspectingMsg?.request_payload),
    [inspectingMsg?.request_payload]
  );
  const resPayload = useMemo(
    () => safeParseJson(inspectingMsg?.response_payload),
    [inspectingMsg?.response_payload]
  );

  if (!inspectingMsg) return null;

  const ragTrace = resPayload.rag_trace || reqPayload.rag_trace || {};
  const stage1 = Array.isArray(ragTrace.stage1) ? ragTrace.stage1 : [];
  const reranked = Array.isArray(ragTrace.reranked) ? ragTrace.reranked : [];
  const memoryHits = ragTrace.memory_hits ?? inspectingMsg.memory_hits ?? 0;
  const ctxTokens = ragTrace.ctx_tokens ?? inspectingMsg.ctx_tokens ?? 0;
  const cacheHit = ragTrace.cache_hit ?? inspectingMsg.cache_hit ?? false;
  const ragUsed = Boolean(ragTrace.rag_used ?? inspectingMsg.rag_used);
  const embeddingInfo = ragTrace.embedding_info || inspectingMsg.embedding_info || "—";

  const inTok = Number(inspectingMsg.input_tokens ?? 0);
  const outTok = Number(inspectingMsg.output_tokens ?? 0);
  const totTok = Number(inspectingMsg.total_tokens ?? (inTok + outTok));
  const estCostUsd = inspectingMsg.cost_usd ?? ((inTok * 0.00000059) + (outTok * 0.00000079));
  const toolLabel = inspectingMsg.tools_called || inspectingMsg.tool_called || inspectingMsg.tool_name || "none";

  const handleCopy = () => {
    const trace = {
      id: inspectingMsg.id,
      role: inspectingMsg.role,
      agent_task: inspectingMsg.agent_task,
      tool_called: toolLabel,
      request_payload: reqPayload,
      response_payload: resPayload,
    };
    navigator.clipboard?.writeText(JSON.stringify(trace, null, 2));
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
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
      onClick={onClose}
    >
      <div
        style={{
          backgroundColor: "#ffffff",
          borderRadius: 12,
          width: "100%",
          maxWidth: 860,
          maxHeight: "90vh",
          display: "flex",
          flexDirection: "column",
          boxShadow: "0 20px 50px rgba(0,0,0,0.25)",
          overflow: "hidden",
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "14px 20px",
            borderBottom: "1px solid #e2e8f0",
            backgroundColor: "#f8fafc",
          }}
        >
          <div style={{ fontWeight: 700, fontSize: 16, color: "#0f172a" }}>
            ✨ Request / Response Telemetry Details
          </div>
          <button
            onClick={onClose}
            style={{
              border: "1px solid #cbd5e1",
              background: "#fff",
              borderRadius: 6,
              padding: "4px 10px",
              cursor: "pointer",
              fontWeight: 600,
              color: "#475569",
            }}
          >
            ✕
          </button>
        </div>

        {/* Tabs */}
        <div
          style={{
            display: "flex",
            gap: 6,
            padding: "10px 20px 0",
            borderBottom: "1px solid #e2e8f0",
            backgroundColor: "#f8fafc",
            overflowX: "auto",
          }}
        >
          {TABS.map((t) => {
            const active = activeTab === t.id;
            return (
              <button
                key={t.id}
                onClick={() => setActiveTab(t.id)}
                style={{
                  padding: "8px 14px",
                  border: "none",
                  borderBottom: active ? "2px solid #4f46e5" : "2px solid transparent",
                  background: active ? "#ffffff" : "transparent",
                  color: active ? "#4f46e5" : "#64748b",
                  fontWeight: active ? 700 : 500,
                  fontSize: 13,
                  cursor: "pointer",
                  borderRadius: "6px 6px 0 0",
                  whiteSpace: "nowrap",
                }}
              >
                {t.label}
                {t.id === "stage1" && stage1.length > 0 ? ` (${stage1.length})` : ""}
                {t.id === "rerank" && reranked.length > 0 ? ` (${reranked.length})` : ""}
              </button>
            );
          })}
        </div>

        {/* Body */}
        <div style={{ padding: 20, overflowY: "auto", flex: 1 }}>
          {activeTab === "overview" && (
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <div
                style={{
                  display: "grid",
                  gridTemplateColumns: "repeat(auto-fit, minmax(110px, 1fr))",
                  gap: 10,
                }}
              >
                <StatBox label="INPUT TOKENS" value={inTok} color="#2563eb" />
                <StatBox label="OUTPUT TOKENS" value={outTok} color="#7c3aed" />
                <StatBox label="TOTAL TOKENS" value={totTok} color="#9333ea" />
                <StatBox
                  label="TOKEN BILL"
                  value={`$${Number(estCostUsd || 0).toFixed(5)}`}
                  color="#059669"
                />
                <StatBox
                  label="TEMPERATURE"
                  value={reqPayload.temperature ?? inspectingMsg.temperature ?? "N/A"}
                  color="#d97706"
                />
                <StatBox
                  label="ACCURACY"
                  value={resPayload.accuracy ?? inspectingMsg.accuracy ?? "—"}
                  color="#16a34a"
                />
              </div>

              <div
                style={{
                  backgroundColor: "#f8fafc",
                  border: "1px solid #e2e8f0",
                  borderRadius: 10,
                  padding: 14,
                  fontSize: 13,
                  display: "flex",
                  flexDirection: "column",
                  gap: 8,
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", flexWrap: "wrap", gap: 8 }}>
                  <span>
                    <strong>🤖 Agent Task:</strong>{" "}
                    <code style={{ background: "#e0e7ff", padding: "2px 6px", borderRadius: 4 }}>
                      {inspectingMsg.agent_task || "—"}
                    </code>
                  </span>
                  <span>
                    <strong>🔧 Tool Called:</strong>{" "}
                    <code style={{ background: "#e0e7ff", padding: "2px 6px", borderRadius: 4 }}>
                      {toolLabel}
                    </code>
                  </span>
                </div>
                <div>
                  <strong>📚 RAG / Vector Search:</strong>{" "}
                  {ragUsed ? (
                    <span style={{ color: "#16a34a", fontWeight: 600 }}>
                      ✅ Yes ({stage1.length} stage-1 → {reranked.filter((r) => r.selected).length} selected)
                    </span>
                  ) : (
                    <span style={{ color: "#dc2626", fontWeight: 600 }}>
                      ❌ No — No vector search executed for this turn
                    </span>
                  )}
                </div>
                <div>
                  <strong>🧬 Embedding:</strong> {embeddingInfo}
                </div>
                <div style={{ display: "flex", justifyContent: "space-between", flexWrap: "wrap", gap: 8 }}>
                  <span>
                    <strong>⚡ Answer Cache Hit:</strong> {cacheHit ? "✅ Yes" : "No"}
                  </span>
                  <span>
                    <strong>🧠 Memory Hits / Ctx Tokens:</strong> {memoryHits} memories • {ctxTokens} ctx tokens
                  </span>
                </div>
                {inspectingMsg.tool_reason && (
                  <div>
                    <strong>💡 Tool / Route Reason:</strong> {inspectingMsg.tool_reason}
                  </div>
                )}
                {inspectingMsg.tool_args && (
                  <div>
                    <strong>📥 Tool Args:</strong>{" "}
                    <code style={{ background: "#e2e8f0", padding: "2px 6px", borderRadius: 4, wordBreak: "break-word" }}>
                      {inspectingMsg.tool_args}
                    </code>
                  </div>
                )}
              </div>
            </div>
          )}

          {activeTab === "stage1" && (
            <div>
              {stage1.length === 0 ? (
                <EmptyNote text="No Stage-1 vector search candidates recorded for this turn." />
              ) : (
                <table style={{ width: "100%", borderCollapse: "collapse", fontSize: 12 }}>
                  <thead>
                    <tr style={{ backgroundColor: "#f1f5f9", textAlign: "left" }}>
                      <th style={thStyle}>Rank</th>
                      <th style={thStyle}>Source Type</th>
                      <th style={thStyle}>Doc ID</th>
                      <th style={thStyle}>Vector Score</th>
                      <th style={thStyle}>Text Preview</th>
                    </tr>
                  </thead>
                  <tbody>
                    {stage1.map((row, idx) => (
                      <tr key={idx} style={{ borderBottom: "1px solid #e2e8f0" }}>
                        <td style={tdStyle}>#{row.rank_before ?? idx + 1}</td>
                        <td style={tdStyle}>
                          <code style={{ background: "#f1f5f9", padding: "2px 5px", borderRadius: 4 }}>
                            {row.source_type || "—"}
                          </code>
                        </td>
                        <td style={tdStyle}>{row.doc_id || "—"}</td>
                        <td style={tdStyle}>{Number(row.vector_score ?? 0).toFixed(4)}</td>
                        <td style={{ ...tdStyle, maxWidth: 340, wordBreak: "break-word" }}>
                          {row.text_preview || "—"}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          )}

          {activeTab === "rerank" && (
            <div>
              {reranked.length === 0 ? (
                <EmptyNote text="No Stage-2 reranking trace recorded for this turn." />
              ) : (
                <table style={{ width: "100%", borderCollapse: "collapse", fontSize: 12 }}>
                  <thead>
                    <tr style={{ backgroundColor: "#f1f5f9", textAlign: "left" }}>
                      <th style={thStyle}>Before</th>
                      <th style={thStyle}>After</th>
                      <th style={thStyle}>Source Type</th>
                      <th style={thStyle}>Vector</th>
                      <th style={thStyle}>Rerank</th>
                      <th style={thStyle}>Selected</th>
                      <th style={thStyle}>Text Preview</th>
                    </tr>
                  </thead>
                  <tbody>
                    {reranked.map((row, idx) => (
                      <tr
                        key={idx}
                        style={{
                          borderBottom: "1px solid #e2e8f0",
                          backgroundColor: row.selected ? "#f0fdf4" : "transparent",
                        }}
                      >
                        <td style={tdStyle}>#{row.rank_before ?? "—"}</td>
                        <td style={tdStyle}>
                          <strong>#{row.rank_after ?? idx + 1}</strong>
                        </td>
                        <td style={tdStyle}>
                          <code style={{ background: "#f1f5f9", padding: "2px 5px", borderRadius: 4 }}>
                            {row.source_type || "—"}
                          </code>
                        </td>
                        <td style={tdStyle}>{Number(row.vector_score ?? 0).toFixed(4)}</td>
                        <td style={tdStyle}>
                          <strong>{Number(row.rerank_score ?? 0).toFixed(4)}</strong>
                        </td>
                        <td style={tdStyle}>{row.selected ? "✅ Yes" : "No"}</td>
                        <td style={{ ...tdStyle, maxWidth: 280, wordBreak: "break-word" }}>
                          {row.text_preview || "—"}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          )}

          {activeTab === "memory" && (
            <div style={{ display: "flex", flexDirection: "column", gap: 12, fontSize: 13 }}>
              <div style={{ padding: 14, borderRadius: 8, border: "1px solid #e2e8f0", backgroundColor: "#f8fafc" }}>
                <div><strong>⚡ Answer Cache Hit:</strong> {cacheHit ? "Yes" : "No"}</div>
                <div style={{ marginTop: 6 }}><strong>🧠 Memory Hits:</strong> {memoryHits}</div>
                <div style={{ marginTop: 6 }}><strong>🧩 Context Tokens:</strong> {ctxTokens}</div>
              </div>
            </div>
          )}

          {activeTab === "raw" && (
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <div>
                <div style={{ fontWeight: 600, fontSize: 13, marginBottom: 6 }}>LLM Request Payload:</div>
                <pre style={preStyle}>{JSON.stringify(reqPayload, null, 2)}</pre>
              </div>
              <div>
                <div style={{ fontWeight: 600, fontSize: 13, marginBottom: 6 }}>LLM / System Response Payload:</div>
                <pre style={preStyle}>{JSON.stringify(resPayload, null, 2)}</pre>
              </div>
            </div>
          )}
        </div>

        {/* Footer */}
        <div
          style={{
            display: "flex",
            justifyContent: "flex-end",
            gap: 10,
            padding: "12px 20px",
            borderTop: "1px solid #e2e8f0",
            backgroundColor: "#f8fafc",
          }}
        >
          <button
            onClick={handleCopy}
            style={{
              padding: "8px 14px",
              borderRadius: 8,
              border: "1px solid #cbd5e1",
              background: "#fff",
              cursor: "pointer",
              fontWeight: 600,
              fontSize: 13,
            }}
          >
            {copied ? "✅ Copied!" : "📋 Copy Trace JSON"}
          </button>
          <button
            onClick={onClose}
            style={{
              padding: "8px 16px",
              borderRadius: 8,
              border: "none",
              background: "#4f46e5",
              color: "#fff",
              cursor: "pointer",
              fontWeight: 600,
              fontSize: 13,
            }}
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
}

function StatBox({ label, value, color }) {
  return (
    <div
      style={{
        border: "1px solid #e2e8f0",
        borderRadius: 8,
        padding: "10px 12px",
        backgroundColor: "#ffffff",
      }}
    >
      <div style={{ fontSize: 10, fontWeight: 700, color: "#64748b" }}>{label}</div>
      <div style={{ fontSize: 17, fontWeight: 800, color, marginTop: 2 }}>{value}</div>
    </div>
  );
}

function EmptyNote({ text }) {
  return (
    <div style={{ padding: 24, textAlign: "center", color: "#64748b", fontSize: 13 }}>
      {text}
    </div>
  );
}

const thStyle = { padding: "8px 10px", borderBottom: "1px solid #cbd5e1", fontWeight: 700 };
const tdStyle = { padding: "8px 10px", verticalAlign: "top" };
const preStyle = {
  backgroundColor: "#0f172a",
  color: "#e2e8f0",
  padding: 12,
  borderRadius: 8,
  fontSize: 12,
  overflowX: "auto",
  maxHeight: 260,
  margin: 0,
};

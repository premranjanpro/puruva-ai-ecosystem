import React, { useEffect, useState } from "react";

export default function SystemHealthPage() {
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [fixingId, setFixingId] = useState(null);
  const [fixMsg, setFixMsg] = useState("");
  const [bottomTab, setBottomTab] = useState("tables");

  const loadHealth = async () => {
    setLoading(true);
    try {
      const res = await fetch("/api/admin/system-health");
      if (res.ok) {
        setData(await res.json());
      }
    } catch {
      // ignore
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadHealth();
  }, []);

  const handleFix = async (sug) => {
    setFixingId(sug.id);
    setFixMsg("");
    try {
      if (sug.action_type === "reindex_rag") {
        const token = localStorage.getItem("admin_token") || localStorage.getItem("token") || "";
        const res = await fetch("/api/kids/rag/reindex-all", {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            ...(token ? { Authorization: `Bearer ${token}` } : {}),
          },
          body: JSON.stringify({}),
        });
        const body = await res.json().catch(() => ({}));
        setFixMsg(res.ok ? `✅ RAG Re-Index completed! (${body.indexed ?? 0} indexed)` : `❌ Re-index failed (${res.status}): ${body.error || body.detail || "Server error"}`);
      } else {
        const res = await fetch("/api/admin/system-health/fix", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ actionType: sug.action_type, target: sug.target }),
        });
        const body = await res.json().catch(() => ({}));
        setFixMsg(res.ok ? `✅ ${body.message || "Fixed!"}` : `❌ ${body.error || "Fix failed"}`);
      }
      await loadHealth();
    } catch (e) {
      setFixMsg(`❌ Error: ${e?.message || "Failed"}`);
    } finally {
      setFixingId(null);
    }
  };

  return (
    <div style={{ padding: 24, maxWidth: 1280, margin: "0 auto", display: "flex", flexDirection: "column", gap: 20 }}>
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: 12 }}>
        <div>
          <h2 style={{ margin: 0, fontSize: 22, fontWeight: 800, color: "#0f172a" }}>
            🩺 AI System Health &amp; DB Diagnostics
          </h2>
          <p style={{ margin: "4px 0 0", fontSize: 13, color: "#64748b" }}>
            Live service status, latency/overload detection, PostgreSQL table sizes, index health &amp; 1-click AI fixes.
          </p>
        </div>
        <button
          onClick={loadHealth}
          disabled={loading}
          style={{
            padding: "8px 16px",
            borderRadius: 8,
            border: "none",
            background: "#4f46e5",
            color: "#fff",
            fontWeight: 700,
            cursor: "pointer",
          }}
        >
          {loading ? "Checking..." : "🔄 Refresh Health"}
        </button>
      </div>

      {fixMsg && (
        <div
          style={{
            padding: "10px 14px",
            borderRadius: 8,
            background: fixMsg.startsWith("❌") ? "#fef2f2" : "#ecfdf5",
            border: `1px solid ${fixMsg.startsWith("❌") ? "#fecaca" : "#a7f3d0"}`,
            color: fixMsg.startsWith("❌") ? "#b91c1c" : "#065f46",
            fontWeight: 600,
            fontSize: 13,
          }}
        >
          {fixMsg}
        </div>
      )}

      {/* Summary Cards */}
      <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))", gap: 12 }}>
        <SummaryCard label="SERVICES UP" value={`${(data?.services || []).filter((s) => s.status === "UP").length} / ${(data?.services || []).length}`} color="#16a34a" />
        <SummaryCard label="TOTAL DB SIZE" value={data?.total_db_size || "—"} color="#2563eb" />
        <SummaryCard label="TOTAL TABLES" value={data?.table_count ?? 0} color="#7c3aed" />
        <SummaryCard label="AI SUGGESTIONS" value={(data?.suggestions || []).length} color={(data?.suggestions || []).length > 0 ? "#d97706" : "#16a34a"} />
      </div>

      {/* AI Auto-Suggestions */}
      {(data?.suggestions || []).length > 0 && (
        <div style={{ background: "#fffbeb", border: "1px solid #fde68a", borderRadius: 12, padding: 16 }}>
          <div style={{ fontWeight: 800, fontSize: 15, color: "#92400e", marginBottom: 10 }}>
            🤖 AI Auto-Diagnostics &amp; 1-Click Fixes
          </div>
          <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
            {data.suggestions.map((sug) => (
              <div
                key={sug.id}
                style={{
                  background: "#fff",
                  border: "1px solid #fcd34d",
                  borderRadius: 8,
                  padding: "12px 14px",
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center",
                  gap: 12,
                  flexWrap: "wrap",
                }}
              >
                <div>
                  <div style={{ fontWeight: 700, fontSize: 13, color: "#0f172a" }}>{sug.title}</div>
                  <div style={{ fontSize: 12, color: "#475569", marginTop: 2 }}>{sug.description}</div>
                </div>
                <button
                  disabled={fixingId === sug.id}
                  onClick={() => handleFix(sug)}
                  style={{
                    padding: "7px 14px",
                    borderRadius: 8,
                    border: "none",
                    background: "#d97706",
                    color: "#fff",
                    fontWeight: 700,
                    fontSize: 12,
                    cursor: "pointer",
                    whiteSpace: "nowrap",
                  }}
                >
                  {fixingId === sug.id ? "Fixing..." : sug.button_label}
                </button>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Services Grid */}
      <div style={{ background: "#fff", border: "1px solid #e2e8f0", borderRadius: 12, padding: 16 }}>
        <div style={{ fontWeight: 800, fontSize: 15, color: "#0f172a", marginBottom: 12 }}>
          🖥️ Running Services &amp; Overload Check
        </div>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(230px, 1fr))", gap: 10 }}>
          {(data?.services || []).map((svc) => (
            <div
              key={svc.name}
              style={{
                border: `1px solid ${svc.status === "UP" ? "#bbf7d0" : "#fecaca"}`,
                background: svc.status === "UP" ? "#f0fdf4" : "#fef2f2",
                borderRadius: 10,
                padding: 12,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <strong style={{ fontSize: 13, color: "#0f172a" }}>{svc.name}</strong>
                <span
                  style={{
                    fontSize: 11,
                    fontWeight: 800,
                    padding: "2px 8px",
                    borderRadius: 999,
                    background: svc.status === "UP" ? "#16a34a" : "#dc2626",
                    color: "#fff",
                  }}
                >
                  {svc.status}
                </span>
              </div>
              <div style={{ fontSize: 12, color: "#475569", marginTop: 6 }}>
                Latency: <strong>{svc.latency_ms} ms</strong> {svc.overload ? "• ⚠️ OVERLOAD" : ""}
              </div>
              {svc.issue && <div style={{ fontSize: 11.5, color: "#b91c1c", marginTop: 4 }}>Issue: {svc.issue}</div>}
              {svc.down_since && <div style={{ fontSize: 11, color: "#991b1b", marginTop: 2 }}>Down since: {svc.down_since}</div>}
            </div>
          ))}
        </div>
      </div>

      {/* Bottom 2 Tabs: Tables vs Live System Logs */}
      <div style={{ background: "#fff", border: "1px solid #e2e8f0", borderRadius: 12, padding: 16 }}>
        <div style={{ display: "flex", gap: 8, borderBottom: "1px solid #e2e8f0", paddingBottom: 10, marginBottom: 14 }}>
          <button
            onClick={() => setBottomTab("tables")}
            style={{
              padding: "7px 14px",
              borderRadius: 8,
              border: "none",
              background: bottomTab === "tables" ? "#4f46e5" : "#f1f5f9",
              color: bottomTab === "tables" ? "#fff" : "#334155",
              fontWeight: 700,
              fontSize: 13,
              cursor: "pointer",
            }}
          >
            🗄️ PostgreSQL Tables ({(data?.tables || []).length})
          </button>
          <button
            onClick={() => setBottomTab("logs")}
            style={{
              padding: "7px 14px",
              borderRadius: 8,
              border: "none",
              background: bottomTab === "logs" ? "#4f46e5" : "#f1f5f9",
              color: bottomTab === "logs" ? "#fff" : "#334155",
              fontWeight: 700,
              fontSize: 13,
              cursor: "pointer",
            }}
          >
            📜 Live System Logs
          </button>
        </div>

        {bottomTab === "tables" ? (
          <div style={{ overflowX: "auto" }}>
            <table style={{ width: "100%", borderCollapse: "collapse", fontSize: 12.5 }}>
              <thead>
                <tr style={{ background: "#f1f5f9", textAlign: "left" }}>
                  <th style={th}>Table</th>
                  <th style={th}>Rows</th>
                  <th style={th}>Total Size</th>
                  <th style={th}>Index Size</th>
                  <th style={th}>Seq Scans</th>
                  <th style={th}>Idx Scans</th>
                  <th style={th}>Index Status</th>
                </tr>
              </thead>
              <tbody>
                {(data?.tables || []).map((t) => (
                  <tr key={t.table_name} style={{ borderBottom: "1px solid #e2e8f0" }}>
                    <td style={td}><code>{t.table_name}</code></td>
                    <td style={td}>{t.row_count}</td>
                    <td style={td}><strong>{t.total_size}</strong></td>
                    <td style={td}>{t.index_size}</td>
                    <td style={td}>{t.seq_scan}</td>
                    <td style={td}>{t.idx_scan}</td>
                    <td style={td}>
                      {t.needs_index ? (
                        <span style={{ color: "#d97706", fontWeight: 700 }}>⚠️ Needs Index</span>
                      ) : (
                        <span style={{ color: "#16a34a", fontWeight: 700 }}>✅ Healthy</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <pre
            style={{
              background: "#0f172a",
              color: "#e2e8f0",
              padding: 14,
              borderRadius: 8,
              fontSize: 12,
              maxHeight: 360,
              overflowY: "auto",
              margin: 0,
              whiteSpace: "pre-wrap",
            }}
          >
            {[
              `[${data?.checked_at || new Date().toISOString()}] System Health Probe Completed`,
              ...(data?.services || []).map(
                (s) =>
                  `[${s.status}] ${s.name} • ${s.latency_ms}ms${s.overload ? " [OVERLOAD]" : ""}${s.issue ? ` • Issue: ${s.issue}` : ""}`
              ),
              ...(data?.suggestions || []).map((sg) => `[SUGGESTION] ${sg.title}: ${sg.description}`),
            ].join("\n")}
          </pre>
        )}
      </div>
    </div>
  );
}

function SummaryCard({ label, value, color }) {
  return (
    <div style={{ background: "#fff", border: "1px solid #e2e8f0", borderRadius: 10, padding: "12px 14px" }}>
      <div style={{ fontSize: 11, fontWeight: 700, color: "#64748b" }}>{label}</div>
      <div style={{ fontSize: 22, fontWeight: 800, color, marginTop: 4 }}>{value}</div>
    </div>
  );
}

const th = { padding: "8px 10px", borderBottom: "1px solid #cbd5e1", fontWeight: 700 };
const td = { padding: "8px 10px" };

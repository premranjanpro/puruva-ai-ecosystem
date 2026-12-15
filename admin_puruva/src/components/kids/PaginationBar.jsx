import React from "react";

export default function PaginationBar({ page, total, pageSize = 50, onPageChange }) {
  const totalPages = Math.max(1, Math.ceil(total / pageSize));
  if (total <= pageSize) return null;

  const start = (page - 1) * pageSize + 1;
  const end = Math.min(total, page * pageSize);

  return (
    <div
      style={{
        display: "flex",
        justifyContent: "space-between",
        alignItems: "center",
        padding: "10px 14px",
        background: "#f8fafc",
        border: "1px solid #e2e8f0",
        borderRadius: 10,
        fontSize: 12.5,
        marginTop: 10,
        flexWrap: "wrap",
        gap: 8,
      }}
    >
      <span style={{ color: "#475569" }}>
        Showing <strong>{start}–{end}</strong> of <strong>{total}</strong>
      </span>
      <div style={{ display: "flex", gap: 6, alignItems: "center" }}>
        <button
          disabled={page <= 1}
          onClick={() => onPageChange(page - 1)}
          style={btn(page <= 1)}
        >
          ◀ Prev
        </button>
        <span style={{ fontWeight: 700, color: "#0f172a" }}>
          Page {page} / {totalPages}
        </span>
        <button
          disabled={page >= totalPages}
          onClick={() => onPageChange(page + 1)}
          style={btn(page >= totalPages)}
        >
          Next ▶
        </button>
      </div>
    </div>
  );
}

const btn = (disabled) => ({
  padding: "5px 12px",
  borderRadius: 7,
  border: "1px solid #cbd5e1",
  background: disabled ? "#f1f5f9" : "#ffffff",
  color: disabled ? "#94a3b8" : "#0f172a",
  fontWeight: 700,
  fontSize: 12,
  cursor: disabled ? "not-allowed" : "pointer",
});

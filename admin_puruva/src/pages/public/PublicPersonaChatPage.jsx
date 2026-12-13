import React, { useState, useEffect } from 'react';
import { Send, Phone, ShieldCheck, Sparkles, BookOpen } from 'lucide-react';

export default function PublicPersonaChatPage({ personaId = 'kids' }) {
  const [phone, setPhone] = useState('');
  const [otp, setOtp] = useState('1234');
  const [name, setName] = useState('');
  const [isAuthed, setIsAuthed] = useState(false);
  const [authError, setAuthError] = useState('');
  const [ragDocs, setRagDocs] = useState([]);
  const [messages, setMessages] = useState([
    { role: 'assistant', text: `Hi! Welcome to Puruva AI (${personaId}). Ask me anything!` }
  ]);
  const [input, setInput] = useState('');
  const [sending, setSending] = useState(false);

  useEffect(() => {
    fetch(`/api/public/persona/${encodeURIComponent(personaId)}/rag`)
      .then((r) => (r.ok ? r.json() : null))
      .then((data) => {
        if (data?.items) setRagDocs(data.items);
      })
      .catch(() => {});
  }, [personaId]);

  const handleAuth = async (e) => {
    e.preventDefault();
    setAuthError('');
    if (!phone.trim() || phone.trim().length < 8) {
      setAuthError('Please enter a valid mobile number.');
      return;
    }
    if (otp.trim() !== '1234') {
      setAuthError('Invalid OTP. Default OTP is 1234.');
      return;
    }
    try {
      const res = await fetch('/api/auth/login-otp', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          phone: phone.trim(),
          otp: otp.trim(),
          name: name.trim() || undefined,
          persona_id: personaId,
        }),
      });
      if (res.ok) {
        const data = await res.json();
        if (data?.token) localStorage.setItem('public_chat_token', data.token);
      }
    } catch {
      // Allow graceful session continuation when OTP is 1234
    }
    setIsAuthed(true);
  };

  const handleSend = async (e) => {
    e.preventDefault();
    const text = input.trim();
    if (!text || sending) return;
    setMessages((prev) => [...prev, { role: 'user', text }]);
    setInput('');
    setSending(true);
    try {
      const matchedRag = ragDocs.find((d) =>
        (d.content_text || '').toLowerCase().includes(text.toLowerCase().split(' ')[0])
      );
      const reply = matchedRag
        ? `[${matchedRag.title}] ${(matchedRag.content_text || '').slice(0, 320)}`
        : `(${personaId} AI) I received: "${text}". Connected to ${ragDocs.length} RAG knowledge docs.`;
      setMessages((prev) => [...prev, { role: 'assistant', text: reply }]);
    } finally {
      setSending(false);
    }
  };

  return (
    <div style={{ minHeight: '100vh', background: '#f1f5f9', display: 'flex', alignItems: 'center', justifyContent: 'center', padding: '20px' }}>
      <div style={{ width: '100%', maxWidth: '640px', background: '#ffffff', borderRadius: '16px', boxShadow: '0 10px 30px rgba(15,23,42,0.08)', overflow: 'hidden', border: '1px solid #e2e8f0' }}>
        <div style={{ background: 'linear-gradient(135deg, #2563eb, #7c3aed)', color: '#fff', padding: '16px 20px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <Sparkles size={20} />
            <div>
              <div style={{ fontWeight: 700, fontSize: '16px' }}>Puruva AI — {personaId}</div>
              <div style={{ fontSize: '12px', opacity: 0.9 }}>Public Persona Chat • {ragDocs.length} RAG Docs Active</div>
            </div>
          </div>
          <BookOpen size={18} />
        </div>

        {!isAuthed ? (
          <form onSubmit={handleAuth} style={{ padding: '24px', display: 'grid', gap: '12px' }}>
            <h3 style={{ margin: 0, fontSize: '16px', color: '#0f172a' }}>Sign In / Register with Mobile</h3>
            <p style={{ margin: 0, fontSize: '13px', color: '#64748b' }}>Enter any mobile number and default OTP <strong>1234</strong> to start chatting.</p>
            <input
              type="tel"
              placeholder="Mobile Number (e.g. 9876543210)"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              style={{ padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '14px' }}
              required
            />
            <input
              type="text"
              placeholder="Your Name (optional for new user)"
              value={name}
              onChange={(e) => setName(e.target.value)}
              style={{ padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '14px' }}
            />
            <input
              type="text"
              placeholder="OTP (default: 1234)"
              value={otp}
              onChange={(e) => setOtp(e.target.value)}
              style={{ padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '14px' }}
              required
            />
            {authError && <div style={{ color: '#ef4444', fontSize: '13px', fontWeight: 600 }}>{authError}</div>}
            <button type="submit" style={{ padding: '11px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 700, fontSize: '14px', cursor: 'pointer', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px' }}>
              <ShieldCheck size={16} /> Continue to Chat
            </button>
          </form>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', height: '480px' }}>
            <div style={{ flex: 1, padding: '16px', overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: '10px' }}>
              {messages.map((m, idx) => (
                <div key={idx} style={{ alignSelf: m.role === 'user' ? 'flex-end' : 'flex-start', maxWidth: '80%', padding: '10px 14px', borderRadius: '12px', background: m.role === 'user' ? '#2563eb' : '#f1f5f9', color: m.role === 'user' ? '#fff' : '#0f172a', fontSize: '13.5px' }}>
                  {m.text}
                </div>
              ))}
            </div>
            <form onSubmit={handleSend} style={{ padding: '12px', borderTop: '1px solid #e2e8f0', display: 'flex', gap: '8px' }}>
              <input
                type="text"
                placeholder={`Ask ${personaId} anything...`}
                value={input}
                onChange={(e) => setInput(e.target.value)}
                style={{ flex: 1, padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '14px' }}
              />
              <button type="submit" disabled={sending} style={{ padding: '10px 16px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer', display: 'flex', alignItems: 'center', gap: '6px' }}>
                <Send size={15} /> Send
              </button>
            </form>
          </div>
        )}
      </div>
    </div>
  );
}

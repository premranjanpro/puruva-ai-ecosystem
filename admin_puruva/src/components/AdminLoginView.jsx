import React, { useState } from 'react';
import { Shield } from 'lucide-react';

export default function AdminLoginView({ onLoginSuccess }) {
  const [usernameInput, setUsernameInput] = useState('');
  const [passwordInput, setPasswordInput] = useState('');
  const [loginError, setLoginError] = useState('');

  const handleSubmit = async (e) => {
    e.preventDefault();
    setLoginError('');
    try {
      const res = await fetch('/api/auth/admin-login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ username: usernameInput, password: passwordInput }),
      });
      if (res.ok) {
        const data = await res.json();
        localStorage.setItem('admin_token', data.token);
        localStorage.setItem('admin_logged_in', 'true');
        onLoginSuccess();
      } else {
        setLoginError('Invalid username or password');
      }
    } catch {
      setLoginError('Unable to reach backend API');
    }
  };

  return (
    <div style={{
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      minHeight: '100vh',
      backgroundColor: '#0f172a',
      fontFamily: 'Inter, sans-serif',
    }}>
      <div style={{
        backgroundColor: '#ffffff',
        border: '1px solid #e2e8f0',
        borderRadius: '16px',
        padding: '40px',
        width: '100%',
        maxWidth: '400px',
        boxShadow: '0 10px 25px -5px rgba(0, 0, 0, 0.1)',
        boxSizing: 'border-box',
      }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '10px', marginBottom: '24px' }}>
          <Shield size={32} style={{ color: '#2563eb' }} />
          <h2 style={{ margin: 0, fontSize: '24px', fontWeight: 800, color: '#0f172a' }}>Pruva Voice Admin</h2>
        </div>
        <p style={{ color: '#64748b', fontSize: '14px', textAlign: 'center', marginBottom: '30px', marginTop: 0 }}>
          Enter your credentials to access the control center.
        </p>

        <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
          <label style={{ display: 'flex', flexDirection: 'column', gap: '6px', fontSize: '13px', fontWeight: 600, color: '#1e293b' }}>
            Username
            <input
              type="text"
              value={usernameInput}
              onChange={(e) => setUsernameInput(e.target.value)}
              placeholder="Enter username"
              required
              style={{ padding: '10px 14px', border: '1px solid #cbd5e1', borderRadius: '8px', color: '#0f172a' }}
            />
          </label>
          <label style={{ display: 'flex', flexDirection: 'column', gap: '6px', fontSize: '13px', fontWeight: 600, color: '#1e293b' }}>
            Password
            <input
              type="password"
              value={passwordInput}
              onChange={(e) => setPasswordInput(e.target.value)}
              placeholder="Enter password"
              required
              style={{ padding: '10px 14px', border: '1px solid #cbd5e1', borderRadius: '8px', color: '#0f172a' }}
            />
          </label>

          {loginError && (
            <div style={{ color: '#ef4444', fontSize: '13px', fontWeight: 500, textAlign: 'center' }}>
              {loginError}
            </div>
          )}

          <button type="submit" className="btn-primary" style={{ justifyContent: 'center', padding: '12px', borderRadius: '8px', fontSize: '14px', marginTop: '10px' }}>
            Sign In
          </button>
        </form>
      </div>
    </div>
  );
}

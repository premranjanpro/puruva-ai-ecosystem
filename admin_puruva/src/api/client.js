/**
 * Shared API client & environment-configured service URLs for admin_puruva.
 * Replaces raw hardcoded localhost URLs and centralizes auth + JSON error handling.
 */

export const AI_BRAIN_URL = (import.meta.env.VITE_AI_BRAIN_URL || 'http://localhost:8090').replace(/\/+$/, '');
export const API_BASE_URL = (import.meta.env.VITE_API_BASE_URL || '').replace(/\/+$/, '');

export async function apiFetch(path, options = {}) {
  const token = localStorage.getItem('admin_token');
  const headers = new Headers(options.headers || {});
  if (token && !headers.has('Authorization')) {
    headers.set('Authorization', `Bearer ${token}`);
  }
  if (options.body && !(options.body instanceof FormData) && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json');
  }

  const url = path.startsWith('http') ? path : `${API_BASE_URL}${path}`;
  const res = await fetch(url, { ...options, headers });
  if (res.status === 401 && !url.includes('/api/auth/admin-login')) {
    localStorage.removeItem('admin_token');
    localStorage.removeItem('admin_logged_in');
  }
  return res;
}

export async function apiJson(path, options = {}) {
  const res = await apiFetch(path, options);
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(data.error || data.title || `Request failed (${res.status})`);
  }
  return data;
}

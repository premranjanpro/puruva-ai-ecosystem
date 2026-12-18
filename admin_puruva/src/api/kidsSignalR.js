import * as signalR from '@microsoft/signalr';

let sharedConn = null;
let startPromise = null;
const listeners = new Set();

function buildConnection() {
  const conn = new signalR.HubConnectionBuilder()
    .withUrl('/hubs/calls', {
      accessTokenFactory: () => localStorage.getItem('admin_token') || '',
    })
    .withAutomaticReconnect([0, 2000, 5000, 10000])
    .build();

  conn.on('KidsTimelineMessage', (msg) => {
    listeners.forEach((fn) => {
      try {
        fn('message', msg);
      } catch {
        // isolate subscriber errors
      }
    });
  });

  conn.onreconnected(() => {
    conn.invoke('JoinAdminTimeline').catch(() => {});
    listeners.forEach((fn) => fn('state', 'connected'));
  });

  conn.onclose(() => {
    listeners.forEach((fn) => fn('state', 'disconnected'));
  });

  return conn;
}

export async function ensureAdminSignalR() {
  if (!localStorage.getItem('admin_token')) return 'disconnected';
  if (!sharedConn) {
    sharedConn = buildConnection();
  }
  if (sharedConn.state === signalR.HubConnectionState.Connected) {
    return 'connected';
  }
  if (!startPromise) {
    startPromise = sharedConn
      .start()
      .then(() => sharedConn.invoke('JoinAdminTimeline').catch(() => {}))
      .then(() => 'connected')
      .catch(() => 'disconnected')
      .finally(() => {
        startPromise = null;
      });
  }
  return startPromise;
}

export function subscribeKidsTimeline(onEvent) {
  listeners.add(onEvent);
  ensureAdminSignalR().then((st) => onEvent('state', st));
  return () => {
    listeners.delete(onEvent);
  };
}

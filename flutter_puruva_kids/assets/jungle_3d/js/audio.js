// WebAudio Kids SFX Module
const audioCtx = typeof AudioContext !== 'undefined' ? new AudioContext() : null;

export function playTone(freq, dur = 0.16, type = 'sine') {
  if (!audioCtx) return;
  if (audioCtx.state === 'suspended') audioCtx.resume();
  const osc = audioCtx.createOscillator();
  const gain = audioCtx.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(freq, audioCtx.currentTime);
  gain.gain.setValueAtTime(0.14, audioCtx.currentTime);
  gain.gain.exponentialRampToValueAtTime(0.001, audioCtx.currentTime + dur);
  osc.connect(gain);
  gain.connect(audioCtx.destination);
  osc.start();
  osc.stop(audioCtx.currentTime + dur);
}

export function playSuccessChime() {
  playTone(523.25, 0.12, 'triangle');
  setTimeout(() => playTone(659.25, 0.12, 'triangle'), 100);
  setTimeout(() => playTone(783.99, 0.22, 'triangle'), 200);
}

// Todo el sonido se sintetiza en vivo: sin archivos externos.
export class Audio {
  constructor() { this.on = true; this.music = true; this.last = {}; }
  init() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume(); return; }
    const C = window.AudioContext || window.webkitAudioContext; if (!C) return; const c = (this.ctx = new C());
    this.out = c.createGain(); this.out.gain.value = this.on ? 0.8 : 0; const k = c.createDynamicsCompressor(); k.threshold.value = -16; k.ratio.value = 6; const lp = (this.lp = c.createBiquadFilter()); lp.type = 'lowpass'; lp.Q.value = 0.4; lp.frequency.value = this.cab ? 2400 : 20000; this.out.connect(lp); lp.connect(k); k.connect(c.destination);
    const n = c.sampleRate * 2, b = (this.nz = c.createBuffer(1, n, c.sampleRate)), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
    this.eg = c.createGain(); this.eg.gain.value = 0; const f = (this.ef = c.createBiquadFilter()); f.type = 'lowpass'; f.frequency.value = 240; this.eo = [1, 0.503, 1.51].map((r, i) => { const o = c.createOscillator(); o.type = i === 2 ? 'square' : 'sawtooth'; o.r = r; const g = c.createGain(); g.gain.value = [0.5, 0.6, 0.16][i]; o.connect(g); g.connect(f); o.start(); return o; }); f.connect(this.eg); this.eg.connect(this.out);
    const rs = c.createBufferSource(); rs.buffer = b; rs.loop = true; const rf = c.createBiquadFilter(); rf.type = 'lowpass'; rf.frequency.value = 110; this.rg = c.createGain(); this.rg.gain.value = 0; rs.connect(rf); rf.connect(this.rg); this.rg.connect(this.out); rs.start(); this.rum = 0;
    this.mg = c.createGain(); this.mg.gain.value = 0.16; this.mg.connect(this.out); this.beat = 0; this.nb = c.currentTime + 0.1;
  }
  setCab(v) { this.cab = v; if (this.lp) this.lp.frequency.setTargetAtTime(v ? 2400 : 20000, this.ctx.currentTime, 0.08); } // dentro de la cabina todo suena apagado
  setOn(v) { this.on = v; if (this.out) this.out.gain.value = v ? 0.8 : 0; }
  gate(k, t) { const n = this.ctx.currentTime; if (n - (this.last[k] ?? -9) < t) return false; this.last[k] = n; return true; }
  noise(v, dur, type, f0, f1, q = 0.8, to, when = 0) { const c = this.ctx, t = c.currentTime + when, s = c.createBufferSource(); s.buffer = this.nz; const f = c.createBiquadFilter(); f.type = type; f.Q.value = q; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur); const g = c.createGain(); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(0.0008, t + dur); s.connect(f); f.connect(g); g.connect(to || this.out); s.start(t, Math.random()); s.stop(t + dur); }
  tone(v, dur, type, f0, f1, to, when = 0) { const c = this.ctx, t = c.currentTime + when, o = c.createOscillator(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(15, f1), t + dur); const g = c.createGain(); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(0.0008, t + dur); o.connect(g); g.connect(to || this.out); o.start(t); o.stop(t + dur); }
  play(k, v = 1) {
    if (!this.ctx || !this.on) return; const r = 0.85 + Math.random() * 0.3; v = Math.min(1, v); if (v < 0.03) return;
    switch (k) {
      case 'concrete': if (!this.gate(k, 0.045)) return; this.noise(0.55 * v, 0.34, 'lowpass', 1500 * r, 140); this.tone(0.4 * v, 0.2, 'sine', 95 * r, 34); break;
      case 'brick': if (!this.gate(k, 0.045)) return; this.noise(0.45 * v, 0.24, 'bandpass', 1300 * r, 320, 0.7); this.noise(0.2 * v, 0.12, 'highpass', 2600, 1500, 0.7, null, 0.05); break;
      case 'wood': if (!this.gate(k, 0.05)) return; this.noise(0.5 * v, 0.13, 'bandpass', 900 * r, 360, 2.4); this.noise(0.3 * v, 0.08, 'bandpass', 1500 * r, 700, 3, null, 0.06); break;
      case 'glass': if (!this.gate(k, 0.04)) return; this.noise(0.26 * v, 0.4, 'highpass', 4200, 6500); for (let i = 0; i < 3; i++) this.tone(0.05 * v, 0.2, 'sine', (2200 + Math.random() * 3800) * r, 1900, null, Math.random() * 0.16); break;
      case 'metal': if (!this.gate(k, 0.06)) return; for (const f of [212, 347, 563, 871]) this.tone(0.11 * v, 0.55, 'triangle', f * r, f * r * 0.97); this.noise(0.24 * v, 0.1, 'bandpass', 2100, 900); break;
      case 'thud': if (!this.gate(k, 0.09)) return; this.tone(0.8 * v, 0.42, 'sine', 72 * r, 24); this.noise(0.34 * v, 0.3, 'lowpass', 420, 60); break;
      case 'boom': this.tone(1, 1.1, 'sine', 95, 18); this.noise(1, 1.5, 'lowpass', 2600, 50); this.noise(0.5, 0.16, 'highpass', 900, 300); this.rum = Math.min(1, this.rum + 0.4); break;
      case 'creak': if (!this.gate(k, 0.42)) return; this.tone(0.1 * v, 0.6, 'sawtooth', 130 * r, 74 * r); this.noise(0.18 * v, 0.5, 'bandpass', 420 * r, 230, 9); break;
      case 'swing': this.noise(0.26 * v, 0.35, 'bandpass', 260, 1000, 1.2); break;
      case 'winch': this.tone(0.1, 0.6, 'sawtooth', 210, 330); break;
      case 'beep': this.tone(0.09, 0.1, 'square', 1250, 1250); break;
      case 'lever': this.noise(0.18, 0.05, 'bandpass', 1500, 700, 2); this.tone(0.14, 0.07, 'triangle', 190, 110); break;
      case 'click': this.tone(0.16, 0.06, 'triangle', 660, 420); break;
      case 'stamp': this.tone(0.9, 0.24, 'sine', 120, 38); this.noise(0.5, 0.12, 'lowpass', 1900, 200); break;
      case 'cash': this.tone(0.12, 0.1, 'triangle', 980, 990); this.tone(0.12, 0.2, 'triangle', 1470, 1480, null, 0.08); break;
      case 'fail': this.tone(0.3, 0.7, 'sawtooth', 200, 62); break;
    }
  }
  rumble(v) { this.rum = Math.min(1, this.rum + v); }
  tick(dt, run, thr, turbo) {
    if (!this.ctx) return; const t = this.ctx.currentTime, f = run ? 34 + thr * 34 + (turbo ? 26 : 0) : 30; for (const o of this.eo) o.frequency.setTargetAtTime(f * o.r, t, 0.12); this.ef.frequency.setTargetAtTime(190 + thr * 420 + (turbo ? 500 : 0), t, 0.1); this.eg.gain.setTargetAtTime(run ? 0.1 + thr * 0.1 : 0, t, 0.1); this.rum *= Math.exp(-dt * 0.9); this.rg.gain.setTargetAtTime(run ? this.rum * 1.5 : 0, t, 0.08);
    if (!this.on || !this.music) { this.nb = t + 0.05; return; }
    while (this.nb < t + 0.15) { // secuenciador industrial
      const b = this.beat % 32, w = Math.max(0, this.nb - t), g = this.mg; if (b % 8 === 0 || b === 14 || b === 27) this.tone(1, 0.26, 'sine', 130, 38, g, w); if (b % 8 === 4) { this.noise(0.7, 0.16, 'bandpass', 1900, 900, 0.8, g, w); this.tone(0.3, 0.3, 'triangle', 330, 318, g, w); } if (b % 2 === 0) this.noise(b % 4 === 2 ? 0.3 : 0.14, 0.05, 'highpass', 7000, 7000, 0.7, g, w); const n = [41.2, 0, 41.2, 0, 0, 49, 0, 41.2, 0, 55, 0, 41.2, 36.7, 0, 36.7, 0][b % 16]; if (n) this.tone(0.55, 0.2, 'sawtooth', n * (b > 15 && b < 24 ? 1.335 : 1), n, g, w); this.beat++; this.nb += 0.142;
    }
  }
}

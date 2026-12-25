// Palancas de la cabina: qué dedo mueve cuál y qué orden recibe la máquina. Sin render, para poder probarlo.
import { clamp } from './util.js';

// nx, ny: lugar de la empuñadura en pantalla (-1 a 1). u, d, l, r: qué hace en cada dirección
const track = (nl, nr, ny) => [{ id: 'L', pair: 1, nx: nl, ny, grip: 'track' }, { id: 'R', pair: 1, nx: nr, ny, grip: 'track' }];
const TRK = { name: 'ORUGAS', u: 'Avanza', d: 'Reversa', l: 'Gira', r: 'Gira' };
export const RIG = {
  dozer: { trk: TRK, levers: [...track(-0.82, -0.6, -0.36), { id: 'turbo', nx: 0.48, ny: -0.42, grip: 'turbo', latch: 1, name: 'TURBO', u: 'Prende', d: 'Apaga' }, { id: 'blade', nx: 0.8, ny: -0.36, grip: 'tee', name: 'HOJA', u: 'Baja', d: 'Sube' }] },
  excavator: { trk: TRK, levers: [{ id: 'left', nx: -0.8, ny: -0.34, xy: 1, grip: 'stick', name: 'GIRO Y BRAZO', u: 'Estira', d: 'Recoge', l: 'Gira', r: 'Gira' }, ...track(-0.36, -0.15, -0.4), { id: 'right', nx: 0.8, ny: -0.34, xy: 1, grip: 'stick', name: 'PLUMA Y CUCHARÓN', u: 'Baja', d: 'Sube', l: 'Cierra', r: 'Abre' }] },
  crane: { trk: TRK, levers: [{ id: 'left', nx: -0.8, ny: -0.34, xy: 1, grip: 'stick', name: 'GIRO Y CABLE', u: 'Suelta', d: 'Recoge', l: 'Gira', r: 'Gira' }, ...track(-0.36, -0.15, -0.4), { id: 'ball', nx: 0.8, ny: -0.34, grip: 'tee', name: 'BOLA', d: 'Jala y suelta', u: '' }] },
};
const REACH = 62; // píxeles de recorrido completo
export class Levers {
  constructor(type) { this.type = type; this.rig = RIG[type]; this.L = this.rig.levers.map((d) => ({ d, x: 0, y: 0, tx: 0, ty: 0, px: -999, py: -999, on: false })); this.by = Object.fromEntries(this.L.map((l) => [l.d.id, l])); this.grab = new Map(); this.used = {}; }
  key(l) { return l.d.pair ? 'trk' : l.d.id; }
  hit(x, y, reach = 74) { let best = null, bd = reach; for (const l of this.L) { const d = Math.hypot(l.px - x, (l.py - y) * 0.8); if (d < bd) { bd = d; best = l; } } return best; }
  down(id, x, y) {
    const l = this.hit(x, y); if (!l) return null; const g = { x, y, x0: x, y0: y, ls: [l], both: false };
    if (l.d.pair) { // un dedo mueve las dos orugas; con dos dedos, cada uno la suya
      const o = [...this.grab.values()].find((q) => q.ls[0].d.pair), { L, R } = this.by;
      if (o) { if (!o.both) return null; const mine = Math.abs(o.x - L.px) + Math.abs(o.y - L.py) - Math.abs(o.x - R.px) - Math.abs(o.y - R.py), first = mine === 0 ? o.x < x : mine < 0; o.both = false; o.ls = [first ? L : R]; g.ls = [first ? R : L]; } else { g.both = true; g.ls = [L, R]; }
    } else if ([...this.grab.values()].some((q) => q.ls.includes(l))) return null;
    if (l.d.latch) g.was = l.ty; g.ls.forEach((q) => (q.on = true)); this.grab.set(id, g); return l;
  }
  move(id, x, y) {
    const g = this.grab.get(id); if (!g) return false; g.x = x; g.y = y; const dx = clamp((x - g.x0) / REACH, -1, 1), dy = clamp((g.y0 - y) / REACH, -1, 1), l = g.ls[0];
    if (Math.abs(dx) + Math.abs(dy) > 0.35) this.used[this.key(l)] = 1;
    if (g.both) { this.by.L.ty = clamp(dy + dx * 0.85, -1, 1); this.by.R.ty = clamp(dy - dx * 0.85, -1, 1); } else if (l.d.latch) { if (Math.abs(dy) > 0.3) { l.ty = dy > 0 ? 1 : 0; g.moved = 1; } } else { l.ty = dy; l.tx = l.d.xy ? dx : 0; }
    return true;
  }
  up(id) {
    const g = this.grab.get(id); if (!g) return false; this.grab.delete(id);
    for (const l of g.ls) { l.on = false; if (l.d.latch) { if (!g.moved) { l.ty = g.was ? 0 : 1; this.used[l.d.id] = 1; } } else l.tx = l.ty = 0; } return true;
  }
  free() { for (const id of [...this.grab.keys()]) { this.grab.get(id).moved = 1; this.up(id); } for (const l of this.L) { l.tx = l.ty = 0; l.on = false; } }
  // teclado: solo mueve lo que ningún dedo sostiene
  keys(K) {
    const ax = (a, b) => (K[a] ? 1 : 0) - (K[b] ? 1 : 0), B = this.by, set = (l, x, y) => { if (l && !l.on) { l.tx = x; l.ty = y; } };
    const y = ax('KeyW', 'KeyS'), x = ax('KeyD', 'KeyA'), s = ax('KeyL', 'KeyJ'), v = ax('KeyK', 'KeyI'), any = y || x || s || v || K.Space || K.KeyU || K.KeyO || K.KeyY || K.KeyH; if (!any && !this.kb) return; this.kb = !!any;
    set(B.L, 0, clamp(y + x * 0.85, -1, 1)); set(B.R, 0, clamp(y - x * 0.85, -1, 1)); if (this.type === 'dozer') { set(B.blade, 0, v); if (!B.turbo.on) B.turbo.ty = K.Space ? 1 : 0; }
    if (this.type === 'excavator') { set(B.left, s, ax('KeyY', 'KeyH')); set(B.right, ax('KeyO', 'KeyU'), this.direct ? -v : v); } if (this.type === 'crane') { set(B.left, s, v); set(B.ball, 0, K.Space ? -1 : 0); }
  }
  step(dt) { const k = 1 - Math.exp(-dt * 24); for (const l of this.L) { l.x += (l.tx - l.x) * k; l.y += (l.ty - l.y) * k; } }
  // órdenes para la máquina (curva suave cerca del centro)
  out() {
    const c = (v) => (Math.abs(v) < 0.08 ? 0 : Math.sign(v) * ((Math.abs(v) - 0.08) / 0.92) ** 1.25), B = this.by, o = { l: c(B.L.y), r: c(B.R.y) };
    if (this.type === 'dozer') { o.blade = c(-B.blade.y); o.turbo = B.turbo.y > 0.5; }
    else if (this.type === 'excavator') { o.swing = c(B.left.x); o.stick = c(B.left.y); o.boom = c(this.direct ? B.right.y : -B.right.y); o.curl = c(-B.right.x); }
    else { o.swing = c(B.left.x); o.hoist = c(B.left.y); o.drag = Math.max(0, c(-B.ball.y)); }
    return o;
  }
}

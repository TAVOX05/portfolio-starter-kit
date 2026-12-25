// Conductor automático: rodea edificios por la calle, embiste sus objetivos o caza al jugador.
import { Machine } from './machines.js';
import { angDiff, clamp } from './util.js';

const N = 46, CELL = 4, O = -92;
const cell = (v) => clamp(Math.floor((v - O) / CELL), 0, N - 1), mid = (i) => O + (i + 0.5) * CELL;
export class Rival {
  constructor(sim, o) {
    this.sim = sim; this.o = o; this.skill = o.skill || 1; this.hunt = !!o.hunt; this.targets = o.targets || []; this.pct = o.pct || 0.8;
    this.path = null; this.plan = Math.random() * 0.4; this.back = 0; this.stuck = 0; this.rest = 0; this.dead = 0; this.born = 0; this.grid = new Uint8Array(N * N); this.from = new Int16Array(N * N);
    this.spawn();
  }
  spawn() { const { x, z, yaw } = this.o; this.m = new Machine(this.sim, 'dozer', x, z, yaw || 0, {}, { rival: this }); this.m.power = 0.75 * this.skill; this.m.pace = clamp(0.72 + 0.2 * this.skill, 0.6, 1.15); this.m.maxHp = this.m.hp = 70 + 40 * this.skill; this.dead = 0; this.rest = this.hunt ? 3 : 8; this.push = 0; }
  progress() { return this.targets.length ? this.targets.reduce((a, b) => a + Math.min(1, this.sim.settle(b) / this.pct), 0) / this.targets.length : 0; }
  route(p, gx, gz, goal) { // búsqueda en anchura sobre la cuadrícula de calles
    const g = this.grid, F = this.from; g.fill(0); F.fill(-1);
    for (const b of this.sim.buildings) { if (b === goal || this.sim.settle(b) > 0.6) continue; const r = Math.max(b.w, b.d) / 2 + 1.9; for (let j = cell(b.z - r); j <= cell(b.z + r); j++) for (let i = cell(b.x - r); i <= cell(b.x + r); i++) if (Math.abs(mid(i) - b.x) < r && Math.abs(mid(j) - b.z) < r) g[j * N + i] = 1; }
    const s = cell(p.z) * N + cell(p.x), t = cell(gz) * N + cell(gx), Q = [s]; F[s] = s; let best = s, bd = 1e9;
    for (let h = 0; h < Q.length; h++) {
      const c = Q[h], i = c % N, j = (c / N) | 0, d = Math.hypot(mid(i) - gx, mid(j) - gz); if (d < bd) { bd = d; best = c; } if (c === t) break;
      for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]) {
        const x = i + a, y = j + b; if (x < 1 || y < 1 || x >= N - 1 || y >= N - 1) continue; const n = y * N + x; if (F[n] >= 0 || (g[n] && !g[c])) continue; if (a && b && (g[j * N + x] || g[y * N + i])) continue; F[n] = c; Q.push(n);
      }
    }
    const out = []; for (let c = best; c !== s; c = F[c]) out.push(c); return out.reverse();
  }
  step(dt) {
    const m = this.m, s = this.sim, I = m.input, P = s.machine; this.born += dt;
    if (m.dead) { this.dead += dt; I.x = I.z = 0; I.a = I.b = false; if (this.dead > 9) { s.removeMachine(m); this.spawn(); } return; }
    const p = m.pos(); this.plan -= dt; this.rest -= dt; I.a = I.b = false; I.x = I.z = 0;
    let gx, gz, goal = null, near = false;
    if (this.hunt) { if (!P || P.dead) return; const q = P.pos(); gx = q.x + P.v.x * 0.35; gz = q.z + P.v.z * 0.35; near = Math.hypot(q.x - p.x, q.z - p.z) < 15; }
    else {
      let bd = 1e9; for (const b of this.targets) if (s.settle(b) < this.pct) { const d = Math.hypot(b.x - p.x, b.z - p.z); if (d < bd) { bd = d; goal = b; } }
      if (!goal) return; gx = goal.x; gz = goal.z; near = bd < goal.rad + 7;
      if (near) { let e0 = null, q0 = 1e9; for (const e of goal.els) if (e.state === 0 && e.level === 0 && e.k > 0) { const w = s.worldPos(e), a = Math.atan2(w.x - p.x, w.z - p.z), q = Math.hypot(w.x - p.x, w.z - p.z) + Math.abs(angDiff(a, m.turret)) * 4; if (q < q0) { q0 = q; e0 = w; } } if (e0) { gx = e0.x; gz = e0.z; } }
    }
    if (this.rest > 0) return;
    if (!near && (this.plan <= 0 || !this.path)) { this.plan = 0.5; this.path = this.route(p, gx, gz, goal); }
    if (!near && this.path) { while (this.path.length > 1 && Math.hypot(mid(this.path[0] % N) - p.x, mid((this.path[0] / N) | 0) - p.z) < 5) this.path.shift(); const c = this.path[Math.min(1, this.path.length - 1)]; if (c !== undefined) { gx = mid(c % N); gz = mid((c / N) | 0); } }
    if (near && !this.hunt && this.back <= 0) { this.push += dt; if (this.push > 1.7) { this.push = 0; this.back = 0.9; this.pause = true; } }
    const dx = gx - p.x, dz = gz - p.z, l = Math.hypot(dx, dz) || 1, aim = Math.abs(angDiff(Math.atan2(dx, dz), m.turret));
    if (Math.abs(m.speed) < 0.5) this.stuck += dt; else this.stuck = Math.max(0, this.stuck - dt * 2);
    if (this.stuck > 0.9 / this.skill) { this.stuck = 0; this.back = 1.0; this.path = null; }
    const k = this.back > 0 ? -1 : 1; if (this.back > 0) { this.back -= dt; if (this.back <= 0 && this.tired) { this.rest = this.tired; this.tired = 0; } if (this.back <= 0 && this.pause) { this.pause = false; this.rest = 5 / this.skill; } }
    I.x = (dx / l) * k * m.pace; I.z = (dz / l) * k * m.pace; I.yaw = Math.atan2(dx, dz);
    I.a = near && k > 0 && aim < 0.5 && (this.hunt || (this.born * 0.45) % 1 < 0.35 * this.skill + 0.15); I.b = near && k > 0 && l < 5.5 && aim < 0.7;
  }
  hitPlayer() { this.back = 1.2; this.stuck = 0; this.pause = false; if (this.hunt) this.rest = 0; this.tired = 2.4 / this.skill; } // toma vuelo antes de volver a cargar
}

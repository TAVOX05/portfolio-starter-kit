// Bot sencillo: mide cuánto tarda cada máquina en cumplir cada contrato.
import { RAPIER, Sim, Machine, Charges, buildCity, MISSIONS, DT } from '../dist/test.mjs';
await RAPIER.init(); const type = process.argv[2], only = (process.argv[3] || '').split(',').filter(Boolean);
for (const m of MISSIONS) {
  if (only.length && !only.includes(m.id)) continue;
  const s = new Sim(RAPIER, { maxShards: 240 }), c = buildCity(s, m), M = new Machine(s, type, c.spawn.x, c.spawn.z, 0, {}), C = new Charges(s);
  let cash = 0, combo = 0, ct = 0, c4 = m.c4, done = null, pk = 0, stuck = 0, back = 0, dead = false; s.on('cash', (b, v) => (cash += v * Math.min(5, 1 + Math.floor(combo / 12) * 0.5))); s.on('break', () => { combo++; ct = 1.5; }); s.on('dead', () => (dead = true));
  const N = m.time * 60; let i = 0;
  for (; i < N; i++) {
    const p = M.pos(), I = M.input; ct -= DT; if (ct <= 0) combo = 0;
    const L = m.goal === 'target' ? c.targets.filter((b) => s.settle(b) < m.pct) : s.buildings.filter((b) => s.settle(b) < 0.8 && b.meta.kind);
    if (m.goal === 'target' ? !L.length : cash >= m.cash) { done = i / 60; break; } if (dead) break;
    const b = L.sort((x, y) => Math.hypot(x.x - p.x, x.z - p.z) - Math.hypot(y.x - p.x, y.z - p.z))[0]; if (!b) break;
    const dx = b.x - p.x, dz = b.z - p.z, d = Math.hypot(dx, dz) || 1, R = Math.min(b.w, b.d) / 2, k = i % 240;
    I.yaw = Math.atan2(dx, dz) + Math.sin(i / 70) * 0.35; I.pitch = 0.6; let go = 1, tx = dx / d, tz = dz / d;
    if (type === 'dozer') {
      // va por el apoyo en pie más cercano, como haría una persona
      let e0 = null, bd = 1e9; for (const e of b.els) if (e.state === 0 && e.level === 0 && e.k > 0) { const w = s.worldPos(e), q = Math.hypot(w.x - p.x, w.z - p.z) + Math.abs(Math.atan2(Math.sin(Math.atan2(w.x - p.x, w.z - p.z) - M.turret), Math.cos(Math.atan2(w.x - p.x, w.z - p.z) - M.turret))) * 4; if (q < bd) { bd = q; e0 = w; } }
      if (e0) { tx = e0.x - p.x; tz = e0.z - p.z; const l = Math.hypot(tx, tz) || 1; tx /= l; tz /= l; } if (Math.abs(M.speed) < 0.6) stuck++; else stuck = 0; if (stuck > 40) { back = 70; stuck = 0; } if (back > 0) { back--; go = -1; } I.a = back <= 0 && k < 150; I.b = k % 80 < 4; }
    else if (type === 'excavator') { go = d > R + 5 ? 1 : 0; I.a = k < 100; I.b = k > 130 && k < 230; } else { go = d > R + 8 ? 1 : 0; I.a = i % 190 < 55; I.b = i % 900 === 899; }
    I.x = tx * go; I.z = tz * go; if (c4 > 0 && i % 700 === 600 && d < R + 14) { c4--; C.throw(M, Math.atan2(dx, dz), 0.6); s.after(1.6, () => C.detonate()); }
    C.step(DT); const a = performance.now(); s.step(); pk = Math.max(pk, performance.now() - a);
  }
  const bad = c.protect.map((b) => (s.settle(b) * 100) | 0);
  console.log(type.padEnd(10), m.id.padEnd(4), done ? `cumple en ${done.toFixed(0)}s de ${m.time}` : `NO (${dead ? 'destruida' : 'tiempo'} ${(i / 60) | 0}s)`, `$${cash | 0} hp ${(M.hp / M.maxHp * 100) | 0}% prot ${bad} pico ${pk.toFixed(1)}ms ${m.goal === 'target' ? c.targets.map((b) => (s.settle(b) * 100) | 0) : ''}`); s.world.free();
}

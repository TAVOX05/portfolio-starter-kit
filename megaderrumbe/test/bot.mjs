// Jugador automático con las reglas reales: mide tiempo, blindaje, racha y daños de cada contrato.
// uso: node test/bot.mjs <dozer|excavator|crane> [m1,n4…] [experto] [c4] [palancas]
import { RAPIER, Sim, Machine, Charges, buildCity, MISSIONS, CHAPTERS, ENDLESS, Contract, variant, CH, DT } from '../dist/test.mjs';
await RAPIER.init(); const type = process.argv[2], only = (process.argv[3] || '').split(',').filter(Boolean), expert = process.argv.includes('experto'), hand = process.argv.includes('palancas');
const ang = (a) => Math.atan2(Math.sin(a), Math.cos(a));
for (const m0 of [...MISSIONS, ENDLESS]) {
  if (only.length ? !only.includes(m0.id) : m0.id === 'endless') continue; if (m0.only && m0.only !== type) continue;
  const m = variant(m0, expert), lv = CHAPTERS[m0.chap || 0].up, up = { motor: lv, impact: lv, armor: lv, c4: lv };
  const s = new Sim(RAPIER, { maxShards: 240 }), c = buildCity(s, m), M = new Machine(s, type, c.spawn.x, c.spawn.z, 0, up, { hurt: m.hurt }), C = new Charges(s), g = new Contract(s, c, m, { type, up });
  let pk = 0, stuck = 0, back = 0, i = 0, sum = 0, boomAt = 0;
  for (; g.live && i < 60 * 400; i++) {
    const p = M.pos(), I = M.input; I.x = I.z = 0; I.a = I.b = false;
    let b = (m.goal === 'cash' ? s.buildings.filter((q) => s.settle(q) < 0.8 && q.meta.kind) : g.goals()).sort((x, y) => Math.hypot(x.x - p.x, x.z - p.z) - Math.hypot(y.x - p.x, y.z - p.z))[0];
    const zone = b && c.zones.find((q) => q.b === b), tool = zone && s.buildings.filter((q) => q.meta.tool && s.settle(q) < 0.5).sort((x, y) => Math.hypot(x.x - b.x, x.z - b.z) - Math.hypot(y.x - b.x, y.z - b.z))[0], tgt = b;
    if (tool && Math.hypot(tool.x - b.x, tool.z - b.z) < 40) b = tool; const domino = b === tool && b;
    if (b && !M.dead) {
      const dx = b.x - p.x, dz = b.z - p.z, d = Math.hypot(dx, dz) || 1, R = Math.min(b.w, b.d) / 2, k = i % 240; let go = 1, tx = dx / d, tz = dz / d; I.yaw = Math.atan2(dx, dz) + (domino ? 0 : Math.sin(i / 70) * 0.35); I.pitch = 0.6;
      if (zone && !domino) { // desde fuera: lanza y detona
        go = d > zone.r + 6 ? 1 : d < zone.r + 2.5 ? -1 : 0; if (!go && g.c4 > 0 && i % 80 === 0) { const T = (d - R) / 17, vy = 4.9 * T + (1.2 - 2.2 - p.y) / T; const L = (C.list.length % 3 - 1) * 0.16; C.throw(M, Math.atan2(dx, dz) + L, 0.55 - (vy - 5) / 24); g.c4--; g.used++; if (C.list.length === 3 || g.c4 === 0) s.after(2, () => C.detonate()); }
      } else {
        if (domino) { // corta del lado hacia el que debe caer
          const ux = (tgt.x - b.x) / Math.hypot(tgt.x - b.x, tgt.z - b.z), uz = (tgt.z - b.z) / Math.hypot(tgt.x - b.x, tgt.z - b.z), st = type === 'dozer' ? 5.6 : type === 'excavator' ? 6.6 : 6.6, wx = b.x + ux * st, wz = b.z + uz * st, wd = Math.hypot(wx - p.x, wz - p.z); g.ph ||= 0;
          if (g.ph === 0) { const side = Math.abs(p.z - b.z) > 6 || Math.abs(ux) < 0.5; const qx = side ? wx : p.x, qz = side ? b.z + Math.sign(p.z - b.z || 1) * 7.5 : b.z + Math.sign(p.z - b.z || 1) * 9; const l = Math.hypot(qx - p.x, qz - p.z) || 1; tx = (qx - p.x) / l; tz = (qz - p.z) / l; if (side && l < 1.6) g.ph = 1; }
          else { tx = dx / d; tz = dz / d; if (type === 'crane') { go = 0; I.a = i % 190 < 55; } else if (type === 'excavator') { go = d > 7 ? 1 : 0; I.a = k < 100; I.pitch = 0.9; } else { if (Math.abs(M.speed) < 0.6) stuck++; else stuck = 0; if (stuck > 30) { back = 35; stuck = 0; } if (back > 0) { back--; go = -1; } I.b = k % 60 < 4; } }
        } else {
          let e0 = null, bd = 1e9; for (const e of b.els) if (e.state === 0 && e.level === 0 && e.k > 0) { const w = s.worldPos(e), q = Math.hypot(w.x - p.x, w.z - p.z) + Math.abs(ang(Math.atan2(w.x - p.x, w.z - p.z) - M.turret)) * 4; if (q < bd) { bd = q; e0 = w; } }
          const lf = b.left; if (g.lb !== b || lf < g.lf - 400) { g.lb = b; g.lf = lf; g.nt = i; } const lost = i - (g.nt || 0) > 420; if (lost && i - g.nt > 640) g.nt = i;
          if (e0) { tx = e0.x - p.x; tz = e0.z - p.z; } const l = Math.hypot(tx, tz) || 1; tx /= l; tz /= l; I.yaw = Math.atan2(tx, tz);
          if (type === 'dozer') { if (Math.abs(M.speed) < 0.6) stuck++; else stuck = 0; if (stuck > 40) { back = 70; stuck = 0; } if (back > 0) { back--; go = -1; } I.a = back <= 0 && k < 150; I.b = k % 80 < 4; }
          else if (type === 'excavator') { go = l > 6 ? 1 : 0; I.a = k < 100; I.b = k > 130 && k < 230; } else { go = l > 9.5 ? 1 : l < 6 ? -1 : 0; I.a = i % 190 < 55; I.b = i % 900 === 899; }
          if (lost && type !== 'dozer') { const o = tx; tx = -tz * 0.9 + tx * -0.35; tz = o * 0.9 + tz * -0.35; go = 1; }
        }
        if (g.c4 > 0 && !domino && !m.notank && i > boomAt + 420 && d < R + 14 && process.argv.includes('c4')) { boomAt = i; g.c4--; g.used++; C.throw(M, Math.atan2(dx, dz), 0.6); s.after(1.6, () => C.detonate()); }
      }
      I.x = tx * go; I.z = tz * go;
    }
    if (hand && !M.dead) { // los mismos movimientos, pero con palancas: orugas independientes y brazo a mano
      const q = M.body.rotation(), yaw = Math.atan2(2 * (q.x * q.z + q.w * q.y), 1 - 2 * (q.x * q.x + q.y * q.y)), mag = Math.min(1, Math.hypot(I.x, I.z)), cl = (v) => Math.max(-1, Math.min(1, v)); let e = ang(Math.atan2(I.x, I.z) - yaw), f = 1; if (Math.abs(e) > 2.1) { f = -1; e = ang(e - Math.PI); } if (mag < 0.1) e = 0;
      const t = cl(e * 1.6), v = mag * f * (1 - Math.abs(t) * 0.6), l = cl(v - t), r = cl(v + t), sw = cl(-ang(I.yaw - M.turret) * 2.5), j = i % 62; I.man = { l: M.rev ? -r : l, r: M.rev ? -l : r };
      if (type === 'dozer') Object.assign(I.man, { turbo: I.a, blade: i % 80 < 20 ? 1 : 0 }); else if (type === 'excavator') { const w = i % 240 > 120; Object.assign(I.man, w ? { swing: cl(-ang(I.yaw + (i % 60 < 30 ? 0.75 : -0.75) - M.turret) * 4), stick: 1, curl: 0, boom: cl((0.12 - M.boom) * 4) } : { swing: sw, stick: 1, curl: 0, boom: j < 36 ? 1 : -1 }); } else Object.assign(I.man, { swing: sw, hoist: 0, drag: i % 170 < 50 ? 1 : 0 });
    }
    C.step(DT); const a = performance.now(); s.step(); const w = performance.now() - a; pk = Math.max(pk, w); sum += w; g.tick(DT); g.step(DT);
  }
  console.log(`${m.id.padEnd(4)} ${type.padEnd(9)} ${g.ok ? 'OK ' : 'NO '} ${g.time.toFixed(0).padStart(3)}s/${m.time || 0} hp ${(g.hp() * 100) | 0}% $${g.cash | 0} col $${g.col | 0} racha ${g.best} c4 ${g.used} K${g.kills} T${g.tanks} par ${g.pair.toFixed(0)} rival ${(g.rp * 100) | 0}% prot ${c.protect.map((b) => (s.settle(b) * 100).toFixed(0))} obj ${c.targets.slice(0, 8).map((b) => (s.settle(b) * 100) | 0)}${m.goal === 'endless' ? ' edificios ' + g.i : ''} · ${(sum / i).toFixed(1)}/${pk.toFixed(0)}ms ${g.checks().map((x) => (x ? '★' : '☆')).join('')} ${g.why}`); s.world.free();
}

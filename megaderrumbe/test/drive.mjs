import { RAPIER, Sim, Machine, Charges, buildCity, MISSIONS, FREE, RUSH } from '../dist/test.mjs';
await RAPIER.init();
for (const m of [...MISSIONS, FREE, RUSH]) {
  const s = new Sim(RAPIER); let t = performance.now(); const c = buildCity(s, m); const build = performance.now() - t;
  let w = 0; t = performance.now(); for (let i = 0; i < 240; i++) { const a = performance.now(); s.step(); if (i > 5) w = Math.max(w, performance.now() - a); }
  console.log(m.id.padEnd(5), `edif ${s.buildings.length} els ${c.els} props ${s.props.length} gen ${build | 0}ms paso ${((performance.now() - t) / 240).toFixed(2)}ms peor ${w.toFixed(1)} estables=${s.buildings.every((b) => b.left === b.mass)} chunks=${s.chunks.size} targets=${c.targets.length}`);
}
const ply = (type, up) => {
  const m = MISSIONS[0], s = new Sim(RAPIER), c = buildCity(s, m), M = new Machine(s, type, c.spawn.x, -11, 0, up), tb = c.targets[0];
  let cash = 0; s.on('cash', (b, v) => (cash += v)); let pk = 0, bad = false, hurt = 0; s.on('hurt', (n) => (hurt += n));
  for (let i = 0; i < 60 * 25; i++) {
    const p = M.pos(), dx = tb.x - p.x, dz = tb.z - p.z, d = Math.hypot(dx, dz), I = M.input;
    I.yaw = Math.atan2(dx, dz); I.pitch = 0.6;
    if (type === 'dozer') { const back = i % 300 > 210; I.x = (dx / d) * (back ? -1 : 1); I.z = (dz / d) * (back ? -1 : 1); I.a = !back; I.b = i % 60 < 5; }
    if (type === 'excavator') { const go = d > 10; I.x = go ? dx / d : 0; I.z = go ? dz / d : 0; I.a = i % 100 < 50; I.b = !I.a; }
    if (type === 'crane') { const go = d > 14; I.x = go ? dx / d : 0; I.z = go ? dz / d : 0; I.a = i % 170 < 60; }
    const a = performance.now(); s.step(); pk = Math.max(pk, performance.now() - a);
    if (!Number.isFinite(p.x + p.y + p.z)) bad = true;
    if (i % 250 === 249) console.log(type, `${(i / 60).toFixed(0)}s pos ${p.x.toFixed(1)},${p.y.toFixed(1)},${p.z.toFixed(1)} v ${M.speed.toFixed(1)} objetivo ${(s.settle(tb) * 100) | 0}% $${cash | 0} hp ${M.hp | 0}` + (M.ball ? ` bola ${Math.hypot(M.ball.v.x, M.ball.v.y, M.ball.v.z).toFixed(1)}m/s y=${M.ball.body.translation().y.toFixed(1)}` : ''));
  }
  console.log(type, 'pico', pk.toFixed(1), 'ms NaN', bad, 'daño', hurt | 0);
};
ply('dozer'); ply('excavator'); ply('crane');

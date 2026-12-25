import { RAPIER, Sim, framed, ring, PIECES } from '../dist/test.mjs';
await RAPIER.init();
const run = (name, def, act, T = 12) => {
  const s = new Sim(RAPIER); const b = s.addBuilding(def, 0, 0);
  let t0 = performance.now(), worst = 0; const log = [];
  for (let i = 0; i < T * 60; i++) {
    act(s, b, i); const a = performance.now(); s.step(); worst = Math.max(worst, performance.now() - a);
    if (i % 90 === 89) { let top = 0; for (const c of s.chunks) for (const e of c.els) top = Math.max(top, s.worldPos(e).y); log.push(`${(i / 60).toFixed(1)}s d=${(s.settle(b) * 100) | 0}% ch=${s.chunks.size} sh=${s.shards.length} top=${top | 0}`); }
  }
  console.log(`\n## ${name} els=${def.els.length} m=${(b.mass / 1000) | 0}t avg=${((performance.now() - t0) / (T * 60)).toFixed(2)}ms worst=${worst.toFixed(1)}ms`); console.log(log.join('\n'));
};
console.log('area', PIECES.length, PIECES.slice(0, 3).reduce((a, p) => a + p.area, 0));
const kill = (f) => (s, b, i) => { if (i === 30) for (const e of b.els) if (e.level === 0 && f(e)) s._queueBreak(e, 3, 0, 0); };
const T8 = () => framed({ nx: 3, nz: 3, floors: 8 });
run('intacto', T8(), () => {}, 4);
run('1 columna esquina', T8(), kill((e) => e.kind === 'col' && e.x < -5 && e.z < -5), 4);
run('fila de fachada', T8(), kill((e) => e.x < -5), 14);
run('2 filas', T8(), kill((e) => e.x < -1), 14);
run('todo PB', T8(), kill(() => true), 14);
run('explosion', T8(), (s, b, i) => { if (i === 30) s.explode(-6, 1.5, 0, 8, 1); }, 14);
run('chimenea', ring({}), kill((e) => e.x < 0.5), 12);
run('casa', framed({ nx: 2, nz: 2, floors: 2, bearing: true, wall: 'brick', roof: 'gable' }), (s, b, i) => { if (i === 30) s.explode(-4, 1.5, 0, 7, 1); }, 8);
run('torre 12', framed({ nx: 4, nz: 4, floors: 12, wall: 'glass', style: 'curtain', core: true }), kill((e) => e.x < -3), 16);

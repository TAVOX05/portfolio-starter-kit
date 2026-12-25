import { RAPIER, Sim, framed, ring } from '../dist/test.mjs';
await RAPIER.init();
const T8 = () => framed({ nx: 3, nz: 3, floors: 8 });
const scen = {
  fila: [T8, (s, b, i) => { if (i === 30) for (const e of b.els) if (e.level === 0 && e.x < -5) s._queueBreak(e, 3, 0, 0); }],
  c4x1: [T8, (s, b, i) => { if (i === 30) s.explode(-6.5, 1.5, 0, 7.5, 1); }],
  c4esq: [T8, (s, b, i) => { if (i === 30) s.explode(-6.5, 1.5, -6.5, 7.5, 1); }],
  c4x2: [T8, (s, b, i) => { if (i === 30 || i === 40) s.explode(-6.5, 1.5, i === 30 ? 3 : -3, 7.5, 1); }],
  c4alto: [T8, (s, b, i) => { if (i === 30) s.explode(-6.5, 14, 0, 7.5, 1); }],
  todo: [T8, (s, b, i) => { if (i === 30) for (const e of b.els) if (e.level === 0) s._queueBreak(e, 0, 0, 0); }],
};
for (const [n, [f, a]] of Object.entries(scen)) {
  const s = new Sim(RAPIER, { maxShards: 400 }), b = s.addBuilding(f(), 0, 0);
  for (let i = 0; i < 700; i++) { a(s, b, i); s.step(); }
  let els = 0, big = 0, top = 0; for (const c of s.chunks) { els += c.els.size; big = Math.max(big, c.els.size); for (const e of c.els) top = Math.max(top, s.worldPos(e).y); }
  console.log(n.padEnd(8), `destruido ${(s.settle(b) * 100) | 0}%  chunks ${s.chunks.size} (els ${els}, mayor ${big}) shards ${s.shards.length} rotos ${s.stats.broken}/${b.els.length} alto ${top.toFixed(1)}`);
}

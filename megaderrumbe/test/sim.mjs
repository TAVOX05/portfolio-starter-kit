// Pruebas de la física, sin gráficos: estabilidad, umbrales de colapso y máquinas.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { RAPIER, Sim, Machine, buildCity, framed, ring, MISSIONS, FREE, RUSH, PIECES, PATTERNS } from '../dist/test.mjs';
await RAPIER.init();
const tower = () => framed({ nx: 3, nz: 3, floors: 8 });
const run = (def, secs, act) => {
  const s = new Sim(RAPIER), b = s.addBuilding(def, 0, 0); let bad = 0;
  for (let i = 0; i < secs * 60; i++) { act?.(s, b, i); s.step(); for (const c of [...s.chunks, ...s.shards]) { const p = c.body.translation(), v = c.body.linvel(); if (!Number.isFinite(p.x + p.y + p.z) || Math.hypot(v.x, v.y, v.z) > 120) bad++; } }
  assert.equal(bad, 0, 'escombros con posición o velocidad absurda'); return { s, b, d: s.settle(b) };
};
const cut = (f) => (s, b, i) => { if (i === 30) for (const e of b.els) if (e.level === 0 && f(e)) s._queueBreak(e, 3, 0, 0); };

test('los patrones de fractura cubren el panel completo', () => { for (const [k, sets] of Object.entries(PATTERNS)) for (const ids of sets) { const a = ids.reduce((t, i) => t + PIECES[i].area, 0); assert.ok(Math.abs(a - 1) < 0.02, `${k}: ${a}`); } });
for (const m of [...MISSIONS, FREE, RUSH]) test(`ciudad intacta estable: ${m.id}`, () => {
  const s = new Sim(RAPIER), c = buildCity(s, m); for (let i = 0; i < 180; i++) s.step();
  assert.ok(s.buildings.every((b) => b.left === b.mass)); assert.equal(s.chunks.size, 0); if (!['free', 'rush'].includes(m.id) && !m.cash) assert.ok(c.targets.length > 0);
});
test('sin daño, la torre no se mueve', () => assert.equal(run(tower(), 3).d, 0));
test('perder una esquina no la tira', () => assert.ok(run(tower(), 5, cut((e) => e.kind === 'col' && e.x < -5 && e.z < -5)).d < 0.2));
test('perder media planta baja la derrumba', () => assert.ok(run(tower(), 12, cut((e) => e.x < -1)).d > 0.8));
test('cortar media base tira la chimenea', () => assert.ok(run(ring({}), 10, cut((e) => e.x < 0.5)).d > 0.6));
test('una carga daña sin derrumbar', () => { const { d } = run(tower(), 6, (s, b, i) => { if (i === 30) s.explode(-6, 1.5, 0, 7.5, 1); }); assert.ok(d > 0 && d < 0.3, String(d)); });
for (const type of ['dozer', 'excavator', 'crane']) test(`la máquina destruye: ${type}`, () => {
  const s = new Sim(RAPIER), c = buildCity(s, MISSIONS[0]), M = new Machine(s, type, c.spawn.x, -11, 0, undefined), tb = c.targets[0];
  for (let i = 0; i < 60 * 20; i++) { const p = M.pos(), dx = tb.x - p.x, dz = tb.z - p.z, d = Math.hypot(dx, dz), I = M.input, back = type === 'dozer' && i % 300 > 210, go = type === 'dozer' || d > (type === 'crane' ? 14 : 10); assert.ok(Number.isFinite(d)); I.yaw = Math.atan2(dx, dz); I.pitch = 0.6; I.x = go ? (dx / d) * (back ? -1 : 1) : 0; I.z = go ? (dz / d) * (back ? -1 : 1) : 0; I.a = type === 'dozer' ? !back : type === 'crane' ? i % 170 < 60 : i % 100 < 50; I.b = type === 'dozer' ? i % 60 < 5 : type === 'excavator' && !I.a; s.step(); }
  assert.ok(s.settle(tb) > 0.05, `solo destruyó ${(s.settle(tb) * 100).toFixed(1)} %`);
});

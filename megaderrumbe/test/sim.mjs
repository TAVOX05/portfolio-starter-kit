// Pruebas de la física, sin gráficos: estabilidad, umbrales de colapso y máquinas.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { RAPIER, Sim, Machine, buildCity, framed, ring, MISSIONS, CHAPTERS, ENDLESS, FREE, RUSH, PIECES, PATTERNS, Contract, variant, chText, goalText, conditions, Levers, RIG } from '../dist/test.mjs';
await RAPIER.init();
const tower = () => framed({ nx: 3, nz: 3, floors: 8 });
const run = (def, secs, act) => {
  const s = new Sim(RAPIER), b = s.addBuilding(def, 0, 0); let bad = 0;
  for (let i = 0; i < secs * 60; i++) { act?.(s, b, i); s.step(); for (const c of [...s.chunks, ...s.shards]) { const p = c.body.translation(), v = c.body.linvel(); if (!Number.isFinite(p.x + p.y + p.z) || Math.hypot(v.x, v.y, v.z) > 120) bad++; } }
  assert.equal(bad, 0, 'escombros con posición o velocidad absurda'); return { s, b, d: s.settle(b) };
};
const cut = (f) => (s, b, i) => { if (i === 30) for (const e of b.els) if (e.level === 0 && f(e)) s._queueBreak(e, 3, 0, 0); };

test('los patrones de fractura cubren el panel completo', () => { for (const [k, sets] of Object.entries(PATTERNS)) for (const ids of sets) { const a = ids.reduce((t, i) => t + PIECES[i].area, 0); assert.ok(Math.abs(a - 1) < 0.02, `${k}: ${a}`); } });
for (const m of [...MISSIONS, ENDLESS, FREE, RUSH]) test(`ciudad intacta estable: ${m.id}`, () => {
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

// ── contratos ──
const setup = (id, over = {}, type = 'dozer') => { const m = { ...MISSIONS.find((q) => q.id === id), ...over }, s = new Sim(RAPIER, { maxShards: 60 }), c = buildCity(s, m), M = new Machine(s, m.only || type, c.spawn.x, c.spawn.z, 0, {}, { hurt: m.hurt }), g = new Contract(s, c, m, { type }); return { m, s, c, M, g, go: (sec) => { for (let i = 0; i < sec * 60 && g.live; i++) { s.step(); g.tick(1 / 60); g.step(1 / 60); } } }; };
const drop = (s, b) => { for (const e of b.els) if (e.level === 0) s._queueBreak(e, 0, 0, 0); };
test('los 30 contratos están completos y se pueden describir', () => {
  assert.equal(MISSIONS.length, 30); assert.equal(new Set(MISSIONS.map((m) => m.id)).size, 30); let max = 0;
  for (const c of CHAPTERS) { assert.ok(c.need <= max, `${c.name} pide más estrellas de las que se pueden juntar`); max += c.list.length * 3; }
  for (const m of [...MISSIONS, ...MISSIONS.map((q) => variant(q, true))]) { assert.equal(m.ch.length, 2, m.id); m.ch.forEach((c) => assert.ok(chText(c))); assert.ok(goalText(m)); conditions(m).forEach((t) => assert.doesNotMatch(t, /undefined|NaN/)); const f = m.ch.find((c) => c[0] === 'fast'); if (f && m.goal !== 'chain') assert.ok(f[1] < m.time, m.id); assert.ok(m.goal === 'cash' || Object.values(m.force).some((q) => q.target), m.id); }
});
test('derribar los objetivos cumple el contrato y marca los retos', () => { const { s, c, g, go } = setup('m1'); c.targets.forEach((b) => drop(s, b)); go(15); assert.ok(g.ok); assert.equal(g.mask(), 7); });
test('dañar lo protegido revoca el permiso', () => { const { s, c, g, go } = setup('m6'); drop(s, c.protect[0]); go(15); assert.equal(g.ok, false); assert.match(g.why, /protegida/); });
test('pasarse de daños ajenos revoca el permiso', () => { const { s, c, g, go } = setup('n3'); drop(s, s.buildings.find((b) => !b.meta.target && !b.meta.protect)); go(15); assert.match(g.why, /daños ajenos/); });
test('reventar un tanque en Polvorín revoca el permiso', () => { const { s, g, go } = setup('n10'); s.hitProp(s.props.find((p) => p.type === 'tank'), 1e6, null); go(3); assert.match(g.why, /tanque/); });
test('en cadena: se abre el siguiente objetivo y suma segundos', () => { const { m, s, c, g, go } = setup('n4', { time: 100 }); assert.deepEqual(g.goals(), [c.targets[0]]); const t0 = g.t; drop(s, c.targets[0]); go(8); assert.equal(g.i, 1); assert.equal(g.goals()[0], c.targets[1]); assert.ok(g.t > t0 + m.add - 9); });
test('la empresa rival gana si nadie la detiene', () => { const { g, go } = setup('n6', { time: 200 }); go(150); assert.equal(g.ok, false); assert.match(g.why, /rival/); });
test('el cazador alcanza y daña a una máquina quieta', () => { const { M, go } = setup('n20', { time: 200 }); go(40); assert.ok(M.hp < M.maxHp * 0.95, String(M.hp)); });
test('una carga destruye a la máquina rival y suma una baja', () => { const { s, g, go } = setup('n20'); const r = g.rivals[0].m; for (let i = 0; i < 6 && !r.dead; i++) { const p = r.pos(); s.explode(p.x, p.y, p.z, 7.5, 1.05); go(0.3); } go(0.3); assert.equal(g.kills, 1); assert.ok(g.live); });
test('la zona electrificada daña solo por dentro', () => { const { c, M, g, go } = setup('n15'); go(1); assert.equal(M.hp, M.maxHp); const z = c.zones[0]; M.body.setTranslation({ x: z.x + z.r - 1.5, y: 1.3, z: z.z }, true); go(1); assert.ok(g.danger); assert.ok(M.hp < M.maxHp); });
test('las réplicas dañan sin tirar lo protegido de golpe', () => { const { s, c, g } = setup('n16'); s.quake(g.m.quake.pow); for (let i = 0; i < 240; i++) s.step(); assert.ok(s.settle(c.protect[0]) < 0.15); assert.ok(c.targets[0].els.some((e) => e.hp < 1)); });
test('Experto aprieta tiempo, estructura y daño, y paga el doble', () => { const m = MISSIONS[0], x = variant(m, true); assert.ok(x.time < m.time && x.tough > m.tough && x.hurt > m.hurt); assert.equal(x.reward, m.reward * 2); assert.equal(variant(m, false), m); });
test('Maratón arranca con un edificio y sigue con otro', () => { const s = new Sim(RAPIER, { maxShards: 60 }), c = buildCity(s, ENDLESS), g = (new Machine(s, 'dozer', c.spawn.x, c.spawn.z, 0), new Contract(s, c, ENDLESS, {})); assert.ok(c.targets.length > 10); for (let k = 0; k < 2; k++) { drop(s, g.active()); for (let i = 0; i < 480; i++) { s.step(); g.step(1 / 60); } } assert.equal(g.i, 2); assert.ok(g.live); });

// ── palancas de la cabina ──
const yawOf = (m) => { const q = m.body.rotation(); return Math.atan2(2 * (q.x * q.z + q.w * q.y), 1 - 2 * (q.x * q.x + q.y * q.y)); };
const seat = (type, x = 0, z = -11) => { const s = new Sim(RAPIER), c = buildCity(s, MISSIONS[0]), M = new Machine(s, type, c.spawn.x + x, z, 0, undefined), L = new Levers(type); L.L.forEach((l, i) => { l.px = 100 + i * 160; l.py = 250; }); const go = (secs, f) => { for (let i = 0; i < secs * 60; i++) { f?.(i); L.step(1 / 60); M.input.man = L.out(); s.step(); } }; go(1); return { s, c, M, L, go }; };
test('orugas: juntas avanza derecho, opuestas gira en su lugar', () => {
  for (const type of ['dozer', 'excavator', 'crane']) {
    let { M, L, go } = seat(type); const a = M.pos(), y0 = yawOf(M); L.by.L.ty = L.by.R.ty = 1; go(1.5); let b = M.pos(); assert.ok(b.z - a.z > 2, `${type} avanzó ${(b.z - a.z).toFixed(1)} m`); assert.ok(Math.abs(yawOf(M) - y0) < 0.12, `${type} no se desvía`);
    ({ M, L, go } = seat(type)); const c = M.pos(), y1 = yawOf(M); L.by.L.ty = 1; L.by.R.ty = -1; go(1.2); b = M.pos(); assert.ok(yawOf(M) - y1 < -0.4, `${type} gira a la derecha`); assert.ok(Math.hypot(b.x - c.x, b.z - c.z) < 1.2, `${type} gira en su lugar`);
  }
});
test('con la torreta hacia atrás, «avanzar» sigue siendo hacia donde mira el operador', () => { const { M, L, go } = seat('excavator'); M.turret = Math.PI; go(0.2); const a = M.pos(); L.by.L.ty = L.by.R.ty = 1; go(1.5); assert.ok(M.pos().z - a.z < -1.5); });
test('la hoja sigue a la palanca y un jalón rápido levanta', () => { const { M, L, go } = seat('dozer'); let n = 0; M.sim.on('swing', () => n++); L.by.blade.ty = -0.5; go(1); assert.ok(M.bladeUp > 0.4 && M.bladeUp < 1, String(M.bladeUp)); L.by.blade.ty = 0; go(1); assert.ok(Math.abs(M.bladeUp) < 0.05); n = 0; L.by.blade.ty = -1; go(1); assert.equal(n, 1); assert.ok(M.bladeUp > 1.4); });
test('la excavadora mueve giro, pluma, brazo y cucharón por separado', () => { const { M, L, go } = seat('excavator'); const v = () => [M.turret, M.boom, M.ext, M.curl]; const t = (f, i, sg) => { const a = v(); f(); go(0.35); L.free(); go(0.4); const b = v(); assert.ok((b[i] - a[i]) * sg > 0.1, `eje ${i}: ${a[i]} → ${b[i]}`); a.forEach((q, j) => j !== i && assert.ok(Math.abs(b[j] - q) < 0.02, `eje ${j} se movió`)); }; t(() => (L.by.left.tx = 1), 0, -1); t(() => (L.by.right.ty = -1), 1, 1); t(() => (L.by.left.ty = -1), 2, -1); t(() => (L.by.right.tx = -1), 3, 1); });
test('el cable de la grúa queda donde lo sueltas y la bola sale al soltar', () => { const { M, L, go } = seat('crane'); const r = M.rope; L.by.left.ty = -1; go(0.8); L.by.left.ty = 0; go(0.5); const q = M.rope; assert.ok(q < r - 2, `${r} → ${q}`); go(1); assert.ok(Math.abs(M.rope - q) < 0.05); L.by.ball.ty = -1; go(1.1); assert.ok(M.charge > 0.9); L.by.ball.ty = 0; let sp = 0; go(1, () => { const w = M.ball.body.linvel(); sp = Math.max(sp, Math.hypot(w.x, w.y, w.z)); }); assert.ok(sp > 10, String(sp)); });
for (const type of ['dozer', 'excavator', 'crane']) test(`con palancas también destruye: ${type}`, () => {
  const { s, c, M, L, go } = seat(type), tb = c.targets[0], cl = (v) => Math.max(-1, Math.min(1, v)), an = (a) => Math.atan2(Math.sin(a), Math.cos(a));
  go(18, (i) => { const p = M.pos(), dx = tb.x - p.x, dz = tb.z - p.z, e = an(Math.atan2(dx, dz) - yawOf(M)), sw = cl(-an(Math.atan2(dx, dz) - M.turret) * 2.5), near = Math.hypot(dx, dz) < (type === 'crane' ? 15 : 9.5), t = cl(e * 1.6), v = type === 'dozer' ? (i % 300 > 210 ? -1 : 1) : near ? 0 : 1, B = L.by; B.L.ty = cl(v - t); B.R.ty = cl(v + t); if (type === 'excavator') { B.left.tx = sw; B.right.ty = i % 62 < 36 ? -1 : 1; } if (type === 'crane') { B.left.tx = sw; B.ball.ty = i % 170 < 50 ? -1 : 0; } });
  assert.ok(s.settle(tb) > 0.05, `solo destruyó ${(s.settle(tb) * 100).toFixed(1)} %`);
});
test('dedos: uno mueve las dos orugas, dos mueven una cada uno, y al soltar vuelven al centro', () => {
  const L = new Levers('excavator'); L.L.forEach((l) => { l.px = { left: 80, L: 270, R: 360, right: 760 }[l.d.id]; l.py = 250; }); const { L: a, R: b } = L.by;
  assert.equal(L.down(9, 500, 80), null); assert.ok(L.down(1, 280, 250)); L.move(1, 280, 150); assert.deepEqual([a.ty, b.ty], [1, 1]); L.move(1, 340, 250); assert.ok(a.ty > 0.7 && b.ty < -0.7);
  L.move(1, 280, 150); assert.ok(L.down(2, 370, 250)); L.move(2, 370, 330); assert.deepEqual([a.ty, b.ty], [1, -1]); assert.equal(L.down(3, 300, 250), null); assert.ok(L.down(4, 760, 250)); L.move(4, 700, 250); assert.ok(L.by.right.tx < -0.9);
  L.up(1); assert.deepEqual([a.ty, b.ty], [0, -1]); L.up(2); L.up(4); assert.ok(L.L.every((l) => l.tx === 0 && l.ty === 0 && !l.on));
});
test('el turbo queda prendido hasta apagarlo, con toque o deslizando', () => { const L = new Levers('dozer'), t = L.by.turbo; L.L.forEach((l, i) => { l.px = i * 200; l.py = 200; }); const tap = (y) => { L.down(1, t.px, 200); if (y) L.move(1, t.px, 200 + y); L.up(1); }; tap(); assert.equal(t.ty, 1); tap(); assert.equal(t.ty, 0); tap(-60); assert.equal(t.ty, 1); tap(-60); assert.equal(t.ty, 1); tap(60); assert.equal(t.ty, 0); });
test('cada máquina explica todas sus palancas', () => { for (const [k, r] of Object.entries(RIG)) for (const l of r.levers) assert.ok(l.pair || (l.name && (l.u || l.d)), `${k}/${l.id}`); });

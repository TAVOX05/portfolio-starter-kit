// Generación de la ciudad: 3×3 manzanas, 4 lotes por manzana.
import { framed, ring, canopy } from './buildings.js';
import { rng } from './util.js';

export const BLOCK = 44, STREET = 12, PITCH = BLOCK + STREET, HALF = 90;
const PAST = [0xd8b98a, 0xc98f6b, 0x9fb3a2, 0xd9cdb4, 0xb7c3cc, 0xcfa59a, 0xe0d2a8];
export const PROPS = {
  car: { half: [0.95, 0.7, 2.1], mass: 900, break: 9000, cash: 150, boom: 0.35, R: 5, pow: 0.4 },
  bus: { half: [1.25, 1.45, 5], mass: 3500, break: 20000, cash: 600, boom: 0.6, R: 7, pow: 0.55 },
  tree: { half: [0.22, 2.4, 0.22], mass: 220, break: 1600, fixed: true, cyl: true, cash: 20 },
  lamp: { half: [0.1, 3.2, 0.1], mass: 160, break: 1200, fixed: true, cyl: true, cash: 40 },
  hydrant: { half: [0.22, 0.45, 0.22], mass: 90, break: 1200, fixed: true, cyl: true, cash: 60 },
  tank: { half: [1.1, 1.5, 1.1], mass: 1400, break: 5000, cyl: true, cash: 900, boom: 1, R: 11, pow: 1.1 },
  barrel: { half: [0.35, 0.5, 0.35], mass: 110, break: 1100, cyl: true, cash: 60, boom: 1, R: 5, pow: 0.6 },
};
const T = {
  casa: (r) => framed({ nx: 2, nz: 2, floors: 2, bay: 4.2, fh: 3, bearing: true, wall: 'brick', style: 'house', color: r.pick(PAST), roof: 'gable', roofColor: r.pick([0x8a3f2d, 0x5a4a44, 0x7b4b35]) }),
  casona: (r) => framed({ nx: 3, nz: 2, floors: 2, bay: 4.2, fh: 3, bearing: true, wall: 'brick', style: 'brick', color: r.pick([0xa4543a, 0x8f4a38, 0xb0694a]), roof: 'gable', roofColor: 0x4d4745 }),
  tienda: (r) => framed({ nx: 3, nz: 2, floors: 2, bay: 4.6, wall: 'brick', style: 'brick', color: r.pick([0xa4543a, 0xc27b52, 0x7e5a4c]), shop: true, shopColor: r.pick([0x2f6f73, 0xa33b2a, 0x35508a, 0x3c6b3a]), roof: 'sign' }),
  depto: (r) => framed({ nx: 3, nz: 3, floors: r.int(4, 6), style: 'flat', color: r.pick(PAST), shop: r() < 0.6, shopColor: r.pick([0x2f6f73, 0xa33b2a, 0x35508a]) }),
  bloque: (r) => framed({ nx: 4, nz: 2, floors: r.int(5, 7), style: 'brick', wall: 'brick', color: r.pick([0x9a4f38, 0x7c4636, 0xb47556]), shop: true, core: false }),
  oficina: (r) => framed({ nx: 3, nz: 3, floors: r.int(7, 9), style: 'curtain', wall: 'glass', color: r.pick([0x5f8fa3, 0x4f7f7a, 0x6d7fa0]), trim: 0xb9bcbc, core: true, roof: 'sign', signColor: r.pick([0xf2b01e, 0xd9412b, 0x3f8fd0]) }),
  torre: (r) => framed({ nx: 4, nz: 4, floors: 12, style: 'curtain', wall: 'glass', color: r.pick([0x4a7890, 0x40666f]), trim: 0xc7c9c8, core: true }),
  torreB: (r) => framed({ nx: 3, nz: 3, floors: 13, style: 'flat', color: 0xcfc6b6, trim: 0x9b9285, core: true, shop: true }),
  nave: (r) => framed({ nx: 3, nz: 3, floors: 1, bay: 5.6, fh: 6.4, wall: 'steel', style: 'metal', slabMat: 'steel', colMat: 'steel', color: r.pick([0x6f8796, 0xb8bcb4, 0x9c6b4e]), trim: 0x5c6468, roofColor: 0x8b9396 }),
  parking: () => framed({ nx: 4, nz: 3, floors: 4, bay: 4.6, wall: 'none', color: 0xb5afa3, trim: 0x9d978c, parapet: true }),
  chimenea: () => ring({ r: 2.4, levels: 12, lh: 2.4 }),
  silo: (r) => ring({ r: 3.4, levels: 5, lh: 2.4, mat: 'steel', style: 'tank', color: r.pick([0xc9cdca, 0xb9c2c4]), t: 0.2, cap: true }),
  elevado: () => ring({ r: 3, levels: 2, lh: 2.4, mat: 'steel', style: 'tank', color: 0x5f90a8, t: 0.18, cap: true, legs: 10 }),
};
export const NAMES = { casa: 'Casa', casona: 'Casona de ladrillo', tienda: 'Locales comerciales', depto: 'Edificio de departamentos', bloque: 'Bloque de ladrillo', oficina: 'Torre de oficinas', torre: 'Rascacielos', torreB: 'Torre residencial', nave: 'Nave industrial', parking: 'Estacionamiento', chimenea: 'Chimenea', silo: 'Silo', elevado: 'Tanque elevado' };
const MIX = {
  suburbio: ['casa', 'casa', 'casa', 'casona', 'casona', 'tienda', 'parque', 'casa', 'depto', 'cajones'],
  centro: ['oficina', 'depto', 'bloque', 'tienda', 'depto', 'bloque', 'parking', 'cajones', 'parque'],
  industrial: ['nave', 'nave', 'silo', 'chimenea', 'elevado', 'nave', 'patio', 'tienda', 'patio', 'cajones'],
  mixta: ['casa', 'casona', 'tienda', 'depto', 'bloque', 'oficina', 'nave', 'silo', 'chimenea', 'elevado', 'gas', 'parking', 'parque', 'cajones'],
};
const CARS = [0xc23b2e, 0xe5e2da, 0x2f3437, 0x3b6ea5, 0xd9a21b, 0x6f7a7d, 0x3f7a5a, 0xf0efe9];

export function lotPos(bi, bj, li, lj) { return [bi * PITCH + (li ? 11 : -11), bj * PITCH + (lj ? 11 : -11)]; }

export function buildCity(sim, { preset = 'mixta', seed = 1, force = {}, budget = 8600, tough = 1, goal, notank }) {
  const r = rng(seed * 977 + 13), out = { targets: [], protect: [], rival: [], zones: [], paint: [], lots: [] };
  let els = 0; const bag = [];
  const draw = () => { if (!bag.length) { bag.push(...MIX[preset]); for (let i = bag.length - 1; i > 0; i--) { const j = (r() * (i + 1)) | 0; [bag[i], bag[j]] = [bag[j], bag[i]]; } } return bag.pop(); };
  const car = (x, z, yaw) => { const p = sim.addProp('car', { ...PROPS.car, color: r.pick(CARS) }, x, z, yaw); return p; };
  const order = [];
  for (let bi = -1; bi <= 1; bi++) for (let bj = -1; bj <= 1; bj++) for (let li = 0; li < 2; li++) for (let lj = 0; lj < 2; lj++) order.push([bi, bj, li, lj]);
  order.sort((a, b) => (force[b.join()] ? 1 : 0) - (force[a.join()] ? 1 : 0) || Math.abs(a[0]) + Math.abs(a[1]) - Math.abs(b[0]) - Math.abs(b[1]));
  for (const L of order) {
    const [x, z] = lotPos(...L), F = force[L.join()];
    let k = F ? F.t : draw();
    if (els > budget && !['parque', 'cajones', 'patio'].includes(k)) k = r() < 0.5 ? 'cajones' : 'parque';
    const yaw = [0, 1, 2, 3][r.int(0, 3)] * (Math.PI / 2);
    out.paint.push({ x, z, k });
    if (k === 'parque') { for (let i = 0; i < 7; i++) sim.addProp('tree', { ...PROPS.tree, color: r.pick([0x4f7a3a, 0x64893f, 0x3f6b41]) }, x + r.range(-8, 8), z + r.range(-8, 8), r() * 6); continue; }
    if (k === 'cajones') { for (let i = 0; i < 4; i++) for (const s of [-1, 1]) if (r() < 0.75) car(x - 6 + i * 4, z + s * 5, r() < 0.5 ? 0 : Math.PI); continue; }
    if (k === 'patio') { for (let i = 0; i < 2; i++) sim.addProp('tank', { ...PROPS.tank, color: 0xd9d4c8 }, x - 4 + i * 5, z + r.range(-4, 4)); if (!notank) for (let i = 0; i < 7; i++) sim.addProp('barrel', { ...PROPS.barrel, color: r.pick([0xc23b2e, 0x3b6ea5, 0xd9a21b]) }, x + r.range(-7, 7), z + (r() < 0.5 ? 7 : -7) + r.range(-1, 1)); continue; }
    if (k === 'gas') { const d = canopy({}); els += d.els.length; sim.addBuilding(d, x, z, 0, { kind: 'gas', name: 'Gasolinera' }); sim.addProp('tank', { ...PROPS.tank, color: 0xd9412b }, x - 6, z + 8); sim.addProp('tank', { ...PROPS.tank, color: 0xd9412b }, x - 2.5, z + 8); car(x, z, Math.PI / 2); continue; }
    const def = T[k](r); els += def.els.length;
    const b = sim.addBuilding(def, x, z, def.w > 18 || def.d > 18 ? 0 : yaw, { kind: k, name: NAMES[k], tough: (F ? F.tough || (F.rival ? 1.8 : 1) : 1) * (F && (F.protect || F.tool || F.zone || F.rival) ? 1 : tough), tool: !!(F && F.tool) });
    if (F && F.zone) out.zones.push({ b, x, z, r: F.zone === true ? 15 : F.zone });
    if (F && F.rival) { b.meta.rival = true; out.rival.push(b); }
    if (F && F.target) { b.meta.target = true; out.targets.push(b); }
    if (F && F.protect) { b.meta.protect = true; out.protect.push(b); }
    if (k === 'nave' && r() < 0.8) for (let i = 0; i < 3; i++) sim.addProp('barrel', { ...PROPS.barrel, color: 0xc23b2e }, x + 9.4, z - 3 + i * 0.9);
  }
  // calles
  for (const s of [-1.5, -0.5, 0.5, 1.5]) for (let i = -1; i <= 1; i++) {
    const c = s * PITCH, a = i * PITCH;
    for (const [side, off] of [[1, r.range(-14, 14)], [-1, r.range(-14, 14)]]) {
      if (r() < 0.62) car(c + side * 4.4, a + off, side > 0 ? 0 : Math.PI);
      if (r() < 0.62) car(a + off, c + side * 4.4, side > 0 ? Math.PI / 2 : -Math.PI / 2);
    }
    if (Math.abs(s) < 1) {
      sim.addProp('lamp', { ...PROPS.lamp, color: 0x4d5558 }, c + 6.8, a + 14, -Math.PI / 2); sim.addProp('lamp', { ...PROPS.lamp, color: 0x4d5558 }, a - 14, c - 6.8, 0);
      for (const o of [-19, 4]) sim.addProp('tree', { ...PROPS.tree, color: r.pick([0x4f7a3a, 0x64893f, 0x7c8b3c]) }, c - 6.9, a + o, r() * 6);
      if (r() < 0.8) sim.addProp('hydrant', { ...PROPS.hydrant, color: 0xc23b2e }, c + 6.7, a - 18);
    }
  }
  sim.addProp('bus', { ...PROPS.bus, color: 0xd9a21b }, -PITCH / 2 + 3.4, 22, 0);
  sim.addProp('bus', { ...PROPS.bus, color: 0x3b6ea5 }, 20, PITCH / 2 - 3.4, Math.PI / 2);
  for (const s of [-1, 1]) { sim.addWall(s * (HALF + 2), 0, 1, HALF + 4); sim.addWall(0, s * (HALF + 2), HALF + 4, 1); }
  const at = Object.keys(force).map((k) => lotPos(...k.split(',').map(Number)).join()); out.targets.sort((a, b) => at.indexOf([a.x, a.z].join()) - at.indexOf([b.x, b.z].join()));
  if (goal === 'endless') { // ruta: cerca y bajo primero, luego cada vez más alto
    const L = sim.buildings.filter((b) => b.meta.kind !== 'gas'); let x = -29, z = -8;
    while (L.length) { const n = out.targets.length; let bi = 0, bc = 1e9; L.forEach((b, i) => { const c = Math.hypot(b.x - x, b.z - z) + Math.max(0, b.h - 6 - n * 2.4) * 4; if (c < bc) { bc = c; bi = i; } }); const b = L.splice(bi, 1)[0]; b.meta.target = true; out.targets.push(b); x = b.x; z = b.z; }
  }
  out.els = els; out.spawn = { x: -PITCH / 2 - 1, z: -8, yaw: 0 };
  return out;
}

// Generadores de estructuras. Cada edificio es una lista de elementos
// (columnas, losas, muros, cancelería…) con masa y resistencia propias.
import { qYaw, qAxis, qMul } from './util.js';

// T: impulso (N·s) que rompe el elemento · E: energía (J) que absorbe al romperse
// Densidades escaladas (~1/4) para que los cocientes de masa sean estables.
export const MAT = {
  concrete: { dens: 600, T: 1, E: 1, snd: 'concrete', dust: 1, col: 0xb9b2a6 },
  brick: { dens: 480, T: 0.62, E: 0.6, snd: 'brick', dust: 1.2, col: 0xa4543a },
  steel: { dens: 420, T: 1.35, E: 1.5, snd: 'metal', dust: 0.15, col: 0x8c969c },
  glass: { dens: 260, T: 0.12, E: 0.06, snd: 'glass', dust: 0.05, col: 0x9cc6d4 },
  wood: { dens: 220, T: 0.4, E: 0.3, snd: 'wood', dust: 0.35, col: 0x8d6a45 },
};
const KIND = {
  col: { T: 9500, E: 22000, $: 220, k: 1 },
  slab: { T: 8000, E: 16000, $: 180, k: 0 },
  wall: { T: 5200, E: 9000, $: 120, k: 0.3 },
  bear: { T: 6500, E: 11000, $: 140, k: 1 },
  box: { T: 3500, E: 5000, $: 90, k: 0 },
};
export const STYLE = { plain: 0, flat: 1, brick: 2, curtain: 3, metal: 4, shop: 5, house: 6, roof: 7, slab: 8, hazard: 9, chimney: 10, tank: 11 };

const Q0 = { x: 0, y: 0, z: 0, w: 1 };
const QUP = qAxis(1, 0, 0, -Math.PI / 2); // z local → +y mundo
const QX = qYaw(Math.PI / 2), QNX = qYaw(-Math.PI / 2), QBACK = qYaw(Math.PI);

function make() {
  const els = [];
  const add = (kind, mat, style, color, x, y, z, w, h, t, q, level, anchor = false) => {
    const m = MAT[mat], k = KIND[kind];
    const mass = w * h * t * m.dens;
    els.push({
      kind, mat, style, color, x, y, z, w, h, t, q, level, anchor, mass,
      T: k.T * m.T, E: k.E * m.E * 4, cash: k.$ * (mat === 'glass' ? 0.6 : 1), k: k.k * (mat === 'glass' ? 0 : 1),
    });
    return els[els.length - 1];
  };
  return { els, add };
}

export function framed(o) {
  const { nx, nz, floors, bay = 4, fh = 3.2, style = 'flat', color = 0xc9bfae, trim = 0x8b857b, wall = 'concrete', bearing = false,
    shop = false, roof = 'flat', core = false } = o;
  const { els, add } = make();
  const st = 0.28, ct = bearing ? 0.36 : 0.52, wt = wall === 'glass' ? 0.12 : 0.2;
  const X = (i) => (i - nx / 2) * bay, Z = (k) => (k - nz / 2) * bay;
  for (let f = 0; f < floors; f++) {
    const y0 = f * fh, ch = fh - st;
    for (let i = 0; i <= nx; i++) for (let k = 0; k <= nz; k++) {
      const edge = i === 0 || k === 0 || i === nx || k === nz;
      if (bearing && !edge && (i + k) % 2) continue;
      add('col', o.colMat || 'concrete', STYLE.plain, trim, X(i), y0 + ch / 2, Z(k), ct, ch, ct, Q0, 2 * f, f === 0);
    }
    for (let i = 0; i < nx; i++) for (let k = 0; k < nz; k++) {
      const top = f === floors - 1;
      if (top && roof === 'gable') continue;
      add('slab', o.slabMat || 'concrete', top ? STYLE.roof : STYLE.slab, top ? (o.roofColor || 0x77736c) : 0xa9a49a,
        X(i) + bay / 2, y0 + fh - st / 2, Z(k) + bay / 2, bay, bay, st, QUP, 2 * f + 1);
    }
    const isShop = shop && f === 0;
    const mat = isShop ? 'glass' : wall, sty = STYLE[isShop ? 'shop' : style], c = isShop ? (o.shopColor || 0x2f6f73) : color;
    const kd = bearing && !isShop ? 'bear' : 'wall', w = bay - ct, off = ct / 2 - wt / 2;
    const t = mat === 'glass' ? 0.12 : wt;
    if (wall === 'none') { // estacionamiento: solo antepechos
      const g = (x, z, q) => f > 0 && add('box', 'concrete', STYLE.plain, color, x, y0 + 0.5, z, w, 1, 0.18, q, 2 * f);
      for (let i = 0; i < nx; i++) { g(X(i) + bay / 2, Z(nz), Q0); g(X(i) + bay / 2, Z(0), Q0); }
      for (let k = 0; k < nz; k++) { g(X(nx), Z(k) + bay / 2, QX); g(X(0), Z(k) + bay / 2, QX); }
      continue;
    }
    for (let i = 0; i < nx; i++) {
      add(kd, mat, sty, c, X(i) + bay / 2, y0 + ch / 2, Z(nz) + off, w, ch, t, Q0, 2 * f, f === 0);
      add(kd, mat, sty, c, X(i) + bay / 2, y0 + ch / 2, Z(0) - off, w, ch, t, QBACK, 2 * f, f === 0);
    }
    for (let k = 0; k < nz; k++) {
      add(kd, mat, sty, c, X(nx) + off, y0 + ch / 2, Z(k) + bay / 2, w, ch, t, QX, 2 * f, f === 0);
      add(kd, mat, sty, c, X(0) - off, y0 + ch / 2, Z(k) + bay / 2, w, ch, t, QNX, 2 * f, f === 0);
    }
    if (core && nx > 2 && nz > 2) { // muros interiores
      const i = nx >> 1, k = nz >> 1;
      add('wall', 'brick', STYLE.plain, 0xd8d2c4, X(i), y0 + ch / 2, Z(k) - bay / 2, w, ch, 0.14, QX, 2 * f, f === 0);
      add('wall', 'brick', STYLE.plain, 0xd8d2c4, X(i) - bay / 2, y0 + ch / 2, Z(k), w, ch, 0.14, Q0, 2 * f, f === 0);
    }
  }
  const H = floors * fh, L = 2 * floors;
  if (roof === 'gable') {
    const D = nz * bay + 0.9, run = D / 2, rise = run * 0.55, len = Math.hypot(run, rise), a = Math.atan2(rise, run);
    const y = (floors - 1) * fh + fh - st;
    for (let i = 0; i < nx; i++) for (const s of [1, -1]) {
      const q = qMul(qAxis(1, 0, 0, s * a), QUP);
      add('slab', 'wood', STYLE.roof, o.roofColor || 0x8a3f2d, X(i) + bay / 2, y + rise / 2 + 0.05, (s * run) / 2, bay + 0.02, len, 0.18, q, 2 * floors - 1);
    }
  } else if (o.parapet !== false) {
    const ph = 0.8, W = nx * bay, D = nz * bay;
    for (let i = 0; i < nx; i++) for (const s of [1, -1]) add('box', 'concrete', STYLE.plain, trim, X(i) + bay / 2, H + ph / 2, s * (D / 2 + 0.16), bay, ph, 0.18, Q0, L);
    for (let k = 0; k < nz; k++) for (const s of [1, -1]) add('box', 'concrete', STYLE.plain, trim, s * (W / 2 + 0.16), H + ph / 2, Z(k) + bay / 2, bay, ph, 0.18, QX, L);
    if (nx > 1 && nz > 1) {
      add('box', 'steel', STYLE.metal, 0x9aa3a6, X(0) + bay * 0.6, H + 0.7, Z(0) + bay * 0.7, 2, 1.4, 1.6, Q0, L);
      if (nx > 2) add('box', 'steel', STYLE.metal, 0x8f989b, X(nx) - bay * 0.7, H + 0.6, Z(nz) - bay * 0.6, 1.6, 1.2, 2.2, Q0, L);
      if (roof === 'sign') {
        for (let i = 0; i < 2; i++) add('box', 'steel', STYLE.hazard, o.signColor || 0xf2b01e, X(1) + bay * i, H + 2.6, Z(nz) - 0.4, bay, 3, 0.25, Q0, L + 2);
        for (let i = 0; i < 3; i++) add('box', 'steel', STYLE.plain, 0x555b5e, X(1) + bay * (i - 0.5), H + 0.75, Z(nz) - 0.8, 0.25, 1.5, 0.6, Q0, L);
      }
    }
  }
  return { els, w: nx * bay, d: nz * bay, h: H };
}

// Estructuras cilíndricas (octagonales): chimeneas, silos y tanques elevados
export function ring({ r = 2.4, levels = 10, lh = 2.4, color = 0xb56a4c, mat = 'brick', style = 'chimney', t = 0.32, cap = false, legs = 0 }) {
  const { els, add } = make();
  const w = 2 * r * Math.tan(Math.PI / 8) + t * 0.35;
  let y0 = 0, L0 = 0;
  if (legs) {
    for (let i = 0; i < 4; i++) {
      const a = Math.PI / 4 + (i * Math.PI) / 2;
      for (let s = 0; s < 2; s++) add('col', 'steel', STYLE.plain, 0x70787c, Math.cos(a) * r * 0.85, legs * (0.25 + 0.5 * s), Math.sin(a) * r * 0.85, 0.42, legs / 2, 0.42, Q0, s, s === 0);
    }
    add('slab', 'steel', STYLE.metal, 0x70787c, 0, legs + 0.12, 0, r * 2, r * 2, 0.24, QUP, 3);
    y0 = legs + 0.24; L0 = 4;
  }
  for (let l = 0; l < levels; l++) for (let i = 0; i < 8; i++) {
    const a = (i * TAU8);
    const band = style === 'chimney' && l >= levels - 3 && (levels - l) % 2 === 1;
    add('bear', mat, STYLE[style], band ? 0xe8e2d6 : color, Math.sin(a) * r, y0 + lh * (l + 0.5), Math.cos(a) * r, w, lh, t, qYaw(a), L0 + 2 * l, !legs && l === 0);
  }
  if (cap) add('slab', 'steel', STYLE.metal, 0x8a9296, 0, y0 + lh * levels + 0.1, 0, r * 2.1, r * 2.1, 0.2, QUP, L0 + 2 * levels);
  return { els, w: r * 2, d: r * 2, h: y0 + lh * levels };
}
const TAU8 = Math.PI / 4;

// Marquesina ligera (gasolinera)
export function canopy({ color = 0xd9412b }) {
  const { els, add } = make();
  for (const [x, z] of [[-5, -3], [5, -3], [-5, 3], [5, 3]]) add('col', 'steel', STYLE.plain, 0xe9e6df, x, 2.3, z, 0.4, 4.6, 0.4, Q0, 0, true);
  for (let i = 0; i < 2; i++) for (let k = 0; k < 2; k++) add('slab', 'steel', STYLE.hazard, color, -3.4 + i * 6.8, 4.8, -2.4 + k * 4.8, 6.8, 4.8, 0.4, QUP, 1);
  return { els, w: 14, d: 10, h: 5 };
}

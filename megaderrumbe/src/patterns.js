// Patrones de fractura: teselaciones de Voronoi del panel unitario [-.5,.5]².
// Cada pieza es un prisma; al escalarla por las medidas del panel, las piezas
// encajan exactamente, así que el panel "se rompe" sin saltos visuales.
import { rng } from './util.js';

function clip(poly, nx, ny, d) {
  const out = [];
  for (let i = 0; i < poly.length; i++) {
    const a = poly[i], b = poly[(i + 1) % poly.length];
    const da = a[0] * nx + a[1] * ny - d, db = b[0] * nx + b[1] * ny - d;
    if (da <= 0) out.push(a);
    if ((da < 0 && db > 0) || (da > 0 && db < 0)) {
      const t = da / (da - db);
      out.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
    }
  }
  return out;
}
function voronoi(sites) {
  return sites.map((s, i) => {
    let poly = [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]];
    sites.forEach((o, j) => {
      if (i === j) return;
      const nx = o[0] - s[0], ny = o[1] - s[1];
      poly = clip(poly, nx, ny, (o[0] * o[0] + o[1] * o[1] - s[0] * s[0] - s[1] * s[1]) / 2);
    });
    return poly;
  });
}
export const PIECES = []; // {poly, cx, cy, hx, hy, area}
export const PATTERNS = { p3: [], p5: [], p8: [], s2: [], s3: [] };
function add(kind, polys) {
  const ids = [];
  for (const poly of polys) {
    if (poly.length < 3) continue;
    let a = 0, cx = 0, cy = 0;
    for (let i = 0; i < poly.length; i++) {
      const p = poly[i], q = poly[(i + 1) % poly.length], c = p[0] * q[1] - q[0] * p[1];
      a += c; cx += (p[0] + q[0]) * c; cy += (p[1] + q[1]) * c;
    }
    a /= 2; cx /= 6 * a; cy /= 6 * a;
    const xs = poly.map((p) => p[0]), ys = poly.map((p) => p[1]);
    const hx = (Math.max(...xs) - Math.min(...xs)) / 2, hy = (Math.max(...ys) - Math.min(...ys)) / 2;
    // el colisionador se reduce según el área real para que el cascajo asiente bien
    const k = Math.sqrt(a / (4 * hx * hy));
    ids.push(PIECES.length);
    PIECES.push({ poly, cx, cy, hx: hx * k, hy: hy * k, area: a });
  }
  PATTERNS[kind].push(ids);
}
const r = rng(4242);
const j = (v, a) => v + (r() - 0.5) * a;
for (let k = 0; k < 2; k++) {
  add('p3', voronoi([[j(-0.25, 0.2), j(-0.22, 0.2)], [j(0.25, 0.2), j(-0.2, 0.2)], [j(0, 0.3), j(0.27, 0.15)]]));
  add('p5', voronoi([[j(-0.3, 0.15), j(-0.28, 0.15)], [j(0.3, 0.15), j(-0.25, 0.15)], [j(0, 0.2), j(0.02, 0.2)], [j(-0.28, 0.15), j(0.3, 0.15)], [j(0.3, 0.15), j(0.28, 0.15)]]));
}
add('p8', voronoi([[-0.36, -0.3], [0.02, -0.34], [0.35, -0.27], [-0.2, 0.02], [0.2, 0.05], [-0.36, 0.33], [0.04, 0.36], [0.37, 0.3]].map((p) => [j(p[0], 0.12), j(p[1], 0.12)])));
const slices = (cuts) => {
  const polys = []; let lo = [-0.5, -0.5];
  for (const c of [...cuts, [0.5, 0.5]]) { polys.push([[-0.5, lo[0]], [0.5, lo[1]], [0.5, c[1]], [-0.5, c[0]]]); lo = c; }
  return polys;
};
add('s2', slices([[-0.05, 0.07]])); add('s2', slices([[0.1, -0.02]]));
add('s3', slices([[-0.2, -0.12], [0.13, 0.22]])); add('s3', slices([[-0.13, -0.21], [0.2, 0.12]]));

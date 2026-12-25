// Modelos procedurales: maquinaria y mobiliario urbano (geometrías fusionadas con color por vértice).
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';

const C = new THREE.Color(), M = new THREE.Matrix4(), E = new THREE.Euler(), Q = new THREE.Quaternion(), S1 = new THREE.Vector3(1, 1, 1);
// rugosidad y metalicidad por color base
const PBR = { 0xe3a511: [0.4, 0.05], 0x24282b: [0.72, 0.25], 0x5b6367: [0.5, 0.75], 0x4a606b: [0.06, 0.75], 0x40535d: [0.06, 0.7], 0xfff0c4: [0.07, 0], 0x9aa1a3: [0.3, 0.95], 0xc8321f: [0.4, 0.05], 0xffffff: [0.24, 0.25], 0x101112: [0.93, 0], 0xf1efe8: [0.5, 0.05], 0xfff3cf: [0.06, 0], 0x8c1010: [0.12, 0], 0x3a3d3f: [0.45, 0.85], 0x1a1c1d: [0.5, 0.8], 0xb9bdbf: [0.22, 1] };
function paint(g, color, x, y, z, rx = 0, ry = 0, rz = 0) {
  if (g.index) g = g.toNonIndexed(); g.deleteAttribute('uv'); g.clearGroups(); C.set(color); const n = g.attributes.position.count, a = new Float32Array(n * 3), b = new Float32Array(n * 2), m = PBR[color] || [0.6, 0.1];
  for (let i = 0; i < n; i++) { a[i * 3] = C.r; a[i * 3 + 1] = C.g; a[i * 3 + 2] = C.b; b[i * 2] = m[0]; b[i * 2 + 1] = m[1]; }
  g.setAttribute('color', new THREE.BufferAttribute(a, 3)); g.setAttribute('aPBR', new THREE.BufferAttribute(b, 2)); return g.applyMatrix4(M.compose(new THREE.Vector3(x, y, z), Q.setFromEuler(E.set(rx, ry, rz)), S1));
}
// Perfil lateral (largo, alto) extruido a lo ancho
function side(pts, w, c, bevel = 0.06) {
  const s = new THREE.Shape(); pts(s); const g = new THREE.ExtrudeGeometry(s, { depth: w - bevel * 2, bevelEnabled: true, bevelSize: bevel, bevelThickness: bevel, bevelSegments: 2, curveSegments: 7 }), p = g.attributes.position;
  for (let i = 0; i < p.count; i++) { const X = p.getX(i), Y = p.getY(i), Z = p.getZ(i); p.setXYZ(i, -(Z - (w - bevel * 2) / 2), Y, X); } g.computeVertexNormals(); return paint(g, c, 0, 0, 0);
}
const B = (w, h, d, c, x, y, z, rx, ry, rz) => paint(w > 0.24 && h > 0.24 && d > 0.24 ? new RoundedBoxGeometry(w, h, d, 2, Math.min(0.09, Math.min(w, h, d) * 0.2)) : new THREE.BoxGeometry(w, h, d), c, x, y, z, rx, ry, rz);
const Y = (r, h, c, x, y, z, rx, ry, rz, n = 12, r2 = r) => paint(new THREE.CylinderGeometry(r2, r, h, n), c, x, y, z, rx, ry, rz);
const I = (r, c, x, y, z, sy = 1) => { const g = new THREE.IcosahedronGeometry(r, 1); g.scale(1, sy, 1); return paint(g, c, x, y, z); };
const join = (l) => mergeGeometries(l);
// espejo en x, para poner la cabina a la izquierda del operador como en las máquinas reales
const mirror = (g) => { for (const k of ['position', 'normal']) { const a = g.attributes[k]; for (let i = 0; i < a.count; i++) a.setX(i, -a.getX(i)); } for (const k in g.attributes) { const a = g.attributes[k], n = a.itemSize, A = a.array; for (let i = 0; i < a.count; i += 3) for (let j = 0; j < n; j++) { const u = (i + 1) * n + j, v = (i + 2) * n + j, t = A[u]; A[u] = A[v]; A[v] = t; } } return g; };
export { B, Y, join, DK, GR, ST, RED, W };
let YEL = 0xe3a511; // la flotilla es amarilla; las rivales se pintan aparte
const DK = 0x24282b, GR = 0x5b6367, GL = 0x4a606b, ST = 0x9aa1a3, RED = 0xc8321f, W = 0xf1efe8;

function car(suv) {
  const h = suv ? 0.1 : 0, wheel = (x, z) => [Y(0.35, 0.22, 0x101112, x, -0.35, z, 0, 0, Math.PI / 2, 14), Y(0.21, 0.235, 0xb9bdbf, x, -0.35, z, 0, 0, Math.PI / 2, 8), Y(0.07, 0.25, DK, x, -0.35, z, 0, 0, Math.PI / 2, 6)];
  const body = (s) => { s.moveTo(-2.0, -0.44); s.lineTo(-1.74, -0.46); s.absarc(-1.28, -0.4, 0.43, Math.PI, 0, true); s.lineTo(0.87, -0.46); s.absarc(1.3, -0.4, 0.43, Math.PI, 0, true); s.lineTo(2.0, -0.44); s.bezierCurveTo(2.1, -0.3, 2.1, -0.05, 1.98, 0.02 + h); s.bezierCurveTo(1.7, 0.12 + h, 1.3, 0.17 + h, 0.98, 0.2 + h); s.lineTo(suv ? -1.95 : -1.4, 0.25 + h); s.bezierCurveTo(-1.8, 0.24 + h, -2.02, 0.2 + h, -2.05, 0.1 + h); s.closePath(); };
  const cab = suv ? (s) => { s.moveTo(1.0, 0.26); s.lineTo(0.42, 0.78); s.quadraticCurveTo(0.2, 0.86, -0.2, 0.87); s.lineTo(-1.6, 0.84); s.lineTo(-1.92, 0.3); s.closePath(); } : (s) => { s.moveTo(1.02, 0.18); s.lineTo(0.38, 0.6); s.quadraticCurveTo(0.1, 0.7, -0.3, 0.69); s.quadraticCurveTo(-0.8, 0.67, -1.0, 0.56); s.lineTo(-1.55, 0.22); s.closePath(); };
  const top = suv ? 0.9 : 0.72, r0 = suv ? -0.62 : -0.32, rl = suv ? 1.75 : 1.15;
  return join([side(body, 1.82, 0xffffff, 0.08), side(cab, 1.5, 0x40535d, 0.09), B(1.3, 0.05, rl, 0xffffff, 0, top - 0.01, r0), ...[-1, 1].flatMap((x) => [B(0.05, 0.5, 0.09, 0xffffff, x * 0.745, 0.42 + h, -0.38, 0, 0, x * 0.1), B(0.2, 0.12, 0.09, 0xffffff, x * 0.98, 0.26 + h, 0.72), B(0.015, 0.5, 0.02, 0x101112, x * 0.912, -0.08, 0.5), B(0.015, 0.5, 0.02, 0x101112, x * 0.912, -0.08, -0.42), B(0.03, 0.04, 0.17, 0xb9bdbf, x * 0.915, 0.05, -0.2), B(0.42, 0.13, 0.1, 0xfff3cf, x * 0.62, -0.03 + h * 0.6, 1.99), B(0.4, 0.13, 0.08, 0x8c1010, x * 0.64, 0.05 + h, -2.05)]), B(0.85, 0.14, 0.06, 0x101112, 0, -0.08, 2.07), B(1.5, 0.1, 0.06, 0x101112, 0, -0.33, 2.05), B(0.5, 0.13, 0.03, 0xf1efe8, 0, -0.2, 2.09), B(0.5, 0.13, 0.03, 0xf1efe8, 0, -0.12, -2.12), B(1.5, 0.1, 3.4, 0x101112, 0, -0.44, 0), ...wheel(-0.8, 1.3), ...wheel(0.8, 1.3), ...wheel(-0.8, -1.28), ...wheel(0.8, -1.28)]);
}
// Árbol de tarjetas con textura de hojas; las normales apuntan hacia fuera de la copa
export function leafTexture() {
  const N = 256, c = document.createElement('canvas'); c.width = c.height = N; const x = c.getContext('2d'); let s = 7; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 620; i++) { const a = r() * 6.28, d = Math.sqrt(r()) * 104, px = 128 + Math.cos(a) * d, py = 128 + Math.sin(a) * d, l = 40 + (i / 620) * 44 + r() * 12; x.save(); x.translate(px, py); x.rotate(r() * 6.28); x.fillStyle = `hsl(${72 + r() * 34},${14 + r() * 22}%,${l}%)`; x.beginPath(); x.ellipse(0, 0, 8 + r() * 4, 3 + r() * 2, 0, 0, 6.3); x.fill();  x.restore(); }
  x.fillStyle = '#fff'; x.fillRect(0, 0, 7, 7); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t;
}
function tree() {
  let s = 99; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647), P = [], N = [], U = [], K = [], tri = (v, n, u, k) => { P.push(...v); N.push(...n); U.push(...u); K.push(...k); };
  const limb = (a, b, r0, r1) => { const d = new THREE.Vector3().subVectors(b, a), l = d.length(), g = new THREE.CylinderGeometry(r1, r0, l, 7, 1, true).toNonIndexed(); g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize())); g.translate((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2); const p = g.attributes.position, n = g.attributes.normal; for (let i = 0; i < p.count; i++) tri([p.getX(i), p.getY(i), p.getZ(i)], [n.getX(i), n.getY(i), n.getZ(i)], [0.01, 0.99], [1.15, 0.4, 0.95]); };
  const V = (x, y, z) => new THREE.Vector3(x, y, z), top = V(0.05, 0.6, 0); limb(V(0, -2.4, 0), top, 0.21, 0.13); const cl = [[0, 1.75, 0, 1.25], [0.95, 1.05, 0.35, 0.95], [-0.85, 1.2, -0.4, 1.0], [0.1, 1.0, -0.95, 0.9], [-0.25, 0.95, 0.95, 0.9]]; for (const c of cl) limb(V(0.03, -0.3 + r() * 0.5, 0), V(c[0], c[1], c[2]), 0.075, 0.03);
  const q = new THREE.Quaternion(), e = new THREE.Euler(), n = new THREE.Vector3(), o = V(0, 0.9, 0);
  for (const c of cl) for (let i = 0; i < 15; i++) { const a = r() * 6.28, z = r() * 2 - 1, R = c[3] * (0.45 + 0.5 * Math.sqrt(r())), m = Math.sqrt(1 - z * z), p = V(c[0] + Math.cos(a) * m * R, c[1] + z * R * 0.8, c[2] + Math.sin(a) * m * R), sz = 0.52 + r() * 0.3; e.set(r() * 3, r() * 6, r() * 3); q.setFromEuler(e); const cn = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => V(x * sz, y * sz, 0).applyQuaternion(q).add(p)), uv = [[0, 0], [1, 0], [1, 1], [0, 1]]; for (const k of [0, 1, 2, 0, 2, 3]) { n.subVectors(cn[k], o).normalize(); const d = Math.min(1, cn[k].distanceTo(o) / 2.1), ao = 0.35 + 0.75 * d * (0.7 + 0.3 * n.y); tri([cn[k].x, cn[k].y, cn[k].z], [n.x, n.y, n.z], [0.06 + uv[k][0] * 0.9, 0.04 + uv[k][1] * 0.9], [ao, ao, ao]); } }
  const g = new THREE.BufferGeometry(); for (const [k, a, z] of [['position', P, 3], ['normal', N, 3], ['uv', U, 2], ['color', K, 3]]) g.setAttribute(k, new THREE.BufferAttribute(new Float32Array(a), z)); return g;
}
export function propGeos() {
  return {
    car: car(false), car2: car(true), tree: tree(),
    bus: join([B(2.5, 2.5, 10, 0xffffff, 0, 0.15, 0), B(2.54, 0.85, 9, 0x15222a, 0, 0.65, -0.1), B(2.3, 1.1, 0.06, 0x15222a, 0, 0.5, 5), B(2.2, 0.2, 5, 0xdddddd, 0, 1.45, 0), ...[3, -2.9].flatMap((z) => [-1.15, 1.15].map((x) => Y(0.5, 0.3, 0x101112, x, -0.95, z, 0, 0, Math.PI / 2, 12)))]),
    lamp: join([Y(0.09, 6.2, 0xffffff, 0, -0.1, 0, 0, 0, 0, 7, 0.06), Y(0.18, 0.5, 0xffffff, 0, -2.95, 0, 0, 0, 0, 8), B(0.09, 0.09, 1.9, 0xffffff, 0, 3, 0.85), B(0.26, 0.12, 0.7, 0xfff0c4, 0, 2.95, 1.7)]),
    hydrant: join([Y(0.19, 0.7, 0xffffff, 0, -0.1, 0), Y(0.21, 0.14, 0xffffff, 0, 0.3, 0, 0, 0, 0, 10, 0.08), Y(0.09, 0.55, 0xffffff, 0, 0.05, 0, 0, 0, Math.PI / 2, 8)]),
    tank: join([Y(1.1, 2.6, 0xffffff, 0, -0.1, 0, 0, 0, 0, 16), Y(1.1, 0.3, 0xffffff, 0, 1.35, 0, 0, 0, 0, 16, 0.4), B(2.24, 0.5, 0.02, 0x222222, 0, 0.1, 1.09), Y(1.13, 0.34, 0xc8321f, 0, -0.5, 0, 0, 0, 0, 16)]),
    barrel: join([Y(0.35, 1, 0xffffff, 0, 0, 0, 0, 0, 0, 12), Y(0.37, 0.06, 0xbbbbbb, 0, 0.17, 0), Y(0.37, 0.06, 0xbbbbbb, 0, -0.17, 0)]),
  };
}

const between = (o, a, b, len) => { o.position.copy(a).add(b).multiplyScalar(0.5); o.scale.z = a.distanceTo(b) / len; o.lookAt(b); };

export class MachineView {
  constructor(m, scene, mat, trackMat) {
    const own = YEL; if (m.rival) YEL = m.rival.hunt ? 0xa3161c : 0x1f6fa8; try { this._build(m, scene, mat, trackMat); } finally { YEL = own; }
  }
  _build(m, scene, mat, trackMat) {
    this.m = m; this.root = new THREE.Group(); scene.add(this.root); this.scene = scene; this.extra = [];
    const mesh = (g, parent = this.root) => { const o = new THREE.Mesh(g, mat); o.castShadow = true; o.receiveShadow = true; parent.add(o); return o; };
    const world = (g) => { const o = mesh(g, scene); this.extra.push(o); return o; };
    const hz = m.hz, hx = m.hx; this.L = hz * 2 - 0.2; this.R = 0.52; this.per = this.L * 2 + Math.PI * 2 * this.R; this.links = 30;
    this.tracks = new THREE.InstancedMesh(B(0.62, 0.1, (this.per / this.links) * 0.8, DK, 0, 0, 0), trackMat, this.links * 2); this.tracks.castShadow = true; this.tracks.frustumCulled = false; this.root.add(this.tracks);
    const und = [-1, 1].flatMap((s) => [B(0.42, 0.72, this.L, DK, s * (hx - 0.05), -0.65, 0), Y(0.42, 0.5, GR, s * (hx - 0.05), -0.65, this.L / 2, 0, 0, Math.PI / 2), Y(0.42, 0.5, GR, s * (hx - 0.05), -0.65, -this.L / 2, 0, 0, Math.PI / 2), ...[-0.3, 0, 0.3].map((k) => Y(0.2, 0.56, ST, s * (hx - 0.05), -0.85, k * this.L, 0, 0, Math.PI / 2, 8))]);
    und.push(B(hx * 2 - 0.9, 0.5, this.L * 0.8, GR, 0, -0.5, 0));
    const cab = (x, y, z, w = 1.3, d = 1.5) => [B(w, 1.5, d, GL, x, y + 0.75, z), ...[[1, 1], [1, -1], [-1, 1], [-1, -1]].map(([a, b]) => B(0.1, 1.5, 0.1, YEL, x + (a * w) / 2, y + 0.75, z + (b * d) / 2))], roof = (x, y, z, w, d, p) => (this.roof = mesh(join([B(w + 0.14, 0.12, d + 0.2, YEL, x, y + 1.54, z), Y(0.09, 0.16, 0xff7a00, x, y + 1.7, z - d * 0.3)]), p)); // el techo va aparte: desde dentro es tragaluz
    if (m.type === 'dozer') {
      roof(0, 0.55, -0.9, 1.7, 1.7); mesh(join([...und, B(2.2, 1.0, 2.5, YEL, 0, 0.25, 1.0), B(1.7, 0.7, 0.08, DK, 0, 0.25, 2.27), B(2.1, 0.12, 2.3, DK, 0, 0.8, 1.0), ...cab(0, 0.55, -0.9, 1.7, 1.7), Y(0.09, 1.1, GR, 0.75, 1.3, 1.3), Y(0.12, 0.3, DK, 0.75, 1.0, 1.3), ...Array.from({ length: 7 }, (_, i) => B(1.6, 0.045, 0.05, GR, 0, 0.0 + i * 0.09, 2.31)), ...[-1, 1].flatMap((q) => Array.from({ length: 6 }, (_, i) => B(0.03, 0.42, 0.07, DK, q * 1.11, 0.32, 0.35 + i * 0.22))), ...[-1, 1].flatMap((q) => [Y(0.025, 1.9, GR, q * 1.0, 1.15, 1.0, Math.PI / 2, 0, 0, 6), ...[0.15, 1.0, 1.9].map((z) => Y(0.022, 0.36, GR, q * 1.0, 0.98, z, 0, 0, 0, 6))]), ...[-1, 1].map((q) => Y(0.11, 2.0, ST, q * 0.95, 0.15, 2.3, Math.PI / 2 - 0.12, 0, 0, 10)), B(2.4, 0.8, 0.9, YEL, 0, 0.1, -1.9), B(0.3, 1.2, 0.3, GR, -0.5, -0.1, -2.7, 0.3), B(0.3, 1.2, 0.3, GR, 0.5, -0.1, -2.7, 0.3), ...[-1, 1].flatMap((s) => [B(0.08, 0.35, 0.35, 0xfff1c8, s * 0.8, 1.05, 2.1), B(0.62, 0.08, this.L + 0.6, YEL, s * (hx - 0.05), 0, 0)])]));
      const bl = [B(4.3, 1.45, 0.2, YEL, 0, 0, 0), B(4.3, 0.22, 0.34, ST, 0, -0.78, 0.12), B(4.3, 0.16, 0.36, YEL, 0, 0.72, 0.1), B(0.16, 1.6, 0.5, YEL, -2.15, 0, 0.1), B(0.16, 1.6, 0.5, YEL, 2.15, 0, 0.1)];
      for (let i = 0; i < 6; i++) bl.push(B(0.34, 1.0, 0.03, DK, -1.8 + i * 0.72, 0.02, 0.115, 0, 0, 0.5));
      for (const s of [-1, 1]) bl.push(B(0.24, 0.24, 2.9, DK, s * 1.25, -0.2, -1.55), Y(0.09, 1.7, ST, s * 0.75, 0.45, -0.85, Math.PI / 2 - 0.3));
      this.blade = mesh(join(bl)); 
    } else {
      mesh(join([...und, Y(1.0, 0.3, DK, 0, -0.1, 0)]));
      this.tur = new THREE.Group(); this.root.add(this.tur);
      if (m.type === 'excavator') {
        roof(0.85, 0.55, 0.25, 1.1, 1.6, this.tur); mesh(mirror(join([B(2.7, 0.9, 3.0, YEL, 0, 0.55, -0.5), B(2.7, 1.0, 0.9, DK, 0, 0.6, -1.9), ...cab(-0.85, 0.55, 0.25, 1.1, 1.6), B(1.1, 0.5, 1.5, YEL, 0.7, 1.2, -0.8), Y(0.08, 0.7, GR, 0.9, 1.7, -1.1), ...[-1, 1].flatMap((q) => Array.from({ length: 7 }, (_, i) => B(0.03, 0.5, 0.08, DK, q * 1.36, 0.6, -1.6 + i * 0.2))), ...[-1.3, -0.2].map((z) => Y(0.024, 0.8, GR, 1.25, 1.3, z, 0, 0, 0, 6)), Y(0.024, 1.4, GR, 1.25, 1.7, -0.75, Math.PI / 2, 0, 0, 6), B(0.5, 0.06, 1.6, DK, 1.0, 1.47, -0.8), B(0.9, 0.5, 0.04, DK, 0.7, 0.6, 1.02), B(0.08, 0.3, 0.3, 0xfff1c8, 0.2, 1.05, 1)])), this.tur);
        this.L1 = 5.4; this.L2 = 4.9;
        this.boom = world(join([B(0.5, 0.75, 5.4, YEL, 0, 0, 0), B(0.54, 0.3, 2, DK, 0, 0.1, -0.4)])); this.stick = world(join([B(0.4, 0.5, 4.9, YEL, 0, 0, 0), Y(0.3, 0.6, DK, 0, 0, -2.4, 0, 0, Math.PI / 2)]));
        this.cyl = world(join([Y(0.13, 1, DK, 0, 0, -0.2, Math.PI / 2), Y(0.07, 1, ST, 0, 0, 0.2, Math.PI / 2)])); this.cyl2 = world(this.cyl.geometry);
        this.bucket = world(join([B(1.6, 1.2, 0.16, DK, 0, 0, -0.55), B(1.6, 0.16, 1.3, DK, 0, -0.55, 0), B(0.12, 1.1, 1.2, GR, -0.78, -0.05, 0), B(0.12, 1.1, 1.2, GR, 0.78, -0.05, 0), ...[-0.6, -0.2, 0.2, 0.6].map((x) => B(0.18, 0.14, 0.5, ST, x, -0.55, 0.8))]));
      } else {
        roof(1.1, 0.6, 0.6, 1.1, 1.6, this.tur); mesh(mirror(join([B(2.9, 1.0, 3.6, RED, 0, 0.6, -0.7), B(3.1, 1.3, 1.1, DK, 0, 0.8, -2.6), ...cab(-1.1, 0.6, 0.6, 1.1, 1.6), Y(0.45, 1.6, GR, 0.4, 1.4, -0.6, 0, 0, Math.PI / 2), Y(0.45, 1.6, GR, 0.4, 1.4, -1.6, 0, 0, Math.PI / 2)])), this.tur);
        const g = [], n = 11, len = 15.6; for (const [x, y] of [[-0.45, -0.4], [0.45, -0.4], [-0.45, 0.4], [0.45, 0.4]]) g.push(B(0.13, 0.13, len, RED, x, y, 0));
        for (let i = 0; i < n; i++) { const z = -len / 2 + (i + 0.5) * (len / n), s = i % 2 ? 1 : -1; for (const x of [-0.45, 0.45]) g.push(B(0.07, 1.1, 0.07, W, x, 0, z, s * 0.95)); for (const y of [-0.4, 0.4]) g.push(B(1.1, 0.07, 0.07, W, 0, y, z, 0, s * 0.8)); }
        g.push(Y(0.4, 0.3, DK, 0, -0.1, len / 2, 0, 0, Math.PI / 2)); this.boom = world(join(g)); this.blen = len;
        this.cable = world(join([Y(0.05, 1, 0x1a1c1d, 0, 0, 0, Math.PI / 2, 0, 0, 6)])); this.stay = world(this.cable.geometry);
        const bg = new THREE.SphereGeometry(0.95, 20, 14); this.ball = world(join([paint(bg, 0x3a3d3f, 0, 0, 0), Y(0.22, 0.4, GR, 0, 1.0, 0)]));
      }
    }
    this.v = Array.from({ length: 5 }, () => new THREE.Vector3()); this.d = new THREE.Object3D();
  }
  update(t) {
    const m = this.m, o = m.tr.at(t), R = this.root; R.position.set(o[0], o[1], o[2]); R.quaternion.set(o[3], o[4], o[5], o[6]);
    const d = this.d; let n = 0;
    for (const s of [0, 1]) for (let i = 0; i < this.links; i++) {
      let u = (((i / this.links) * this.per + m.track[s]) % this.per + this.per) % this.per; const L = this.L, r = this.R, a = Math.PI * r; let y, z, rx;
      if (u < L) { y = r; z = -L / 2 + u; rx = 0; } else if (u < L + a) { const k = (u - L) / r; y = r * Math.cos(k); z = L / 2 + r * Math.sin(k); rx = k; } else if (u < 2 * L + a) { y = -r; z = L / 2 - (u - L - a); rx = 0; } else { const k = (u - 2 * L - a) / r; y = -r * Math.cos(k); z = -L / 2 - r * Math.sin(k); rx = k; }
      d.position.set((s ? 1 : -1) * -(m.hx - 0.05), y - 0.65, z); d.rotation.set(rx, 0, 0); d.updateMatrix(); this.tracks.setMatrixAt(n++, d.matrix);
    }
    this.tracks.instanceMatrix.needsUpdate = true;
    if (this.blade) { this.blade.position.set(0, -0.1 + m.bladeUp, 3.15); this.blade.rotation.x = -m.bladeUp * 0.35; return; }
    const tw = m.turretP + (m.turret - m.turretP) * t, q = new THREE.Quaternion(o[3], o[4], o[5], o[6]), f = new THREE.Vector3(0, 0, 1).applyQuaternion(q); this.tur.rotation.y = tw - Math.atan2(f.x, f.z);
    R.updateMatrixWorld(true);
    const [a, b, c, e, g] = this.v, side = Math.sin(tw), cs = Math.cos(tw);
    if (m.type === 'excavator') {
      this.tur.localToWorld(a.set(-0.18, 1.0, 0.9)); const T = m.toolTr.at(t); b.set(T[0], T[1], T[2]); this.bucket.position.copy(b); this.bucket.quaternion.set(T[3], T[4], T[5], T[6]);
      b.x -= side * 0.4; b.z -= cs * 0.4; b.y += 0.5;
      const D = Math.min(a.distanceTo(b), this.L1 + this.L2 - 0.05), A = Math.acos(Math.max(-1, Math.min(1, (this.L1 ** 2 + D * D - this.L2 ** 2) / (2 * this.L1 * D)))), el = Math.atan2(b.y - a.y, Math.hypot(b.x - a.x, b.z - a.z)) + A;
      c.set(a.x + side * Math.cos(el) * this.L1, a.y + Math.sin(el) * this.L1, a.z + cs * Math.cos(el) * this.L1);
      between(this.boom, a, c, this.L1); between(this.stick, c, b, this.L2);
      this.tur.localToWorld(e.set(-0.18, 0.5, 1.4)); g.copy(a).lerp(c, 0.55); between(this.cyl, e, g, 1.4); e.copy(a).lerp(c, 0.6); e.y += 0.5; g.copy(c).lerp(b, 0.12); g.y += 0.3; between(this.cyl2, e, g, 1.4);
    } else {
      this.tur.localToWorld(a.set(0, 1.0, 1.0)); const u = new THREE.Vector3(0, 1, 0).applyQuaternion(q); b.set(o[0] + u.x * 5 + side * 9, o[1] + 13.6, o[2] + u.z * 5 + cs * 9);
      between(this.boom, a, b, this.blen); const T = m.ball.tr.at(t); this.ball.position.set(T[0], T[1], T[2]); c.copy(this.ball.position); this.ball.lookAt(b); this.ball.rotateX(Math.PI / 2); between(this.cable, b, c, 1);
      this.tur.localToWorld(e.set(0, 1.6, -2.4)); between(this.stay, e, b, 1);
    }
  }
  dispose() { this.scene.remove(this.root); this.extra.forEach((o) => this.scene.remove(o)); }
}

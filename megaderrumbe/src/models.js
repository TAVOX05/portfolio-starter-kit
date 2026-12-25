// Modelos procedurales: maquinaria y mobiliario urbano (geometrías fusionadas con color por vértice).
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';

const C = new THREE.Color(), M = new THREE.Matrix4(), E = new THREE.Euler(), Q = new THREE.Quaternion(), S1 = new THREE.Vector3(1, 1, 1);
function paint(g, color, x, y, z, rx = 0, ry = 0, rz = 0) {
  if (g.index) g = g.toNonIndexed(); g.deleteAttribute('uv'); g.clearGroups(); C.set(color); const n = g.attributes.position.count, a = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) { a[i * 3] = C.r; a[i * 3 + 1] = C.g; a[i * 3 + 2] = C.b; }
  g.setAttribute('color', new THREE.BufferAttribute(a, 3)); return g.applyMatrix4(M.compose(new THREE.Vector3(x, y, z), Q.setFromEuler(E.set(rx, ry, rz)), S1));
}
const B = (w, h, d, c, x, y, z, rx, ry, rz) => paint(w > 0.24 && h > 0.24 && d > 0.24 ? new RoundedBoxGeometry(w, h, d, 1, Math.min(0.07, Math.min(w, h, d) * 0.18)) : new THREE.BoxGeometry(w, h, d), c, x, y, z, rx, ry, rz);
const Y = (r, h, c, x, y, z, rx, ry, rz, n = 12, r2 = r) => paint(new THREE.CylinderGeometry(r2, r, h, n), c, x, y, z, rx, ry, rz);
const I = (r, c, x, y, z, sy = 1) => { const g = new THREE.IcosahedronGeometry(r, 1); g.scale(1, sy, 1); return paint(g, c, x, y, z); };
const join = (l) => mergeGeometries(l);
const YEL = 0xf5b301, DK = 0x24282b, GR = 0x5b6367, GL = 0x16242b, ST = 0x9aa1a3, RED = 0xc8321f, W = 0xf1efe8;

export function propGeos() {
  const wheel = (x, z, r = 0.34) => Y(r, 0.24, 0x101112, x, -0.7 + r, z, 0, 0, Math.PI / 2, 10);
  return {
    car: join([B(1.86, 0.62, 4.1, 0xffffff, 0, -0.12, 0), B(1.6, 0.56, 2.1, 0x18232a, 0, 0.42, -0.2), B(1.52, 0.08, 1.7, 0xffffff, 0, 0.72, -0.25), wheel(-0.85, 1.3), wheel(0.85, 1.3), wheel(-0.85, -1.3), wheel(0.85, -1.3), B(1.5, 0.14, 0.06, 0xfff3cf, 0, 0, 2.05), B(1.5, 0.12, 0.06, 0x8c1010, 0, 0.02, -2.05)]),
    bus: join([B(2.5, 2.5, 10, 0xffffff, 0, 0.15, 0), B(2.54, 0.85, 9, 0x15222a, 0, 0.65, -0.1), B(2.3, 1.1, 0.06, 0x15222a, 0, 0.5, 5), B(2.2, 0.2, 5, 0xdddddd, 0, 1.45, 0), ...[3, -2.9].flatMap((z) => [-1.15, 1.15].map((x) => Y(0.5, 0.3, 0x101112, x, -0.95, z, 0, 0, Math.PI / 2, 12)))]),
    tree: join([Y(0.2, 3.2, 0xd9a07a, 0, -0.8, 0, 0, 0, 0, 7, 0.13), I(1.5, 0xffffff, 0, 1.5, 0, 0.9), I(1.05, 0xdfe8cf, 0.8, 0.95, 0.4), I(0.95, 0xc8d6b8, -0.75, 1.1, -0.45)]),
    lamp: join([Y(0.09, 6.2, 0xffffff, 0, -0.1, 0, 0, 0, 0, 7, 0.06), Y(0.18, 0.5, 0xffffff, 0, -2.95, 0, 0, 0, 0, 8), B(0.09, 0.09, 1.9, 0xffffff, 0, 3, 0.85), B(0.26, 0.12, 0.7, 0xfff0c4, 0, 2.95, 1.7)]),
    hydrant: join([Y(0.19, 0.7, 0xffffff, 0, -0.1, 0), Y(0.21, 0.14, 0xffffff, 0, 0.3, 0, 0, 0, 0, 10, 0.08), Y(0.09, 0.55, 0xffffff, 0, 0.05, 0, 0, 0, Math.PI / 2, 8)]),
    tank: join([Y(1.1, 2.6, 0xffffff, 0, -0.1, 0, 0, 0, 0, 16), Y(1.1, 0.3, 0xffffff, 0, 1.35, 0, 0, 0, 0, 16, 0.4), B(2.24, 0.5, 0.02, 0x222222, 0, 0.1, 1.09), Y(1.13, 0.34, 0xc8321f, 0, -0.5, 0, 0, 0, 0, 16)]),
    barrel: join([Y(0.35, 1, 0xffffff, 0, 0, 0, 0, 0, 0, 12), Y(0.37, 0.06, 0xbbbbbb, 0, 0.17, 0), Y(0.37, 0.06, 0xbbbbbb, 0, -0.17, 0)]),
  };
}

const between = (o, a, b, len) => { o.position.copy(a).add(b).multiplyScalar(0.5); o.scale.z = a.distanceTo(b) / len; o.lookAt(b); };

export class MachineView {
  constructor(m, scene, mat, trackMat) {
    this.m = m; this.root = new THREE.Group(); scene.add(this.root); this.scene = scene; this.extra = [];
    const mesh = (g, parent = this.root) => { const o = new THREE.Mesh(g, mat); o.castShadow = true; o.receiveShadow = true; parent.add(o); return o; };
    const world = (g) => { const o = mesh(g, scene); this.extra.push(o); return o; };
    const hz = m.hz, hx = m.hx; this.L = hz * 2 - 0.2; this.R = 0.52; this.per = this.L * 2 + Math.PI * 2 * this.R; this.links = 30;
    this.tracks = new THREE.InstancedMesh(new THREE.BoxGeometry(0.62, 0.1, this.per / this.links * 0.8), trackMat, this.links * 2); this.tracks.castShadow = true; this.tracks.frustumCulled = false; this.root.add(this.tracks);
    const und = [-1, 1].flatMap((s) => [B(0.42, 0.72, this.L, DK, s * (hx - 0.05), -0.65, 0), Y(0.42, 0.5, GR, s * (hx - 0.05), -0.65, this.L / 2, 0, 0, Math.PI / 2), Y(0.42, 0.5, GR, s * (hx - 0.05), -0.65, -this.L / 2, 0, 0, Math.PI / 2), ...[-0.3, 0, 0.3].map((k) => Y(0.2, 0.56, ST, s * (hx - 0.05), -0.85, k * this.L, 0, 0, Math.PI / 2, 8))]);
    und.push(B(hx * 2 - 0.9, 0.5, this.L * 0.8, GR, 0, -0.5, 0));
    const cab = (x, y, z, w = 1.3, d = 1.5) => [B(w, 1.5, d, GL, x, y + 0.75, z), B(w + 0.14, 0.12, d + 0.2, YEL, x, y + 1.54, z), ...[[1, 1], [1, -1], [-1, 1], [-1, -1]].map(([a, b]) => B(0.1, 1.5, 0.1, YEL, x + (a * w) / 2, y + 0.75, z + (b * d) / 2)), Y(0.09, 0.16, 0xff7a00, x, y + 1.7, z - d * 0.3)];
    if (m.type === 'dozer') {
      mesh(join([...und, B(2.2, 1.0, 2.5, YEL, 0, 0.25, 1.0), B(1.7, 0.7, 0.08, DK, 0, 0.25, 2.27), B(2.1, 0.12, 2.3, DK, 0, 0.8, 1.0), ...cab(0, 0.55, -0.9, 1.7, 1.7), Y(0.09, 1.1, DK, 0.75, 1.3, 1.3), B(2.4, 0.8, 0.9, YEL, 0, 0.1, -1.9), B(0.3, 1.2, 0.3, GR, -0.5, -0.1, -2.7, 0.3), B(0.3, 1.2, 0.3, GR, 0.5, -0.1, -2.7, 0.3), ...[-1, 1].flatMap((s) => [B(0.08, 0.35, 0.35, 0xfff1c8, s * 0.8, 1.05, 2.1), B(0.62, 0.08, this.L + 0.6, YEL, s * (hx - 0.05), 0, 0)])]));
      const bl = [B(4.3, 1.45, 0.2, YEL, 0, 0, 0), B(4.3, 0.22, 0.34, ST, 0, -0.78, 0.12), B(4.3, 0.16, 0.36, YEL, 0, 0.72, 0.1), B(0.16, 1.6, 0.5, YEL, -2.15, 0, 0.1), B(0.16, 1.6, 0.5, YEL, 2.15, 0, 0.1)];
      for (let i = 0; i < 6; i++) bl.push(B(0.34, 1.0, 0.03, DK, -1.8 + i * 0.72, 0.02, 0.115, 0, 0, 0.5));
      for (const s of [-1, 1]) bl.push(B(0.24, 0.24, 2.9, DK, s * 1.25, -0.2, -1.55), Y(0.09, 1.7, ST, s * 0.75, 0.45, -0.85, Math.PI / 2 - 0.3));
      this.blade = mesh(join(bl)); 
    } else {
      mesh(join([...und, Y(1.0, 0.3, DK, 0, -0.1, 0)]));
      this.tur = new THREE.Group(); this.root.add(this.tur);
      if (m.type === 'excavator') {
        mesh(join([B(2.7, 0.9, 3.0, YEL, 0, 0.55, -0.5), B(2.7, 1.0, 0.9, DK, 0, 0.6, -1.9), ...cab(-0.75, 0.55, 0.25, 1.1, 1.6), B(1.1, 0.5, 1.5, YEL, 0.7, 1.2, -0.8), Y(0.08, 0.7, DK, 0.9, 1.7, -1.1), B(0.9, 0.5, 0.04, DK, 0.7, 0.6, 1.02), B(0.08, 0.3, 0.3, 0xfff1c8, 0.2, 1.05, 1)]), this.tur);
        this.L1 = 5.4; this.L2 = 4.9;
        this.boom = world(join([B(0.5, 0.75, 5.4, YEL, 0, 0, 0), B(0.54, 0.3, 2, DK, 0, 0.1, -0.4)])); this.stick = world(join([B(0.4, 0.5, 4.9, YEL, 0, 0, 0), Y(0.3, 0.6, DK, 0, 0, -2.4, 0, 0, Math.PI / 2)]));
        this.cyl = world(join([Y(0.13, 1, DK, 0, 0, -0.2, Math.PI / 2), Y(0.07, 1, ST, 0, 0, 0.2, Math.PI / 2)])); this.cyl2 = world(this.cyl.geometry);
        this.bucket = world(join([B(1.6, 1.2, 0.16, DK, 0, 0, -0.55), B(1.6, 0.16, 1.3, DK, 0, -0.55, 0), B(0.12, 1.1, 1.2, GR, -0.78, -0.05, 0), B(0.12, 1.1, 1.2, GR, 0.78, -0.05, 0), ...[-0.6, -0.2, 0.2, 0.6].map((x) => B(0.18, 0.14, 0.5, ST, x, -0.55, 0.8))]));
      } else {
        mesh(join([B(2.9, 1.0, 3.6, RED, 0, 0.6, -0.7), B(3.1, 1.3, 1.1, DK, 0, 0.8, -2.6), ...cab(-0.9, 0.6, 0.6, 1.1, 1.6), Y(0.45, 1.6, GR, 0.4, 1.4, -0.6, 0, 0, Math.PI / 2), Y(0.45, 1.6, GR, 0.4, 1.4, -1.6, 0, 0, Math.PI / 2)]), this.tur);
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
      this.tur.localToWorld(a.set(0.05, 1.0, 0.9)); const T = m.toolTr.at(t); b.set(T[0], T[1], T[2]); this.bucket.position.copy(b); this.bucket.quaternion.set(T[3], T[4], T[5], T[6]);
      b.x -= side * 0.4; b.z -= cs * 0.4; b.y += 0.5;
      const D = Math.min(a.distanceTo(b), this.L1 + this.L2 - 0.05), A = Math.acos(Math.max(-1, Math.min(1, (this.L1 ** 2 + D * D - this.L2 ** 2) / (2 * this.L1 * D)))), el = Math.atan2(b.y - a.y, Math.hypot(b.x - a.x, b.z - a.z)) + A;
      c.set(a.x + side * Math.cos(el) * this.L1, a.y + Math.sin(el) * this.L1, a.z + cs * Math.cos(el) * this.L1);
      between(this.boom, a, c, this.L1); between(this.stick, c, b, this.L2);
      this.tur.localToWorld(e.set(0.05, 0.5, 1.4)); g.copy(a).lerp(c, 0.55); between(this.cyl, e, g, 1.4); e.copy(a).lerp(c, 0.6); e.y += 0.5; g.copy(c).lerp(b, 0.12); g.y += 0.3; between(this.cyl2, e, g, 1.4);
    } else {
      this.tur.localToWorld(a.set(0, 1.0, 1.0)); const u = new THREE.Vector3(0, 1, 0).applyQuaternion(q); b.set(o[0] + u.x * 5 + side * 9, o[1] + 13.6, o[2] + u.z * 5 + cs * 9);
      between(this.boom, a, b, this.blen); const T = m.ball.tr.at(t); this.ball.position.set(T[0], T[1], T[2]); c.copy(this.ball.position); this.ball.lookAt(b); this.ball.rotateX(Math.PI / 2); between(this.cable, b, c, 1);
      this.tur.localToWorld(e.set(0, 1.6, -2.4)); between(this.stay, e, b, 1);
    }
  }
  dispose() { this.scene.remove(this.root); this.extra.forEach((o) => this.scene.remove(o)); }
}

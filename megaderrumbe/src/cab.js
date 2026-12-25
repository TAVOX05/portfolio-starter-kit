// Interior de la cabina: consola, palancas que se inclinan, monitor en vivo y parabrisas que se estrella.
import * as THREE from 'three';
import { B, Y, join, DK, GR, ST, RED, W } from './models.js';
import { clamp } from './util.js';

export const EYE = { dozer: [0, 1.42, -1.0], excavator: [0.85, 1.42, 0.02], crane: [1.1, 1.47, 0.42] };
const LEAN = -0.62, TILT = 0.46, BLK = 0x101112, YEL = 0xe3a511;
const cap = (r, h, c, x, y, z, rx) => { const g = new THREE.CapsuleGeometry(r, h, 5, 12); return paintAs(g, c, x, y, z, rx); };
const paintAs = (g, c, x, y, z, rx = 0) => { if (g.index) g = g.toNonIndexed(); g.deleteAttribute('uv'); const n = g.attributes.position.count, C = new THREE.Color(c), a = new Float32Array(n * 3), b = new Float32Array(n * 2); for (let i = 0; i < n; i++) { a.set([C.r, C.g, C.b], i * 3); b.set([0.6, 0.1], i * 2); } g.setAttribute('color', new THREE.BufferAttribute(a, 3)); g.setAttribute('aPBR', new THREE.BufferAttribute(b, 2)); return g.rotateX(rx).translate(x, y, z); };

export class CabView {
  constructor(m, mv, levers, view) {
    this.m = m; this.mv = mv; this.lv = levers; this.view = view; this.g = new THREE.Group(); this.parent = mv.tur || mv.root; this.eye = new THREE.Vector3(...EYE[m.type]); this.g.position.copy(this.eye); this.parent.add(this.g); mv.roof.visible = false; this.frame = new THREE.Group(); this.frame.position.copy(this.eye); this.parent.add(this.frame);
    this.mat = view.q.simple ? new THREE.MeshLambertMaterial({ vertexColors: true }) : new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.5, metalness: 0.12 });
    this.cv = document.createElement('canvas'); this.cv.width = 256; this.cv.height = 160; this.x = this.cv.getContext('2d'); this.tex = new THREE.CanvasTexture(this.cv); this.tex.colorSpace = THREE.SRGBColorSpace;
    this.scr = new THREE.MeshBasicMaterial({ map: this.tex, fog: false }); this.tt = 0; this.follow = 0; this.crackN = 0; this.tilt = new THREE.Quaternion(); this.v = new THREE.Vector3();
    const c = (this.cc = document.createElement('canvas')); c.width = 512; c.height = 256; this.ct = new THREE.CanvasTexture(c); this.cm = new THREE.MeshBasicMaterial({ map: this.ct, transparent: true, depthWrite: false, fog: false, opacity: 0.8, side: THREE.DoubleSide });
    const w = m.type === 'dozer' ? 0.85 : 0.55, z0 = { dozer: 0.1, excavator: 0.23, crane: 0.18 }[m.type], d = m.type === 'dozer' ? 0.85 : 0.8, h = 0.6, bar = (x, y, z, a, b, c) => B(a, b, c, YEL, x, y, z); // marco del tragaluz
    const fr = new THREE.Mesh(join([bar(0, h, z0 + d, w * 2, 0.09, 0.09), bar(0, h, z0 - d * 0.35, w * 2, 0.07, 0.07), bar(w, h, z0, 0.07, 0.07, d * 2), bar(-w, h, z0, 0.07, 0.07, d * 2)]), view.pmat); fr.receiveShadow = true; this.frame.add(fr);
    this.build();
  }
  build() {
    const cam = this.view.cam, H = innerHeight, S = Math.min(innerWidth, H) / 390, ty = Math.tan((cam.fov * Math.PI) / 360), tx = ty * cam.aspect, d = clamp(H / (2 * ty * 700 * S), 0.4, 0.82); this.w0 = innerWidth; this.h0 = H;
    for (const o of [...this.g.children]) { this.g.remove(o); o.traverse((q) => q.geometry && q.geometry.dispose()); }
    const k = this.k = (d / 0.43) * (H / (2 * ty * d * 700 * S)), add = (geo, mat = this.mat, p = this.g) => { const o = new THREE.Mesh(geo, mat); o.frustumCulled = false; p.add(o); return o; }, P = (nx, ny, q = d) => new THREE.Vector3(-nx * tx * q, ny * ty * q, q), L = 0.135 * k;
    this.sticks = this.lv.L.map((l) => {
      const g = new THREE.Group(), G = l.d.grip, at = P(l.d.nx, l.d.ny), pv = at.clone().sub(new THREE.Vector3(0, L * Math.cos(LEAN), L * Math.sin(LEAN))); g.position.copy(pv); g.scale.setScalar(k); this.g.add(g);
      const n = 0.135, parts = [Y(0.0065, n, ST, 0, n / 2, 0), Y(0.03, 0.02, BLK, 0, 0.008, 0, 0, 0, 0, 16, 0.025), Y(0.025, 0.014, BLK, 0, 0.023, 0, 0, 0, 0, 16, 0.018), Y(0.018, 0.012, BLK, 0, 0.035, 0, 0, 0, 0, 16, 0.011)];
      if (G === 'track') parts.push(cap(0.0155, 0.05, BLK, 0, n, 0), ...[-0.018, 0.018].map((q) => Y(0.0163, 0.003, GR, 0, n + q, 0, 0, 0, 0, 16)), Y(0.0125, 0.005, YEL, 0, n + 0.0405, 0, 0, 0, 0, 16));
      if (G === 'stick') parts.push(cap(0.017, 0.055, BLK, 0, n - 0.012, 0, -0.12), B(0.043, 0.026, 0.04, DK, 0, n + 0.032, -0.004, -0.35), Y(0.0065, 0.008, RED, -0.009, n + 0.047, -0.012, -0.35), Y(0.0065, 0.008, YEL, 0.009, n + 0.047, -0.012, -0.35), B(0.012, 0.022, 0.01, GR, 0, n + 0.006, 0.02));
      if (G === 'tee') parts.push(cap(0.0165, 0.058, m_color(l.d.id), 0, n, 0).applyMatrix4(turnZ(n)), Y(0.011, 0.022, GR, 0, n - 0.012, 0));
      if (G === 'turbo') parts.push(paintAs(new THREE.SphereGeometry(0.026, 18, 14), RED, 0, n, 0), Y(0.0275, 0.005, W, 0, n, 0, 0, 0, 0, 18), Y(0.012, 0.02, GR, 0, n - 0.026, 0));
      add(join(parts), this.mat, g); g.userData = { l, tip: new THREE.Vector3(0, n + 0.005, 0) }; return g;
    });
    // consolas: una por palanca o por par
    const con = [], box = (x, y, z, w) => { const q = LEAN * 0.55, s = k; con.push(B(w, 0.13 * s, 0.17 * s, DK, x, y - 0.068 * s, z, q), B(w - 0.012 * s, 0.006 * s, 0.158 * s, GR, x, y - 0.002 * s, z, q)); for (const a of [-1, 1]) for (const b of [-1, 1]) con.push(Y(0.0035 * s, 0.004 * s, ST, x + a * (w / 2 - 0.013 * s), y + 0.002 * s - b * 0.066 * s * Math.sin(q), z + b * 0.066 * s, q, 0, 0, 6)); };
    let pr = null; for (const g of this.sticks) { const p = g.position, l = g.userData.l.d; if (l.pair) { if (!pr) pr = p.clone(); else box((pr.x + p.x) / 2, p.y, p.z, Math.abs(pr.x - p.x) + 0.095 * k); } else box(p.x, p.y, p.z, (l.xy ? 0.125 : 0.1) * k); }
    const mx = this.m.type === 'dozer' ? 0 : 0.34, mp = P(mx, -0.7, d * 1.12), s = k * 1.12; con.push(B(0.155 * s, 0.1 * s, 0.022 * s, BLK, mp.x, mp.y, mp.z + 0.012 * s, 0.32), B(0.025 * s, 0.14 * s, 0.02 * s, GR, mp.x, mp.y - 0.08 * s, mp.z + 0.04 * s));
    con.push(B(2.2, 0.05, 0.5, DK, 0, -0.62, 0.45)); add(join(con));
    const sc = add(new THREE.PlaneGeometry(0.137 * s, 0.0856 * s).rotateY(Math.PI), this.scr); sc.position.copy(mp); sc.rotation.x = 0.32; sc.position.z -= 0.0005; sc.position.y += 0.0005;
    this.glass = add(new THREE.PlaneGeometry(1.75, 1.05).rotateY(Math.PI), this.cm); this.glass.position.set(0, 0.12, 0.9); this.glass.renderOrder = 7; this.glass.visible = this.crackN > 0;
  }
  crack(n) { // cada golpe fuerte deja una estrella en el parabrisas
    if (n < 3 || this.crackN > 9) return; const x = this.cc.getContext('2d'), R = Math.random, cx = 40 + R() * 432, cy = 24 + R() * 150, r = 34 + Math.min(80, n * 5); x.lineCap = 'round'; const A = 8 + ((R() * 5) | 0), pts = [];
    for (let i = 0; i < A; i++) { let a = (i / A) * 6.283 + R() * 0.35, px = cx, py = cy; const ln = r * (0.45 + R() * 0.75), P = [[cx, cy]]; for (let j = 1; j <= 5; j++) { a += (R() - 0.5) * 0.3; px += (Math.cos(a) * ln) / 5; py += (Math.sin(a) * ln) / 5; P.push([px, py]); } pts.push(P); for (const [w, c] of [[2.2, 'rgba(20,26,30,.55)'], [0.9, 'rgba(235,244,248,.95)']]) { x.strokeStyle = c; x.lineWidth = w; x.beginPath(); P.forEach(([u, v], j) => (j ? x.lineTo(u, v) : x.moveTo(u, v))); x.stroke(); } }
    x.lineWidth = 0.8; x.strokeStyle = 'rgba(235,244,248,.7)'; for (const j of [1, 2, 3]) for (let i = 0; i < A; i++) if (R() < 0.75) { x.beginPath(); x.moveTo(...pts[i][j]); x.lineTo(...pts[(i + 1) % A][j]); x.stroke(); }
    const g = x.createRadialGradient(cx, cy, 0, cx, cy, r * 0.3); g.addColorStop(0, 'rgba(240,246,250,.6)'); g.addColorStop(1, 'rgba(240,246,250,0)'); x.fillStyle = g; x.beginPath(); x.arc(cx, cy, r * 0.3, 0, 7); x.fill(); this.ct.needsUpdate = true; this.crackN++; if (this.glass) this.glass.visible = true;
  }
  screen(st) {
    const x = this.x, m = this.m, bar = (y, t, v, c) => { x.fillStyle = '#7d978a'; x.fillText(t, 14, y); x.fillStyle = '#22332b'; x.fillRect(120, y - 13, 122, 13); x.fillStyle = c; x.fillRect(120, y - 13, 122 * clamp(v, 0, 1), 13); }, h = m.hp / m.maxHp;
    x.fillStyle = '#0c1511'; x.fillRect(0, 0, 256, 160); x.font = '900 40px "Big Shoulders Display",Impact,sans-serif'; x.fillStyle = '#ffc400'; x.fillText(String(Math.abs(Math.round(m.speed * 3.6))), 14, 44); const w = x.measureText(String(Math.abs(Math.round(m.speed * 3.6)))).width; x.font = '700 16px system-ui,sans-serif'; x.fillStyle = '#c9d8c6'; x.fillText('km/h', 20 + w, 44);
    x.textAlign = 'right'; x.fillText(st, 242, 44); x.textAlign = 'left'; x.font = '700 15px system-ui,sans-serif'; bar(80, 'Blindaje', h, h < 0.35 ? '#ff5b4a' : '#7fd18b');
    if (m.type === 'dozer') { bar(108, 'Turbo', m.fuel, m.turbo ? '#ff8a3a' : '#ffc400'); bar(136, 'Hoja', m.bladeUp / 1.5, '#9fc4e8'); }
    if (m.type === 'excavator') { bar(108, 'Pluma', (m.boom + 0.24) / 1.49, '#ffc400'); bar(136, 'Alcance', (m.ext - 0.45) / 0.55, '#9fc4e8'); }
    if (m.type === 'crane') { bar(108, 'Cable', (m.rope - 4) / 9.4, '#9fc4e8'); bar(136, 'Tensión', m.charge, '#ff8a3a'); }
    this.tex.needsUpdate = true;
  }
  // coloca cámara y palancas; devuelve hacia dónde mira el operador
  update(dt, t, look, free, st) {
    const cam = this.view.cam, m = this.m; if (innerWidth !== this.w0 || innerHeight !== this.h0) this.build();
    this.parent.updateWorldMatrix(true, false); const M = this.parent.matrixWorld; cam.position.copy(this.eye).applyMatrix4(M);
    // el rumbo es rígido; el cabeceo del terreno se suaviza para no marear
    const q = (this.q ||= new THREE.Quaternion()).setFromRotationMatrix(M), f = this.v.set(0, 0, 1).applyQuaternion(q), yaw = Math.atan2(f.x, f.z), qy = (this.qy ||= new THREE.Quaternion()).setFromAxisAngle(UP, yaw), qi = (this.qi ||= new THREE.Quaternion()).copy(qy).invert().multiply(q); this.tilt.slerp(qi, 1 - Math.exp(-dt * 9));
    let want = 0; if (m.type === 'excavator' && !free) { const o = m.toolTr.at(t), e = Math.atan2(o[1] + 0.6 - cam.position.y, Math.hypot(o[0] - cam.position.x, o[2] - cam.position.z)); want = clamp(e - 0.3, 0, 0.62); } this.follow += (want - this.follow) * (1 - Math.exp(-dt * 7));
    const ly = free ? look.yaw - yaw : look.yaw, lp = look.pitch + (free ? 0 : this.follow);
    cam.quaternion.copy(qy).multiply(this.tilt).multiply(QA.setFromAxisAngle(UP, ly)).multiply(QA.setFromAxisAngle(RT, -lp)).multiply(QA.setFromAxisAngle(UP, Math.PI));
    // la consola acompaña la vista en elevación: los mandos no se salen de la pantalla
    this.g.quaternion.copy(qi.copy(q).invert()).multiply(qy).multiply(this.tilt).multiply(QA.setFromAxisAngle(RT, -this.follow)); this.glass.material.opacity = clamp(1.25 - m.hp / m.maxHp, 0, 0.9);
    for (const s of this.sticks) { const l = s.userData.l; s.rotation.set(LEAN + l.y * TILT, 0, l.x * TILT); }
    this.g.updateMatrixWorld(true); cam.updateMatrixWorld(); for (const s of this.sticks) { const l = s.userData.l, p = this.v.copy(s.userData.tip).applyMatrix4(s.matrixWorld).project(cam); l.px = p.z > 1 ? -999 : ((p.x + 1) / 2) * innerWidth; l.py = ((1 - p.y) / 2) * innerHeight; }
    this.tt -= dt; if (this.tt <= 0) { this.tt = 0.16; this.screen(st); } this.scr.color.setScalar(this.view.tod.night > 0.5 ? 0.45 : 1.3); this.mat.emissive.setScalar(this.view.tod.night > 0.5 ? 0.018 : 0); return yaw + ly;
  }
  dispose() { this.mv.roof.visible = true; this.parent.remove(this.g, this.frame); this.frame.traverse((o) => o.geometry && o.geometry.dispose()); this.g.traverse((o) => o.geometry && o.geometry.dispose()); for (const o of [this.tex, this.ct, this.mat, this.scr, this.cm]) o.dispose(); }
}
const UP = new THREE.Vector3(0, 1, 0), RT = new THREE.Vector3(1, 0, 0), QA = new THREE.Quaternion();
const m_color = (id) => (id === 'ball' ? RED : YEL), turnZ = (n) => new THREE.Matrix4().makeTranslation(0, n, 0).multiply(new THREE.Matrix4().makeRotationZ(Math.PI / 2)).multiply(new THREE.Matrix4().makeTranslation(0, -n, 0));

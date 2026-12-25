import * as THREE from 'three';
import { HOLE, HOLE_DECL, cityMaterial, noiseTexture, boxGeo, pieceGeo, Pool } from './shade.js';
import { propGeos, MachineView } from './models.js';
import { PIECES } from './patterns.js';
import { STYLE, MAT } from './buildings.js';
import { PITCH, BLOCK, STREET } from './city.js';
import { rng, compose, clamp, lerp } from './util.js';

export const QUAL = {
  baja: { px: 0.8, shadow: 0, shards: 180, parts: 260, chips: 120, hull: false, simple: true, iters: 3, chunks: 110 },
  media: { px: 1.1, shadow: 1024, shards: 320, parts: 480, chips: 240, hull: false, simple: false, iters: 4, chunks: 170 },
  alta: { px: 1.6, shadow: 2048, shards: 560, parts: 800, chips: 420, hull: true, simple: false, iters: 4, chunks: 260 },
};
const TOD = {
  dia: { sun: [0.55, 0.8, 0.35], sc: 0xfff1d8, si: 3.1, hs: 0xbfd9ee, hg: 0x8a8274, hi: 1.15, fog: 0xc4d5dd, far: 300, top: 0x3f7fb8, hor: 0xd3e2e6, night: 0, ex: 0.95 },
  tarde: { sun: [0.78, 0.36, 0.42], sc: 0xffbd7a, si: 3.6, hs: 0xa9b9d6, hg: 0x7d6a58, hi: 0.95, fog: 0xe0b48e, far: 280, top: 0x3d6296, hor: 0xf6bf86, night: 0.12, ex: 1.0 },
  niebla: { sun: [0.4, 0.7, -0.5], sc: 0xe9eef0, si: 1.5, hs: 0xd5dee2, hg: 0x8c8e8b, hi: 1.7, fog: 0xc3cccd, far: 135, top: 0xb4c0c4, hor: 0xccd4d4, night: 0.25, ex: 0.95 },
  noche: { sun: [-0.45, 0.75, 0.4], sc: 0x9db8ff, si: 2.4, hs: 0x7d94c8, hg: 0x3c3f4c, hi: 1.9, fog: 0x1c2740, far: 230, top: 0x0a1226, hor: 0x33415f, night: 1, ex: 1.15 },
};
const col = new THREE.Color(), m4 = new THREE.Matrix4();

class Particles {
  constructor(cap, scene, noise) {
    this.cap = cap; this.p = []; const g = new THREE.BufferGeometry();
    this.pos = new THREE.BufferAttribute(new Float32Array(cap * 3), 3).setUsage(THREE.DynamicDrawUsage); this.c = new THREE.BufferAttribute(new Float32Array(cap * 4), 4).setUsage(THREE.DynamicDrawUsage); this.s = new THREE.BufferAttribute(new Float32Array(cap * 2), 2).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('position', this.pos); g.setAttribute('aC', this.c); g.setAttribute('aS', this.s);
    this.u = { uN: { value: noise }, uK: { value: 600 }, uFog: { value: new THREE.Color() }, uFar: { value: 300 }, uL: { value: new THREE.Color(1, 1, 1) } };
    this.mesh = new THREE.Points(g, new THREE.ShaderMaterial({ uniforms: this.u, transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor,
      vertexShader: `attribute vec4 aC; attribute vec2 aS; varying vec4 vC; varying float vR; varying float vF; uniform float uK; uniform float uFar; void main(){ vec4 mv = modelViewMatrix*vec4(position,1.); gl_Position = projectionMatrix*mv; gl_PointSize = min(aS.x*uK/max(.5,-mv.z), 900.); vC=aC; vR=aS.y; vF=clamp((-mv.z-30.)/uFar,0.,1.); vC.a*=smoothstep(1.5,7.,-mv.z); }`,
      fragmentShader: `uniform sampler2D uN; uniform vec3 uFog; uniform vec3 uL; varying vec4 vC; varying float vR; varying float vF; void main(){ vec2 p = gl_PointCoord*2.-1.; float d = length(p); if(d>1.) discard; float s=sin(vR),c=cos(vR); vec2 q=mat2(c,-s,s,c)*p; vec4 n=texture2D(uN,q*.22+vR);
        float add = step(1.5, vC.r+vC.g*.0); vec3 k = vC.rgb; float a;
        if (add>.5) { a = smoothstep(1.,.0,d+(n.r-.5)*.7); a*=a*vC.a; k = (k-1.)*1.5; gl_FragColor = vec4(k, 1.); }
        else { a = smoothstep(1.,.25,d+(n.r-.5)*1.1)*vC.a; k *= uL*(.78+.42*n.g - p.y*.16); k = mix(k,uFog,vF*.7); gl_FragColor = vec4(k, 1.); }
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
        gl_FragColor = vec4(gl_FragColor.rgb*a, a*(1.-add*.72));
      }` })); this.mesh.frustumCulled = false; this.mesh.renderOrder = 5; scene.add(this.mesh);
  }
  add(o) { if (this.p.length >= this.cap) this.p.splice((Math.random() * this.cap * 0.3) | 0, 1); o.age = 0; o.rot = Math.random() * 6; o.vr = (Math.random() - 0.5) * 0.7; this.p.push(o); }
  update(dt) {
    const P = this.pos.array, C = this.c.array, S = this.s.array; let n = 0;
    for (let i = 0; i < this.p.length; i++) {
      const o = this.p[i]; o.age += dt; if (o.age >= o.life) { this.p[i--] = this.p[this.p.length - 1]; this.p.pop(); continue; }
      const k = Math.exp(-o.drag * dt); o.vx *= k; o.vy = o.vy * k + (o.g || 0) * dt; o.vz *= k; o.x += o.vx * dt; o.y += o.vy * dt; o.z += o.vz * dt; if (o.y < 0.2) { o.y = 0.2; o.vy *= -0.2; } o.rot += o.vr * dt;
      const t = o.age / o.life, a = o.a * Math.min(1, t * 9) * (1 - t) ** 1.2; P[n * 3] = o.x; P[n * 3 + 1] = o.y; P[n * 3 + 2] = o.z; C[n * 4] = o.r; C[n * 4 + 1] = o.gg; C[n * 4 + 2] = o.b; C[n * 4 + 3] = a; S[n * 2] = lerp(o.s0, o.s1, 1 - (1 - t) ** 2); S[n * 2 + 1] = o.rot; n++;
    }
    this.mesh.geometry.setDrawRange(0, n); this.pos.needsUpdate = this.c.needsUpdate = this.s.needsUpdate = true;
  }
}

export class View {
  constructor(canvas, q) {
    this.q = QUAL[q]; this.canvas = canvas;
    this.r = new THREE.WebGLRenderer({ canvas, antialias: q !== 'baja', powerPreference: 'high-performance' });
    this.r.toneMapping = THREE.ACESFilmicToneMapping; this.r.shadowMap.enabled = !!this.q.shadow; this.r.shadowMap.type = THREE.PCFShadowMap;
    this.noise = noiseTexture(); this.u = { uNoise: { value: this.noise }, uNight: { value: 0 }, uHole: { value: new THREE.Vector4(0, 0, -1, 0) } };
    this.mat = cityMaterial(this.u, this.q.simple); this.box = boxGeo(); this.pieces = PIECES.map(pieceGeo);
    const Mt = this.q.simple ? THREE.MeshLambertMaterial : THREE.MeshStandardMaterial;
    this.pmat = new Mt({ vertexColors: true, ...(this.q.simple ? {} : { roughness: 0.42, metalness: 0.25 }) }); this.prmat = this.pmat.clone(); this.prmat.onBeforeCompile = (s) => { s.uniforms.uHole = this.u.uHole; s.fragmentShader = s.fragmentShader.replace('#include <common>', HOLE_DECL + '#include <common>').replace('#include <color_fragment>', HOLE + '#include <color_fragment>'); };
    this.tmat = new Mt({ color: 0x1c1e20 }); this.pgeo = propGeos();
    this.cam = new THREE.PerspectiveCamera(58, 1, 0.3, 700); this.scale = 1; this.shake = 0; this.tgt = new THREE.Vector3(); this.yaw = 0; this.pitch = 0.38; this.dist = 15; this.cd = 15; this.resize();
  }
  resize() { const w = innerWidth, h = innerHeight; this.r.setPixelRatio(Math.min(devicePixelRatio || 1, this.q.px) * this.scale); this.r.setSize(w, h, false); this.cam.aspect = w / h; this.cam.fov = w < h ? 75 : 58; this.cam.updateProjectionMatrix(); }
  load(sim, city, tod) {
    if (this.scene) { this.scene.traverse((o) => { if (o.isInstancedMesh) { o.geometry.dispose(); o.dispose(); } }); this.sky?.material.dispose(); this.env?.dispose(); this.groundTex?.dispose(); }
    const S = (this.scene = new THREE.Scene()), T = (this.tod = TOD[tod]); this.sim = sim; this.u.uNight.value = T.night; this.r.toneMappingExposure = T.ex;
    S.fog = new THREE.Fog(T.fog, T.far * 0.16, T.far);
    this.sdir = new THREE.Vector3(...T.sun).normalize(); this.sun = new THREE.DirectionalLight(T.sc, T.si); S.add(this.sun, this.sun.target);
    if (this.q.shadow) { const s = this.sun.shadow; this.sun.castShadow = true; s.mapSize.set(this.q.shadow, this.q.shadow); const c = s.camera; c.left = c.bottom = -58; c.right = c.top = 58; c.near = 10; c.far = 230; s.bias = -0.0006; s.normalBias = 0.06; }
    S.add(new THREE.HemisphereLight(T.hs, T.hg, T.hi));
    this.flash = new THREE.PointLight(0xffa04a, 0, 60, 1.6); S.add(this.flash);
    this._sky(T); this._ground(city, T); this._skyline(T);
    // edificios
    const r = rng(5);
    for (const b of sim.buildings) {
      const g = this.box.clone(), n = b.els.length, info = new THREE.InstancedBufferAttribute(new Float32Array(n * 3), 3); g.setAttribute('aInfo', info);
      const m = new THREE.InstancedMesh(g, this.mat, n); m.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(n * 3), 3); m.castShadow = m.receiveShadow = true;
      const B = new Float32Array(16); compose(B, 0, b.x, 0, b.z, b.q.x, b.q.y, b.q.z, b.q.w, 1, 1, 1);
      b.els.forEach((e, i) => { e.i = i; e.m = new Float32Array(16); compose(e.m, 0, e.x, e.y, e.z, e.q.x, e.q.y, e.q.z, e.q.w, e.w, e.h, e.t); mulTo(m.instanceMatrix.array, i * 16, B, e.m); col.set(e.color); const j = 0.93 + r() * 0.12; e.rgb = [col.r * j, col.g * j, col.b * j]; e.seed = r(); m.instanceColor.setXYZ(i, ...e.rgb); info.setXYZ(i, e.style, e.seed, 0); });
      m.boundingSphere = new THREE.Sphere(new THREE.Vector3(b.x, b.h / 2, b.z), Math.hypot(b.rad, b.h / 2 + 4)); b.mesh = m; b.info = info; S.add(m);
    }
    this.dyn = new Pool(this.box, this.mat, 2600, S); this.sp = this.pieces.map((g) => new Pool(g, this.mat, Math.max(40, this.q.shards >> 1), S));
    this.pp = {}; const cnt = {}; sim.props.forEach((p) => (cnt[p.type] = (cnt[p.type] || 0) + 1)); for (const k in cnt) this.pp[k] = new Pool(this.pgeo[k], this.prmat, cnt[k], S);
    this.fades = []; this.chips = []; this.chipPool = new Pool(this.box, this.mat, this.q.chips, S, false); this.parts = new Particles(this.q.parts, S, this.noise);
    this.parts.u.uFog.value.set(T.fog); this.parts.u.uFar.value = T.far; const lum = T.night > 0.5 ? 0.42 : 1; this.parts.u.uL.value.set(T.sc).lerp(new THREE.Color(1, 1, 1), 0.6).multiplyScalar(lum);
    this.rings = []; this.scorch = []; this.c4 = []; this.emit = []; this.mv = null;
    // baliza de objetivos
    this.marks = [...city.targets.map((b) => [b, 0xffc400]), ...city.protect.map((b) => [b, 0x3fd0ff])].map(([b, c]) => {
      const o = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 1, 4, 1, true), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { c: { value: new THREE.Color(c) }, t: { value: 0 } }, vertexShader: 'varying float y; void main(){ y=position.y+.5; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float t; varying float y; void main(){ float a=pow(1.-y,1.6)*.85*(.75+.25*sin(t*3.-y*16.)); gl_FragColor=vec4(c,a); }' }));
      o.position.set(b.x, 3.5, b.z); o.scale.set((b.w / 2 + 1.2) * Math.SQRT2, 7, (b.d / 2 + 1.2) * Math.SQRT2); o.rotation.y = Math.PI / 4 ; const g = new THREE.Group(); g.position.set(b.x, 0, b.z); g.rotation.y = b.yaw; o.position.set(0, 3.5, 0); o.geometry.rotateY(Math.PI / 4); o.rotation.y = 0; g.add(o); const pin = new THREE.Mesh(new THREE.OctahedronGeometry(1.1).scale(1, 1.5, 1), new THREE.MeshBasicMaterial({ color: c, fog: false, toneMapped: false })); pin.position.y = b.h + 5; g.add(pin); g.userData = { o, b, pin }; S.add(g); return g;
    });
  }
  setMachine(m) { if (this.mv) this.mv.dispose(); this.mv = new MachineView(m, this.scene, this.pmat, this.tmat); this.yaw = m.turret; const p = m.pos(); this.tgt.set(p.x, p.y + 2, p.z); }
  _sky(T) {
    const g = new THREE.SphereGeometry(500, 24, 16), mat = new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, uniforms: { a: { value: new THREE.Color(T.top) }, b: { value: new THREE.Color(T.hor) }, s: { value: this.sdir }, sc: { value: new THREE.Color(T.sc) }, n: { value: this.noise }, k: { value: T.night } },
      vertexShader: 'varying vec3 d; void main(){ d=normalize(position); gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
      fragmentShader: `varying vec3 d; uniform vec3 a,b,s,sc; uniform sampler2D n; uniform float k; void main(){ vec3 v=normalize(d); float h=max(v.y,0.); vec3 c=mix(b,a,pow(h,.55)); float m=max(dot(v,s),0.); c+=sc*(pow(m,900.)*3.+pow(m,8.)*.22)*(1.-k*.5); vec2 q=v.xz/(h+.18); float cl=texture2D(n,q*.07).r*.6+texture2D(n,q*.19+.3).g*.4; cl=smoothstep(.5,.85,cl)*smoothstep(.02,.25,h); c=mix(c,mix(b,sc,.45)*(1.05-k*.75),cl*.75); if(k>.5){ vec2 g=floor(v.xz/(h+.3)*90.); float st=fract(sin(dot(g,vec2(12.9,78.2)))*43758.5); c+=step(.9965,st)*smoothstep(.1,.4,h)*(1.-cl); }
        gl_FragColor=vec4(c,1.);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }` });
    this.sky = new THREE.Mesh(g, mat); this.sky.renderOrder = -1; this.sky.frustumCulled = false; this.scene.add(this.sky);
    if (!this.q.simple) { const s = new THREE.Scene(), k = new THREE.Mesh(g, mat); s.add(k); const p = new THREE.PMREMGenerator(this.r); const tm = this.r.toneMapping; this.r.toneMapping = THREE.NoToneMapping; this.env = p.fromScene(s, 0, 1, 600); this.r.toneMapping = tm; this.scene.environment = this.env.texture; this.scene.environmentIntensity = T.night > 0.5 ? 0.5 : 0.45; p.dispose(); }
  }
  _ground(city, T) {
    const N = this.q.simple ? 1024 : 2048, W = 200, c = document.createElement('canvas'); c.width = c.height = N; const x = c.getContext('2d'), k = N / W, R = (a, b, w, h, f) => { x.fillStyle = f; x.fillRect((a + W / 2) * k, (b + W / 2) * k, w * k, h * k); };
    R(-W / 2, -W / 2, W, W, '#474a4c');
    const PC = { parque: '#6d7f45', cajones: '#5b5e60', patio: '#8a7f6b', gas: '#75777a', nave: '#837b6d', chimenea: '#85796a', silo: '#85796a', elevado: '#7d8060', casa: '#7f8a55', casona: '#7b8551' };
    for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) { const a = i * PITCH - BLOCK / 2, b = j * PITCH - BLOCK / 2; R(a - 0.25, b - 0.25, BLOCK + 0.5, BLOCK + 0.5, '#c9c5ba'); R(a, b, BLOCK, BLOCK, '#a09c92'); x.strokeStyle = 'rgba(0,0,0,.12)'; x.lineWidth = 1; for (let s = 0; s <= BLOCK; s += 2) { x.strokeRect((a + s + W / 2) * k, (b + W / 2) * k, 0.1, BLOCK * k); x.strokeRect((a + W / 2) * k, (b + s + W / 2) * k, BLOCK * k, 0.1); } }
    for (const p of city.paint) { R(p.x - 9.6, p.z - 9.6, 19.2, 19.2, PC[p.k] || '#918d84'); if (p.k === 'cajones') for (let i = 0; i < 6; i++) for (const s of [-1, 1]) R(p.x - 8 + i * 4 - 0.07 - 0, p.z + s * 5 - 2.6, 0.14, 5.2, '#e8e6df'); if (p.k === 'parque') { R(p.x - 0.9, p.z - 9.6, 1.8, 19.2, '#b9ad91'); R(p.x - 9.6, p.z - 0.9, 19.2, 1.8, '#b9ad91'); } }
    for (const s of [-1.5, -0.5, 0.5, 1.5]) { const q = s * PITCH; for (let a = -96; a < 96; a += 5) { const near = [-1.5, -0.5, 0.5, 1.5].some((o) => Math.abs(o * PITCH - a - 1.3) < 9); if (!near) { R(q - 0.08, a, 0.16, 2.6, '#e3b93c'); R(a, q - 0.08, 2.6, 0.16, '#e3b93c'); } } for (const o of [-1.5, -0.5, 0.5, 1.5]) for (let i = -5; i < 5; i++) for (const e of [-7.8, 6.2]) { R(q + i * 1.15 + 0.2, o * PITCH + e, 0.6, 1.6, '#d9d7cf'); R(q + e, o * PITCH + i * 1.15 + 0.2, 1.6, 0.6, '#d9d7cf'); } }
    const t = (this.groundTex = new THREE.CanvasTexture(c)); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8;
    const mk = (map, color) => { const m = this.q.simple ? new THREE.MeshLambertMaterial({ map, color }) : new THREE.MeshStandardMaterial({ map, color, roughness: 0.95, envMapIntensity: 0.4 }); m.onBeforeCompile = (s) => { s.uniforms.uNoise = this.u.uNoise; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvW=(modelMatrix*vec4(position,1.)).xyz;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vW; uniform sampler2D uNoise;').replace('#include <map_fragment>', '#include <map_fragment>\n{ vec3 a=texture2D(uNoise,vW.xz*.03).rgb,b=texture2D(uNoise,vW.xz*.33).rgb,d=texture2D(uNoise,vW.xz*1.7).rgb; diffuseColor.rgb*=(.72+.4*a.r)*(.86+.28*b.g)*(.88+.24*d.b); }'); }; return m; };
    const g = new THREE.Mesh(new THREE.PlaneGeometry(W, W).rotateX(-Math.PI / 2), mk(t, 0xffffff)); g.receiveShadow = true; this.scene.add(g);
    const o = new THREE.Mesh(new THREE.PlaneGeometry(1400, 1400).rotateX(-Math.PI / 2), mk(null, 0x7b776d)); o.position.y = -0.06; this.scene.add(o);
  }
  _skyline() {
    const r = rng(31), L = [], C = [0xb9ad98, 0x9aa6ab, 0xa9765c, 0x7f8f96, 0xc7bca6];
    for (let a = -4; a <= 4; a++) for (let b = -4; b <= 4; b++) { if (Math.max(Math.abs(a), Math.abs(b)) < 2.5) continue; for (let i = 0; i < 2; i++) L.push([a * 48 + r.range(-12, 12), b * 48 + r.range(-12, 12), r.range(14, 24), r.range(10, 26) + (r() < 0.25 ? 22 : 0), r.range(14, 24)]); }
    const p = new Pool(this.box, this.mat, L.length + 60, this.scene, false); p.begin();
    for (const [x, z, w, h, d] of L) { col.set(r.pick(C)); compose(p.mesh.instanceMatrix.array, p.next(col.r, col.g, col.b, STYLE.far ?? 12, r(), 0), x, h / 2, z, 0, 0, 0, 1, w, h, d); }
    for (let i = 0; i < 15; i++) for (const s of [-1, 1]) for (const ax of [0, 1]) { const a = -84 + i * 12; col.set(0xc9c5bb); compose(p.mesh.instanceMatrix.array, p.next(col.r, col.g, col.b, 9, 0, 0), ax ? a : s * 91.5, 0.5, ax ? s * 91.5 : a, 0, ax ? 0 : Math.SQRT1_2, 0, ax ? 1 : Math.SQRT1_2, 5, 1, 0.5); }
    p.end();
  }
  // ── eventos de simulación ──
  unstatic(b, els) { const a = b.mesh.instanceMatrix; for (const e of els) { a.array.fill(0, e.i * 16, e.i * 16 + 16); } a.needsUpdate = true; }
  syncDamage(b) { for (const e of b.els) if (e.state === 0 && b.info.getZ(e.i) !== e.vis) b.info.setZ(e.i, e.vis); b.info.needsUpdate = true; b.visDirty = false; }
  dust(x, y, z, n, s, sp, c = 0xb8ab97, a = 0.5, life = 2.6) { col.set(c); for (let i = 0; i < n; i++) { const t = Math.random() * 6.28, k = sp * (0.4 + Math.random() * 0.8); this.parts.add({ x: x + Math.cos(t) * s * 0.3, y: y + (Math.random() - 0.3) * s * 0.4, z: z + Math.sin(t) * s * 0.3, vx: Math.cos(t) * k, vy: 0.6 + Math.random() * sp * 0.4, vz: Math.sin(t) * k, drag: 1.4, g: 0.12, s0: s * 0.6, s1: s * (1.8 + Math.random()), a, life: life * (0.7 + Math.random() * 0.7), r: col.r, gg: col.g, b: col.b }); } }
  fire(x, y, z, n, s, sp) { for (let i = 0; i < n; i++) { const t = Math.random() * 6.28, u = Math.random(), k = sp * (0.3 + Math.random()); this.parts.add({ x, y, z, vx: Math.cos(t) * k, vy: u * sp * 0.9, vz: Math.sin(t) * k, drag: 3.2, g: 3, s0: s * 0.7, s1: s * 2, a: 1, life: 0.35 + Math.random() * 0.5, r: 3.6, gg: 2.1 + Math.random() * 0.5, b: 1.35 }); } }
  spark(x, y, z, n, sp = 7) { for (let i = 0; i < n; i++) { const t = Math.random() * 6.28, k = sp * Math.random(); this.parts.add({ x, y, z, vx: Math.cos(t) * k, vy: Math.random() * sp * 0.8, vz: Math.sin(t) * k, drag: 0.5, g: -12, s0: 0.28, s1: 0.1, a: 1, life: 0.3 + Math.random() * 0.45, r: 4, gg: 2.8, b: 1.8 }); } }
  chip(x, y, z, n, rgb, v, sp, s, style = 0) { for (let i = 0; i < n; i++) { if (this.chips.length >= this.q.chips) this.chips.shift(); const k = s * (0.4 + Math.random()); this.chips.push({ x: x + (Math.random() - 0.5) * 2, y: y + (Math.random() - 0.5) * 2, z: z + (Math.random() - 0.5) * 2, vx: v.x * 0.6 + (Math.random() - 0.5) * sp, vy: v.y * 0.5 + Math.random() * sp * 0.7, vz: v.z * 0.6 + (Math.random() - 0.5) * sp, a: Math.random() * 6, b: Math.random() * 6, w: (Math.random() - 0.5) * 16, sx: k, sy: k * (0.3 + Math.random() * 0.6), sz: k * 0.6, rgb, style, life: 2.5 + Math.random() * 3 }); } }
  onBreak(e, p, v, sp) {
    const M = MAT[e.mat], big = Math.max(e.w, e.h), n = this.q.parts > 300 ? 3 : 2;
    if (e.mat === 'glass') { this.chip(p.x, p.y, p.z, 14, [0.62, 0.82, 0.88], v, 5, 0.16, 11); return; }
    if (M.dust > 0.3) this.dust(p.x, p.y, p.z, n, 1.6 + big * 0.35, 1.5 + Math.min(5, sp * 0.3), e.mat === 'brick' ? 0xb79b86 : 0xbdb3a4, 0.42 * Math.min(1.2, M.dust)); else this.spark(p.x, p.y, p.z, 4);
    this.chip(p.x, p.y, p.z, 5, e.rgb, v, 4.5, 0.26);
  }
  boom(x, y, z, R) {
    this.fire(x, y + 0.5, z, 26, R * 0.42, R * 2.6); this.spark(x, y, z, 24, R * 3); this.dust(x, y, z, 14, R * 0.6, R * 1.3, 0x57514b, 0.72, 3.6); this.dust(x, 0.6, z, 10, R * 0.5, R * 2.4, 0xb8ab97, 0.45, 2.6);
    this.flash.position.set(x, y + 2, z); this.flash.intensity = 900; const g = new THREE.Mesh(new THREE.RingGeometry(0.86, 1, 40).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0xfff0d8, transparent: true, opacity: 0.7, depthWrite: false })); g.position.set(x, Math.max(0.3, y * 0.4), z); this.scene.add(g); this.rings.push({ g, t: 0, R: R * 2.4 }); this.addShake(R * 0.11, x, z);
    if (y < 3.5) { const s = new THREE.Mesh((this.sg ||= new THREE.CircleGeometry(1, 20).rotateX(-Math.PI / 2)), (this.sm ||= new THREE.ShaderMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, uniforms: { n: { value: this.noise } }, vertexShader: 'varying vec2 p; void main(){ p=position.xz; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'varying vec2 p; uniform sampler2D n; void main(){ float d=length(p)+(texture2D(n,p*.4).r-.5)*.7; gl_FragColor=vec4(vec3(.03),smoothstep(.95,.2,d)*.8); }' }))); s.scale.setScalar(R * 0.8); s.position.set(x, 0.02 + this.scorch.length * 0.002, z); this.scene.add(s); this.scorch.push(s); if (this.scorch.length > 20) this.scene.remove(this.scorch.shift()); }
  }
  addShake(a, x, z) { const d = x === undefined ? 0 : Math.hypot(x - this.tgt.x, z - this.tgt.z); this.shake = Math.min(1.5, this.shake + a / (1 + d * 0.035)); }
  // ── cuadro ──
  sync(t, dt, charges, opts) {
    const sim = this.sim; this.time = (this.time || 0) + dt;
    this.dyn.begin(); this.sp.forEach((p) => p.begin()); for (const k in this.pp) this.pp[k].begin();
    const D = this.dyn, A = D.mesh.instanceMatrix.array, B = this.B || (this.B = new Float32Array(16));
    for (const c of sim.chunks) { const o = c.tr.at(t); compose(B, 0, o[0], o[1], o[2], o[3], o[4], o[5], o[6], 1, 1, 1); for (const e of c.els) { const i = D.next(e.rgb[0], e.rgb[1], e.rgb[2], e.style, e.seed, Math.max(e.vis, 0.12)); if (i < 0) break; mulTo(A, i, B, e.m); } }
    const put = (s, o, k) => { const e = s.e, P = this.sp[s.id], i = P.next(e.rgb[0] * 0.93, e.rgb[1] * 0.93, e.rgb[2] * 0.93, e.style, e.seed, 0.5); if (i >= 0) compose(P.mesh.instanceMatrix.array, i, o[0], o[1], o[2], o[3], o[4], o[5], o[6], e.w * k, e.h * k, e.t * k); };
    for (const s of sim.shards) put(s, s.tr.at(t), 1);
    for (let i = 0; i < this.fades.length; i++) { const f = this.fades[i]; f.t += dt; if (f.t > 0.7) { this.fades.splice(i--, 1); continue; } const o = f.s.tr.b, k = 1 - f.t / 0.7; put(f.s, [o[0], o[1] - f.t * 0.6, o[2], o[3], o[4], o[5], o[6]], k); }
    for (const p of sim.props) { if (p.dead) continue; const o = p.tr.at(t), P = this.pp[p.type]; if (p.rgb === undefined) { col.set(p.color); p.rgb = [col.r, col.g, col.b]; } if (p.wreck) p.squash = lerp(p.squash, p.type === 'tree' ? 1 : 0.62, 0.2); const w = p.wreck ? 0.45 : 1, i = P.next(p.rgb[0] * w, p.rgb[1] * w, p.rgb[2] * w, 0, 0, 0); if (i >= 0) compose(P.mesh.instanceMatrix.array, i, o[0], o[1] - (1 - p.squash) * p.half[1] * 0.8, o[2], o[3], o[4], o[5], o[6], 1, p.squash, 1); }
    // esquirlas cosméticas
    this.chipPool.begin(); const CA = this.chipPool.mesh.instanceMatrix.array;
    for (let i = 0; i < this.chips.length; i++) { const c = this.chips[i]; c.life -= dt; if (c.life <= 0) { this.chips.splice(i--, 1); continue; } c.vy -= 9.8 * dt; c.x += c.vx * dt; c.y += c.vy * dt; c.z += c.vz * dt; if (c.y < c.sy * 0.5) { c.y = c.sy * 0.5; c.vy *= -0.3; c.vx *= 0.6; c.vz *= 0.6; c.w *= 0.5; if (Math.abs(c.vy) < 0.4) { c.vy = 0; c.w = 0; } } c.a += c.w * dt; const k = Math.min(1, c.life * 2), s = Math.sin(c.a / 2), o = this.chipPool.next(c.rgb[0], c.rgb[1], c.rgb[2], c.style, 0, 0); if (o >= 0) compose(CA, o, c.x, c.y, c.z, s * Math.cos(c.b), 0, s * Math.sin(c.b), Math.cos(c.a / 2), c.sx * k, c.sy * k, c.sz * k); }
    this.chipPool.end(); D.end(); this.sp.forEach((p) => p.end()); for (const k in this.pp) this.pp[k].end();
    for (const b of sim.buildings) if (b.visDirty) this.syncDamage(b);
    for (const g of this.marks) { const { o, b, pin } = g.userData; pin.rotation.y = this.time * 1.5; pin.position.y = b.h + 5 + Math.sin(this.time * 2.4) * 0.6; o.material.uniforms.t.value = this.time; g.visible = opts.marks && sim.settle(b) < 0.75; }
    this.flash.intensity *= Math.exp(-dt * 9);
    for (let i = 0; i < this.rings.length; i++) { const r = this.rings[i]; r.t += dt / 0.45; if (r.t >= 1) { this.scene.remove(r.g); r.g.geometry.dispose(); r.g.material.dispose(); this.rings.splice(i--, 1); continue; } r.g.scale.setScalar(1 + r.R * (1 - (1 - r.t) ** 3)); r.g.material.opacity = 0.6 * (1 - r.t); }
    const L = charges ? charges.list : []; while (this.c4.length < L.length) { const m = new THREE.Mesh(this.cg ||= new THREE.BoxGeometry(0.55, 0.38, 0.32), new THREE.MeshStandardMaterial({ color: 0xc8321f, emissive: 0xff2010 })); this.scene.add(m); this.c4.push(m); }
    this.c4.forEach((m, i) => { m.visible = i < L.length; if (m.visible) { m.position.set(L[i].x, L[i].y, L[i].z); m.rotation.y = L[i].r; m.material.emissiveIntensity = (this.time * 3 + i * 0.2) % 1 < 0.3 ? 3 : 0.1; } });
    for (let i = 0; i < this.emit.length; i++) { const e = this.emit[i]; e.t -= dt; if (e.t <= 0) { this.emit.splice(i--, 1); continue; } if (Math.random() < dt * 22) e.f(); }
    if (this.mv) this.mv.update(t);
    this.parts.update(dt); this.camera(dt, t);
  }
  camera(dt, t) {
    const c = this.cam, S = this.sim;
    if (this.orbit) { this.oa = (this.oa || 0) + dt * 0.06; const h = 34, r = 62; c.position.set(Math.sin(this.oa) * r, h, Math.cos(this.oa) * r); c.lookAt(0, 8, 0); this.tgt.set(0, 0, 0); }
    else if (S.machine) {
      const o = S.machine.tr.o, type = S.machine.type, up = type === 'crane' ? 5.2 : type === 'excavator' ? 4 : 2.6, D = type === 'crane' ? 20 : type === 'excavator' ? 16 : 14.5, side = type === 'dozer' ? 0 : 2.6; const k = 1 - Math.exp(-dt * 11);
      this.tgt.x += (o[0] - Math.cos(this.yaw) * side - this.tgt.x) * k; this.tgt.y += (o[1] + up - this.tgt.y) * k * 0.6; this.tgt.z += (o[2] + Math.sin(this.yaw) * side - this.tgt.z) * k;
      const cp = Math.cos(this.pitch), dir = { x: -Math.sin(this.yaw) * cp, y: Math.sin(this.pitch), z: -Math.cos(this.yaw) * cp };
      const hit = S.world.castRay(new S.R.Ray(this.tgt, dir), D, true, undefined, ((0xffff << 16) | 2) >>> 0); const want = hit ? Math.max(9.5, (hit.timeOfImpact ?? hit.toi) - 0.6) : D;
      this.cd += (want - this.cd) * (1 - Math.exp(-dt * (want < this.cd ? 14 : 2.5)));
      const lift = (D - this.cd) * 0.35; c.position.set(this.tgt.x + dir.x * this.cd, Math.max(0.8, this.tgt.y + dir.y * this.cd + lift), this.tgt.z + dir.z * this.cd);
      c.lookAt(this.tgt.x + Math.sin(this.yaw) * 3, this.tgt.y + 0.8, this.tgt.z + Math.cos(this.yaw) * 3);
    }
    if (this.shake > 0.002) { const s = this.shake * this.shake, T = performance.now() * 0.045; c.position.x += Math.sin(T * 1.3) * s * 0.55; c.position.y += Math.sin(T * 1.7 + 1) * s * 0.55; c.rotation.z += Math.sin(T) * s * 0.022; this.shake *= Math.exp(-dt * 3.4); }
    const H = this.u.uHole.value; H.w = 0;
    if (S.machine && !this.orbit) { c.updateMatrixWorld(); const o = S.machine.tr.o, v = (this.hv ||= new THREE.Vector3()).set(o[0], o[1] + 0.6, o[2]).applyMatrix4(c.matrixWorldInverse), z = -v.z, W = this.r.domElement.width, K = this.r.domElement.height; v.applyMatrix4(c.projectionMatrix); H.set((v.x * 0.5 + 0.5) * W, (v.y * 0.5 + 0.5) * K, z - 3.4, K * 0.3); }
    this.sky.position.copy(c.position); const T = this.sun.target.position, snap = 116 / (this.q.shadow || 1024) * 8; T.set(Math.round((this.tgt.x + Math.sin(this.yaw) * 22) / snap) * snap, 0, Math.round((this.tgt.z + Math.cos(this.yaw) * 22) / snap) * snap); this.sun.position.copy(T).addScaledVector(this.sdir, 120);
    this.parts.u.uK.value = (this.r.domElement.height * 0.5) / Math.tan((c.fov * Math.PI) / 360);
  }
  render() { this.r.render(this.scene, this.cam); }
}
function mulTo(o, i, a, b) { // o[i..] = a·b (afín)
  for (let c = 0; c < 4; c++) { const x = b[c * 4], y = b[c * 4 + 1], z = b[c * 4 + 2], w = c === 3 ? 1 : 0; o[i + c * 4] = a[0] * x + a[4] * y + a[8] * z + a[12] * w; o[i + c * 4 + 1] = a[1] * x + a[5] * y + a[9] * z + a[13] * w; o[i + c * 4 + 2] = a[2] * x + a[6] * y + a[10] * z + a[14] * w; o[i + c * 4 + 3] = w; }
}

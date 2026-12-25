// Material único de ciudad: fachadas procedurales continuas a través de las fracturas.
import * as THREE from 'three';
import { rng } from './util.js';

export function noiseTexture(n = 128) {
  const r = rng(99), d = new Uint8Array(n * n * 4);
  for (let ch = 0; ch < 4; ch++) {
    const acc = new Float32Array(n * n);
    for (let o = 0, f = 4 << (ch & 1), a = 1; o < 4; o++, f *= 2, a *= 0.55) {
      const g = new Float32Array(f * f).map(() => r());
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const u = (x / n) * f, v = (y / n) * f, i = u | 0, j = v | 0; let s = u - i, t = v - j; s = s * s * (3 - 2 * s); t = t * t * (3 - 2 * t);
        const A = g[(j % f) * f + (i % f)], B = g[(j % f) * f + ((i + 1) % f)], C = g[((j + 1) % f) * f + (i % f)], D = g[((j + 1) % f) * f + ((i + 1) % f)];
        acc[y * n + x] += a * (A + (B - A) * s + (C - A) * t + (A - B - C + D) * s * t);
      }
    }
    let lo = 9, hi = -9; for (const v of acc) { lo = Math.min(lo, v); hi = Math.max(hi, v); }
    acc.forEach((v, i) => (d[i * 4 + ch] = (255 * (v - lo)) / (hi - lo)));
  }
  const t = new THREE.DataTexture(d, n, n); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.minFilter = THREE.LinearMipmapLinearFilter; t.magFilter = THREE.LinearFilter; t.generateMipmaps = true; t.needsUpdate = true;
  return t;
}

const VDECL = `attribute vec3 aInfo; attribute vec3 aPanel; attribute float aCut;
varying vec3 vP; varying vec3 vLN; varying vec3 vSz; flat varying vec3 vInfo; varying float vCut;
#include <common>`;
const VMAIN = `#include <begin_vertex>
#ifdef USE_INSTANCING
vSz = vec3(length(instanceMatrix[0].xyz), length(instanceMatrix[1].xyz), length(instanceMatrix[2].xyz));
#else
vSz = vec3(1.);
#endif
vP = aPanel * vSz; vLN = normal; vInfo = aInfo; vCut = aCut;`;
const FDECL = `uniform vec4 uHole; uniform sampler2D uNoise; uniform float uNight;
varying vec3 vP; varying vec3 vLN; varying vec3 vSz; flat varying vec3 vInfo; varying float vCut;
float gR; float gM; vec3 gE;
float h21(vec2 p){ p = fract(p*vec2(123.34,345.45)); p += dot(p,p+34.345); return fract(p.x*p.y); }
float rect(vec2 p, vec2 h, vec2 aa){ vec2 d = smoothstep(h+aa, h-aa, abs(p)); return d.x*d.y; }
float lineg(float x, float w, float a){ float f = abs(fract(x-.5)-.5); return smoothstep(w+a, w-a, f); }
#include <common>`;
const FCOL = `#include <color_fragment>
{
  vec3 an = abs(vLN); vec2 uv = an.z>.5 ? vP.xy : (an.y>.5 ? vP.xz : vP.zy);
  int st = int(vInfo.x+.5); float seed = vInfo.y, dmg = vInfo.z;
  vec3 n1 = texture2D(uNoise, uv*.07+seed).rgb, n2 = texture2D(uNoise, uv*.45+seed*3.).rgb;
  vec2 aa = fwidth(uv)*.75+1e-4; vec3 c = diffuseColor.rgb; gR=.93; gM=0.; gE=vec3(0.);
  float front = step(.5,vLN.z)*(1.-vCut); vec2 hs = vSz.xy*.5; float glass = 0.; vec3 lit = vec3(0.);
  if (vCut > .5) {
    c = mix(vec3(.50,.47,.43), c, .22)*(.62+.6*n2.r);
    if (st==0||st==8||st==7) { float rb = lineg(uv.x*2.2,.05,aa.x*2.2)*step(.4,n1.g); c = mix(c, vec3(.27,.13,.08), rb*.75); }
  } else if (st==12) {
    vec2 g = vec2(uv.x/2.6, uv.y/3.2), id = floor(g), f = fract(g)-.5; vec2 ga = aa/vec2(2.6,3.2);
    if (an.y<.5) { glass = rect(f, vec2(.32,.3), ga); float on = step(.74, h21(id+seed*17.)); lit = vec3(1.,.78,.45)*on; c = mix(c, vec3(.13,.17,.2), glass*.8); }
  } else if (front>.5 && (st==1||st==2||st==6)) {
    if (st==2) { vec2 b = vec2(uv.x*4.2, uv.y*11.); float row = floor(b.y); b.x += .5*mod(row,2.); float m = max(lineg(b.x,.05,aa.x*4.2), lineg(b.y,.1,aa.y*11.)); float fade = clamp(1.-aa.y*14.,0.,1.); c *= .82+.36*h21(vec2(floor(b.x),row)); c = mix(c, vec3(.62,.58,.52), m*.55*fade); }
    else c *= .94+.12*n2.g;
    vec2 q = uv - vec2(0.,.12); float nx = st==6 ? 0. : hs.x*.48; vec2 h = st==6 ? vec2(.72,.68) : vec2(.56,.74);
    q.x = abs(q.x)-nx; float side = step(0.,uv.x);
    float fr = rect(q, h+.11, aa); glass = rect(q, h, aa);
    float mul = max(lineg(q.x/h.x*.5,.03,aa.x/h.x*.5), rect(q-vec2(0.,h.y*.28), vec2(h.x,.03), aa)); 
    float sill = rect(q+vec2(0.,h.y+.16), vec2(h.x+.18,.06), aa);
    vec3 fc = st==6 ? vec3(.93,.91,.85) : vec3(.86,.84,.8);
    c = mix(c, fc, max(fr,sill)); glass *= 1.-mul;
    float cur = step(.55, h21(vec2(seed*9.+side, 2.)));
    vec3 gc = mix(vec3(.07,.1,.12), vec3(.52,.47,.38), cur*smoothstep(.1,-.1,abs(q.x)-h.x*.55)*.0+cur*step(h.x*.42,abs(q.x))*.6);
    c = mix(c, gc, glass); lit = vec3(1.,.74,.4)*step(.62, h21(vec2(seed*5.+side*3., 7.)));
    if (dmg>.45) { float hole = glass*step(.42, n2.b+dmg*.2); c = mix(c, vec3(.03), hole); glass *= 1.-hole; }
    c *= .8+.2*smoothstep(-hs.y, -hs.y+.9, uv.y);
  } else if (an.z>.5 && vCut<.5 && st==3) {
    vec2 g = vec2(uv.x/hs.x*1.5, (uv.y+hs.y)/(hs.y*2.)); float mu = max(lineg(g.x+.5,.03,aa.x/hs.x*1.5), rect(vec2(0.,g.y-.32),vec2(1.,.012),vec2(aa.y/hs.y*.5)));
    float sp = smoothstep(.31,.29,g.y); vec3 t = c*(.55+.5*n1.r+.12*h21(vec2(floor(g.x+.5),seed*7.)));
    c = mix(t, c*.38, sp); c = mix(c, vec3(.72,.74,.74), mu); glass = (1.-mu)*(1.-sp*.7);
    lit = vec3(1.,.86,.6)*step(.66, h21(vec2(floor(g.x+.5)+seed*13., 3.)))*(1.-sp);
    if (dmg>.02) { float cr = smoothstep(.022,.0,abs(n2.r-.5)-dmg*.012); c = mix(c, vec3(.85), cr*.55); }
  } else if (st==4) { float s = sin(uv.x*21.); float fd = clamp(1.2-aa.x*16.,0.,1.); c *= .88+.14*s*fd; c = mix(c, vec3(.36,.2,.12), smoothstep(.62,.85,n1.g)*.55); gR=.55; gM=.35;
  } else if (an.z>.5 && vCut<.5 && st==5) {
    float aw = step(hs.y-.72, uv.y), str = step(.5, fract(uv.x*1.4)); float ks = step(uv.y, -hs.y+.45); vec2 g = vec2(uv.x/hs.x*1.,0.); float mu = max(lineg(g.x+.5,.022,aa.x/hs.x), step(hs.x-.1,abs(uv.x)));
    vec3 sh = mix(vec3(.10,.13,.14), vec3(.45,.38,.28), n1.r*.6); lit = vec3(1.,.85,.6); glass = (1.-aw)*(1.-ks)*(1.-mu);
    c = aw>.5 ? mix(c, vec3(.92,.9,.84), str) : (ks>.5 ? c*.6 : mix(sh, vec3(.2), mu));
  } else if (st==7) { c *= .74+.42*n1.r; c *= 1.-.22*lineg(uv.y*2.6,.07,aa.y*2.6)*clamp(1.-aa.y*4.,0.,1.);
  } else if (st==8) { vec2 g = uv*1.2; float j = max(lineg(g.x,.02,aa.x*1.2), lineg(g.y,.02,aa.y*1.2)); c = mix(c*(.85+.25*n1.r), c*.6, j*step(.5,vLN.z)*clamp(1.-aa.x*4.,0.,1.));
  } else if (st==9) { float s = step(.5, fract((uv.x+uv.y)*.42)); if (an.z>.5) { float bd = step(hs.y-.28, abs(uv.y)); c = bd>.5 ? mix(vec3(.08), c, s) : c*(.9+.15*n1.r); } gR=.5;
  } else if (st==10) { vec2 b = vec2(uv.x*3.6, uv.y*8.); float row=floor(b.y); b.x+=.5*mod(row,2.); float m=max(lineg(b.x,.05,aa.x*3.6),lineg(b.y,.09,aa.y*8.)); c*=.78+.42*h21(vec2(floor(b.x),row)); c=mix(c,vec3(.55,.5,.45),m*.45*clamp(1.-aa.y*10.,0.,1.)); c*=.75+.4*n1.r;
  } else if (st==11) { float wl = lineg(uv.y/1.2,.012,aa.y/1.2); c*=.9+.16*n1.r; c=mix(c,c*.6,wl); c=mix(c, vec3(.4,.22,.13), smoothstep(.66,.86,n1.g+.12*n2.r)*.7); gR=.42; gM=.5;
  } else { if (vLN.z<-.5 && st>0) c = mix(c, vec3(.80,.77,.70), .72); }
  if (glass<.5) c *= .84+.3*n1.b*.7+.12*n2.b;
  if (dmg>.03 && glass<.5) { float cr = abs(n1.g-.5)+abs(n2.g-.5)*.5; c *= 1.-.75*smoothstep(.015+dmg*.05, .0, cr-.01)*min(1.,dmg*2.); c *= 1.-.22*dmg; }
  gR = mix(gR,.07,glass); gM = mix(gM,.25,glass); gE = lit*glass*uNight; diffuseColor.rgb = c;
}`;

// Recorte: vuelve translúcido (por tramado) lo que tapa a la máquina.
export const HOLE_DECL = 'uniform vec4 uHole;\n';
export const HOLE = `
{ float hd = length(gl_FragCoord.xy - uHole.xy) / max(uHole.w, 1.);
  if (hd < 1. && vViewPosition.z < uHole.z) { float k = fract(52.9829189 * fract(dot(floor(gl_FragCoord.xy), vec2(.06711056, .00583715)))); if (k > smoothstep(.55, 1., hd) + .06) discard; } }
`;
export function cityMaterial(u, simple) {
  const m = simple ? new THREE.MeshLambertMaterial({ color: 0xffffff }) : new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 1, metalness: 0, envMapIntensity: 0.9 });
  m.onBeforeCompile = (s) => {
    s.uniforms.uNoise = u.uNoise; s.uniforms.uNight = u.uNight; s.uniforms.uHole = u.uHole;
    s.vertexShader = s.vertexShader.replace('#include <common>', VDECL).replace('#include <begin_vertex>', VMAIN);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', FDECL).replace('#include <color_fragment>', HOLE + FCOL)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gR;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gM;')
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n totalEmissiveRadiance += gE*1.05;');
  };
  return m;
}

const attr = (g, n, a, s) => g.setAttribute(n, new THREE.BufferAttribute(new Float32Array(a), s));
export function boxGeo() {
  const g = new THREE.BoxGeometry(1, 1, 1); attr(g, 'aPanel', g.attributes.position.array, 3); attr(g, 'aCut', new Array(g.attributes.position.count).fill(0), 1); g.deleteAttribute('uv');
  return g;
}
export function pieceGeo(P) {
  const pos = [], nor = [], pan = [], cut = [], n = P.poly.length;
  const v = (x, y, z, nx, ny, nz, c) => { pos.push(x - P.cx, y - P.cy, z); pan.push(x, y, z); nor.push(nx, ny, nz); cut.push(c); };
  for (let i = 1; i < n - 1; i++) {
    const a = P.poly[0], b = P.poly[i], c = P.poly[i + 1];
    v(...a, 0.5, 0, 0, 1, 0); v(...b, 0.5, 0, 0, 1, 0); v(...c, 0.5, 0, 0, 1, 0);
    v(...a, -0.5, 0, 0, -1, 0); v(...c, -0.5, 0, 0, -1, 0); v(...b, -0.5, 0, 0, -1, 0);
  }
  for (let i = 0; i < n; i++) {
    const a = P.poly[i], b = P.poly[(i + 1) % n], dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1, nx = dy / l, ny = -dx / l;
    const on = (Math.abs(a[0]) > 0.499 && Math.abs(a[0] - b[0]) < 1e-3) || (Math.abs(a[1]) > 0.499 && Math.abs(a[1] - b[1]) < 1e-3), c = on ? 0 : 1;
    v(...a, -0.5, nx, ny, 0, c); v(...b, -0.5, nx, ny, 0, c); v(...b, 0.5, nx, ny, 0, c);
    v(...a, -0.5, nx, ny, 0, c); v(...b, 0.5, nx, ny, 0, c); v(...a, 0.5, nx, ny, 0, c);
  }
  const g = new THREE.BufferGeometry(); attr(g, 'position', pos, 3); attr(g, 'normal', nor, 3); attr(g, 'aPanel', pan, 3); attr(g, 'aCut', cut, 1);
  return g;
}

export class Pool { // instancias dinámicas reescritas cada cuadro
  constructor(geo, mat, cap, scene, shadow = true) {
    const g = geo.clone(); this.info = new THREE.InstancedBufferAttribute(new Float32Array(cap * 3), 3).setUsage(THREE.DynamicDrawUsage); g.setAttribute('aInfo', this.info);
    this.mesh = new THREE.InstancedMesh(g, mat, cap); this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(cap * 3), 3).setUsage(THREE.DynamicDrawUsage);
    this.mesh.frustumCulled = false; this.mesh.castShadow = shadow; this.mesh.receiveShadow = true; this.cap = cap; this.n = 0; scene.add(this.mesh);
  }
  begin() { this.n = 0; }
  next(r, g, b, s, seed, d) { // devuelve offset de matriz o -1
    if (this.n >= this.cap) return -1; const i = this.n++, c = this.mesh.instanceColor.array, f = this.info.array, k = i * 3;
    c[k] = r; c[k + 1] = g; c[k + 2] = b; f[k] = s; f[k + 1] = seed; f[k + 2] = d; return i * 16;
  }
  end() {
    const m = this.mesh; m.count = this.n; m.visible = this.n > 0; if (!this.n) return;
    for (const [a, s] of [[m.instanceMatrix, 16], [m.instanceColor, 3], [this.info, 3]]) { a.clearUpdateRanges(); a.addUpdateRange(0, this.n * s); a.needsUpdate = true; }
  }
}

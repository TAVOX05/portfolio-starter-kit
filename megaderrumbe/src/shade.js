// Material único de ciudad: fachadas procedurales continuas a través de las fracturas.
import * as THREE from 'three';
import { rng, TAU } from './util.js';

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

// ── Piezas GLSL compartidas por todos los materiales ──
const SCALE = 'const float LS[11] = float[11](3.,2.,3.,2.2,5.,4.,2.8,1.6,3.,2.,4.); const float LK[11] = float[11](.55,.62,.5,.95,.6,1.,1.15,1.35,.5,.5,.8);\n';
export const PARS = `precision highp sampler2DArray; uniform sampler2DArray uA; uniform sampler2DArray uB; uniform sampler2D uNoise; uniform vec4 uHole; uniform vec3 uSunV; uniform vec3 uSunC; uniform float uNight; uniform float uWet; uniform sampler2D uLamp; ${SCALE}
vec3 lampL(vec3 w){ float i = texture2D(uLamp, w.xz/200.+.5).r; return vec3(1.,.60,.27)*i*uNight*3.2*smoothstep(8.,1.,w.y); }
float h21(vec2 p){ p = fract(p*vec2(123.34,345.45)); p += dot(p,p+34.345); return fract(p.x*p.y); }
struct Px { vec3 col; float tint; vec2 n; float r; float h; };
Px smp(int L, vec2 m){ vec3 q = vec3(m/LS[L], float(L)); vec4 a = texture(uA,q), b = texture(uB,q); Px o; o.col = a.rgb*a.rgb*2.; o.tint = smoothstep(0.,.6,a.a); o.n = (b.rg*2.-1.)*LK[L]; o.r = b.b; o.h = b.a; return o; }
`;
// Recorte: vuelve translúcido (por tramado) lo que tapa a la máquina.
export const HOLE = `
{ float hd = length(gl_FragCoord.xy - uHole.xy) / max(uHole.w, 1.);
  if (hd < 1. && vViewPosition.z < uHole.z) { float k = fract(52.9829189 * fract(dot(floor(gl_FragCoord.xy), vec2(.06711056, .00583715)))); if (k > smoothstep(.55, 1., hd) + .06) discard; } }
`;
// Neblina con dispersión hacia el sol
export const FOG = `
#ifdef USE_FOG
{ float fd = length(vViewPosition), ff = 1.-exp(-pow(max(0.,fd-fogNear)/(fogFar*.62),1.35)); float sc = max(dot(normalize(-vViewPosition), uSunV),0.);
  gl_FragColor.rgb = mix(gl_FragColor.rgb, fogColor + uSunC*(pow(sc,5.)*.30+pow(sc,40.)*.25), clamp(ff,0.,1.)); }
#endif
`;
export const common = (s, u) => { for (const k of ['uA', 'uB', 'uNoise', 'uHole', 'uSunV', 'uSunC', 'uNight', 'uWet', 'uLamp']) s.uniforms[k] = u[k]; };

const VDECL = `attribute vec3 aInfo; attribute vec3 aPanel; attribute float aCut; attribute vec3 aRod;
varying vec3 vP; varying vec3 vWp; flat varying vec3 vLN; varying vec3 vSz; flat varying vec3 vInfo; flat varying float vCut; varying vec3 vTg; varying vec3 vBt;
#include <common>`;
const VMAIN = `#include <begin_vertex>
#ifdef USE_INSTANCING
vSz = vec3(length(instanceMatrix[0].xyz), length(instanceMatrix[1].xyz), length(instanceMatrix[2].xyz)); mat3 cim = mat3(instanceMatrix[0].xyz/vSz.x, instanceMatrix[1].xyz/vSz.y, instanceMatrix[2].xyz/vSz.z);
#else
vSz = vec3(1.); mat3 cim = mat3(1.);
#endif
if (aCut > 1.5) transformed = aInfo.x > 31.5 ? transformed + aRod/vSz : vec3(0.);
{ vec3 an = abs(normal); vec3 t = an.z>.5 ? vec3(1.,0.,0.) : (an.y>.5 ? vec3(1.,0.,0.) : vec3(0.,0.,1.)), b = an.z>.5 ? vec3(0.,1.,0.) : (an.y>.5 ? vec3(0.,0.,1.) : vec3(0.,1.,0.)); vTg = normalMatrix*(cim*t); vBt = normalMatrix*(cim*b); }
vP = aPanel * vSz; vLN = normal;
#ifdef USE_INSTANCING
vWp = (modelMatrix*(instanceMatrix*vec4(transformed,1.))).xyz;
#else
vWp = (modelMatrix*vec4(transformed,1.)).xyz;
#endif
 vInfo = aInfo; vCut = aCut;`;
const FDECL = PARS + `
varying vec3 vP; varying vec3 vWp; flat varying vec3 vLN; varying vec3 vSz; flat varying vec3 vInfo; flat varying float vCut; varying vec3 vTg; varying vec3 vBt;
float gR; float gM; vec3 gE; vec2 gN; float gAO;
float rect(vec2 p, vec2 h, vec2 aa){ vec2 d = smoothstep(h+aa, h-aa, abs(p)); return d.x*d.y; }
float lineg(float x, float w, float a){ float f = abs(fract(x-.5)-.5); return smoothstep(w+a, w-a, f); }
// Cuarto falso detrás del vidrio: intersección rayo-caja en espacio del muro
vec3 room(vec2 p, vec3 rd, vec2 hf, float D, float sd, float on){
  vec3 iv = 1./(rd+vec3(1e-4)); float tx = ((rd.x>0.?hf.x:-hf.x)-p.x)*iv.x, ty = ((rd.y>0.?hf.y:-hf.y)-p.y)*iv.y, tz = -D*iv.z; float t = min(tx,min(ty,tz)); vec3 q = vec3(p,0.)+rd*t;
  vec3 wall = mix(vec3(.50,.45,.37), vec3(.38,.43,.45), h21(vec2(sd,3.))), c; float lamp = 0.;
  if (t==ty) { if (rd.y>0.) { c = vec3(.62); vec2 l = abs(vec2(q.x, fract(-q.z*.55)-.5)); lamp = step(l.x,.62)*step(l.y,.13); } else c = mix(vec3(.17,.12,.08), vec3(.20,.21,.22), step(.5,h21(vec2(sd,5.))))*(.8+.2*step(.5,fract(q.x*3.))); }
  else if (t==tz) { c = wall; float dr = step(abs(q.x-hf.x*(h21(vec2(sd,7.))-.5)),.45)*step(q.y,-hf.y+2.05); c = mix(c, vec3(.16,.11,.08), dr); vec2 pc = abs(q.xy-vec2(-hf.x*.45,.25)); c = mix(c, vec3(.12,.18,.22), step(pc.x,.42)*step(pc.y,.3)*step(.4,h21(vec2(sd,11.)))); }
  else c = wall*.86;
  float fz = -q.z/D; if (q.y < -hf.y+.8 && fz > .55 && fract(q.x*.7+sd*9.) > .35) c *= .38;
  float day = exp(q.z*.42)*.36*(1.-uNight*.94); vec3 il = vec3(1.,.76,.47); if (h21(vec2(sd,13.))>.6) il = vec3(.86,.94,1.);
  return c*(day + on*il*(.35+.5*(1.-fz*.6))) + lamp*il*(on*2.2+.05);
}
#include <common>`;
const FCOL = `#include <color_fragment>
{
  vec3 an = abs(vLN); vec2 uv = an.z>.5 ? vP.xy : (an.y>.5 ? vP.xz : vP.zy);
  bool rc = vInfo.x>31.5; int st = int(vInfo.x+.5) - (rc?32:0); float seed = vInfo.y, dmg = vInfo.z;
  vec2 off = vec2(seed*17.3, seed*7.1); vec3 n1 = texture2D(uNoise, uv*.05+seed).rgb, n2 = texture2D(uNoise, uv*.31+seed*3.).rgb;
  vec2 aa = fwidth(uv)*.75+1e-4; vec3 base = diffuseColor.rgb, c = base; gM=0.; gE=vec3(0.); gN=vec2(0.); gAO=1.; gR=.9;
  float front = step(.5,vLN.z)*(1.-min(vCut,1.)); vec2 hs = vSz.xy*.5; float glass = 0.; vec3 inner = vec3(0.);
  vec3 V = normalize(vViewPosition); vec3 Vt = vec3(dot(V,normalize(vTg)), dot(V,normalize(vBt)), max(.12, dot(V,normalize(vNormal))));
  int L = 0; vec2 m = uv+off; float metal = 0., rmul = 1., soot = 0.;
  if (vCut>1.5) { // varilla
    c = mix(vec3(.17,.075,.035), vec3(.09,.06,.05), n2.r); gR=.8; gM=.5; diffuseColor.rgb = c;
  } else {
  if (vCut>.5) { L = rc ? 7 : (st==2||st==10||st==6 ? 1 : (st==4||st==11||st==9 ? 8 : 7)); if (st==3) L = 8; }
  else if (st==0) L = 0; else if (st==1) L = 2; else if (st==2||st==10) L = 1; else if (st==6) L = 2; else if (st==4) L = 3; else if (st==7) L = rc ? 5 : 6;
  else if (st==8) L = 0; else if (st==9||st==11||st==3||st==5) L = 8; else L = 2;
  if (vCut<.5 && vLN.z<-.5 && st>0 && st!=8 && st!=7 && st!=10 && st!=11 && st!=9 && st!=4) { L = 2; base = mix(vec3(.62,.58,.50), base, .25)*1.05; }
  if (st==7 && L==6 && an.z<.5) L = 8;
  if (st==1||st==2||st==6||st==10||st==0) m = uv+vec2(0.,off.y); // hiladas continuas
  bool win = front>.5 && (st==1||st==2||st==6);
  // vanos con profundidad real: el marco tapa el vidrio según el ángulo
  if (win) {
    vec2 h = st==6 ? vec2(.74,.70) : vec2(.60,.78); float nx = st==6 ? 0. : hs.x*.48; float side = sign(uv.x+1e-4); vec2 ct = vec2(st==6?0.:side*nx, .12), q = uv-ct;
    float op = rect(q,h,aa); vec2 dq = -Vt.xy/Vt.z*.17, g = q+dq; vec2 ov = abs(g)-h; float rev = op*step(0.,max(ov.x,ov.y)); float sd = seed*13.+side*3.7;
    float lint = (1.-op)*rect(q-vec2(0.,h.y+.11), vec2(h.x+.14,.11), aa), sill = (1.-op)*rect(q+vec2(0.,h.y+.07), vec2(h.x+.13,.07), aa);
    Px w = smp(L, m); c = w.col*mix(vec3(1.),base,w.tint); gN = w.n; gR = w.r;
    if (lint+sill>.01) { Px k = smp(0, m); c = mix(c, k.col*vec3(.50,.47,.42)*(1.+sill*.18), max(lint,sill)); gN = mix(gN, k.n, max(lint,sill)); }
    gN.y += sill*step(uv.y, ct.y-h.y-.11)*-.5;
    c *= 1.-.45*smoothstep(.75,.0,ct.y-h.y-.14-uv.y)*step(uv.y,ct.y-h.y-.14)*smoothstep(h.x+.12,h.x*.2,abs(q.x))*n1.g; // escurrimientos
    c = mix(c, vec3(.42,.39,.35)*(.5+.4*n2.r), rev); gAO = mix(gAO, .55, rev);
    if (op>.5 && rev<.5) {
      float fr = 1.-rect(g, h-vec2(.055), aa); float mu = max(smoothstep(.028+aa.x,.028-aa.x,abs(g.x)), smoothstep(.022+aa.y,.022-aa.y,abs(g.y-h.y*.32))); float f = max(fr,mu);
      vec3 fc = st==2 ? vec3(.10,.105,.11) : (h21(vec2(seed,2.))>.5 ? vec3(.62,.60,.55) : vec3(.20,.15,.11));
      float broken = smoothstep(.30,.62,dmg)*step(.36, texture2D(uNoise,g*.55+sd).b*.75+dmg*.3);
      float on = step(.62, h21(vec2(sd,7.)))*uNight; inner = room(g-vec2(0.,-.1), vec3(-Vt.xy,-Vt.z), vec2(1.9,1.4), 3.4, sd, on);
      float cu = step(.45,h21(vec2(sd,2.))); float cx = h.x*(.35+.5*h21(vec2(sd,4.))); float cm = cu*step(cx, abs(g.x+dq.x*.6)); vec3 cc = mix(vec3(.62,.57,.48), vec3(.40,.30,.26), h21(vec2(sd,6.)))*(.65+.35*sin(g.x*42.)); inner = mix(inner, cc*(.20*(1.-uNight*.9)+on*.6), cm);
      glass = (1.-f)*(1.-broken); inner *= (1.-f); c = mix(vec3(.015), fc*(.85+.2*n2.g), f); gN = vec2(0.); gR = mix(.05,.5,f); if (broken>.5&&f<.5) { gR = 1.; c = vec3(.012); }
      gAO = mix(1., .6, smoothstep(.16,.0,h.y-g.y)*.8+smoothstep(.1,.0,h.x-abs(g.x))*.4);
    }
  } else if (front>.5 && (st==3||st==5)) {
    bool shop = st==5; float N = 3.; float gx = uv.x/hs.x*N*.5+.5; float pane = floor(gx); float my = shop ? -2. : (uv.y+hs.y*.28);
    float fw = shop ? .05 : .045; float ux = 2.*hs.x/N; float mu = max(smoothstep(fw+aa.x,fw-aa.x,abs(fract(gx)-.0)*ux), smoothstep(fw+aa.x,fw-aa.x,(1.-fract(gx))*ux)); mu = max(mu, smoothstep(.04+aa.y,.04-aa.y,abs(my))); mu = max(mu, 1.-rect(uv,hs-.05,aa));
    float sp = shop ? step(hs.y-.62,uv.y) : step(uv.y,-hs.y*.28); float sd = seed*13.; float on = shop ? max(uNight,.35)*step(.2,h21(vec2(sd,7.))) : step(.60,h21(vec2(sd,7.)))*uNight;
    Px w = smp(8,m); vec3 fc = shop ? vec3(.055,.06,.062) : vec3(.42,.43,.43)*(.8+.3*n2.r);
    inner = room(uv-vec2(0.,.1), vec3(-Vt.xy,-Vt.z), vec2(hs.x,1.45), shop?5.:4.5, sd, on); float bl = shop?0.:step(.6,h21(vec2(sd+pane,9.)))*step(hs.y*(.9-h21(vec2(pane,sd))*.9), uv.y); inner = mix(inner, vec3(.42,.41,.38)*(.7+.3*step(.5,fract(uv.y*16.)))*(.22*(1.-uNight*.9)+on*.6), bl);
    if (shop) { float kp = step(uv.y,-hs.y+.38); c = mix(vec3(.02), fc, mu); if (kp>.5) { Px k = smp(0,m); c = k.col*vec3(.22,.21,.2); gN = k.n; gR = .8; } if (sp>.5) { c = base*w.col*.8; float led = smoothstep(.05,.02,abs(uv.y-hs.y+.58)); gE = vec3(1.,.8,.5)*led*(.25+1.6*uNight); gR = .45; gN = w.n; } glass = (1.-mu)*(1.-sp)*(1.-kp); }
    else { c = mix(base*.16, base*.30, sp); c = mix(c, fc, mu); glass = 1.-mu; inner *= 1.-sp; metal = .62*glass; gN = (n2.rg-.5)*.018 + (vec2(h21(vec2(pane,seed)),h21(vec2(seed,pane)))-.5)*.02; c = mix(c, base*1.5+.08, glass*.75); }
    inner *= glass; gR = mix(.38,.045,glass); if (shop&&(sp>.5||uv.y<-hs.y+.38)) gR=.6;
    if (dmg>.02) { float cr = smoothstep(.016,.0,abs(texture2D(uNoise,uv*.23+seed).r-.5)-dmg*.008)*glass; c = mix(c, vec3(.55), cr*.8); gR = mix(gR,.6,cr); }
  } else {
    if (st==12 && an.y<.5) { // horizonte lejano
      vec2 g = vec2(uv.x/2.6, uv.y/3.2), id = floor(g), f = fract(g)-.5, ga = aa/vec2(2.6,3.2); float gl = rect(f,vec2(.31,.29),ga); Px w = smp(0,m*.5); c = base*w.col*.8; c = mix(c, vec3(.05,.065,.075), gl); gR = mix(.9,.12,gl); gE = vec3(1.,.74,.42)*step(.76,h21(id+seed*17.))*gl*uNight*.9; gN = w.n*(1.-gl)*.5;
    } else {
      Px w = smp(L, m); vec3 tn = base; if (st==7&&L==5) tn = vec3(.40,.385,.36); if (st==8) { tn = vLN.z>.5&&vCut<.5 ? vec3(.52,.49,.44) : vec3(.50,.48,.44); }
      if (vCut>.5) { tn = L==1 ? vec3(.40,.17,.10) : vec3(.5,.48,.45); }
      if (st==9 && an.z>.5 && vCut<.5) { float sb = step(hs.y-.24, abs(uv.y)); tn = sb>.5 ? mix(vec3(.03), base, step(.5,fract((uv.x+uv.y)*.9))) : base; }
      c = w.col*mix(vec3(1.),tn,w.tint); gN = w.n; gR = w.r; if (L==3||L==8) metal = .55*w.tint*step(.5,float(L==3||st==11));
      if (st==8 && vLN.z>.5 && vCut<.5) { vec2 g = uv/.6; float j = max(lineg(g.x,.012,aa.x/.6),lineg(g.y,.012,aa.y/.6)); c *= .92+.16*h21(floor(g)+seed); c = mix(c,c*.45,j); gR = .45+.3*n2.r; }
      if (st==10) soot = smoothstep(.45,.9,n1.r)*.55;
    }
  }
  // suciedad, hollín, humedad y grietas por daño
  if (glass<.5) {
    c *= .78+.44*n1.b; c *= 1.-soot; float gr = st==1||st==2||st==6||st==0 ? smoothstep(-hs.y+.55+.5*n1.r, -hs.y, uv.y)*an.z : 0.; c = mix(c, c*vec3(.52,.49,.44), gr*.7*(1.-min(vCut,1.)));
    if (dmg>.03 && vCut<.5) { float cr = abs(n1.g-.5)+abs(n2.g-.5)*.5, k = smoothstep(.012+dmg*.045,.0,cr-.008)*min(1.,dmg*2.2); c *= 1.-.82*k; gN += (n2.rg-.5)*k*1.5; float sp = smoothstep(.60,.70,n2.b*.6+n1.b*.3+dmg*.28-.08)*step(.25,dmg); if (sp>.01 && L!=3 && L!=8) { Px w = smp(7,m); c = mix(c, w.col, sp); gN = mix(gN,w.n,sp); } }
    if (dmg>.4) { float du = smoothstep(.35,.75,n1.r+.2*n2.r); c = mix(c, vec3(.44,.41,.37), du*.38); gR = mix(gR,.97,du*.5); }
  }
  gR = clamp(gR,.04,1.); gM = metal; gE += inner; diffuseColor.rgb = max(c,vec3(0.)); }
}`;
export const NRM = `#include <normal_fragment_maps>
normal = normalize(normal + normalize(vTg)*gN.x + normalize(vBt)*gN.y);`;

export function cityMaterial(u, simple) {
  const m = simple ? new THREE.MeshLambertMaterial({ color: 0xffffff }) : new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 1, metalness: 0 });
  m.onBeforeCompile = (s) => {
    common(s, u);
    s.vertexShader = s.vertexShader.replace('#include <common>', VDECL).replace('#include <begin_vertex>', VMAIN);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', FDECL).replace('#include <color_fragment>', HOLE + FCOL)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gR;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gM;')
      .replace('#include <normal_fragment_maps>', NRM).replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n totalEmissiveRadiance += gE + diffuseColor.rgb*lampL(vWp)*(.35+.65*gAO);')
      .replace('#include <aomap_fragment>', 'reflectedLight.indirectDiffuse *= gAO; reflectedLight.directDiffuse *= mix(1.,gAO,.6);').replace('#include <fog_fragment>', FOG);
  };
  return m;
}

// Maquinaria y mobiliario: PBR por vértice + lodo, polvo y desgaste
export function propMaterial(u, simple, hole, extra = {}) {
  const m = simple ? new THREE.MeshLambertMaterial({ vertexColors: true, ...extra }) : new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 0, ...extra });
  const leaf = !!extra.map; const LEAFHOLE = 'if (uHole.w > 0.) { float zz = vViewPosition.z/max(uHole.z,1.), k = fract(52.9829189*fract(dot(floor(gl_FragCoord.xy),vec2(.06711056,.00583715)))); if (k > smoothstep(.5,.85,zz)) discard; }\n';
  m.onBeforeCompile = (s) => {
    common(s, u);
    s.vertexShader = s.vertexShader.replace('#include <common>', 'attribute vec2 aPBR; varying vec2 vPB; varying vec3 vO; varying vec3 vWp; flat varying vec3 vON;\n#include <common>').replace('#include <begin_vertex>', '#include <begin_vertex>\nvPB = aPBR; vO = position; vON = normal;\n#ifdef USE_INSTANCING\nvWp = (modelMatrix*(instanceMatrix*vec4(transformed,1.))).xyz;\n#else\nvWp = (modelMatrix*vec4(transformed,1.)).xyz;\n#endif\n');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', PARS + 'varying vec2 vPB; varying vec3 vO; varying vec3 vWp; flat varying vec3 vON; float gR; float gM;\n#include <common>')
      .replace('#include <color_fragment>', (leaf ? LEAFHOLE : hole ? HOLE : '') + '#include <color_fragment>\n' + (leaf ? 'gR=.75; gM=0.;' : `gR = vPB.x; gM = vPB.y; if (vPB.x>.08) { vec3 a = abs(vON); vec2 q = a.y>.6 ? vO.xz : (a.x>.6 ? vO.zy : vO.xy); vec3 n1 = texture2D(uNoise,q*.16).rgb, n2 = texture2D(uNoise,q*.9).rgb;
        float mud = smoothstep(.45,-.9,vO.y+n1.r*.9-.3)*smoothstep(.3,.62,n1.g*.6+n2.g*.5), dust = smoothstep(.4,1.,vON.y)*.35*n1.b; float scr = smoothstep(.80,.86,n2.b*.6+n1.r*.5)*step(.5,1.-vPB.x);
        diffuseColor.rgb *= .72+.46*n1.r; diffuseColor.rgb = mix(diffuseColor.rgb, vec3(.09,.085,.08), scr*.5); diffuseColor.rgb = mix(diffuseColor.rgb, vec3(.20,.16,.115)*(.7+.6*n2.r), clamp(mud*.8+dust,0.,1.)); gR = mix(clamp(gR+.16*(n2.g-.5),.05,1.),.95,clamp(mud+dust,0.,1.)); gM *= 1.-mud; }`))
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gR;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gM;').replace('#include <fog_fragment>', FOG);
    s.fragmentShader = s.fragmentShader.replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance += diffuseColor.rgb*lampL(vWp);' + (leaf ? '' : 'if (abs(vPB.x-.07)<.004 && vColor.r>.05) totalEmissiveRadiance += vec3(1.,.66,.34)*9.*uNight;'));
    if (leaf) s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal = normalize(vNormal);').replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n{ float tl = pow(max(dot(normalize(-vViewPosition),uSunV),0.),3.); totalEmissiveRadiance += diffuseColor.rgb*uSunC*(.05+.35*tl); }');
  };
  m.customProgramCacheKey = () => 'prop' + hole + leaf + simple;
  return m;
}

// Suelo: máscara de materiales + humedad + polvo de demolición acumulado
export function groundMaterial(u, simple, map, mask, W) {
  const m = simple ? new THREE.MeshLambertMaterial({ map }) : new THREE.MeshStandardMaterial({ map, roughness: 1 });
  m.onBeforeCompile = (s) => {
    common(s, u); s.uniforms.uMask = { value: mask }; s.uniforms.uStain = u.uStain;
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW; varying vec3 vTg; varying vec3 vBt;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvW=(modelMatrix*vec4(position,1.)).xyz; vTg=(viewMatrix*vec4(1.,0.,0.,0.)).xyz; vBt=(viewMatrix*vec4(0.,0.,1.,0.)).xyz;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', PARS + 'varying vec3 vW; varying vec3 vTg; varying vec3 vBt; uniform sampler2D uMask; uniform sampler2D uStain; vec2 gN; float gR;\n#include <common>')
      .replace('#include <map_fragment>', `#include <map_fragment>
      { vec2 w = vW.xz; vec3 a=texture2D(uNoise,w*.021).rgb, b=texture2D(uNoise,w*.17).rgb; int id = int(texture2D(uMask, w/${W.toFixed(1)}+.5).r*255./20.+.5); int L = id==0 ? 4 : (id==1 ? 9 : (id==2 ? 10 : (id==3 ? 10 : 0)));
        Px p = smp(L, w); vec3 base = diffuseColor.rgb; diffuseColor.rgb = p.col*mix(vec3(1.),base,p.tint)*(.66+.62*a.r)*(.84+.3*b.g); gN = p.n; gR = p.r;
        if (id==0) { float tr = texture2D(uNoise,w*vec2(.05,.05)+.4).b; diffuseColor.rgb *= .82+.3*tr; }
        float pud = smoothstep(.50,.62,a.g*.7+b.r*.3)*uWet*(L==10?0.:1.), damp = uWet*(L==10?.3:1.); diffuseColor.rgb *= 1.-.45*damp; gR = mix(gR,.35,damp*.6); gR = mix(gR,.035,pud); gN *= 1.-pud*.97; diffuseColor.rgb *= 1.-.35*pud;
        float du = texture2D(uStain, w/${W.toFixed(1)}+.5).r; du = smoothstep(.05,.75,du*(.55+.9*b.b)+du*.25); Px q = smp(7,w*.7); diffuseColor.rgb = mix(diffuseColor.rgb, vec3(.40,.375,.34)*(.75+.5*b.r)*mix(vec3(1.),q.col*1.6,.35), du*.88); gR = mix(gR,.98,du); gN = mix(gN,q.n*.6,du*.8); }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gR;').replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance += diffuseColor.rgb*lampL(vW)*(.8+.4*gN.x) + lampL(vW)*(1.-smoothstep(.05,.4,gR))*.05;').replace('#include <normal_fragment_maps>', 'normal = normalize(normal + normalize(vTg)*gN.x + normalize(vBt)*gN.y);').replace('#include <fog_fragment>', FOG);
  };
  return m;
}

const attr = (g, n, a, s) => g.setAttribute(n, new THREE.BufferAttribute(new Float32Array(a), s));
export function boxGeo() {
  const g = new THREE.BoxGeometry(1, 1, 1); attr(g, 'aPanel', g.attributes.position.array, 3); attr(g, 'aCut', new Array(g.attributes.position.count).fill(0), 1); attr(g, 'aRod', new Array(g.attributes.position.count * 3).fill(0), 3); g.deleteAttribute('uv');
  return g;
}
export function pieceGeo(P, i0 = 0) {
  const pos = [], nor = [], pan = [], cut = [], rod = [], n = P.poly.length, rnd = rng(i0 * 91 + 5);
  const v = (x, y, z, nx, ny, nz, c, r = [0, 0, 0]) => { pos.push(x - P.cx, y - P.cy, z); pan.push(x, y, z); nor.push(nx, ny, nz); cut.push(c); rod.push(...r); };
  // varillas: el eje va en espacio del panel y el grosor/largo en metros (aRod)
  const bar = (x, y, z, dx, dy) => {
    const L1 = 0.16 + rnd() * 0.2, L2 = 0.12 + rnd() * 0.3, bx = (rnd() - 0.5) * 0.9, by = (rnd() - 0.5) * 0.9, bz = (rnd() - 0.5) * 1.1, R = 0.016;
    const ax = [[-dx * 0.06, -dy * 0.06, 0], [dx * L1, dy * L1, 0], [dx * L1 + (dx + bx) * L2, dy * L1 + (dy + by) * L2, bz * L2]], sx = -dy, sy = dx;
    for (let s = 0; s < 2; s++) for (let k = 0; k < 3; k++) {
      const a = (k * TAU) / 3, b = ((k + 1) * TAU) / 3, o = (t, w) => [ax[t][0] + sx * Math.cos(w) * R, ax[t][1] + sy * Math.cos(w) * R, ax[t][2] + Math.sin(w) * R], m = (a + b) / 2, N = [sx * Math.cos(m), sy * Math.cos(m), Math.sin(m)];
      for (const [t, w] of [[s, a], [s, b], [s + 1, b], [s, a], [s + 1, b], [s + 1, a]]) v(x, y, z, ...N, 2, o(t, w));
    }
  };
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
  for (let i = 0; i < n; i++) {
    const a = P.poly[i], b = P.poly[(i + 1) % n], dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy); if (l < 0.18) continue;
    if ((Math.abs(a[0]) > 0.499 && Math.abs(a[0] - b[0]) < 1e-3) || (Math.abs(a[1]) > 0.499 && Math.abs(a[1] - b[1]) < 1e-3)) continue;
    const c = l > 0.45 ? 3 : 2; for (let k = 0; k < c; k++) if (rnd() < 0.75) { const t = (k + 0.3 + rnd() * 0.4) / c; bar(a[0] + dx * t, a[1] + dy * t, rnd() < 0.5 ? 0.26 : -0.26, dy / l, -dx / l); }
  }
  const g = new THREE.BufferGeometry(); attr(g, 'aRod', rod, 3); attr(g, 'position', pos, 3); attr(g, 'normal', nor, 3); attr(g, 'aPanel', pan, 3); attr(g, 'aCut', cut, 1);
  return g;
}

export function chipGeo() { // esquirla irregular
  const g = new THREE.IcosahedronGeometry(0.62, 0), p = g.attributes.position, m = new Map(), r = rng(12);
  for (let i = 0; i < p.count; i++) { const k = [p.getX(i), p.getY(i), p.getZ(i)].map((q) => q.toFixed(2)).join(); if (!m.has(k)) m.set(k, 0.62 + r() * 0.6); const s = m.get(k); p.setXYZ(i, p.getX(i) * s, p.getY(i) * s, p.getZ(i) * s); }
  g.computeVertexNormals(); attr(g, 'aPanel', p.array, 3); attr(g, 'aCut', new Array(p.count).fill(1), 1); attr(g, 'aRod', new Array(p.count * 3).fill(0), 3); g.deleteAttribute('uv'); return g;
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

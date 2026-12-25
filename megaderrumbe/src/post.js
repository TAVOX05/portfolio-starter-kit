// Postproceso HDR: oclusión ambiental, resplandor, revelado fílmico y grano.
import * as THREE from 'three';
export const FILM = `
vec3 filmCurve(vec3 x){ vec3 x2=x*x, x4=x2*x2; return 15.5*x4*x2-40.14*x4*x+31.96*x4-6.868*x2*x+.4298*x2+.1191*x-.00232; }
vec3 film(vec3 c){ const mat3 A=mat3(.842479062253094,.0423282422610123,.0423756549057051,.0784335999999992,.878468636469772,.0784336,.0792237451477643,.0791661274605434,.879142973793104), B=mat3(1.19687900512017,-.0528968517574562,-.0529716355144438,-.0980208811401368,1.15190312990417,-.0980434501171241,-.0990297440797205,-.0989611768448433,1.15107367264116);
  c = max(A*c,vec3(0.)); c = clamp((log2(max(c,vec3(1e-6)))+12.47393)/16.5,0.,1.); c = filmCurve(c); c = pow(max(c,vec3(0.)),vec3(1.24)); float l = dot(c,vec3(.2126,.7152,.0722)); c = l+(c-l)*1.12; c = B*c; return clamp(pow(max(c,vec3(0.)),vec3(2.2)),0.,1.); }
`;
THREE.ShaderChunk.tonemapping_pars_fragment = THREE.ShaderChunk.tonemapping_pars_fragment.replace(/vec3 CustomToneMapping\( vec3 color \) \{ return color; \}/, FILM + 'vec3 CustomToneMapping( vec3 color ) { return film( color * toneMappingExposure ); }');
const VS = 'varying vec2 v; void main(){ v=uv; gl_Position=vec4(position.xy,0.,1.); }';
const mat = (fs, u, o = {}) => new THREE.ShaderMaterial({ uniforms: u, vertexShader: VS, fragmentShader: fs, depthTest: false, depthWrite: false, toneMapped: false, ...o });
export class Post {
  constructor(r, samples, ao) {
    this.r = r; this.ao = ao; this.samples = samples; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.sc = new THREE.Scene(); this.sc.add(this.quad); const v = (x) => ({ value: x });
    this.mAO = mat(`varying vec2 v; uniform sampler2D tD; uniform vec4 uP; uniform vec2 uPx;
      float lz(vec2 u){ float d=texture2D(tD,u).r; return uP.z*uP.w/((uP.w-uP.z)*d-uP.w); } vec3 vp(vec2 u){ float z=lz(u); return vec3((u*2.-1.)*uP.xy*-z,z); }
      void main(){ vec3 p=vp(v); if(-p.z>uP.w*.32){ gl_FragColor=vec4(1.,-p.z,0.,1.); return; } vec3 a=vp(v+vec2(uPx.x,0.))-p,b=p-vp(v-vec2(uPx.x,0.)),c=vp(v+vec2(0.,uPx.y))-p,d=p-vp(v-vec2(0.,uPx.y)); vec3 n=normalize(cross(abs(a.z)<abs(b.z)?a:b, abs(c.z)<abs(d.z)?c:d));
        vec2 gc=mod(floor(gl_FragCoord.xy),4.); float g=mod(gc.x*5.+gc.y*7.+gc.x*gc.y*2.,16.)/16.+.03, o=0.; vec2 k=.5/(uP.xy*-p.z);
        for(int i=0;i<${ao};i++){ float fi=float(i)+g, t=fi*2.39996+g*6.28; float R=(i%2==0?.75:3.2)*sqrt((fi+.35)/${ao.toFixed(1)}); vec3 q=vp(v+vec2(cos(t),sin(t))*R*k)-p; float l2=dot(q,q); float rr=i%2==0?1.2:16.; o+=max(0.,dot(q,n)-.012-.0022*-p.z)*max(0.,1.-l2/rr)/(l2+.05)*(i%2==0?1.:3.6); }
        gl_FragColor=vec4(clamp(1.-o*1.9/${ao.toFixed(1)},0.,1.),-p.z,0.,1.); }`, { tD: v(null), uP: v(new THREE.Vector4()), uPx: v(new THREE.Vector2()) });
    this.mBl = mat(`varying vec2 v; uniform sampler2D t; uniform vec2 uPx; void main(){ vec4 c=texture2D(t,v); float s=0.,w=0.; for(int x=-2;x<2;x++) for(int y=-2;y<2;y++){ vec4 q=texture2D(t,v+(vec2(x,y)+.5)*uPx); float k=max(.02,1.-abs(q.g-c.g)/(.25+.02*c.g)); s+=q.r*k; w+=k; } gl_FragColor=vec4(s/w,c.g,0.,1.); }`, { t: v(null), uPx: v(new THREE.Vector2()) });
    this.mDn = mat(`varying vec2 v; uniform sampler2D t; uniform vec2 uPx; uniform float th; void main(){ vec3 c=vec3(0.); float w=0.; for(int x=0;x<2;x++) for(int y=0;y<2;y++){ vec3 q=min(texture2D(t,v+(vec2(x,y)*2.-1.)*uPx).rgb,vec3(40.)); float l=max(q.r,max(q.g,q.b)); if(th>0.) q*=smoothstep(th*.6,th*2.,l); float k=1./(1.+l); c+=q*k; w+=k; } gl_FragColor=vec4(c/w,1.); }`, { t: v(null), uPx: v(new THREE.Vector2()), th: v(0) });
    this.mUp = mat(`varying vec2 v; uniform sampler2D t; uniform vec2 uPx; void main(){ vec3 c=texture2D(t,v).rgb*4.; c+=(texture2D(t,v+vec2(uPx.x,0.)).rgb+texture2D(t,v-vec2(uPx.x,0.)).rgb+texture2D(t,v+vec2(0.,uPx.y)).rgb+texture2D(t,v-vec2(0.,uPx.y)).rgb)*2.; c+=texture2D(t,v+uPx).rgb+texture2D(t,v-uPx).rgb+texture2D(t,v+vec2(uPx.x,-uPx.y)).rgb+texture2D(t,v+vec2(-uPx.x,uPx.y)).rgb; gl_FragColor=vec4(c/16.*.9,1.); }`, { t: v(null), uPx: v(new THREE.Vector2()) }, { });
    Object.assign(this.mUp, { blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneFactor, transparent: true });
    this.mFx = mat(`varying vec2 v; uniform sampler2D tC,tA,tB; uniform float uE,uT,uV; uniform vec2 uPx; ${FILM}
      void main(){ vec3 c=texture2D(tC,v).rgb; vec3 s=(texture2D(tC,v+vec2(uPx.x,0.)).rgb+texture2D(tC,v-vec2(uPx.x,0.)).rgb+texture2D(tC,v+vec2(0.,uPx.y)).rgb+texture2D(tC,v-vec2(0.,uPx.y)).rgb)*.25; c=max(c+clamp(c-s,-.12*c-.004,.16*c+.004),vec3(0.));
        float a=texture2D(tA,v).r; float l=dot(c,vec3(.3,.6,.1)); a=mix(a,1.,smoothstep(.6,3.,l)*.7); c*=mix(vec3(a),vec3(1.),c/(c+1.)*.35*(1.-a)+0.); c+=texture2D(tB,v).rgb*.055;
        vec2 q=v-.5; c*=1.-dot(q,q)*uV; c=film(c*uE); float y=dot(c,vec3(.3,.6,.1)); c*=mix(vec3(.965,1.,1.035),vec3(1.025,1.,.965),smoothstep(.0,.6,y));
        float g=fract(sin(dot(gl_FragCoord.xy+uT*61.7,vec2(12.9898,78.233)))*43758.5453)-.5; c+=g*.012*(1.-y*.7); gl_FragColor=vec4(clamp(c,0.,1.),1.);
        #include <colorspace_fragment>
      }`, { tC: v(null), tA: v(null), tB: v(null), uE: v(1), uT: v(0), uV: v(0.55), uPx: v(new THREE.Vector2()) });
  }
  size(w, h) {
    if (this.w === w && this.h === h) return; this.free(); this.w = w; this.h = h; const H = { type: THREE.HalfFloatType, depthBuffer: false, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter };
    const d = new THREE.DepthTexture(w, h, THREE.UnsignedIntType); this.rt = new THREE.WebGLRenderTarget(w, h, { ...H, depthBuffer: true, depthTexture: d, samples: this.samples });
    const a = Math.ceil(w / 2), b = Math.ceil(h / 2); this.a1 = new THREE.WebGLRenderTarget(a, b, { ...H }); this.a2 = new THREE.WebGLRenderTarget(a, b, { ...H }); this.b = []; for (let i = 1; i <= 5; i++) this.b.push(new THREE.WebGLRenderTarget(Math.max(2, w >> i), Math.max(2, h >> i), { ...H }));
  }
  free() { if (!this.rt) return; this.rt.depthTexture.dispose(); [this.rt, this.a1, this.a2, ...this.b].forEach((t) => t.dispose()); this.rt = null; this.w = 0; }
  pass(m, to) { this.quad.material = m; this.r.setRenderTarget(to); this.r.render(this.sc, this.cam); }
  render(scene, cam, exp, t) {
    const r = this.r, c = r.domElement; this.size(c.width, c.height); r.setRenderTarget(this.rt); r.render(scene, cam); const calls = r.info.render.calls, tris = r.info.render.triangles, ac = r.autoClear, sh = r.shadowMap.autoUpdate; r.shadowMap.autoUpdate = false;
    const P = cam.projectionMatrix.elements, A = this.mAO.uniforms; A.tD.value = this.rt.depthTexture; A.uP.value.set(1 / P[0], 1 / P[5], cam.near, cam.far); A.uPx.value.set(1 / this.w, 1 / this.h); this.pass(this.mAO, this.a1);
    this.mBl.uniforms.t.value = this.a1.texture; this.mBl.uniforms.uPx.value.set(1 / this.a1.width, 1 / this.a1.height); this.pass(this.mBl, this.a2);
    let src = this.rt; for (const [i, b] of this.b.entries()) { const u = this.mDn.uniforms; u.t.value = src.texture; u.uPx.value.set(0.5 / src.width, 0.5 / src.height); u.th.value = i ? 0 : 0.9; this.pass(this.mDn, b); src = b; }
    r.autoClear = false; for (let i = this.b.length - 1; i > 0; i--) { const u = this.mUp.uniforms; u.t.value = this.b[i].texture; u.uPx.value.set(1 / this.b[i].width, 1 / this.b[i].height); this.pass(this.mUp, this.b[i - 1]); } r.autoClear = ac;
    const F = this.mFx.uniforms; F.tC.value = this.rt.texture; F.tA.value = this.a2.texture; F.tB.value = this.b[0].texture; F.uE.value = exp; F.uT.value = t % 10; F.uPx.value.set(1 / this.w, 1 / this.h); this.pass(this.mFx, null); r.shadowMap.autoUpdate = sh; this.calls = calls; this.tris = tris;
  }
}

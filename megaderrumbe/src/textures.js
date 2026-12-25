// Horneado en GPU de materiales PBR en mosaico (sin archivos de imagen).
// Textura A: color/2 en gamma 2 + máscara de tinte · Textura B: normal.xy, rugosidad, altura.
import * as THREE from 'three';
export const LAYERS = 11;
const FS = `precision highp float; varying vec2 vUv; uniform int id; uniform float N; uniform int pass;
float h1(vec2 p){ vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec2 h2(vec2 p){ return vec2(h1(p), h1(p+71.7)); }
float vn(vec2 p, vec2 per){ vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h1(mod(i,per)),h1(mod(i+vec2(1,0),per)),f.x), mix(h1(mod(i+vec2(0,1),per)),h1(mod(i+vec2(1,1),per)),f.x), f.y); }
float vn(vec2 p, float per){ return vn(p, vec2(per)); }
float fbm(vec2 u, float per){ float a=.5,s=0.; for(int i=0;i<5;i++){ s+=a*vn(u*per,per); per*=2.; a*=.5; } return s/.97; }
vec3 wor(vec2 u, float per){ vec2 p=u*per, i=floor(p), f=fract(p); float a=9.,b=9.,id=0.; for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ vec2 g=vec2(x,y), c=mod(i+g,per), o=h2(c+3.1); float d=length(g+o-f); if(d<a){ b=a; a=d; id=h1(c+9.7); } else if(d<b) b=d; } return vec3(a,b,id); }
float ln(float x, float w){ float f=abs(fract(x-.5)-.5); return smoothstep(w*1.6, w*.6, f); }
void mat(vec2 u, out vec3 c, out float h, out float r, out float tint){
  float big=fbm(u,3.), mid=fbm(u+.37,9.), fine=fbm(u+.11,48.); tint=1.; c=vec3(1.); h=.5; r=.85;
  if(id==0){ // concreto colado
    vec3 w=wor(u,46.); float pit=step(w.z,.10)*smoothstep(.24,.06,w.x); float st=vn(vec2(u.x*22.,u.y*2.)+big, vec2(22.,2.));
    float seam=max(ln(u.x*2.,.006),ln(u.y*2.,.006)); vec2 q=abs(fract(u*4.-.5)-.5); float hole=smoothstep(.055,.035,length(q));
    c=vec3(.78+.36*big)*(.9+.2*fine); c*=1.-.28*smoothstep(.55,.95,st)*mid*1.3; c*=1.-.35*pit-.3*seam-.45*hole; c*=mix(vec3(1.),vec3(1.05,1.,.92),mid);
    h=.6+.12*fine+.1*mid-.35*pit-.3*seam-.55*hole; r=.8+.15*fine;
  } else if(id==1){ // ladrillo
    vec2 b=vec2(u.x*8.,u.y*26.); float row=floor(b.y); b.x+=.5*mod(row,2.); vec2 i=vec2(mod(floor(b.x),8.),row), f=fract(b); float k=h1(i), k2=h1(i+31.);
    vec2 e=min(f,1.-f)*vec2(.25,.077); float wob=(fine-.5)*.006; float m=smoothstep(.0035,.0095,min(e.x,e.y)+wob); float chip=step(.86,k2)*smoothstep(.5,.72,mid+fine*.3);
    c=vec3(.72+.62*k)*mix(vec3(1.08,.95,.88),vec3(.9,1.03,1.1),k2)*(.82+.36*fine); c*=1.-.5*step(.93,k); c*=1.-.25*chip; vec3 mo=vec3(.30,.275,.245)*(.7+.6*fine);
    c=mix(mo,c,m); tint=m; h=mix(.12+.14*fine,.7+.16*k+.14*fine-.25*chip,m); r=mix(.95,.78+.12*fine,m);
  } else if(id==2){ // aplanado
    vec3 w=wor(u+vec2(big,mid)*.06,5.); float cr=smoothstep(.016,.0,w.y-w.x)*smoothstep(.56,.70,fbm(u+.7,3.)); float st=vn(vec2(u.x*26.,u.y*2.)+mid,vec2(26.,2.)); float pat=smoothstep(.71,.74,fbm(u+.23,4.));
    c=vec3(.86+.24*big)*(.94+.12*fine); c*=1.-.24*smoothstep(.6,1.,st)*big*1.5; c*=1.-.35*cr; vec3 bare=vec3(.33,.30,.27)*(.75+.5*fine); c=mix(c,bare,pat*.85); tint=1.-pat*.85; h=.6+.22*fine+.1*mid-.2*cr-.16*pat; r=.9;
  } else if(id==3){ // lámina acanalada
    float s=.5+.5*cos(u.x*6.2832*11.); float rs=smoothstep(.6,.74,fbm(u+.4,4.)*.75+.3*vn(vec2(u.x*22.,u.y*2.),vec2(22.,2.))); float bolt=smoothstep(.02,.012,length(vec2(fract(u.x*5.5)-.5,(fract(u.y*2.)-.5)*2.75)*.36)); c=vec3(.88+.2*big)*(.8+.24*s); vec3 ru=mix(vec3(.26,.10,.035),vec3(.13,.05,.025),fine); c=mix(c,ru,rs*.9); c*=1.-.4*bolt; tint=1.-rs*.9; h=s*.9+.06*fine+.1*bolt; r=mix(.42+.15*mid,.95,rs);
  } else if(id==4){ // asfalto
    vec3 w=wor(u,110.); vec3 k=wor(u+vec2(mid,big)*.05,6.); float cr=smoothstep(.022,.0,k.y-k.x)*smoothstep(.52,.62,fbm(u+.6,3.)); float ag=smoothstep(.55,.15,w.x); c=vec3(.62+.5*w.z*ag+.3*big); c*=.8+.35*mid; float oil=smoothstep(.66,.76,fbm(u+.15,5.)); c*=1.-.35*oil; c*=1.-.65*cr; h=.45+.4*ag*(.5+.5*w.z)-.45*cr; r=.93-.06*oil;
  } else if(id==5){ // azotea: gravilla
    vec3 w=wor(u,64.); float d=smoothstep(.6,.1,w.x); c=vec3(.6+.75*w.z)*(.55+.6*d)*(.8+.4*big); float wet=smoothstep(.62,.72,fbm(u+.5,3.)); c*=1.-.35*wet; h=d*(.6+.4*w.z); r=.92-.25*wet;
  } else if(id==6){ // teja de barro
    vec2 b=vec2(u.x*10.,u.y*7.); vec2 i=vec2(mod(floor(b.x),10.),floor(b.y)), f=fract(b); float k=h1(i); float a=abs(f.x-.5)*2.; float dome=sqrt(max(0.,1.-a*a)); float lip=smoothstep(0.,.07,f.y); c=vec3(.68+.6*k)*mix(vec3(1.1,.95,.85),vec3(.85,1.,1.05),h1(i+5.))*(.45+.6*dome)*(.6+.4*lip)*(.8+.4*fine); float mo=smoothstep(.6,.75,fbm(u+.3,6.)); c=mix(c,vec3(.12,.13,.06),mo*.55); tint=1.-mo*.55; h=dome*.75+(1.-f.y)*.25; r=.86;
  } else if(id==7){ // concreto fracturado con agregado
    vec2 q=u+(vec2(mid,big)-.5)*.05; vec3 w=wor(q,13.), z=wor(q+.31,31.); float p1=smoothstep(.46,.36,w.x)*step(.42,w.z), p2=smoothstep(.42,.32,z.x)*step(.5,z.z); vec3 mx=vec3(.47,.445,.41)*(.55+.75*fine); vec3 s1=mix(vec3(.30,.29,.28),vec3(.62,.56,.48),fract(w.z*7.3))*(.75+.4*fine), s2=mix(vec3(.24,.23,.22),vec3(.58,.54,.5),fract(z.z*5.1));
    c=mix(mx,s2,p2*.85); c=mix(c,s1,p1*.9); c*=.6+.7*mid; tint=.0; h=.35*mid+.3*fine+.35*p1*(1.-w.x)+.18*p2; r=.96;
  } else if(id==8){ // acero pintado
    float seam=max(ln(u.x*1.,.004),ln(u.y*2.,.005)); float dr=vn(vec2(u.x*34.,u.y*2.)+mid*.6,vec2(34.,2.)); float rs=smoothstep(.62,.72,fbm(u+.2,5.)*.72+.24*dr+.16*seam); c=vec3(.88+.22*big)*(.96+.08*fine); c*=1.-.2*dr*mid; c*=1.-.35*seam; vec3 ru=mix(vec3(.28,.11,.04),vec3(.10,.045,.025),fine); c=mix(c,ru,rs); tint=1.-rs; vec2 rv=vec2(fract(u.x*24.)-.5,(fract(u.y*2.)-.03)*12.); float riv=smoothstep(.2,.12,length(rv)); h=.55-.3*seam+.25*riv-.2*rs*fine; r=mix(.36+.2*mid,.93,rs);
  } else if(id==9){ // banqueta
    float j=max(ln(u.x*2.,.007),ln(u.y*2.,.007)); vec2 i=floor(u*2.); float k=h1(i); vec3 g=wor(u,9.); float gum=step(g.z,.12)*smoothstep(.12,.08,g.x); vec3 w=wor(u+vec2(big,mid)*.05,4.); float cr=smoothstep(.02,.0,w.y-w.x)*smoothstep(.56,.64,fbm(u+.9,3.)); c=vec3(.8+.16*k+.24*big)*(.86+.28*fine); c*=1.-.5*j-.4*gum-.5*cr; h=.6+.2*fine-.5*j-.35*cr; r=.88;
  } else { // pasto y tierra
    float a=vn(u*vec2(150.,70.),vec2(150.,70.)), b=vn(u.yx*vec2(130.,60.)+7.,vec2(130.,60.)); float g=max(a,b); float so=smoothstep(.62,.80,fbm(u+.4,5.)); c=mix(vec3(.36,.42,.30),vec3(.92,.93,.72),g)*(.7+.6*big); vec3 di=vec3(.20,.145,.09)*(.6+.8*fine); c=mix(c,di,so*.75); tint=1.-so*.75; h=mix(g,.3*fine,so); r=.97; }
}
void main(){ vec3 c; float h,r,t; mat(vUv,c,h,r,t);
  if(pass==0){ gl_FragColor=vec4(sqrt(clamp(c*.5,0.,1.)),t); return; }
  float e=1./N,hx,hy,q; vec3 z; mat(vUv+vec2(e,0.),z,hx,q,t); mat(vUv+vec2(0.,e),z,hy,q,t); vec2 g=vec2(h-hx,h-hy)*N; // pendiente por mosaico
  gl_FragColor=vec4(clamp(g*.0125*.5+.5,0.,1.),r,h); }`;

export function bakeMaterials(renderer, N) {
  const mk = () => { const d = new THREE.DataArrayTexture(new Uint8Array(N * N * 4 * LAYERS), N, N, LAYERS); d.format = THREE.RGBAFormat; d.type = THREE.UnsignedByteType; d.wrapS = d.wrapT = THREE.RepeatWrapping; d.minFilter = THREE.LinearMipmapLinearFilter; d.magFilter = THREE.LinearFilter; d.generateMipmaps = true; d.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy()); return d; };
  const A = mk(), B = mk(), rt = new THREE.WebGLRenderTarget(N, N, { depthBuffer: false }), sc = new THREE.Scene(), cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
  const m = new THREE.ShaderMaterial({ uniforms: { id: { value: 0 }, N: { value: N }, pass: { value: 0 } }, vertexShader: 'varying vec2 vUv; void main(){ vUv=uv; gl_Position=vec4(position.xy,0.,1.); }', fragmentShader: FS, depthTest: false, depthWrite: false });
  sc.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), m));
  for (let l = 0; l < LAYERS; l++) for (const p of [0, 1]) { m.uniforms.id.value = l; m.uniforms.pass.value = p; renderer.setRenderTarget(rt); renderer.render(sc, cam); const t = p ? B : A; renderer.readRenderTargetPixels(rt, 0, 0, N, N, t.image.data.subarray(l * N * N * 4, (l + 1) * N * N * 4)); }
  renderer.setRenderTarget(null); rt.dispose(); m.dispose(); A.needsUpdate = B.needsUpdate = true;
  return [A, B];
}

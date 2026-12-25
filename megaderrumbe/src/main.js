import RAPIER from '@dimforge/rapier3d-simd-compat';
import css from './style.css';
import font from '@fontsource/big-shoulders-display/files/big-shoulders-display-latin-900-normal.woff2';
import * as THREE from 'three';
import { Sim, DT } from './sim.js';
import { Machine, Charges, SPEC } from './machines.js';
import { buildCity } from './city.js';
import { View, QUAL } from './view.js';
import { Audio } from './audio.js';
import { MISSIONS, FREE, RUSH, UPS, upCost, MAXUP, PRICE } from './missions.js';
import { MAT } from './buildings.js';
import { clamp, angDiff } from './util.js';

document.head.insertAdjacentHTML('beforeend', `<style>@font-face{font-family:"Big Shoulders Display";font-weight:900;src:url(${font}) format("woff2")}${css}</style>`);
const $ = (s, r = document) => r.querySelector(s), ui = $('#ui'), canvas = $('#gl');
const money = (n) => '$' + Math.round(n).toLocaleString('es-MX');
const mobile = matchMedia('(pointer:coarse)').matches;
// ───────────── Progreso ─────────────
const KEY = 'megaderrumbe-v1';
const save = Object.assign({ cash: 0, stars: {}, own: { dozer: 1 }, up: { motor: 0, impact: 0, armor: 0, c4: 0 }, rush: 0, last: 'dozer', q: 'alta', snd: true, mus: true, slow: true, vib: true, sens: 1, seen: false }, (() => { try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; } })());
const store = () => { try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* sin almacenamiento */ } };
const snd = new Audio(); snd.on = save.snd; snd.music = save.mus;
const vib = (n) => { if (save.vib && navigator.vibrate) try { navigator.vibrate(n); } catch { /* */ } };

let view, sim, city, machine, charges, G = null, mode = 'menu', acc = 0, thumbs = {}, mission = null;
const inp = { jx: 0, jy: 0, a: false, b: false, keys: {}, look: 9, moved: false };

// ───────────── Mundo ─────────────
function makeSim() { const q = QUAL[save.q]; return new Sim(RAPIER, { maxShards: q.shards, maxChunks: q.chunks, hull: q.hull, iters: q.iters }); }
function wire() {
  const near = (x, z) => { const t = view.tgt; return clamp(1.15 - Math.hypot(x - t.x, z - t.z) / 85, 0.12, 1); };
  sim.on('unstatic', (b, els) => view.unstatic(b, els));
  sim.on('fade', (s) => view.fades.push({ s, t: 0 }));
  sim.on('break', (e, p, v, sp) => { view.onBreak(e, p, v, sp); snd.play(MAT[e.mat].snd, (0.45 + Math.min(0.5, e.mass / 4000)) * near(p.x, p.z)); if (G) { G.combo++; G.ct = 1.5; G.best = Math.max(G.best, G.combo); } if (e.mass > 1500) view.addShake(0.035, p.x, p.z); });
  sim.on('crush', (s, p) => { if (Math.random() < 0.5) view.dust(p.x, p.y, p.z, 1, 1.5, 2, 0xbdb3a4, 0.4); });
  sim.on('cash', (b, v) => { if (G) G.cash += v * G.mult; });
  sim.on('boom', (x, y, z, R) => { view.boom(x, y, z, R); snd.play('boom'); vib(90); });
  sim.on('creak', (x, y, z) => { snd.play('creak', near(x, z)); view.dust(x, y, z, 1, 1.4, 1, 0xbdb3a4, 0.35); });
  sim.on('collapse', (b, ch) => {
    const big = Math.min(1, ch.mass / 300000); snd.rumble(0.35 + big * 0.65); view.stain(b.x, b.z, b.rad * (1.3 + big), 0.3); view.stain(b.x, b.z, b.rad * 2.2, 0.16); view.addShake(0.35 + big * 0.5, b.x, b.z); vib([40, 40, 60 + big * 160]);
    const n = view.q.parts > 300 ? 5 : 3; for (let i = 0; i < 14 + big * 22; i++) sim.after(0.4 + i * 0.15, () => { const a = Math.random() * 6.28; view.dust(b.x + Math.cos(a) * b.rad * 0.7, 0.8, b.z + Math.sin(a) * b.rad * 0.7, n > 3 ? 3 : 2, 4 + big * 4, 5 + big * 6.5, 0xb8ab97, 0.62, 5.5); });
    if (G && G.live && ch.mass > 45000) { if (save.slow && G.slowCd <= 0) { G.slow = 1.3; G.slowCd = 9; } toast(ch.mass > 250000 ? 'DERRUMBE TOTAL' : 'COLAPSO'); }
  });
  sim.on('thud', (a, b, J) => { const o = a.t === 'el' ? a : b, big = Math.min(1, J / 160000); if (o.t !== 'el') { snd.play('thud', 0.25); return; } const p = sim.worldPos(o.e); snd.play('thud', (0.3 + big * 0.7) * near(p.x, p.z)); if (big > 0.2) view.addShake(big * 0.12, p.x, p.z); });
  sim.on('toolhit', () => { snd.play('thud', 0.6); view.addShake(0.13); vib(18); });
  sim.on('swing', (v) => snd.play('swing', v)); sim.on('winch', () => snd.play('winch')); sim.on('slam', (p) => { if (p.y < 1.6) { view.dust(p.x, 0.4, p.z, 3, 1.6, 4); snd.play('thud', 0.6); view.addShake(0.16); } });
  sim.on('stick', () => snd.play('beep')); sim.on('hurt', (n) => { if (G) G.red = Math.min(0.8, 0.25 + n * 0.05); snd.play('metal', 0.8); vib(40); });
  sim.on('dead', () => { snd.play('fail'); if (G) onDead(); });
  sim.on('propfree', (p) => { snd.play(p.type === 'tree' ? 'wood' : 'metal', 0.6); if (p.type === 'hydrant') { const { x, z } = p; view.emit.push({ t: 14, f: () => { for (let i = 0; i < 3; i++) view.parts.add({ x, y: 0.3, z, vx: (Math.random() - 0.5) * 2, vy: 9 + Math.random() * 3, vz: (Math.random() - 0.5) * 2, drag: 0.2, g: -11, s0: 0.5, s1: 1.5, a: 0.6, life: 1.5, r: 0.8, gg: 0.92, b: 1 }); } }); } });
  sim.on('propwreck', (p) => { const t = p.body.translation(); snd.play('metal', near(t.x, t.z)); snd.play('glass', 0.5); view.spark(t.x, t.y, t.z, 8); view.chip(t.x, t.y, t.z, 6, [0.6, 0.8, 0.85], { x: 0, y: 2, z: 0 }, 5, 0.14, 11); if (p.type === 'car' || p.type === 'bus') view.emit.push({ t: 10, f: () => { if (p.dead) return; const q = p.tr.b; view.dust(q[0], q[1] + 0.6, q[2], 1, 0.9, 0.5, 0x3a3734, 0.5, 2.4); } }); });
}
function loadWorld(m, seed) { sim = makeSim(); city = buildCity(sim, seed ? { ...m, seed } : m); view.load(sim, city, m.tod); wire(); machine = null; charges = new Charges(sim); }
function spawn(type, at) { const s = at || city.spawn; machine = new Machine(sim, type, s.x, s.z, s.yaw, save.up); view.setMachine(machine); view.orbit = false; view.cd = 14; }

// ───────────── Partida ─────────────
function start(m, type) {
  mission = m; save.last = type; store(); snd.init(); loadWorld(m, m.goal === 'rush' ? 1 + ((Math.random() * 900) | 0) : 0); spawn(type);
  const free = m.goal === 'free';
  G = { m, type, t: m.time || 0, cash: 0, mult: 1, combo: 0, ct: 0, best: 0, slow: 0, slowCd: 2, red: 0, live: true, wait: 0, c4: free ? Infinity : m.c4 + save.up.c4, win: 0, over: 0 };
  mode = 'play'; acc = 0; hud(); if (m.goal !== 'free') toast(m.name.toUpperCase());
}
const share = (b) => sim.settle(b);
function onDead() { if (G.m.goal === 'free' || G.m.goal === 'rush') { toast('MÁQUINA DESTRUIDA'); G.re = 2.6; } else fail('Tu máquina quedó destruida.'); }
function fail(why) { if (!G.live) return; G.live = false; G.over = 1.6; G.why = why; toast('PERMISO REVOCADO'); snd.play('fail'); }
function rules(dt) {
  const m = G.m; if (!G.live) { G.over -= dt; if (G.over <= 0 && mode === 'play') finish(); return; }
  if (G.re > 0) { G.re -= dt; if (G.re <= 0) { const p = machine.pos(); sim.movers.delete(machine); if (machine.ball) { sim.movers.delete(machine.ball); sim.world.removeRigidBody(machine.ball.body); } if (machine.tool) sim.world.removeRigidBody(machine.tool); sim.world.removeRigidBody(machine.body); spawn(G.type, { ...city.spawn, z: clamp(p.z, -80, 80) }); } }
  if (m.time) { G.t -= dt; if (G.t <= 0) { G.t = 0; if (m.goal === 'rush') { G.live = false; G.ok = true; G.over = 1.2; toast('TIEMPO'); return; } if (!G.win) return fail('Se acabó el tiempo.'); } }
  for (const b of city.protect) if (share(b) > 0.15) return fail(`Dañaste una construcción protegida: ${b.meta.name}.`);
  let p = 0; if (m.goal === 'target') { p = city.targets.reduce((a, b) => a + Math.min(1, share(b) / m.pct), 0) / city.targets.length; } else if (m.goal === 'cash') p = Math.min(1, G.cash / m.cash); G.p = p;
  if (p >= 1 && !G.win && m.goal !== 'free' && m.goal !== 'rush') { G.win = 1; G.left = G.t; snd.play('cash'); }
  if (G.win) { G.win += dt; if (G.win > 5) { G.live = false; G.ok = true; G.over = 0.4; } }
}
function finish() {
  mode = 'end'; const m = G.m; let stars = 0, pay = Math.round(G.cash * 0.02);
  if (m.goal === 'rush') { G.rec = G.cash > save.rush; save.rush = Math.max(save.rush, Math.round(G.cash)); }
  else if (G.ok) { stars = 1 + (G.left / m.time > 0.35 ? 1 : 0) + (machine.hp / machine.maxHp >= 0.5 ? 1 : 0); const old = save.stars[m.id] || 0; pay += old ? Math.round(m.reward * 0.25) : m.reward; pay += Math.max(0, stars - old) * 500; save.stars[m.id] = Math.max(old, stars); }
  save.cash += pay; store(); result(stars, pay);
}

// ───────────── Interfaz ─────────────
const set = (h) => { ui.innerHTML = h; };
const on = (s, f) => ui.querySelectorAll(s).forEach((e) => (e.onclick = (ev) => { snd.init(); snd.play('click'); f(e, ev); }));
const starTxt = (n) => '★'.repeat(n) + '☆'.repeat(3 - n);
const total = () => Object.values(save.stars).reduce((a, b) => a + b, 0);
function home() {
  if (mode !== 'menu' || !sim || !view.orbit) { G = null; mode = 'menu'; loadWorld(FREE); view.orbit = true; } mode = 'menu';
  set(`<div class="scr home"><div><h1>MEGA<span>DERRUMBE</span></h1><p>Quita lo que sostiene y deja que la gravedad termine el trabajo.</p><div class="menu">
  <button class="go" data-k="jobs">Contratos <small>${total()}/30 ★</small></button><button data-k="free">Caos libre <small>sin límites</small></button><button data-k="rush">Contrarreloj <small>${save.rush ? 'récord ' + money(save.rush) : '3 minutos'}</small></button>
  <div class="two"><button data-k="shop">Taller</button><button data-k="opts">Ajustes</button></div></div></div></div>`);
  on('[data-k]', (e) => ({ jobs, free: () => permit(FREE), rush: () => permit(RUSH), shop, opts })[e.dataset.k]());
}
const head = (t) => `<header><button class="back">Volver</button><h2>${t}</h2><span class="wal n">${money(save.cash)}</span></header>`;
function jobs() {
  const open = (i) => i === 0 || save.stars[MISSIONS[i - 1].id];
  set(`<div class="scr dim"><div class="sheet">${head('Contratos de demolición')}<div class="body"><div class="jobs">${MISSIONS.map((m, i) => `<button class="job ${save.stars[m.id] ? 'done' : ''}" data-i="${i}" ${open(i) ? '' : 'disabled'}><b>${m.name}</b><div><span class="n">${open(i) ? money(m.reward) : 'Termina el anterior'}</span>${save.stars[m.id] ? `<span class="st">${starTxt(save.stars[m.id])}</span>` : ''}</div></button>`).join('')}</div></div></div></div>`);
  on('.back', home); on('.job', (e) => permit(MISSIONS[+e.dataset.i]));
}
function permit(m) {
  const all = m.goal === 'free' || m.goal === 'rush'; let sel = all || save.own[save.last] ? save.last : 'dozer';
  const goal = m.goal === 'target' ? `Demoler ${m.force ? Object.values(m.force).filter((f) => f.target).length : 1} estructura(s) al ${m.pct * 100}%` : m.goal === 'cash' ? `Causar ${money(m.cash)} en daños` : m.goal === 'rush' ? 'Máximo daño posible' : 'Ninguno. Rompe lo que quieras';
  const draw = () => {
    set(`<div class="scr dim"><div class="sheet">${head(m.goal === 'free' || m.goal === 'rush' ? m.name : 'Permiso de demolición')}<div class="body"><div class="perm"><div><h3>${m.name}</h3><p>${m.brief}</p><dl><dt>Objetivo</dt><dd>${goal}</dd><dt>Tiempo</dt><dd class="n">${m.time ? fmt(m.time) : 'Sin límite'}</dd><dt>Explosivos</dt><dd>${m.c4 === Infinity ? 'Ilimitados' : m.c4 + save.up.c4}</dd>${m.reward ? `<dt>Pago</dt><dd class="n">${money(m.reward)}</dd>` : ''}</dl></div>
    <div><div class="machs">${Object.keys(SPEC).map((k) => { const s = SPEC[k], ok = all || save.own[k]; return `<button class="mach ${k === sel ? 'on' : ''}" data-m="${k}" ${ok ? '' : 'disabled'}><img src="${thumbs[k]}" alt=""><div><b>${s.name}</b><span>${ok ? s.desc : 'Cómprala en el taller por ' + money(PRICE[k])}</span></div></button>`; }).join('')}</div><button class="cta">Empezar demolición</button></div></div></div></div></div>`);
    on('.back', all ? home : jobs); on('.mach', (e) => { const y = $('.body').scrollTop; sel = e.dataset.m; draw(); $('.body').scrollTop = y; }); on('.cta', () => { loading(() => start(m, sel)); });
  }; draw();
}
function loading(f) { set('<div class="scr dim"><h2 style="margin:auto;font-size:34px">Levantando la ciudad…</h2></div>'); setTimeout(f, 40); }
function shop() {
  set(`<div class="scr dim"><div class="sheet">${head('Taller')}<div class="body"><div class="shop"><div><h3>Maquinaria</h3><div class="machs">${Object.keys(SPEC).map((k) => `<div class="mach"><img src="${thumbs[k]}" alt=""><div><b>${SPEC[k].name}</b>${save.own[k] ? `<span>${SPEC[k].tag}. En tu flotilla.</span>` : `<button class="buy n" data-b="${k}" ${save.cash >= PRICE[k] ? '' : 'disabled'}>${money(PRICE[k])}</button>`}</div></div>`).join('')}</div></div>
  <div><h3>Mejoras para toda la flotilla</h3>${UPS.map((u) => { const n = save.up[u.id], c = upCost(n); return `<div class="up"><div><b>${u.name}</b><small>${u.desc}</small><div class="pips">${Array.from({ length: MAXUP }, (_, i) => `<i class="${i < n ? 'f' : ''}"></i>`).join('')}</div></div>${n >= MAXUP ? '<b>Máximo</b>' : `<button class="buy n" data-u="${u.id}" ${save.cash >= c ? '' : 'disabled'}>${money(c)}</button>`}</div>`; }).join('')}</div></div></div></div></div>`);
  on('.back', home); on('[data-b]', (e) => { save.cash -= PRICE[e.dataset.b]; save.own[e.dataset.b] = 1; store(); snd.play('cash'); shop(); }); on('[data-u]', (e) => { const u = e.dataset.u; save.cash -= upCost(save.up[u]); save.up[u]++; store(); snd.play('cash'); shop(); });
}
function opts() {
  const seg = (k, o) => `<div class="seg">${o.map(([v, t]) => `<button data-o="${k}" data-v='${JSON.stringify(v)}' class="${save[k] === v ? 'on' : ''}">${t}</button>`).join('')}</div>`, yn = [[true, 'Sí'], [false, 'No']];
  set(`<div class="scr dim"><div class="sheet" style="width:min(640px,100%)">${head('Ajustes')}<div class="body">
  <div class="opt"><div><b>Calidad</b><small>Cambia sombras, resolución y cantidad de escombro</small></div>${seg('q', [['baja', 'Baja'], ['media', 'Media'], ['alta', 'Alta'], ['ultra', 'Ultra']])}</div>
  <div class="opt"><b>Sonido</b>${seg('snd', yn)}</div><div class="opt"><b>Música</b>${seg('mus', yn)}</div><div class="opt"><b>Vibración</b>${seg('vib', yn)}</div>
  <div class="opt"><div><b>Cámara lenta</b><small>Se activa en los colapsos grandes</small></div>${seg('slow', yn)}</div><div class="opt"><b>Sensibilidad de cámara</b>${seg('sens', [[0.6, 'Baja'], [1, 'Media'], [1.6, 'Alta']])}</div></div></div></div>`);
  on('.back', home); on('[data-o]', (e) => { const k = e.dataset.o, v = JSON.parse(e.dataset.v); if (save[k] === v) return; save[k] = v; store(); snd.setOn(save.snd); snd.music = save.mus; if (k === 'q') { location.reload(); return; } opts(); });
}
const fmt = (t) => `${(t / 60) | 0}:${String(Math.floor(t % 60)).padStart(2, '0')}`;
let H = {};
function hud() {
  const s = SPEC[G.type], m = G.m;
  set(`<div class="hud"><div class="red"></div><div class="goal"><b>${m.goal === 'target' ? 'Demoler objetivo' : m.goal === 'cash' ? 'Causar ' + money(m.cash) : m.name}</b><small></small>${m.goal === 'target' || m.goal === 'cash' ? '<div class="bar pr"><i></i></div>' : ''}<div class="bar hp"><i></i></div></div>
  <div class="mid"><div class="t n"></div><div class="c n"></div></div><div class="combo n"></div><button class="pau" aria-label="Pausa"></button><div class="arrow" hidden></div><div class="toast"></div>
  <button class="act a">${s.a}<svg viewBox="0 0 104 104"><circle cx="52" cy="52" r="49" stroke-dasharray="308"/></svg></button><button class="act b">${s.b}</button><button class="act c">C4<small class="n"></small></button><button class="act d" hidden>DETONAR</button><div class="joy" hidden><i></i></div>
  ${save.seen ? '' : mobile ? '<div class="hint l">Arrastra aquí para conducir</div><div class="hint r">Arrastra para mirar</div>' : '<div class="hint l" style="width:60vw;left:20vw">WASD conduce · arrastra para mirar · Espacio, E: herramientas · Q: C4 · F: detonar</div>'}</div>`);
  H = { small: $('.goal small'), pr: $('.pr i'), hp: $('.hp i'), hpb: $('.hp'), t: $('.mid .t'), c: $('.mid .c'), combo: $('.combo'), arrow: $('.arrow'), red: $('.red'), c4: $('.act.c small'), cb: $('.act.c'), det: $('.act.d'), ring: $('.act.a circle'), a: $('.act.a'), b: $('.act.b'), joy: $('.joy'), toast: $('.toast') };
  const hold = (el, k) => { const up = (e) => { if (e.pointerId !== el._p) return; el._p = undefined; inp[k] = false; el.classList.remove('dn'); }; el.onpointerdown = (e) => { e.preventDefault(); el._p = e.pointerId; try { el.setPointerCapture(e.pointerId); } catch { /* */ } inp[k] = true; el.classList.add('dn'); snd.init(); }; el.onpointerup = el.onpointercancel = up; };
  hold(H.a, 'a'); hold(H.b, 'b'); H.cb.onpointerdown = (e) => { e.preventDefault(); throwC4(); }; H.det.onpointerdown = (e) => { e.preventDefault(); boom(); }; $('.pau').onclick = pause; H.cache = {}; view._scorched = 0;
}
function throwC4() { if (mode !== 'play' || !G.live || machine.dead) return; if (G.c4 <= 0) { toast('SIN CARGAS'); return; } G.c4--; charges.throw(machine, view.yaw, view.pitch); snd.play('swing', 0.6); }
function boom() { if (mode === 'play' && charges.list.length) charges.detonate(1 + save.up.c4 * 0.08); }
let tt = 0; function toast(s) { if (!H.toast) return; H.toast.textContent = s; H.toast.style.opacity = 1; tt = 1.5; }
function put(k, el, v, f) { if (H.cache[k] === v) return; H.cache[k] = v; f(el, v); }
const txt = (e, v) => (e.textContent = v), sx = (e, v) => (e.style.transform = `scaleX(${v})`);
const V = new THREE.Vector3();
function drawHud(dt) {
  const m = G.m; if (!H.t) return; if (tt > 0 && (tt -= dt) <= 0) H.toast.style.opacity = 0;
  put('t', H.t, m.time ? fmt(G.t) : '', (e, v) => { txt(e, v); e.classList.toggle('low', !!m.time && G.t < 20); }); put('c', H.c, money(G.cash), txt);
  put('s', H.small, m.goal === 'target' ? `${Math.round((G.p || 0) * 100)}% del objetivo` : m.goal === 'cash' ? `${Math.round((G.p || 0) * 100)}%` : m.goal === 'rush' ? (save.rush ? 'Récord ' + money(save.rush) : 'Sin récord todavía') : 'Blindaje de la máquina', txt);
  if (H.pr) put('p', H.pr, +(G.p || 0).toFixed(3), sx); const h = machine.hp / machine.maxHp; put('h', H.hp, +h.toFixed(2), (e, v) => { sx(e, v); H.hpb.classList.toggle('low', v < 0.35); });
  put('co', H.combo, G.combo >= 6 ? `${G.combo} piezas  ×${G.mult}` : '', (e, v) => { if (v) txt(e, v); e.style.opacity = v ? 1 : 0; });
  put('n', H.c4, G.c4 === Infinity ? '∞' : G.c4, txt); put('d', H.det, charges.list.length > 0, (e, v) => (e.hidden = !v)); put('f', H.ring, Math.round(308 * (1 - (machine.type === 'dozer' ? machine.fuel : machine.type === 'crane' ? machine.charge : 0))), (e, v) => (e.style.strokeDashoffset = v));
  G.red *= Math.exp(-dt * 3); put('r', H.red, +G.red.toFixed(2), (e, v) => (e.style.opacity = v));
  let best = null, bd = 1e9; const o = machine.tr.o; for (const b of city.targets) if (share(b) < m.pct) { const d = Math.hypot(b.x - o[0], b.z - o[2]); if (d < bd) { bd = d; best = b; } }
  H.arrow.hidden = !best; if (best) { V.set(best.x, Math.min(best.h + 2.5, 9), best.z).project(view.cam); let x = V.x, y = V.y; if (V.z > 1) { x = -x; y = -0.9; x = x < 0 ? -1 : 1; } x = clamp(x, -0.8, 0.8); y = clamp(y, -0.1, 0.3); H.arrow.style.transform = `translate(${((x + 1) / 2) * innerWidth}px,${((1 - y) / 2) * innerHeight}px) translate(-50%,-100%)`; put('ar', H.arrow, `OBJETIVO ${Math.round(bd)} m`, txt); }
}
function pause() {
  if (mode !== 'play') return; mode = 'pause'; inp.a = inp.b = false; inp.jx = inp.jy = 0; const d = document.createElement('div'); d.className = 'scr dim'; d.innerHTML = `<div class="sheet res"><header><h2>Pausa</h2></header><div class="body"><h3>${G.m.name}</h3><p>${G.m.brief}</p><div class="row"><button class="p" data-p="go">Continuar</button><button data-p="re">Reiniciar</button></div><div class="row" style="grid-template-columns:1fr"><button data-p="out">Salir al menú</button></div></div></div>`; ui.append(d);
  on('[data-p]', (e) => { const k = e.dataset.p; if (k === 'go') resume(); else if (k === 're') loading(() => start(G.m, G.type)); else loading(() => { mode = 'x'; home(); }); });
}
function resume() { ui.querySelector('.scr.dim')?.remove(); mode = 'play'; last = performance.now(); }
function result(stars, pay) {
  const m = G.m, i = MISSIONS.indexOf(m), nx = G.ok && i >= 0 ? MISSIONS[i + 1] : null, rush = m.goal === 'rush';
  set(`<div class="scr dim"><div class="sheet res"><header><h2>${rush ? 'Contrarreloj' : 'Acta de demolición'}</h2>${stars ? `<span class="st" style="font-size:28px">${starTxt(stars)}</span>` : ''}</header><div class="body"><h3>${m.name}</h3>${G.why ? `<p>${G.why}</p>` : ''}<dl><dt>Daños causados</dt><dd class="n">${money(G.cash)}</dd><dt>Mejor racha</dt><dd class="n">${G.best} piezas</dd>${G.ok && !rush ? `<dt>Tiempo restante</dt><dd class="n">${fmt(G.left)}</dd>` : ''}<dt>Pago recibido</dt><dd class="n">${money(pay)}</dd></dl>
  ${G.ok && !rush && stars < 3 ? '<p style="margin-top:10px;color:#3e5442">Tres estrellas: termina con 35% del tiempo y la mitad del blindaje.</p>' : ''}<div class="row"><button class="p" data-e="${nx ? 'nx' : 're'}">${nx ? 'Siguiente contrato' : 'Repetir'}</button><button data-e="${nx ? 're' : 'out'}">${nx ? 'Repetir' : 'Salir al menú'}</button></div>${nx ? '<div class="row" style="grid-template-columns:1fr"><button data-e="out">Salir al menú</button></div>' : ''}</div><div class="stamp">${rush ? (G.rec ? 'RÉCORD' : 'CERRADO') : G.ok ? 'DEMOLIDO' : 'REVOCADO'}</div></div></div>`);
  setTimeout(() => snd.play('stamp'), 380); on('[data-e]', (e) => { const k = e.dataset.e; if (k === 'nx') permit(nx); else if (k === 're') loading(() => start(m, G.type)); else loading(() => { mode = 'x'; home(); }); });
}

// ───────────── Entrada ─────────────
const ptr = new Map();
canvas.addEventListener('pointerdown', (e) => {
  snd.init(); if (mode !== 'play') return; try { canvas.setPointerCapture(e.pointerId); } catch { /* */ }
  const joy = e.pointerType !== 'mouse' && e.clientX < innerWidth * 0.42 && ![...ptr.values()].some((p) => p.joy); ptr.set(e.pointerId, { joy, x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY });
  if (joy) { H.joy.hidden = false; H.joy.style.left = e.clientX + 'px'; H.joy.style.top = e.clientY + 'px'; H.joy.firstChild.style.transform = ''; hint('l'); }
});
canvas.addEventListener('pointermove', (e) => {
  const p = ptr.get(e.pointerId); if (!p || mode !== 'play') return;
  if (p.joy) { let x = e.clientX - p.x0, y = e.clientY - p.y0; const l = Math.hypot(x, y), R = 54; if (l > R) { x *= R / l; y *= R / l; } inp.jx = x / R; inp.jy = -y / R; H.joy.firstChild.style.transform = `translate(${x}px,${y}px)`; }
  else { const k = (0.0052 * save.sens * 900) / Math.max(600, innerWidth); view.yaw -= (e.clientX - p.x) * k; view.pitch = clamp(view.pitch + (e.clientY - p.y) * k * 0.8, -0.06, 1.15); p.x = e.clientX; p.y = e.clientY; inp.look = 0; hint('r'); }
});
const end = (e) => { const p = ptr.get(e.pointerId); if (!p) return; ptr.delete(e.pointerId); if (p.joy) { inp.jx = inp.jy = 0; if (H.joy) H.joy.hidden = true; } };
canvas.addEventListener('pointerup', end); canvas.addEventListener('pointercancel', end);
function hint(k) { const h = ui.querySelector('.hint.' + k); if (h) { h.style.opacity = 0; setTimeout(() => h.remove(), 500); if (ui.querySelectorAll('.hint').length < 2) { save.seen = true; store(); } } }
addEventListener('keydown', (e) => { if (e.repeat) return; inp.keys[e.code] = 1; if (mode === 'play') { if (e.code === 'KeyQ') throwC4(); if (e.code === 'KeyF') boom(); if (e.code === 'Space') e.preventDefault(); hint('l'); } if (e.code === 'Escape' || e.code === 'KeyP') back(); });
addEventListener('keyup', (e) => { delete inp.keys[e.code]; }); addEventListener('blur', () => { inp.keys = {}; });
document.addEventListener('visibilitychange', () => { if (document.hidden) { pause(); snd.ctx?.suspend(); } else snd.ctx?.resume(); }); addEventListener('contextmenu', (e) => e.preventDefault());
addEventListener('resize', () => view && view.resize());
function back() { if (mode === 'play') { pause(); return true; } if (mode === 'pause') { resume(); return true; } const b = ui.querySelector('.back'); if (b) { b.click(); return true; } return false; }
window.__back = back;
function drive(dt) {
  const K = inp.keys, I = machine.input; let x = inp.jx + ((K.KeyD || K.ArrowRight) ? 1 : 0) - ((K.KeyA || K.ArrowLeft) ? 1 : 0), y = inp.jy + ((K.KeyW || K.ArrowUp) ? 1 : 0) - ((K.KeyS || K.ArrowDown) ? 1 : 0); const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; }
  const s = Math.sin(view.yaw), c = Math.cos(view.yaw); I.x = s * y - c * x; I.z = c * y + s * x; I.yaw = view.yaw; I.pitch = view.pitch; I.a = inp.a || !!K.Space; I.b = inp.b || !!K.KeyE; inp.look += dt;
  if (machine.type === 'dozer' && inp.look > 1.1 && Math.abs(machine.speed) > 1.5 && machine.speed > 0) view.yaw += angDiff(machine.turret, view.yaw) * (1 - Math.exp(-dt * 1.5));
}
// ───────────── Bucle ─────────────
let last = performance.now(), ft = 16, fc = 0;
function step() { charges.step(DT); sim.step(); }
function frame(now) {
  requestAnimationFrame(frame); let dt = Math.min(0.1, (now - last) / 1000); last = now; if (mode === 'boot' || !sim) return; tick(dt);
  ft += (dt * 1000 - ft) * 0.05; if (++fc > 40 && mode === 'play') { fc = 0; const s = view.scale; if (ft > 48 && view.post) { view.post.free(); view.post = null; view.resize(); ft = 30; } else if (ft > 24 && s > 0.6) view.scale = Math.max(0.6, s - (ft > 34 ? 0.2 : 0.1)); else if (ft > 27 && view.post) { view.post.free(); view.post = null; view.resize(); } else if (ft < 17.5 && s < 1) view.scale = Math.min(1, s + 0.06); if (s !== view.scale) view.resize(); }
}
function tick(dt) {
  let ts = 1; const run = mode === 'play' || mode === 'end' || mode === 'menu';
  if (G && mode === 'play') { drive(dt); G.slowCd -= dt; if (G.slow > 0) { G.slow -= dt; ts = G.slow > 0.35 ? 0.32 : 0.32 + (0.35 - G.slow) * 1.9; } G.ct -= dt * ts; if (G.ct <= 0) G.combo = 0; G.mult = Math.min(5, 1 + Math.floor(G.combo / 12) * 0.5); rules(dt * ts); }
  if (run && mode !== 'menu') { acc += dt * ts; let n = 0; const t0 = performance.now(); while (acc >= DT && n < 4) { step(); acc -= DT; n++; if (performance.now() - t0 > 22) break; } if (acc > DT) acc = DT; }
  if (mode !== 'pause') view.sync(mode === 'menu' ? 1 : clamp(acc / DT, 0, 1), dt * ts, charges, { marks: mode === 'play' });
  if (G && mode === 'play') drawHud(dt); snd.tick(dt, mode === 'play' && machine && !machine.dead, machine ? machine.throttle || 0 : 0, machine && machine.turbo); view.render();
}
function makeThumbs() { // retratos de las máquinas con el mismo render del juego
  const pr = view.r.getPixelRatio(); view.r.setPixelRatio(1); view.r.setSize(336, 210, false); const cam = new THREE.PerspectiveCamera(32, 1.6, 0.1, 700);
  for (const k of Object.keys(SPEC)) { const s = new Sim(RAPIER), c = { targets: [], protect: [], paint: [] }; view.load(s, c, 'dia'); view.marks = []; const m = new Machine(s, k, 0, 0, 0, {}); m.input.yaw = 0; m.input.pitch = 0.5; view.u.uHole.value.w = 0; view.setMachine(m); for (let i = 0; i < 90; i++) s.step(); view.mv.update(1); view.scene.fog.near = 1e5; const cr = k === 'crane', ex = k === 'excavator'; cam.position.set(cr ? 24 : 9.5, cr ? 11 : 5, cr ? 22 : 12); if (ex) cam.position.set(15, 6, 13); cam.lookAt(0, cr ? 6.6 : ex ? 3 : 1.3, cr ? 3.5 : ex ? 3.4 : 0.6); view.sun.target.position.set(0, 0, 0); view.sun.position.copy(view.sdir).multiplyScalar(120); view.u.uSunV.value.copy(view.sdir); view.sky.position.copy(cam.position); view.r.render(view.scene, cam); thumbs[k] = canvas.toDataURL('image/jpeg', 0.85); view.mv.dispose(); view.mv = null; s.world.free(); }
  view.r.setPixelRatio(pr); view.resize();
}
(async () => {
  try {
    await RAPIER.init(); await document.fonts.load('900 20px "Big Shoulders Display"').catch(() => {}); view = new View(canvas, save.q); makeThumbs(); mode = 'x'; home();
    window.__game = { get sim() { return sim; }, get machine() { return machine; }, get view() { return view; }, get G() { return G; }, get city() { return city; }, get mode() { return mode; }, inp, save, start, step, tick, MISSIONS, FREE, RUSH, permit, home, throwC4, boom };
    const b = $('#boot'); b.style.opacity = 0; setTimeout(() => b.remove(), 500); requestAnimationFrame(frame);
  } catch (e) { console.error(e); $('#boot').innerHTML = `<b>No arrancó</b><i>Este dispositivo necesita WebGL 2 y WebAssembly. Detalle: ${String(e.message || e)}</i>`; }
})();

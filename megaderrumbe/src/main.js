import RAPIER from '@dimforge/rapier3d-simd-compat';
import css from './style.css';
import font from '@fontsource/big-shoulders-display/files/big-shoulders-display-latin-900-normal.woff2';
import * as THREE from 'three';
import { Sim, DT } from './sim.js';
import { Machine, Charges, SPEC } from './machines.js';
import { buildCity } from './city.js';
import { View, QUAL } from './view.js';
import { Audio } from './audio.js';
import { CHAPTERS, MISSIONS, FREE, RUSH, ENDLESS, UPS, upCost, MAXUP, PRICE } from './missions.js';
import { Contract, variant, chText, goalText, conditions, tag, clock as fmt } from './rules.js';
import { MAT } from './buildings.js';
import { Levers } from './levers.js';
import { clamp, angDiff } from './util.js';

document.head.insertAdjacentHTML('beforeend', `<style>@font-face{font-family:"Big Shoulders Display";font-weight:900;src:url(${font}) format("woff2")}${css}</style>`);
const $ = (s, r = document) => r.querySelector(s), ui = $('#ui'), canvas = $('#gl');
const money = (n) => '$' + Math.round(n).toLocaleString('es-MX');
const mobile = matchMedia('(pointer:coarse)').matches;
// ───────────── Progreso ─────────────
const KEY = 'megaderrumbe-v1';
const save = Object.assign({ cash: 0, stars: {}, xp: {}, run: 0, hard: false, own: { dozer: 1 }, up: { motor: 0, impact: 0, armor: 0, c4: 0 }, rush: 0, last: 'dozer', q: 'alta', snd: true, mus: true, slow: true, vib: true, sens: 1, seen: false, cab: false, lev: true, direct: false, used: {} }, (() => { try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; } })());
if (!save.v) { for (const k in save.stars) save.stars[k] = (1 << Math.min(3, save.stars[k])) - 1; save.v = 2; } // antes se guardaba el número de estrellas; ahora, cuáles
const store = () => { try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* sin almacenamiento */ } };
const snd = new Audio(); snd.on = save.snd; snd.music = save.mus;
const vib = (n) => { if (save.vib && navigator.vibrate) try { navigator.vibrate(n); } catch { /* */ } };

let view, sim, city, machine, charges, G = null, mode = 'menu', acc = 0, thumbs = {}, mission = null, levers = null;
const inp = { jx: 0, jy: 0, a: false, b: false, keys: {}, look: 9, moved: false };

// ───────────── Mundo ─────────────
function makeSim() { const q = QUAL[save.q]; return new Sim(RAPIER, { maxShards: q.shards, maxChunks: q.chunks, hull: q.hull, iters: q.iters }); }
function wire() {
  const near = (x, z) => { const t = view.tgt; return clamp(1.15 - Math.hypot(x - t.x, z - t.z) / 85, 0.12, 1); };
  sim.on('unstatic', (b, els) => view.unstatic(b, els));
  sim.on('fade', (s) => view.fades.push({ s, t: 0 }));
  sim.on('break', (e, p, v, sp) => { view.onBreak(e, p, v, sp); snd.play(MAT[e.mat].snd, (0.45 + Math.min(0.5, e.mass / 4000)) * near(p.x, p.z)); if (e.mass > 1500) view.addShake(0.035, p.x, p.z); });
  sim.on('crush', (s, p) => { if (Math.random() < 0.5) view.dust(p.x, p.y, p.z, 1, 1.5, 2, 0xbdb3a4, 0.4); });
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
  sim.on('stick', () => snd.play('beep')); sim.on('hurt', (n, m) => { if (m.rival) return; if (view.cab) view.cab.crack(n * m.hurtK); if (G) G.red = Math.min(0.8, 0.25 + n * 0.05); snd.play('metal', 0.8); vib(40); });
  sim.on('dead', (p, m) => { if (m.rival) return; snd.play('fail'); if (G && (G.m.goal === 'free' || G.m.goal === 'rush')) { toast('MÁQUINA DESTRUIDA'); G.re = 2.6; } });
  sim.on('ram', (a, b, s) => { const p = a.pos(); snd.play('metal', 1); snd.play('thud', 0.8); view.spark(p.x, p.y + 0.6, p.z, 14); view.addShake(0.1 + Math.min(0.3, s * 0.03), p.x, p.z); });
  sim.on('propfree', (p) => { snd.play(p.type === 'tree' ? 'wood' : 'metal', 0.6); if (p.type === 'hydrant') { const { x, z } = p; view.emit.push({ t: 14, f: () => { for (let i = 0; i < 3; i++) view.parts.add({ x, y: 0.3, z, vx: (Math.random() - 0.5) * 2, vy: 9 + Math.random() * 3, vz: (Math.random() - 0.5) * 2, drag: 0.2, g: -11, s0: 0.5, s1: 1.5, a: 0.6, life: 1.5, r: 0.8, gg: 0.92, b: 1 }); } }); } });
  sim.on('propwreck', (p) => { const t = p.body.translation(); snd.play('metal', near(t.x, t.z)); snd.play('glass', 0.5); view.spark(t.x, t.y, t.z, 8); view.chip(t.x, t.y, t.z, 6, [0.6, 0.8, 0.85], { x: 0, y: 2, z: 0 }, 5, 0.14, 11); if (p.type === 'car' || p.type === 'bus') view.emit.push({ t: 10, f: () => { if (p.dead) return; const q = p.tr.b; view.dust(q[0], q[1] + 0.6, q[2], 1, 0.9, 0.5, 0x3a3734, 0.5, 2.4); } }); });
}
function loadWorld(m, seed) { levers = null; snd.setCab(false); sim = makeSim(); city = buildCity(sim, seed ? { ...m, seed } : m); view.load(sim, city, m.tod); view.resize(); wire(); machine = null; charges = new Charges(sim); }
function spawn(type, at) { const s = at || city.spawn; machine = new Machine(sim, type, s.x, s.z, s.yaw, save.up, { hurt: G ? G.m.hurt : 1 }); view.setMachine(machine); view.orbit = false; view.cd = 14; seat(); }
const byHand = () => !!levers && save.lev; // en cabina y con palancas
function seat() { // sube o baja al operador de la cabina
  levers = save.cab ? new Levers(machine.type) : null; machine.input.man = null; view.look = { yaw: 0, pitch: 0 }; view.free = !save.lev; view.yaw = machine.turret; view.pitch = levers ? 0.32 : 0.38; view.cd = 14; view.setCab(machine, levers); snd.setCab(!!levers); ptr.clear(); inp.jx = inp.jy = 0; inp.a = inp.b = false;
  if (levers) for (let i = 0; i < (1 - machine.hp / machine.maxHp) * 7 - 0.5; i++) view.cab.crack(9);
}
function swap() { if (mode !== 'play' || machine.dead) return; save.cab = !save.cab; store(); snd.play('click'); seat(); hud(); }

// ───────────── Partida ─────────────
function start(m, type) {
  mission = m; if (!m.only) save.last = type; store(); snd.init(); G = null; loadWorld(m, m.goal === 'rush' || m.goal === 'endless' ? 1 + ((Math.random() * 900) | 0) : 0);
  G = new Contract(sim, city, m, { type, up: save.up, out: {
    toast, end: (ok) => { G.over = ok ? 0.4 : 1.6; if (!ok) { toast('PERMISO REVOCADO'); snd.play('fail'); } }, win: () => { snd.play('cash'); toast('CONTRATO CUMPLIDO'); }, bonus: () => { snd.play('cash'); vib(30); },
    shock: (p) => { snd.play('beep'); view.spark(p.x, p.y + 1, p.z, 6); G.red = 0.5; vib(30); }, quake: () => { snd.rumble(1); snd.play('thud', 1); view.shake = 1.4; vib([80, 40, 160]); for (const b of sim.buildings) if (sim.settle(b) < 0.6) view.dust(b.x, 0.8, b.z, 2, b.rad * 0.7, 4, 0xb8ab97, 0.4, 3.5); }, heal: () => (G.glow = 1),
  } });
  Object.assign(G, { slow: 0, slowCd: 2, red: 0, over: 0, re: 0, glow: 0 }); spawn(type); mode = 'play'; acc = 0; hud(); if (m.goal !== 'free') toast(m.name.toUpperCase());
}
function rules(dt) {
  if (!G.live) { G.over -= dt; if (G.over <= 0 && mode === 'play') finish(); return; }
  if (G.re > 0) { G.re -= dt; if (G.re <= 0) { const p = machine.pos(); sim.removeMachine(machine); spawn(G.type, { ...city.spawn, z: clamp(p.z, -80, 80) }); } }
  G.step(dt);
}
const bits = (n) => (n & 1) + ((n >> 1) & 1) + ((n >> 2) & 1), book = (m) => (m.expert ? save.xp : save.stars);
function finish() {
  mode = 'end'; const m = G.m; let pay = Math.round(G.cash * 0.02), neu = 0;
  if (m.goal === 'rush') { G.rec = G.cash > save.rush; save.rush = Math.max(save.rush, Math.round(G.cash)); }
  else if (m.goal === 'endless') { G.rec = G.i > save.run; save.run = Math.max(save.run, G.i); pay += G.i * 600; }
  else if (G.ok) { const B = book(m), old = B[m.id] || 0, k = G.mask(); neu = k & ~old; pay += Math.round(old ? m.reward * 0.25 : m.reward) + Math.round(bits(neu & 6) * m.reward * 0.25); B[m.id] = old | k; }
  save.cash += pay; store(); result(neu, pay);
}

// ───────────── Interfaz ─────────────
const set = (h) => { ui.innerHTML = h; };
const on = (s, f) => ui.querySelectorAll(s).forEach((e) => (e.onclick = (ev) => { snd.init(); snd.play('click'); f(e, ev); }));
const starTxt = (k) => [1, 2, 4].map((b) => (k & b ? '★' : '☆')).join(''); // cada estrella es un reto distinto
const sum = (o) => Object.values(o).reduce((a, b) => a + bits(b), 0), total = () => sum(save.stars) + sum(save.xp);
const base = (m) => MISSIONS.find((q) => q.id === m.id) || m;
const isOpen = (m) => { const c = CHAPTERS[m.chap], i = c.list.indexOf(m); return total() >= c.need && (!!save.stars[m.id] || i <= c.list.filter((q) => save.stars[q.id]).length + 1); }; // siempre hay dos abiertos: nadie se atora en uno
function home() {
  if (mode !== 'menu' || !sim || !view.orbit) { G = null; mode = 'menu'; loadWorld(FREE); view.orbit = true; } mode = 'menu';
  set(`<div class="scr home"><div><h1>MEGA<span>DERRUMBE</span></h1><p>Quita lo que sostiene y deja que la gravedad termine el trabajo.</p><div class="menu">
  <button class="go" data-k="jobs">Contratos <small>${sum(save.stars)}/${MISSIONS.length * 3} ★</small></button><button data-k="endless">Maratón <small>${save.run ? `récord ${save.run} edificios` : 'uno tras otro'}</small></button>
  <div class="two"><button data-k="rush">Contrarreloj</button><button data-k="free">Caos libre</button></div><div class="two"><button data-k="shop">Taller</button><button data-k="opts">Ajustes</button></div></div></div></div>`);
  on('[data-k]', (e) => ({ jobs, free: () => permit(FREE), rush: () => permit(RUSH), endless: () => permit(ENDLESS), shop, opts })[e.dataset.k]());
}
const seg = (k, o) => `<div class="seg">${o.map(([v, t]) => `<button data-o="${k}" data-v='${JSON.stringify(v)}' class="${save[k] === v ? 'on' : ''}">${t}</button>`).join('')}</div>`;
const viewOpts = () => `<div class="opt"><div><b>Vista</b><small>También se cambia durante la partida</small></div>${seg('cab', [[false, 'Exterior'], [true, 'Cabina']])}</div>${save.cab ? `<div class="opt"><div><b>Mandos en cabina</b><small>${save.lev ? 'Mueves cada palanca con el dedo' : 'Palanca virtual y botones, como en la vista exterior'}</small></div>${seg('lev', [[true, 'Palancas'], [false, 'Simples']])}</div>${save.lev ? `<div class="opt"><div><b>Pluma de la excavadora</b><small>${save.direct ? 'Empuja la palanca para subirla' : 'Jala la palanca para subirla, como en una real'}</small></div>${seg('direct', [[false, 'Real'], [true, 'Directa']])}</div>` : ''}` : ''}`;
const head = (t) => `<header><button class="back">Volver</button><h2>${t}</h2><span class="wal n">${money(save.cash)}</span></header>`;
function jobs() {
  const n = total();
  set(`<div class="scr dim"><div class="sheet">${head('Contratos')}<div class="body">${CHAPTERS.map((c, k) => { const ok = n >= c.need, got = c.list.reduce((a, m) => a + bits(save.stars[m.id] || 0), 0); return `<section class="chap"><h3><span>${c.name}</span><small class="n">${ok ? `${got}/${c.list.length * 3} ★` : `Se abre con ${c.need} ★. Llevas ${n}`}</small></h3>${ok ? `<div class="jobs">${c.list.map((m, i) => { const o = isOpen(m), st = save.stars[m.id], x = save.xp[m.id]; return `<button class="job ${st ? 'done' : ''}" data-c="${k}" data-i="${i}" ${o ? '' : 'disabled'}><span class="tag">${tag(m)}</span><b>${m.name}</b><div><span class="n">${o ? money(m.reward) : 'Bloqueado'}</span>${st ? `<span class="st">${starTxt(st)}</span>` : ''}</div>${x ? `<div class="xp"><span>Experto</span><span class="st">${starTxt(x)}</span></div>` : ''}</button>`; }).join('')}</div>` : ''}</section>`; }).join('')}</div></div></div>`);
  const next = ui.querySelector('.job:not([disabled]):not(.done)'); if (next) $('.body').scrollTop = Math.max(0, next.closest('.chap').offsetTop - $('.body').offsetTop - 8);
  on('.back', home); on('.job', (e) => permit(CHAPTERS[+e.dataset.c].list[+e.dataset.i]));
}
const stars3 = (m, k) => `<ul class="ch">${['Cumple el contrato', ...(m.ch || []).map(chText)].map((t, i) => `<li class="${k & (1 << i) ? 'ok' : ''}"><span class="st">${k & (1 << i) ? '★' : '☆'}</span>${t}</li>`).join('')}</ul>`;
function permit(m0) {
  m0 = base(m0); const all = ['free', 'rush', 'endless'].includes(m0.goal), can = !all && !!save.stars[m0.id]; let sel = m0.only || (all || save.own[save.last] ? save.last : 'dozer');
  const draw = () => {
    const m = variant(m0, can && save.hard), L = all ? [] : conditions(m), keep = $('.body')?.scrollTop || 0;
    set(`<div class="scr dim"><div class="sheet">${head(all ? 'Modo libre' : m.expert ? 'Permiso para expertos' : 'Permiso de demolición')}<div class="body"><div class="perm"><div><h3>${m.name}</h3><p>${m.brief}</p>
    ${can ? `<div class="seg lv"><button data-x="0" class="${m.expert ? '' : 'on'}">Normal</button><button data-x="1" class="${m.expert ? 'on' : ''}">Experto, paga doble</button></div>` : ''}
    <div class="facts"><div><b class="n">${m.time ? fmt(m.time) : 'Sin límite'}</b>Tiempo</div><div><b class="n">${m.c4 === Infinity ? 'Sin límite' : m.c4 && m.c4 + save.up.c4}</b>Cargas de C4</div>${m.reward ? `<div><b class="n">${money(m.reward)}</b>Pago</div>` : ''}</div>
    <dl><dt>Objetivo</dt><dd>${goalText(m)}</dd>${L.length ? `<dt>Reglas</dt><dd>${L.map((t) => `<div>${t}</div>`).join('')}</dd>` : ''}</dl>${all ? '' : stars3(m, book(m)[m.id] || 0)}</div>
    <div><div class="machs">${Object.keys(SPEC).filter((k) => !m.only || k === m.only).map((k) => { const s = SPEC[k], ok = all || m.only || save.own[k]; return `<button class="mach ${k === sel ? 'on' : ''}" data-m="${k}" ${ok ? '' : 'disabled'}><img src="${thumbs[k]}" alt=""><div><b>${s.name}</b><span>${ok ? s.desc : 'Cómprala en el taller por ' + money(PRICE[k])}</span></div></button>`; }).join('')}</div><button class="cta">Empezar demolición</button></div></div></div></div></div>`);
    $('.body').scrollTop = keep; on('.back', all ? home : jobs); on('.mach', (e) => { sel = e.dataset.m; draw(); }); on('[data-x]', (e) => { save.hard = e.dataset.x === '1'; store(); draw(); }); on('.cta', () => { loading(() => start(m, sel)); });
  }; draw();
}
function loading(f) { set('<div class="scr dim"><h2 style="margin:auto;font-size:34px">Levantando la ciudad…</h2></div>'); setTimeout(f, 40); }
function shop() {
  set(`<div class="scr dim"><div class="sheet">${head('Taller')}<div class="body"><div class="shop"><div><h3>Maquinaria</h3><div class="machs">${Object.keys(SPEC).map((k) => `<div class="mach"><img src="${thumbs[k]}" alt=""><div><b>${SPEC[k].name}</b>${save.own[k] ? `<span>${SPEC[k].tag}. En tu flotilla.</span>` : `<button class="buy n" data-b="${k}" ${save.cash >= PRICE[k] ? '' : 'disabled'}>${money(PRICE[k])}</button>`}</div></div>`).join('')}</div></div>
  <div><h3>Mejoras para toda la flotilla</h3>${UPS.map((u) => { const n = save.up[u.id], c = upCost(n); return `<div class="up"><div><b>${u.name}</b><small>${u.desc}</small><div class="pips">${Array.from({ length: MAXUP }, (_, i) => `<i class="${i < n ? 'f' : ''}"></i>`).join('')}</div></div>${n >= MAXUP ? '<b>Máximo</b>' : `<button class="buy n" data-u="${u.id}" ${save.cash >= c ? '' : 'disabled'}>${money(c)}</button>`}</div>`; }).join('')}</div></div></div></div></div>`);
  on('.back', home); on('[data-b]', (e) => { save.cash -= PRICE[e.dataset.b]; save.own[e.dataset.b] = 1; store(); snd.play('cash'); shop(); }); on('[data-u]', (e) => { const u = e.dataset.u; save.cash -= upCost(save.up[u]); save.up[u]++; store(); snd.play('cash'); shop(); });
}
function opts() {
  const top = $('.body')?.scrollTop || 0, yn = [[true, 'Sí'], [false, 'No']];
  set(`<div class="scr dim"><div class="sheet" style="width:min(640px,100%)">${head('Ajustes')}<div class="body">
  <div class="opt"><div><b>Calidad</b><small>Cambia sombras, resolución y cantidad de escombro</small></div>${seg('q', [['baja', 'Baja'], ['media', 'Media'], ['alta', 'Alta'], ['ultra', 'Ultra']])}</div>
  ${viewOpts()}<div class="opt"><b>Sonido</b>${seg('snd', yn)}</div><div class="opt"><b>Música</b>${seg('mus', yn)}</div><div class="opt"><b>Vibración</b>${seg('vib', yn)}</div>
  <div class="opt"><div><b>Cámara lenta</b><small>Se activa en los colapsos grandes</small></div>${seg('slow', yn)}</div><div class="opt"><b>Sensibilidad de cámara</b>${seg('sens', [[0.6, 'Baja'], [1, 'Media'], [1.6, 'Alta']])}</div></div></div></div>`);
  if (ui.querySelector('[data-o=q]')) $('.body').scrollTop = top; on('.back', home); on('[data-o]', (e) => { const k = e.dataset.o, v = JSON.parse(e.dataset.v); if (save[k] === v) return; save[k] = v; store(); snd.setOn(save.snd); snd.music = save.mus; if (k === 'q') { location.reload(); return; } opts(); });
}
let H = {};
function hud() {
  const s = SPEC[G.type], m = G.m;
  const T = levers && save.lev ? levers.rig : null, labs = T ? [['trk', T.trk], ...T.levers.filter((l) => !l.pair).map((l) => [l.id, l])] : [];
  set(`<div class="hud ${levers ? 'cab' : ''} ${T ? 'lev' : ''}"><div class="red"></div>${labs.map(([k, l]) => `<div class="lab" data-l="${k}"><b>${l.name}</b>${['u', 'd', 'l', 'r'].map((q) => (l[q] ? `<i class="${q}">${l[q]}</i>` : '')).join('')}</div>`).join('')}<div class="goal"><b>${m.goal === 'cash' ? 'Causar ' + money(m.cash) : m.name}</b><small></small>${['target', 'cash', 'race', 'chain'].includes(m.goal) ? '<div class="bar pr"><i></i></div>' : ''}<div class="bar hp"><i></i></div><div class="inf"></div></div>
  <div class="mid"><div class="t n"></div><div class="c n"></div></div><div class="combo n"></div><button class="pau" aria-label="Pausa"></button><button class="vis">${levers ? 'Exterior' : 'Cabina'}</button><div class="arrow" hidden></div><div class="arrow foe" hidden></div><div class="toast"></div>
  <button class="act a">${s.a}<svg viewBox="0 0 104 104"><circle cx="52" cy="52" r="49" stroke-dasharray="308"/></svg></button><button class="act b">${s.b}</button><button class="act c">C4<small class="n"></small></button><button class="act d" hidden>DETONAR</button><div class="joy" hidden><i></i></div>
  ${save.seen || T ? '' : mobile ? '<div class="hint l">Arrastra aquí para conducir</div><div class="hint r">Arrastra para mirar</div>' : '<div class="hint l" style="width:60vw;left:20vw">WASD conduce · arrastra para mirar · Espacio, E: herramientas · Q: C4 · F: detonar</div>'}</div>`);
  H = { small: $('.goal small'), pr: $('.pr i'), hp: $('.hp i'), hpb: $('.hp'), t: $('.mid .t'), c: $('.mid .c'), combo: $('.combo'), arrow: $('.arrow'), foe: $('.foe'), inf: $('.inf'), red: $('.red'), c4: $('.act.c small'), cb: $('.act.c'), det: $('.act.d'), ring: $('.act.a circle'), a: $('.act.a'), b: $('.act.b'), joy: $('.joy'), toast: $('.toast') };
  const hold = (el, k) => { const up = (e) => { if (e.pointerId !== el._p) return; el._p = undefined; inp[k] = false; el.classList.remove('dn'); }; el.onpointerdown = (e) => { e.preventDefault(); el._p = e.pointerId; try { el.setPointerCapture(e.pointerId); } catch { /* */ } inp[k] = true; el.classList.add('dn'); snd.init(); }; el.onpointerup = el.onpointercancel = up; };
  hold(H.a, 'a'); hold(H.b, 'b'); H.cb.onpointerdown = (e) => { e.preventDefault(); throwC4(); }; H.det.onpointerdown = (e) => { e.preventDefault(); boom(); }; $('.pau').onclick = pause; $('.vis').onclick = swap; H.labs = [...ui.querySelectorAll('.lab')]; placeLabs(); H.cache = {}; view._scorched = 0;
}
function placeLabs() { if (!H.labs || !levers) return; for (const e of H.labs) { const k = e.dataset.l, L = levers.rig.levers, a = k === 'trk' ? L.filter((l) => l.pair) : L.filter((l) => l.id === k), nx = a.reduce((s, l) => s + l.nx, 0) / a.length; e.style.left = ((nx + 1) / 2) * innerWidth + 'px'; e.style.top = ((1 - a[0].ny) / 2) * innerHeight + 'px'; } }
function throwC4() { if (mode !== 'play' || !G.live || machine.dead) return; if (G.c4 <= 0) { toast('SIN CARGAS'); return; } G.c4--; G.used++; charges.throw(machine, view.yaw, view.pitch); snd.play('swing', 0.6); }
function boom() { if (mode === 'play' && charges.list.length) charges.detonate(1 + save.up.c4 * 0.08); }
let tt = 0; function toast(s) { if (!H.toast) return; H.toast.textContent = s; H.toast.style.opacity = 1; tt = 1.5; }
function put(k, el, v, f) { if (H.cache[k] === v) return; H.cache[k] = v; f(el, v); }
const txt = (e, v) => (e.textContent = v), sx = (e, v) => (e.style.transform = `scaleX(${v})`);
const V = new THREE.Vector3();
function drawHud(dt) {
  const m = G.m; if (!H.t) return; if (tt > 0 && (tt -= dt) <= 0) H.toast.style.opacity = 0;
  put('t', H.t, m.time ? fmt(G.t) : '', (e, v) => { txt(e, v); e.classList.toggle('low', !!m.time && G.t < 20); }); put('c', H.c, money(G.cash), txt);
  put('s', H.small, m.goal === 'target' || m.goal === 'race' ? `${Math.round(G.p * 100)}% demolido` : m.goal === 'cash' ? `${Math.round(G.p * 100)}%` : m.goal === 'chain' ? `${G.i} de ${city.targets.length} demolidos` : m.goal === 'endless' ? (save.run ? `Récord ${save.run} edificios` : 'Sin récord todavía') : m.goal === 'rush' ? (save.rush ? 'Récord ' + money(save.rush) : 'Sin récord todavía') : 'Blindaje de la máquina', txt);
  if (H.pr) put('p', H.pr, +(G.p || 0).toFixed(3), sx); const h = machine.hp / machine.maxHp; put('h', H.hp, +h.toFixed(2), (e, v) => { sx(e, v); H.hpb.classList.toggle('low', v < 0.35); });
  put('co', H.combo, G.combo >= 6 ? `${G.combo} piezas  ×${G.mult}` : '', (e, v) => { if (v) txt(e, v); e.style.opacity = v ? 1 : 0; });
  put('n', H.c4, G.c4 === Infinity ? '∞' : G.c4, txt); put('d', H.det, charges.list.length > 0, (e, v) => (e.hidden = !v)); put('f', H.ring, Math.round(308 * (1 - (machine.type === 'dozer' ? machine.fuel : machine.type === 'crane' ? machine.charge : 0))), (e, v) => (e.style.strokeDashoffset = v));
  const F = (m.ch || []).find((c) => c[0] === 'fast'), L = G.info(); if (F && !G.win && G.time < F[1]) L.push([`★ por tiempo: ${fmt(F[1] - G.time)}`, F[1] - G.time < 10]);
  put('i', H.inf, L.map(([t, w]) => `<span class="${w ? 'w' : ''}">${t}</span>`).join(''), (e, v) => { e.innerHTML = v; const b = e.parentNode.getBoundingClientRect(); H.gr = b.right; H.gb = b.bottom; }); G.glow = Math.max(0, G.glow - dt * 1.4); put('g', H.hpb, G.glow > 0, (e, v) => e.classList.toggle('up', v));
  if (byHand()) for (const e of H.labs) { const k = e.dataset.l, id = G.type + k, held = k === 'trk' ? levers.by.L.on || levers.by.R.on : levers.by[k].on; if (levers.used[k] && !save.used[id] && !held) { save.used[id] = 1; store(); } put('l' + k, e, (held || !save.used[id] ? 'on' : '') + (Math.abs(view.look.yaw) + Math.abs(view.look.pitch) > 0.12 ? ' off' : ''), (q, v) => (q.className = 'lab ' + v)); }
  G.red *= Math.exp(-dt * 3); put('r', H.red, +G.red.toFixed(2), (e, v) => (e.style.opacity = v));
  let best = null, bd = 1e9; const o = machine.tr.o; if (G.live && !G.win) for (const b of G.goals()) { const d = Math.hypot(b.x - o[0], b.z - o[2]); if (d < bd) { bd = d; best = b; } }
  const point = (el, k, x0, y0, z0, s) => { V.set(x0, y0, z0).project(view.cam); let x = V.x, y = V.y; if (V.z > 1) { x = -x; y = -0.9; x = x < 0 ? -1 : 1; } x = clamp(x, levers ? -0.42 : -0.8, levers ? 0.5 : 0.8); y = clamp(y, levers ? 0.12 : -0.1, 0.3); const px = ((x + 1) / 2) * innerWidth; let py = ((1 - y) / 2) * innerHeight; if (px < H.gr + 56) py = Math.max(py, H.gb + 34); if (px > innerWidth - 270) py = Math.min(py, innerHeight - 192); el.style.transform = `translate(${px}px,${py}px) translate(-50%,-100%)`; put(k, el, s, txt); };
  H.arrow.hidden = !best; if (best) point(H.arrow, 'ar', best.x, Math.min(best.h + 2.5, 9), best.z, `${G.active() ? 'SIGUIENTE' : 'OBJETIVO'} ${Math.round(bd)} m`);
  let foe = null, fd = 60; if (m.rival && m.rival.hunt) for (const r of sim.rivals) if (!r.dead) { const q = r.tr.o, d = Math.hypot(q[0] - o[0], q[2] - o[2]); if (d < fd) { fd = d; foe = q; } } H.foe.hidden = !foe; if (foe) point(H.foe, 'fo', foe[0], foe[1] + 3.2, foe[2], `RIVAL ${Math.round(fd)} m`);
}
function pause() {
  if (mode !== 'play') return; mode = 'pause'; inp.a = inp.b = false; inp.jx = inp.jy = 0; levers?.free(); ptr.clear(); if (H.joy) H.joy.hidden = true; pauseUi(); }
function pauseUi() {
  ui.querySelector('.scr.dim')?.remove(); const d = document.createElement('div'); d.className = 'scr dim'; d.innerHTML = `<div class="sheet res"><header><h2>Pausa</h2></header><div class="body"><h3>${G.m.name}</h3>${G.m.ch ? stars3(G.m, book(G.m)[G.m.id] || 0) : `<p>${G.m.brief}</p>`}<div class="row tri"><button class="p" data-p="go">Continuar</button><button data-p="re">Reiniciar</button><button data-p="out">Salir</button></div>${viewOpts()}</div></div>`; ui.append(d);
  on('[data-o]', (e) => { const k = e.dataset.o, v = JSON.parse(e.dataset.v); if (save[k] === v) return; save[k] = v; store(); if (!machine.dead) { seat(); hud(); view.sync(1, 0, charges, { marks: true }); view.render(); } pauseUi(); });
  on('[data-p]', (e) => { const k = e.dataset.p; if (k === 'go') resume(); else if (k === 're') loading(() => start(G.m, G.type)); else loading(() => { mode = 'x'; home(); }); });
}
function resume() { ui.querySelector('.scr.dim')?.remove(); mode = 'play'; last = performance.now(); }
function result(neu, pay) {
  const m = G.m, all = m.goal === 'rush' || m.goal === 'endless', got = all ? 0 : G.mask(), have = all ? 0 : book(m)[m.id] || 0, i = MISSIONS.findIndex((q) => q.id === m.id);
  const nx = G.ok && i >= 0 ? [...MISSIONS.slice(i + 1), ...MISSIONS.slice(0, i)].find((q) => isOpen(q) && !save.stars[q.id]) || null : null, opened = neu && CHAPTERS.find((c) => c.need && total() >= c.need && total() - bits(neu) < c.need);
  set(`<div class="scr dim"><div class="sheet res"><header><h2>${all ? m.name : 'Acta de demolición'}</h2>${G.ok && !all ? `<span class="st" style="font-size:28px">${starTxt(have)}</span>` : ''}</header><div class="body"><h3>${all ? (m.goal === 'endless' ? `${G.i} ${G.i === 1 ? 'edificio' : 'edificios'}` : money(G.cash)) : m.name + (m.expert ? ' · Experto' : '')}</h3>${G.why ? `<p>${G.why}</p>` : ''}${opened ? `<p class="new">Se abrió la zona ${opened.name}.</p>` : ''}
  ${!all && G.ok ? stars3(m, got) : ''}<dl><dt>Daños causados</dt><dd class="n">${money(G.cash)}</dd><dt>Mejor racha</dt><dd class="n">${G.best} piezas</dd><dt>Tiempo usado</dt><dd class="n">${fmt(G.time)}</dd><dt>Pago recibido</dt><dd class="n">${money(pay)}</dd></dl>
  <div class="row"><button class="p" data-e="${nx ? 'nx' : 're'}">${nx ? 'Siguiente contrato' : 'Reintentar'}</button><button data-e="${nx ? 're' : all ? 'out' : 'li'}">${nx ? 'Repetir' : all ? 'Salir al menú' : 'Ver contratos'}</button></div>${nx ? '<div class="row" style="grid-template-columns:1fr"><button data-e="li">Ver contratos</button></div>' : ''}</div><div class="stamp">${all ? (G.rec ? 'RÉCORD' : 'CERRADO') : G.ok ? 'DEMOLIDO' : 'REVOCADO'}</div></div></div>`);
  const menu = (f) => loading(() => { mode = 'x'; home(); if (f) f(); });
  setTimeout(() => snd.play('stamp'), 380); on('[data-e]', (e) => { const k = e.dataset.e; if (k === 'nx') permit(nx); else if (k === 're') loading(() => start(m, G.type)); else menu(k === 'li' ? jobs : null); });
}

// ───────────── Entrada ─────────────
const ptr = new Map();
canvas.addEventListener('pointerdown', (e) => {
  snd.init(); if (mode !== 'play') return; try { canvas.setPointerCapture(e.pointerId); } catch { /* */ }
  if (byHand() && levers.down(e.pointerId, e.clientX, e.clientY)) { vib(12); snd.play('lever'); return; }
  const joy = !byHand() && e.pointerType !== 'mouse' && e.clientX < innerWidth * 0.42 && ![...ptr.values()].some((p) => p.joy); ptr.set(e.pointerId, { joy, x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY });
  if (joy) { H.joy.hidden = false; H.joy.style.left = e.clientX + 'px'; H.joy.style.top = e.clientY + 'px'; H.joy.firstChild.style.transform = ''; hint('l'); }
});
canvas.addEventListener('pointermove', (e) => {
  if (byHand() && levers.move(e.pointerId, e.clientX, e.clientY)) return;
  const p = ptr.get(e.pointerId); if (!p || mode !== 'play') return;
  if (p.joy) { let x = e.clientX - p.x0, y = e.clientY - p.y0; const l = Math.hypot(x, y), R = 54; if (l > R) { x *= R / l; y *= R / l; } inp.jx = x / R; inp.jy = -y / R; H.joy.firstChild.style.transform = `translate(${x}px,${y}px)`; }
  else { const k = (0.0052 * save.sens * 900) / Math.max(600, innerWidth), dx = (e.clientX - p.x) * k, dy = (e.clientY - p.y) * k * 0.8; if (byHand()) { view.look.yaw = clamp(view.look.yaw - dx, -2, 2); view.look.pitch = clamp(view.look.pitch - dy, -0.7, 1.1); } else { view.yaw -= dx; view.pitch = clamp(view.pitch + dy, levers ? -0.45 : -0.06, levers ? 0.95 : 1.15); } p.x = e.clientX; p.y = e.clientY; inp.look = 0; hint('r'); }
});
const end = (e) => { if (levers && levers.up(e.pointerId)) return; const p = ptr.get(e.pointerId); if (!p) return; ptr.delete(e.pointerId); if (p.joy) { inp.jx = inp.jy = 0; if (H.joy) H.joy.hidden = true; } };
canvas.addEventListener('pointerup', end); canvas.addEventListener('pointercancel', end);
function hint(k) { const h = ui.querySelector('.hint.' + k); if (h) { h.style.opacity = 0; setTimeout(() => h.remove(), 500); if (ui.querySelectorAll('.hint').length < 2) { save.seen = true; store(); } } }
addEventListener('keydown', (e) => { if (e.repeat) return; inp.keys[e.code] = 1; if (mode === 'play') { if (e.code === 'KeyQ') throwC4(); if (e.code === 'KeyF') boom(); if (e.code === 'KeyV') swap(); if (e.code === 'Space') e.preventDefault(); hint('l'); } if (e.code === 'Escape' || e.code === 'KeyP') back(); });
addEventListener('keyup', (e) => { delete inp.keys[e.code]; }); addEventListener('blur', () => { inp.keys = {}; levers?.free(); });
document.addEventListener('visibilitychange', () => { if (document.hidden) { pause(); snd.ctx?.suspend(); } else snd.ctx?.resume(); }); addEventListener('contextmenu', (e) => e.preventDefault());
addEventListener('resize', () => { if (!view) return; view.resize(); placeLabs(); });
function back() { if (mode === 'play') { pause(); return true; } if (mode === 'pause') { resume(); return true; } const b = ui.querySelector('.back'); if (b) { b.click(); return true; } return false; }
window.__back = back;
function drive(dt) {
  const K = inp.keys, I = machine.input;
  if (byHand()) {
    levers.direct = save.direct; levers.keys(K); if (machine.fuelLock && levers.by.turbo && !levers.by.turbo.on && !K.Space) levers.by.turbo.ty = 0; levers.step(dt); I.man = levers.out(); I.x = I.z = 0; I.a = I.b = false;
    const L = view.look; if (!ptr.size) { const k = Math.exp(-dt * 5); L.yaw *= k; L.pitch *= k; } view.yaw = view.gaze ?? machine.turret; view.pitch = 0.32 - (L.pitch + (view.cab ? view.cab.follow : 0)) * 0.9; I.yaw = machine.turret; return;
  }
  I.man = null; let x = inp.jx + ((K.KeyD || K.ArrowRight) ? 1 : 0) - ((K.KeyA || K.ArrowLeft) ? 1 : 0), y = inp.jy + ((K.KeyW || K.ArrowUp) ? 1 : 0) - ((K.KeyS || K.ArrowDown) ? 1 : 0); const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; }
  const s = Math.sin(view.yaw), c = Math.cos(view.yaw); I.x = s * y - c * x; I.z = c * y + s * x; I.yaw = view.yaw; I.pitch = view.pitch; I.a = inp.a || !!K.Space; I.b = inp.b || !!K.KeyE; inp.look += dt;
  if (levers) { // mandos simples dentro de la cabina: las palancas se mueven solas
    const B = levers.by, m = machine, w = m.body.angvel().y * 0.45, v = m.speed / m.spec.v; view.look.yaw = view.yaw; view.look.pitch = (0.32 - view.pitch) / 0.9; B.L.ty = clamp(v - w, -1, 1); B.R.ty = clamp(v + w, -1, 1); if (B.turbo) B.turbo.ty = m.turbo ? 1 : 0; if (B.blade) B.blade.ty = -m.bladeUp / 1.5; if (B.ball) B.ball.ty = I.a ? -1 : 0; if (B.left) B.left.tx = clamp(angDiff(m.turretP, m.turret) * 25, -1, 1); if (B.right) B.right.ty = clamp((m.boomP - m.boom) * 18, -1, 1); levers.step(dt);
  }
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
  if (G && mode === 'play') { drive(dt); G.slowCd -= dt; if (G.slow > 0) { G.slow -= dt; ts = G.slow > 0.35 ? 0.32 : 0.32 + (0.35 - G.slow) * 1.9; } G.tick(dt * ts); rules(dt * ts); }
  if (run && mode !== 'menu') { acc += dt * ts; let n = 0; const t0 = performance.now(); while (acc >= DT && n < 4) { step(); acc -= DT; n++; if (performance.now() - t0 > 22) break; } if (acc > DT) acc = DT; }
  if (G && levers) view.st = G.m.time ? fmt(G.t) : ''; if (mode !== 'pause') view.sync(mode === 'menu' ? 1 : clamp(acc / DT, 0, 1), dt * ts, charges, { marks: mode === 'play' });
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
    window.__game = { get sim() { return sim; }, get machine() { return machine; }, get view() { return view; }, get G() { return G; }, get city() { return city; }, get mode() { return mode; }, get levers() { return levers; }, seat, hud, swap, inp, save, start, step, tick, MISSIONS, CHAPTERS, FREE, RUSH, ENDLESS, variant, permit, jobs, result, finish, home, throwC4, boom };
    const b = $('#boot'); b.style.opacity = 0; setTimeout(() => b.remove(), 500); requestAnimationFrame(frame);
  } catch (e) { console.error(e); $('#boot').innerHTML = `<b>No arrancó</b><i>Este dispositivo necesita WebGL 2 y WebAssembly. Detalle: ${String(e.message || e)}</i>`; }
})();

// Reglas de los contratos, sin interfaz: las usan el juego y las pruebas.
import { Rival } from './rival.js';

const usd = (n) => '$' + Math.round(n).toLocaleString('es-MX');
export const clock = (t) => `${(t / 60) | 0}:${String(Math.floor(t % 60)).padStart(2, '0')}`;
export const PROTECT = 0.15; // daño que tolera una construcción protegida
export const EXPERT = { time: 0.75, tough: 1.35, hurt: 1.35, skill: 1.25, quake: 0.8, pay: 2 };
const NAMES = { dozer: 'el bulldozer', excavator: 'la excavadora', crane: 'la grúa' };
// Retos que dan la segunda y la tercera estrella
export const CH = {
  fast: { t: (v) => `Termina en ${clock(v)} o menos`, ok: (g, v) => g.time <= v },
  hp: { t: (v) => `Conserva ${v * 100}% del blindaje`, ok: (g, v) => g.hp() >= v },
  noc4: { t: () => 'No uses explosivos', ok: (g) => g.used === 0 },
  c4: { t: (v) => `Usa ${v} ${v === 1 ? 'carga' : 'cargas'} o menos`, ok: (g, v) => g.used <= v },
  col: { t: (v) => `Daños ajenos de ${usd(v)} o menos`, ok: (g, v) => g.col <= v },
  combo: { t: (v) => `Logra una racha de ${v} piezas`, ok: (g, v) => g.best >= v },
  cash: { t: (v) => `Causa ${usd(v)} en daños`, ok: (g, v) => g.cash >= v },
  multi: { t: (v) => `Derriba 2 objetivos en menos de ${v} segundos`, ok: (g, v) => g.pair <= v },
  kill: { t: (v) => (v === 1 ? 'Destruye una máquina rival' : `Destruye ${v} máquinas rivales`), ok: (g, v) => g.kills >= v },
  tanks: { t: (v) => `Haz estallar ${v} tanques`, ok: (g, v) => g.tanks >= v },
  type: { t: (v) => `Hazlo con ${NAMES[v]}`, ok: (g, v) => g.type === v },
  clean: { t: () => 'Entrega lo protegido casi intacto', ok: (g) => g.city.protect.every((b) => g.sim.settle(b) < 0.03) },
};
export const chText = ([k, v]) => CH[k].t(v);
const own = (m) => Object.values(m.force || {}).filter((f) => f.target).length, pl = (n, a, b) => `${n} ${n === 1 ? a : b}`;
export const goalText = (m) => ({
  target: () => `Demoler ${pl(own(m), 'estructura', 'estructuras')} al ${Math.round(m.pct * 100)}%`,
  race: () => `Demoler tus ${own(m)} estructuras antes que la empresa rival`,
  chain: () => `Demoler ${own(m)} estructuras en orden. Cada una suma ${m.add} segundos`,
  cash: () => `Causar ${usd(m.cash)} en daños`,
  endless: () => 'Demoler tantos edificios como puedas', rush: () => 'Máximo daño posible', free: () => 'Ninguno. Rompe lo que quieras',
})[m.goal]();
export function conditions(m) { // reglas extra que se leen antes de aceptar
  const F = Object.values(m.force || {}), g = F.filter((f) => f.protect).length, z = F.filter((f) => f.zone).length, L = [];
  if (g) L.push(`${pl(g, 'construcción protegida', 'construcciones protegidas')}, en azul: con más de 15% de daño pierdes`);
  if (z) L.push(`${pl(z, 'predio electrificado', 'predios electrificados')}: entrar daña tu máquina`);
  if (m.limit) L.push(`Máximo ${usd(m.limit)} en daños ajenos`);
  if (m.notank) L.push('Si estalla un tanque, pierdes');
  if (m.quake) L.push(`Réplica cada ${m.quake.every} segundos`);
  if (m.rival && m.rival.hunt) L.push((m.rival.n || 1) > 1 ? `${m.rival.n} máquinas rojas te persiguen` : 'Una máquina roja te persigue');
  if (m.only) L.push(`Solo con ${NAMES[m.only]}, prestada si no la tienes`.replace('prestada', m.only === 'dozer' ? 'prestado' : 'prestada'));
  return L;
}
export const tag = (m) => (m.only ? 'Solo ' + NAMES[m.only].replace(/^(el|la) /, '') : m.goal === 'race' ? 'Contra rival' : m.goal === 'chain' ? 'En cadena' : m.rival ? 'Cacería' : m.quake ? 'Réplicas' : m.notank ? 'Combustible' : Object.values(m.force).some((f) => f.zone) ? 'Zona eléctrica' : m.limit || Object.values(m.force).some((f) => f.protect) ? 'Precisión' : m.goal === 'cash' ? 'Daños' : 'Demolición');
export function variant(m, expert) { // versión experta del mismo contrato
  if (!expert) return m; const E = EXPERT;
  return { ...m, expert: true, cash: m.cash && m.cash * 0.85, time: m.time && Math.round(m.time * E.time / 5) * 5, tough: (m.tough || 1) * E.tough, hurt: (m.hurt || 1) * E.hurt, reward: m.reward * E.pay, ch: (m.ch || []).map(([k, v]) => (k === 'fast' && m.goal !== 'chain' ? [k, Math.min(v, Math.round(m.time * E.time * 0.85))] : [k, v])), quake: m.quake && { ...m.quake, every: Math.round(m.quake.every * E.quake) }, rival: m.rival && { ...m.rival, skill: (m.rival.skill || 1) * E.skill } };
}
const SPOTS = [[29, 10, Math.PI], [-29, -58, 0], [58, -29, -Math.PI / 2]];
const BASE = { casa: 15, casona: 19, tienda: 20, silo: 13, chimenea: 15, nave: 20, elevado: 12, depto: 26, bloque: 28, parking: 28, oficina: 32, torreB: 38, torre: 40 };

export class Contract {
  constructor(sim, city, m, { type = 'dozer', up = {}, out = {} } = {}) {
    Object.assign(this, { sim, city, m, type, up, out, t: m.time || 0, time: 0, cash: 0, col: 0, mult: 1, combo: 0, ct: 0, best: 0, used: 0, tanks: 0, kills: 0, pair: 999, doneAt: [], live: true, ok: false, why: '', win: 0, left: 0, p: 0, rp: 0, i: 0, zoneCd: 0, nh: 0.1, danger: false });
    this.c4 = m.c4 === Infinity ? Infinity : (m.c4 || 0) + (m.c4 === 0 ? 0 : up.c4 || 0); this.quakeT = m.quake ? m.quake.every : 0;
    sim.on('cash', (b, v) => { if (b && b.meta.rival) return; this.cash += v * this.mult; if (this.live && !this.win && (!b || !(b.meta.target || b.meta.tool))) this.col += v; });
    sim.on('break', (e) => { if (e.b && e.b.meta && e.b.meta.rival) return; this.combo++; this.ct = 1.5; this.best = Math.max(this.best, this.combo); });
    sim.on('propboom', (p) => { if (p.type !== 'tank') return; this.tanks++; if (m.notank && this.live && !this.win) this.fail('Reventaste un tanque de combustible.'); });
    sim.on('dead', (p, mac) => { if (mac.rival) { this.kills++; this.heal(0.2); this.cash += 2500; this.say('RIVAL FUERA'); } else if (!['free', 'rush'].includes(m.goal)) { if (m.goal === 'endless') this.close(); else this.fail('Tu máquina quedó destruida.'); } });
    sim.on('ram', (a, b) => { if (b.rival && !a.rival) b.rival.hitPlayer(); });
    if (m.goal === 'chain' || m.goal === 'endless') { city.targets.forEach((b, i) => (b.meta.hide = i > 0)); this.zoneOf = null; }
    this.rivals = []; const r = m.rival; if (r) for (let i = 0; i < (r.n || 1); i++) { const [x, z, yaw] = SPOTS[i]; this.rivals.push(new Rival(sim, { x, z, yaw, hunt: r.hunt, skill: r.skill, targets: city.rival, pct: m.pct })); }
  }
  say(s) { this.out.toast?.(s); }
  hp() { const m = this.sim.machine; return m ? m.hp / m.maxHp : 0; }
  heal(f) { const M = this.sim.machine; if (!M || M.dead || M.hp >= M.maxHp) return; M.hp = Math.min(M.maxHp, M.hp + M.maxHp * f); this.out.heal?.(); } // demoler repara: conviene seguir atacando
  fail(why) { if (!this.live) return; this.live = false; this.ok = false; this.why = why; this.out.end?.(false); }
  close() { if (!this.live) return; this.live = false; this.ok = true; this.out.end?.(true); }
  active() { return this.m.goal === 'chain' || this.m.goal === 'endless' ? this.city.targets[this.i] : null; }
  open(b) { return this.sim.settle(b) < (this.m.pct || 0.8); }
  goals() { const a = this.active(); return a ? [a] : this.city.targets.filter((b) => this.open(b)); }
  bonus(b) { return this.m.goal === 'endless' ? Math.max(4, Math.round((BASE[b.meta.kind] || 24) * 0.62 * 0.9 ** this.i)) : this.m.add || 20; }
  tick(dt) { this.ct -= dt; if (this.ct <= 0) this.combo = 0; this.mult = Math.min(5, 1 + Math.floor(this.combo / 12) * 0.5); }
  step(dt) {
    const { m, sim, city } = this; if (!this.live) return; if (!this.win) this.time += dt;
    for (const r of this.rivals) r.step(dt);
    if (m.time) { if (!this.win) this.t -= dt; if (this.t <= 0) { this.t = 0; if (m.goal === 'rush' || m.goal === 'endless') { this.say('TIEMPO'); return this.close(); } return this.fail('Se acabó el tiempo.'); } }
    // objetivos cumplidos
    for (const b of city.targets) if (!b.meta.done && !this.open(b)) { b.meta.done = true; const l = this.doneAt[this.doneAt.length - 1]; if (l !== undefined) this.pair = Math.min(this.pair, this.time - l); this.doneAt.push(this.time); this.heal(0.12); }
    for (const b of city.protect) if (sim.settle(b) > PROTECT) return this.fail(`Dañaste una construcción protegida: ${b.meta.name}.`);
    if (m.limit && this.col > m.limit) return this.fail(`Pasaste el límite de ${usd(m.limit)} en daños ajenos.`);
    if (m.goal === 'target' || m.goal === 'race') this.p = city.targets.reduce((a, b) => a + Math.min(1, sim.settle(b) / m.pct), 0) / city.targets.length;
    else if (m.goal === 'cash') { this.p = Math.min(1, this.cash / m.cash); while (this.p >= this.nh) { this.nh += 0.1; this.heal(0.07); } }
    else if (m.goal === 'chain' || m.goal === 'endless') {
      while (this.i < city.targets.length && city.targets[this.i].meta.done) { const b = city.targets[this.i++], s = this.bonus(b); this.t += s; b.meta.hide = true; const n = city.targets[this.i]; if (n) { n.meta.hide = false; if (m.goal === 'endless') { sim.harden(n, 1 + this.i * 0.04); if (this.i % 3 === 0 && this.c4 < 8) this.c4++; } } this.say(`+${s} SEGUNDOS`); this.out.bonus?.(); }
      this.p = this.i / city.targets.length;
    }
    if (m.goal === 'race' && !this.win) { this.rp = Math.max(...this.rivals.map((r) => r.progress())); if (this.rp >= 1) return this.fail('La empresa rival terminó primero.'); }
    // zonas electrificadas
    const M = sim.machine; this.danger = false;
    if (M && !M.dead) { const p = M.pos(); for (const z of city.zones) if (this.open(z.b) && Math.hypot(p.x - z.x, p.z - z.z) < z.r) { this.danger = true; this.zoneCd -= dt; if (this.zoneCd <= 0) { this.zoneCd = 0.25; M.hurt(4); this.out.shock?.(p); } } }
    if (m.quake && !this.win) { this.quakeT -= dt; if (this.quakeT <= 0) { this.quakeT = m.quake.every; sim.quake(m.quake.pow); this.say('RÉPLICA'); this.out.quake?.(); } }
    if (this.p >= 1 && !this.win && !['free', 'rush'].includes(m.goal)) { this.win = 1; this.left = this.t; this.out.win?.(); }
    if (this.win) { this.win += dt; if (this.win > 4.5) this.close(); }
  }
  checks() { return (this.m.ch || []).map(([k, v]) => CH[k].ok(this, v)); }
  mask() { return this.ok ? this.checks().reduce((a, c, i) => a | (c ? 2 << i : 0), 1) : 0; }
  info() { // avisos del HUD: [texto, urgente]
    const { m, city } = this, L = [];
    if (this.active()) L.push([m.goal === 'endless' ? `Edificio ${this.i + 1}` : `Edificio ${this.i + 1} de ${city.targets.length}`, false]);
    if (m.goal === 'race') L.push([`Rival ${Math.round(this.rp * 100)}%`, this.rp > this.p]);
    if (city.protect.length) { const w = Math.max(...city.protect.map((b) => this.sim.settle(b))) / PROTECT; L.push([`Protegido aguanta ${Math.max(0, Math.round((1 - w) * 100))}%`, w > 0.4]); }
    if (m.limit) L.push([`Daños ajenos ${usd(this.col)} de ${usd(m.limit)}`, this.col > m.limit * 0.65]);
    if (m.quake) L.push([`Réplica en ${Math.ceil(this.quakeT)} s`, this.quakeT < 5]);
    if (this.danger) L.push(['Sal de la zona electrificada', true]);
    return L;
  }
}

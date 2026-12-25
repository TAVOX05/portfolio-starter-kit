// Maquinaria: física de orugas, herramientas y daño. Sin dependencias de render.
import { G, groups, Tr, DT } from './sim.js';
import { clamp, angDiff, qRot, qYaw, qMul, qAxis, lerp } from './util.js';

const RAYG = ((G.mach << 16) | (G.ground | G.stat | G.dyn | G.prop)) >>> 0;
export const SPEC = {
  dozer: { name: 'Bulldozer', tag: 'Fuerza bruta', mass: 21000, v: 7.5, acc: 13, turn: 1.9, hp: 130, a: 'TURBO', b: 'PALAZO', half: [1.55, 0.75, 2.5],
    desc: 'Embiste con la hoja. El turbo atraviesa columnas; el palazo levanta lo que tengas enfrente.' },
  excavator: { name: 'Excavadora', tag: 'Precisión', mass: 19000, v: 6.5, acc: 11, turn: 2.0, hp: 100, a: 'GOLPE', b: 'BARRIDO', half: [1.5, 0.7, 2.1],
    desc: 'Brazo hidráulico de largo alcance. Apunta con la cámara: arriba para pisos altos, abajo para cimientos.' },
  crane: { name: 'Grúa con bola', tag: 'Inercia', mass: 24000, v: 5.5, acc: 9, turn: 1.6, hp: 90, a: 'IMPULSO', b: 'CABLE', half: [1.6, 0.7, 2.4],
    desc: 'Bola de acero colgada de un cable real. Mantén IMPULSO para tomar vuelo y suelta. CABLE cambia la altura.' },
};

export class Machine {
  constructor(sim, type, x, z, yaw, up = {}, opt = {}) {
    this.rival = opt.rival || null; this.hurtK = opt.hurt || 1; this.ramCd = 0;
    this.sim = sim; this.type = type; this.spec = SPEC[type]; const R = sim.R, S = this.spec;
    this.up = Object.assign({ motor: 0, impact: 0, armor: 0 }, up);
    this.power = 1 + this.up.impact * 0.16;
    this.maxHp = S.hp * (1 + this.up.armor * 0.22); this.hp = this.maxHp; this.mass = S.mass;
    this.input = { x: 0, z: 0, yaw, pitch: 0.35, a: false, b: false, man: null }; this.sv = 0; this.bv = 0; this.ext = 1; this.curl = 0; this.rev = false; this.low = true; // man: órdenes directas de las palancas
    this.body = sim.world.createRigidBody(R.RigidBodyDesc.dynamic().setTranslation(x, 1.6, z).setRotation(qYaw(yaw)).setCanSleep(false).setAngularDamping(1.6).setCcdEnabled(true));
    this.v = { x: 0, y: 0, z: 0 }; this.w = { x: 0, y: 0, z: 0 }; this.absorb = 0; this.restore = false; this.drag = 2.6; // los impactos le cuestan más inercia que a la bola
    sim.movers.add(this);
    this.ref = { t: 'mach', mover: this, power: this.power };
    const col = (d, m) => { const c = sim.world.createCollider(d.setMass(m).setFriction(0.25).setCollisionGroups(groups.mach).setActiveEvents(R.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(900 / DT), this.body); sim.ref.set(c.handle, this.ref); return c; };
    const [hx, hy, hz] = S.half;
    col(R.ColliderDesc.cuboid(hx, hy, hz).setTranslation(0, 0.05, 0), S.mass * 0.85);
    this.hx = hx; this.hz = hz;
    if (type === 'dozer') this.blade = col(R.ColliderDesc.cuboid(2.15, 0.8, 0.22).setTranslation(0, -0.1, 3.15), S.mass * 0.15);
    else col(R.ColliderDesc.cuboid(hx * 0.8, 0.5, hz * 0.7).setTranslation(0, 1.1, -0.3), S.mass * 0.15);
    this.tr = new Tr(this.body); this.turret = yaw; this.turretV = 0; this.turretP = yaw; this.boom = 0.5; this.boomP = 0.5; this.bladeUp = 0; this.fuel = 1; this.cool = 0; this.speed = 0; this.track = [0, 0];
    this.phase = null; this.pt = 0; this.dead = false; this.flip = 0; this.hurtCd = 0; this.ground = 0;
    if (type === 'excavator') {
      this.reach = 8 + this.up.impact * 0.35;
      this.tool = sim.world.createRigidBody(R.RigidBodyDesc.kinematicPositionBased().setTranslation(x, 5, z));
      const c = sim.world.createCollider(R.ColliderDesc.cuboid(0.75, 0.65, 0.75).setCollisionGroups(groups.tool).setFriction(0.5), this.tool);
      sim.ref.set(c.handle, { t: 'tool', power: 0.5 }); this.toolTr = new Tr(this.tool); this.tp = null;
    }
    if (type === 'crane') {
      this.ropes = [13, 9.5, 6]; this.ropeI = 0; this.rope = 13;
      const t = this.tip(), m = 6400 * (1 + this.up.impact * 0.14);
      const body = sim.world.createRigidBody(R.RigidBodyDesc.dynamic().setTranslation(t.x, t.y - this.rope, t.z).setCcdEnabled(true).setCanSleep(false).setLinearDamping(0.04).setAngularDamping(0.8));
      this.ball = { body, mass: m, v: { x: 0, y: 0, z: 0 }, w: { x: 0, y: 0, z: 0 }, absorb: 0, restore: false, tr: null };
      const c = sim.world.createCollider(R.ColliderDesc.ball(0.95).setMass(m).setFriction(0.4).setRestitution(0.1).setCollisionGroups(groups.ball).setActiveEvents(R.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(900 / DT), body);
      sim.ref.set(c.handle, { t: 'ball', mover: this.ball, power: this.power * 2.1 }); sim.movers.add(this.ball); this.ball.tr = new Tr(body); this.pt0 = t; this.charge = 0;
    }
    if (this.rival) sim.rivals.push(this); else sim.machine = this;
  }
  pos() { return this.body.translation(); }
  tip() { const p = this.body.translation(), q = this.body.rotation(), u = qRot(q, { x: 0, y: 1, z: 0 }), s = Math.sin(this.turret), c = Math.cos(this.turret); return { x: p.x + u.x * 5 + s * 9, y: p.y + 13.6, z: p.z + u.z * 5 + c * 9 }; }
  hurt(n) { if (this.dead || this.god || n < 0.5) return; this.hp -= n * this.hurtK; this.sim.emit('hurt', n, this); if (this.hp <= 0) { this.hp = 0; this.dead = true; const p = this.pos(); this.sim.emit('dead', p, this); this.sim.after(0.05, () => this.sim.explode(p.x, p.y, p.z, 6, 0.5)); } }
  struck(o, J) {
    // las orugas muelen el cascajo que queda bajo la panza
    if (o.t === 'shard' && J > 700 && o.tr.b[1] < this.tr.b[1] - 0.3) { o.hp -= 0.12; if (o.hp <= 0) o.crush = true; }
    if (o.t === 'mach') { // choque entre máquinas: paga quien recibe la embestida
      if (this.ramCd > 0) return; const a = o.mover, p = this.pos(), q = a.pos(), dx = p.x - q.x, dz = p.z - q.z, d = Math.hypot(dx, dz) || 1, s = (a.v.x * dx + a.v.z * dz) / d;
      if (s > 2.6) { this.ramCd = 0.8; this.hurt(Math.min(this.rival ? 20 : 10, (s - 1.6) * 1.9 * (a.turbo ? 1.3 : 1) * a.power) / Math.sqrt(this.hurtK)); this.sim.emit('ram', this, a, s); }
      return;
    }
    if (this.hurtCd > 0) return;
    const m = o.t === 'el' && o.e.state === 1 && o.e.holder ? o.e.holder.mass : 0;
    if (m > 1500 && J > 9000) { this.hurtCd = 0.3; this.hurt(Math.min(18, J / 9000)); }
    else if (o.t === 'shard' && o.body.linvel().y < -6 && J > 2500) { this.hurtCd = 0.3; this.hurt(1.5); }
  }
  // golpe por volumen: daña estructura e impulsa cuerpos sueltos
  strike(p, q, half, v, J, max = 10, once = null) {
    const R = this.sim.R, hits = [];
    this.sim.world.intersectionsWithShape(p, q, new R.Cuboid(...half), (c) => { const o = this.sim.ref.get(c.handle); if (o) hits.push(o); return hits.length < 40; }, undefined, groups.tool);
    let n = 0;
    for (const o of hits) {
      if (o.t === 'el') { if (once) { if (once.has(o.e)) continue; once.add(o.e); } if (n++ < max && this.sim.hit(o.e, J * this.power, v.x * 0.5, v.y * 0.5, v.z * 0.5) && !this.rival) this.sim.emit('toolhit', p, o.e); }
      else if (o.t === 'prop') { this.sim.hitProp(o, J, { v, absorb: 0 }); if (!o.dead && o.free) this.kick(o, v); }
      else if (o.t === 'shard') this.kick(o, v);
    }
    if (J > 6000 && !this.rival) for (const r of this.sim.rivals) { const c = r.pos(); if ((!once || !once.has(r)) && Math.hypot(c.x - p.x, c.y - p.y, c.z - p.z) < half[0] + 2.3) { if (once) once.add(r); r.hurt(Math.min(20, J * this.power / 700)); r.body.applyImpulse({ x: v.x * r.mass * 0.22, y: Math.abs(v.y) * r.mass * 0.12, z: v.z * r.mass * 0.22 }, true); this.sim.emit('ram', r, this, 6); } }
    return n;
  }
  kick(o, v) { const k = Math.min(1, 1500 / o.mass) * 0.4 * o.mass; o.body.applyImpulse({ x: v.x * k, y: v.y * k, z: v.z * k }, true); }

  step(dt) {
    const I = this.input, S = this.spec, b = this.body, W = this.sim.world, R = this.sim.R;
    this.hurtCd -= dt; this.ramCd -= dt;
    const p = b.translation(), q = b.rotation(), v = b.linvel(), w = b.angvel();
    const up = qRot(q, { x: 0, y: 1, z: 0 }), f0 = qRot(q, { x: 0, y: 0, z: 1 }), l = Math.hypot(f0.x, f0.z) || 1, f = { x: f0.x / l, z: f0.z / l }, yaw = Math.atan2(f.x, f.z);
    // suspensión por rayos
    let hits = 0;
    for (const sx of [-1, 1]) for (const sz of [-1, 0, 1]) {
      const o = qRot(q, { x: sx * this.hx * 0.92, y: -0.2, z: sz * this.hz * 0.95 }), P = { x: p.x + o.x, y: p.y + o.y, z: p.z + o.z };
      const h = W.castRay(new R.Ray(P, { x: 0, y: -1, z: 0 }), 1.45, true, undefined, RAYG, undefined, b);
      if (!h) continue;
      const d = h.timeOfImpact ?? h.toi, comp = 1.05 - d; hits++;
      if (comp < -0.15) continue;
      const pv = v.y + w.z * o.x - w.x * o.z, F = clamp(9.81 + comp * 330 - pv * 20, 0, 70);
      b.applyImpulseAtPoint({ x: 0, y: (this.mass / 6) * F * dt, z: 0 }, P, true);
    }
    const g = this.ground = hits / 6;
    // tracción
    const N = I.man; let tl = 0, tr = 0;
    if (N && !this.dead) { // cada palanca mueve su oruga; si la cabina mira hacia atrás, «avanzar» sigue siendo hacia el frente del operador
      const c = Math.cos(angDiff(this.turret, yaw)); if (c < -0.25) this.rev = true; else if (c > 0.25) this.rev = false; tl = this.rev ? -N.r : N.l; tr = this.rev ? -N.l : N.r;
    }
    let mag = N ? Math.max(Math.abs(tl), Math.abs(tr)) : Math.min(1, Math.hypot(I.x, I.z)); if (this.dead) mag = 0;
    const turbo = this.type === 'dozer' && (N ? N.turbo && tl + tr > 0.5 : I.a) && this.fuel > 0.02 && !this.dead && !this.fuelLock;
    if (this.type === 'dozer') { this.fuel = clamp(this.fuel + (turbo ? -dt / 2.6 : dt / 4.5), 0, 1); if (this.fuel < 0.03) this.fuelLock = true; if (this.fuel > 0.3 || !(N ? N.turbo : I.a)) this.fuelLock = false; }
    this.turbo = turbo; this.ref.power = this.power * (turbo ? 1.6 : 1);
    const mot = 1 + this.up.motor * 0.1; let thr = mag, turn = 0;
    if (N) { const m = (tl + tr) / 2; thr = m < 0 ? m * 0.7 : m; turn = clamp((tr - tl) * 0.6, -1, 1) * S.turn * mot; }
    else if (mag > 0.12) {
      let d = angDiff(Math.atan2(I.x, I.z), yaw);
      if (Math.abs(d) > 2.1) { thr = -mag * 0.7; d = angDiff(d, Math.PI); }
      else thr = mag * clamp(1.25 - Math.abs(d) * 0.9, 0, 1);
      turn = clamp(d * 3.5, -1, 1) * S.turn * mot * (0.5 + 0.5 * mag);
    }
    if (turbo) thr = Math.max(thr, mag > 0.12 ? thr : 1);
    const vf = v.x * f.x + v.z * f.z, vl = v.x * f.z - v.z * f.x;
    const tv = thr * S.v * mot * (turbo ? 1.95 : 1), A = S.acc * mot * (turbo ? 2.1 : 1) * (g > 0 ? 0.6 + 0.4 * g : 0);
    const af = clamp((tv - vf) * 7, -A, A), al = clamp(-vl * 9, -22 * g, 22 * g);
    b.applyImpulse({ x: (f.x * af + f.z * al) * this.mass * dt, y: 0, z: (f.z * af - f.x * al) * this.mass * dt }, true);
    if (g > 0) b.setAngvel({ x: w.x, y: lerp(w.y, turn, 0.22), z: w.z }, true);
    this.speed = vf; this.track[0] += (vf - w.y * 1.4) * dt; this.track[1] += (vf + w.y * 1.4) * dt; this.throttle = Math.max(Math.abs(thr), Math.abs(turn) * 0.3);
    if (up.y < 0.4) { this.flip += dt; if (this.flip > 1.4) { this.flip = 0; b.setTranslation({ x: p.x, y: p.y + 1.6, z: p.z }, true); b.setRotation(qYaw(yaw), true); b.setAngvel({ x: 0, y: 0, z: 0 }, true); } } else this.flip = 0;
    if (p.y < -4) b.setTranslation({ x: p.x, y: 3, z: p.z }, true);
    this.turretP = this.turret; this.boomP = this.boom;
    if (!this.dead) this[this.type](dt, p, q, f, yaw);
    this.sim._track(this);
  }

  dozer(dt, p, q, f, yaw) {
    this.turret = yaw; this.cool -= dt; const N = this.input.man;
    if (N) { // la hoja sigue a la palanca; un jalón rápido desde abajo levanta lo que haya enfrente
      const want = N.blade > 0 ? N.blade * 1.5 : N.blade * 0.22, r = clamp((want - this.bladeUp) / dt, -5, 7.5); this.bladeUp += r * dt; if (this.bladeUp < 0.2) this.low = true;
      if (r > 4 && this.low && this.bladeUp > 0.2 && this.cool <= 0) { this.low = false; this.cool = 0.6; this.strike({ x: p.x + f.x * 4, y: p.y + 0.5, z: p.z + f.z * 4 }, q, [2.2, 1.3, 1.2], { x: f.x * 7, y: r * 1.75, z: f.z * 7 }, 24000 * Math.min(1, r / 7)); this.sim.emit('swing', 0.7); }
      this.phase = null; this.blade.setTranslationWrtParent({ x: 0, y: -0.1 + this.bladeUp, z: 3.15 }); return;
    }
    if (!this.phase && this.bladeUp) { this.bladeUp = 0; this.blade.setTranslationWrtParent({ x: 0, y: -0.1, z: 3.15 }); }
    if (this.input.b && this.cool <= 0) {
      this.cool = 0.75; this.phase = 'lift'; this.pt = 0;
      const v = { x: f.x * 7, y: 13, z: f.z * 7 };
      this.strike({ x: p.x + f.x * 4, y: p.y + 0.5, z: p.z + f.z * 4 }, q, [2.2, 1.3, 1.2], v, 24000); if (!this.rival) this.sim.emit('swing', 0.7);
    }
    if (this.phase) { this.pt += dt; this.bladeUp = Math.sin(clamp(this.pt / 0.5, 0, 1) * Math.PI) * 1.5; if (this.pt > 0.5) { this.phase = null; this.bladeUp = 0; } this.blade.setTranslationWrtParent({ x: 0, y: -0.1 + this.bladeUp, z: 3.15 }); }
  }

  toolPos(p) {
    const s = Math.sin(this.turret), c = Math.cos(this.turret), r = this.reach * (0.82 + 0.18 * Math.cos(this.boom)) * this.ext, h = Math.cos(this.boom) * r + 1.2;
    return { x: p.x + s * h, y: Math.max(0.75, p.y + 0.9 + Math.sin(this.boom) * r), z: p.z + c * h };
  }
  excavator(dt, p) {
    const I = this.input, N = I.man, idle = clamp(1.05 - I.pitch * 1.55, -0.1, 1.12); let dig = 0;
    this.cool -= dt;
    if (N) { // cuatro movimientos hidráulicos independientes, con inercia
      this.phase = null; this.sv += clamp(-N.swing * 2.4 - this.sv, -12 * dt, 12 * dt); this.turret += this.sv * dt;
      const bt = N.boom > 0 ? N.boom * 2.7 : N.boom * 4.4; this.bv += clamp(bt - this.bv, -26 * dt, 26 * dt); const b0 = this.boom; this.boom = clamp(this.boom + this.bv * dt, -0.24, 1.25); if (this.boom === b0 && Math.abs(this.bv) > 0.5) this.bv = 0;
      this.ext = clamp(this.ext + N.stick * 0.75 * dt, 0.5, 1); const c0 = this.curl; this.curl = clamp(this.curl + N.curl * 2.8 * dt, -0.7, 1.3); dig = Math.abs(this.curl - c0) / dt;
    } else { this.ext += (1 - this.ext) * Math.min(1, dt * 4); this.curl -= this.curl * Math.min(1, dt * 6); this.bv = this.sv = 0; }
    if (!N && !this.phase && this.cool <= 0) { if (I.a) { this.phase = 'raise'; this.pt = 0; this.swung = new Set(); this.b0 = this.boom; } else if (I.b) { this.phase = 'sweep'; this.pt = 0; this.swung = new Set(); this.dir = this.dir === 1 ? -1 : 1; this.b0 = this.boom; this.y0 = this.turret; } }
    let J = N ? 1 : 0; this.pt += dt;
    const ease = (t) => t * t * (3 - 2 * t);
    if (N) { /* ya se movió */ }
    else if (this.phase === 'raise') { const t = clamp(this.pt / 0.22, 0, 1); this.boom = lerp(this.b0, Math.min(1.25, idle + 0.75), ease(t)); if (t >= 1) { this.phase = 'slam'; this.pt = 0; this.b0 = this.boom; this.sim.emit('swing', 1); } }
    else if (this.phase === 'slam') { const t = clamp(this.pt / 0.26, 0, 1); this.boom = lerp(this.b0, Math.max(-0.22, idle - 0.75), t * t); J = 9000; if (t >= 1) { this.phase = null; this.cool = 0.12; this.sim.emit('slam', this.toolPos(p)); } }
    else if (this.phase === 'sweep') { const t = clamp(this.pt / 0.62, 0, 1), k = t < 0.28 ? -ease(t / 0.28) * 0.9 : lerp(-0.9, 1.1, ease((t - 0.28) / 0.72)); this.turret = this.y0 + k * this.dir; this.boom = lerp(this.boom, idle, 0.2); if (t > 0.28) J = 6800; if (t > 0.28 && !this.sw) { this.sw = true; this.sim.emit('swing', 1); } if (t >= 1) { this.phase = null; this.sw = false; this.cool = 0.1; } }
    else { this.turret += clamp(angDiff(I.yaw, this.turret) * 6, -2.8, 2.8) * dt; this.boom += clamp((idle - this.boom) * 6, -1.8, 1.8) * dt; J = 2700; }
    const t = this.toolPos(p), o = this.tp || t; this.tp = t;
    const v = { x: (t.x - o.x) / dt, y: (t.y - o.y) / dt, z: (t.z - o.z) / dt }, q = qMul(qYaw(this.turret), qAxis(1, 0, 0, -this.boom * 0.6 + this.curl));
    if (N) { // pega según la velocidad real del cucharón; cerrarlo contra un muro lo arranca
      const sp = Math.hypot(v.x, v.y, v.z), T = this.sim.time; J = Math.max(clamp(sp * 620, 2900, 15000), dig > 1 ? 6200 : 0); if (J > 3000 && T - (this.bs || 0) > 0.35) { this.swung = new Set(); this.bs = T; }
      if (sp > 13 && !this.fast) { this.fast = true; this.sim.emit('swing', 1); } else if (sp < 6) this.fast = false; if (t.y < 0.8 && v.y < -9) this.sim.emit('slam', t);
    }
    this.tool.setNextKinematicTranslation(t); this.tool.setNextKinematicRotation(q); this.sim._track({ body: this.tool, tr: this.toolTr, awake: true });
    this.strike(t, q, [0.85, 0.75, 0.85], v, J, 4, (this.phase || N) && J > 3000 ? (this.swung ||= new Set()) : null);
  }

  crane(dt, p) {
    const I = this.input, N = I.man, B = this.ball.body;
    const tv = N ? -N.swing * 1.5 : clamp(angDiff(I.yaw, this.turret) * 3, -1.5, 1.5); this.turretV += clamp(tv - this.turretV, -3.2 * dt, 3.2 * dt); this.turret += this.turretV * dt;
    if (N) { this.rope = clamp(this.rope + N.hoist * 4.5 * dt, 5, 13.4); if (Math.abs(N.hoist) > 0.2 && !this.wn) this.sim.emit('winch'); this.wn = Math.abs(N.hoist) > 0.2; }
    else if (I.b && !this.bWas) { this.ropeI = (this.ropeI + 1) % this.ropes.length; this.sim.emit('winch'); } this.bWas = I.b;
    const tl = this.ropes[this.ropeI]; if (!N) this.rope += clamp(tl - this.rope, -5 * dt, 5 * dt);
    const s = Math.sin(this.turret), c = Math.cos(this.turret), v = B.linvel(), bp = B.translation(), t = this.tip();
    const pull = N ? (N.drag > 0.12 ? N.drag : 0) : I.a ? 1 : 0;
    if (pull) { this.charge = Math.min(1, this.charge + (dt / 0.75) * pull); const k = 20 * pull * dt; v.x -= s * k; v.z -= c * k; }
    else if (this.charge > 0) { const k = (8 + 16 * this.charge) * (1 + this.up.impact * 0.06); v.x += s * k; v.z += c * k; this.charge = 0; this.sim.emit('swing', 1.4); }
    // cable inextensible: solo trabaja a tensión
    const o = this.pt0, tvx = (t.x - o.x) / dt, tvy = (t.y - o.y) / dt, tvz = (t.z - o.z) / dt; this.pt0 = t;
    let dx = bp.x - t.x, dy = bp.y - t.y, dz = bp.z - t.z; const d = Math.hypot(dx, dy, dz) || 1; dx /= d; dy /= d; dz /= d;
    v.y -= 0; const vr = (v.x - tvx) * dx + (v.y - 9.81 * dt - tvy) * dy + (v.z - tvz) * dz, ex = d + vr * dt - this.rope;
    this.taut = ex > -0.05;
    if (ex > 0) { const k = Math.min(ex / dt, Math.max(0, vr) + 14); v.x -= dx * k; v.y -= dy * k; v.z -= dz * k; }
    const sp = Math.hypot(v.x, v.y, v.z); if (sp > 4) for (const r of this.sim.rivals) { const q = r.pos(); if (r.ramCd <= 0 && Math.hypot(q.x - bp.x, q.y - bp.y, q.z - bp.z) < 3) { r.ramCd = 0.6; r.hurt(Math.min(45, (sp - 3) * 3.4 * this.power)); r.body.applyImpulse({ x: v.x * this.ball.mass * 0.8, y: 2 * r.mass, z: v.z * this.ball.mass * 0.8 }, true); v.x *= 0.4; v.z *= 0.4; this.sim.emit('ram', r, this, sp); } }
    if (sp > 7) { const T = this.sim.time; if (T - (this.bs || 0) > 0.35) this.swung = new Set(); this.bs = T; this.strike(bp, { x: 0, y: 0, z: 0, w: 1 }, [1.25, 1.25, 1.25], v, sp * 620, 6, this.swung ||= new Set()); }
    B.setLinvel(v, true); this.sim._track({ body: B, tr: this.ball.tr, awake: true });
  }
}

export class Charges {
  constructor(sim) { this.sim = sim; this.list = []; }
  throw(m, yaw, pitch) {
    const p = m.pos(), s = Math.sin(yaw), c = Math.cos(yaw), v = 17;
    this.list.push({ x: p.x + s * 1.5, y: p.y + 2.2, z: p.z + c * 1.5, vx: s * v, vy: 5 + clamp((0.55 - pitch) * 24, -4, 12), vz: c * v, stuck: false, r: Math.random() * 6 });
  }
  step(dt) {
    const { world: W, R, ref } = this.sim;
    for (const c of this.list) {
      if (c.e) { if (c.e.state === 2) { c.e = null; c.stuck = false; c.vx = c.vy = c.vz = 0; } else { const p = this.sim.worldPos(c.e), o = qRot(p.q, c.o); c.x = p.x + o.x; c.y = p.y + o.y; c.z = p.z + o.z; } continue; }
      if (c.stuck) continue;
      c.vy -= 9.81 * dt; const l = Math.hypot(c.vx, c.vy, c.vz) || 1, d = { x: c.vx / l, y: c.vy / l, z: c.vz / l };
      const h = W.castRay(new R.Ray(c, d), l * dt + 0.15, true, undefined, RAYG);
      if (h) {
        const t = (h.timeOfImpact ?? h.toi) - 0.12; c.x += d.x * t; c.y += d.y * t; c.z += d.z * t; c.stuck = true; this.sim.emit('stick', c);
        const o = ref.get(h.collider.handle);
        if (o && o.t === 'el') { const p = this.sim.worldPos(o.e), iq = { x: -p.q.x, y: -p.q.y, z: -p.q.z, w: p.q.w }; c.e = o.e; c.o = qRot(iq, { x: c.x - p.x, y: c.y - p.y, z: c.z - p.z }); }
      } else { c.x += c.vx * dt; c.y += c.vy * dt; c.z += c.vz * dt; }
    }
  }
  detonate(power = 1) { const L = this.list; this.list = []; L.forEach((c, i) => this.sim.after(0.02 + i * 0.16, () => this.sim.explode(c.x, c.y, c.z, 7.5, 1.05 * power))); return L.length; }
}

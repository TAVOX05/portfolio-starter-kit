// Núcleo de simulación: Rapier para el sólido rígido + un solver estructural
// propio (conectividad, reparto de cargas, sobreesfuerzo y colapso progresivo).
import { MAT } from './buildings.js';
import { PIECES, PATTERNS } from './patterns.js';
import { rng, qMul, qRot, qYaw, clamp } from './util.js';

export const DT = 1 / 60;
export const G = { ground: 1, stat: 2, dyn: 4, mach: 8, tool: 16, prop: 32, ball: 64 };
const grp = (m, f = 0xffff) => ((m << 16) | f) >>> 0;
export const groups = {
  ground: grp(G.ground), stat: grp(G.stat), dyn: grp(G.dyn), prop: grp(G.prop),
  mach: grp(G.mach, 0xffff & ~(G.tool | G.ball)), tool: grp(G.tool, 0xffff & ~(G.mach | G.ball)), ball: grp(G.ball, 0xffff & ~(G.mach | G.tool)),
};
const SAFETY = 3.1;      // factor de seguridad estructural sobre la carga de diseño
const DETACH_RATIO = 2.6; // sobrecarga a la que falla el piso entero
const MAX_CANT = 2;      // vanos en voladizo que aguanta una losa

export class Tr { // transformada con interpolación entre pasos
  constructor(body) { this.a = new Float32Array(7); this.b = new Float32Array(7); this.o = new Float32Array(7); this.read(body); this.a.set(this.b); this.awake = true; }
  read(body) { const p = body.translation(), q = body.rotation(), b = this.b; b[0] = p.x; b[1] = p.y; b[2] = p.z; b[3] = q.x; b[4] = q.y; b[5] = q.z; b[6] = q.w; }
  step(body) { this.a.set(this.b); this.read(body); }
  at(t) {
    const { a, b, o } = this;
    const s = a[3] * b[3] + a[4] * b[4] + a[5] * b[5] + a[6] * b[6] < 0 ? -1 : 1;
    let l = 0;
    for (let i = 0; i < 7; i++) { o[i] = i < 3 ? a[i] + (b[i] - a[i]) * t : a[i] * (1 - t) + b[i] * s * t; if (i > 2) l += o[i] * o[i]; }
    l = 1 / Math.sqrt(l || 1); o[3] *= l; o[4] *= l; o[5] *= l; o[6] *= l;
    return o;
  }
}

export class Sim {
  constructor(R, opts = {}) {
    this.R = R;
    this.opts = Object.assign({ maxShards: 320, maxChunks: 170, hull: false, iters: 4, seed: 7 }, opts);
    this.world = new R.World({ x: 0, y: -9.81, z: 0 });
    this.world.timestep = DT;
    this.world.numSolverIterations = this.opts.iters;
    this.queue = new R.EventQueue(true);
    this.ref = new Map();
    this.buildings = []; this.chunks = new Set(); this.shards = []; this.props = []; this.movers = new Set(); this.rivals = [];
    this.breakQ = []; this.timers = []; this.r = rng(this.opts.seed);
    this.time = 0; this.stamp = 1; this.handlers = {}; this.stats = { broken: 0, contacts: 0 };
    const g = this.world.createRigidBody(R.RigidBodyDesc.fixed());
    const c = this.world.createCollider(R.ColliderDesc.cuboid(400, 5, 400).setTranslation(0, -5, 0).setFriction(0.9).setCollisionGroups(groups.ground), g);
    this.ref.set(c.handle, { t: 'ground' });
  }
  on(ev, f) { (this.handlers[ev] ||= []).push(f); }
  emit(ev, a, b, c, d) { const L = this.handlers[ev]; if (L) for (const f of L) f(a, b, c, d); }
  after(t, f) { this.timers.push({ at: this.time + t, f }); }
  addWall(x, z, hx, hz) {
    const c = this.world.createCollider(this.R.ColliderDesc.cuboid(hx, 20, hz).setTranslation(x, 20, z).setCollisionGroups(groups.ground));
    this.ref.set(c.handle, { t: 'ground' });
  }

  // ───────────── Edificios ─────────────
  addBuilding(def, x, z, yaw = 0, meta = {}) {
    const R = this.R, q = qYaw(yaw);
    const body = this.world.createRigidBody(R.RigidBodyDesc.fixed().setTranslation(x, 0, z).setRotation(q));
    const b = { id: this.buildings.length, x, z, q, yaw, body, els: def.els, w: def.w, d: def.d, h: def.h, rad: Math.hypot(def.w, def.d) / 2 + 1, dirty: false, last: 0, meta, mass: 0, left: 0, falling: 0 };
    for (const e of b.els) {
      e.b = b; e.state = 0; e.holder = null; e.hp = 1; e.vis = 0; e.q0 = false; e.over = 0; e.nb = []; e.mark = 0;
      // dispersión de resistencia: siempre quedan piezas grandes entre el escombro
      e.tough = this.r() < 0.22 ? 3.2 : 0.8 + this.r() * 0.5;
      b.mass += e.mass;
      this._collider(e, body, false);
    }
    b.left = b.mass;
    this._link(b.els);
    this._loads(b, true);
    if (meta.tough) this.harden(b, meta.tough);
    b.levels = [...new Set(b.els.filter((e) => e.k > 0).map((e) => e.level))].sort((a, c) => a - c);
    this.buildings.push(b);
    return b;
  }
  // refuerzo: más resistencia al golpe y más reserva de carga
  harden(b, k) { for (const e of b.els) { e.T *= k; if (e.cap) e.cap *= 1 + (k - 1) * 0.6; } b.hard = (b.hard || 1) * k; }
  // réplica sísmica: fatiga todos los apoyos, sobre todo los de abajo
  quake(pow) {
    for (const b of this.buildings) {
      const k = pow * (b.meta.target || b.meta.protect ? 1 : 0.55);
      for (const e of b.els) { if (e.state !== 0 || e.q0) continue; const d = k * (e.k > 0 ? 1.2 - Math.min(0.8, e.level * 0.06) : 0.35) * (0.3 + this.r() * 1.1); e.hp -= d; e.vis = Math.max(e.vis, clamp(1 - e.hp, 0, 1)); if (e.hp <= 0) this._queueBreak(e, (this.r() - 0.5) * 3, 0, (this.r() - 0.5) * 3); }
      b.visDirty = true;
    }
    for (const p of this.props) if (!p.dead && p.free) p.body.applyImpulse({ x: (this.r() - 0.5) * p.mass * 3, y: p.mass * (1 + this.r() * 1.5), z: (this.r() - 0.5) * p.mass * 3 }, true);
  }
  removeMachine(m) { this.movers.delete(m); this.rivals = this.rivals.filter((r) => r !== m); this.world.removeRigidBody(m.body); if (m.tool) this.world.removeRigidBody(m.tool); if (m.ball) { this.movers.delete(m.ball); this.world.removeRigidBody(m.ball.body); } if (this.machine === m) this.machine = null; }
  _collider(e, body, dynamic) {
    const R = this.R, s = 0.035;
    const d = R.ColliderDesc.cuboid(Math.max(e.w / 2 - s, 0.04), Math.max(e.h / 2 - s, 0.04), Math.max(e.t / 2 - s, 0.04))
      .setTranslation(e.x, e.y, e.z).setRotation(e.q).setFriction(0.75).setRestitution(0.02)
      .setCollisionGroups(dynamic ? groups.dyn : groups.stat);
    if (dynamic) d.setMass(e.mass).setActiveEvents(R.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold((e.T * 0.35) / DT);
    e.col = this.world.createCollider(d, body);
    this.ref.set(e.col.handle, e.refo || (e.refo = { t: 'el', e }));
  }
  _drop(e) { this.ref.delete(e.col.handle); this.world.removeCollider(e.col, true); e.col = null; }
  _link(els) {
    const ax = els.map((e) => {
      const X = qRot(e.q, { x: 1, y: 0, z: 0 }), Y = qRot(e.q, { x: 0, y: 1, z: 0 }), Z = qRot(e.q, { x: 0, y: 0, z: 1 });
      const f = (k) => (Math.abs(X[k]) * e.w + Math.abs(Y[k]) * e.h + Math.abs(Z[k]) * e.t) / 2 + 0.1;
      return [e.x, e.y, e.z, f('x'), f('y'), f('z')];
    });
    for (let i = 0; i < els.length; i++) for (let j = i + 1; j < els.length; j++) {
      const a = ax[i], b = ax[j];
      if (Math.abs(els[i].level - els[j].level) > 2) continue;
      if (Math.abs(a[0] - b[0]) < a[3] + b[3] && Math.abs(a[1] - b[1]) < a[4] + b[4] && Math.abs(a[2] - b[2]) < a[5] + b[5]) { els[i].nb.push(els[j]); els[j].nb.push(els[i]); }
    }
  }
  // Reparto de carga por piso: diafragma rígido, N = k·(P/K + Mx·x + Mz·z)
  _loads(b, init) {
    const by = new Map();
    let top = 0;
    for (const e of b.els) if (e.state === 0 && !e.q0) { let a = by.get(e.level); if (!a) by.set(e.level, (a = [])); a.push(e); if (e.level > top) top = e.level; }
    let P = 0, px = 0, pz = 0, worst = null;
    for (let L = top; L >= 0; L--) {
      const row = by.get(L); if (!row) continue;
      if (P > 0) {
        let K = 0, kx = 0, kz = 0;
        for (const e of row) if (e.k) { K += e.k; kx += e.k * e.x; kz += e.k * e.z; }
        if (K > 0) {
          kx /= K; kz /= K;
          let Ix = 0, Iz = 0, Ixz = 0;
          for (const e of row) if (e.k) { const dx = e.x - kx, dz = e.z - kz; Ix += e.k * (dx * dx + 0.4); Iz += e.k * (dz * dz + 0.4); Ixz += e.k * dx * dz; }
          const Mx = px - P * kx, Mz = pz - P * kz, det = Ix * Iz - Ixz * Ixz || 1;
          const A = (Mx * Iz - Mz * Ixz) / det, B = (Mz * Ix - Mx * Ixz) / det;
          let hi = 0;
          for (const e of row) if (e.k) {
            const N = e.k * (P / K + A * (e.x - kx) + B * (e.z - kz));
            if (init) e.cap = Math.max(N * SAFETY, e.mass * 3, 2500 * e.k);
            else { e.ratio = N / e.cap; if (e.ratio > hi) hi = e.ratio; }
          }
          if (!init && hi > 1 && (!worst || hi > worst.hi)) worst = { L, hi, row, ex: Mx / P, ez: Mz / P };
        }
      }
      for (const e of row) { P += e.mass; px += e.mass * e.x; pz += e.mass * e.z; }
    }
    return worst;
  }
  _analyze(b) {
    // 1) Conectividad a cimentación con costo de voladizo (0-1 BFS)
    const S = ++this.stamp, buckets = [[]];
    for (let i = 1; i <= MAX_CANT; i++) buckets.push([]);
    for (const e of b.els) { if (e.state !== 0) continue; e.dist = 99; if (e.anchor && !e.q0) { e.dist = 0; buckets[0].push(e); } }
    for (let d = 0; d <= MAX_CANT; d++) {
      const Q = buckets[d];
      for (let i = 0; i < Q.length; i++) {
        const u = Q[i]; if (u.dist !== d || u.mark === S) continue; u.mark = S;
        for (const v of u.nb) {
          if (v.state !== 0 || v.q0) continue;
          const nd = d + (v.level > u.level ? 0 : 1);
          if (nd < v.dist && nd <= MAX_CANT) { v.dist = nd; buckets[nd].push(v); }
        }
      }
    }
    const loose = [];
    for (const e of b.els) if (e.state === 0 && !e.q0 && e.dist > MAX_CANT) loose.push(e);
    if (loose.length) this._detach(b, loose, 0, 0);
    // 2) Sobreesfuerzo
    const w = this._loads(b, false);
    if (w) {
      if (w.hi > DETACH_RATIO) {
        this._detach(b, b.els.filter((e) => e.state === 0 && !e.q0 && e.level > w.L), w.ex, w.ez);
        b.dirty = true;
      } else {
        let n = 0;
        for (const e of w.row) if (e.k && e.ratio > 1 && e.state === 0) {
          e.over += 0.12 * e.ratio; e.vis = Math.max(e.vis, Math.min(1, e.over)); b.visDirty = true;
          if (e.over > 0.5 && n < 3) { n++; this._queueBreak(e, 0, -1, 0); }
        }
        const e = w.row[0], p = this.worldPos(e);
        this.emit('creak', p.x, p.y, p.z, w.hi);
        b.dirty = true;
      }
    }
  }
  _components(els) {
    const S = ++this.stamp, V = ++this.stamp, out = [];
    for (const e of els) e.mark = S;
    for (const s of els) {
      if (s.mark !== S) continue;
      const comp = [s]; s.mark = V;
      for (let i = 0; i < comp.length; i++) for (const n of comp[i].nb) if (n.mark === S) { n.mark = V; comp.push(n); }
      out.push(comp);
    }
    return out;
  }
  _detach(b, els, ex, ez) {
    for (const comp of this._components(els)) {
      if (comp.length === 1 && comp[0].mat === 'glass') { this._queueBreak(comp[0], 0, 0, 0); continue; }
      const R = this.R;
      const body = this.world.createRigidBody(R.RigidBodyDesc.dynamic().setTranslation(b.x, 0, b.z).setRotation(b.q).setLinearDamping(0.02).setAngularDamping(0.12));
      const ch = this._chunk(b, body);
      for (const e of comp) { this._drop(e); this._adopt(e, ch); b.left -= e.mass; this._cash(e, 0.5); }
      this.emit('unstatic', b, comp);
      ch.mass0 = ch.mass;
      if (ex || ez) { // el centro de masa excéntrico empieza a volcar
        const l = Math.hypot(ex, ez), k = Math.min(0.22, l * 0.07) / l, v = qRot(b.q, { x: ez * k, y: 0, z: -ex * k });
        body.setAngvel(v, true);
      }
      if (ch.mass > 25000) { b.falling = this.time; this.emit('collapse', b, ch); }
    }
    b.dirty = true;
  }
  _chunk(b, body) {
    const ch = { t: 'chunk', b, body, els: new Set(), mass: 0, tr: new Tr(body), born: this.time, absorb: 0, restore: false, dirty: false, v: { x: 0, y: 0, z: 0 }, w: { x: 0, y: 0, z: 0 }, last: 0 };
    this.chunks.add(ch); this.movers.add(ch);
    return ch;
  }
  _adopt(e, ch) { this._collider(e, ch.body, true); e.state = 1; e.holder = ch; ch.els.add(e); ch.mass += e.mass; }
  _killChunk(ch) { this.chunks.delete(ch); this.movers.delete(ch); for (const e of ch.els) { this.ref.delete(e.col.handle); e.state = 2; e.col = null; } this.world.removeRigidBody(ch.body); ch.dead = true; }
  _resplit(ch) {
    ch.dirty = false;
    if (!ch.els.size) { this._killChunk(ch); return; }
    const comps = this._components([...ch.els].filter((e) => !e.q0));
    if (comps.length < 2) return;
    comps.sort((a, b) => b.length - a.length);
    const p = ch.body.translation(), q = ch.body.rotation(), v = ch.body.linvel(), w = ch.body.angvel(), c0 = ch.body.worldCom();
    for (let i = 1; i < comps.length; i++) {
      const comp = comps[i];
      const body = this.world.createRigidBody(this.R.RigidBodyDesc.dynamic().setTranslation(p.x, p.y, p.z).setRotation(q).setLinearDamping(0.02).setAngularDamping(0.2));
      const nc = this._chunk(ch.b, body);
      let cx = 0, cy = 0, cz = 0;
      for (const e of comp) { ch.els.delete(e); ch.mass -= e.mass; this._drop(e); this._adopt(e, nc); cx += e.x * e.mass; cy += e.y * e.mass; cz += e.z * e.mass; }
      const c = qRot(q, { x: cx / nc.mass, y: cy / nc.mass, z: cz / nc.mass });
      const rx = c.x + p.x - c0.x, ry = c.y + p.y - c0.y, rz = c.z + p.z - c0.z;
      body.setLinvel({ x: v.x + w.y * rz - w.z * ry, y: v.y + w.z * rx - w.x * rz, z: v.z + w.x * ry - w.y * rx }, true);
      body.setAngvel(w, true);
      nc.mass0 = nc.mass;
    }
  }
  worldPos(e) {
    let p, q;
    if (e.state === 1) { p = e.holder.body.translation(); q = e.holder.body.rotation(); } else { p = { x: e.b.x, y: 0, z: e.b.z }; q = e.b.q; }
    const v = qRot(q, e);
    return { x: v.x + p.x, y: v.y + p.y, z: v.z + p.z, q };
  }

  // ───────────── Daño y fractura ─────────────
  // J = impulso recibido en el paso (N·s). Devuelve true si el elemento cede.
  hit(e, J, dx = 0, dy = 0, dz = 0) {
    if (e.state === 2 || e.q0) return true;
    const h = e.b.hard || 1, x = (J * h) / (e.state === 1 ? e.T * e.tough : e.T); // el refuerzo reparte el daño, no lo anula
    if (x < 0.3) return false;
    e.hp -= (x - 0.25) / h;
    const nv = clamp(1 - e.hp, 0, 1);
    if (nv > e.vis + 0.04) { e.vis = nv; if (e.state === 0) e.b.visDirty = true; }
    if (e.hp <= 0) { this._queueBreak(e, dx, dy, dz); return true; }
    return false;
  }
  _queueBreak(e, dx, dy, dz) { if (e.q0 || e.state === 2) return; e.q0 = true; e.dx = dx; e.dy = dy; e.dz = dz; this.breakQ.push(e); }
  _cash(e, f) { if (e.paid) { f = 1 - e.paid; } if (f <= 0) return; e.paid = (e.paid || 0) + f; this.emit('cash', e.b, e.cash * f, e); }
  _break(e) {
    if (e.state === 2) return;
    const p = this.worldPos(e), q = qMul(p.q, e.q);
    let v = { x: e.dx || 0, y: e.dy || 0, z: e.dz || 0 }, w = { x: 0, y: 0, z: 0 };
    if (e.state === 1) {
      const ch = e.holder, lv = ch.v, c = ch.body.worldCom(); w = ch.w;
      const rx = p.x - c.x, ry = p.y - c.y, rz = p.z - c.z;
      v = { x: lv.x + w.y * rz - w.z * ry + v.x * 0.4, y: lv.y + w.z * rx - w.x * rz + v.y * 0.4, z: lv.z + w.x * ry - w.y * rx + v.z * 0.4 };
      ch.els.delete(e); ch.mass -= e.mass; ch.dirty = true;
      this._drop(e);
    } else {
      this._drop(e); e.b.left -= e.mass; e.b.dirty = true; this.emit('unstatic', e.b, [e]);
    }
    e.state = 2; this.stats.broken++;
    this._cash(e, 1);
    // la fractura debilita uniones vecinas
    for (const n of e.nb) {
      if (n.state === 2 || n.q0) continue;
      n.hp -= n.mat === 'glass' ? 0.7 : 0.1; n.vis = Math.max(n.vis, clamp(1 - n.hp, 0, 1));
      if (n.state === 0) n.b.visDirty = true;
      else if (this.r() < 0.35 && n.nb.length) { const k = n.nb[(this.r() * n.nb.length) | 0]; const i = k.nb.indexOf(n); if (i >= 0) k.nb.splice(i, 1); n.nb.splice(n.nb.indexOf(k), 1); }
      if (n.hp <= 0) this._queueBreak(n, v.x * 0.2, v.y * 0.2, v.z * 0.2);
      const i = n.nb.indexOf(e); if (i >= 0) n.nb.splice(i, 1);
    }
    const sp = Math.hypot(v.x, v.y, v.z);
    this.emit('break', e, p, v, sp);
    if (e.mat === 'glass') return;
    // cascajo
    const max = this.opts.maxShards, room = max - this.shards.length;
    const thin = Math.min(e.w, e.h) < 0.8;
    let kind;
    if (thin) kind = room > max * 0.3 ? 's3' : 's2';
    else kind = room > max * 0.55 && e.w * e.h > 9 ? 'p8' : room > max * 0.25 ? 'p5' : 'p3';
    const pats = PATTERNS[kind], ids = pats[(this.r() * pats.length) | 0];
    this._room(ids.length);
    for (const id of ids) this._shard(e, id, p, q, v, w);
  }
  _room(n) {
    let over = this.shards.length + n - this.opts.maxShards;
    if (over <= 0) return;
    for (let pass = 0; pass < 2 && over > 0; pass++) for (let i = 0; i < this.shards.length && over > 0; i++) {
      const s = this.shards[i];
      if (pass || s.body.isSleeping() || this.time - s.born > 6) { this._killShard(s, true); this.shards.splice(i--, 1); over--; }
    }
  }
  _killShard(s, fade) { if (s.dead) return; s.dead = true; this.ref.delete(s.col.handle); this.world.removeRigidBody(s.body); if (fade) this.emit('fade', s); }
  _shard(e, id, p, q, v, w) {
    const R = this.R, P = PIECES[id], r = this.r;
    const o = qRot(q, { x: P.cx * e.w, y: P.cy * e.h, z: 0 });
    const j = 0.8 + Math.min(3, Math.hypot(v.x, v.y, v.z) * 0.14);
    const body = this.world.createRigidBody(R.RigidBodyDesc.dynamic().setTranslation(p.x + o.x, p.y + o.y, p.z + o.z).setRotation(q)
      .setLinvel(v.x * 0.7 + w.y * o.z - w.z * o.y + (r() - 0.5) * j, v.y * 0.7 + w.z * o.x - w.x * o.z + r() * j * 0.5, v.z * 0.7 + w.x * o.y - w.y * o.x + (r() - 0.5) * j)
      .setAngvel({ x: (r() - 0.5) * j * 1.6, y: (r() - 0.5) * j, z: (r() - 0.5) * j * 1.6 }).setLinearDamping(0.05).setAngularDamping(0.5));
    const s = 0.9;
    let d = null;
    if (this.opts.hull) {
      const pts = new Float32Array(P.poly.length * 6);
      P.poly.forEach(([x, y], i) => { for (const k of [0, 1]) pts.set([(x - P.cx) * e.w * s, (y - P.cy) * e.h * s, (k - 0.5) * e.t * s], (i * 2 + k) * 3); });
      d = R.ColliderDesc.convexHull(pts);
    }
    if (!d) d = R.ColliderDesc.cuboid(Math.max(0.05, P.hx * e.w * s), Math.max(0.05, P.hy * e.h * s), Math.max(0.05, (e.t / 2) * s));
    const mass = Math.max(12, e.mass * P.area);
    d.setMass(mass).setFriction(0.8).setRestitution(0.04).setCollisionGroups(groups.dyn)
      .setActiveEvents(R.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(Math.min(2600, mass * 6 + 600) / DT);
    const col = this.world.createCollider(d, body);
    const sh = { t: 'shard', body, col, e, id, mass, born: this.time, tr: new Tr(body), hp: 1 };
    this.ref.set(col.handle, sh); this.shards.push(sh);
    return sh;
  }

  // ───────────── Explosiones ─────────────
  explode(x, y, z, R, pow = 1) {
    this.emit('boom', x, y, z, R);
    for (const b of this.buildings) {
      if (Math.hypot(b.x - x, b.z - z) > b.rad + R) continue;
      for (const e of b.els) {
        if (e.state !== 0) continue;
        const p = this.worldPos(e), dx = p.x - x, dy = p.y - y, dz = p.z - z, d = Math.max(0.5, Math.hypot(dx, dy, dz) - 0.8);
        if (d > R) continue;
        const f = (1 - d / R) ** 1.4 * pow, s = (13 * f) / d;
        this.hit(e, f * 22000, dx * s, dy * s + 3 * f, dz * s);
      }
    }
    const push = (body, mass, k) => {
      const c = body.worldCom ? body.worldCom() : body.translation(), dx = c.x - x, dy = c.y - y + 0.8, dz = c.z - z, d = Math.max(1, Math.hypot(dx, dy, dz));
      if (d > R * 1.4) return 0;
      const f = (1 - d / (R * 1.4)) * pow, dv = Math.min(17, (34000 * k) / mass) * f / d;
      body.applyImpulse({ x: dx * dv * mass, y: dy * dv * mass, z: dz * dv * mass }, true);
      return f;
    };
    for (const s of this.shards) push(s.body, s.mass, 1);
    for (const c of [...this.chunks]) { if (push(c.body, c.mass, 1.5) > 0 || c.mass > 20000) for (const e of c.els) { const p = this.worldPos(e), d = Math.hypot(p.x - x, p.y - y, p.z - z); if (d < R) this.hit(e, (1 - d / R) * 22000 * pow); } }
    for (const p of this.props) { if (p.dead) continue; const t = p.body.translation(), d = Math.hypot(t.x - x, t.y - y, t.z - z); if (d < R * 1.2) this.hitProp(p, (1 - d / (R * 1.2)) * 60000 * pow, null); if (!p.dead && p.free) push(p.body, p.mass, 0.6); }
    for (const m of [this.machine, ...this.rivals]) if (m) { const f = push(m.body, m.mass * 2.5, 1); if (f > 0) m.hurt(f * (m.rival ? 34 : 16)); }
  }

  // ───────────── Mobiliario urbano ─────────────
  addProp(type, spec, x, z, yaw = 0, y = 0) {
    const R = this.R, [hx, hy, hz] = spec.half;
    const D = spec.fixed ? R.RigidBodyDesc.fixed() : R.RigidBodyDesc.dynamic();
    const body = this.world.createRigidBody(D.setTranslation(x, y + hy, z).setRotation(qYaw(yaw)).setAngularDamping(0.6).setLinearDamping(0.12).setSleeping(!spec.fixed));
    const col = this.world.createCollider((spec.cyl ? R.ColliderDesc.cylinder(hy, hx) : R.ColliderDesc.cuboid(hx, hy, hz)).setMass(spec.mass).setFriction(spec.fric ?? 0.6)
      .setCollisionGroups(groups.prop).setActiveEvents(R.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(spec.break * 0.3 / DT), body);
    const p = { t: 'prop', type, spec, body, col, mass: spec.mass, hp: 1, free: !spec.fixed, tr: new Tr(body), color: spec.color, squash: 1, x, z, half: spec.half };
    this.ref.set(col.handle, p); this.props.push(p);
    return p;
  }
  hitProp(p, J, mover) {
    if (p.dead || J < p.spec.break * 0.35) return false;
    p.hp -= J / p.spec.break;
    if (!p.free) {
      if (p.hp > 0.6) return false;
      p.free = true; p.body.setBodyType(this.R.RigidBodyType.Dynamic, true);
      if (mover && mover.v) p.body.setAngvel({ x: mover.v.z * 0.25, y: 0, z: -mover.v.x * 0.25 }, true);
      this.emit('propfree', p); this.emit('cash', null, p.spec.cash || 40);
      if (mover) { mover.restore = true; mover.absorb += 4000; }
      return true;
    }
    if (p.hp <= 0 && !p.wreck) {
      p.wreck = true; this.emit('cash', null, p.spec.cash || 100); this.emit('propwreck', p);
      if (p.spec.boom && (p.spec.boom >= 1 || this.r() < p.spec.boom)) {
        this.after(0.08 + this.r() * 0.35, () => { if (p.dead) return; const t = p.body.translation(); p.dead = true; this.ref.delete(p.col.handle); this.world.removeRigidBody(p.body); this.emit('propboom', p); this.explode(t.x, t.y, t.z, p.spec.R || 6, p.spec.pow || 0.6); });
      }
    }
    return true;
  }

  // ───────────── Paso ─────────────
  step() {
    const W = this.world;
    this.time += DT;
    for (let i = 0; i < this.timers.length; i++) if (this.timers[i].at <= this.time) { const t = this.timers.splice(i--, 1)[0]; t.f(); }
    if (this.machine) this.machine.step(DT);
    for (const m of this.rivals) m.step(DT);
    for (const m of this.movers) { m.absorb = 0; m.restore = false; if (!m.body.isSleeping()) { m.v = m.body.linvel(); m.w = m.body.angvel(); } }
    W.step(this.queue);
    const evs = [];
    this.queue.drainContactForceEvents((ev) => evs.push([ev.collider1(), ev.collider2(), ev.totalForceMagnitude()]));
    this.stats.contacts = evs.length;
    for (const [c1, c2, F] of evs) {
      const a = this.ref.get(c1), b = this.ref.get(c2);
      if (!a || !b) continue;
      const J = F * DT; this._contact(a, b, J); this._contact(b, a, J);
      if (J > 9000) this.emit('thud', a, b, J);
    }
    // conservación de energía: quien rompe sigue avanzando con lo que le sobra
    for (const m of this.movers) if (m.restore) {
      const k = 0.5 * m.mass * (m.v.x ** 2 + m.v.y ** 2 + m.v.z ** 2), f = Math.sqrt(Math.max(0, 1 - m.absorb / (k + 1)));
      const n = m.body.linvel();
      if (f > 0 && k * f * f > 0.5 * m.mass * (n.x ** 2 + n.y ** 2 + n.z ** 2)) { m.body.setLinvel({ x: m.v.x * f, y: m.v.y * f, z: m.v.z * f }, true); m.body.setAngvel({ x: m.w.x * f, y: m.w.y * f, z: m.w.z * f }, true); }
    }
    for (let n = 0; n < 14 && this.breakQ.length; n++) this._break(this.breakQ.shift());
    let k = 0;
    for (const ch of [...this.chunks]) if (ch.dirty && k++ < 8) this._resplit(ch);
    k = 0;
    for (const b of this.buildings) if (b.dirty && this.time - b.last > 0.12 && k < 2) { b.dirty = false; b.last = this.time; k++; this._analyze(b); }
    this._clean();
    for (const c of this.chunks) this._track(c);
    for (const s of this.shards) this._track(s);
    for (const p of this.props) if (!p.dead && p.free) this._track(p);
  }
  _track(o) {
    const sl = o.body.isSleeping();
    if (sl && !o.awake) return;
    o.tr.step(o.body); if (sl) o.tr.a.set(o.tr.b);
    o.awake = !sl; o.moved = true;
  }
  _contact(a, b, J) {
    // a recibe el daño, b es quien golpea
    const mv = b.t === 'el' ? (b.e.state === 1 ? b.e.holder : null) : b.mover || null;
    if (a.t === 'el') {
      const e = a.e, was = e.q0, v = mv ? mv.v : { x: 0, y: 0, z: 0 };
      if (this.hit(e, J * (b.power || 1), v.x, v.y, v.z)) {
        const own = e.state === 1 ? e.holder : null, E = was ? 0 : e.E;
        if (own) { own.restore = true; own.absorb += E; }
        if (mv) { mv.restore = true; mv.absorb += E * (mv.drag || 1); }
        if (!was && b.onBreak) b.onBreak(e);
      }
    } else if (a.t === 'shard') {
      if (J > a.mass * 26 + 2500) { a.hp -= 0.5; if (a.hp <= 0) { a.crush = true; if (mv) mv.restore = true; } }
    } else if (a.t === 'prop') this.hitProp(a, J, mv);
    else if (a.t === 'mach') a.mover.struck(b, J);
  }
  _clean() {
    for (let i = 0; i < this.shards.length; i++) {
      const s = this.shards[i];
      if (s.crush) { const p = s.body.translation(); this.emit('crush', s, p); this._killShard(s, false); this.shards.splice(i--, 1); }
      else if (s.tr.b[1] < -8) { this._killShard(s, false); this.shards.splice(i--, 1); }
    }
    if (this.chunks.size > this.opts.maxChunks) {
      let n = this.chunks.size - this.opts.maxChunks;
      for (const c of this.chunks) { if (n <= 0) break; if (c.els.size < 4 && this.time - c.born > 3) { for (const e of c.els) this._queueBreak(e, 0, 0, 0); n--; } }
    }
  }
  settle(b) { return 1 - b.left / b.mass; } // fracción destruida
}

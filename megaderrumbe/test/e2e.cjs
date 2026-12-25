// Recorrido real con toques: menú → contrato → conducir → C4 → pausa → resultado → taller.
const { chromium } = require('playwright'); const assert = require('assert');
(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const c = await b.newContext({ viewport: { width: 800, height: 360 }, hasTouch: true, isMobile: true, deviceScaleFactor: 1, offline: true }), p = await c.newPage(), errs = [], net = [];
  p.on('pageerror', (e) => errs.push(e.message)); p.on('console', (m) => m.type() === 'error' && errs.push(m.text())); p.on('request', (r) => /^https?:/.test(r.url()) && net.push(r.url()));
  await p.addInitScript(() => { if (!localStorage.getItem('megaderrumbe-v1')) localStorage.setItem('megaderrumbe-v1', JSON.stringify({ q: 'baja', cash: 20000, v: 2 })); });
  await p.goto('file://' + process.cwd() + '/dist/megaderrumbe.html'); await p.waitForFunction('window.__game', null, { timeout: 60000 });
  const S = (f) => p.evaluate(f), shot = process.argv[2] ? (n) => p.screenshot({ path: process.argv[2] + '/' + n + '.png' }) : () => {};
  await p.tap('[data-k=shop]'); await shot('e_shop'); await p.tap('[data-b=excavator]'); await p.tap('[data-u=motor]'); assert(await S(() => __game.save.own.excavator && __game.save.up.motor === 1 && __game.save.cash === 8500), 'compras'); await p.tap('.back');
  await p.tap('[data-k=opts]'); await shot('e_opts'); await p.tap('.back');
  await p.tap('[data-k=jobs]'); await shot('e_jobs'); assert.equal(await p.locator('.job:not([disabled])').count(), 2); await p.locator('.job').first().tap(); await shot('e_permit'); await p.tap('.cta'); await p.waitForFunction(() => __game.mode === 'play', null, { timeout: 30000 });
  const cdp = await c.newCDPSession(p), T = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([x, y, id]) => ({ x, y, id })) });
  const y0 = await S(() => __game.view.yaw), p0 = await S(() => __game.machine.pos());
  await T('touchStart', [[150, 250, 1]]); await T('touchMove', [[150, 195, 1]]); await T('touchStart', [[150, 195, 1], [420, 160, 2]]); await T('touchMove', [[150, 195, 1], [330, 165, 2]]); await p.waitForTimeout(2500);
  assert(await S(() => __game.inp.jy) > 0.9, 'palanca'); assert.notEqual(await S(() => __game.view.yaw), y0, 'cámara multitoque'); await T('touchEnd', []);
  const p1 = await S(() => __game.machine.pos()); assert(Math.hypot(p1.x - p0.x, p1.z - p0.z) > 1, 'avanza'); assert.equal(await S(() => __game.inp.jy), 0);
  await S(() => { __game.G.c4 = 2; }); await p.waitForTimeout(200); await p.tap('.act.c'); await p.waitForTimeout(500); assert(await p.locator('.act.d').isVisible(), 'detonar visible'); await p.tap('.act.d'); await p.waitForTimeout(500); assert(!(await p.locator('.act.d').isVisible()));
  await p.tap('.pau'); assert.equal(await S(() => __game.mode), 'pause'); await shot('e_pause'); await p.tap('[data-p=go]'); assert.equal(await S(() => __game.mode), 'play');
  await S(() => { for (const b of __game.city.targets) for (const e of b.els) if (e.level === 0) __game.sim._queueBreak(e, 0, 0, 0); }); await p.waitForFunction(() => __game.mode === 'end', null, { timeout: 60000 }); await p.waitForTimeout(900); await shot('e_res');
  assert(await S(() => __game.save.stars.m1 >= 1), 'estrellas'); assert(await S(() => JSON.parse(localStorage['megaderrumbe-v1']).stars.m1 >= 1), 'guardado'); await p.tap('[data-e=nx]'); assert.match(await p.textContent('.perm h3'), /Manzana/);
  assert.deepEqual(errs, []); assert.deepEqual(net, []); console.log('e2e OK, sin errores ni peticiones de red'); await b.close();
})().catch((e) => { console.error('FALLO', e.message); process.exit(1); });

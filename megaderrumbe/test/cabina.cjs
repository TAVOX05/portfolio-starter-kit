// Cabina con toques reales: cambiar de vista, mover palancas con varios dedos, mirar, pausar y ajustar los mandos.
const { chromium } = require('playwright'); const assert = require('assert');
(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const c = await b.newContext({ viewport: { width: 800, height: 360 }, hasTouch: true, isMobile: true, deviceScaleFactor: 1, offline: true }), p = await c.newPage(), errs = [];
  p.on('pageerror', (e) => errs.push(e.message)); p.on('console', (m) => m.type() === 'error' && errs.push(m.text()));
  await p.addInitScript(() => { if (!localStorage.getItem('megaderrumbe-v1')) localStorage.setItem('megaderrumbe-v1', JSON.stringify({ q: 'baja', cash: 20000, v: 2, own: { dozer: 1, excavator: 1 } })); });
  await p.goto('file://' + process.cwd() + '/dist/megaderrumbe.html'); await p.waitForFunction('window.__game', null, { timeout: 60000 });
  const S = (f, a) => p.evaluate(f, a), shot = process.argv[2] ? (n) => p.screenshot({ path: process.argv[2] + '/' + n + '.png' }) : () => {}, wait = (f, a) => p.waitForFunction(f, a, { timeout: 20000 });
  const cdp = await c.newCDPSession(p), T = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([x, y, id]) => ({ x, y, id })) }), at = (id) => S((id) => { const l = __game.levers.by[id]; return [l.px, l.py]; }, id);
  await S(() => __game.start(__game.MISSIONS[0], 'dozer')); await wait(() => __game.mode === 'play'); assert.equal(await S(() => __game.levers), null, 'empieza en exterior');
  await p.tap('.vis'); await wait(() => __game.levers && __game.levers.by.L.px > 0); assert(await S(() => JSON.parse(localStorage['megaderrumbe-v1']).cab), 'la vista se guarda'); assert(!(await p.locator('.act.a').isVisible()), 'sin botones de más'); await p.waitForTimeout(400); await shot('n_t1');
  const [l, r, bl] = [await at('L'), await at('R'), await at('blade')], z0 = await S(() => __game.machine.pos());
  await T('touchStart', [[...l, 1]]); await T('touchMove', [[l[0], l[1] - 80, 1]]); assert(await S(() => __game.levers.by.L.ty === 1 && __game.levers.by.R.ty === 1), 'un dedo mueve las dos orugas');
  await T('touchStart', [[l[0], l[1] - 80, 1], [...bl, 2]]); await T('touchMove', [[l[0], l[1] - 80, 1], [bl[0], bl[1] + 70, 2]]); await wait(() => __game.machine.bladeUp > 1); await shot('n_t2');
  await wait((z) => { const q = __game.machine.pos(); return Math.hypot(q.x - z.x, q.z - z.z) > 1; }, z0); await T('touchEnd', []); assert(await S(() => __game.levers.L.every((q) => q.ty === 0)), 'al soltar vuelven');
  await T('touchStart', [[...l, 1], [...r, 2]]); await T('touchMove', [[l[0], l[1] - 80, 1], [r[0], r[1] + 80, 2]]); assert.deepEqual(await S(() => [__game.levers.by.L.ty, __game.levers.by.R.ty]), [1, -1], 'dos dedos, dos orugas'); await T('touchEnd', []);
  await T('touchStart', [[400, 130, 3]]); await T('touchMove', [[300, 130, 3]]); assert(await S(() => Math.abs(__game.view.look.yaw)) > 0.2, 'mirar alrededor'); await T('touchEnd', []); await wait(() => Math.abs(__game.view.look.yaw) < 0.03);
  const tb = await at('turbo'); await p.touchscreen.tap(...tb); assert.equal(await S(() => __game.levers.by.turbo.ty), 1, 'turbo prendido');
  await p.tap('.pau'); await shot('n_t3'); await p.locator('[data-o=lev][data-v=false]').tap(); assert(await p.locator('[data-o=lev][data-v=false].on').isVisible()); assert.equal(await S(() => __game.mode), 'pause'); await p.tap('[data-p=go]'); assert(await p.locator('.act.a').isVisible(), 'mandos simples en cabina'); await p.waitForTimeout(500); await shot('n_t4');
  await T('touchStart', [[150, 250, 1]]); await T('touchMove', [[150, 190, 1]]); assert(await S(() => __game.inp.jy) > 0.9, 'palanca virtual'); await T('touchEnd', []);
  await p.tap('.vis'); await wait(() => !__game.levers); assert.equal(await S(() => __game.machine.input.man), null); assert(await S(() => __game.view.mv.roof.visible), 'el techo vuelve'); await p.tap('.vis'); await S(() => { __game.save.lev = true; });
  for (const k of ['excavator', 'crane']) { await S((k) => __game.start(__game.MISSIONS[0], k), k); await wait(() => __game.mode === 'play' && __game.levers && __game.levers.by.left && __game.levers.by.left.px > 0);
    const q = await at('left'), t0 = await S(() => __game.machine.turret); await T('touchStart', [[...q, 1]]); await T('touchMove', [[q[0] + 60, q[1], 1]]); await wait((t) => __game.machine.turret - t < -0.3, t0); await T('touchEnd', []); await p.waitForTimeout(300); await shot('n_' + k); }
  await p.keyboard.press('v'); await wait(() => !__game.levers); await p.keyboard.press('v'); await p.keyboard.down('w'); await wait(() => __game.levers && __game.levers.by.L.ty === 1); await p.keyboard.up('w');
  assert.deepEqual(errs, []); console.log('cabina OK'); await b.close();
})().catch((e) => { console.error('FALLO', e.message); process.exit(1); });

const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const q = process.argv[2] || 'media', out = process.argv[3];
  const c = await b.newContext({ viewport: { width: 844, height: 390 }, hasTouch: true, isMobile: true, deviceScaleFactor: 1 });
  const p = await c.newPage(); p.on('console', (m) => ['error', 'warning'].includes(m.type()) && !/GPU stall|useProgram/.test(m.text()) && console.log(m.type(), m.text().slice(0, 900))); p.on('pageerror', (e) => console.log('PAGEERR', e.stack.slice(0, 600)));
  await p.addInitScript((q) => { if (!localStorage.getItem('megaderrumbe-v1')) localStorage.setItem('megaderrumbe-v1', JSON.stringify({ q, seen: true, cash: 12000, own: { dozer: 1, excavator: 1 } })); }, q);
  const t = Date.now(); await p.goto('file://' + process.cwd() + '/dist/megaderrumbe.html'); await p.waitForFunction('window.__game', null, { timeout: 90000 }).catch(() => {}); console.log('boot', Date.now() - t);
  const shot = (n) => p.screenshot({ path: `${out}/${n}.png`, timeout: 90000 }); await p.waitForTimeout(1500);
  await require(process.argv[4])({ p, shot }); await b.close();
})();

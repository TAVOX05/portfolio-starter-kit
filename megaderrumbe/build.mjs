import esbuild from 'esbuild';
import fs from 'node:fs';
import http from 'node:http';
const arg = process.argv[2];
if (arg === '--test') {
  await esbuild.build({ entryPoints: ['test/entry.js'], bundle: true, format: 'esm', platform: 'node', outfile: 'dist/test.mjs', logLevel: 'error' });
  process.exit();
}
export async function build() {
  const r = await esbuild.build({ entryPoints: ['src/main.js'], bundle: true, minify: true, format: 'iife', target: 'es2021', write: false, loader: { '.woff2': 'dataurl', '.css': 'text' }, logLevel: 'error' });
  const js = r.outputFiles[0].text.replace(/<\/script/g, '<\\/script');
  const html = fs.readFileSync('src/index.html', 'utf8').replace('/*APP*/', () => js);
  fs.mkdirSync('dist', { recursive: true });
  fs.writeFileSync('dist/megaderrumbe.html', html);
  console.log('dist/megaderrumbe.html', (html.length / 1e6).toFixed(2), 'MB');
}
await build();
if (arg === '--serve') http.createServer(async (q, s) => { try { await build(); } catch (e) { console.error(e.message); } s.setHeader('content-type', 'text/html; charset=utf-8'); s.end(fs.readFileSync('dist/megaderrumbe.html')); }).listen(5173, () => console.log('http://localhost:5173'));

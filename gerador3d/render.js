// Renderiza os quadros: node render.js <saida_dir> [fps] [t0] [t1] [passo_teste]
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const ROOT = __dirname;
const [out = 'frames', fps = '30', t0s, t1s, steps] = process.argv.slice(2);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.woff2': 'font/woff2' };
const srv = http.createServer((q, r) => {
  const f = path.join(ROOT, decodeURIComponent(q.url.split('?')[0]));
  if (!f.startsWith(ROOT) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); }
  r.writeHead(200, { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r);
}).listen(0);
(async () => {
  const port = srv.address().port;
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 1080, height: 1920 } });
  p.on('console', m => { if (m.type() === 'error') console.error('PAGE', m.text()); });
  p.on('pageerror', e => console.error('PAGEERR', e.message));
  await p.goto(`http://127.0.0.1:${port}/scene.html`);
  await p.waitForFunction('window.ready === true', null, { timeout: 120000 });
  const total = await p.evaluate('window.TOTAL');
  fs.mkdirSync(out, { recursive: true });
  const F = +fps, a = t0s ? +t0s : 0, z = t1s ? +t1s : total;
  const times = [];
  if (steps) for (const t of steps.split(',')) times.push(+t);
  else for (let i = Math.round(a * F); i < Math.round(z * F); i++) times.push(i / F);
  const el = await p.$('#wrap'); let n = 0; const st = Date.now();
  for (const t of times) {
    await p.evaluate(t => window.renderAt(t), t);
    const name = steps ? `s_${t.toFixed(2)}.jpg` : `f${String(Math.round(t * F)).padStart(5, '0')}.jpg`;
    await el.screenshot({ path: path.join(out, name), type: 'jpeg', quality: 93 });
    if (++n % 60 === 0) console.log(n, '/', times.length, ((Date.now() - st) / n).toFixed(0), 'ms/frame');
  }
  await b.close(); srv.close();
  console.log('done', n, 'frames', ((Date.now() - st) / 1000).toFixed(1), 's');
})();

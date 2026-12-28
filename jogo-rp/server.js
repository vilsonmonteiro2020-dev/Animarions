// Servidor da cidade: entrega os arquivos do jogo e retransmite os jogadores por WebSocket.
import http from 'node:http';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomBytes } from 'node:crypto';
import { gzip } from 'node:zlib';
import { promisify } from 'node:util';
import { WebSocketServer } from 'ws';

const RAIZ = path.join(path.dirname(fileURLToPath(import.meta.url)), 'public');
const PORTA = process.env.PORT || 3000, MAX = +process.env.MAX_JOGADORES || 40;
const TIPOS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.jpg': 'image/jpeg', '.webp': 'image/webp' };
const compacta = promisify(gzip), prontos = new Map(); // textos grandes vão compactados (os personagens caem de 4,4 MB para menos da metade)

const srv = http.createServer(async (q, r) => {
  try {
    const p = decodeURIComponent(new URL(q.url, 'http://x').pathname);
    const arq = path.normalize(path.join(RAIZ, p === '/' ? 'index.html' : p));
    if (!arq.startsWith(RAIZ + path.sep)) throw 0;
    let b = await readFile(arq); const ext = path.extname(arq), c = { 'content-type': TIPOS[ext] || 'application/octet-stream', 'cache-control': /\/gente\//.test(p) ? 'max-age=86400' : 'no-cache', vary: 'accept-encoding' };
    if (/\.(js|json|css|html)$/.test(ext) && /gzip/.test(q.headers['accept-encoding'] || '')) { let z = prontos.get(arq); if (!z || !z.de.equals(b)) prontos.set(arq, z = { de: b, gz: await compacta(b) }); b = z.gz; c['content-encoding'] = 'gzip'; }
    r.writeHead(200, c); r.end(b);
  } catch { r.writeHead(404); r.end('404'); }
});

const cidades = new Map(); // nome -> Map(id -> jogador)
const wss = new WebSocketServer({ server: srv, path: '/ws', maxPayload: 4096 });
const manda = (w, d) => w.readyState === 1 && w.bufferedAmount < 1e6 && w.send(typeof d === 'string' ? d : JSON.stringify(d));

wss.on('connection', w => {
  let eu = null, cota = 60; w.vivo = true;
  const recarga = setInterval(() => cota = Math.min(60, cota + 30), 1000); // ~30 msg/s
  w.on('pong', () => w.vivo = true); w.on('error', () => {});
  w.on('message', m => {
    if (--cota < 0) { if (cota < -200) w.terminate(); return; }
    let d; try { d = JSON.parse(m); } catch { return; }
    if (!d || typeof d !== 'object') return;
    if (d.t === 'entrar' && !eu) {
      const nome = String(d.c || 'principal').toLowerCase().replace(/[^a-z0-9-]/g, '').slice(0, 24) || 'principal';
      if (!cidades.has(nome)) { if (cidades.size >= 200) return manda(w, { t: 'cheia' }); cidades.set(nome, new Map()); }
      const c = cidades.get(nome); if (c.size >= MAX) return manda(w, { t: 'cheia' });
      eu = { id: randomBytes(6).toString('hex'), w, c, nome, st: null, novo: false }; c.set(eu.id, eu);
      manda(w, { t: 'ola', id: eu.id }); manda(w, { t: 'e', l: [...c.values()].filter(j => j.st).map(j => [j.id, j.st]) });
    } else if (d.t === 'st' && eu && d.s && typeof d.s === 'object' && Array.isArray(d.s.p)) { eu.st = d.s; eu.novo = true; }
    else if (d.t === 'ev' && eu && typeof d.k === 'string' && d.k.length < 16) {
      const s = JSON.stringify({ t: 'ev', de: eu.id, k: d.k, d: d.d });
      if (d.para) { const a = eu.c.get(d.para); if (a) manda(a.w, s); } else for (const j of eu.c.values()) if (j !== eu) manda(j.w, s);
    }
  });
  w.on('close', () => {
    clearInterval(recarga); if (!eu) return; eu.c.delete(eu.id);
    for (const j of eu.c.values()) manda(j.w, { t: 'saiu', id: eu.id });
    if (!eu.c.size) cidades.delete(eu.nome);
  });
});
setInterval(() => { for (const c of cidades.values()) { const l = []; for (const j of c.values()) if (j.novo) { l.push([j.id, j.st]); j.novo = false; } if (l.length) { const s = JSON.stringify({ t: 'e', l }); for (const j of c.values()) manda(j.w, s); } } }, 80);
setInterval(() => { for (const w of wss.clients) { if (!w.vivo) { w.terminate(); continue; } w.vivo = false; w.ping(); } }, 20000);
srv.listen(PORTA, () => console.log(`Costa Neon RP no ar: http://localhost:${PORTA}`));

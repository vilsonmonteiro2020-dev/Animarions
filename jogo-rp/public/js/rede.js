// Rede: mesma interface para dois transportes.
//  - servidor próprio (server.js) por WebSocket
//  - sala ao vivo do claude.ai, quando a página é aberta como artifact
// Estado = objeto absoluto enviado ~10x/s. Eventos = momentos curtos (chat, dano, multa...).
const Rede = {
  modo: 'solo', ligado: false, id: 'eu', pares: new Map(), seq: Date.now(), fila: [],
  aoEvento() {}, aoStatus() {},

  status(l, txt) { this.ligado = l; this.aoStatus(l, txt); },
  async conectar(cidade) {
    this.cidade = cidade;
    if (window.claude?.use) return this.sala(cidade);
    if (location.protocol.startsWith('http')) return this.ws();
    this.status(false, 'Sem conexão: jogando sozinho');
  },

  // --- WebSocket ---
  ws(tent = 0) {
    this.modo = 'ws';
    const s = this.s = new WebSocket(new URL('ws', location.href.split(/[?#]/)[0]).href.replace(/^http/, 'ws'));
    s.onopen = () => { tent = 0; s.send(JSON.stringify({ t: 'entrar', c: this.cidade })); };
    s.onmessage = m => {
      let d; try { d = JSON.parse(m.data); } catch { return; }
      if (d.t === 'ola') { this.id = d.id; this.pares.clear(); this.status(true, 'Online'); }
      else if (d.t === 'cheia') { this.cheia = true; this.status(false, 'Cidade cheia: tente outra'); s.close(); }
      else if (d.t === 'e') for (const [id, st] of d.l) { if (id !== this.id) this.receber(id, st); }
      else if (d.t === 'saiu') this.pares.delete(d.id);
      else if (d.t === 'ev') this.entregar(d.de, d.k, d.d);
    };
    s.onclose = () => { this.pares.clear(); if (this.cheia) return; this.status(false, 'Reconectando…'); setTimeout(() => this.ws(tent + 1), Math.min(15000, 1000 * 2 ** tent)); };
  },

  // --- Sala do claude.ai: tudo viaja pela "presença", que qualquer visitante pode enviar ---
  async sala(cidade) {
    this.modo = 'sala'; this.status(false, 'Conectando…');
    const room = await window.claude.use('room').catch(() => null);
    if (!room) return this.status(false, 'Sem conexão: jogando sozinho');
    let r = room;
    if (cidade !== 'principal') try { r = await room.join(cidade); } catch { return this.status(false, 'Não deu pra entrar nessa cidade'); }
    this.r = r; const visto = new Map();
    const falha = () => { this.pares.clear(); this.r = null; this.status(false, 'Sem conexão: jogando sozinho'); };
    r.onPeers(({ peers, left }) => {
      for (const p of left) { this.pares.delete(p.peer); visto.delete(p.peer); }
      for (const p of peers) {
        if (p.sameTab) { this.id = p.peer; continue; }
        const { s, e } = p.presence; if (!s) continue;
        if (this._st?.get(p.peer) !== p.presence) { (this._st ||= new Map()).set(p.peer, p.presence); this.receber(p.peer, s); }
        const l = Array.isArray(e) ? e.slice(0, 12) : [];
        if (!visto.has(p.peer)) { visto.set(p.peer, Math.max(0, ...l.map(x => +x?.[0] || 0))); continue; }
        for (const x of l) if (Array.isArray(x) && x[0] > visto.get(p.peer)) { visto.set(p.peer, x[0]); if (!x[3] || x[3] === this.id) this.entregar(p.peer, x[1], x[2]); }
      }
    }, falha);
    r.onConnection(c => this.status(c, c ? 'Online' : 'Reconectando…'), () => {});
  },

  receber(id, bruto) {
    const st = limparEstado(bruto); if (!st) return;
    let p = this.pares.get(id); if (!p) this.pares.set(id, p = { id, hist: [] });
    p.st = st; p.hist.push({ t: performance.now(), x: st.p[0], y: st.p[1], z: st.p[2], h: st.p[3] }); if (p.hist.length > 12) p.hist.shift();
  },
  entregar(de, k, d) { const p = this.pares.get(de); if (p && typeof k === 'string') try { this.aoEvento(p, k, d && typeof d === 'object' ? d : {}); } catch (e) { console.warn(e); } },

  enviar(st) {
    if (this.modo === 'ws') { if (this.ligado && this.s.readyState === 1) this.s.send(JSON.stringify({ t: 'st', s: st })); }
    else if (this.r) { const agora = Date.now(); this.fila = this.fila.filter(f => agora - f.t < 4000).slice(-8); this.r.presence({ s: st, e: this.fila.map(f => f.e) }).catch(() => {}); }
  },
  evento(k, d = {}, para = null) {
    if (this.modo === 'ws') { if (this.ligado) this.s.send(JSON.stringify({ t: 'ev', k, d, para })); }
    else this.fila.push({ t: Date.now(), e: [this.seq = Math.max(this.seq + 1, Date.now()), k, d, para] });
  },
};

// Nada que vem da rede é confiável: tudo é validado antes de usar.
const num = (v, a, b, p = 0) => Number.isFinite(v) ? clamp(v, a, b) : p;
const txt = (v, n) => typeof v === 'string' ? v.replace(/[\u0000-\u001f\u200b-\u200f\u202a-\u202e]/g, '').slice(0, n) : '';
function limparEstado(s) {
  if (!s || typeof s !== 'object' || !Array.isArray(s.p)) return null;
  const c = Array.isArray(s.c) && Object.hasOwn(CARROS, s.c[3]) ? [num(s.c[0], -400, 400), num(s.c[1], -400, 400), num(s.c[2], -1e4, 1e4), s.c[3], num(s.c[4], 0, 7) | 0, num(s.c[5], -1, 999, -1) | 0, num(s.c[6], -20, 70), s.c[7] ? 1 : 0, s.c[8] ? 1 : 0] : null;
  return {
    p: [num(s.p[0], -400, 400), num(s.p[1], -5, 60), num(s.p[2], -400, 400), num(s.p[3], -1e4, 1e4)], a: num(s.a, 0, 16) | 0, v: num(s.v, 0, 70),
    n: txt(s.n, 24) || 'Sem nome', k: limparAparencia(s.k), j: Object.hasOwn(EMPREGOS, s.j) ? s.j : 'civil', w: num(s.w, 0, 5) | 0, hp: num(s.hp, 0, 100, 100), rg: num(s.rg, 0, 99999) | 0,
    i: s.i ? 1 : 0, pas: typeof s.pas === 'string' ? s.pas.slice(0, 40) : 0, ar: s.ar ? 1 : 0, ds: s.ds ? 1 : 0, c,
  };
}

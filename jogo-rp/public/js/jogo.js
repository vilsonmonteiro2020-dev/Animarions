// Lógica do jogo: jogador, veículos, NPCs, polícia, empregos, RP e laço principal.
{
const CHAVE = 'costaneon.v1', toque = matchMedia('(pointer:coarse)').matches;
const padrao = () => ({ nome: '', sobre: '', look: aparenciaAleatoria(), rg: rnd(10000, 99999) | 0, job: 'civil', servico: false, din: 500, banco: 1500, fome: 100, sede: 100, hp: 100, inv: { agua: 1, lanche: 1, kit: 0, pistola: 0, municao: 0 }, garagem: [], cidade: 'principal', qual: null, mudo: false, feitos: 0 });
let S = padrao();
try { const g = JSON.parse(localStorage.getItem(CHAVE)); if (g) S = { ...S, ...g, inv: { ...S.inv, ...g.inv } }; } catch {}
S.look = limparAparencia(S.look); if (!EMPREGOS[S.job]) S.job = 'civil';
const salvar = () => { try { localStorage.setItem(CHAVE, JSON.stringify(S)); } catch {} };
const nomeEu = () => `${S.nome} ${S.sobre}`.trim();

// ---------- cena ----------
const alta = (S.qual || (toque ? 'media' : 'alta')) === 'alta', leve = S.qual === 'leve';
const fx = S.fx = { bloom: 1, reflexo: 1, volume: 1, nevoa: 1, chuva: 1, part: 1, blur: matchMedia('(prefers-reduced-motion:reduce)').matches ? 0 : 1, filtro: 'praia', shade: 'realista', ao: 1, suave: 1, foco: 0, luzes: 0, ...S.fx }; let corte = 0; // corte: efeitos desligados sozinhos quando o aparelho engasga
GFX.pbr = GFX.pos = !leve; GFX.refl = leve ? 0 : alta ? 2 : 1;
const ren = new THREE.WebGLRenderer({ canvas: $('tela'), antialias: false, powerPreference: 'high-performance' });
let pr = Math.min(devicePixelRatio, leve ? 1.25 : alta ? 2 : 1.5); ren.setPixelRatio(pr); ren.shadowMap.enabled = alta; ren.shadowMap.type = THREE.PCFSoftShadowMap;
const cena = new THREE.Scene(), cam = new THREE.PerspectiveCamera(62, 1, .25, 1300);
ren.info.autoReset = false; Mundo.volume = 1; Mundo.criar(cena, alta); Part.criar(cena, leve ? 120 : alta ? 420 : 260); Chuva.criar(cena, leve ? 600 : alta ? 4500 : 2400); if (GFX.pos) { Pos.criar(ren, alta); Reflexo.criar(alta); }
let jogando = false;
function medir() {
  const w = innerWidth, h = innerHeight, ret = h > w; ren.setSize(w, h, false); { const b = ren.getDrawingBufferSize(new THREE.Vector2()); Pos.tam(b.x, b.y); Reflexo.tam(b.x, b.y); Part.u.esc.value = b.y * .75; } cam.aspect = w / h; cam.fov = ret ? 72 : 60;
  if (jogando) cam.clearViewOffset(); else ret ? cam.setViewOffset(w, h, 0, h * .3, w, h) : cam.setViewOffset(w, h, -w * .24, 0, w, h);
  cam.updateProjectionMatrix();
}
addEventListener('resize', medir);

// ---------- jogador ----------
const eu = { x: PRAIA + 2.5, y: .2, z: 22, h: .5, vy: 0, v: 0, anim: 0, emote: 0, dentro: false, carona: null, caido: 0, algemado: 0, preso: 0, w: 0, armado: false, socoAte: 0, tiroEm: 0, ds: 0 };
const boneco = new Pessoa(cena, S.look, '');
let meu = null;                                  // meu veículo atual
const estac = Mundo.vagas.map((v, k) => new Carro(cena, { ...v, src: k }));
const trafego = [], peds = [], cops = [], vistas = new Map();
const uniforme = (j, s) => s && (j === 'policia' || j === 'medico') ? j : '';
let yaw = 3.6, pitch = .22, camD = 5, arrasto = 0, bolhaMinha = null, tela = 0;
const I = { x: 0, y: 0, gas: 0, re: 0, freio: 0, correr: 0, atacar: 0, k: {} };

const ganha = (v, por) => { S.din += v; Som.dinheiro(); if (por) UI.aviso(`+${reais(v)} ${por}`, 'bom'); salvar(); };
const paga = v => { if (S.din >= v) S.din -= v; else if (S.din + S.banco >= v) { S.banco -= v - S.din; S.din = 0; } else { UI.aviso('Dinheiro insuficiente', 'ruim'); return false; } Som.dinheiro(); salvar(); return true; };
const crime = n => { if (eu.preso || (S.job === 'policia' && S.servico)) return; const a = eu.w; eu.w = Math.min(5, eu.w + n); eu.vistoEm = tela; if (eu.w > a) UI.aviso('A polícia está atrás de você', 'ruim'); };
const dano = (d, motivo) => { if (eu.caido || eu.preso) return; S.hp -= d; eu.dorEm = tela; if (S.hp <= 0) cair(motivo); };
function cair(motivo) { S.hp = 0; if (eu.dentro || eu.carona) sair(true); eu.caido = tela + 60; eu.emote = 0; largaTarefa(); $('ap-txt').textContent = `${motivo || 'Você se machucou'}. Chame um paramédico no chat e espere, ou acorde no hospital por R$ 200.`; $('apagado').hidden = false; Rede.evento('caiu'); }
function levantar(hp) { eu.caido = 0; S.hp = hp; $('apagado').hidden = true; salvar(); }
function irHospital() { const h = local('hospital'); S.din = Math.max(0, S.din - 200); limparPolicia(); levantar(100); ir(h.x + 3, h.z + 3); S.fome = Math.max(S.fome, 40); S.sede = Math.max(S.sede, 40); }
const ir = (x, z) => { eu.x = x; eu.z = z; eu.y = Mundo.chao(x, z); eu.vy = 0; };
$('ap-ir').onclick = irHospital;
function prender(s, quem) { if (eu.dentro || eu.carona) sair(true); limparPolicia(); eu.algemado = 0; eu.preso = tela + s; eu.armado = false; mis = null; const m = Math.min(S.din, 150 + s * 5); S.din -= m; UI.aviso(`Você foi preso${quem ? ' por ' + quem : ''}. Multa de ${reais(m)}`, 'ruim'); const c = Mundo.cela; ir(c.x, c.z); salvar(); }
function limparPolicia() { eu.w = 0; eu.rend = 0; for (const c of cops) tirarCop(c); cops.length = 0; }

// ---------- veículos ----------
const livre = (x, z, exceto) => [...estac, ...trafego, ...cops.map(c => c.c), meu].every(c => !c || c === exceto || c.fora || dist(c, { x, z }) > 5);
function novoMeu(o) { if (meu) meu.remover(); meu = new Carro(cena, o); return meu; }
function entrar(c) {
  if (c.tipo === 'par') { if (c.par.st.c?.[7]) return UI.aviso('Trancado', 'ruim'); Rede.evento('levou', {}, c.par.id); novoMeu({ x: c.x, z: c.z, h: c.h, m: c.m, c: c.c, src: c.src ?? -1 }); crime(1); }
  else if (c !== meu) {
    const i = estac.indexOf(c), t = trafego.indexOf(c), o = { x: c.x, z: c.z, h: c.h, m: c.m, c: c.c, hp: c.hp, src: i >= 0 ? c.src : -1 };
    if (i >= 0) { estac.splice(i, 1); setTimeout(() => estac.push(new Carro(cena, { ...Mundo.vagas[c.src], src: c.src })), 240000); const pol = c.m === 'viatura' || c.m === 'ambulancia'; if (pol && EMPREGOS[S.job].carro !== c.m) crime(2); else if (EMPREGOS[S.job].carro !== c.m && Math.random() < .3) crime(1); }
    if (t >= 0) { trafego.splice(t, 1); const d = lado(c, 2.2); assustar(novoPed(d.x, d.z)); crime(1); }
    c.remover(); novoMeu(o);
  }
  eu.dentro = true; eu.emote = 0; eu.armado = false; meu.tranca = 0; yaw = meu.h; modoHud(); Som.aviso();
}
const lado = (c, d) => ({ x: c.x + Math.cos(c.h) * d, z: c.z - Math.sin(c.h) * d });
function sair(forca) {
  const c = eu.carona ? carroDe(eu.carona) : meu; if (!forca && c && Math.abs(c.v) > 9) return UI.aviso('Diminua a velocidade pra descer', 'ruim');
  if (c) { const p = lado(c, eu.carona ? -1.9 : 1.9); Mundo.colide(p, .4); ir(p.x, p.z); eu.h = c.h; }
  if (eu.dentro && meu) { meu.tranca = meu.pessoal ? 1 : 0; meu.sirene = 0; if (forca) meu.vx = meu.vz = 0; }
  eu.dentro = false; eu.carona = null; modoHud();
}
const carroDe = id => vistas.get(id)?.carro;
const eixos = c => [Math.sin(c.h), Math.cos(c.h)];
function dirigir(c, gas, giro, freio, dt) {
  const d = c.d, [fx, fz] = eixos(c); let f = c.vx * fx + c.vz * fz, l = c.vx * fz - c.vz * fx; const areia = c.x > PRAIA + 5 ? .6 : 1, vm = d.vel * areia * (c.hp < 25 ? .5 : 1);
  if (c.hp <= 0) gas = 0;
  if (gas > 0) f += d.ac * (f < 0 ? 2.4 : 1 - Math.max(0, f / vm) ** 2) * gas * dt; else if (gas < 0) f += (f > .5 ? -26 : f > -9 ? -d.ac * .7 : 0) * -gas * dt; else f -= Math.sign(f) * Math.min(Math.abs(f), 3.2 * dt);
  if (f > vm) f -= (f - vm) * dt * 2; if (freio) f -= Math.sign(f) * Math.min(Math.abs(f), 11 * dt);
  c.giro += (giro - c.giro) * Math.min(1, dt * 9); const ag = clamp(Math.abs(f) / 7, 0, 1) * (1 / (1 + Math.abs(f) * .016)) * (freio ? 1.45 : 1);
  c.h += c.giro * d.dir * ag * Math.sign(f || 1) * dt; l *= Math.exp(-dt * (freio ? 1.1 : 7.5 * areia)); c.derr = Math.abs(l);
  const [gx, gz] = [fx, fz]; c.vx = gx * f + gz * l; c.vz = gz * f - gx * l; c.x += c.vx * dt; c.z += c.vz * dt; c.v = f;
  const r = d.W * .52, k = Math.max(0, d.L / 2 - r); const [nx, nz] = eixos(c);
  for (const s of [1, -1]) { const p = { x: c.x + nx * k * s, z: c.z + nz * k * s }, ox = p.x, oz = p.z, n = Mundo.colide(p, r); if (n) { c.x += p.x - ox; c.z += p.z - oz; const vn = c.vx * n.x + c.vz * n.z; if (vn < 0) { c.vx -= n.x * vn * 1.3; c.vz -= n.z * vn * 1.3; baque(c, -vn); } } }
  c.y += (Mundo.chao(c.x, c.z) - c.y) * Math.min(1, dt * 14);
}
function baque(c, v) { if (v < 4) return; Part.faiscas(c.x + Math.sign(c.vx) * .5, .8, c.z + Math.sign(c.vz) * .5, clamp(v, 4, 22) | 0); c.hp = Math.max(0, c.hp - (v - 3) * 1.3); if (c === meu) { Som.batida(v); tremor = Math.min(.5, v / 45); if (v > 17) dano((v - 15) * 1.4, 'Bateu o carro'); if (c.hp <= 0 && !c.morto) { c.morto = 1; UI.aviso('O motor morreu. Chame um mecânico', 'ruim'); } } }
function chocar(a, b, movel) { // choque entre dois carros
  const r = (a.d.L + b.d.L) * .23 + .5, dx = a.x - b.x, dz = a.z - b.z, q = Math.hypot(dx, dz); if (q >= r || q < .01) return; const nx = dx / q, nz = dz / q, p = r - q, vr = (a.vx - (b.vx || 0)) * nx + (a.vz - (b.vz || 0)) * nz;
  a.x += nx * p * (movel ? .5 : 1); a.z += nz * p * (movel ? .5 : 1); if (movel) { b.x -= nx * p * .5; b.z -= nz * p * .5; Mundo.colide(b, 1); }
  if (vr < 0) { a.vx -= nx * vr * .8; a.vz -= nz * vr * .8; if (movel) b.bat = 1.5; baque(a, -vr); }
}
function foraDoCarro(p, c, r = .35) { const s = Math.sin(c.h), k = Math.cos(c.h), dx = p.x - c.x, dz = p.z - c.z, f = dx * s + dz * k, l = dx * k - dz * s, a = c.d.L / 2 + r, b = c.d.W / 2 + r; if (Math.abs(f) >= a || Math.abs(l) >= b) return; const q = b - Math.abs(l) < a - Math.abs(f) ? [f, Math.sign(l || 1) * b] : [Math.sign(f) * a, l]; p.x = c.x + q[0] * s + q[1] * k; p.z = c.z + q[0] * k - q[1] * s; }

// ---------- trânsito: segue a malha de ruas pela mão direita ----------
const no = k => k * CELL - H, DIR = [[1, 0], [-1, 0], [0, 1], [0, -1]];
const cabe = (a, b) => a >= 0 && b >= 0 && a <= N && b <= N;
function ponto(r, fim) { const h = Math.atan2(r.di, r.dj), q = fim ? CELL - 11 : 11; return { x: no(r.a) + r.di * q - Math.cos(h) * 4.3, z: no(r.b) + r.dj * q + Math.sin(h) * 4.3 }; }
function novaRota(c, alvo) { const r = c.rota; r.a += r.di; r.b += r.dj; let op = DIR.filter(([i, j]) => cabe(r.a + i, r.b + j) && !(i === -r.di && j === -r.dj)); let e = pick(op); if (alvo) { op = DIR.filter(([i, j]) => cabe(r.a + i, r.b + j)); e = op.sort((p, q) => Math.hypot(no(r.a + p[0]) - alvo.x, no(r.b + p[1]) - alvo.z) - Math.hypot(no(r.a + q[0]) - alvo.x, no(r.b + q[1]) - alvo.z))[0]; } r.di = e[0]; r.dj = e[1]; r.fim = false; }
function rodar(c, vmax, dt, alvo) {
  const p = ponto(c.rota, c.rota.fim), d = dist(c, p); if (d < 3) { if (c.rota.fim) novaRota(c, alvo); else c.rota.fim = true; }
  const ad = angDif(c.h, Math.atan2(p.x - c.x, p.z - c.z)); c.h += clamp(ad, -2.8 * dt, 2.8 * dt); c.giro = clamp(ad, -.6, .6); let v = !c.rota.fim || d < 9 ? Math.min(vmax, 7) : vmax; if (c.bat > 0) { c.bat -= dt; v = 0; } if (c.pare) v = 0;
  c.v += clamp(v - c.v, -16 * dt, 7 * dt); c.vx = Math.sin(c.h) * c.v; c.vz = Math.cos(c.h) * c.v; c.x += c.vx * dt; c.z += c.vz * dt;
}
function naRua(dmin, dmax) { for (let t = 0; t < 30; t++) { const [di, dj] = pick(DIR), a = rnd(0, N + 1) | 0, b = rnd(0, N + 1) | 0; if (!cabe(a + di, b + dj)) continue; const r = { a, b, di, dj, fim: true }, q = rnd(12, CELL - 14), p = ponto(r); p.x += di * (q - 11); p.z += dj * (q - 11); const d = dist(eu, p); if (d > dmin && d < dmax && livre(p.x, p.z)) return { ...p, h: Math.atan2(di, dj), rota: r }; } return null; }
function transito(dt) {
  const qtd = leve ? 7 : 14; if (trafego.length < qtd) { const p = naRua(tela < 4 ? 25 : 80, 170); if (p) trafego.push(new Carro(cena, { ...p, npc: 1, m: pick(['brisa', 'brisa', 'sertao', 'taxi', 'van', 'furia', 'brisa']), c: rnd(0, 8) | 0 })); }
  for (let k = trafego.length; k--;) { const c = trafego[k]; if (dist(c, eu) > 195) { c.remover(); trafego.splice(k, 1); continue; }
    const [fx, fz] = eixos(c), frente = (o, w) => { const dx = o.x - c.x, dz = o.z - c.z, f = dx * fx + dz * fz; return f > 0 && f < 6 + c.v * .7 && Math.abs(dx * fz - dz * fx) < w; };
    c.pare = (!eu.dentro && !eu.carona && frente(eu, 1.6)) || (meu && frente(meu, 2.1)) || trafego.some(o => o !== c && Math.abs(angDif(o.h, c.h)) < .9 && frente(o, 1.9)) || peds.some(p => frente(p, 1.2)) || [...vistas.values()].some(v => frente(v.alvo, 1.8));
    if (c.pare && (c.esp = (c.esp || 0) + dt) > 4 && !c.bz) { c.bz = 1; if (dist(c, eu) < 25) Som.buzina(); } if (!c.pare) c.esp = c.bz = 0;
    rodar(c, 11, dt); c.y = 0; c.pos(dt); }
}

// ---------- pedestres ----------
function novoPed(x, z, extra) { const p = { x, z, h: rnd(0, 6), hp: 40, vel: rnd(1.1, 1.7), corpo: new Pessoa(cena, aparenciaAleatoria(), ''), ...extra }; peds.push(p); return p; }
const quina = (p, k) => { const s = [[1, 1], [1, -1], [-1, -1], [-1, 1]][(k % 4 + 4) % 4]; return { x: p.bx + s[0] * 28.7, z: p.bz + s[1] * 28.7 }; };
function assustar(p, de = eu) { p.foge = tela + rnd(6, 11); p.de = de; }
function ferirPed(p, d, porMim = true) { if (p.cop) { p.hp -= d; if (porMim) crime(2); if (p.hp <= 0 && !p.caiu) p.caiu = tela + 12; return; } if (p.caiu) return; p.hp -= d; assustar(p); for (const o of peds) if (dist(o, p) < 22 && !o.fixo) assustar(o); if (p.hp <= 0) { p.caiu = tela + 18; if (porMim && !p.suspeito) crime(1); if (p.suspeito) p.rendido = 1; } }
function pedestres(dt) {
  const livres = peds.filter(p => !p.fixo && !p.suspeito).length; if (livres < (leve ? 6 : 13)) { const c = Mundo.calcada(), d = dist(c, eu); if (d < 85 && d > (tela < 4 ? 9 : 38)) { const bx = (Math.floor((c.x + H) / CELL) + .5) * CELL - H, bz = (Math.floor((c.z + H) / CELL) + .5) * CELL - H; novoPed(c.x, c.z, { bx, bz, q: rnd(0, 4) | 0, s: pick([1, -1]) }); } }
  for (let k = peds.length; k--;) { const p = peds[k]; if (p.sumir || (p.caiu && tela > p.caiu && !p.fixo) || (!p.fixo && !p.suspeito && dist(p, eu) > 100)) { p.corpo.remover(); peds.splice(k, 1); continue; }
    let v = 0, an = p.anim || 0; if (p.caiu || p.deitado) an = 4; else if (p.rendido) an = 5; else if (p.fixo) p.h += angDif(p.h, Math.atan2(eu.x - p.x, eu.z - p.z)) * dt * 3;
    else { let q; if (p.suspeito) { const d = dist(p, eu); if (d < 30) p.foge = tela + 1; if (p.foge > tela) { p.rumo ??= p.h; if (!(p.mud > tela)) { p.mud = tela + rnd(.8, 1.8); p.rumo = Math.atan2(p.x - eu.x, p.z - eu.z) + rnd(-.9, .9); } q = { x: p.x + Math.sin(p.rumo) * 9, z: p.z + Math.cos(p.rumo) * 9 }; v = 5.1; } }
      else if (p.foge > tela) { const a = Math.atan2(p.x - p.de.x, p.z - p.de.z); q = { x: p.x + Math.sin(a) * 9, z: p.z + Math.cos(a) * 9 }; v = 5.4; } else if (p.bx != null) { q = quina(p, p.q); v = p.vel; if (dist(p, q) < 1.2) p.q += p.s; }
      if (q) { p.h += clamp(angDif(p.h, Math.atan2(q.x - p.x, q.z - p.z)), -5 * dt, 5 * dt); p.x += Math.sin(p.h) * v * dt; p.z += Math.cos(p.h) * v * dt; if (Mundo.colide(p, .35) && p.suspeito) p.mud = 0; } }
    if (!p.caiu && !p.deitado && eu.dentro && Math.abs(meu.v) > 5) { const a = { x: p.x, z: p.z }; foraDoCarro(a, meu, .2); if (a.x !== p.x || a.z !== p.z) { Som.soco(); ferirPed(p, 99); p.x = a.x; p.z = a.z; } }
    p.corpo.g.visible = dist(p, eu) < 110; if (p.corpo.g.visible) p.corpo.posar(p.x, Mundo.chao(p.x, p.z), p.z, p.h, an, v, dt); }
}

// ---------- polícia (NPC) ----------
let proxCop = 0;
function tirarCop(c) { c.c.remover(); if (c.ped) c.ped.corpo.remover(); }
function policia(dt) {
  let vendo = false; const alvoP = eu.dentro ? meu : eu, vj = eu.dentro ? Math.abs(meu.v) : eu.v;
  if (eu.w && !eu.caido && !eu.preso && cops.length < Math.min(eu.w, leve ? 2 : 4) && tela > proxCop) { const p = naRua(70, 140); if (p) { const c = new Carro(cena, { ...p, m: 'viatura', sirene: 1, npc: 1 }); cops.push({ c }); proxCop = tela + 5; } }
  for (let k = cops.length; k--;) { const o = cops[k], c = o.c, pos = o.ped || c, d = dist(pos, alvoP);
    if (d < 55) vendo = true; if (d > 210 || o.ped?.caiu < tela || (!eu.w && !eu.caido)) { tirarCop(o); cops.splice(k, 1); continue; }
    if (o.ped) { const p = o.ped; let v = 0, an = 0;
      if (p.caiu) an = 4; else { p.h += angDif(p.h, Math.atan2(alvoP.x - p.x, alvoP.z - p.z)) * dt * 8; const atira = eu.w >= 3 && d < 24 && d > 2.2 && Mundo.visivel(p, alvoP);
        if (atira && d < 15) { an = 3; if (tela > (p.tiro || 0)) { p.tiro = tela + rnd(.9, 1.6); tracer(p, alvoP); Som.tiro(.6); if (Math.random() < .5) eu.dentro ? meu.hp = Math.max(1, meu.hp - 5) : dano(8, 'Baleado pela polícia'); } } else if (d > 1.3) { v = 5.7; p.x += Math.sin(p.h) * v * dt; p.z += Math.cos(p.h) * v * dt; Mundo.colide(p, .35); }
        if (d < (eu.dentro ? 3 : 1.9) && vj < 2.5 && !eu.caido) { eu.rend = (eu.rend || 0) + dt; if (eu.rend > 1.6) { prender(20 * eu.w); return; } } if (d > 32) { p.corpo.remover(); o.ped = null; } }
      if (o.ped) p.corpo.posar(p.x, Mundo.chao(p.x, p.z), p.z, p.h, an, v, dt); c.v *= .9; }
    else { if (d < 34 && Mundo.visivel(c, alvoP)) { const a = Math.atan2(alvoP.x - c.x, alvoP.z - c.z), ad = angDif(c.h, a); dirigir(c, d < 9 && !eu.dentro ? -1 : 1 * (Math.abs(ad) > 1.2 ? .4 : 1), clamp(ad * 2, -1, 1), 0, dt); c.solta = 1; if (d < 15 && vj < 7 && Math.abs(c.v) < 9) { const l = lado(c, 1.8); o.ped = { ...l, h: c.h, hp: 60, cop: 1, corpo: new Pessoa(cena, aparenciaAleatoria(), 'policia') }; o.ped.corpo.arma.visible = true; c.vx = c.vz = 0; } }
      else { if (c.solta) { c.solta = 0; let m = 1e9; for (let a = 0; a <= N; a++) for (let b = 0; b <= N; b++) for (const [i, j] of DIR) if (cabe(a + i, b + j)) { const r = { a, b, di: i, dj: j, fim: false }, q = dist(ponto(r), c); if (q < m) { m = q; c.rota = r; } } } rodar(c, 19 + eu.w * 2.5, dt, alvoP); Mundo.colide(c, 1); } }
    c.npc = !o.ped; c.pos(dt); }
  if (vendo) eu.vistoEm = tela; if (vj >= 2.5) eu.rend = 0;
  if (eu.w && tela - eu.vistoEm > 14) { eu.w--; eu.vistoEm = tela; if (!eu.w) UI.aviso('Você despistou a polícia', 'bom'); }
}

// ---------- combate ----------
const riscos = []; let tremor = 0;
function tracer(a, b) { const g = new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(a.x, Mundo.chao(a.x, a.z) + 1.4, a.z), new THREE.Vector3(b.x, (b.y || 0) + 1.2, b.z)]), l = new THREE.Line(g, cacheMat.tr ||= new THREE.LineBasicMaterial({ color: '#ffe9a8' })); cena.add(l); riscos.push([l, tela + .07]); const r = Math.atan2(b.x - a.x, b.z - a.z), y = Mundo.chao(a.x, a.z) + 1.4; Part.solta(a.x + Math.sin(r) * .75, y, a.z + Math.cos(r) * .75, { vida: .09, tam: .7, cor: '#ffc46b', alfa: 1, luz: 4 }); Part.fumaca(a.x + Math.sin(r) * .8, y, a.z + Math.cos(r) * .8, '#d9d9d6', { tam: .15, vida: .5 }); }
function alvos() { const l = peds.filter(p => !p.caiu && !p.deitado && !(p.fixo)).map(p => ({ p, x: p.x, z: p.z, fere: d => ferirPed(p, d) })); for (const o of cops) if (o.ped && !o.ped.caiu) l.push({ x: o.ped.x, z: o.ped.z, fere: d => ferirPed(o.ped, d) }); for (const v of vistas.values()) if (v.st.a !== 4) l.push({ x: v.alvo.x, z: v.alvo.z, fere: d => { Rede.evento('dano', { d }, v.id); if (!(S.job === 'policia' && S.servico && v.st.w)) crime(1); } }); return l; }
function mirar(alc, cone, rumo) { let m = null, mv = 1e9; for (const a of alvos()) { const d = dist(a, eu); if (d > alc) continue; const q = Math.abs(angDif(rumo, Math.atan2(a.x - eu.x, a.z - eu.z))); if (q > cone + .6 / Math.max(d, .5)) continue; const s = q * 20 + d * .3; if (s < mv && Mundo.visivel(eu, a)) { mv = s; m = a; } } return m; }
const paz = p => dist(p, local('prefeitura')) < 24 || dist(p, local('hospital')) < 16;
function atacar() {
  if (eu.caido || eu.preso || eu.algemado || eu.dentro || eu.carona || tela < eu.tiroEm) return; eu.emote = 0; if (paz(eu)) { eu.tiroEm = tela + 1; return UI.aviso('Área segura: sem violência aqui', 'ruim'); }
  if (eu.armado) { eu.tiroEm = tela + .28; if (S.inv.municao <= 0) return UI.aviso('Sem munição', 'ruim'); S.inv.municao--; eu.h = yaw; const a = mirar(45, .12, yaw), f = a || { x: eu.x + Math.sin(yaw) * 45, z: eu.z + Math.cos(yaw) * 45 }; tracer(eu, f); Som.tiro(); tremor = .06; Rede.evento('tiro', { x: +f.x.toFixed(1), z: +f.z.toFixed(1) }); a?.fere(24); for (const p of peds) if (dist(p, eu) < 32 && !p.fixo) assustar(p); if (Math.random() < .35) crime(1); }
  else { eu.tiroEm = tela + .42; eu.socoAte = tela + .5; const a = mirar(2.1, 1, eu.h); if (a) { eu.h = Math.atan2(a.x - eu.x, a.z - eu.z); Som.soco(); a.fere(14); } }
}

// ---------- empregos ----------
let mis = null, proxMis = 0; const seta = new THREE.Mesh(new Malha().add(new THREE.CylinderGeometry(2, 2, 3.2, 24, 1, true), '#ffd166', 0, 1.6, 0).geo(), new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, opacity: .35, side: THREE.DoubleSide, depthWrite: false })); seta.visible = false; cena.add(seta);
let gps = null;
const fimMis = () => { if (!mis) return; const v = Math.round(mis.paga); mis = null; proxMis = tela + 4; S.feitos++; ganha(v, 'serviço feito'); };
function novaMissao() {
  const longe = (min, max) => { let p; for (let k = 0; k < 60; k++) { p = Mundo.calcada(); const d = dist(p, eu); if (d > min && d < max) break; } return p; };
  const j = S.job; if (j === 'entregador') { const l = local('lanchonete'), c = longe(120, 420), paga = 90 + dist(l, c) * .7; mis = { paga, passos: [{ x: l.x, z: l.z, t: 'Busque o pedido em Lanches da Orla', b: 'Pegar pedido', s: 1 }, { ...c, t: 'Entregue o pedido', b: 'Entregar', s: 1 }] }; }
  if (j === 'taxista') { const a = longe(50, 200), b = longe(160, 480), ped = novoPed(a.x, a.z, { fixo: 1, anim: 7 }); mis = { paga: 80 + dist(a, b) * .85, ped, passos: [{ ...a, t: 'Pegue o passageiro', b: 'Embarcar', carro: 1, ok: () => ped.sumir = 1 }, { ...b, t: 'Leve o passageiro ao destino', b: 'Finalizar corrida', carro: 1, ok: () => novoPed(b.x, b.z, { bx: (Math.floor((b.x + H) / CELL) + .5) * CELL - H, bz: (Math.floor((b.z + H) / CELL) + .5) * CELL - H, q: 0, s: 1 }) }] }; }
  if (j === 'policia') { const a = longe(90, 260), ped = novoPed(a.x, a.z, { suspeito: 1, hp: 70 }); mis = { paga: 260, ped, passos: [{ alvo: ped, t: 'Suspeito visto: alcance e algeme', b: 'Algemar', s: 1.2, r: 2.6, ok: () => { ped.rendido = 1; setTimeout(() => ped.sumir = 1, 4000); } }] }; }
  if (j === 'medico') { const a = longe(90, 320), ped = novoPed(a.x, a.z, { fixo: 1, deitado: 1 }); mis = { paga: 150 + dist(a, eu) * .4, ped, passos: [{ ...a, t: 'Pessoa desmaiada: vá socorrer', b: 'Reanimar', s: 3, r: 3, ok: () => { ped.deitado = 0; ped.anim = 7; setTimeout(() => ped.sumir = 1, 5000); } }] }; }
  if (j === 'mecanico') { const p = naRua(80, 320); if (!p) return; const c = new Carro(cena, { ...p, m: pick(['brisa', 'sertao', 'van']), c: rnd(0, 8) | 0 }); c.x -= Math.cos(c.h) * 3; c.z += Math.sin(c.h) * 3; c.pos(); mis = { paga: 150 + dist(p, eu) * .4, carro: c, passos: [{ x: c.x, z: c.z, t: 'Carro quebrado: vá consertar', b: 'Consertar', s: 4, r: 4, ok: () => setTimeout(() => c.remover(), 5000) }] }; }
  if (mis) { mis.i = 0; UI.aviso('Novo chamado de serviço'); }
}
function largaMis() { if (!mis) return; if (mis.ped) mis.ped.sumir = 1; mis.carro?.remover(); mis = null; }
function empregar(j) { largaMis(); S.job = j; S.servico = j !== 'civil'; proxMis = tela + 2; if (j === 'policia') limparPolicia(); salvar(); UI.aviso(j === 'civil' ? 'Você está sem emprego' : `Agora você é ${EMPREGOS[j].nome}. Em serviço!`, 'bom'); }
let tarefa = null; const largaTarefa = () => { tarefa = null; $('tarefa').hidden = true; };
function fazer(t, s, fn) { if (!s) return fn(); tarefa = { t: 0, s, fn, x: eu.x, z: eu.z }; $('tarefa').firstChild.textContent = t; $('tarefa').hidden = false; }

// ---------- lojas ----------
const guarda = (k, n, preco, nome) => { if (paga(preco)) { S.inv[k] += n; salvar(); UI.aviso(`${nome} na mochila`, 'bom'); UI.render(); } };
const banco = c => { c.append(el('p', { textContent: 'Saldo no banco' }), el('div', { className: 'saldo', textContent: reais(S.banco) }), el('p', { textContent: `Na carteira: ${reais(S.din)}` }), UI.item('Depositar', 'Dinheiro no banco não se perde na multa', null, () => UI.valor('Depositar', S.din, v => { S.din -= v; S.banco += v; salvar(); UI.render(); })), UI.item('Sacar', '', null, () => UI.valor('Sacar', S.banco, v => { S.banco -= v; S.din += v; salvar(); UI.render(); }))); };
const empregos = c => { for (const [k, e] of Object.entries(EMPREGOS)) c.append(UI.item(e.nome, e.desc, null, () => { empregar(k); UI.render(); }, S.job === k)); };
const LOJA = {
  prefeitura: c => { c.append(el('p', { textContent: 'Escolha sua profissão. O chamado aparece no mapa logo em seguida.' })); empregos(c); }, banco,
  loja: c => { c.append(UI.item('Água', 'Mata a sede', 8, () => guarda('agua', 1, 8, 'Água')), UI.item('Salgado', 'Mata a fome', 12, () => guarda('lanche', 1, 12, 'Salgado')), UI.item('Kit médico', 'Recupera 60 de vida', 120, () => guarda('kit', 1, 120, 'Kit médico'))); if (S.job !== 'policia') c.append(UI.item('Assaltar o caixa', 'Leva 8 segundos e chama a polícia', null, () => { UI.fechar(); if (tela < (eu.roubo || 0)) return UI.aviso('O caixa está vazio. Volte mais tarde', 'ruim'); fazer('Esvaziando o caixa…', 8, () => { eu.roubo = tela + 240; ganha(rnd(350, 800) | 0, 'do caixa'); }); crime(2); Rede.evento('chat', { c: 'cham', t: 'Alarme disparado no Mercado 24h!' }); })); },
  lanchonete: c => c.append(UI.item('Combo da Orla', 'Come e bebe agora: fome e sede cheias', 30, () => { if (paga(30)) { S.fome = S.sede = 100; UI.aviso('Que delícia', 'bom'); } }), UI.item('Salgado pra viagem', '', 12, () => guarda('lanche', 1, 12, 'Salgado')), UI.item('Água', '', 8, () => guarda('agua', 1, 8, 'Água'))),
  hospital: c => c.append(UI.item('Atendimento', 'Recupera toda a vida', 150, () => { if (paga(150)) { S.hp = 100; UI.aviso('Tratamento concluído', 'bom'); } }), UI.item('Kit médico', '', 120, () => guarda('kit', 1, 120, 'Kit médico'))),
  delegacia: c => c.append(UI.item('Pagar fiança', eu.w ? `Você tem ${eu.w} estrela(s) de procurado` : 'Ficha limpa', eu.w * 250, () => { if (!eu.w) return UI.aviso('Sua ficha está limpa'); if (paga(eu.w * 250)) { limparPolicia(); UI.render(); } }), UI.item('Entrar para a polícia', EMPREGOS.policia.desc, null, () => { if (eu.w) return UI.aviso('Procurado não entra pra polícia', 'ruim'); empregar('policia'); UI.fechar(); })),
  concessionaria: c => { for (const [k, d] of Object.entries(CARROS)) if (d.preco) c.append(UI.item(d.nome, `Máx. ${Math.round(d.vel * 3.6)} km/h`, S.garagem.some(g => g.m === k) ? 'Seu' : d.preco, () => { if (S.garagem.some(g => g.m === k)) return UI.aviso('Você já tem esse. Chame pela Garagem no celular'); if (paga(d.preco)) { S.garagem.push({ m: k, c: rnd(0, 8) | 0 }); salvar(); UI.fechar(); chamar(S.garagem.at(-1)); UI.aviso(`${d.nome} é seu!`, 'bom'); } })); },
  oficina: c => { const p = meu && dist(meu, eu) < 26; c.append(el('p', { textContent: p ? `${meu.d.nome}: ${Math.round(meu.hp)}% de lataria` : 'Traga um veículo pra perto da oficina.' })); if (p) { c.append(UI.item('Consertar tudo', '', 180, () => { if (paga(180)) { meu.hp = 100; meu.morto = 0; UI.render(); } })); if (!meu.d.cor) { const r = el('div', { style: 'display:flex' }); CORES_CARRO.forEach((k, i) => { const b = el('button', { className: 'cor', ariaLabel: 'Cor ' + (i + 1), onclick: () => { if (paga(90)) { meu.pintar(i); if (meu.pessoal) meu.pessoal.c = i; salvar(); } } }, el('i')); b.firstChild.style.background = k; r.append(b); }); c.append(el('p', { textContent: 'Pintura nova por R$ 90' }), r); } } },
  arsenal: c => c.append(UI.item('Pistola', S.inv.pistola ? 'Você já tem' : 'Com porte registrado', 1200, () => S.inv.pistola ? UI.aviso('Você já tem uma pistola') : guarda('pistola', 1, 1200, 'Pistola')), UI.item('24 munições', `Você tem ${S.inv.municao}`, 80, () => guarda('municao', 24, 80, 'Munição'))),
};
function chamar(g) { let m = null, d = 1e9; for (let k = 0; k < 80; k++) { const p = naRua(5, 60); if (p && dist(p, eu) < d) { m = p; d = dist(p, eu); } } if (!m) return UI.aviso('Nenhuma rua livre por perto', 'ruim'); if (eu.dentro) return UI.aviso('Desça do veículo primeiro', 'ruim'); novoMeu({ x: m.x, z: m.z, h: m.h, m: g.m, c: g.c, src: -1, pessoal: g, tranca: g.m && S.garagem.includes(g) ? 1 : 0 }); gps = { x: m.x, z: m.z, carro: 1 }; UI.aviso('Veículo entregue. Marcado no GPS', 'bom'); }

// ---------- celular ----------
const rgCartao = s => el('div', { className: 'rg' }, el('h3', { textContent: 'Identidade · Costa Neon' }), (() => { const i = el('i'); i.style.background = `radial-gradient(circle at 50% 42%, ${PELES[s.k[0]]} 0 25%, transparent 26%), radial-gradient(circle at 50% 34%, ${CABELOS[s.k[2]]} 0 29%, transparent 30%), radial-gradient(ellipse at 50% 108%, ${CAMISAS[s.k[3]]} 0 46%, transparent 47%), #a9d4bd`; return i; })(), el('div', {}, el('small', { textContent: 'Nome' }), el('b', { textContent: s.n }), el('small', { textContent: 'Registro' }), el('b', { textContent: String(s.rg).padStart(5, '0') }), el('small', { textContent: 'Profissão' }), el('b', { textContent: EMPREGOS[s.j].nome })));
function mapao(c) {
  const m = Mundo.mapa2d(), cv = el('canvas', { id: 'mapao', width: m.width, height: m.height }), g = cv.getContext('2d'), X = v => (v + 340) * m.E; c.append(el('p', { textContent: 'Toque no mapa ou na lista para marcar o GPS.' }), cv);
  const des = () => { g.drawImage(m, 0, 0); g.textAlign = 'center'; g.font = '800 26px "Barlow Semi Condensed",sans-serif'; for (const l of LOCAIS) { g.fillStyle = l.cor; g.beginPath(); g.arc(X(l.x), X(l.z), 10, 0, 7); g.fill(); g.lineWidth = 6; g.strokeStyle = '#062a31'; g.strokeText(l.nome, X(l.x), X(l.z) - 18); g.fillText(l.nome, X(l.x), X(l.z) - 18); } for (const v of vistas.values()) { g.fillStyle = '#fff'; g.beginPath(); g.arc(X(v.alvo.x), X(v.alvo.z), 8, 0, 7); g.fill(); } const d = destino(); if (d) { g.strokeStyle = '#ffd166'; g.lineWidth = 7; g.beginPath(); rotaGps(d).forEach((p, i) => g[i ? 'lineTo' : 'moveTo'](X(p.x), X(p.z))); g.stroke(); } g.fillStyle = '#ff5a4e'; g.beginPath(); g.arc(X(eu.x), X(eu.z), 13, 0, 7); g.fill(); g.lineWidth = 4; g.strokeStyle = '#fff'; g.stroke(); }; des();
  cv.onclick = e => { const r = cv.getBoundingClientRect(), k = cv.width / r.width / m.E; gps = { x: clamp((e.clientX - r.left) * k - 340, -H, PRAIA + 25), z: clamp((e.clientY - r.top) * k - 340, -H, H) }; des(); }; if (gps) c.append(UI.item('Limpar GPS', '', null, () => { gps = null; UI.render(); })); for (const l of LOCAIS) c.append(UI.item(l.nome, bairro(l.x, l.z), Math.round(dist(l, eu)) + ' m', () => { gps = { x: l.x, z: l.z }; UI.fechar(); }));
}
const usar = { agua: () => { S.sede = Math.min(100, S.sede + 50); falar('me', 'bebe uma água'); }, lanche: () => { S.fome = Math.min(100, S.fome + 45); falar('me', 'come um salgado'); }, kit: () => { S.hp = Math.min(100, S.hp + 60); falar('me', 'usa um kit médico'); } };
const APPS = [
  ['Mapa', 'mapa', '#8fe3a0', mapao],
  ['Trabalho', 'trab', '#ffb347', c => { if (S.job !== 'civil') { const e = EMPREGOS[S.job]; c.append(UI.item(S.servico ? 'Sair de serviço' : 'Entrar em serviço', `${e.nome} · ${S.feitos} serviços feitos`, null, () => { S.servico = !S.servico; if (!S.servico) largaMis(); proxMis = tela + 2; salvar(); UI.render(); })); if (S.servico) c.append(UI.item('Pedir veículo de serviço', CARROS[e.carro].nome, null, () => { UI.fechar(); chamar({ m: e.carro, c: 1 }); })); if (mis) c.append(UI.item('Recusar chamado atual', 'Outro aparece em seguida', null, () => { largaMis(); proxMis = tela + 3; UI.fechar(); })); } else c.append(el('p', { textContent: 'Você está sem emprego. Vá até a Prefeitura, no Centro, para escolher uma profissão.' }), UI.item('Marcar Prefeitura no GPS', '', null, () => { gps = { ...local('prefeitura') }; UI.fechar(); })); }],
  ['Banco', 'banco', '#ffd166', c => c.append(el('p', { textContent: 'Saldo no banco' }), el('div', { className: 'saldo', textContent: reais(S.banco) }), el('p', { textContent: `Na carteira: ${reais(S.din)}. Para sacar e depositar, vá ao Banco da Costa.` }))],
  ['Garagem', 'carro', '#f58fb0', c => { if (!S.garagem.length) c.append(el('p', { textContent: 'Você ainda não tem veículo. A Auto Maré vende a partir de R$ 3.800.' })); for (const g of S.garagem) c.append(UI.item(CARROS[g.m].nome, 'Entregar perto de mim', 50, () => { if (paga(50)) { UI.fechar(); chamar(g); } })); if (meu && !eu.dentro) c.append(UI.item(meu.tranca ? 'Destrancar veículo atual' : 'Trancar veículo atual', meu.d.nome, null, () => { meu.tranca = meu.tranca ? 0 : 1; UI.render(); })); }],
  ['Mochila', 'bolsa', '#5ff0d0', c => { const i = S.inv; let n = 0; for (const [k, t, s] of [['agua', 'Água', 'Beber'], ['lanche', 'Salgado', 'Comer'], ['kit', 'Kit médico', 'Usar']]) if (i[k]) { n++; c.append(UI.item(t, s, '×' + i[k], () => { if (eu.caido) return; i[k]--; usar[k](); salvar(); UI.render(); })); } if (i.pistola) c.append(UI.item('Pistola', 'Troque pelo botão de arma', i.municao + ' balas')); if (!n && !i.pistola) c.append(el('p', { textContent: 'Mochila vazia. O Mercado 24h tem comida e água.' })); }],
  ['Identidade', 'id', '#d9efe2', c => { c.append(rgCartao(estado())); const l = perto(8); c.append(UI.item('Mostrar para quem está perto', l.length ? l.map(v => v.st.n).join(', ') : 'Ninguém por perto', null, () => { for (const v of l) Rede.evento('rg', {}, v.id); falar('me', 'mostra a identidade'); })); }],
  ['Gestos', 'emo', '#e7b8ff', c => { for (const [k, t] of [['acenar', 'Acenar'], ['dancar', 'Dançar'], ['breque', 'Dançar break'], ['luta', 'Artes marciais'], ['rir', 'Rir'], ['chorar', 'Chorar'], ['maos', 'Mãos ao alto'], ['sentar', 'Sentar'], ['deitar', 'Deitar']]) c.append(UI.item(t, '', null, () => { if (!eu.dentro && !eu.carona && !eu.caido) eu.emote = EMOTES[k]; UI.fechar(); })); }],
  ['Emergência', 'sos', '#ff8b8b', c => { for (const [j, t] of [['policia', 'Chamar polícia'], ['medico', 'Chamar paramédico'], ['mecanico', 'Chamar mecânico'], ['taxista', 'Chamar táxi']]) { const n = [...vistas.values()].filter(v => v.st.j === j && v.st.ds).length; c.append(UI.item(t, n ? `${n} jogador(es) em serviço` : 'Nenhum jogador em serviço agora', null, () => { Rede.evento('sos', { j, x: Math.round(eu.x), z: Math.round(eu.z) }); UI.aviso(n ? 'Chamado enviado com sua localização' : 'Ninguém em serviço para atender', n ? 'bom' : 'ruim'); })); } }],
  ['Moradores', 'gente', '#a5e8ff', c => { if (Rede.modo === 'sala') c.append(el('claude-share')); c.append(el('p', { textContent: `Cidade "${S.cidade}": ${vistas.size + 1} online` }), UI.item(nomeEu(), EMPREGOS[S.job].nome, 'Você')); for (const v of vistas.values()) c.append(UI.item(v.st.n, EMPREGOS[v.st.j].nome, Math.round(dist(v.alvo, eu)) + ' m', () => { gps = { x: v.alvo.x, z: v.alvo.z }; UI.fechar(); })); }],
  ['Ajustes', 'conf', '#cfd8dc', c => { c.append(UI.item('Som', S.mudo ? 'Desligado' : 'Ligado', null, () => { S.mudo = !S.mudo; Som.mudar(S.mudo); salvar(); UI.render(); })); const q = leve ? 'leve' : alta ? 'alta' : 'media'; for (const [k, t, s] of [['leve', 'Gráficos leves', 'Para celulares mais simples'], ['media', 'Gráficos médios', 'Equilíbrio'], ['alta', 'Gráficos altos', 'Sombras em tempo real']]) c.append(UI.item(t, s, null, () => { if (q === k) return; S.qual = k; salvar(); location.reload(); }, q === k)); }],
  ['Efeitos', 'fx', '#ffb3a1', c => { if (leve) return void c.append(el('p', { textContent: 'Os efeitos ficam desligados nos gráficos leves. Mude em Ajustes para médios ou altos.' })); const muda = f => { f(); salvar(); UI.render(); }; if (corte) c.append(UI.item('Religar efeitos', 'Alguns foram desligados sozinhos para o jogo não travar', null, () => muda(() => { corte = 0; lento = 0; })));
    c.append(el('p', { textContent: 'Estilo ReShade' })); for (const [k, f] of Object.entries(RESHADE)) c.append(UI.item(f[0], f[1], null, () => muda(() => { fx.shade = k; }), fx.shade === k)); c.append(el('p', { textContent: 'Luzes da cidade' })); ['Fracas', 'Médias', 'Fortes'].forEach((n, i) => c.append(UI.item(n, ['Neon, postes e janelas discretos', 'Meio-termo', 'Neon bem aceso'][i], null, () => muda(() => { fx.luzes = i; }), fx.luzes === i))); c.append(el('p', { textContent: 'Efeitos' }));
    for (const [k, t, s] of [['ao', 'Sombra de contato', 'Escurece cantos, pés e embaixo dos carros'], ['suave', 'Antisserrilhado', 'Bordas mais lisas'], ['foco', 'Foco de cinema', 'Desfoca o fundo, como câmera de filme'], ['bloom', 'Bloom', 'Brilho em volta de neon, faróis e sol'], ['reflexo', 'Reflexos', 'No mar, nas poças e no chão molhado. É o que mais pesa'], ['volume', 'Luz volumétrica', 'Raios de sol e feixes de luz à noite'], ['nevoa', 'Névoa volumétrica', 'Mais forte ao amanhecer, à noite e na chuva'], ['chuva', 'Gotas de chuva', 'O chão continua molhado mesmo desligado'], ['blur', 'Motion blur', 'Borrão ao correr. Desligue se der enjoo'], ['part', 'Partículas', 'Fumaça, faíscas, poeira e respingos']]) c.append(UI.item(t, s, fx[k] ? 'Ligado' : 'Desligado', () => muda(() => { fx[k] = fx[k] ? 0 : 1; }), fx[k]));
    c.append(el('p', { textContent: 'Filtro de cor' })); for (const [k, f] of Object.entries(FILTROS)) c.append(UI.item(f[0], '', null, () => muda(() => { fx.filtro = k; }), fx.filtro === k)); }],
  ['Ajuda', 'aju', '#ffe5b8', c => { for (const t of ['No celular: polegar esquerdo anda e vira, polegar direito gira a câmera.', 'No teclado: WASD anda e dirige, Shift corre, Espaço pula ou freia, E interage, F entra e sai do veículo, clique ataca, Q troca arma, T chat, C celular, H buzina, R rádio.', 'Chat RP: "Falar" só é ouvido de perto. "/me" descreve o que você faz e "/do" descreve a cena. "Global" é fora do personagem.', 'Chegue perto de outro jogador para dar dinheiro, cobrar, mostrar a identidade ou socorrer.', 'Fique de olho em vida, fome e sede embaixo do mapa.', 'Seu personagem fica salvo neste aparelho.']) c.append(el('p', { textContent: t })); }],
];
const abrirCel = () => { if (!jogando) return; UI.abrir(nomeEu(), c => { const g = el('div', { className: 'apps' }); for (const [t, i, cor, f] of APPS) { const q = el('i', {}, ic(i)); q.style.background = cor; g.append(el('button', { type: 'button', onclick: () => UI.abrir(t, f, false) }, q, t)); } c.append(g); }); };

// ---------- interação entre jogadores ----------
const perto = r => [...vistas.values()].filter(v => dist(v.alvo, eu) < r);
function menuJogador(v) {
  UI.abrir(v.st.n, c => { if (!vistas.has(v.id)) return void c.append(el('p', { textContent: 'Esse jogador saiu.' })); const s = v.st, ev = (k, d) => { Rede.evento(k, d, v.id); UI.fechar(); };
    c.append(UI.item('Dar dinheiro', `Carteira: ${reais(S.din)}`, null, () => UI.valor('Dar dinheiro', S.din, x => { S.din -= x; salvar(); falar('me', 'entrega um dinheiro'); ev('pix', { v: x }); })), UI.item('Cobrar', 'Envia uma cobrança por corrida, conserto…', null, () => UI.valor('Cobrar', 1e6, x => { ev('cobra', { v: x }); UI.aviso('Cobrança enviada'); })), UI.item('Mostrar identidade', '', null, () => { falar('me', 'mostra a identidade'); ev('rg'); }));
    if (s.a === 4 && s.hp <= 0) c.append(UI.item('Reanimar', S.job === 'medico' ? 'Paramédico' : 'Precisa de um kit médico', null, () => { if (S.job !== 'medico') { if (!S.inv.kit) return UI.aviso('Você precisa de um kit médico', 'ruim'); S.inv.kit--; } UI.fechar(); fazer('Reanimando…', 4, () => { Rede.evento('cura', {}, v.id); if (S.job === 'medico') ganha(120, 'pelo socorro'); }); }));
    if (S.job === 'policia' && S.servico) c.append(UI.item(s.a === 10 ? 'Soltar algemas' : 'Algemar', '', null, () => ev('algema', { v: s.a === 10 ? 0 : 1 })), UI.item('Prender', s.w ? `${s.w} estrela(s) de procurado` : 'Sem mandado: não dá pra prender', null, () => { if (!s.w) return UI.aviso('Essa pessoa não é procurada', 'ruim'); ganha(120 * s.w, 'pela prisão'); ev('prende'); }));
    if (S.job === 'mecanico' && v.carro && s.c && dist(v.carro, eu) < 7) c.append(UI.item('Consertar o carro dele', '', null, () => { UI.fechar(); fazer('Consertando…', 4, () => Rede.evento('conserta', {}, v.id)); }));
  });
}
const NOMES = { fala: 'Falar', me: '/me', do: '/do', radio: 'Rádio', ooc: 'Global' }; let canal = 'fala', ultChat = 0;
function mostrar(c, quem, t, v) { const b = { t: c === 'me' ? `* ${t} *` : t, c, ate: performance.now() + 5500 }; if (c === 'fala' || c === 'me' || c === 'do') v ? v.bolha = b : bolhaMinha = b; if (c === 'me') UI.log('me', '', `* ${quem} ${t}`); else if (c === 'do') UI.log('do', '', `* ${t} (${quem})`); else UI.log(c, (c === 'radio' ? '[Rádio] ' : c === 'ooc' ? '[Global] ' : '') + quem + ':', t); }
function falar(c, t) { t = txt(t, 140).trim(); if (!t) return; if (tela - ultChat < .4) return; ultChat = tela; mostrar(c, nomeEu(), t); Rede.evento('chat', { c, t }); }
$('canais').append(...Object.entries(NOMES).map(([k, n]) => el('button', { type: 'button', className: 'fic', textContent: n, onclick: () => { canal = k; pintaCanais(); $('c-txt').focus(); } })));
function pintaCanais() { [...$('canais').children].forEach((b, i) => b.setAttribute('aria-pressed', Object.keys(NOMES)[i] === canal)); $('c-txt').placeholder = { fala: 'Fale com quem está perto', me: 'Descreva sua ação: "abre a porta do carro"', do: 'Descreva a cena: "a porta está trancada"', radio: 'Só sua profissão escuta', ooc: 'Fora do personagem, a cidade toda lê' }[canal]; }
const abrirChat = () => { if (!jogando) return; $('chat').hidden = false; pintaCanais(); $('c-txt').focus(); };
$('chat').onsubmit = e => { e.preventDefault(); let t = $('c-txt').value, c = canal; const m = /^\/(me|do|ooc|r)\s+(.+)/i.exec(t); if (m) { c = { me: 'me', do: 'do', ooc: 'ooc', r: 'radio' }[m[1].toLowerCase()]; t = m[2]; } falar(c, t); $('c-txt').value = ''; $('c-txt').blur(); $('chat').hidden = true; };

Rede.aoEvento = (p, k, d) => {
  const v = vistas.get(p.id) || p, s = p.st, pos = { x: s.p[0], z: s.p[2] }, q = dist(pos, eu), fardado = s.j === 'policia' && s.ds;
  if (k === 'chat') { const t = txt(d.t, 140), c = d.c; if (!t || tela - (v.uc || -9) < .25) return; v.uc = tela; if (['fala', 'me', 'do'].includes(c) ? q < 32 : c === 'ooc' || c === 'cham' || (c === 'radio' && s.j === S.job && S.job !== 'civil')) c === 'cham' ? (S.job === 'policia' && UI.log('cham', '[190]', t)) : mostrar(c, s.n, t, v); }
  if (k === 'tiro' && q < 120) { tracer(pos, { x: num(d.x, -400, 400), z: num(d.z, -400, 400) }); Som.tiro(clamp(1 - q / 120, .05, 1) * .8); for (const o of peds) if (dist(o, pos) < 30 && !o.fixo) assustar(o, pos); }
  if (k === 'dano' && q < 55 && !paz(eu)) { dano(num(d.d, 0, 30), `Derrubado por ${s.n}`); Som.soco(); }
  if (k === 'pix' && q < 15) ganha(num(d.v, 0, 1e6) | 0, `de ${s.n}`);
  if (k === 'cobra' && q < 25) { const x = num(d.v, 1, 1e6) | 0; if (x) UI.abrir('Cobrança', c => c.append(el('p', { textContent: `${s.n} está cobrando:` }), el('div', { className: 'saldo', textContent: reais(x) }), el('button', { className: 'cta', textContent: 'Pagar', onclick: () => { if (paga(x)) { Rede.evento('pix', { v: x }, p.id); UI.fechar(); } } }), UI.item('Recusar', '', null, () => { UI.fechar(); falar('me', 'recusa a cobrança'); }))); }
  if (k === 'rg' && q < 15) UI.abrir('Documento apresentado', c => c.append(rgCartao(s)));
  if (k === 'cura' && q < 8 && eu.caido) { levantar(50); UI.aviso(`${s.n} reanimou você`, 'bom'); }
  if (k === 'algema' && fardado && q < 8) { eu.algemado = d.v ? tela + 180 : 0; if (d.v && eu.dentro) sair(true); eu.armado = false; UI.aviso(d.v ? `${s.n} algemou você` : 'Você foi solto', d.v ? 'ruim' : 'bom'); }
  if (k === 'prende' && fardado && q < 10 && eu.w) prender(25 * eu.w, s.n);
  if (k === 'conserta' && s.j === 'mecanico' && q < 15 && meu) { meu.hp = 100; meu.morto = 0; UI.aviso(`${s.n} consertou seu veículo`, 'bom'); }
  if (k === 'levou' && meu && !eu.dentro && dist(meu, pos) < 12) { meu.remover(); meu = null; UI.aviso('Alguém levou seu veículo!', 'ruim'); }
  if (k === 'caiu' && S.job === 'medico' && S.servico) { gps = { ...pos }; UI.log('cham', '[192]', `${s.n} está ferido. Marcado no GPS.`); }
  if (k === 'sos' && d.j === S.job && S.servico) { gps = { x: num(d.x, -400, 400), z: num(d.z, -400, 400) }; UI.log('cham', '[Chamado]', `${s.n} precisa de você. Marcado no GPS.`); }
};
Rede.aoStatus = (on, t) => { $('rede').className = on ? 'on' : ''; $('rede').dataset.t = t; };
function estado() { const f = v => +v.toFixed(2), c = meu; const p = eu.dentro ? [f(c.x), f(c.y), f(c.z), f(c.h)] : [f(eu.x), f(eu.y), f(eu.z), f(eu.h)]; return { p, a: eu.anim, v: f(eu.v), n: nomeEu(), k: S.look, j: S.job, ds: S.servico ? 1 : 0, w: eu.w, hp: Math.max(0, Math.round(S.hp)), rg: S.rg, i: eu.dentro ? 1 : 0, pas: eu.carona || 0, ar: eu.armado ? 1 : 0, c: c ? [f(c.x), f(c.z), f(c.h), c.m, c.c, c.src, f(c.v), c.tranca ? 1 : 0, c.sirene ? 1 : 0] : null }; }

// ---------- outros jogadores ----------
function outros(dt) {
  const T = performance.now() - 170;
  for (const [id, v] of vistas) if (!Rede.pares.has(id)) { v.corpo.remover(); v.carro?.remover(); vistas.delete(id); if (eu.carona === id) sair(true); }
  for (const [id, p] of Rede.pares) {
    let v = vistas.get(id); if (!v) { vistas.set(id, v = { id, corpo: new Pessoa(cena, p.st.k, ''), alvo: { x: 0, y: 0, z: 0, h: 0 } }); UI.log('ooc', '', `${p.st.n} está na cidade`); }
    const s = v.st = p.st, hs = p.hist, a = v.alvo; let i = hs.length - 1; while (i > 0 && hs[i].t > T) i--; const A = hs[i], B = hs[i + 1] || A, t = B === A ? 1 : clamp((T - A.t) / (B.t - A.t), 0, 1);
    if (Math.hypot(B.x - A.x, B.z - A.z) > 25) Object.assign(a, { x: B.x, y: B.y, z: B.z, h: B.h }); else { a.x = lerp(A.x, B.x, t); a.y = lerp(A.y, B.y, t); a.z = lerp(A.z, B.z, t); a.h = A.h + angDif(A.h, B.h) * t; }
    const c = s.c; if (v.carro && (!c || v.carro.m !== c[3])) { v.carro.remover(); v.carro = null; }
    if (c) { if (!v.carro) v.carro = new Carro(cena, { x: c[0], z: c[1], h: c[2], m: c[3], c: c[4], tipo: 'par', par: v }); const k = v.carro; if (k.c !== c[4]) k.pintar(c[4]); k.src = c[5]; k.sirene = c[8]; if (s.i) { k.x = a.x; k.z = a.z; k.h = a.h; k.v = c[6]; k.vx = Math.sin(a.h) * c[6]; k.vz = Math.cos(a.h) * c[6]; } else { k.x = c[0]; k.z = c[1]; k.h = c[2]; k.v = k.vx = k.vz = 0; } k.y = Mundo.chao(k.x, k.z); k.pos(dt); }
  }
  for (const v of vistas.values()) { const s = v.st, a = v.alvo; let mostra = true, an = s.a, y = a.y, vel = s.v; const carona = s.pas ? (s.pas === Rede.id ? meu : carroDe(s.pas)) : null, c = carona || (s.i && v.carro);
    if (c) { if (carona) { a.x = c.x; a.z = c.z; a.h = c.h; } mostra = c.m === 'moto' || Gente.ok; an = 9; y = c.y + .27; vel = 0; }
    v.corpo.vestir(s.k, uniforme(s.j, s.ds)); v.corpo.arma.visible = !!s.ar; v.corpo.g.visible = mostra && dist(a, eu) < 150; const tr = carona && c.m === 'moto' ? .55 : 0; if (v.corpo.g.visible && c && c.m !== 'moto') noBanco(v.corpo, c, carona ? -1 : 1, dt); else if (v.corpo.g.visible) { v.corpo.sombra.visible = true; v.corpo.posar(a.x - Math.sin(a.h) * tr, y, a.z - Math.cos(a.h) * tr, a.h, an, vel, dt); }
    const alt = c ? (c.m === 'moto' ? 2.2 : 2.3) : an === 4 ? .9 : 2.05; UI.tag(v.id, s.n + (s.ds ? ` · ${EMPREGOS[s.j].nome}` : '') + (s.w ? ' ' + '★'.repeat(s.w) : ''), s.ds ? EMPREGOS[s.j].cor : '#fff', (tv ||= new THREE.Vector3()).set(a.x, (c ? c.y : y) + alt + (carona ? .35 : 0), a.z), cam, dist(a, eu), v.bolha); }
  const usados = new Set([...vistas.values()].map(v => v.st.c?.[5]).filter(x => x >= 0)); for (const c of estac) { c.oculto = usados.has(c.src); c.g.visible = !c.oculto && dist(c, eu) < 170; }
}
let tv;

// ---------- ação contextual ----------
let acao = null, carroPerto = null;
function contexto() {
  acao = carroPerto = null; if (eu.caido || eu.preso || eu.algemado) return; const base = eu.dentro ? meu : eu;
  if (mis && S.servico) { const p = mis.passos[mis.i], a = p.alvo || p, r = p.r || (eu.dentro ? 9 : 4); if (dist(base, a) < r + (eu.dentro ? 4 : 0) && !(p.carro && !eu.dentro) && !(eu.dentro && (p.s || 0) && !p.carro && S.job !== 'entregador')) { if (!eu.dentro || Math.abs(meu.v) < 4) acao = { t: p.b, f: () => fazer(p.b + '…', eu.dentro ? .8 : p.s, () => { if (!mis) return; p.ok?.(); if (++mis.i >= mis.passos.length) fimMis(); else Som.aviso(); }) }; } else if (p.carro && !eu.dentro && dist(eu, a) < 5) $('missao').dataset.x = 1; }
  if (eu.dentro || eu.carona) return; const js = perto(3).filter(v => !v.st.i && !v.st.pas); if (js.length && !acao) acao = { t: 'Interagir com ' + js[0].st.n, f: () => menuJogador(js[0]) };
  if (!acao) for (const l of LOCAIS) if (dist(eu, l) < 2.6) acao = { t: 'Abrir ' + l.nome, f: () => UI.abrir(l.nome, LOJA[l.id]) };
  if (!acao && S.job === 'mecanico' && meu && meu.hp < 100 && dist(meu, eu) < 4) acao = { t: 'Consertar veículo', f: () => fazer('Consertando…', 4, () => { meu.hp = 100; meu.morto = 0; }) };
  let m = 4.2; for (const c of [meu, ...estac.filter(c => !c.oculto), ...trafego, ...[...vistas.values()].map(v => v.carro)]) if (c && dist(c, eu) < m) { m = dist(c, eu); carroPerto = c; }
}
function usarCarro() { if (eu.dentro || eu.carona) return sair(); const c = carroPerto; if (!c || eu.algemado || eu.caido) return; if (c.tipo === 'par' && c.par.st.i) { if (Math.abs(c.v) > 6) return; eu.carona = c.par.id; eu.emote = 0; eu.armado = false; modoHud(); return UI.aviso(`De carona com ${c.par.st.n}`); } entrar(c); }
function modoHud() { $('hud').className = eu.carona ? 'dir pas' : eu.dentro ? 'dir' : 'pe'; $('vel').hidden = !eu.dentro; I.gas = I.re = I.freio = I.atacar = 0; }
function trocarArma() { if (eu.dentro || eu.carona || eu.algemado || eu.preso) return; if (!S.inv.pistola) return UI.aviso('Você não tem arma. Compre no Arsenal'); eu.armado = !eu.armado; eu.emote = 0; }
function buzina() { if (!eu.dentro) return; if (meu.luz) { meu.sirene = meu.sirene ? 0 : 1; } else Som.buzina(); }
function pular() { if (!eu.dentro && !eu.carona && !eu.caido && !eu.preso && !eu.algemado && eu.y <= Mundo.chao(eu.x, eu.z) + .05) { eu.vy = 5.4; eu.emote = 0; } }
const radio = () => { Som.radio = (Som.radio + 1) % 3; UI.aviso('Rádio: ' + Som.RADIOS[Som.radio]); };

// ---------- controles ----------
{
  const T = $('tela'), dedos = new Map(), st = $('stick'), pino = st.firstElementChild; let raio = 48;
  const solta = () => { I.x = I.y = 0; pino.style.transform = ''; st.style.cssText = ''; };
  T.addEventListener('pointerdown', e => { if (!jogando) return; Som.ligar(); $('chat').hidden || ($('c-txt').blur(), $('chat').hidden = true); T.setPointerCapture(e.pointerId); const esq = e.pointerType !== 'mouse' && e.clientX < innerWidth * .45 && e.clientY > innerHeight * .3 && ![...dedos.values()].some(d => d.esq); dedos.set(e.pointerId, { esq, x: e.clientX, y: e.clientY, ox: e.clientX, oy: e.clientY }); if (esq) { st.style.left = clamp(e.clientX - 62, 4, innerWidth) + 'px'; st.style.bottom = 'auto'; st.style.top = clamp(e.clientY - 62, 0, innerHeight - 124) + 'px'; } else if (e.pointerType === 'mouse' && e.button === 0) I.atacar = 1; });
  T.addEventListener('pointermove', e => { const d = dedos.get(e.pointerId); if (!d) return; if (d.esq) { let x = (e.clientX - d.ox) / raio, y = (d.oy - e.clientY) / raio; const q = Math.hypot(x, y); if (q > 1) { x /= q; y /= q; } I.x = x; I.y = y; pino.style.transform = `translate(${x * 40}px,${-y * 40}px)`; } else { girar(e.clientX - d.x, e.clientY - d.y); d.x = e.clientX; d.y = e.clientY; } });
  const fim = e => { const d = dedos.get(e.pointerId); if (d?.esq) solta(); if (e.pointerType === 'mouse') I.atacar = 0; dedos.delete(e.pointerId); }; T.addEventListener('pointerup', fim); T.addEventListener('pointercancel', fim); T.addEventListener('contextmenu', e => e.preventDefault());
  T.addEventListener('wheel', e => { zoom = clamp(zoom + e.deltaY * .001, .6, 1.8); }, { passive: true });
  function girar(dx, dy) { const k = toque ? .0062 : .0045; yaw -= dx * k; pitch = clamp(pitch + dy * k * .8, -.25, 1.15); arrasto = tela; }
  const seg = (id, k) => { const b = $(id), on = e => { e.preventDefault(); Som.ligar(); b.setPointerCapture(e.pointerId); I[k] = 1; b.classList.add('on'); }, off = () => { I[k] = 0; b.classList.remove('on'); }; b.addEventListener('pointerdown', on); for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) b.addEventListener(t, off); let p; b.addEventListener('pointermove', e => { if (I[k] && k === 'atacar') { if (p) girar(e.clientX - p.x, e.clientY - p.y); p = { x: e.clientX, y: e.clientY }; } else p = null; }); };
  seg('b-gas', 'gas'); seg('b-re', 're'); seg('b-freio', 'freio'); seg('b-ataque', 'atacar');
  const tap = (id, f) => { $(id).addEventListener('pointerdown', e => { e.preventDefault(); Som.ligar(); f(); }); $(id).addEventListener('keydown', e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); f(); } }); };
  tap('b-acao', () => acao?.f()); tap('b-carro', usarCarro); tap('b-pulo', pular); tap('b-arma', trocarArma); tap('b-buz', buzina); tap('b-radio', radio); $('b-cel').onclick = abrirCel; $('b-chat').onclick = abrirChat;
  $('b-tela').onclick = () => { if (document.fullscreenElement) document.exitFullscreen(); else document.documentElement.requestFullscreen?.().then(() => screen.orientation?.lock?.('landscape')).catch(() => {}); };
  addEventListener('keydown', e => { if (e.key === 'Escape') { UI.fechar(); $('chat').hidden = true; } if (!jogando || UI.aberto || /INPUT/.test(e.target.tagName)) return; const k = e.key.toLowerCase(); if (e.repeat) return; I.k[k] = 1; const f = { e: () => acao?.f(), f: usarCarro, t: abrirChat, enter: abrirChat, c: abrirCel, q: trocarArma, h: buzina, r: radio, ' ': pular }[k]; if (f) { e.preventDefault(); f(); } });
  addEventListener('keyup', e => { delete I.k[e.key.toLowerCase()]; }); addEventListener('blur', () => { I.k = {}; I.atacar = 0; });
}
let zoom = 1;

// ---------- atualização do jogador ----------
function jogador(dt) {
  const k = I.k, tec = (a, b) => (k[a] || k[b] ? 1 : 0), par = UI.aberto; let x = I.x + tec('d', 'arrowright') - tec('a', 'arrowleft'), y = I.y + tec('w', 'arrowup') - tec('s', 'arrowdown'); if (par && !toque) x = y = 0;
  if (eu.algemado && tela > eu.algemado) eu.algemado = 0;
  if (eu.dentro) {
    const gas = clamp(I.gas - I.re + tec('w', 'arrowup') - tec('s', 'arrowdown'), -1, 1); eu.acel = gas > 0; dirigir(meu, gas, clamp(-x, -1, 1), I.freio || k[' '], dt);
    for (const c of estac) if (!c.oculto) chocar(meu, c); for (const c of trafego) chocar(meu, c, 1); for (const o of cops) chocar(meu, o.c, 1); for (const v of vistas.values()) if (v.carro) chocar(meu, v.carro);
    meu.pos(dt); eu.x = meu.x; eu.z = meu.z; eu.y = meu.y; eu.h = meu.h; eu.v = Math.abs(meu.v); eu.anim = 9;
  } else if (eu.carona) { const c = carroDe(eu.carona), v = vistas.get(eu.carona); if (!c || !v?.st.i) sair(true); else { eu.x = c.x; eu.z = c.z; eu.y = c.y; eu.h = c.h; eu.v = 0; eu.anim = 9; } }
  else {
    let f = Math.hypot(x, y); if (f > 1) { x /= f; y /= f; f = 1; } if (eu.caido || tarefa && f < .3) f = 0; const mira = eu.armado; let vm = f < .1 ? 0 : (toque ? (f > .9 ? 6.6 : 2.6 + f * 2) : k.shift ? 6.8 : 3.6); if (eu.algemado) vm = Math.min(vm, 1.6); if (mira) vm = Math.min(vm, 4.4); if (eu.y < -.6) vm *= .55;
    if (vm) { eu.emote = 0; const a = Math.atan2(Math.sin(yaw) * y - Math.cos(yaw) * x, Math.cos(yaw) * y + Math.sin(yaw) * x); if (!mira) eu.h += angDif(eu.h, a) * Math.min(1, dt * 12); eu.x += Math.sin(a) * vm * dt; eu.z += Math.cos(a) * vm * dt; }
    if (mira) eu.h += angDif(eu.h, yaw) * Math.min(1, dt * 14); eu.v += (vm - eu.v) * Math.min(1, dt * 10); Mundo.colide(eu, .36);
    for (const c of [meu, ...estac.filter(c => !c.oculto), ...trafego, ...cops.map(o => o.c), ...[...vistas.values()].map(v => v.carro)]) if (c && Math.abs(c.x - eu.x) < 5 && Math.abs(c.z - eu.z) < 5) foraDoCarro(eu, c);
    const g = Mundo.chao(eu.x, eu.z); eu.vy -= 15 * dt; eu.y += eu.vy * dt; if (eu.y <= g) { eu.y = g; eu.vy = 0; } const ar = eu.y > g + .12;
    if (eu.preso) { const c = Mundo.cela; eu.x = clamp(eu.x, c.x - 7.5, c.x + 7.5); eu.z = clamp(eu.z, c.z - 4, c.z + 3.5); }
    eu.anim = eu.caido ? 4 : eu.algemado ? 10 : ar ? 1 : tela < eu.socoAte ? 2 : mira ? 3 : eu.emote || 0;
    if (I.atacar && !par) { atacar(); if (!eu.armado && !toque) I.atacar = 0; }
  }
  if (meu && !eu.dentro) { dirigir(meu, 0, 0, 1, dt); meu.pos(dt); }
  boneco.vestir(S.look, uniforme(S.job, S.servico)); boneco.arma.visible = eu.armado; const cr = eu.dentro ? meu : eu.carona ? carroDe(eu.carona) : null; boneco.g.visible = !cr || cr.m === 'moto' || Gente.ok; const at = eu.carona ? .55 : 0;
  if (cr && cr.m !== 'moto') { if (boneco.g.visible) noBanco(boneco, cr, eu.dentro ? 1 : -1, dt); }
  else if (boneco.g.visible) boneco.posar(eu.x - (cr ? Math.sin(eu.h) * at : 0), cr ? cr.y + .27 : eu.y, eu.z - (cr ? Math.cos(eu.h) * at : 0), eu.h, eu.anim, cr ? 0 : eu.v, dt); if (cr?.m === 'moto') boneco.g.rotation.z = cr.r.rotation.z; else { boneco.g.rotation.z = 0; boneco.sombra.visible = true; }
  if (tarefa) { tarefa.t += dt; if (Math.hypot(tarefa.x - eu.x, tarefa.z - eu.z) > 2.5 || eu.caido) { largaTarefa(); UI.aviso('Cancelado', 'ruim'); } else { $('tarefa').lastChild.firstChild.style.width = tarefa.t / tarefa.s * 100 + '%'; if (tarefa.t >= tarefa.s) { const f = tarefa.fn; largaTarefa(); f(); } } }
  if (eu.preso && tela > eu.preso) { eu.preso = 0; const d = local('delegacia'); ir(d.x + 2, d.z + 3); UI.aviso('Você está livre. Juízo!', 'bom'); }
  if (!eu.caido) { S.fome = Math.max(0, S.fome - dt / 13); S.sede = Math.max(0, S.sede - dt / 10); if (!S.fome || !S.sede) dano(dt * .5, 'Fome e sede derrubaram você'); else if (S.hp < 100 && S.fome > 40 && S.sede > 40 && tela - (eu.dorEm || 0) > 8) S.hp = Math.min(100, S.hp + dt * .8); }
}
const vb = new THREE.Vector3();
function noBanco(p, c, lado, dt) { c.assento(lado, vb); if (p.hum) p.hum.vol = lado > 0 ? c.giro : 0; p.posar(vb.x, vb.y, vb.z, c.h, lado > 0 ? 11 : 12, 0, dt); p.g.rotation.set(0, c.h, 0); p.sombra.visible = false; }
function camera(dt) {
  const c = eu.dentro ? meu : eu.carona ? carroDe(eu.carona) : null; if (c && tela - arrasto > 1.3) { yaw += angDif(yaw, c.h + (c.v < -2 ? Math.PI : 0)) * Math.min(1, dt * 2.6); pitch += (.2 - pitch) * Math.min(1, dt * 2); }
  const alvo = (c ? 7.2 + Math.abs(c.v) * .05 : eu.armado ? 3 : 4.7) * zoom, lat = eu.armado && !c ? .55 : 0, cp = Math.cos(pitch), sy = Math.sin(yaw), cy = Math.cos(yaw), ax = eu.x - cy * lat, az = eu.z + sy * lat, ay = eu.y + (c ? 1.6 : eu.caido ? .8 : 1.62); let d = alvo;
  for (let q = .6; q < alvo; q += .4) if (Mundo.dentro(ax - sy * cp * q, ay + Math.sin(pitch) * q, az - cy * cp * q)) { d = Math.max(.5, q - .5); break; }
  camD += (d - camD) * (d < camD ? 1 : Math.min(1, dt * 5)); tremor *= Math.exp(-dt * 7); const tr = () => (Math.random() - .5) * tremor; cam.position.set(ax - sy * cp * camD + tr(), Math.max(ay + Math.sin(pitch) * camD + tr(), Mundo.chao(eu.x, eu.z) + .35), az - cy * cp * camD); cam.lookAt(ax, ay + .12, az);
  const fov = (innerHeight > innerWidth ? 72 : 60) + (c ? clamp(Math.abs(c.v) * .28, 0, 13) : 0); if (Math.abs(cam.fov - fov) > .1) { cam.fov += (fov - cam.fov) * Math.min(1, dt * 4); cam.updateProjectionMatrix(); }
}

// ---------- HUD ----------
const destino = () => { if (mis && S.servico) { const p = mis.passos[mis.i]; return p.alvo || p; } return gps; };
function rotaGps(d) { const n = v => clamp(Math.round((v + H) / CELL), 0, N) * CELL - H, a = { x: n(eu.x), z: n(eu.z) }, b = { x: n(d.x), z: n(d.z) }; return [eu, a, { x: b.x, z: a.z }, b, d]; }
const mini = $('mini').getContext('2d');
function minimapa() {
  const m = Mundo.mapa2d(), g = mini, W = 260, z = (eu.dentro ? 1.35 : 2), X = p => (p.x + 340) * m.E, Y = p => (p.z + 340) * m.E; g.save(); g.fillStyle = '#0d4d5c'; g.fillRect(0, 0, W, W); g.translate(W / 2, W * .58); g.rotate(yaw - Math.PI); g.scale(z / m.E, z / m.E); g.translate(-X(eu), -Y(eu)); g.drawImage(m, 0, 0);
  const d = destino(), q = m.E / z; if (d) { g.strokeStyle = '#ffd166'; g.lineWidth = 7 * q; g.lineJoin = 'round'; g.beginPath(); rotaGps(d).forEach((p, i) => g[i ? 'lineTo' : 'moveTo'](X(p), Y(p))); g.stroke(); }
  const bola = (p, c, r) => { g.fillStyle = c; g.beginPath(); g.arc(X(p), Y(p), r * q, 0, 7); g.fill(); }; for (const l of LOCAIS) bola(l, l.cor, 8); if (meu && !eu.dentro) bola(meu, '#f58fb0', 7); for (const v of vistas.values()) bola(v.alvo, v.st.ds ? EMPREGOS[v.st.j].cor : '#fff', 7); for (const o of cops) bola(o.ped || o.c, (tela * 4 | 0) % 2 ? '#ff2b2b' : '#2b6bff', 8); g.restore();
  if (d) { let dx = (d.x - eu.x) * z, dz = (d.z - eu.z) * z; const a = yaw - Math.PI, rx = dx * Math.cos(a) - dz * Math.sin(a), ry = dx * Math.sin(a) + dz * Math.cos(a); g.fillStyle = '#ffd166'; g.strokeStyle = '#062a31'; g.lineWidth = 4; g.beginPath(); g.arc(clamp(W / 2 + rx, 16, W - 16), clamp(W * .58 + ry, 16, W - 16), 11, 0, 7); g.fill(); g.stroke(); }
  g.save(); g.translate(W / 2, W * .58); g.rotate(yaw - eu.h); g.fillStyle = '#ff5a4e'; g.strokeStyle = '#fff'; g.lineWidth = 4; g.beginPath(); g.moveTo(0, -15); g.lineTo(11, 12); g.lineTo(0, 6); g.lineTo(-11, 12); g.closePath(); g.fill(); g.stroke(); g.restore();
}
const poe = (id, t) => { const e = $(id); if (e.textContent !== t) e.textContent = t; };
function hud() {
  const [a, b, c] = $('vitais').children; a.firstChild.style.width = S.hp + '%'; b.firstChild.style.width = S.fome + '%'; c.firstChild.style.width = S.sede + '%'; const h = Mundo.hora();
  poe('grana', reais(S.din)); poe('estrelas', '★'.repeat(eu.w)); poe('onde', `${bairro(eu.x, eu.z)} · ${String(h | 0).padStart(2, '0')}:${String(h % 1 * 60 | 0).padStart(2, '0')}`); poe('rede', Rede.ligado ? `${vistas.size + 1} online` : $('rede').dataset.t || 'Conectando…');
  $('b-acao').hidden = !acao || !!tarefa; if (acao) poe('b-acao', acao.t); $('b-carro').hidden = !(eu.dentro || eu.carona || carroPerto); $('b-carro').classList.toggle('on', !!(eu.dentro || eu.carona)); if (eu.dentro) { poe2($('vel').firstChild, String(Math.abs(meu.v * 3.6) | 0)); $('vel').lastChild.firstChild.style.width = meu.hp + '%'; }
  $('mira').hidden = !eu.armado; if (eu.armado) $('mira').className = mirar(45, .12, yaw) ? 'alvo' : ''; const ms = $('missao'); let t = '';
  if (eu.preso) t = `Preso: ${Math.ceil(eu.preso - tela)} s`; else if (eu.algemado) t = 'Você está algemado'; else if (mis && S.servico) { const p = mis.passos[mis.i], d = dist(eu, p.alvo || p); t = p.t + (p.carro && !eu.dentro ? ' (entre num veículo)' : '') + ` · ${Math.round(d)} m · ${reais(mis.paga)}`; } else if (gps) t = `GPS · ${Math.round(dist(eu, gps))} m`; else if (S.job === 'civil' && S.feitos === 0) t = 'Vá até a Prefeitura arrumar um emprego'; ms.hidden = !t; if (ms.textContent !== t) ms.textContent = t;
  if (gps && dist(eu, gps) < 7) gps = null;
}
const poe2 = (e, t) => { if (e.textContent !== t) e.textContent = t; };

// ---------- laço ----------
let tPart = 0, ant = performance.now(), envia = 0, lento = 0, tHud = 0, tSalva = 0, demora = [];
function particulas(dt) {
  const todos = [meu, ...trafego, ...cops.map(o => o.c), ...[...vistas.values()].map(v => v.carro)];
  for (const c of todos) { if (!c || dist(c, eu) > 70) continue; const [fx, fz] = eixos(c), tras = c.d.L * .4, x = c.x - fx * tras, z = c.z - fz * tras, v = Math.abs(c.v), q = Math.random();
    if ((c.derr > 3.5 || (c === meu && I.freio && v > 6)) && q < dt * 45) Part.fumaca(x, .25, z, '#d8d8d6'); else if (c.x > PRAIA + 5 && v > 4 && q < dt * 30) Part.fumaca(x, .3, z, '#e8cf9c', { alfa: .42 }); else if (Mundo.chuva > .3 && v > 6 && q < dt * 26) Part.fumaca(x, .25, z, '#c5d2d8', { alfa: .22, vida: .5 }); else if (v < 3 && v > .1 && q < dt * 5) Part.fumaca(x, .35, z, '#b9bcbc', { alfa: .14, tam: .2, cresce: .7 });
    if (c.hp < 35 && q < dt * 14) Part.fumaca(c.x + fx * tras, 1, c.z + fz * tras, c.hp < 12 ? '#25282a' : '#8b8f90', { vy: 1.6, vida: 1.8, alfa: .5 }); if (c.hp < 12 && Math.random() < dt * 22) Part.solta(c.x + fx * tras, .95, c.z + fz * tras, { vy: 1.5, vida: .45, tam: .6, cresce: -.5, cor: '#ff7a2a', alfa: .9, luz: 2.5 }); }
  const f = local('prefeitura'); if (Math.hypot(f.x - 15 - eu.x, f.z + 13 - eu.z) < 60 && Math.random() < dt * 40) { const a = rnd(0, 6.28); Part.solta(f.cx - 15, 3, f.cz + 20, { vx: Math.cos(a) * 1.3, vy: 3.4, vz: Math.sin(a) * 1.3, vida: 1.1, tam: .16, cresce: .1, cor: '#dff6fa', alfa: .7, grav: 9 }); }
  if (Math.random() < dt * 5) Part.solta(eu.x + rnd(-14, 14), rnd(.6, 4), eu.z + rnd(-14, 14), { vx: rnd(-.3, .5), vy: rnd(-.1, .15), vz: rnd(-.3, .3), vida: 4, tam: .05, cresce: 0, cor: '#ffe0a0', alfa: .55, luz: .9 }); // poeira na luz
}
function desenhar(dt) {
  Humano.cam = cam.position; Gente.vento.value = performance.now() / 1000 % 3600; ren.info.reset(); Part.ligado = !!fx.part; Mundo.luzes = [.35, .65, 1][fx.luzes] ?? .35; Mundo.volume = !leve && fx.volume && corte < 3; Mundo.ambiente(ren); if (!GFX.pos) return ren.render(cena, cam);
  const rf = fx.reflexo && corte < 1; GEo.temR.value = rf ? 1 : 0; if (rf) Reflexo.desenhar(ren, cena, cam); Pos.desenhar(cena, cam, { ...fx, bloom: fx.bloom && corte < 4, blur: fx.blur && corte < 2 && jogando, volume: Mundo.volume, nevoa: fx.nevoa && corte < 3, ao: fx.ao && corte < 2, foco: jogando ? fx.foco && corte < 3 ? .8 : 0 : 1, passeFinal: corte < 4 }, eu, dt);
}
function passo(dt) { tela += dt; transito(dt); jogador(dt); pedestres(dt); policia(dt); }
function quadro(t) {
  requestAnimationFrame(quadro); const real = (t - ant) / 1000, dt = clamp(real, .001, .05); ant = t;
  if (jogando) {
    // em aparelho lento, simula em mais passos pra não perder velocidade
    const n = clamp(Math.ceil(real / .05), 1, 4), d = clamp(real / n, .001, .05); for (let k = 0; k < n; k++) passo(d);
    outros(dt); camera(dt); if (bolhaMinha) UI.tag('eu', '', '#fff', (tv ||= new THREE.Vector3()).set(eu.x, eu.y + 2.05, eu.z), cam, 5, bolhaMinha); UI.limparTags();
    for (let k = riscos.length; k--;) if (tela > riscos[k][1]) { cena.remove(riscos[k][0]); riscos[k][0].geometry.dispose(); riscos.splice(k, 1); }
    if (S.servico && !mis && S.job !== 'civil' && tela > proxMis && !eu.preso && !eu.caido) { proxMis = tela + 3; novaMissao(); }
    const de = destino(); seta.visible = !!de; if (de) { seta.position.set(de.x, Mundo.chao(de.x, de.z), de.z); seta.material.opacity = .28 + Math.sin(tela * 4) * .1; }
    if ((tHud += real) > .1) { tHud = 0; contexto(); hud(); minimapa(); } if ((envia += real) > .1) { envia = 0; Rede.enviar(estado()); } if ((tSalva += real) > 10) { tSalva = 0; salvar(); }
    let sir = meu?.sirene && eu.dentro ? .6 : 0; for (const o of cops) sir = Math.max(sir, 1 - dist(o.c, eu) / 90); for (const v of vistas.values()) if (v.carro?.sirene) sir = Math.max(sir, 1 - dist(v.carro, eu) / 90); const cr = eu.dentro ? meu : eu.carona ? carroDe(eu.carona) : null; Som.quadro(!!cr, cr ? Math.abs(cr.v) : 0, eu.acel, Math.max(0, sir), clamp((eu.x - PRAIA + 40) / 60, 0, 1));
    // resolução adaptativa
    lento = lerp(lento, Math.min(real, .1), .02); if (tela > 6 && lento > .034 && !window.__semCorte) { lento = .018; if (!leve && corte < 4 && (corte < 1 || pr <= 1)) corte++; else if (pr > .75) { pr = Math.max(.75, pr * .85); ren.setPixelRatio(pr); medir(); } else corte = Math.min(4, corte + 1); }
    if (tela - tPart > 0) { particulas(dt); tPart = tela; } Chuva.passo(cam, dt, fx.chuva); Part.passo(dt);
  } else { const p = Math.sin(t / 5000) * .12, r = innerHeight > innerWidth; boneco.vestir(S.look, ''); boneco.posar(eu.x, .17, eu.z, eu.h, t % 9000 > 6800 ? 7 : 0, 0, dt); const D = r ? 4.4 : 3.7; cam.position.set(eu.x + Math.sin(1.0 + p) * D, 1.75, eu.z + Math.cos(1.0 + p) * D); cam.lookAt(eu.x, r ? 1.15 : 1.2, eu.z); eu.h = 1.0; }
  Mundo.atualizar(eu, cam); desenhar(dt);
}

// ---------- criação de personagem ----------
{
  $('f-nome').value = S.nome; $('f-sobre').value = S.sobre; $('f-cidade').value = S.cidade; const url = (() => { try { return new URLSearchParams(location.search).get('cidade'); } catch {} })(); if (url) $('f-cidade').value = url;
  const alt = $('f-look'), op = (rot, i, lista, cor) => { const d = el('div'); lista.forEach((v, k) => { const b = el('button', { type: 'button', className: cor ? 'cor' : 'fic', onclick: () => { S.look = S.look.map((q, n) => n === i ? k : q); marca(); } }); b.setAttribute('aria-label', `${rot} ${cor ? k + 1 : v}`); if (cor) { b.append(el('i')); b.firstChild.style.background = v; } else b.textContent = v; d.append(b); }); const marca = () => [...d.children].forEach((b, k) => b.setAttribute('aria-pressed', S.look[i] === k)); marca(); alt.append(el('div', { className: 'op' }, el('span', { textContent: rot }), d)); };
  op('Pele', 0, PELES, 1); op('Cabelo', 1, CORTES); op('Cor', 2, CABELOS, 1); op('Camisa', 3, CAMISAS, 1); op('Calça', 4, CALCAS, 1); op('Corpo', 5, ['Masculino', 'Feminino']);
  $('ficha').onsubmit = e => {
    e.preventDefault(); S.nome = txt($('f-nome').value, 11).trim(); S.sobre = txt($('f-sobre').value, 12).trim(); if (!S.nome || !S.sobre) return; S.cidade = $('f-cidade').value.toLowerCase().normalize('NFD').replace(/[^a-z0-9-]/g, '').replace(/^-+/, '').slice(0, 24) || 'principal'; if (S.hp <= 0) S.hp = 100; salvar();
    document.activeElement?.blur(); $('inicio').remove(); $('hud').hidden = false; jogando = true; Mundo.fixa = undefined; Som.mudo = S.mudo; Som.ligar(); const p = local('prefeitura'); ir(p.x + rnd(-5, 5), p.z + rnd(6, 11)); eu.h = yaw = Math.PI; medir(); modoHud(); Rede.conectar(S.cidade); UI.aviso(`Bem-vindo à Costa Neon, ${S.nome}!`, 'bom'); setTimeout(() => UI.aviso('Aperte o celular no canto pra ver tudo'), 4200);
  };
  $('f-ir').textContent = 'Entrar na cidade'; Mundo.fixa = 17.7;
}
addEventListener('pagehide', salvar);
medir(); requestAnimationFrame(quadro);
if (/^(localhost|127\.)/.test(location.hostname)) window.__jogo = { eu, S, vistas, peds, cops, trafego, estac, I, ren, ir, entrar, sair, empregar, crime, falar, chamar, contexto, get meu() { return meu; }, get mis() { return mis; }, get acao() { return acao; }, set yaw(v) { yaw = v; }, dano, prender, fx, estadoFx: () => ({ corte, pr, calls: ren.info.render.calls, tri: ren.info.render.triangles }) }; // só p/ testes locais
}

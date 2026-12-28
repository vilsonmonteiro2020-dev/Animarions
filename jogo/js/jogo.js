// O jogo em si: jogador, câmera, serviços, história e o laço principal.
const J = { x: -160, z: 113, y: 0, dir: 0, vel: 0, vy: 0, ar: 0, carro: null, corpo: null, gesto: null, radio: 0, soco: 0, nome: 'você' };
const cam = { yaw: Math.PI, pitch: .24, dist: 4.4, livre: 0, x: 0, y: 3, z: 0 };
const entrada = { x: 0, y: 0, corre: false, gas: 0, re: 0, freio: false };
let quadro = 0, treme = 0, gps = null, trab = null, jogando = false, cenaIntro = 'titulo', acao = null;
const teclas = {};

const render = new THREE.WebGLRenderer({ canvas: $('jogo'), antialias: devicePixelRatio < 2, powerPreference: 'high-performance' });
render.shadowMap.type = THREE.PCFShadowMap; render.toneMapping = THREE.ACESFilmicToneMapping; render.toneMappingExposure = 1.12;
let escala = Math.min(devicePixelRatio, 1.75);
function ajusta() { const w = innerWidth, h = innerHeight; render.setPixelRatio(escala); render.setSize(w, h, false); camera.aspect = w / h; camera.fov = w < h ? 72 : 60; camera.updateProjectionMatrix(); }
function aplicaSombra() { render.shadowMap.enabled = S.sombra; sol.castShadow = S.sombra; cena.traverse(o => { if (o.material) for (const m of [].concat(o.material)) m.needsUpdate = true; }); }
addEventListener('resize', ajusta);

// ---- Dinheiro ----
const extrato = (t, v) => { S.extrato.unshift({ t, v }); S.extrato.length = Math.min(S.extrato.length, 20); };
function paga(v, motivo) { if (S.carteira + S.banco < v) { aviso('Falta dinheiro: ' + reais(v), 'mal'); return false; } const c = Math.min(v, S.carteira); S.carteira -= c; S.banco -= v - c; Som.dinheiro(); if (v >= 50) extrato(motivo || 'Compra', -v); return true; }
function ganha(v, motivo) { v = Math.round(v); S.carteira += v; extrato(motivo, v); aviso(`+${reais(v)} · ${motivo}`, 'bem'); Som.dinheiro(); salva(); }

// ---- História ----
const PASSOS = [
  { t: 'Procure a <b>Dona Cida</b> na padaria', l: 'padaria' }, { t: 'Compre algo e coma pela <b>Mochila</b> do celular', l: 'padaria' }, { t: 'Arrume um trampo na <b>Central de Empregos</b>', l: 'empregos' }, { t: 'Conclua seu <b>primeiro serviço</b>' },
  { t: 'Junte R$ 900 e compre um veículo na <b>Auto Maré</b>', l: 'autos' }, { t: 'Conheça o <b>Bigode</b> na oficina', l: 'oficina' }, { t: 'Junte R$ 2.500 e compre a <b>Kitnet do Morro</b>', l: 'kitnet' }, { t: 'Vença o <b>Racha da Orla</b> depois das 19h', l: 'racha' }, { t: 'O sonho: a <b>Cobertura Beira-Mar</b>', l: 'cobertura' },
];
function avanca(p) {
  if (S.passo !== p) { if (p === 6 && S.passo === 8 && S.casas.includes('cobertura')) { S.passo = 9; zap('Dona Cida', 'Da rodoviária pra cobertura! Tô chorando de orgulho aqui.'); } return; } S.passo++;
  const pula = { 4: () => S.carros.length, 6: () => S.casas.length }[S.passo]; if (pula && pula()) S.passo++;
  [() => { S.carteira += 50; aviso('Dona Cida te deu R$ 50', 'bem'); zap('Dona Cida', 'Come alguma coisa, viu? Depois passa na Central de Empregos e fala com a Márcia.'); }, () => zap('Dona Cida', 'Agora sim! Barriga cheia, cabeça boa. Vai lá na Central.'), () => zap('Márcia do RH', 'Cadastro feito! Siga a linha laranja no mapa até o ponto amarelo.'), () => zap('Tião Rodas', 'Fiquei sabendo que você tá trabalhando. Guardei uma moto pra você por R$ 900!'), () => zap('Bigode', 'Belo veículo. Cola na oficina, na Rua Jangada, que a gente conversa.'), () => zap('Dona Cida', 'Dormir em banco de praça não dá, né? Tem uma kitnet no pé do morro.'), () => zap('Nanda Turbo', 'Agora que você é da vila: racha na orla, depois das sete. Vem se tiver coragem.'), () => zap('Nanda Turbo', 'Respeito. Quem corre assim merece morar de frente pro mar.')][p]?.(); salva();
}
const cron = s => `${Math.floor(s / 60)}:${String(Math.max(0, Math.floor(s % 60))).padStart(2, '0')}`;
function objetivo() { if (trab) return trab.txt + (trab.prazo ? ` · <b>${cron(trab.prazo)}</b>` : ''); if (gps) return 'GPS: <b>' + esc(gps.nome) + '</b>'; return PASSOS[S.passo]?.t || ''; }
function destino() { if (trab) return trab.alvo; if (gps) return gps; const p = PASSOS[S.passo]; return p?.l ? lugar(p.l) : null; }

// ---- Serviços ----
const EMPREGOS = {
  entregador: { nome: 'Entregador', desc: 'Moto emprestada. Chegue no prazo e ganhe gorjeta.', paga: 'R$ 90 a 220', veic: ['moto', '#d63a2c'] },
  taxista: { nome: 'Taxista', desc: 'Leve passageiros e ouça as histórias.', paga: 'R$ 100 a 240', veic: ['taxi', '#f7c52b'] },
  gari: { nome: 'Gari', desc: 'A pé. Recolha 6 sacos pelo quarteirão.', paga: 'R$ 180' },
  policial: { nome: 'Policial', desc: 'Persiga suspeitos de viatura. Pede 5 serviços feitos.', paga: 'R$ 320', veic: ['policia', '#f4f4f2'], min: 5 },
  racha: { nome: 'Racha da Orla', oculto: true },
};
function endereco(min, max) { for (let k = 0; k < 60; k++) { const i = Math.floor(rnd(6)), j = Math.floor(rnd(6)), s = sorteia([-1, 1]), v = Math.random() < .5, p = { x: bloco(i) + (v ? s * 21.8 : rnd(-9, 9)), z: bloco(j) + (v ? rnd(-9, 9) : s * 21.8) }; const d = dist2(p, J); if (d > min && d < max) return { ...p, nome: nomeRua(p.x, p.z) + ', ' + Math.floor(rnd(10, 990)) }; } return { x: bloco(3) + 21.8, z: bloco(3), nome: 'Praça' }; }
function traz(tipo, cor, meu) { // estaciona na rua mais próxima
  let m; const testa = (x, z, h) => { const d = Math.hypot(x - J.x, z - J.z); if (d > 3.5 && (!m || d < m.d) && !carros.some(c => Math.hypot(c.x - x, c.z - z) < 4.5)) m = { x, z, h, d }; };
  for (let i = 0; i < 6; i++) for (let j = 0; j < 6; j++) for (const s of [-1, 1]) for (const o of [-14, -7, 0, 7, 14]) { testa(bloco(i) + o, bloco(j) + s * 24.6, s > 0 ? Math.PI / 2 : -Math.PI / 2); testa(bloco(i) + s * 24.6, bloco(j) + o, s > 0 ? 0 : Math.PI); }
  const c = novoCarro(tipo, cor, m.x, m.z, m.h); if (meu !== undefined) c.meu = meu; return c;
}
const sacoGeo = new Molde().add(BOLA, '#23262b', { y: .3, sx: .34, sy: .32, sz: .3 }).add(CIL, '#23262b', { y: .62, sx: .07, sy: .14, sz: .07 }).geo();
function comeca(id) {
  const e = EMPREGOS[id]; trab = { id, txt: '', alvo: null, feitos: 0 }; gps = null; avanca(2);
  if (e.veic) { trab.veic = traz(...e.veic); trab.veic.servico = true; }
  aviso('Expediente: ' + e.nome, 'bem'); proximaTarefa();
}
function pegaCliente() { const n = gente.filter(n => !n.fixo && n.modo === 'anda' && !n.falando).sort((a, b) => dist2(b, J) - dist2(a, J))[0]; const p = endereco(50, 170); n.passageiro = 'espera'; n.x = p.x; n.z = p.z; n.vel = 0; return n; }
function proximaTarefa() {
  const t = trab, id = t.id; t.prazo = 0;
  if (id === 'entregador') { const l = lugar(sorteia(['lanche', 'padaria'])); t.fase = 'coleta'; t.alvo = l; t.txt = `Retire o pedido: <b>${l.nome}</b>`; }
  if (id === 'taxista') { t.cliente = pegaCliente(); t.fase = 'busca'; t.alvo = t.cliente; t.txt = `Busque <b>${t.cliente.nome}</b> e pare ao lado`; }
  if (id === 'gari') { const bi = limita(Math.round((J.x + 150) / 60), 0, 5), bj = limita(Math.round((J.z + 150) / 60), 0, 5); t.sacos = [0, 1, 2, 3, 4, 5].map(k => { const a = k % 4, b = (a + 1) % 4, q = rnd(.15, .85), m = new THREE.Mesh(sacoGeo, matLiso); m.castShadow = true; m.x = bloco(bi) + mistura(CANTO[a][0], CANTO[b][0], q) * 21.4; m.z = bloco(bj) + mistura(CANTO[a][1], CANTO[b][1], q) * 21.4; m.position.set(m.x, .15, m.z); m.rotation.y = rnd(6); cena.add(m); return m; }); }
  if (id === 'policial') { const c = sorteia(carros.filter(c => c.modo === 'trafego' && c.tipo !== 'taxi' && c.tipo !== 'moto')); c.fuga = true; poeNaRua(c, 60, 150); c.alvoV = 15; t.sus = c; t.alvo = c; t.acum = 0; t.prazo = 150; t.txt = `Alcance o suspeito: <b>${c.T.nome}</b>`; }
  if (id === 'racha') { t.cps = [[5, 6], [2, 6], [2, 4], [4, 4], [4, 2], [1, 2], [1, 5], [3, 6], [5, 6]].map(([i, j]) => ({ x: noX(i), z: noX(j) })); t.k = 0; t.prazo = 92; t.alvo = t.cps[0]; t.txt = `Ponto 1 de ${t.cps.length}`; }
}
function concluiu(v, m) { S.servicos++; trab.feitos++; S.rep = Math.min(100, S.rep + 1); ganha(v, m); avanca(3); salva(); }
function falhaServico(m) { if (!trab) return; aviso(m, 'mal'); if (trab.id === 'racha') return fimServico(); soltaCliente(); if (trab.sus) { trab.sus.fuga = false; trab.sus.alvoV = 10; trab.sus = null; } proximaTarefa(); }
function soltaCliente() { const n = trab?.cliente; if (!n) return; if (n.passageiro === 'dentro' && J.carro) { n.x = J.carro.x - Math.cos(J.carro.h) * 2.4; n.z = J.carro.z + Math.sin(J.carro.h) * 2.4; } n.passageiro = null; n.bi = limita(Math.round((n.x + 150) / 60), 0, 5); n.bj = limita(Math.round((n.z + 150) / 60), 0, 5); n.c = Math.floor(rnd(4)); alvoNpc(n); trab.cliente = null; }
function fimServico() { if (!trab) return; soltaCliente(); if (trab.sus) { trab.sus.fuga = false; trab.sus.alvoV = 10; } (trab.sacos || []).forEach(m => cena.remove(m)); const v = trab.veic; if (v) { v.servico = false; if (v !== J.carro) removeCarro(v); else v.emprestado = true; } if (trab.feitos) aviso(`Expediente encerrado: ${trab.feitos} concluídos`); trab = null; salva(); }
const PAPO = ['Vai pela Beira-Mar que é mais bonito.', 'Meu cunhado também era taxista. Era.', 'Essa cidade muda a gente, viu?', 'Liga o rádio aí, por favor!', 'Calma no quebra-mola, tenho problema de coluna.', 'Dizem que vão fechar o píer. Absurdo!'];
function atualizaTrab(dt) {
  const t = trab; if (!t) return; const c = J.carro, parado = !c || Math.abs(c.vel) < 2.2, d = t.alvo ? dist2(J, t.alvo) : 99;
  if (t.prazo) { t.prazo -= dt; if (t.prazo <= 0) { if (t.id === 'entregador') { t.prazo = 0; t.atraso = true; aviso('Atrasou! Sem gorjeta.', 'mal'); } else return falhaServico(t.id === 'policial' ? 'O suspeito escapou' : t.id === 'racha' ? 'Tempo esgotado' : 'Tempo esgotado'); } }
  if (t.veic && t.veic.vida <= 0) { aviso('Você destruiu o veículo da firma: −R$ 100', 'mal'); S.carteira = Math.max(0, S.carteira - 100); return fimServico(); }
  if (t.id === 'entregador' && parado) {
    if (t.fase === 'coleta' && d < 11) { t.base = 70 + (t.dist = 0); const a = endereco(80, 260); t.dist = dist2(J, a); t.fase = 'leva'; t.alvo = a; t.prazo = t.dist / 6.5 + 26; t.atraso = false; t.txt = `Entregue em <b>${a.nome}</b>`; aviso('Pedido na bolsa. Voa!'); Som.zap(); }
    else if (t.fase === 'leva' && d < 11) { const g = t.atraso ? 0 : 25 + t.prazo; concluiu(70 + t.dist * .35 + g, g ? 'Entrega com gorjeta' : 'Entrega'); proximaTarefa(); }
  }
  if (t.id === 'taxista') {
    const n = t.cliente; if (t.fase === 'busca' && c && c === t.veic && d < 10 && Math.abs(c.vel) < 1.5) { n.passageiro = 'dentro'; const a = endereco(90, 280); t.dist = dist2(J, a); t.alvo = a; t.fase = 'leva'; t.papo = tempo + 5; t.txt = `Leve ${n.nome} até <b>${a.nome}</b>`; fala(J, `${n.nome}: Boa! ${a.nome}, por favor.`); }
    else if (t.fase === 'leva') { if (tempo > t.papo && c) { t.papo = tempo + rnd(9, 16); fala(J, n.nome + ': ' + (Math.abs(c.vel) > 24 ? 'Ai, meu Deus, devagar!' : sorteia(PAPO))); } if (d < 11 && c && Math.abs(c.vel) < 1.5) { soltaCliente(); fala(n, 'Valeu, chefia!'); concluiu(80 + t.dist * .45, 'Corrida de táxi'); proximaTarefa(); } }
  }
  if (t.id === 'gari') { t.sacos = t.sacos.filter(m => { if (!c && dist2(m, J) < 1.5) { cena.remove(m); Som.soco(); return false; } return true; }); if (!t.sacos.length) { concluiu(180, 'Rua limpa'); posta('Rua limpinha! Obrigado, ' + S.nome); return fimServico(); } t.alvo = [...t.sacos].sort((a, b) => dist2(a, J) - dist2(b, J))[0]; t.txt = `Sacos restantes: <b>${t.sacos.length}</b>`; }
  if (t.id === 'policial') { if (c === t.veic && d < 12) { t.acum += dt; t.txt = `Cola nele! <b>${Math.min(100, Math.round(t.acum / 4.5 * 100))}%</b>`; if (t.acum > 4.5) { const s = t.sus; s.fuga = false; s.alvoV = 10; s.susto = 5; t.sus = null; concluiu(320, 'Suspeito detido'); proximaTarefa(); } } else t.acum = Math.max(0, t.acum - dt * .5); }
  if (t.id === 'racha' && c && d < 9) { t.k++; Som.zap(); if (t.k >= t.cps.length) { concluiu(600, 'Racha vencido'); posta(S.nome + ' voou na orla essa noite!'); const v = S.passo === 7; fimServico(); if (v) avanca(7); crime(1, 'Racha ilegal'); return; } t.alvo = t.cps[t.k]; t.txt = `Ponto ${t.k + 1} de ${t.cps.length}`; }
}

// ---- Jogador ----
function vestir() { if (J.corpo) removeGente(J.corpo); J.corpo = criaGente(S); }
function carroPerto() { let m = null, md = 3.6; for (const c of carros) { const d = dist2(c, J) - (c.T.comp - .7); if (d < md && c.modo !== 'policia' && Math.abs(c.vel) < 9) { md = d; m = c; } } return m; }
function entraOuSai() {
  if (J.preso || J.ar) return; if (J.carro) return sai(); const c = carroPerto(); if (!c) return; if (c === trab?.sus) return aviso('Use a viatura para cercar o suspeito');
  const dono = c.meu !== undefined || c.servico || c.emprestado || c.roubado; J.gesto = null;
  if (!dono) { c.roubado = true; const visto = c.modo === 'trafego' || gente.some(n => n.corpo.mesh.visible && dist2(n, c) < 17); if (c.modo === 'trafego') { const n = gente.filter(n => !n.fixo && !n.passageiro && !n.falando).sort((a, b) => dist2(b, J) - dist2(a, J))[0]; n.x = c.x + Math.cos(c.h) * 2; n.z = c.z - Math.sin(c.h) * 2; n.y = c.y; n.modo = 'foge'; n.t = 6; n.fx = c.x; n.fz = c.z; fala(n, 'Meu carro! Ladrão!'); if (c.piloto) { removeGente(c.piloto); c.piloto = null; } } if (visto) crime(1, 'Roubo de veículo'); else aviso('Ninguém viu...'); }
  c.modo = 'jogador'; c.ox = c.oz = 0; J.carro = c; cam.livre = 0; if (c.tipo !== 'moto') J.corpo.mesh.visible = false; aviso(c.T.nome);
}
function sai(forca) { const c = J.carro; if (!c) return; if (!forca && Math.abs(c.vel) > 9) return aviso('Devagar! Freie antes de sair'); J.carro = null; c.modo = 'parado'; c.vx *= .3; c.vz *= .3; J.x = c.x + Math.cos(c.h) * (c.T.raio + .8); J.z = c.z - Math.sin(c.h) * (c.T.raio + .8); colide(J, .32); J.y = altura(J.x, J.z); J.dir = c.h; J.vel = 0; J.corpo.mesh.visible = true; if (c.emprestado) setTimeout(() => { if (c !== J.carro) removeCarro(c); }, 5000); }
function pula() { if (!J.carro && !J.ar) { J.ar = 1; J.vy = 5; J.gesto = null; } }
function soca() {
  if (J.carro || J.soco > 0) return; J.soco = .38; J.gesto = null; const perto = l => l.filter(n => { const d = dist2(n, J); return d < 1.7 && Math.abs(difAng(J.dir, Math.atan2(n.x - J.x, n.z - J.z))) < 1.1; })[0], g = perto(pol.guardas), n = perto(gente.filter(n => !n.passageiro && n.modo !== 'cai'));
  if (g) { g.caido = 4; Som.soco(); crime(1.2, 'Agressão a policial'); } else if (n) { Som.soco(); n.golpes = (n.golpes || 0) + 1; S.rep = Math.max(-100, S.rep - 2); if (n.golpes > 1) { n.golpes = 0; derruba(n, Math.sin(J.dir) * 3, Math.cos(J.dir) * 3); } else fala(n, 'Ei! Qual é?!'); assusta(n.x, n.z, 11, 4); crime(.5, 'Briga de rua'); }
}
function andaJogador(dt) {
  let x = entrada.x, y = entrada.y; if (aberto()) x = y = 0; const f = Math.min(1, Math.hypot(x, y)); let alvo = 0;
  if (f > .12) { J.gesto = null; const a = cam.yaw + Math.atan2(-x, y); J.dir += difAng(J.dir, a) * Math.min(1, dt * 11); alvo = entrada.corre && S.fome > 5 ? 6.6 : f > .75 ? 3.5 : 1.7; }
  if (J.falaCom) J.dir += difAng(J.dir, Math.atan2(J.falaCom.x - J.x, J.falaCom.z - J.z)) * dt * 8; if (J.z > 219) alvo *= .6;
  J.vel = suave(J.vel, J.soco > 0 ? 0 : alvo, 9, dt); J.x += Math.sin(J.dir) * J.vel * dt; J.z += Math.cos(J.dir) * J.vel * dt; colide(J, .34);
  for (const c of carros) { const dx = J.x - c.x, dz = J.z - c.z; if (Math.abs(dx) > 5 || Math.abs(dz) > 5) continue; const s = Math.sin(c.h), o = Math.cos(c.h), fr = dx * s + dz * o, l = dx * o - dz * s, L = c.T.comp + c.T.raio, W = c.T.raio * .92; if (Math.abs(fr) < L + .3 && Math.abs(l) < W + .3) { const v = Math.hypot(c.vx, c.vz); if (v > 6 && !(J.queda > 0)) { S.vida -= v * 1.8; J.queda = 1.8; pisca(); Som.batida(.5); c.susto = 3; } if (L + .3 - Math.abs(fr) < W + .3 - Math.abs(l)) { const e = (L + .3 - Math.abs(fr)) * Math.sign(fr); J.x += s * e; J.z += o * e; } else { const e = (W + .3 - Math.abs(l)) * (Math.sign(l) || 1); J.x += o * e; J.z -= s * e; } } }
  const h = altura(J.x, J.z); if (J.ar) { J.vy -= 14 * dt; J.y += J.vy * dt; if (J.y <= h && J.vy < 0) { J.y = h; J.ar = 0; } } else J.y = suave(J.y, h, 16, dt); J.soco -= dt; J.queda = Math.max(0, (J.queda || 0) - dt); if (J.queda) J.vel = 0;
  const m = J.corpo.mesh; m.visible = true; m.position.set(J.x, J.y, J.z); m.rotation.set(0, J.dir, 0); const fa = J.corpo.fase; anima(J.corpo, J.queda > 0 ? 'cai' : J.soco > .12 ? 'soco' : J.ar ? 'pula' : J.vel > .25 ? 'anda' : J.gesto || 'parado', J.vel, dt); if (J.vel > .5 && !J.ar && Math.floor(fa / Math.PI) !== Math.floor(J.corpo.fase / Math.PI)) Som.passo(J.vel);
}
function guiaJogador(dt) {
  const c = J.carro, livre = !aberto(); let gas = livre ? entrada.gas - entrada.re : 0, v = livre ? limita(entrada.x * 1.15, -1, 1) : 0; if (c.nitro > 0) { c.nitro -= dt; fagulha(c.x - Math.sin(c.h) * 2, c.y + .4, c.z - Math.cos(c.h) * 2, '#6fd0ff', .3, 2); }
  dirige(c, gas, v, livre && entrada.freio, dt); posiciona(c, dt); if (c.lateral > 4 && Math.random() < dt * 24) { fagulha(c.x - Math.sin(c.h) * 1.4, c.y + .2, c.z - Math.cos(c.h) * 1.4, '#c9c9c9', .8, 1, true); Som.derrapa(); }
  J.x = c.x; J.z = c.z; J.y = c.y; J.dir = c.h; J.vel = 0; if (c.tipo === 'moto') { J.corpo.mesh.visible = true; sentaNaMoto(c, J.corpo, dt); } else J.corpo.mesh.visible = false;
}
function prende(entrega) {
  if (J.preso) return; J.preso = true; const multa = Math.round((120 + Math.floor(pol.nivel) * 110) * (entrega ? .5 : 1)); fechaPainel(); fimServico();
  escurece('Você foi preso', () => { sai(true); const v = Math.min(multa, S.carteira + S.banco); if (v) paga(v, 'Multa'); limpaPolicia(); for (const c of [...carros]) if (c.roubado && c.modo === 'parado') removeCarro(c); const l = lugar('delegacia'); J.x = l.x; J.z = l.z + 1.5; J.dir = 0; cam.yaw = 0; S.hora = (S.hora + 3) % 24; J.preso = false; aviso('Multa paga: ' + reais(v)); zap('Dona Cida', 'Me ligaram da delegacia... Se cuida, criatura!'); salva(); });
}
function desmaia() { if (J.preso) return; J.preso = true; fechaPainel(); fimServico(); escurece('Você apagou', () => { sai(true); const v = Math.min(80, S.carteira + S.banco); if (v) paga(v, 'Conta do hospital'); limpaPolicia(); const l = lugar('hospital'); J.x = l.x; J.z = l.z + 1.5; J.dir = 0; cam.yaw = 0; S.vida = 80; S.fome = Math.max(40, S.fome); S.sede = Math.max(40, S.sede); J.queda = 0; J.preso = false; aviso('O SAMU te trouxe. Conta: ' + reais(v)); salva(); }); }

// ---- Pesca ----
let pes = null;
function pescar() { if (!S.itens.isca) return aviso('Sem isca. Compre no Mercadinho ou na Colônia', 'mal'); da('isca', -1); zeraEntrada(); J.gesto = 'pesca'; J.dir = 0; pes = { t: 0, a: 0, z: rnd(15, 65), w: 24, v: 1 }; $('pesca').hidden = false; }
function puxa() { if (!pes) return; const p = pes.p; if (p > pes.z && p < pes.z + pes.w) { pes.a++; Som.toque(); if (pes.a >= 3) { da('peixe'); aviso('Fisgou! Peixe na mochila', 'bem'); return fimPesca(); } pes.w -= 5; pes.v += .35; pes.z = rnd(8, 92 - pes.w); } else { aviso('Escapou...', 'mal'); fimPesca(); } }
function fimPesca() { pes = null; $('pesca').hidden = true; J.gesto = null; salva(); }
$('fisga').addEventListener('pointerdown', puxa);

// ---- Ação do contexto ----
function achaAcao() {
  if (J.carro || J.preso || J.ar || aberto()) return null; const g = gente.filter(n => !n.passageiro && n.modo !== 'cai' && n.modo !== 'foge').map(n => [dist2(n, J), n]).sort((a, b) => a[0] - b[0])[0];
  const l = LUGARES.find(l => Math.hypot(l.x - J.x, l.z - J.z) < 2.3); if (l) return { t: l.nome, f: () => menuLugar(l) };
  if (Math.abs(J.x - PIER) < 2.6 && J.z > 246) return { t: 'Jogar a linha', f: pescar }; if (g && g[0] < 2.4) return { t: 'Falar com ' + g[1].nome, f: () => g[1].dono && dist2(lugar(g[1].dono), J) < 5 ? menuLugar(lugar(g[1].dono)) : conversa(g[1]) }; return null;
}
$('bAcao').onclick = () => { if (acao) { Som.toque(); acao.f(); } };

// ---- Entrada: toque e teclado ----
function zeraEntrada() { Object.assign(entrada, { x: 0, y: 0, gas: 0, re: 0, freio: false, corre: false }); for (const k in teclas) teclas[k] = false; dedoJ = null; $('joy').firstChild.style.transform = ''; document.querySelectorAll('.ap').forEach(e => e.classList.remove('ap')); }
let dedoJ = null, dedoC = null; const tela3d = $('jogo');
tela3d.addEventListener('pointerdown', e => {
  if (!jogando) return; Som.liga(); tela3d.setPointerCapture(e.pointerId);
  if (e.pointerType !== 'mouse' && e.clientX < innerWidth * .42 && e.clientY > innerHeight * .3 && !dedoJ) { const r = $('joy').getBoundingClientRect(), cx = r.left + r.width / 2, cy = r.top + r.height / 2, perto = Math.hypot(e.clientX - cx, e.clientY - cy) < 95; dedoJ = { id: e.pointerId, x: perto ? cx : e.clientX, y: perto ? cy : e.clientY }; moveJoy(e); } else dedoC = { id: e.pointerId, x: e.clientX, y: e.clientY };
});
function moveJoy(e) { let dx = (e.clientX - dedoJ.x) / 46, dy = (e.clientY - dedoJ.y) / 46; const d = Math.hypot(dx, dy); if (d > 1) { dx /= d; dy /= d; } entrada.x = dx; entrada.y = -dy; $('joy').firstChild.style.transform = `translate(${dx * 36}px,${dy * 36}px)`; }
tela3d.addEventListener('pointermove', e => { if (dedoJ?.id === e.pointerId) moveJoy(e); else if (dedoC?.id === e.pointerId) { const k = .0062 * S.sens; cam.yaw -= (e.clientX - dedoC.x) * k; cam.pitch = limita(cam.pitch + (e.clientY - dedoC.y) * k * .7, -.25, 1.15); dedoC.x = e.clientX; dedoC.y = e.clientY; cam.livre = 1.6; } });
const solta = e => { if (dedoJ?.id === e.pointerId) { dedoJ = null; entrada.x = entrada.y = 0; $('joy').firstChild.style.transform = ''; } if (dedoC?.id === e.pointerId) dedoC = null; };
for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) tela3d.addEventListener(t, solta);
const APERTA = { gas: v => entrada.gas = +v, re: v => entrada.re = +v, freiomao: v => entrada.freio = v, corre: v => entrada.corre = v, soco: v => v && soca(), pulo: v => v && pula(), entra: v => v && entraOuSai(), buzina: v => { if (v) { Som.buzina(); for (const n of gente) if (!n.fixo && n.modo === 'anda' && dist2(n, J) < 7) { n.modo = 'foge'; n.t = 1.2; n.fx = J.x; n.fz = J.z; } } }, radio: v => { if (v) { J.radio = J.radio >= 2 ? -1 : J.radio + 1; } } };
document.querySelectorAll('.btns button').forEach(b => { const f = APERTA[b.dataset.t]; b.addEventListener('pointerdown', e => { e.preventDefault(); Som.liga(); b.setPointerCapture(e.pointerId); b.classList.add('ap'); f(true); }); const s = () => { if (b.classList.contains('ap')) { b.classList.remove('ap'); f(false); } }; for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) b.addEventListener(t, s); });
$('bCel').onclick = () => celular(); $('mini').onclick = () => appMapa(); $('bGesto').onclick = () => gestos();
addEventListener('contextmenu', e => e.preventDefault()); document.addEventListener('gesturestart', e => e.preventDefault());
const KJ = { KeyW: 1, ArrowUp: 1, KeyS: 1, ArrowDown: 1, KeyA: 1, ArrowLeft: 1, KeyD: 1, ArrowRight: 1, ShiftLeft: 1, Space: 1 };
function doTeclado() { const t = (a, b) => (teclas[a] || teclas[b] ? 1 : 0), x = t('KeyD', 'ArrowRight') - t('KeyA', 'ArrowLeft'), y = t('KeyW', 'ArrowUp') - t('KeyS', 'ArrowDown'); entrada.x = x; entrada.y = y; entrada.gas = J.carro ? t('KeyW', 'ArrowUp') : 0; entrada.re = J.carro ? t('KeyS', 'ArrowDown') : 0; entrada.corre = !!teclas.ShiftLeft; entrada.freio = !!teclas.Space; }
addEventListener('keydown', e => { if (!jogando || e.target.tagName === 'INPUT') return; if (e.code === 'Escape') return fechaPainel(); if (pes && e.code === 'Space') { e.preventDefault(); return e.repeat || puxa(); } if (aberto()) return; if (KJ[e.code]) { e.preventDefault(); teclas[e.code] = true; doTeclado(); if (e.code === 'Space' && !e.repeat && !J.carro) pula(); } if (e.repeat) return; ({ KeyF: entraOuSai, KeyE: () => acao?.f(), KeyP: celular, KeyM: appMapa, KeyQ: soca, KeyG: gestos, KeyR: () => APERTA.radio(true), KeyH: () => APERTA.buzina(true) }[e.code] || (() => {}))(); });
addEventListener('keyup', e => { if (KJ[e.code] && teclas[e.code]) { teclas[e.code] = false; doTeclado(); } });
addEventListener('blur', zeraEntrada); document.addEventListener('visibilitychange', () => { Som.pausa(document.hidden); if (document.hidden) { zeraEntrada(); guardaLugar(); } });

// ---- Câmera ----
function atualizaCamera(dt) {
  const c = J.carro; cam.livre -= dt; let d = c ? (c.tipo === 'moto' ? 5 : c.tipo === 'van' ? 8 : 6.6) + Math.abs(c.vel) * .06 : 4.2, h = c ? 1.7 : 1.62;
  if (c && cam.livre < 0 && Math.abs(c.vel) > 1.5) { cam.yaw += difAng(cam.yaw, c.vel < -2 ? c.h + Math.PI : c.h) * Math.min(1, dt * 3.4); cam.pitch = suave(cam.pitch, .2, 1.5, dt); } else if (!c && cam.livre < 0 && J.vel > 1) cam.yaw += limita(difAng(cam.yaw, J.dir), -1.2, 1.2) * dt * .9;
  cam.dist = suave(cam.dist, d, 4, dt); const cp = Math.cos(cam.pitch), sx = -Math.sin(cam.yaw) * cp, sz = -Math.cos(cam.yaw) * cp, sy = Math.sin(cam.pitch), ox = c ? 0 : -Math.cos(cam.yaw) * .38, oz = c ? 0 : Math.sin(cam.yaw) * .38, bx = J.x + ox, bz = J.z + oz, by = J.y + h;
  let L = .4; while (L < cam.dist) { const x = bx + sx * L, y = by + sy * L, z = bz + sz * L; if (dentroDeParede(x, y, z) || y < altura(x, z) + .25) break; L += .2; } L = Math.max(.5, L - .2); cam.L = L < (cam.L || 9) ? L : suave(cam.L, L, 5, dt); treme = Math.max(0, treme - dt * 1.2);
  camera.position.set(bx + sx * cam.L + rnd(-treme, treme) * .4, Math.max(by + sy * cam.L, altura(bx + sx * cam.L, bz + sz * cam.L) + .2) + rnd(-treme, treme) * .4, bz + sz * cam.L); camera.lookAt(bx - sx * 6, by - sy * 6, bz - sz * 6);
}
const farol = new THREE.SpotLight('#fff0cc', 0, 48, .55, .6, 1.1); cena.add(farol, farol.target);
const sinalAlvo = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 1, 24, 1, true).translate(0, .5, 0), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { c: { value: new THREE.Color('#ffd23c') } }, vertexShader: 'varying float a;void main(){a=position.y;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'varying float a;uniform vec3 c;void main(){gl_FragColor=vec4(c,(1.-a)*.65);\n#include <colorspace_fragment>\n}' })); cena.add(sinalAlvo);
let aneis;
function criaAneis() { const g = new THREE.TorusGeometry(.95, .06, 6, 28); g.rotateX(Math.PI / 2); aneis = new THREE.InstancedMesh(g, new THREE.MeshBasicMaterial({ color: '#ffd23c' }), LUGARES.length); const o = new THREE.Object3D(); LUGARES.forEach((l, i) => { o.position.set(l.x, altura(l.x, l.z) + .08, l.z); o.updateMatrix(); aneis.setMatrixAt(i, o.matrix); }); aneis.frustumCulled = false; cena.add(aneis); }

// ---- Vida da cidade ----
let proxEvento = 25; const EVENTOS = [() => posta(sorteia(['Pôr do sol na orla tá um absurdo hoje.', 'Alguém sabe se o Burgão do Zé entrega no morro?', 'Trânsito parado na Av. Central. De novo.', 'Pelada na praia agora, falta um!', 'Quem deixou uma Kombinada na frente da minha garagem?', 'Dona Cida, faz aquele pão de queijo amanhã!'])), () => { const n = gente.filter(n => !n.fixo && n.modo === 'anda' && dist2(n, J) < 22); if (n.length > 1) { fala(n[0], sorteia(['E aí, sumido!', 'Viu o jogo ontem?', 'Bora tomar um café?', 'Que calor, hein?'])); setTimeout(() => fala(n[1], sorteia(['Opa, bora!', 'Nem me fala...', 'Tô atrasado, depois te ligo!', 'Rapaz, te conto depois.'])), 1800); } }, () => { const a = Object.entries(S.amigos).filter(e => e[1] >= 3); if (a.length) zap(sorteia(a)[0], sorteia(['Tá por onde? Tô na praça.', 'Bora pescar no píer qualquer dia!', 'Cuidado aí que tem polícia na Av. Central.'])); }];
function vive(dt) {
  S.hora += dt / 60; if (S.hora >= 24) { S.hora -= 24; S.dia++; posta('Bom dia, Vila Maré! Dia ' + S.dia + ' começando.'); } const e = J.vel > 5 ? 1.7 : 1; S.fome = Math.max(0, S.fome - .06 * e * dt); S.sede = Math.max(0, S.sede - .08 * e * dt);
  if (!S.fome || !S.sede) S.vida -= .7 * dt; else if (S.vida > 0 && S.fome > 40 && S.sede > 40) S.vida = Math.min(100, S.vida + .25 * dt); if (S.vida <= 0) { S.vida = 0; desmaia(); }
  if (tempo > proxEvento) { proxEvento = tempo + rnd(9, 22); sorteia(EVENTOS)(); } if (gps && dist2(J, gps) < 7) { gps = null; aviso('Você chegou'); }
  for (const c of [...carros]) if (c.roubado && c !== J.carro && dist2(c, J) > 160) removeCarro(c);
}
function guardaLugar() { if (jogando) { S.x = J.x; S.z = J.z; salva(); } }

// ---- Laço principal ----
let ant = 0, somaT = 0, nQ = 0, falhas = 0;
function laco(t) {
  requestAnimationFrame(laco); const real = (t - ant) / 1000; ant = t; if (real <= 0 || real > 1) return; const dt = Math.min(real, .05); quadro++; somaT += real; nQ++;
  if (somaT > 2.5) { const q = nQ / somaT; somaT = nQ = 0; if (jogando && q < 36) { if (escala > .85) { escala = Math.max(.8, escala - .25); ajusta(); } else if (S.sombra && ++falhas > 1) { S.sombra = false; aplicaSombra(); } } }
  passoJogo(dt); render.render(cena, camera);
}
function passoJogo(dt) {
  tempo += dt; atualizaCeu(dt, _v.set(J.x, J.y, J.z)); atualizaGente(dt); atualizaCarros(dt); atualizaBola(dt); atualizaFag(dt);
  if (jogando) {
    if (J.carro) guiaJogador(dt); else andaJogador(dt); atualizaPolicia(dt); atualizaTrab(dt); vive(dt); atualizaCamera(dt); if (pes) { pes.t += dt * pes.v; pes.p = 50 + Math.sin(pes.t * 2.6) * 48; const b = $('pesca').querySelector('.barra'); b.children[0].style.left = pes.z + '%'; b.children[0].style.width = pes.w + '%'; b.children[1].style.left = pes.p + '%'; }
    if (quadro % 8 === 0) { acao = achaAcao(); muda('ac', acao?.t || '', v => { $('bAcao').hidden = !v; $('bAcao').textContent = v; }); muda('en', !!carroPerto(), v => $('bEntra').hidden = !v); hud(); } if (quadro % 3 === 0) miniMapa(); if (quadro % 600 === 0) guardaLugar(); Som.quadro(dt); rotulos();
  } else if (cenaIntro === 'titulo') { const a = tempo * .05; camera.position.set(-20 + Math.sin(a) * 40, 13 + Math.sin(a * 1.7) * 2, 236); camera.lookAt(-10 + Math.sin(a) * 20, 14, 150); }
  else { J.corpo.mesh.position.set(J.x, J.y, J.z); J.corpo.mesh.rotation.y = J.dir; anima(J.corpo, 'acena', 0, dt); const r = innerWidth < innerHeight; const l = r ? 4.6 : 3.6; camera.position.set(J.x, J.y + (r ? 1 : 1.35), J.z + l); camera.lookAt(J.x + (r ? 0 : .95), J.y + (r ? .15 : 1.05), J.z); }
  const al = jogando && destino(); sinalAlvo.visible = !!al; if (al) { const g = trab?.id === 'racha' ? 5 : 1.5; sinalAlvo.position.set(al.x, altura(al.x, al.z), al.z); sinalAlvo.scale.set(g, 14 + dist2(J, al) * .12, g); }
  aneis.visible = jogando; const c = J.carro; farol.intensity = c && noite > .25 ? 90 : 0; if (c) { const s = Math.sin(c.h), o = Math.cos(c.h); farol.position.set(c.x + s * 1.6, c.y + 1, c.z + o * 1.6); farol.target.position.set(c.x + s * 14, c.y, c.z + o * 14); }
}

// ---- Criação do personagem e início ----
function criador(loja) {
  jogando = false; cenaIntro = 'criar'; $('hud').hidden = true; $('inicio').hidden = true; $('criar').hidden = false; $('rotulos').innerHTML = ''; rot.clear(); const antes = { x: J.x, z: J.z }; J.x = 20; J.z = 193; J.y = altura(20, 193); J.dir = 0; const salvaHora = S.hora; if (!loja) S.hora = 17.2;
  $('nome').value = S.nome; $('nome').disabled = !!loja; $('bPronto').textContent = loja ? 'Vestir' : 'Desembarcar';
  const pinta = () => {
    vestir(); $('opcoes').innerHTML = [['Pele', 'pele', PELES], ['Cabelo', 'cabelo', CORTES], ['Cor do cabelo', 'corCabelo', CORES_CABELO], ['Camisa', 'camisa', CAMISAS], ['Calça', 'calca', CALCAS]].map(([t, k, l]) => `<span>${t}<div>${l.map((v, i) => `<button data-k="${k}" data-i="${i}" aria-label="${t} ${i + 1}" class="${v[0] === '#' ? 'cor' : 'txt'} ${S[k] === i ? 'sel' : ''}" ${v[0] === '#' ? `style="background:${v}"` : ''}>${v[0] === '#' ? '' : v}</button>`).join('')}</div></span>`).join('');
  }; pinta(); $('opcoes').onclick = e => { const b = e.target.closest('button'); if (b) { S[b.dataset.k] = +b.dataset.i; Som.toque(); pinta(); } };
  $('bPronto').onclick = () => { S.nome = $('nome').value.trim() || S.nome || 'Léo Martins'; $('nome').blur(); $('criar').hidden = true; Som.liga(); if (loja) { J.x = antes.x; J.z = antes.z; S.hora = salvaHora; return entraNoJogo(); } S.hora = 16.6; const l = lugar('rodoviaria'); J.x = l.x; J.z = l.z + 1; J.dir = 0; cam.yaw = 0; escurece('Rodoviária de Vila Maré, fim de tarde', () => { entraNoJogo(); setTimeout(() => zap('Dona Cida', `Oi, ${S.nome.split(' ')[0]}! Sou amiga da sua mãe. Passa na padaria, é na quadra do lado!`), 2600); }); };
}
function entraNoJogo() { $('inicio').hidden = $('criar').hidden = true; $('hud').hidden = false; jogando = true; J.y = altura(J.x, J.z); J.gesto = null; cam.L = 4; _hud = {}; if (!J.corpo) vestir(); aplicaSombra(); salva(); }
function inicia(dado) {
  const d = temSalvo(dado?.S) ? dado.S : carrega(); if (d) S = { ...novoEstado(), ...d };
  montaCidade(); desenhaBase(); criaAneis(); J.x = 0; J.z = 160; povoa(); criaBola(); criaTransito(); J.x = -10; J.z = 190; J.corpo = null; aplicaSombra(); ajusta(); const horaS = S.hora; S.hora = 17.4;
  if (!S.posts.length) { posta('Mais um ônibus chegando na rodoviária. Quem será?'); posta('Maré boa pra peixe hoje, hein!', 'Seu Marujo'); }
  $('bJogar').disabled = false; $('bJogar').textContent = d ? 'Continuar como ' + S.nome : 'Começar a vida'; $('bNovo').hidden = !d;
  $('bJogar').onclick = () => { Som.liga(); if (!d) return criador(); S.hora = horaS; J.x = S.x; J.z = S.z; colide(J, .4); vestir(); cam.yaw = 0; entraNoJogo(); };
  let certeza = false; $('bNovo').onclick = () => { if (!certeza) { certeza = true; $('bNovo').textContent = 'Apagar ' + S.nome + ' e recomeçar?'; return; } Som.liga(); S = novoEstado(); posta('Mais um ônibus chegando na rodoviária. Quem será?'); criador(); };
  requestAnimationFrame(t => { ant = t; laco(t); }); document.fonts?.load('40px "Bowlby One"').then(() => LUGARES.forEach(l => { if (l.placa) { l.placa.material.map = texto(l.nome, l.cor); l.placa.material.needsUpdate = true; } })).catch(() => {});
}
const hot = window.claude?.hot; hot?.snapshot?.(() => { guardaLugar(); return { S }; });
if (hot?.ready) hot.ready(inicia); else inicia(hot?.data);

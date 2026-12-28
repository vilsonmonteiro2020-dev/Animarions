// Tela: HUD, mapa, celular, menus dos lugares, balões e avisos.
const IC = {
  x: 'M6 6l12 12M18 6L6 18', soco: 'M5 11V8a2 2 0 014 0V6.500a2 2 0 014 0V7a2 2 0 014 0v2a2 2 0 013 1.700V14a6 6 0 01-6 6h-3a6 6 0 01-6-6v-3zM9 8v4M13 7v5M17 9v3', pulo: 'M12 20V5M5 11l7-7 7 7', corre: 'M13.500 4.500h.01M7 11l4-3 4 2 2 3h3M11 8l-1 6 4 2v5M10 14l-2 4H4',
  entra: 'M4 16v-3l2-6h12l2 6v3M3 13h18M5 16v3M19 16v3M7.500 13h.01M16.500 13h.01', gas: 'M12 20V5M5 12l7-7 7 7', re: 'M12 4v15M5 12l7 7 7-7', freiomao: 'M12 3a9 9 0 100 18 9 9 0 000-18zM12 8v5M12 16v.01', buzina: 'M4 10v4h4l7 4V6l-7 4zM19 9a5 5 0 010 6', radio: 'M9 18V6l11-2v12M9 18a2.500 2.500 0 11-5 0 2.500 2.500 0 015 0zM20 16a2.500 2.500 0 11-5 0 2.500 2.500 0 015 0z',
  gesto: 'M12 8a3 3 0 100-6 3 3 0 000 6zM4 6l4 5h8l4-5M9 11v10M15 11v10', cel: 'M7 2h10a1 1 0 011 1v18a1 1 0 01-1 1H7a1 1 0 01-1-1V3a1 1 0 011-1zM11 18.500h2', estrela: 'M12 3l2.700 5.800 6.300.8-4.600 4.300 1.200 6.200L12 17l-5.600 3.100 1.200-6.200L3 9.600l6.300-.8z',
  mapa: 'M9 4L3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14', trab: 'M4 8h16v11H4zM9 8V5h6v3M4 13h16', banco: 'M3 9l9-5 9 5zM5 9v8M10 9v8M14 9v8M19 9v8M3 20h18', chave: 'M8 12a4 4 0 100-8 4 4 0 000 8zM11 11l9 9M17 17l2-2', zap: 'M4 5h16v11H10l-5 4v-4H4z', mochila: 'M6 9a6 6 0 0112 0v11H6zM9 14h6v6M10 5V3h4v2', feed: 'M5 6h14M5 12h14M5 18h9', rg: 'M3 5h18v14H3zM9 12a2 2 0 100-4 2 2 0 000 4zM6 16c.500-3 5.500-3 6 0M15 10h3M15 14h3', ajuste: 'M4 7h10M18 7h2M4 17h2M10 17h10M16 5v4M8 15v4',
};
const ico = n => `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${IC[n]}"/></svg>`;
document.querySelectorAll('.btns button').forEach(b => b.innerHTML = ico(b.dataset.t)); $('bGesto').innerHTML = ico('gesto'); $('bCel').innerHTML = ico('cel'); $('fecha').innerHTML = ico('x');
$('estrelas').innerHTML = [1, 2, 3, 4, 5].map(() => `<i>${ico('estrela')}</i>`).join('');

function aviso(t, tipo = '') { const d = document.createElement('div'); d.className = tipo; d.textContent = t; const a = $('avisos'); a.append(d); while (a.children.length > 3) a.firstChild.remove(); setTimeout(() => d.remove(), 3800); if (tipo === 'mal') Som.erro(); }
let _p; function pisca() { $('dano').style.opacity = 1; clearTimeout(_p); _p = setTimeout(() => $('dano').style.opacity = 0, 160); }
const horaTxt = () => String(Math.floor(S.hora)).padStart(2, '0') + ':' + String(Math.floor(S.hora % 1 * 60)).padStart(2, '0');
function zap(de, txt) { S.zap.unshift({ de, txt, h: horaTxt() }); S.zap.length = Math.min(S.zap.length, 30); $('bCel').classList.add('novo'); aviso('Mensagem de ' + de); Som.zap(); }
function posta(txt, quem) { S.posts.unshift({ de: quem || sorteia(NOMES), txt, h: horaTxt() }); S.posts.length = Math.min(S.posts.length, 30); }
let trocando = false;
function escurece(t, meio) { if (trocando) return void setTimeout(escurece, 300, t, meio); trocando = true; const e = $('tela-preta'); e.firstChild.textContent = t; e.classList.add('on'); setTimeout(() => { meio(); setTimeout(() => { e.classList.remove('on'); trocando = false; }, 1300); }, 500); }

// ---- Painel genérico: lista de botões ----
let aoFechar = null;
function abre(titulo, sub, itens, fecha) {
  zeraEntrada(); aoFechar = fecha || null; $('painel').hidden = false; $('painel').querySelector('h2').textContent = titulo; $('painel').querySelector('p').textContent = sub || '';
  const c = $('corpo'); c.innerHTML = ''; c.scrollTop = 0;
  for (const i of itens) {
    if (!i) continue; if (i.no) { c.append(i.no); continue; }
    if (i.txt) { const p = document.createElement('p'); p.textContent = i.txt; c.append(p); continue; }
    if (i.de) { const m = document.createElement('div'); m.className = 'msg'; m.innerHTML = `<b>${esc(i.de)}</b>${esc(i.msg)} <small>${esc(i.h)}</small>`; c.append(m); continue; }
    const b = document.createElement('button'); b.className = 'it'; b.disabled = !!i.off; b.innerHTML = `<span>${esc(i.t)}${i.d ? `<small>${esc(i.d)}</small>` : ''}</span>${i.v !== undefined ? `<em>${typeof i.v === 'number' ? reais(i.v) : esc(i.v)}</em>` : ''}`; b.onclick = () => { Som.toque(); i.f && i.f(); }; c.append(b);
  }
}
function fechaPainel() { if ($('painel').hidden) return; $('painel').hidden = true; const f = aoFechar; aoFechar = null; if (f) f(); }
$('fecha').onclick = fechaPainel; const aberto = () => !$('painel').hidden || !$('pesca').hidden || trocando;

// ---- Mapa ----
const ESC_M = 1.6, baseMapa = document.createElement('canvas'); baseMapa.width = 420 * ESC_M; baseMapa.height = 560 * ESC_M;
const mx = x => (x + 210) * ESC_M, mz = z => (z + 295) * ESC_M;
function desenhaBase() {
  const g = baseMapa.getContext('2d'), R = (x0, z0, x1, z1, c) => { g.fillStyle = c; g.fillRect(mx(x0), mz(z0), (x1 - x0) * ESC_M, (z1 - z0) * ESC_M); };
  R(-210, -295, 210, 265, '#8cae68'); R(-210, 187, 210, 205, '#d8cfbd'); R(-210, 205, 210, 224, '#f0d9a3'); R(-210, 224, 210, 265, '#2f9fae'); R(-187, -187, 187, 187, '#59636a');
  for (let i = 0; i < 6; i++) for (let j = 0; j < 6; j++) R(bloco(i) - 23, bloco(j) - 23, bloco(i) + 23, bloco(j) + 23, PLANTA[j][i] === 'p' ? '#7cb052' : '#e4dcca');
  for (let i = 0; i < 7; i++) R(noX(i) - 3.5, -284, noX(i) + 3.5, -187, '#7b8186'); const v = new Set(); for (const l of malha.values()) for (const s of l) if (!v.has(s)) { v.add(s); R(s.x0, s.z0, s.x1, s.z1, s.z1 < -190 ? '#c98a66' : '#bdb19b'); } R(PIER - 2.5, 196, PIER + 2.5, 255, '#8a5f3a');
}
function rota(a, b) { // caminho pelas ruas até o destino
  if (!b) return []; const prende = p => { const i = limita(Math.round((p.x + 180) / 60), 0, 6), j = limita(Math.round((p.z + 180) / 60), 0, 6), z = limita(p.z, -180, 180), x = limita(p.x, -180, 180); return Math.abs(p.x - noX(i)) < Math.abs(p.z - noX(j)) ? { v: 1, x: noX(i), z } : { v: 0, x, z: noX(j) }; };
  const p = prende(a), q = prende(b), l = [a, p]; if (p.v && !q.v) l.push({ x: p.x, z: q.z }); else if (!p.v && q.v) l.push({ x: q.x, z: p.z });
  else if (p.v && q.v && p.x !== q.x) { const z = noX(limita(Math.round((q.z + 180) / 60), 0, 6)); l.push({ x: p.x, z }, { x: q.x, z }); } else if (!p.v && !q.v && p.z !== q.z) { const x = noX(limita(Math.round((q.x + 180) / 60), 0, 6)); l.push({ x, z: p.z }, { x, z: q.z }); }
  l.push(q, b); return l;
}
function camada(g, k) { // marcadores em coordenadas do mapa-base; k compensa a escala
  const pt = (x, z, r, c, borda = '#fff') => { g.beginPath(); g.arc(mx(x), mz(z), r * k, 0, TAU); g.fillStyle = c; g.fill(); g.lineWidth = 1.6 * k; g.strokeStyle = borda; g.stroke(); }, al = destino();
  if (al) { g.beginPath(); rota(J, al).forEach((p, i) => i ? g.lineTo(mx(p.x), mz(p.z)) : g.moveTo(mx(p.x), mz(p.z))); g.lineWidth = 5 * k; g.lineJoin = 'round'; g.strokeStyle = '#ff5238'; g.stroke(); }
  for (const l of LUGARES) pt(l.x, l.z, 4.2, l.cor); for (const c of carros) { if (c.meu !== undefined && c !== J.carro) pt(c.x, c.z, 5, '#fff', '#06343a'); if (c.modo === 'policia') pt(c.x, c.z, 5, Math.floor(tempo * 5) % 2 ? '#e22' : '#26f'); }
  if (al) pt(al.x, al.z, 7, '#ffd23c', '#06343a');
}
function seta(g, r) { g.beginPath(); g.moveTo(0, -r); g.lineTo(r * .72, r * .8); g.lineTo(0, r * .4); g.lineTo(-r * .72, r * .8); g.closePath(); g.fillStyle = '#fff'; g.fill(); g.lineWidth = r * .22; g.strokeStyle = '#06343a'; g.stroke(); }
function miniMapa() {
  const c = $('mapa'), g = c.getContext('2d'), z = J.carro ? 1.15 : 1.75, a = Math.PI + cam.yaw, al = destino(); g.setTransform(1, 0, 0, 1, 0, 0); g.fillStyle = '#6b9a6a'; g.fillRect(0, 0, 260, 260); g.save(); g.translate(130, 130); g.rotate(a); g.scale(z, z); g.translate(-mx(J.x), -mz(J.z)); g.drawImage(baseMapa, 0, 0); camada(g, 2.1 / z); g.restore();
  if (al) { const dx = (al.x - J.x) * ESC_M * z, dz = (al.z - J.z) * ESC_M * z, X = dx * Math.cos(a) - dz * Math.sin(a), Y = dx * Math.sin(a) + dz * Math.cos(a), d = Math.hypot(X, Y); if (d > 112) { g.beginPath(); g.arc(130 + X / d * 112, 130 + Y / d * 112, 11, 0, TAU); g.fillStyle = '#ffd23c'; g.fill(); g.lineWidth = 3; g.strokeStyle = '#06343a'; g.stroke(); } }
  g.save(); g.translate(130, 130); g.rotate(a + Math.PI - (J.carro ? J.carro.h : J.dir)); seta(g, 17); g.restore();
}

// ---- Celular ----
function celular() {
  $('bCel').classList.remove('novo'); const d = document.createElement('div'); d.className = 'apps';
  for (const [n, i, c, f] of [['Mapa', 'mapa', '#168a5b', appMapa], ['Zap', 'zap', '#1fa855', appZap], ['Trampo', 'trab', '#e0662a', () => menuEmpregos(false)], ['Mochila', 'mochila', '#8a5a34', appMochila], ['Garagem', 'chave', '#334e5c', appGaragem], ['Banco', 'banco', '#1f7a72', () => menuBanco(false)], ['Fofoca', 'feed', '#c23a72', appFofoca], ['Identidade', 'rg', '#2656a6', appRg], ['Ajustes', 'ajuste', '#5c6770', appAjustes]]) { const b = document.createElement('button'); b.innerHTML = `<span style="background:${c}">${ico(i)}</span>${n}`; b.onclick = () => { Som.toque(); f(); }; d.append(b); }
  abre('Celular', `${horaTxt()} · dia ${S.dia} · ${clima.chove ? 'chuva' : 'tempo bom'}`, [{ no: d }]);
}
const volta = { t: 'Voltar', f: () => celular() };
function appMapa() {
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.id = 'grande'; c.width = baseMapa.width; c.height = baseMapa.height; const pinta = () => { g.drawImage(baseMapa, 0, 0); camada(g, 2); g.save(); g.translate(mx(J.x), mz(J.z)); g.rotate(Math.PI - (J.carro ? J.carro.h : J.dir)); seta(g, 15); g.restore(); }; pinta();
  c.onclick = e => { const r = c.getBoundingClientRect(); gps = { x: (e.clientX - r.left) / r.width * 420 - 210, z: (e.clientY - r.top) / r.height * 560 - 295, nome: 'Ponto marcado' }; pinta(); aviso('Ponto marcado no GPS'); };
  abre('Mapa', 'Toque no mapa ou escolha um lugar', [{ no: c }, gps && { t: 'Limpar GPS', f: () => { gps = null; appMapa(); } }, ...LUGARES.map(l => ({ t: l.nome, d: nomeRua(l.x + l.dx * 9, l.z + l.dz * 9), v: Math.round(dist2(J, l)) + ' m', f: () => { gps = l; aviso('GPS: ' + l.nome); fechaPainel(); } })), volta]);
}
const appZap = () => abre('Zap', 'Suas conversas', [...S.zap.map(z => ({ de: z.de, msg: z.txt, h: z.h })), !S.zap.length && { txt: 'Nenhuma mensagem ainda. Conheça gente na rua.' }, volta]);
const appFofoca = () => abre('Fofoca', 'O que a cidade está falando', [...S.posts.map(z => ({ de: '@' + z.de.toLowerCase().replace(/[^a-zà-ú]/g, ''), msg: z.txt, h: z.h })), volta]);
const ITENS = { agua: ['Água', 0, 40, 0], pao: ['Pão na chapa', 30, 0, 0], pf: ['Prato feito', 65, 10, 0], burgao: ['Burgão duplo', 55, -5, 0], guarana: ['Guaraná', 5, 50, 0], kit: ['Kit de primeiros socorros', 0, 0, 60], peixe: ['Peixe fresco'], isca: ['Isca'], nitro: ['Garrafa de nitro'], reparo: ['Kit de reparo'] };
const da = (i, q = 1) => { S.itens[i] = Math.max(0, (S.itens[i] || 0) + q); if (!S.itens[i]) delete S.itens[i]; };
function appMochila() {
  const l = Object.entries(S.itens); abre('Mochila', 'Toque para usar', [...l.map(([i, q]) => ({ t: ITENS[i][0], d: ITENS[i][3] !== undefined ? [ITENS[i][1] ? `Fome +${ITENS[i][1]}` : '', ITENS[i][2] ? `Sede ${ITENS[i][2] > 0 ? '+' : ''}${ITENS[i][2]}` : '', ITENS[i][3] ? `Vida +${ITENS[i][3]}` : ''].filter(Boolean).join(' · ') : i === 'peixe' ? 'Venda na Colônia de Pesca' : i === 'isca' ? 'Use na ponta do píer' : 'Use dentro de um veículo', v: 'x' + q, f: () => usa(i) })), !l.length && { txt: 'Vazia. Passe no Mercadinho ou na Padaria.' }, volta]);
}
function usa(i) {
  const [n, f, s, v] = ITENS[i]; if (v !== undefined) { da(i, -1); S.fome = limita(S.fome + f, 0, 100); S.sede = limita(S.sede + s, 0, 100); S.vida = limita(S.vida + v, 0, 100); aviso('Você usou: ' + n, 'bem'); if (f > 0) avanca(1); }
  else if (i === 'nitro' && J.carro) { da(i, -1); J.carro.nitro = 6; aviso('Nitro!', 'bem'); return fechaPainel(); } else if (i === 'reparo' && J.carro) { da(i, -1); J.carro.vida = J.carro.T.vida; aviso('Veículo consertado', 'bem'); } else return aviso(i === 'isca' || i === 'peixe' ? 'Isso se usa lá na praia' : 'Entre em um veículo primeiro');
  salva(); appMochila();
}
function appGaragem() {
  abre('Garagem', 'O manobrista traz por R$ 20', [...S.carros.map((c, k) => { const fora = carros.find(o => o.meu === k); return { t: TIPOS[c.tipo].nome, d: fora ? 'Na rua, a ' + Math.round(dist2(fora, J)) + ' m' : 'Guardado', v: 'Chamar', f: () => { if (J.carro) return aviso('Saia do veículo primeiro'); if (S.passo > 0 && !paga(20)) return; if (fora) removeCarro(fora); traz(c.tipo, c.cor, k); aviso(TIPOS[c.tipo].nome + ' chegou aqui perto', 'bem'); fechaPainel(); } }; }), !S.carros.length && { txt: 'Você ainda não tem veículo. A Auto Maré vende a partir de R$ 900.' }, volta]);
}
const titulo = () => S.rep >= 60 ? 'Lenda da vila' : S.rep >= 25 ? 'Gente boa' : S.rep >= -10 ? 'Morador' : S.rep >= -40 ? 'Encrenqueiro' : 'Terror da orla';
const appRg = () => abre(S.nome, `Passaporte nº 7 · ${titulo()}`, [{ t: 'Reputação', v: String(S.rep) }, { t: 'Serviços concluídos', v: String(S.servicos) }, { t: 'Moradia', v: S.casas.length ? lugar(S.casas.at(-1)).nome : 'Sem teto' }, { t: 'Veículos', v: String(S.carros.length) }, { t: 'Amigos', v: String(Object.values(S.amigos).filter(v => v >= 3).length) }, { t: 'Patrimônio em dinheiro', v: S.carteira + S.banco }, volta]);
function appAjustes() {
  const td = document.documentElement; abre('Ajustes', 'A partida é salva sozinha neste aparelho', [{ t: 'Som', v: S.som ? 'Ligado' : 'Desligado', f: () => { S.som = !S.som; Som.mudo(); salva(); appAjustes(); } }, { t: 'Sombras', d: 'Desligue se o jogo travar', v: S.sombra ? 'Ligadas' : 'Desligadas', f: () => { S.sombra = !S.sombra; aplicaSombra(); salva(); appAjustes(); } }, { t: 'Sensibilidade da câmera', v: { .6: 'Baixa', 1: 'Média', 1.5: 'Alta' }[S.sens], f: () => { S.sens = { .6: 1, 1: 1.5, 1.5: .6 }[S.sens]; salva(); appAjustes(); } },
    td.requestFullscreen && { t: 'Tela cheia', v: document.fullscreenElement ? 'Sair' : 'Entrar', f: async () => { try { if (document.fullscreenElement) await document.exitFullscreen(); else { await td.requestFullscreen(); await screen.orientation?.lock?.('landscape').catch(() => {}); } } catch (e) { aviso('Tela cheia não disponível aqui'); } } }, { t: 'Preso em algum lugar?', d: 'Volta para a rua mais próxima', f: () => { fechaPainel(); if (J.carro) sai(true); const i = limita(Math.round((J.x + 150) / 60), 0, 5), j = limita(Math.round((J.z + 150) / 60), 0, 5); J.x = bloco(i) + 21; J.z = bloco(j) + 21; } }, volta]);
}
function gestos() { abre('Gestos', 'Ande para parar', [['Acenar', 'acena'], ['Dançar', 'danca'], ['Sentar', 'senta'], ['Mãos para cima', 'maos'], ['Mexer no celular', 'celular'], ['Conversar', 'fala']].map(([t, g]) => ({ t, f: () => { fechaPainel(); if (J.carro) return aviso('Saia do veículo primeiro'); J.gesto = g; if (g === 'danca' || g === 'acena') gente.filter(n => dist2(n, J) < 9 && n.modo === 'anda').slice(0, 4).forEach(n => fala(n, sorteia(g === 'danca' ? ['Olha o passinho!', 'Aí sim!', 'Arrasou!', 'Vergonha alheia...'] : ['Opa!', 'E aí!', 'Tudo bom?', 'Salve!']))); } }))); }

// ---- Lugares ----
const compra = (i, p) => ({ t: ITENS[i][0], d: ITENS[i][1] ? `Fome +${ITENS[i][1]}` : ITENS[i][2] ? `Sede +${ITENS[i][2]}` : ITENS[i][3] ? `Vida +${ITENS[i][3]}` : '', v: p, f: () => { if (paga(p)) { da(i); aviso(ITENS[i][0] + ' na mochila', 'bem'); salva(); } } });
function menuBanco(fis = true) {
  const mv = (v, p) => { if (p === 'dep') { v = Math.min(v, S.carteira); S.carteira -= v; S.banco += v; } else { v = Math.min(v, S.banco); S.banco -= v; S.carteira += v; } if (v) Som.dinheiro(); salva(); menuBanco(fis); };
  abre('Banco da Vila', `Conta ${reais(S.banco)} · Carteira ${reais(S.carteira)}`, [fis ? { t: 'Depositar tudo', d: 'Dinheiro no banco não some se te assaltarem ou prenderem', f: () => mv(1e9, 'dep') } : { txt: 'Pelo celular você só consulta. Saque e depósito são na agência da Rua do Comércio.' }, fis && { t: 'Sacar', v: 100, f: () => mv(100) }, fis && { t: 'Sacar', v: 1000, f: () => mv(1000) }, ...S.extrato.slice(0, 12).map(e => ({ t: e.t, v: (e.v > 0 ? '+' : '−') + reais(Math.abs(e.v)) })), !fis && volta]);
}
function menuEmpregos(fis = true) {
  abre('Central de Empregos', trab ? 'Você está em serviço' : 'Escolha um trampo', [trab && { t: 'Encerrar expediente', d: EMPREGOS[trab.id].nome, f: () => { fimServico(); fechaPainel(); } }, !fis && !S.servicos && S.passo < 3 && { txt: 'O primeiro cadastro é feito na Central, na Rua das Redes.' }, ...Object.entries(EMPREGOS).filter(([, e]) => !e.oculto).map(([id, e]) => ({ t: e.nome, d: e.desc, v: e.paga, off: !!trab || (!fis && !S.servicos && S.passo < 3) || S.servicos < (e.min || 0), f: () => { fechaPainel(); comeca(id); } })), !fis && volta]);
}
function menuLugar(l) {
  const id = l.id; if (S.passo === 0 && id === 'padaria') { avanca(0); }
  if (id === 'padaria') return abre(l.nome, 'Dona Cida: "Senta, meu bem. Já comeu hoje?"', [compra('pao', 6), compra('pf', 22), compra('agua', 4), compra('guarana', 7)]);
  if (id === 'lanche') return abre(l.nome, 'Zé: "Burgão na mão, tristeza no chão!"', [compra('burgao', 25), compra('guarana', 7)]);
  if (id === 'mercado') return abre(l.nome, 'Aberto a noite toda', [compra('agua', 4), compra('pao', 6), compra('kit', 60), compra('reparo', 90), compra('nitro', 150), compra('isca', 5)]);
  if (id === 'empregos') return menuEmpregos(true); if (id === 'banco') return menuBanco(true);
  if (id === 'autos') return abre(l.nome, 'Tião: "Tudo revisado, confia."', ['moto', 'hatch', 'sedan', 'van', 'esportivo'].map(t => ({ t: TIPOS[t].nome, d: `Até ${Math.round(TIPOS[t].vmax * 4.4)} km/h`, v: TIPOS[t].preco, f: () => abre(TIPOS[t].nome, 'Escolha a cor', [{ no: paleta(TINTAS, cor => { if (!paga(TIPOS[t].preco, 'Compra: ' + TIPOS[t].nome)) return; S.carros.push({ tipo: t, cor }); traz(t, cor, S.carros.length - 1); aviso('É seu! Está estacionado aqui na frente', 'bem'); posta('Vi ' + S.nome + ' saindo da Auto Maré de ' + TIPOS[t].nome + ' novinho!'); avanca(4); salva(); fechaPainel(); }) }, { t: 'Voltar', f: () => menuLugar(l) }]) })));
  if (id === 'oficina') { const c = carros.filter(c => c !== J.carro && (c.meu !== undefined || c.roubado) && dist2(c, l) < 26)[0]; avanca(5); return abre(l.nome, 'Bigode: "Encosta aí que eu dou um jeito."', [!c && { txt: 'Pare seu veículo perto da oficina para consertar ou pintar.' }, c && { t: 'Consertar ' + c.T.nome, d: `Lataria ${Math.round(c.vida / c.T.vida * 100)}%`, v: 80, f: () => { if (paga(80)) { c.vida = c.T.vida; aviso('Novinho em folha', 'bem'); menuLugar(l); } } }, c && c.meu !== undefined && { t: 'Pintar', v: 150, f: () => abre('Pintura', 'R$ 150', [{ no: paleta(TINTAS, cor => { if (paga(150)) { S.carros[c.meu].cor = cor; const [x, z, h, m] = [c.x, c.z, c.h, c.meu]; removeCarro(c); novoCarro(S.carros[m].tipo, cor, x, z, h).meu = m; salva(); fechaPainel(); } }) }]) }, c && c.roubado && { t: 'Desmanche', d: 'Bigode não faz perguntas', v: Math.round((c.T.preco || 3000) * .09), f: () => { ganha(Math.round((c.T.preco || 3000) * .09), 'Peças usadas'); S.rep -= 3; removeCarro(c); fechaPainel(); } }]); }
  if (id === 'hospital') return abre(l.nome, 'Dra. Helena: "Vamos cuidar disso."', [{ t: 'Consulta completa', d: `Vida em ${Math.round(S.vida)}%`, v: 50, f: () => { if (paga(50)) { S.vida = 100; aviso('Saúde em dia', 'bem'); fechaPainel(); } } }, compra('kit', 60)]);
  if (id === 'delegacia') return abre(l.nome, 'Cabo Nunes: "Pois não, cidadão?"', [{ t: 'Doar para o fundo da comunidade', d: 'Melhora sua reputação', v: 100, f: () => { if (paga(100)) { S.rep = Math.min(100, S.rep + 6); aviso('Reputação subiu', 'bem'); } } }, { t: 'Entregar-se', d: pol.nivel ? 'Paga a multa pela metade' : 'Você está limpo', off: !pol.nivel, f: () => { fechaPainel(); prende(true); } }]);
  if (id === 'loja') return abre(l.nome, 'Fabi: "Esse look tá pedindo socorro, amor."', [{ t: 'Trocar o visual', d: 'Roupa e cabelo', v: 60, f: () => { if (paga(60)) { fechaPainel(); criador(true); } } }]);
  if (id === 'pesca') return abre(l.nome, 'Seu Marujo: "O mar dá, o mar tira."', [compra('isca', 5), { t: 'Vender peixes', d: (S.itens.peixe || 0) + ' na mochila', v: (S.itens.peixe || 0) * 38, off: !S.itens.peixe, f: () => { ganha(S.itens.peixe * 38, 'Venda de peixe'); delete S.itens.peixe; menuLugar(l); } }, { txt: 'Com isca na mochila, vá até a ponta do píer e jogue a linha.' }]);
  if (id === 'racha') { const n = S.hora > 19 || S.hora < 5; return abre(l.nome, 'Nanda: "Aqui só entra quem acelera."', [{ t: 'Correr contra o relógio', d: n ? 'Estacione aqui perto, prêmio de R$ 600' : 'Só depois das 19h', v: 'Entrada R$ 100', off: !n || !!trab, f: () => { if (!carros.some(c => (c.meu !== undefined || c.roubado) && dist2(c, l) < 30)) return aviso('Venha com um veículo seu'); if (paga(100)) { fechaPainel(); comeca('racha'); } } }]); }
  if (id === 'rodoviaria') return abre(l.nome, 'Bem-vindo a Vila Maré', [{ t: 'Ônibus para a praia', v: 5, f: () => viaja(0, 194) }, { t: 'Ônibus para o centro', v: 5, f: () => viaja(bloco(2) + 21, bloco(2) + 21) }, { t: 'Ônibus para o Morro do Mirante', v: 5, f: () => viaja(0, -275) }]);
  if (l.casa) { const tem = S.casas.includes(id); return abre(l.nome, tem ? 'Sua casa' : 'À venda', [tem ? { t: 'Dormir', d: 'Recupera a vida e avança 8 horas', f: () => { fechaPainel(); escurece('Zzz... um novo começo', () => { S.hora += 8; if (S.hora >= 24) { S.hora -= 24; S.dia++; } S.vida = 100; S.fome = Math.max(20, S.fome - 15); S.sede = Math.max(20, S.sede - 20); limpaPolicia(); salva(); }); } } : { t: 'Comprar', d: 'Dormir, recuperar a vida e renascer aqui', v: l.casa, f: () => { if (paga(l.casa, 'Compra: ' + l.nome)) { S.casas.push(id); aviso('Lar, doce lar', 'bem'); posta(S.nome + ' agora é meu vizinho!'); avanca(6); salva(); menuLugar(l); } } }]); }
}
function viaja(x, z) { if (!paga(5)) return; fechaPainel(); escurece('No balanço do ônibus', () => { J.x = x; J.z = z; S.hora = (S.hora + .3) % 24; }); }
function paleta(cores, f) { const d = document.createElement('div'); d.className = 'lin'; d.style.padding = '8px'; for (const c of cores) { const b = document.createElement('button'); b.className = 'cor'; b.style.background = c; b.setAttribute('aria-label', 'Cor ' + c); b.onclick = () => f(c); d.append(b); } return d; }

// ---- Conversa ----
function conversa(n) {
  n.falando = true; J.falaCom = n; J.gesto = 'fala'; const a = S.amigos[n.nome] || 0, mais = q => { S.amigos[n.nome] = (S.amigos[n.nome] || 0) + q; };
  const frase = t => { fala(n, t.replace('{n}', S.nome.split(' ')[0])); $('painel').querySelector('p').textContent = t.replace('{n}', S.nome.split(' ')[0]); };
  const abreFrase = pol.nivel ? 'Tão te procurando, sabia? Fala rápido.' : S.rep < -30 ? 'Ouvi falar de você... e não foi coisa boa.' : a >= 3 ? `Fala, ${S.nome.split(' ')[0]}! Bom te ver!` : clima.chove ? 'Que chuva, hein? Diga lá.' : S.hora > 19 ? 'Boa noite! Perdido por aqui?' : 'Opa, tudo certo?';
  abre(n.nome, abreFrase, [
    { t: 'Puxar assunto', f: () => { mais(.5); frase(Math.random() < .3 ? `Eu sou ${n.prof} aqui na vila. E você, faz o quê?` : sorteia(JEITOS[n.jeito])); if ((S.amigos[n.nome] || 0) === 3) { S.rep = Math.min(100, S.rep + 3); aviso(n.nome + ' agora é seu contato', 'bem'); setTimeout(() => zap(n.nome, 'Salva meu número aí! Qualquer coisa, chama.'), 2500); } } },
    { t: 'Contar uma piada', f: () => { if (Math.random() < (n.jeito === 'rabugento' ? .3 : .7)) { mais(1); frase('Hahaha! Essa foi boa demais!'); } else { mais(-.5); frase('Nossa... essa foi de doer.'); } } },
    { t: 'Pedir uma dica', f: () => frase(sorteia(['Quer grana rápida? A Central de Empregos sempre tem vaga.', 'Tem isca no Mercadinho. Peixe no píer dá uma boa grana.', 'O Racha da Orla só abre depois das sete da noite.', 'Polícia atrás? Some por umas ruas e fica quietinho.', 'Guarda o dinheiro no banco, viu? Na carteira some fácil.'])) },
    { t: 'Dar uma ajuda', v: 10, f: () => { if (S.carteira < 10) return aviso('Sem dinheiro na carteira'); S.carteira -= 10; mais(1); S.rep = Math.min(100, S.rep + 1); frase('Poxa, valeu mesmo! Deus te pague.'); } },
    { t: 'Provocar', f: () => { mais(-2); if (Math.random() < .35 && !n.fixo) { fechaPainel(); fala(n, 'Ah, é? Toma essa!'); S.vida -= 8; pisca(); Som.soco(); n.modo = 'foge'; n.t = 5; n.fx = J.x; n.fz = J.z; } else frase(sorteia(['Vai procurar o que fazer!', 'Me respeita, rapaz!', 'Tô nem aí pra você.'])); } },
  ], () => { n.falando = false; J.gesto = null; J.falaCom = null; });
}

// ---- Balões e nomes ----
const rot = new Map(), _v = new THREE.Vector3();
function fala(o, t) { o.fala = t; o.falaAte = tempo + 3.6; }
function rotulos() {
  const W = innerWidth, H = innerHeight, vis = new Set(), l = [...gente.filter(n => n.corpo.mesh.visible && dist2(n, J) < (n.falaAte > tempo ? 26 : 9)), ...pol.guardas, J].sort((a, b) => dist2(a, J) - dist2(b, J)).slice(0, 9);
  for (const n of l) {
    const f = n.falaAte > tempo ? n.fala : ''; if (n === J && !f) continue; _v.set(n.x, n.y + 2.02 + (J.carro && n === J ? .5 : 0), n.z).project(camera); if (_v.z > 1 || Math.abs(_v.x) > 1.1) continue; vis.add(n); let e = rot.get(n); if (!e) { e = document.createElement('div'); $('rotulos').append(e); rot.set(n, e); }
    const h = (f ? `<p>${esc(f)}</p>` : '') + (n === J ? '' : n.c ? 'Polícia' : `${esc(n.nome)} [${n.id}]`); if (e._h !== h) e.innerHTML = e._h = h; e.style.transform = `translate(${(_v.x * .5 + .5) * W}px,${(-_v.y * .5 + .5) * H}px) translate(-50%,-100%)`;
  }
  for (const [n, e] of rot) if (!vis.has(n)) { e.remove(); rot.delete(n); }
}
let _hud = {}; const muda = (k, v, f) => { if (_hud[k] !== v) { _hud[k] = v; f(v); } };
function hud() {
  muda('h', horaTxt(), v => $('hora').textContent = v); muda('g', S.carteira + S.banco, () => $('grana').textContent = reais(S.carteira + S.banco)); muda('r', nomeRua(J.x, J.z), v => $('rua').textContent = v);
  for (const k of ['vida', 'fome', 'sede']) muda(k, Math.round(S[k]), v => { const e = document.querySelector('#vit .' + k); e.firstChild.style.width = v + '%'; e.classList.toggle('baixa', v < 20); });
  muda('e', Math.floor(pol.nivel) + (pol.calma > 1 ? 'f' : ''), () => { [...$('estrelas').children].forEach((e, i) => e.classList.toggle('on', i < Math.floor(pol.nivel))); $('estrelas').classList.toggle('foge', pol.calma > 1); });
  const o = objetivo(); muda('o', o, v => $('obj').innerHTML = v); const c = J.carro; muda('c', !!c, v => { $('volante').hidden = !v; $('pe').hidden = v; $('veloc').hidden = !v; });
  if (c) { muda('v', Math.round(Math.abs(c.vel) * 4.4), v => $('veloc').firstChild.textContent = v); muda('rd', J.radio, v => $('veloc').lastChild.textContent = v < 0 ? 'Rádio desligado' : RADIOS[v]); }
}

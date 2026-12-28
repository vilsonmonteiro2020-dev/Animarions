// Moradores: corpo com ossos, animações, rotina de rua e conversas.
const PELES = ['#f3c9a5', '#dba577', '#b97a4e', '#8a5433', '#5c3623'];
const CORES_CABELO = ['#1d1614', '#4a2c1a', '#a8672f', '#e3bf6a', '#8f8f8f', '#d8437f'];
const CORTES = ['Curto', 'Black', 'Longo', 'Boné', 'Careca', 'Coque'];
const CAMISAS = ['#e8432e', '#1f8f8a', '#f4c534', '#f5f3ec', '#2b3f73', '#2b2b2e', '#7ab648', '#e57ba4'];
const CALCAS = ['#2d4468', '#26272b', '#c0a37a', '#6b6f3c', '#8fa9c4', '#f0ece2'];
const matGente = new THREE.MeshLambertMaterial({ vertexColors: true });
const CAPS = new THREE.CapsuleGeometry(1, 1.4, 3, 8);

function criaGente(v) {
  const m = new Molde(), pele = PELES[v.pele], cab = CORES_CABELO[v.corCabelo], cam = v.farda || CAMISAS[v.camisa], cal = v.farda ? '#20283a' : CALCAS[v.calca], curta = v.bermuda, tenis = v.farda ? '#111' : sorteia(['#f4f4f0', '#23252a', '#c23b2e']);
  // tronco
  m.add(CAPS, cam, { y: 1.2, sx: .2, sy: .15, sz: .125 }, 1).add(CAPS, cam, { y: 1.36, rz: Math.PI / 2, sx: .1, sy: .13, sz: .115 }, 1);
  m.add(CAPS, cal, { y: .95, rz: Math.PI / 2, sx: .115, sy: .07, sz: .12 }, 0).caixa(0, 1.02, 0, .35, .05, .235, v.farda ? '#111' : '#4b3524', {}, 1);
  m.add(CIL, pele, { y: 1.47, sx: .055, sy: .12, sz: .055 }, 1);
  // cabeça
  m.add(BOLA, pele, { y: 1.63, sx: .118, sy: .145, sz: .128 }, 2).add(BOLA, pele, { y: 1.62, z: .128, s: .022, sy: .03 }, 2);
  for (const s of [-1, 1]) {
    m.add(BOLA, '#fff', { x: s * .046, y: 1.65, z: .108, sx: .021, sy: .016, sz: .014 }, 2).add(BOLA, '#1a1210', { x: s * .046, y: 1.65, z: .12, s: .0105 }, 2);
    m.caixa(s * .046, 1.683, .117, .045, .009, .012, cab, {}, 2).add(BOLA, pele, { x: s * .118, y: 1.63, sx: .015, sy: .032, sz: .024 }, 2);
  }
  m.caixa(0, 1.572, .115, .055, .011, .014, '#8c3f38', {}, 2);
  const c = v.cabelo;
  if (v.quepe) m.add(CIL, '#1b2540', { y: 1.735, sx: .15, sy: .07, sz: .15 }, 2).caixa(0, 1.71, .15, .17, .015, .09, '#0c0f18', {}, 2);
  else if (c === 0) m.add(BOLA, cab, { y: 1.675, z: -.014, sx: .127, sy: .122, sz: .13 }, 2);
  else if (c === 1) m.add(BOLA, cab, { y: 1.715, z: -.035, sx: .2, sy: .175, sz: .175 }, 2);
  else if (c === 2) m.add(BOLA, cab, { y: 1.675, z: -.016, sx: .13, sy: .124, sz: .132 }, 2).add(CAPS, cab, { y: 1.52, z: -.09, sx: .115, sy: .1, sz: .045 }, 2);
  else if (c === 3) m.add(BOLA, CAMISAS[(v.camisa + 1) % 8], { y: 1.69, z: -.01, sx: .131, sy: .105, sz: .135 }, 2).caixa(0, 1.69, .16, .17, .014, .13, CAMISAS[(v.camisa + 1) % 8], { rx: .1 }, 2);
  else if (c === 5) m.add(BOLA, cab, { y: 1.675, z: -.014, sx: .127, sy: .122, sz: .13 }, 2).add(BOLA, cab, { y: 1.82, z: -.05, s: .062 }, 2);
  if (v.colete) m.caixa(0, 1.24, 0, .43, .3, .29, v.colete, {}, 1);
  if (v.avental) m.caixa(0, 1.08, .125, .3, .45, .03, '#fbf7ee', {}, 1);
  if (v.mochila) m.caixa(0, 1.26, -.22, .32, .38, .18, v.mochila, {}, 1);
  // braços e pernas
  for (const [s, a, p] of [[1, 3, 7], [-1, 5, 9]]) {
    m.add(CAPS, cam, { x: s * .245, y: 1.29, sx: .058, sy: .1, sz: .062 }, a).add(CAPS, pele, { x: s * .25, y: 1.05, sx: .042, sy: .1, sz: .044 }, a + 1).add(BOLA, pele, { x: s * .25, y: .9, sx: .036, sy: .06, sz: .046 }, a + 1);
    m.add(CAPS, cal, { x: s * .1, y: .72, sx: .083, sy: .14, sz: .09 }, p).add(CAPS, curta ? pele : cal, { x: s * .1, y: .32, sx: curta ? .055 : .066, sy: .135, sz: curta ? .06 : .072 }, p + 1);
    m.add(CAPS, tenis, { x: s * .1, y: .05, z: .045, rx: Math.PI / 2, sx: .058, sy: .06, sz: .05 }, p + 1);
  }
  const o = (x, y, z, pai) => { const b = new THREE.Bone(); b.position.set(x, y, z); if (pai) pai.add(b); return b; };
  const q = o(0, .92, 0), t = o(0, .1, 0, q), cb = o(0, .5, 0, t), be = o(.235, .4, 0, t), ae = o(0, -.25, 0, be), bd = o(-.235, .4, 0, t), ad = o(0, -.25, 0, bd), pe = o(.1, 0, 0, q), ce = o(0, -.42, 0, pe), pd = o(-.1, 0, 0, q), cd = o(0, -.42, 0, pd);
  const ossos = [q, t, cb, be, ae, bd, ad, pe, ce, pd, cd], mesh = new THREE.SkinnedMesh(m.geo(true), matGente);
  mesh.add(q); mesh.updateMatrixWorld(true); mesh.bind(new THREE.Skeleton(ossos)); mesh.castShadow = true; mesh.boundingSphere = new THREE.Sphere(new THREE.Vector3(0, .9, 0), 1.8);
  cena.add(mesh); return { mesh, q, t, cb, be, ae, bd, ad, pe, ce, pd, cd, fase: rnd(TAU), alt: v.alt || 1 };
}
function removeGente(c) { cena.remove(c.mesh); c.mesh.geometry.dispose(); c.mesh.skeleton.dispose(); }

// Pose alvo de cada animação; a transição é suavizada para nada "pular".
function anima(c, modo, vel, dt) {
  const f = c.fase += dt * (modo === 'anda' ? 3.2 + vel * 1.75 : modo === 'danca' ? 7.5 : 1.8), s = Math.sin(f), co = Math.cos(f);
  let P = { qy: .92, qx: 0, tx: .02 + Math.sin(f) * .008, ty: 0, tz: 0, cx: 0, cy: Math.sin(f * .31) * .25, be: [.04, 0, .09], ae: -.18, bd: [.04, 0, -.09], ad: -.18, pe: 0, ce: .03, pd: 0, cd: .03 };
  if (modo === 'anda') {
    const a = limita(.28 + vel * .1, .3, .95), corre = limita((vel - 3) / 3, 0, 1);
    P = { ...P, qy: .92 - .02 + Math.abs(co) * .03 * (1 + corre), tx: .04 + corre * .2, ty: s * .12, cx: -corre * .12, cy: 0, pe: s * a, pd: -s * a, ce: Math.max(0, -Math.cos(f - .3)) * (.6 + corre), cd: Math.max(0, Math.cos(f - .3)) * (.6 + corre), be: [-s * a * .85, 0, .09], bd: [s * a * .85, 0, -.09], ae: -.25 - corre * 1.1, ad: -.25 - corre * 1.1 };
  } else if (modo === 'senta') P = { ...P, qy: .56, pe: -1.5, pd: -1.5, ce: 1.45, cd: 1.45, be: [-.55, 0, .1], bd: [-.55, 0, -.1], ae: -.5, ad: -.5 };
  else if (modo === 'moto') P = { ...P, qy: .85, tx: .38, cx: -.3, cy: 0, pe: -1.15, pd: -1.15, ce: 1.35, cd: 1.35, be: [-1.25, 0, .12], bd: [-1.25, 0, -.12], ae: -.35, ad: -.35 };
  else if (modo === 'danca') P = { ...P, qy: .87 + Math.abs(s) * .05, ty: s * .35, tz: Math.sin(f * .5) * .14, be: [-1.5 + s * .7, 0, .5], bd: [-1.5 - s * .7, 0, -.5], ae: -1.2, ad: -1.2, pe: s > 0 ? -.4 : 0, pd: s < 0 ? -.4 : 0, ce: s > 0 ? .7 : .1, cd: s < 0 ? .7 : .1 };
  else if (modo === 'acena') P = { ...P, bd: [0, 0, -2.6 + Math.sin(tempo * 9) * .3], ad: -.3 };
  else if (modo === 'fala') P = { ...P, be: [-.5 + Math.sin(f * 2.3) * .3, 0, .15], ae: -1.1 + s * .3, bd: [-.35 + Math.sin(f * 1.7) * .3, 0, -.12], ad: -1, cx: Math.sin(f * 3) * .06, cy: 0 };
  else if (modo === 'celular') P = { ...P, bd: [-.6, 0, .1], ad: -1.6, cx: .35, cy: 0 };
  else if (modo === 'maos') P = { ...P, be: [-2.7, 0, .3], bd: [-2.7, 0, -.3], ae: -.4, ad: -.4 };
  else if (modo === 'soco') P = { ...P, ty: .45, bd: [-1.55, 0, 0], ad: -.05, be: [-.9, 0, .1], ae: -1.8, pe: -.35, pd: .3, ce: .3 };
  else if (modo === 'cai') P = { ...P, qy: .16, qx: -1.5, be: [-.3, 0, 1.2], bd: [-.3, 0, -1.1], pe: -.15, pd: .2, ce: .4 };
  else if (modo === 'pula') P = { ...P, pe: -.7, pd: .25, ce: 1, cd: .6, be: [-1.1, 0, .5], bd: [-.6, 0, -.5] };
  else if (modo === 'pesca') P = { ...P, be: [-1, 0, -.2], bd: [-1, 0, .2], ae: -.5, ad: -.5 };
  const k = 1 - Math.exp(-(modo === 'soco' ? 30 : modo === 'anda' ? 18 : 9) * dt), L = (o, e, v) => { o.rotation[e] += (v - o.rotation[e]) * k; };
  c.q.position.y += (P.qy - c.q.position.y) * k; L(c.q, 'x', P.qx); L(c.t, 'x', P.tx); L(c.t, 'y', P.ty); L(c.t, 'z', P.tz); L(c.cb, 'x', P.cx); L(c.cb, 'y', P.cy);
  for (const b of ['be', 'bd']) { L(c[b], 'x', P[b][0]); L(c[b], 'z', P[b][2]); }
  for (const b of ['ae', 'ad', 'pe', 'ce', 'pd', 'cd']) L(c[b], 'x', P[b]);
}

// ---- População ----
const NOMES = 'Juninho,Camila,Seu Tonho,Larissa,Rafa,Bruna,Tainá,Marquinhos,Dona Ivete,Wesley,Jéssica,Caio,Iara,Robson,Patrícia,Davi,Luana,Seu Nelson,Kauã,Rosângela,Vitória,Edu,Raíssa,Gilmar,Thaís,Binho,Manu,Otávio,Sheila,Dudu,Neide,Igor'.split(',');
const JEITOS = {
  animado: ['Fala, {n}! Hoje a cidade tá fervendo!', 'Bora pra praia mais tarde? Vai ter som no calçadão!', 'Cê viu o racha na orla? Loucura demais!'],
  rabugento: ['Que é? Tô com pressa.', 'Essa cidade já foi mais tranquila, viu...', 'Se for pra vender alguma coisa, nem começa.'],
  sonhador: ['Um dia ainda compro aquela cobertura da Beira-Mar.', 'Já subiu o Morro do Mirante no pôr do sol? Vai lá.', 'Tô juntando dinheiro pra abrir meu quiosque.'],
  fofoqueiro: ['Não fui eu que contei, mas o Bigode tá devendo pro Zé.', 'Dizem que tem gente correndo de madrugada na orla...', 'A Cida sabe de tudo nessa cidade. Tudo!'],
};
const PROF = ['motorista de ônibus', 'professora', 'pedreiro', 'cabeleireira', 'músico', 'enfermeira', 'vendedor', 'estudante', 'eletricista', 'aposentado'];
const gente = []; let proxId = 11;
const visual = () => ({ pele: Math.floor(rnd(5)), cabelo: Math.floor(rnd(6)), corCabelo: Math.floor(rnd(5)), camisa: Math.floor(rnd(8)), calca: Math.floor(rnd(6)), bermuda: Math.random() < .35, mochila: Math.random() < .15 ? sorteia(CAMISAS) : 0, alt: rnd(.93, 1.05) });
function novoNpc(o = {}) {
  const n = { id: proxId += Math.ceil(rnd(3)), nome: o.nome || NOMES[gente.length % NOMES.length], jeito: sorteia(Object.keys(JEITOS)), prof: sorteia(PROF), x: 0, z: 0, y: 0, dir: 0, vel: 0, passo: rnd(1.15, 1.75), modo: 'anda', t: 0, fixo: null, ...o };
  n.corpo = criaGente({ ...visual(), ...(o.v || {}) }); n.corpo.mesh.scale.setScalar(n.corpo.alt); gente.push(n); return n;
}
const CANTO = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
function espalha(n, longe = true) {
  for (let k = 0; k < 30; k++) {
    n.bi = Math.floor(rnd(6)); n.bj = Math.floor(rnd(6)); const a = Math.floor(rnd(4)), b = (a + 1) % 4, t = Math.random();
    n.x = bloco(n.bi) + mistura(CANTO[a][0], CANTO[b][0], t) * 20.7; n.z = bloco(n.bj) + mistura(CANTO[a][1], CANTO[b][1], t) * 20.7;
    n.c = b; n.sent = 1; const d = dist2(n, J); if (d < 105 && (!longe || d > 42)) break;
  }
  if (Math.random() < .5) { n.sent = -1; n.c = (n.c + 3) % 4; } n.modo = 'anda'; n.t = 0; n.desvio = rnd(-1, .9); alvoNpc(n);
}
function alvoNpc(n) { const [a, b] = CANTO[n.c], r = 20.7 + n.desvio; n.ax = bloco(n.bi) + a * r; n.az = bloco(n.bj) + b * r; }
function seguinte(n) {
  const [a, b] = CANTO[n.c];
  if (Math.random() < .38) { // atravessa na faixa para a quadra vizinha
    const emX = Math.random() < .5, i = n.bi + (emX ? a : 0), j = n.bj + (emX ? 0 : b);
    if (i >= 0 && j >= 0 && i < 6 && j < 6) { n.bi = i; n.bj = j; n.c = CANTO.findIndex(q => q[0] === (emX ? -a : a) && q[1] === (emX ? b : -b)); return alvoNpc(n); }
  }
  n.c = (n.c + n.sent + 4) % 4; alvoNpc(n);
}
function assusta(x, z, raio, forca = 5) { for (const n of gente) if (!n.preso && n.modo !== 'cai' && !n.passageiro && Math.hypot(n.x - x, n.z - z) < raio) { n.modo = 'foge'; n.t = forca; n.fx = x; n.fz = z; if (Math.random() < .5) fala(n, sorteia(['Socorro!', 'Sai da frente!', 'Eita!', 'Chama a polícia!', 'Corre!'])); } }
function derruba(n, ix, iz) { if (n.modo === 'cai') return false; n.modo = 'cai'; n.t = 6; n.ix = ix; n.iz = iz; fala(n, sorteia(['Aaai!', 'Tá maluco?!', 'Minhas costas!'])); return true; }

function povoa() {
  for (let i = 0; i < 32; i++) { novoNpc(); espalha(gente[i], false); }
  const dono = { padaria: ['Dona Cida', { pele: 3, cabelo: 5, corCabelo: 4, avental: 1 }], lanche: ['Zé do Burgão', { cabelo: 3, avental: 1 }], mercado: ['Neuza', { avental: 1 }], empregos: ['Márcia do RH', { cabelo: 2, camisa: 3 }], loja: ['Fabi Estilo', { cabelo: 1, corCabelo: 5 }], banco: ['Gerente Paulo', { cabelo: 0, camisa: 4 }], delegacia: ['Cabo Nunes', { farda: '#33507c', quepe: 1 }], autos: ['Tião Rodas', { camisa: 0, cabelo: 4 }], oficina: ['Bigode', { camisa: 5, cabelo: 3, corCabelo: 0 }], hospital: ['Dra. Helena', { camisa: 3, cabelo: 2 }], racha: ['Nanda Turbo', { cabelo: 1, camisa: 5 }], pesca: ['Seu Marujo', { cabelo: 3, corCabelo: 4, bermuda: true }] };
  for (const id in dono) { const l = lugar(id), lat = l.dx ? [0, 2.4] : [2.4, 0]; novoNpc({ nome: dono[id][0], v: dono[id][1], fixo: 'fica', dono: id, x: l.x - l.dx * .8 + lat[0], z: l.z - l.dz * .8 + lat[1], dir: Math.atan2(l.dx, l.dz) }); }
  const [px, pz] = [bloco(2), bloco(3)], [qx, qz] = [bloco(3), bloco(5)];
  const roda = (cx, cz, r, q, modo) => { for (let i = 0; i < q; i++) { const a = i / q * TAU; novoNpc({ fixo: modo, x: cx + Math.sin(a) * r, z: cz + Math.cos(a) * r, dir: a + Math.PI }); } };
  roda(px + 13, pz - 12, 1.9, 4, 'danca'); roda(qx - 12, qz + 12, 1.1, 3, 'fala'); roda(-20, 199, 1, 2, 'fala'); roda(24, 199, 1.8, 3, 'danca');
  bancos.slice(0, 3).concat(bancos.slice(8, 11)).forEach(([x, z, d]) => novoNpc({ fixo: 'senta', x, z, dir: d }));
  for (const [x, z] of [[-5, 210], [5, 214], [0, 208], [9, 210]]) novoNpc({ fixo: 'bola', x, z, v: { bermuda: true } });
  for (const [i, f] of [[0, 0], [2, 1], [4, 2], [5, 1]]) novoNpc({ fixo: sorteia(['fica', 'celular', 'danca']), x: noX(i) + 2, z: -208 - f * 14.5, dir: rnd(TAU) });
}
const bola = { x: 0, z: 211, vx: 3, vz: 1, y: 0, vy: 0, g: null };
function criaBola() { bola.g = new THREE.Mesh(new Molde().add(new THREE.IcosahedronGeometry(.17, 1), '#fff').geo(), matLiso); bola.g.castShadow = true; cena.add(bola.g); }
function atualizaBola(dt) {
  bola.x += bola.vx * dt; bola.z += bola.vz * dt; bola.vy -= 9 * dt; bola.y += bola.vy * dt; if (bola.y < 0) { bola.y = 0; bola.vy *= -.5; } const at = Math.exp(-.55 * dt); bola.vx *= at; bola.vz *= at;
  if (Math.abs(bola.x) > 14) bola.vx = -Math.sign(bola.x) * Math.abs(bola.vx); if (bola.z < 206 || bola.z > 217) bola.vz = (bola.z < 211 ? 1 : -1) * Math.abs(bola.vz);
  const chuta = (o, f) => { if (Math.hypot(o.x - bola.x, o.z - bola.z) < .75 && bola.y < 1) { const a = f ? J.dir : Math.atan2(rnd(-12, 12) - o.x, rnd(207, 216) - o.z); bola.vx = Math.sin(a) * 8; bola.vz = Math.cos(a) * 8; bola.vy = rnd(1, 4); if (dist2(J, bola) < 30) Som.chute(); } };
  for (const n of gente) if (n.fixo === 'bola') chuta(n); if (!J.carro) chuta(J, 1);
  bola.g.position.set(bola.x, altura(bola.x, bola.z) + .17 + bola.y, bola.z); bola.g.rotation.x += bola.vz * dt * 4;
}

function atualizaGente(dt) {
  for (const n of gente) {
    if (n.passageiro === 'dentro') { n.corpo.mesh.visible = false; continue; }
    const d = dist2(n, J); let modo = 'parado', alvoVel = 0;
    if (n.modo === 'cai') { n.t -= dt; modo = 'cai'; n.x += (n.ix || 0) * dt; n.z += (n.iz || 0) * dt; n.ix *= .93; n.iz *= .93; colide(n, .3); if (n.t < 0) { n.modo = n.fixo ? 'anda' : 'foge'; n.t = 4; n.fx = J.x; n.fz = J.z; } }
    else if (n.falando) { modo = 'fala'; n.dir += difAng(n.dir, Math.atan2(J.x - n.x, J.z - n.z)) * Math.min(1, dt * 6); }
    else if (n.modo === 'foge') { n.t -= dt; alvoVel = 5; const a = Math.atan2(n.x - n.fx, n.z - n.fz); n.dir += difAng(n.dir, a) * Math.min(1, dt * 7); if (n.t < 0) { n.modo = 'anda'; if (n.fixo && n.fixo !== 'bola') n.volta = true; } }
    else if (n.passageiro) { modo = d < 25 ? 'acena' : 'celular'; n.dir = Math.atan2(J.x - n.x, J.z - n.z); }
    else if (n.fixo === 'bola') { const p = Math.hypot(bola.x - n.x, bola.z - n.z), perto = gente.filter(o => o.fixo === 'bola').every(o => o === n || Math.hypot(bola.x - o.x, bola.z - o.z) >= p); n.dir += difAng(n.dir, Math.atan2(bola.x - n.x, bola.z - n.z)) * dt * 6; alvoVel = perto && p > .5 ? 4.2 : 0; }
    else if (n.fixo) { if (n.ox === undefined) { n.ox = n.x; n.oz = n.z; n.od = n.dir; } const lo = Math.hypot(n.x - n.ox, n.z - n.oz); if (lo > .4 && n.volta) { n.dir = Math.atan2(n.ox - n.x, n.oz - n.z); alvoVel = 1.5; if (d > 60) { n.x = n.ox; n.z = n.oz; } } else { n.volta = false; modo = n.fixo === 'fica' ? (d < 6 && d > 2.5 && Math.sin(tempo * .5 + n.id) > .5 ? 'acena' : 'parado') : n.fixo; n.dir += difAng(n.dir, d < 4 && n.fixo === 'fica' ? Math.atan2(J.x - n.x, J.z - n.z) : n.od) * dt * 4; } }
    else {
      if (d > 118) espalha(n);
      n.t -= dt; if (n.t < 0) { n.t = rnd(5, 16); n.pausa = Math.random() < .22 ? rnd(2, 5) : 0; }
      if (n.pausa > 0) { n.pausa -= dt; modo = 'celular'; } else {
        const ax = n.ax - n.x, az = n.az - n.z; if (Math.hypot(ax, az) < .7) seguinte(n);
        n.dir += difAng(n.dir, Math.atan2(ax, az)) * Math.min(1, dt * 5); alvoVel = n.passo * (molhado > .5 ? 1.9 : 1);
      }
    }
    n.vel = suave(n.vel, alvoVel, 6, dt);
    if (n.vel > .1) { if (n.modo !== 'cai') modo = 'anda'; n.x += Math.sin(n.dir) * n.vel * dt; n.z += Math.cos(n.dir) * n.vel * dt; if (d < 70) colide(n, .32); }
    if (!J.carro && d < .62 && d > .01 && n.fixo !== 'senta' && n.modo !== 'cai') { const e = (.62 - d) / d; J.x -= (n.x - J.x) * e * .7; J.z -= (n.z - J.z) * e * .7; n.x += (n.x - J.x) * e * .3; n.z += (n.z - J.z) * e * .3; }
    const m = n.corpo.mesh; m.visible = d < 95; if (!m.visible) continue;
    n.y = suave(n.y, altura(n.x, n.z), 14, dt); m.position.set(n.x, n.y, n.z); m.rotation.y = n.dir; if (d < 45 || (n.id + quadro) % 3 === 0) anima(n.corpo, modo, n.vel, d < 45 ? dt : dt * 3);
  }
}

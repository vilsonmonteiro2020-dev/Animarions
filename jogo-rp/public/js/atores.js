// Pessoas e veículos low-poly montados por código.
const cacheGeo = {}, cacheMat = {};
const matCor = c => cacheMat[c] ||= GFX.pbr ? new THREE.MeshStandardMaterial({ color: c, roughness: .24, metalness: .35, envMapIntensity: 1.15 }) : new THREE.MeshPhongMaterial({ color: c, shininess: 70, specular: '#556066' });
const matPeca = () => cacheMat.peca ||= GFX.pbr ? new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .3, metalness: .2, envMapIntensity: 1 }) : matVC;
const matBlob = () => cacheMat.blob ||= (() => {
  const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), r = g.createRadialGradient(32, 32, 6, 32, 32, 32);
  r.addColorStop(0, 'rgba(0,0,0,.5)'); r.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = r; g.fillRect(0, 0, 64, 64);
  return new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false });
})();
const geoBlob = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
const blob = (w, d) => { const m = new THREE.Mesh(geoBlob, matBlob()); m.scale.set(w, 1, d); m.position.y = .06; return m; };

// aparência: [pele, corte, corCabelo, camisa, calça, corpo]
const aparenciaAleatoria = () => [rnd(0, 6) | 0, rnd(0, 5) | 0, rnd(0, 6) | 0, rnd(0, 8) | 0, rnd(0, 6) | 0, rnd(0, 2) | 0];
const limparAparencia = a => [6, 5, 7, 8, 6, 2].map((m, i) => { const v = Array.isArray(a) ? a[i] | 0 : 0; return v >= 0 && v < m ? v : 0; });

function geosPessoa(a, uni) {
  const key = a.join() + (uni || ''); if (cacheGeo[key]) return cacheGeo[key];
  const pele = PELES[a[0]], cab = CABELOS[a[2]], cam = { policia: '#1f3a5f', medico: '#f7f7f7' }[uni] || CAMISAS[a[3]], cal = { policia: '#16243a', medico: '#c73a3a' }[uni] || CALCAS[a[4]], f = a[5];
  const corpo = new Malha(), cx = new THREE.CapsuleGeometry(.5, .5, 3, 10), esf = new THREE.SphereGeometry(1, 12, 9);
  corpo.add(cx, cam, 0, 1.2, 0, { sx: f ? .38 : .44, sy: .4, sz: .27 }).add(cx, cal, 0, .97, 0, { sx: f ? .38 : .36, sy: .17, sz: .27 });
  corpo.add(cil(.06, .07, .14), pele, 0, 1.5, 0).add(esf, pele, 0, 1.655, .005, { sx: .115, sy: .145, sz: .125 });
  corpo.box(pele, 0, 1.645, .135, .03, .045, .03); for (const s of [-1, 1]) corpo.box('#ffffff', s * .045, 1.675, .112, .035, .022, .02).box('#17120f', s * .045, 1.675, .12, .017, .022, .02).box(cab, s * .045, 1.703, .114, .045, .01, .02);
  corpo.box('#a4534a', 0, 1.595, .115, .045, .012, .02).box('#2a2320', 0, .97, 0, f ? .37 : .36, .04, .28);
  if (uni === 'policia') corpo.add(cil(.13, .125, .08, 12), '#14233a', 0, 1.78, 0).box('#14233a', 0, 1.755, .13, .2, .015, .12).box('#ffd166', .09, 1.32, .135, .05, .06, .02);
  else if (uni === 'medico') { corpo.box('#c73a3a', 0, 1.3, .137, .04, .13, .02).box('#c73a3a', 0, 1.3, .137, .13, .04, .02); }
  if (uni !== 'policia') {
    if (a[1] === 0 || a[1] === 1) corpo.add(new THREE.SphereGeometry(1, 12, 6, 0, 6.3, 0, 1.55), cab, 0, 1.672, -.014, { sx: .127, sy: .15, sz: .135, rx: -.28 });
    if (a[1] === 1) corpo.add(cx, cab, 0, 1.56, -.09, { sx: .23, sy: .3, sz: .11 });
    if (a[1] === 2) corpo.add(new THREE.IcosahedronGeometry(.21, 1), cab, 0, 1.76, -.045);
    if (a[1] === 3) corpo.add(new THREE.SphereGeometry(1, 12, 5, 0, 6.3, 0, 1.5), cam, 0, 1.69, 0, { sx: .135, sy: .13, sz: .145 }).box(cam, 0, 1.7, .17, .19, .018, .13);
  }
  const cap = (r, h) => new THREE.CapsuleGeometry(r, h, 2, 7);
  return cacheGeo[key] = {
    corpo: corpo.geo(), braco: new Malha().add(cap(.062, .2), cam, 0, -.13, 0).geo(), ante: new Malha().add(cap(.045, .2), pele, 0, -.13, 0).add(esf, pele, 0, -.29, 0, { sx: .045, sy: .06, sz: .05 }).geo(),
    coxa: new Malha().add(cap(.085, .28), cal, 0, -.2, 0).geo(), canela: new Malha().add(cap(.065, .3), cal, 0, -.2, 0).box(a[4] % 2 ? '#f4f4f4' : '#2b2f36', 0, -.44, .05, .11, .09, .27).geo(),
  };
}

class Pessoa {
  constructor(cena, look, uni) {
    this.g = new THREE.Group(); this.r = new THREE.Group(); this.g.add(this.r, this.sombra = blob(1, 1)); cena.add(this.g); this.cena = cena;
    this.fase = Math.random() * 6; this.mk = p => { const m = new THREE.Mesh(undefined, matVC); m.castShadow = true; m.frustumCulled = false; p.add(m); return m; };
    this.corpo = this.mk(this.r); this.b = []; this.p = [];
    for (const s of [-1, 1]) {
      const b = this.mk(this.r); b.position.set(s * .222, 1.4, 0); const a = this.mk(b); a.position.y = -.27; this.b.push([b, a]);
      const c = this.mk(this.r); c.position.set(s * .1, .94, 0); const k = this.mk(c); k.position.y = -.44; this.p.push([c, k]);
    }
    this.arma = new THREE.Mesh(cacheGeo.arma ||= new Malha().box('#20252a', 0, -.34, .06, .04, .16, .06).box('#30383f', 0, -.42, .02, .04, .05, .06).geo(), matVC); this.arma.visible = false; this.b[0][1].add(this.arma);
    this.vestir(look, uni); if (GFX.refl === 2) this.r.traverse(refletir);
  }
  vestir(look, uni) {
    const k = look.join() + uni; if (k === this.k) return; this.k = k; const G = geosPessoa(look, uni);
    this.corpo.geometry = G.corpo; for (const [b, a] of this.b) { b.geometry = G.braco; a.geometry = G.ante; } for (const [c, d] of this.p) { c.geometry = G.coxa; d.geometry = G.canela; }
  }
  // anim: 0 andar, 1 pular, 2 soco, 3 mirar, 4 caído, 5 mãos ao alto, 6 dançar, 7 acenar, 8 sentar, 9 pilotar, 10 algemado
  posar(x, y, z, h, anim, v, dt) {
    this.g.position.set(x, y, z); this.g.rotation.y = h; this.fase += dt * (anim === 6 ? 7 : 2 + v * 1.75);
    const f = this.fase, s = Math.sin(f), am = clamp(v / 5, 0, 1), cor = clamp((v - 3) / 4, 0, 1), T = [];
    // alvo: braçoE, anteE, braçoD, anteD, coxaE, canelaE, coxaD, canelaD, inclina, altura, bracoZ, giro
    let t = [s * .75 * am, -.15 - cor * 1.1, -s * .75 * am, -.15 - cor * 1.1, -s * .8 * am, Math.max(0, Math.sin(f - 1.9)) * 1.25 * am + .03, s * .8 * am, Math.max(0, Math.sin(f + 1.24)) * 1.25 * am + .03, cor * .14, -Math.abs(Math.cos(f)) * .03 * am, .08, 0];
    if (anim === 1) t = [-.6, -.6, -.4, -.6, -.9, 1.2, -.2, .9, .1, 0, .5, 0];
    if (anim === 2) { const q = Math.sin(performance.now() / 75); t[0] = q > 0 ? -1.5 : -.8; t[1] = q > 0 ? -.05 : -1.9; t[2] = q > 0 ? -.8 : -1.5; t[3] = q > 0 ? -1.9 : -.05; t[11] = q * .25; }
    if (anim === 3) { t[0] = -1.5; t[1] = -.06; t[2] = -1.3; t[3] = -.55; }
    if (anim === 4) t = [-.3, -.2, .2, -.3, -.1, .2, .1, .1, -1.52, -.02, .5, 0];
    if (anim === 5) { t[0] = t[2] = -2.9; t[1] = t[3] = -.35; t[10] = .3; }
    if (anim === 6) t = [-1.3 + s * .9, -1.2, -1.3 - s * .9, -1.2, -.25 - s * .25, .5 + s * .3, -.25 + s * .25, .5 - s * .3, .05, -.07 + Math.abs(s) * .05, .35, Math.sin(f / 2) * .6];
    if (anim === 7) { t[2] = -2.7 ; t[3] = -.4 + Math.sin(f * 4) * .5; t[10] = .2; }
    if (anim === 8) t = [-.5, -.7, -.5, -.7, -1.5, 1.45, -1.5, 1.45, -.05, -.5, .1, 0];
    if (anim === 9) t = [-1.05, -.35, -1.05, -.35, -1.05, 1.3, -1.05, 1.3, .22, -.36, .12, 0];
    if (anim === 10) { t[0] = t[2] = .5; t[1] = t[3] = -.75; t[10] = -.22; }
    const k = 1 - Math.exp(-dt * 16), q = this.q ||= t.slice(); for (let i = 0; i < 12; i++) q[i] += (t[i] - q[i]) * k;
    const [bE, bD] = this.b, [pE, pD] = this.p;
    bE[0].rotation.set(q[0], 0, -q[10]); bE[1].rotation.x = q[1]; bD[0].rotation.set(q[2], 0, q[10]); bD[1].rotation.x = q[3];
    pE[0].rotation.x = q[4]; pE[1].rotation.x = q[5]; pD[0].rotation.x = q[6]; pD[1].rotation.x = q[7];
    this.r.rotation.set(q[8], q[11], 0); this.r.position.y = q[9] + (anim === 4 ? .16 : 0);
  }
  remover() { this.cena.remove(this.g); }
}

const matLuzes = new THREE.MeshBasicMaterial({ vertexColors: true }), matFreio = new THREE.MeshBasicMaterial({ vertexColors: true, color: new THREE.Color(5, 5, 5) });
function geosCarro(m) {
  if (cacheGeo['c' + m]) return cacheGeo['c' + m];
  const { L, W } = CARROS[m], P = new Malha(), D = new Malha(), l = L / 2, roda = new THREE.CylinderGeometry(.36, .36, .24, 14).rotateZ(Math.PI / 2), aro = new THREE.CylinderGeometry(.2, .2, .26, 8).rotateZ(Math.PI / 2);
  const E = new Malha(), rodaG = new Malha().add(roda, '#16181b').add(aro, '#c4cbd0').geo();
  const ext = (malha, cor, pts, w, bis = .07) => {
    const s = new THREE.Shape(pts.map(p => new THREE.Vector2(p[0], p[1])));
    const g = new THREE.ExtrudeGeometry(s, { depth: w - bis * 2, bevelEnabled: true, bevelSize: bis, bevelThickness: bis, bevelSegments: 2 }); g.rotateY(-Math.PI / 2); g.translate(w / 2 - bis, 0, 0); malha.add(g, cor);
  };
  if (m === 'moto') {
    const r2 = new THREE.CylinderGeometry(.33, .33, .13, 16).rotateZ(Math.PI / 2);
    ext(P, '#fff', [[-.75, .72], [-.35, .66], [-.1, .8], [.3, .86], [.42, .7], [.1, .52], [-.4, .55]], .3, .05);
    D.add(r2, '#17191c', 0, .33, -.68).box('#1c1f23', 0, .78, -.42, .3, .1, .75).box('#50585e', 0, .42, 0, .26, .32, .5).box('#c4cbd0', .17, .36, -.45, .08, .1, .8);
    D.box('#aab2b8', 0, .72, .62, .22, .85, .06, { rx: -.42 }).box('#1c1f23', 0, 1.12, .44, .7, .05, .05).box('#fff6d8', 0, .92, .66, .2, .18, .08).box('#ff2f2f', 0, .74, -.86, .18, .07, .05).box('#17191c', 0, .7, .75, .14, .04, .5);
    E.box('#fff1c8', 0, .92, .7, .19, .17, .04).box('#ff1a1a', 0, .74, -.885, .18, .07, .03);
    return cacheGeo['c' + m] = { E: E.geo(), P: P.geo(), D: D.geo(), R: new Malha().add(r2, '#17191c').geo(), eixo: .72, rx: 0, ry: .33 };
  }
  const alto = { sertao: .14, van: .05, ambulancia: .05 }[m] || 0, e = l * .64, c = .5 + alto, caixa = m === 'van' || m === 'ambulancia';
  const arco = (x, s) => [[x - .44 * s, .28 + alto], [x - .34 * s, .62 + alto], [x, .76 + alto], [x + .34 * s, .62 + alto], [x + .44 * s, .28 + alto]];
  let topo, vidro, teto;
  if (caixa) { topo = [[l, .95], [l - .5, 1.1], [-l, 1.1]]; vidro = [[l - .62, 1.05], [l - 1.25, 1.95], [-l + .06, 1.95], [-l + .06, 1.05]]; teto = [[l - 1.1, 1.93], [-l, 1.93], [-l, 2.12], [l - 1.3, 2.12]]; }
  else if (m === 'sertao') { topo = [[l, 1.02], [l - 1.25, 1.14], [-l, 1.12]]; vidro = [[l - 1.2, 1.1], [l - 1.9, 1.72], [-.25, 1.74], [-.5, 1.1]]; teto = [[l - 1.82, 1.7], [-.2, 1.72], [-.3, 1.82], [l - 1.95, 1.8]]; }
  else if (m === 'furia') { topo = [[l, .62], [l - 1.3, .82], [-l + .4, .92], [-l, .88]]; vidro = [[l - 1.35, .8], [.1, 1.2], [-.7, 1.2], [-l + .6, .9]]; teto = [[.12, 1.17], [-.72, 1.17], [-.7, 1.25], [.05, 1.25]]; }
  else { topo = [[l, .8], [l - 1.1, .94], [-l, .95]]; vidro = [[l - 1.05, .92], [l - 1.8, 1.42], [-l + 1.05, 1.42], [-l + .45, .93]]; teto = [[l - 1.72, 1.4], [-l + 1.1, 1.4], [-l + 1.2, 1.5], [l - 1.85, 1.5]]; }
  ext(P, '#fff', [[-l, .32 + alto], ...arco(-e, 1), ...arco(e, 1), [l, .32 + alto], ...topo], W);
  ext(D, '#1d2f36', vidro, W - .22, .05); ext(P, '#fff', teto, W - .26, .04);
  if (caixa) for (const s of [-1, 1]) P.box('#fff', s * (W / 2 - .1), 1.5, -l * .32, .06, .95, L * .58);
  if (m === 'sertao') D.box('#23272b', 0, 1.135, -l * .55, W - .4, .02, L * .36);
  if (m === 'furia') { P.box('#fff', 0, 1.16, -l + .2, W - .1, .06, .36); for (const s of [-1, 1]) D.box('#16181b', s * .7, 1.02, -l + .22, .06, .24, .2); }
  for (const s of [-1, 1]) {
    D.add(roda, '#16181b', s * (W / 2 - .13), .36, -e).add(aro, '#c4cbd0', s * (W / 2 - .13), .36, -e);
    E.box('#fff1c8', s * (W / 2 - .3), .66 + alto, l + .075, .38, .13, .03).box('#ff1a1a', s * (W / 2 - .28), .76 + alto, -l - .075, .4, .12, .03);
    D.box('#fff6d8', s * (W / 2 - .3), .66 + alto, l + .03, .38, .13, .1).box('#e02a2a', s * (W / 2 - .28), .76 + alto, -l - .03, .4, .12, .1).box('#23272b', s * (W / 2 + .1), 1.0 + alto, l - 1.5, .2, .14, .12);
  }
  D.box('#23272b', 0, .4 + alto, l + .02, W - .3, .16, .16).box('#23272b', 0, .4 + alto, -l - .02, W - .3, .16, .16).box('#e9ecec', 0, .56 + alto, -l - .09, .46, .14, .03).box('#15181b', 0, .36 + alto, 0, W - .3, .2, L - .5);
  if (m === 'taxi') { D.box('#ffffff', 0, 1.62, -.1, .6, .2, .25); for (const s of [-1, 1]) for (let k = -3; k < 4; k++) D.box(k % 2 ? '#111' : '#fff', s * (W / 2 + .005), .8, k * .3, .02, .1, .3); }
  if (m === 'viatura') { for (const s of [-1, 1]) D.box('#1f4f8f', s * (W / 2 + .005), .72, 0, .02, .22, L * .42); D.box('#22282d', 0, 1.53, -.15, 1.1, .06, .3); }
  if (m === 'ambulancia') { for (const s of [-1, 1]) D.box('#e0433c', s * (W / 2 + .005), .92, 0, .02, .16, L * .9).box('#e0433c', s * (W / 2 - .06), 1.52, -.9, .02, .5, .16).box('#e0433c', s * (W / 2 - .06), 1.52, -.9, .02, .16, .5); D.box('#22282d', 0, 2.15, .7, 1.2, .06, .3); }
  if (m === 'van') for (const s of [-1, 1]) D.box('#ff5a4e', s * (W / 2 - .06), 1.5, -.8, .02, .34, 1.7);
  return cacheGeo['c' + m] = { E: E.geo(), P: P.geo(), D: D.geo(), R: rodaG, eixo: e, rx: W / 2 - .13, ry: .36, sir: m === 'viatura' ? [1.6, -.15] : m === 'ambulancia' ? [2.24, .7] : 0 };
}

const geoSir = new THREE.BoxGeometry(.5, .13, .28), sirA = new THREE.MeshBasicMaterial({ color: new THREE.Color('#ff2b2b').multiplyScalar(3) }), sirB = new THREE.MeshBasicMaterial({ color: new THREE.Color('#2b6bff').multiplyScalar(3) });
class Carro {
  constructor(cena, o) {
    Object.assign(this, { x: 0, z: 0, y: 0, h: 0, vx: 0, vz: 0, v: 0, hp: 100, m: 'brisa', c: 0, giro: 0 }, o); this.cena = cena;
    if (!CARROS[this.m]) this.m = 'brisa'; this.d = CARROS[this.m]; const G = geosCarro(this.m); this.G = G;
    this.g = new THREE.Group(); this.r = new THREE.Group(); this.g.add(this.r, blob(this.d.W * 1.5, this.d.L * 1.25));
    this.pint = new THREE.Mesh(G.P, matCor(this.d.cor || CORES_CARRO[this.c] || '#fff')); this.pint.castShadow = true;
    const D = new THREE.Mesh(G.D, matPeca()); D.castShadow = true; this.luzes = refletir(new THREE.Mesh(G.E, matLuzes)); this.luzes.visible = false; this.r.add(this.pint, D, this.luzes); this.rodas = [];
    for (const s of G.rx ? [-1, 1] : [0]) { const r = new THREE.Mesh(G.R, matVC); r.position.set(s * G.rx, G.ry, G.eixo); this.r.add(r); this.rodas.push(r); }
    if (G.sir) for (const s of [-1, 1]) { const b = new THREE.Mesh(geoSir, s < 0 ? sirA : sirB); b.position.set(s * .27, G.sir[0], G.sir[1]); this.r.add(b); (this.luz ||= []).push(b); }
    this.farol = new THREE.Mesh(geoBlob, Mundo.matFarol); this.farol.scale.set(5.5, 1, 11); this.farol.position.set(0, .24, this.d.L / 2 + 5); this.farol.visible = false; this.g.add(this.farol);
    this.cone = new THREE.Mesh(Mundo.geoCone, Mundo.matCone); this.cone.rotation.x = -Math.PI / 2; this.cone.scale.set(.62, 1.35, .3); this.cone.position.set(0, .8, this.d.L / 2 + 3.9); this.cone.visible = false; this.g.add(this.cone); if (GFX.refl === 2) this.g.traverse(o => o !== this.farol && refletir(o));
    cena.add(this.g); this.pos();
  }
  pintar(c) { this.c = c; this.pint.material = matCor(this.d.cor || CORES_CARRO[c]); }
  pos(dt = 0) {
    this.g.position.set(this.x, this.y, this.z); this.g.rotation.y = this.h;
    for (const r of this.rodas) { r.rotation.order = 'YXZ'; r.rotation.y = this.giro * .5; r.rotation.x += this.v * dt * 2.6; }
    if (this.m === 'moto') this.r.rotation.z = lerp(this.r.rotation.z, -this.giro * clamp(this.v / 25, 0, 1) * .5, .15);
    const freia = Math.abs(this.v) < Math.abs(this.va || 0) - .05; this.va = this.v; this.frT = freia ? .18 : (this.frT || 0) - dt; this.luzes.material = this.frT > 0 ? matFreio : matLuzes; this.luzes.visible = Math.abs(this.v) > .2 && (Mundo.noite > .15 || Mundo.chuva > .2 || this.frT > 0);
    this.farol.visible = Mundo.noite > .3 && Math.abs(this.v) > .2; this.cone.visible = this.farol.visible && Mundo.volume;
    if (this.luz) { const k = performance.now() / 130 | 0; this.luz.forEach((l, i) => l.visible = !this.sirene || (k + i) % 2 === 0); }
  }
  remover() { this.cena.remove(this.g); this.fora = true; }
}

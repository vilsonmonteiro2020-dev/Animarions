// Peças comuns e a Pessoa simples (usada só enquanto gente.js carrega os personagens detalhados).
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
const aparenciaAleatoria = () => [rnd(0, 6) | 0, pick([0, 0, 1, 2, 3, 4, 5, 5, 6, 7]), rnd(0, 6) | 0, rnd(0, 8) | 0, rnd(0, 6) | 0, rnd(0, 2) | 0];
const limparAparencia = a => [6, CORTES.length, 7, 8, 6, 2].map((m, i) => { const v = Array.isArray(a) ? a[i] | 0 : 0; return v >= 0 && v < m ? v : 0; });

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
    this.look = look; this.uni = uni; if (this.hum) return this.hum.vestir(look, uni); const k = look.join() + uni; if (k === this.k) return; this.k = k; const G = geosPessoa(look, uni);
    this.corpo.geometry = G.corpo; for (const [b, a] of this.b) { b.geometry = G.braco; a.geometry = G.ante; } for (const [c, d] of this.p) { c.geometry = G.coxa; d.geometry = G.canela; }
  }
  // anim: 0 andar, 1 pular, 2 soco, 3 mirar, 4 caído, 5 mãos ao alto, 6 dançar, 7 acenar, 8 sentar, 9 pilotar, 10 algemado
  posar(x, y, z, h, anim, v, dt) {
    if (!this.hum && Gente.ok) { this.hum = new Humano(this); this.hum.vestir(this.look, this.uni); this.g.remove(this.r); }
    if (this.hum) return this.hum.posar(x, y, z, h, anim, v, dt);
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
  remover() { this.cena.remove(this.g); this.hum?.esq.dispose(); }
}


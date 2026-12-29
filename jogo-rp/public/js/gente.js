// Pessoas com corpo, rosto, cabelo e roupa de verdade (malhas CC0 do MakeHuman em gente/) e movimento por esqueleto.
// Os movimentos vêm de captura de movimento: pessoas reais gravadas pela Carnegie Mellon University (gente/mov.json).
// Enquanto os arquivos carregam, a Pessoa simples de atores.js aparece no lugar.
const GRAU = Math.PI / 180;
const Marcha = { // reserva para quando as gravações não carregam: ângulos medidos em pessoas reais ao longo de um passo completo, de 5 em 5% (quadril, joelho, tornozelo)
  anda: [[31, 29, 25, 20, 14, 8, 2, -3, -7, -10, -10, -6, 2, 11, 19, 26, 31, 33, 33, 32], [5, 12, 18, 19, 17, 13, 9, 6, 5, 7, 13, 23, 37, 51, 60, 60, 52, 37, 19, 6], [0, -5, -4, 0, 3, 5, 7, 8, 9.5, 9, 5, -5, -17, -18, -10, -3, 0, 2, 2, 1]],
  corre: [[38, 37, 33, 26, 17, 8, 0, -6, -8, -5, 3, 13, 23, 33, 41, 46, 47, 46, 43, 40], [15, 28, 38, 42, 40, 33, 25, 18, 18, 27, 42, 60, 78, 92, 98, 94, 80, 58, 35, 19], [5, 12, 20, 25, 25, 18, 5, -12, -22, -24, -20, -12, -5, 0, 4, 6, 7, 7, 6, 5]],
  le(c, p) { p = (p - Math.floor(p)) * 20; const i = p | 0, f = p - i, a = c[(i + 19) % 20], b = c[i % 20], d = c[(i + 1) % 20], e = c[(i + 2) % 20]; return (b + .5 * f * (d - a + f * (2 * a - 5 * b + 4 * d - e + f * (3 * (b - d) + e - a)))) * GRAU; },
};
const Gente = {
  ok: false, base: 'gente/', M: {}, tx: {},
  CAB: ['short02', 'long01', 'afro01', 'short02', null, 'short04', 'ponytail01', 'bob01'],
  // textura da pele e ajuste de tom para cada opção de PELES
  TOM: [['a', 1.06, 1.05, 1.04], ['b', 1, 1, 1], ['b', .8, .69, .6], ['c', 2.5, 2.3, 2.05], ['c', 1.55, 1.42, 1.32], ['c', .95, .92, .9]],
  async carregar() {
    try {
      const J = await (await fetch(this.base + 'gente.json')).json(), dec = (s, T) => new T(Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer);
      for (const g of ['m', 'f']) {
        const o = J[g], G = this.M[g] = { ossos: o.ossos, cint: o.cintura, i: {}, p: {} }; o.ossos.forEach((b, k) => G.i[b[0]] = k); this.neutro(G);
        for (const k in o.partes) G.p[k] = o.partes[k].map(d => { if (!d) return null; const b = new THREE.BufferGeometry(), at = (n, a, t, z) => b.setAttribute(n, new THREE.BufferAttribute(a, t, z));
          at('position', Float32Array.from(dec(d.p, Int16Array), v => v / 15000), 3); at('normal', dec(d.n, Int8Array), 3, true); at('uv', dec(d.u, Uint16Array), 2, true); at('skinIndex', dec(d.si, Uint8Array), 4); at('skinWeight', dec(d.sw, Uint8Array), 4, true); if (d.z) at('zona', Float32Array.from(dec(d.z, Uint8Array)), 1); b.setIndex(new THREE.BufferAttribute(dec(d.i, Uint16Array), 1)); return b; });
      }
      try { const V = await (await fetch(this.base + 'mov.json')).json(), O = V.ossos.map(b => this.M.m.i[b]); for (const k in V.c) { const c = V.c[k]; c.q = dec(c.q, Int16Array); c.r = dec(c.r, Int16Array); } this.O = O; this.mov = V.c; } catch (e) { console.info('Gravações de movimento indisponíveis.', e.message); }
      // as texturas do jogador são pedidas antes de trocar o boneco, para ninguém aparecer sem pele
      this.ok = true;
    } catch (e) { console.info('Personagens detalhados indisponíveis, usando os simples.', e.message); }
  },
  img(n, cor) { return this.tx[n] ||= (() => { const t = new THREE.TextureLoader().load(this.base + n); if (cor) t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t; })(); },
  // correção que leva cada osso da pose original (braços abertos) para a pose neutra (braços ao longo do corpo)
  neutro(G) {
    const P = n => new THREE.Vector3(...G.ossos[G.i[n]].slice(2)), baixo = new THREE.Vector3(0, -1, 0); G.N = G.ossos.map(() => new THREE.Quaternion());
    for (const s of 'ED') for (const [a, b] of [['braco', 'ante'], ['ante', 'mao'], ['mao', 'dedos'], ['coxa', 'canela'], ['canela', 'pe']]) G.N[G.i[a + s]].setFromUnitVectors(P(b + s).sub(P(a + s)).normalize(), baixo);
    for (const s of 'ED') { const k = s === 'E' ? 1 : -1, y = new THREE.Vector3(0, 1, 0); G.N[G.i['ante' + s]].premultiply(new THREE.Quaternion().setFromAxisAngle(y, k * -.1)); G.N[G.i['mao' + s]].premultiply(new THREE.Quaternion().setFromAxisAngle(y, k * -.3)); }
    for (const s of 'ED') for (const n of ['dedos', 'dedos2', 'polegar']) G.N[G.i[n + s]].copy(G.N[G.i['mao' + s]]);
    G.Ni = G.N.map(q => q.clone().invert()); G.pai = G.ossos.map(o => o[1] ? G.i[o[1]] : -1);
    G.quadril = P('quadril').y; const c = P('coxaE'), k = P('canelaE'), t = P('peE'), d = P('pontaE');
    G.L1 = c.distanceTo(k); G.L2 = k.distanceTo(t); G.alt = c.y; G.ty = t.y; G.dq = G.quadril - c.y; G.pts = [[-.075, -t.y], [d.z - t.z + .02, -t.y], [d.z - t.z + .1, -t.y + .012]];
    // comprimento de uma passada, medido na própria animação: assim o pé não desliza no chão
    G.pas = {}; for (const [n, ap] of [['anda', .6], ['corre', .36]]) { const z = p => this.pe(G, Marcha.le(Marcha[n][0], p), Marcha.le(Marcha[n][1], p), Marcha.le(Marcha[n][2], p))[1]; G.pas[n] = (z(.06) - z(ap - .06)) / (ap - .12); }
  },
  pe(G, h, k, t) { // cinemática da perna: altura do ponto mais baixo do pé e posição para a frente, contadas do quadril
    const z = G.L1 * Math.sin(h) + G.L2 * Math.sin(h - k), y = -G.L1 * Math.cos(h) - G.L2 * Math.cos(h - k), a = h - k + t, c = Math.cos(a), s = Math.sin(a); let m = 9; for (const [pz, py] of G.pts) m = Math.min(m, y + py * c + pz * s); return [m, z];
  },
  // lê uma gravação no tempo u (0..1) e mistura em K (giros) e R (posição do corpo) com peso w
  toca(nome, u, g, K, R, w = 1, usa) {
    const c = this.mov[nome]; if (w <= .001) return; u = c.l ? u - Math.floor(u) : clamp(u, 0, 1); const x = Math.min(u * c.n, c.n - .0001), i = x | 0, f = x - i, O = this.O, n = O.length, q = c.q, S = 1 / 32767;
    for (let b = 0; b < n; b++) { if (usa && !usa(b)) continue; const a = (i * n + b) * 3, d = a + n * 3; let ax = q[a] * S, ay = q[a + 1] * S, az = q[a + 2] * S, aw = Math.sqrt(Math.max(0, 1 - ax * ax - ay * ay - az * az)), bx = q[d] * S, by = q[d + 1] * S, bz = q[d + 2] * S, bw = Math.sqrt(Math.max(0, 1 - bx * bx - by * by - bz * bz)), s = ax * bx + ay * by + az * bz + aw * bw < 0 ? -f : f, e = 1 - f;
      ax = ax * e + bx * s; ay = ay * e + by * s; az = az * e + bz * s; aw = aw * e + bw * s; const o = O[b] * 4; this.junta(K, o, ax, ay, az, aw, w); }
    if (R) { const a = i * 4, d = a + 4, y = g === 'f' ? 2 : 1; [[0, 3], [y, 4], [3, 5]].forEach(([k, o]) => R[o] += ((c.r[a + k] * (1 - f) + c.r[d + k] * f) / 1e4 - R[o]) * w); }
  },
  junta(K, o, x, y, z, w, p) { // mistura dois giros pelo caminho mais curto
    const s = K[o] * x + K[o + 1] * y + K[o + 2] * z + K[o + 3] * w < 0 ? -p : p, e = 1 - p; x = K[o] * e + x * s; y = K[o + 1] * e + y * s; z = K[o + 2] * e + z * s; w = K[o + 3] * e + w * s; const l = 1 / (Math.hypot(x, y, z, w) || 1); K[o] = x * l; K[o + 1] = y * l; K[o + 2] = z * l; K[o + 3] = w * l;
  },
  // ---------- materiais ----------
  vento: { value: 0 },
  mat(k, f) { return this.M['m' + k] ||= f(); },
  std(o) { return GFX.pbr ? new THREE.MeshStandardMaterial(o) : (delete o.normalMap, delete o.normalScale, delete o.roughness, delete o.envMapIntensity, delete o.metalness, new THREE.MeshLambertMaterial(o)); },
  pele(g, a) { const [t, r, v, b] = this.TOM[a]; return this.mat('p' + g + a, () => { const m = this.std({ map: this.img(`pele_${g}${t}.jpg`, 1), color: new THREE.Color().setRGB(r, v, b), roughness: .52, envMapIntensity: .75 }); if (GFX.pbr) m.onBeforeCompile = s => { s.uniforms.tec = { value: Texturas.tecido() }; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tec;').replace('#include <map_fragment>', '#include <map_fragment>\ndiffuseColor.rgb*=.8+.34*texture2D(tec,vMapUv*16.).g;');
      // luz que entra na pele e sai avermelhada na borda da sombra + leve brilho de contorno
      s.fragmentShader = s.fragmentShader.replace('#include <lights_fragment_end>', `#include <lights_fragment_end>
        #if NUM_DIR_LIGHTS > 0
        {float nl=dot(normal,directionalLights[0].direction);reflectedLight.directDiffuse+=diffuseColor.rgb*directionalLights[0].color*vec3(.34,.1,.055)*exp(-pow((nl-.05)/.33,2.))*.3;
        float bo=pow(1.-clamp(dot(normal,geometryViewDir),0.,1.),4.);reflectedLight.indirectDiffuse+=diffuseColor.rgb*vec3(1.,.72,.6)*bo*.5;}
        #endif`); }; m.customProgramCacheKey = () => 'pele'; return m; }); },
  estampa(k) { return this.tx['e' + k] ||= (() => { // desenho da camiseta: metade esquerda = frente, direita = costas
    const c = document.createElement('canvas'); c.width = 512; c.height = 256; const g = c.getContext('2d'); g.textAlign = 'center'; const T = (t, x, y, s, cor, f = 'Arial') => { g.fillStyle = cor; g.font = `bold ${s}px ${f}`; g.fillText(t, x, y); };
    if (k === 'policia') { T('POLÍCIA', 384, 92, 46, '#f2f4f5'); T('COSTA NEON', 384, 122, 20, '#ffd166'); T('POLÍCIA', 172, 88, 15, '#f2f4f5'); g.fillStyle = '#ffd166'; g.beginPath(); for (let i = 0; i < 10; i++) { const r = i % 2 ? 7 : 16, a = i * Math.PI / 5 - Math.PI / 2; g.lineTo(86 + Math.cos(a) * r, 86 + Math.sin(a) * r); } g.fill(); }
    else if (k === 'medico') { for (const [x, y, s] of [[384, 100, 30], [172, 84, 12]]) { g.fillStyle = '#d23a3a'; g.fillRect(x - s, y - s / 3, s * 2, s * 2 / 3); g.fillRect(x - s / 3, y - s, s * 2 / 3, s * 2); } T('RESGATE', 384, 164, 34, '#d23a3a'); }
    else if (k === 0) { T('COSTA', 128, 96, 34, '#fff3dc', 'Georgia'); T('NEON', 128, 126, 34, '#fff3dc', 'Georgia'); }
    else if (k === 1) { const q = g.createLinearGradient(0, 60, 0, 140); q.addColorStop(0, '#ffd166'); q.addColorStop(1, '#ff5a4e'); g.fillStyle = q; g.beginPath(); g.arc(128, 100, 40, 0, 7); g.fill(); g.fillStyle = '#ffffff'; for (let i = 0; i < 5; i++) g.fillRect(80, 104 + i * 8, 96, 1.5 + i * .8); }
    else if (k === 3) { g.fillStyle = 'rgba(30,40,60,.8)'; for (let i = 0; i < 9; i++) g.fillRect(0, 34 + i * 24, 512, 7); }
    else if (k === 4) { g.fillStyle = '#e9e6e0'; g.fillRect(0, 88, 512, 26); g.fillStyle = '#ff5a4e'; g.fillRect(0, 96, 512, 10); }
    else if (k === 6) { T('90', 384, 140, 96, '#e8e6e1', 'Impact'); T('90', 172, 88, 26, '#e8e6e1', 'Impact'); }
    else if (k === 7) { g.strokeStyle = 'rgba(255,255,255,.45)'; g.lineWidth = 3; for (let i = 0; i < 46; i++) { const x = (i * 97) % 512, y = (i * 61) % 256; g.beginPath(); g.ellipse(x, y, 17, 5, i, 0, 7); g.moveTo(x - 14 * Math.cos(i), y - 14 * Math.sin(i)); g.lineTo(x + 14 * Math.cos(i), y + 14 * Math.sin(i)); g.stroke(); } }
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t; })(); },
  roupa(g, a, uni) { const cam = { policia: '#1b3152', medico: '#f4f6f6' }[uni] || CAMISAS[a[3]], cal = { policia: '#141d2e', medico: '#b93434' }[uni] || CALCAS[a[4]], sap = uni ? '#1a1b1e' : ['#f2f2ee', '#8d4630', '#33373d'][(a[3] + a[4]) % 3], es = uni || a[3];
    return this.mat('r' + g + cam + cal + sap + es, () => { const m = this.std({ map: this.img(`roupa_${g}.jpg`, 1), normalMap: this.img(`roupa_${g}_n.jpg`), normalScale: new THREE.Vector2(1.1, 1.1), roughness: .86, envMapIntensity: .55 }), C = [cam, cal, sap].map((c, i) => new THREE.Color(c).multiplyScalar(i < 2 ? 1.45 : 1.1));
      m.onBeforeCompile = s => { s.uniforms.cz = { value: C }; s.uniforms.est = { value: this.estampa(es) }; s.uniforms.tec = { value: Texturas.tecido() };
        s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute float zona;varying float vZ;varying vec3 vP,vNr;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvZ=zona;vP=position;vNr=normal;');
        s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vZ;varying vec3 vP,vNr;uniform vec3 cz[3];uniform sampler2D est,tec;')
          .replace('#include <map_fragment>', `#include <map_fragment>
          vec3 cr=vZ<.5?cz[0]:vZ<1.5?cz[1]:cz[2];
          if(vZ<.5){float fr=step(0.,vNr.z);vec2 q=vec2((fr>.5?vP.x:-vP.x)/.5+.5,(vP.y-${g === 'm' ? '.95' : '.88'})/.6);vec4 e=texture2D(est,vec2(clamp(q.x,.01,.99)*.5+(1.-fr)*.5,clamp(q.y,.01,.99)));float bo=smoothstep(.12,.4,abs(vNr.z));cr=mix(cr,e.rgb*1.2,e.a*bo*step(abs(q.x-.5),.49)*step(abs(q.y-.5),.49));}
          float tr=texture2D(tec,vMapUv*(vZ<.5?34.:vZ<1.5?46.:20.)).r;cr*=vZ<1.5?.58+.72*tr:.8+.35*tr; // trama do tecido
          diffuseColor.rgb*=cr;`); }; m.customProgramCacheKey = () => 'roupa' + g; return m; }); },
  cabelo(h, c, lim) { return this.mat('c' + h + c + (lim || ''), () => { const k = new THREE.Color(CABELOS[c]); k.multiplyScalar(c === 0 ? 1.9 : 1.25); const m = this.std({ map: this.img(`cab_${h}.webp`, 1), color: k, roughness: .62, side: THREE.DoubleSide, alphaTest: GFX.pos ? .25 : .45, alphaToCoverage: GFX.pos, envMapIntensity: .5 });
      m.onBeforeCompile = s => { s.uniforms.tg = this.vento; s.uniforms.lim = { value: lim || 9 }; const comp = ['long01', 'ponytail01', 'bob01'].includes(h);
        s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nuniform float tg;varying float vY;').replace('#include <begin_vertex>', `#include <begin_vertex>
          vY=position.y;float cai=${comp ? 'smoothstep(1.62,1.25,position.y)' : 'smoothstep(1.7,1.85,position.y)*.12'};vec3 fase=modelMatrix[3].xyz;
          transformed+=cai*vec3(sin(tg*2.1+fase.x+position.y*7.)*.012+sin(tg*5.3+position.x*30.)*.004,0.,sin(tg*1.7+fase.z+position.y*5.)*.014);`);
        s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform float lim;varying float vY;').replace('#include <map_fragment>', 'if(vY>lim)discard;\n#include <map_fragment>');
        if (GFX.pbr) s.fragmentShader = s.fragmentShader.replace('#include <lights_fragment_end>', `#include <lights_fragment_end>
          #if NUM_DIR_LIGHTS > 0
          {vec3 cim=mat3(viewMatrix)*vec3(0.,1.,0.);vec3 T=normalize(cim-normal*dot(cim,normal)+normal*(texture2D(map,vMapUv).g-.5)*.35);vec3 HH=normalize(directionalLights[0].direction+geometryViewDir);float th=dot(T,HH),sn=sqrt(max(0.,1.-th*th));
          float lu=smoothstep(-.3,.4,dot(normal,directionalLights[0].direction));reflectedLight.directSpecular+=directionalLights[0].color*lu*(pow(sn,90.)*.05+pow(sn,18.)*diffuseColor.rgb*.45);} // brilho em faixa dos fios
          #endif`); }; m.customProgramCacheKey = () => 'cab' + ['long01', 'ponytail01', 'bob01'].includes(h); return m; }); },
  olhos(g, c) { return this.mat('o' + g + c, () => { const m = this.std({ map: this.img(`olhos_${g}.webp`, 1), roughness: .5, side: THREE.DoubleSide, alphaTest: .3, alphaToCoverage: GFX.pos }), k = new THREE.Color(CABELOS[c]).multiplyScalar(.75);
      m.onBeforeCompile = s => { s.uniforms.cs = { value: k }; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec3 cs;').replace('#include <map_fragment>', '#include <map_fragment>\nif(vMapUv.x>.5)diffuseColor.rgb=vMapUv.y>.5?cs:vec3(.02);').replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor=vMapUv.x>.5?.8:.07;'); }; m.customProgramCacheKey = () => 'olho'; return m; }); },
  // boné, quepe e cinto: peças rígidas presas nos ossos
  bone(cor, policia) { return cacheGeo['bone' + cor + policia] ||= (() => { const m = new Malha(), cop = new THREE.SphereGeometry(1, 22, 9, 0, Math.PI * 2, 0, 1.62), aba = new THREE.CylinderGeometry(1, 1, .05, 24, 1, false, -Math.PI / 2 - .08, Math.PI + .16);
      m.add(cop, cor, 0, 0, 0, { sx: .088, sy: policia ? .085 : .106, sz: .116 }).add(aba, policia ? '#0d1016' : cor, 0, .006, .062, { sx: .082, sy: .16, sz: .128, rx: .2 }).add(new THREE.SphereGeometry(.009, 8, 6), cor, 0, policia ? .085 : .105, 0);
      if (policia) m.add(new THREE.CylinderGeometry(.117, .092, .035, 28), cor, 0, .06, .006, { sz: 1.12, rx: .1 }).add(new THREE.CylinderGeometry(.0905, .0905, .024, 28), '#0d1016', 0, .018, .002, { sz: 1.235 }).add(new THREE.SphereGeometry(.016, 8, 8), '#ffd166', 0, .05, .122, { sz: .4 }); return m.geo(); })(); },
  cinto() { return cacheGeo.cinto ||= (() => { const m = new Malha(); m.add(new THREE.TorusGeometry(1, .09, 6, 34).rotateX(Math.PI / 2), '#0f1114', 0, 0, 0, { sx: .186, sy: .24, sz: .134 }).box('#c9a94e', 0, 0, .148, .05, .036, .012).box('#14161a', -.205, -.07, 0, .035, .14, .06).box('#1b1e23', .2, -.03, .02, .04, .07, .05).box('#1b1e23', .1, -.01, .125, .055, .06, .035).box('#1b1e23', -.1, -.01, .125, .05, .06, .035); return m.geo(); })(); },
};
const _e = new THREE.Euler(), _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion(), ESF_CORPO = new THREE.Sphere(new THREE.Vector3(0, .85, 0), 1.35);

class Humano {
  constructor(p) { this.p = p; this.g = p.g; this.fase = Math.random(); this.t = Math.random() * 50; this.s = Math.random() * 9; this.bl = 1; this.ag = 0; this.pou = 1; this.ta = 0; this.co = 0; this.dt = 0; this.lod = -1; }
  vestir(look, uni) {
    const k = look.join() + uni; if (k === this.k) return; this.k = k; const g = this.g_ = look[5] ? 'f' : 'm', G = Gente.M[g]; this.jeito = (look[2] + look[3] + look[4]) % 3 === 0;
    if (this.G !== G) { this.limpar(); this.G = G; this.r = new THREE.Group(); this.g.add(this.r); this.o = G.ossos.map((d, i) => { const b = new THREE.Bone(); const q = G.pai[i]; b.position.set(d[2], d[3], d[4]); if (q >= 0) b.position.sub(new THREE.Vector3(...G.ossos[q].slice(2))); return b; }); this.o.forEach((b, i) => (G.pai[i] < 0 ? this.r : this.o[G.pai[i]]).add(b));
      this.r.updateMatrixWorld(true); this.esq = new THREE.Skeleton(this.o, G.ossos.map(d => new THREE.Matrix4().makeTranslation(-d[2], -d[3], -d[4]))); this.n = this.o.length; this.T = new Float32Array(this.n * 3 + 6); this.ab = new Uint8Array(this.n); for (const k of ['A', 'B', 'K']) { this[k] = new Float32Array(this.n * 4); this.zera(this[k]); this[k + 'R'] = new Float32Array(6); } this.anim = undefined;
      const mk = () => { const m = new THREE.SkinnedMesh(new THREE.BufferGeometry(), matVC); m.bind(this.esq, new THREE.Matrix4()); m.boundingSphere = ESF_CORPO; m.castShadow = true; this.r.add(m); if (GFX.refl === 2) refletir(m); return m; }; this.m = { pele: mk(), roupa: mk(), olhos: mk(), cab: mk() }; this.m.olhos.castShadow = false;
      const a = this.p.arma, d = this.o[G.i.maoD]; d.add(a); const N = G.Ni[G.i.maoD]; a.quaternion.copy(N); a.position.set(0, .27, .0).applyQuaternion(N); a.scale.setScalar(1); }
    for (const x of this.ex || []) x.parent?.remove(x); this.ex = []; const bone = (geo, osso, x, y, z) => { const m = new THREE.Mesh(geo, matVC), b = this.o[G.i[osso]]; m.position.set(x, y, z); m.castShadow = true; b.add(m); this.ex.push(m); if (GFX.refl === 2) refletir(m); }, topo = .062;
    this.h = uni === 'policia' ? (look[5] ? 'ponytail01' : 'short02') : Gente.CAB[look[1]]; const comBone = uni === 'policia' || look[1] === 3;
    if (comBone) { bone(Gente.bone(uni === 'policia' ? '#16243a' : CAMISAS[(look[3] + 3) % 8], uni === 'policia'), 'cabeca', 0, topo, .004); }
    if (uni === 'policia') { const q = G.ossos[G.i.quadril]; bone(Gente.cinto(), 'quadril', 0, G.cint - .005 - q[3], (g === 'm' ? .031 : .023) - q[4]); if (g === 'f') this.ex.at(-1).scale.set(.95, 1, .9); }
    this.m.pele.material = Gente.pele(g, look[0]); this.m.roupa.material = Gente.roupa(g, look, uni); this.m.olhos.material = Gente.olhos(g, look[2]); if (this.h) this.m.cab.material = Gente.cabelo(this.h, look[2], comBone ? G.ossos[G.i.cabeca][3] + topo + .008 : 0); this.lod = -1; this.nivel(0);
  }
  nivel(l) { if (l === this.lod) return; this.lod = l; const P = this.G.p; this.m.pele.geometry = P.pele[l]; this.m.roupa.geometry = P.roupa[l]; this.m.olhos.geometry = P.olhos[0]; this.m.olhos.visible = l < 2; this.m.cab.visible = !!this.h; if (this.h) this.m.cab.geometry = P['cab_' + this.h][l]; }
  limpar() { if (!this.r) return; this.g.remove(this.r); this.esq.dispose(); this.ex = []; }

  zera(K) { K.fill(0); for (let i = 3; i < K.length; i += 4) K[i] = 1; }
  // corpo inteiro a partir das gravações: parado, andando, correndo, pulando, lutando, dançando...
  gravado(anim, v, co, mov) {
    const g = this.g_, K = this.K, R = this.KR, t = this.t, f = this.fase, G = Gente, anda = this.jeito ? 'anda2' : 'anda'; R.fill(0);
    if (mov < 1) { G.toca('parado', t / 7 * (.85 + this.s * .03) + this.s, g, K, R); if (this.pou < 1) { this.pou = Math.min(1, this.pou + this.dt * 1.25); G.toca('pouso', this.pou, g, K, R, clamp((1 - this.pou) * 4, 0, 1)); } }
    if (mov > 0) { const w = mov; if (co < 1) G.toca(anda, f, g, K, R, w); if (co > 0) G.toca('corre', f, g, K, R, co < 1 ? co * w : w);
      const e = this.esf * w; if (e > 0) { for (const s of 'ED') { const o = this.G.i['coxa' + s] * 4; K[o] *= 1 + e; const l = Math.hypot(K[o], K[o + 1], K[o + 2], K[o + 3]); for (let j = 0; j < 4; j++) K[o + j] /= l; } R[4] -= e * .05; } } // quanto mais rápido, maior a passada
    const C = { 6: 'danca', 13: 'break', 14: 'luta', 15: 'riso', 16: 'choro' }[anim]; if (C && mov < .5) { const c = G.mov[C]; G.toca(C, this.ta / c.d, g, K, R); }
    if (anim === 1 && co < .3) G.toca('pulo', .5 - this.vy / 10.8, g, K, R);
    if (anim === 2) { const q = (this.ta * 1.6 + (this.mao ? .92 : .2)) % 1.42 / 1.45; G.toca('soco', q, g, K, mov < .5 ? R : null, 1, mov < .5 ? null : b => b > 6); }
  }

  // escreve em T os ângulos (x,y,z) de cada osso; no fim ficam giro e posição do corpo todo
  pose(T, anim, v, dt, cam) {
    const G = this.G, I = G.i, R = this.n * 3, t = this.t, S = Math.sin, C = Math.cos; T.fill(0); const ab = this.ab, M = Gente.mov; ab.fill(0); this.zera(this.K); this.KR.fill(0); const p = (o, x = 0, y = 0, z = 0) => { ab[I[o]] = 1; const i = I[o] * 3; T[i] = x; T[i + 1] = y; T[i + 2] = z; }, mais = (o, x = 0, y = 0, z = 0) => { const i = I[o] * 3; T[i] += x; T[i + 1] += y; T[i + 2] += z; };
    const perna = (s, q, j, to, ab = 0) => { p('coxa' + s, -q, 0, ab); p('canela' + s, j); p('pe' + s, -to, 0, -ab); }, br = (s, x, ab, cot, gi = 0, pu = 0) => { const k = s === 'E' ? 1 : -1; p('braco' + s, x, gi * k, ab * k); p('ante' + s, -cot); p('mao' + s, pu); };
    let y = null; const parado = clamp(1 - v / .5, 0, 1), resp = S(t * 1.7) * .5 + .5;
    // --- base: em pé, andando ou correndo ---
    const co = this.co, mov = M ? clamp(v, 0, 1) : 1 - parado, Aw = clamp(.55 + .33 * v, .5, 1.2) * mov, Ac = clamp(.72 + .055 * v, .7, 1.12), f = this.fase, w = 2 * Math.PI; let chao = 9;
    if (M) { this.gravado(anim, v, co, mov); for (const [s, k] of [['E', 1], ['D', -1]]) { const m = anim === 2 || anim === 14 ? 1 : co * .7; p('dedos' + s, 0, 0, -k * (.28 + m * .6)); p('dedos2' + s, 0, 0, -k * (.3 + m)); } const re = S(t * 1.7) * .5 + .5; mais('peito', -re * .02 * parado); if (!anim) { const k = (1 - mov) * (this.pou < 1 ? 0 : 1); mais('cabeca', S(t * .5 + this.s) * .04 * k, S(t * .41 + this.s * 3) * .3 * k); mais('pescoco', 0, S(t * .41 + this.s * 3 - .2) * .16 * k); } }
    else {
    for (const [s, d] of [['E', 0], ['D', .5]]) {
      const w = Marcha.anda, r = Marcha.corre, q = f + d, h = lerp(Marcha.le(w[0], q) * Aw, Marcha.le(r[0], q) * Ac, co), j = lerp(Marcha.le(w[1], q) * lerp(.4, 1, mov) * Math.min(1, Aw + .15) * mov + .03, Marcha.le(r[1], q) * lerp(.75, 1, clamp((v - 2) / 4, 0, 1)), co), to = lerp(Marcha.le(w[2], q) * Aw, Marcha.le(r[2], q) * Ac, co);
      perna(s, h + parado * .02, j, to + parado * .01, (s === 'E' ? 1 : -1) * lerp(.035, .012, co)); chao = Math.min(chao, Gente.pe(G, h + parado * .02, j, to + parado * .01)[0]);
    }
    y = -chao; if (co) y += co * .05 * (.5 + .5 * C(4 * Math.PI * (f - .42)));
    const gp = C(w * (f - .9)) * lerp(.09 * Aw, .16, co) * mov, li = S(w * (f - .02)) * .045 * mov;
    p('quadril', lerp(.02, .1, co) * mov, -gp, li); p('coluna1', lerp(.01, .06, co) * mov, gp * .6, -li * .7); p('coluna2', .01 + resp * .012 * parado, gp * .7, -li * .4); p('peito', -.01 - resp * .022 + co * .05, gp * .55, 0); p('pescoco', .03 - co * .08, -gp * .4, 0); p('cabeca', -.03 - co * .1 + S(4 * Math.PI * f) * .012 * mov, -gp * .4, 0);
    const ba = C(w * (f - .93)), aw = .36 * Aw, ar = lerp(.5, .72, clamp((v - 3) / 4, 0, 1));
    for (const s of 'ED') { const k = s === 'E' ? -1 : 1, x = -lerp(ba * k * aw + .04 * mov, ba * k * ar - .18, co); br(s, x, lerp(.06, .13, co) + resp * .012 * parado, lerp(.22 + Math.max(0, ba * k) * .3 * mov, 1.5 + ba * k * .28, co), lerp(0, -.25, co), 0); p('dedos' + s, 0, 0, k * .28); p('dedos2' + s, 0, 0, k * .3); mais('clav' + s, 0, 0, resp * .012 * parado * -k); if (co > .3) p('dedos2' + s, 0, 0, k * .9 * co); }
    // parado: troca o peso de perna e olha em volta, cada pessoa no seu ritmo
    if (parado > 0) { const n = S(t * .35 + this.s) * .7 + S(t * .83 + this.s * 2) * .3, k = n * parado; T[R + 3] = k * .02; mais('quadril', 0, k * .05, k * .035); mais('coluna1', 0, -k * .03, -k * .03); for (const s of 'ED') mais('coxa' + s, 0, -k * .05, -k * .035 - k * .022); mais('cabeca', S(t * .5 + this.s) * .05 * parado, S(t * .41 + this.s * 3) * .28 * parado, 0); mais('pescoco', 0, S(t * .41 + this.s * 3 - .2) * .16 * parado, 0); }
    }
    // andando de lado ou de costas (mirando): o quadril vira para onde vai e o tronco compensa
    const lat = this.lat * mov; if (Math.abs(lat) > .01) { mais('quadril', 0, lat, 0); mais('coluna1', 0, -lat * .35, 0); mais('coluna2', 0, -lat * .35, 0); mais('peito', 0, -lat * .3, 0); }
    if (mov) { mais('quadril', 0, 0, -this.curva * .5); mais('cabeca', 0, clamp(this.curva, -.4, .4), 0); }
    // aterrissagem: dobra os joelhos e volta
    if (this.ag > 0 && anim !== 1 && (!M || mov > .5)) { const k = this.ag; for (const s of 'ED') { mais('coxa' + s, -k * .75); mais('canela' + s, k * 1.35); mais('pe' + s, -k * .6); } T[R + 4] -= (1 - C(k * .7)) * (G.L1 + G.L2) * 1.02; mais('coluna1', k * .35); }

    // --- gestos e situações ---
    if (anim === 1 && (!M || co >= .3)) { const sobe = clamp(this.vy / 5, -1, 1), a = sobe * .5 + .5; perna('E', lerp(.35, 1.15, a), lerp(.5, 1.5, a), lerp(-.1, -.4, a), .05); perna('D', lerp(.15, -.25, a), lerp(.45, .75, a), -.45, -.05); y = G.alt - .02; br('E', lerp(-.5, .5, a), lerp(.9, .4, a), .7); br('D', lerp(-.6, -1.3, a), lerp(.9, .45, a), .8); p('coluna1', .16); p('cabeca', lerp(.2, -.1, a)); }
    if (anim === 2 && !M) { const k = t * 2.1 % 1, dir = (t * 2.1 | 0) % 2 ? 1 : -1, b = k < .28 ? S(k / .28 * Math.PI / 2) : Math.pow(1 - (k - .28) / .72, 1.6), gu = [-1.05, .28, 2.05, .35]; for (const [s, q] of [['E', 1], ['D', -1]]) { const z = q === dir ? b : 0; br(s, lerp(gu[0], -1.5, z), lerp(gu[1], .02, z), lerp(gu[2], .08, z), lerp(gu[3], -.2, z)); p('dedos' + s, 0, 0, -q * 1); p('dedos2' + s, 0, 0, -q * 1.3); mais('clav' + s, 0, -q * z * .25); } mais('coluna1', .1, -dir * b * .22); mais('coluna2', .05, -dir * b * .3); mais('peito', .04, -dir * b * .3); mais('cabeca', 0, dir * b * .55); if (parado > .5) { perna('E', .35, .42, .07, .1); perna('D', -.12, .32, .4, -.1); y = -Gente.pe(G, .35, .42, .07)[0]; } }
    if (anim === 3) { br('D', -1.5, -.12, .1, 0, -.03); br('E', -1.36, -.5, .5, .25); mais('peito', .03, .12); mais('cabeca', .04, -.1); for (const [s, k] of [['E', 1], ['D', -1]]) { p('dedos' + s, 0, 0, -k * .9); p('dedos2' + s, 0, 0, -k * .9); } if (parado > .5) { perna('E', .26, .24, -.02, .1); perna('D', -.2, .12, .3, -.1); y = -Gente.pe(G, .26, .24, -.02)[0]; } }
    if (anim === 4) { T.fill(0); ab.fill(1); br('E', -.1, .75, .5, .3); br('D', .1, .5, .25); perna('E', .12, .3, -.5, .16); perna('D', .02, .06, -.55, -.12); p('cabeca', -.08, .5); p('coluna2', -.03, .04); T[R] = -Math.PI / 2 + .02; y = G.alt; T[R + 4] = .12; T[R + 5] = .9; }
    if (anim === 5) { const k = S(t * 9) * .012; br('E', -2.75 + k, .42, .75); br('D', -2.75 - k, .42, .75); mais('cabeca', .12); }
    if (anim === 6 && !M) { const b = t * 7.2 % (w * 8), m = b < w * 4, q = S(b), q2 = S(b / 2); // passo de dança: joelhos no tempo, quadril e braços em contratempo
      const j = .22 + .16 * C(b * 2), jE = j + Math.max(0, q2) * .5, jD = j + Math.max(0, -q2) * .5; perna('E', jE * .62, jE * 1.2, jE * .55, .12 + q2 * .05); perna('D', jD * .62, jD * 1.2, jD * .55, -.12 + q2 * .05); y = -Math.min(Gente.pe(G, jE * .62, jE * 1.2, jE * .55)[0], Gente.pe(G, jD * .62, jD * 1.2, jD * .55)[0]); T[R + 3] = q2 * .05;
      p('quadril', .05, q2 * .25, q2 * .12); p('coluna1', .04, -q2 * .15, -q2 * .14); p('coluna2', C(b * 2) * .05, -q2 * .2, -q2 * .08); p('peito', C(b * 2) * .07, -q2 * .2, 0); p('cabeca', C(b * 2) * .12, q2 * .2, q2 * .1); if (m) { br('E', -.9 - q * .5, .35, 1.6 + q * .3, .3); br('D', -.9 + q * .5, .35, 1.6 - q * .3, .3); } else { br('E', -2.5 + q * .2, .35 + q2 * .2, .6 + C(b) * .3); br('D', -2.5 - q * .2, .35 - q2 * .2, .6 - C(b) * .3); } }
    if (anim === 7) { p('bracoD', -.35, 0, -2.2); p('anteD', -.25, 0, -.45 + S(t * 8.5) * .38); p('maoD', 0, 0, S(t * 8.5 - .6) * .22); mais('clavD', 0, 0, -.2); mais('coluna2', 0, 0, .05); mais('cabeca', -.03, 0, -.06); }
    if (anim === 8) { perna('E', 2.1, 2.36, 0, .16); perna('D', 1.98, 2.5, .24, -.2); y = .125; p('quadril', -.28); p('coluna1', .3); p('coluna2', .22); p('peito', .12); p('cabeca', -.12 + S(t * .5) * .05, S(t * .3 + this.s) * .3); br('E', -1.05, .12, .75, -.35); br('D', -1.02, .14, .8, -.35); }
    if (anim === 9) { perna('E', 1.22, 1.62, .32, .2); perna('D', 1.22, 1.62, .32, -.2); y = .52; T[R + 5] = -.16; p('quadril', .2); p('coluna1', .16); p('coluna2', .12); p('peito', .06); p('cabeca', -.36); br('E', -1.12, .22, .42, -.2); br('D', -1.12, .22, .42, -.2); for (const [s, k] of [['E', 1], ['D', -1]]) { p('dedos' + s, 0, 0, -k * .8); p('dedos2' + s, 0, 0, -k * .8); } }
    if (anim === 11) { const g = this.vol || 0; perna('E', 1.42, 1.0, .1, .1); perna('D', 1.42, .92, .05, -.06); y = 0; p('quadril', -.22); p('coluna1', .06); p('coluna2', .06); p('peito', .05, -g * .08); p('cabeca', .02, g * .3); br('E', -.92 - g * .22, .06, .72, -.12); br('D', -.92 + g * .22, .06, .72, -.12); for (const [s, k] of [['E', 1], ['D', -1]]) { p('dedos' + s, 0, 0, -k * .7); p('dedos2' + s, 0, 0, -k * .8); } }
    if (anim === 12) { perna('E', 1.42, 1.0, .1, .1); perna('D', 1.45, 1.05, .1, -.08); y = 0; p('quadril', -.22); p('coluna1', .06); p('coluna2', .06); p('peito', .04); p('cabeca', .02 + S(t * .5) * .04, S(t * .33 + this.s) * .45); br('E', -.62, .1, .75, -.4); br('D', -.6, .1, .8, -.4); }
    if (anim === 10) { br('E', .52, -.18, .5, -.5); br('D', .52, -.18, .5, -.5); mais('coluna2', .1); mais('cabeca', .22); }
    if (y !== null) T[R + 4] += y - G.alt; else for (let i = 3; i < 6; i++) T[R + i] += this.KR[i]; return T;
  }
  posar(x, y, z, h, anim, v, dt) {
    const g = this.g, dx = x - (this.ux ?? x), dz = z - (this.uz ?? z), d = Math.hypot(dx, dz), dh = angDif(this.uh ?? h, h), G = this.G; this.t += dt; this.cont = (this.cont || 0) + 1;
    // direção do movimento em relação ao corpo
    let a = 0; if (d > .002 && d < 1.5) a = angDif(h, Math.atan2(dx, dz)); const tras = Math.abs(a) > 1.75; if (tras) a = angDif(Math.PI, a); this.lat = lerp(this.lat || 0, clamp(a, -1.1, 1.1), Math.min(1, dt * 9)); this.re = tras && anim === 3;
    this.curva = lerp(this.curva || 0, clamp(dh / Math.max(dt, .001) * Math.min(v, 6) * .02, -.3, .3), Math.min(1, dt * 6)); this.vy = lerp(this.vy || 0, clamp((y - (this.uy ?? y)) / Math.max(dt, .001), -8, 8), Math.min(1, dt * 14));
    this.vs = lerp(this.vs ?? v, v, Math.min(1, dt * 9)); if (v < .05 && this.vs < .06) this.vs = 0; const V = this.vs, M = Gente.mov, co = this.co = M ? clamp((V - 1.7) / 2.2, 0, 1) : clamp((V - 2.1) / 1.2, 0, 1), pas = M ? lerp(M[this.jeito ? 'anda2' : 'anda'].p[this.g_] * clamp(V, .3, 1), M.corre.p[this.g_] * (1 + 1.05 * (this.esf = clamp((V - 3.2) / 3.4, 0, 1) * .3)), co) : lerp(G.pas.anda * clamp(.55 + .33 * V, .5, 1.2), G.pas.corre * clamp(.72 + .055 * V, .7, 1.12), co); this.fase = (this.fase + (this.re ? -1 : 1) * V * dt / Math.max(pas, .4)) % 1; if (this.fase < 0) this.fase++;
    this.ux = x; this.uy = y; this.uz = z; this.uh = h; this.ag = Math.max(0, this.ag - dt * 3.4);
    // troca de movimento: guarda a pose de agora e mistura até a próxima
    if (anim !== this.anim) { if (this.anim === 1 && anim !== 4) { this.ag = .75; this.pou = 0; } if (this.anim !== undefined) { this.B.set(this.A); this.BR.set(this.AR); this.bl = 0; } this.anim = anim; this.ta = 0; if (anim === 2) this.mao = !this.mao; } this.ta += dt; this.dt = dt; this.bl = Math.min(1, this.bl + dt / (anim === 4 ? .5 : anim === 1 ? .12 : .24));
    g.position.set(x, y, z); g.rotation.y = h; const D = Humano.cam ? Humano.cam.distanceToSquared(g.position) : 0, L = GFX.refl === 2 ? 2 : GFX.pbr ? 1 : .5; this.nivel(D > 200 * L * L ? 2 : D > 30 * L * L ? 1 : 0);
    if (D > 2500 && this.cont % 3) return; // longe, atualiza em menos quadros
    const T = this.T, n = this.n, K = this.K, A = this.A, B = this.B, R = n * 3, k = this.bl * this.bl * (3 - 2 * this.bl); this.pose(T, anim, V, dt);
    // giro final de cada osso = gesto (se houver) ou gravação + ajustes, misturado com o movimento anterior
    for (let i = 0; i < n; i++) { const q = _q.setFromEuler(_e.set(T[i * 3], T[i * 3 + 1], T[i * 3 + 2], 'YZX')), o = i * 4; if (!this.ab[i]) q.multiply(_q2.fromArray(K, o)); if (this.bl < 1) { for (let j = 0; j < 4; j++) A[o + j] = B[o + j]; Gente.junta(A, o, q.x, q.y, q.z, q.w, k); } else q.toArray(A, o); }
    for (let i = 0; i < 6; i++) this.AR[i] = this.bl < 1 ? lerp(this.BR[i], T[R + i], k) : T[R + i];
    for (let i = 0; i < n; i++) { const q = this.o[i].quaternion.fromArray(A, i * 4), pa = G.pai[i]; q.multiply(G.N[i]); if (i === G.i.ombroE || i === G.i.ombroD) { const b = i + 1; _q.fromArray(A, b * 4).multiply(G.N[b]); q.identity().slerp(_q, .42); this.o[b].quaternion.copy(_q2.copy(q).invert().multiply(_q)); i++; continue; } if (pa >= 0) q.premultiply(G.Ni[pa]); }
    const r = this.AR; this.r.rotation.set(r[0], r[1], r[2]); this.r.position.set(r[3], r[4], r[5]);
  }
}
// motorista de trânsito: pessoa sentada "congelada" numa malha só (1 desenho por carro)
Gente.motorista = uni => { const k = 'mot' + uni + (uni ? '' : Math.random() * 5 | 0); return cacheGeo[k] ||= (() => {
  const L = limparAparencia(aparenciaAleatoria()); if (L[1] === 3) L[1] = 0; const P = { g: new THREE.Group(), arma: new THREE.Object3D() }, H = new Humano(P); H.vestir(L, uni); H.nivel(2); H.lod = 2; const cam = Humano.cam; Humano.cam = { distanceToSquared: () => 999 }; H.posar(0, 0, 0, 0, 11, 0, .5); Humano.cam = cam; P.g.updateMatrixWorld(true); H.esq.update();
  const m = new Malha(), v = new THREE.Vector3(), cor = new THREE.Color(), cam_ = { policia: '#1b3152', medico: '#f4f6f6' }[uni] || CAMISAS[L[3]];
  for (const [q, c] of [['pele', PELES[L[0]]], ['roupa', 0], ['cab', CABELOS[L[2]]]]) { const M = H.m[q]; if (!M.visible) continue; const g = M.geometry.clone(), p = new Float32Array(g.attributes.position.count * 3); for (let i = 0; i < p.length / 3; i++) { M.getVertexPosition(i, v); M.localToWorld(v); v.toArray(p, i * 3); } const z = g.attributes.zona, ix = g.index;
    for (const f of z ? [0, 1] : [0]) { const id = []; for (let i = 0; i < ix.count; i += 3) if (!z || (z.getX(ix.getX(i)) > .5 ? 1 : 0) === f) id.push(ix.getX(i), ix.getX(i + 1), ix.getX(i + 2)); const n = new THREE.BufferGeometry(); n.setAttribute('position', new THREE.BufferAttribute(p, 3)); n.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(p.length / 3 * 2), 2)); n.setIndex(id); n.computeVertexNormals(); m.add(n, z ? (f ? CALCAS[L[4]] : cam_) : c); } }
  H.esq.dispose(); return m.geo(); })(); };
Gente.carregar();

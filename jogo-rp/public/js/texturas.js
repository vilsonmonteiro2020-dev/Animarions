// Texturas de materiais desenhadas pelo próprio jogo (cor + relevo + aspereza), guardadas em camadas de uma textura só.
// Cada pedaço da cidade diz qual camada usa (Malha.c), e o desenho é aplicado em metros, sem esticar.
const CAM = { liso: 0, asfalto: 1, laje: 2, ondas: 3, grama: 4, areia: 5, telha: 6, madeira: 7, metal: 8, tijolo: 9, reboco: 10, painel: 11 };
const Texturas = {
  ESC: [3, 6, 4, 4, 3, 5, 2.4, 3, 2.4, 2.4, 4, 4], // tamanho de cada desenho, em metros
  riscos(T, sem, n, passo, larg) { // rachaduras que se emendam nas bordas
    const c = document.createElement('canvas'); c.width = c.height = T; const g = c.getContext('2d', { willReadFrequently: true }), r = semente(sem); g.fillStyle = '#000'; g.fillRect(0, 0, T, T); g.strokeStyle = '#fff'; g.lineCap = 'round';
    for (let k = 0; k < n; k++) { let x = r() * T, y = r() * T, a = r() * 6.3; const P = [[x, y]]; for (let i = 0; i < 26 + r() * 30; i++) { a += (r() - .5) * 1.1; x += Math.cos(a) * passo * T; y += Math.sin(a) * passo * T; P.push([x, y]); } g.lineWidth = larg * T * (.5 + r()); for (const dx of [-T, 0, T]) for (const dy of [-T, 0, T]) { g.beginPath(); for (const p of P) g.lineTo(p[0] + dx, p[1] + dy); g.stroke(); } }
    const d = g.getImageData(0, 0, T, T).data, o = new Float32Array(T * T); for (let i = 0; i < T * T; i++) o[i] = d[i * 4] / 255; return o;
  },
  folhas(T) { // capim: milhares de fios curtos
    const c = document.createElement('canvas'); c.width = c.height = T; const g = c.getContext('2d', { willReadFrequently: true }), r = semente(41); g.fillStyle = '#5d6a4e'; g.fillRect(0, 0, T, T); g.lineCap = 'round';
    const n = 5200; for (let k = 0; k < n; k++) { const x = r() * T, y = r() * T, a = r() * 6.3, l = T * (.012 + r() * .022), v = 70 + k / n * 130 + r() * 40, am = r() < .14 ? 34 : 0; g.strokeStyle = `rgb(${v * .86 + am},${v + am * .4},${v * .66})`; g.lineWidth = T / 512 * (1 + r() * 1.3); for (const dx of x < l ? [0, T] : x > T - l ? [0, -T] : [0]) for (const dy of y < l ? [0, T] : y > T - l ? [0, -T] : [0]) { g.beginPath(); g.moveTo(x + dx, y + dy); g.lineTo(x + dx + Math.cos(a) * l, y + dy + Math.sin(a) * l); g.stroke(); } }
    return g.getImageData(0, 0, T, T).data;
  },
  criar(relevo) {
    if (this.cor) return; const T = relevo === 2 ? 512 : relevo ? 384 : 256, Q = Ruido.T, n = 12, A = new Uint8Array(T * T * 4 * n), B = relevo ? new Uint8Array(T * T * 4 * n) : null, PI = Math.PI;
    const am = (c, u, v) => { u = (u - Math.floor(u)) * Q; v = (v - Math.floor(v)) * Q; const x = u | 0, y = v | 0, f = u - x, e = v - y, x1 = (x + 1) % Q, y1 = (y + 1) % Q; return (c[y * Q + x] * (1 - f) + c[y * Q + x1] * f) * (1 - e) + (c[y1 * Q + x] * (1 - f) + c[y1 * Q + x1] * f) * e; };
    const G = Ruido.gr, M = Ruido.me, F = Ruido.fi, az = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5; return s - Math.floor(s); }, sv = (a, b, x) => { x = clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); };
    const r1 = this.riscos(T, 5, 7, .012, .0022), r2 = this.riscos(T, 9, 4, .012, .0018), r3 = this.riscos(T, 15, 5, .01, .0014), gr = this.folhas(T);
    // cada função devolve [vermelho, verde, azul, altura, aspereza]
    const D = [
      (u, v) => { const k = .82 + am(M, u, v) * .12 + am(F, u, v) * .06; return [k, k, k, am(M, u, v) * .5 + am(F, u, v) * .2, .85]; },
      (u, v, i) => { const p = am(F, u * 2, v * 2), q = am(F, u * 3 + .3, v * 3), m = am(M, u, v), rem = sv(.6, .63, am(G, u + .2, v)), pe = sv(.66, .9, p), k = .56 + p * .26 + pe * .3 - rem * .1 + (m - .5) * .2 - r1[i] * .42; return [k, k * .995, k * .98, p * .7 + q * .35 + rem * .3 - r1[i] * 1.6, .93 - pe * .22 + rem * .03]; },
      (u, v, i) => { const x = u * 4, y = v * 4, X = x | 0, Y = y | 0, a = x - X, b = y - Y, j = Math.min(a, 1 - a, b, 1 - b), jt = 1 - sv(.008, .024, j), t = az(X, Y), m = am(M, u, v), s = sv(.62, .85, am(G, u * 2, v * 2)), ch = sv(.93, .97, az((u * 90 | 0) + 7, v * 90 | 0)) * .16, k = .73 + t * .12 + (m - .5) * .22 + am(F, u, v) * .1 - s * .14 - jt * .34 - ch - r2[i] * .3; return [k, k * .985, k * .95, t * .25 + m * .22 + am(F, u, v) * .14 - jt * 1.3 - r2[i] * .9, .9 - s * .08]; },
      (u, v) => { const x = u * 52, y = v * 52, X0 = x | 0, Y0 = y | 0; let d = 9, e = 9, cx = 0, cy = 0; for (let b = -1; b < 2; b++) for (let a = -1; a < 2; a++) { const X = X0 + a, Y = Y0 + b, p = (X + 52) % 52, q = (Y + 52) % 52, dx = X + .25 + az(p, q) * .5 - x, dy = Y + .25 + az(q + 60, p) * .5 - y, s = Math.max(Math.abs(dx), Math.abs(dy)); if (s < d) { e = d; d = s; cx = p; cy = q; } else if (s < e) e = s; }
        const U = cx / 52, V = cy / 52, on = V * 2 + .22 * Math.sin(U * PI * 2), pr = on - Math.floor(on) < .5, t = az(cx + 3, cy + 9), jt = 1 - sv(.03, .16, e - d), k = (pr ? .13 + t * .1 : .8 + t * .16) * (1 - jt * .55) + jt * .1; return [k, k * .985, k * .95, t * .3 + (1 - jt) * .8 + am(F, u, v) * .1, pr ? .5 : .72]; },
      (u, v, i) => { const s = am(M, u, v), q = am(G, u, v), k = .8 + s * .4; return [gr[i * 4] / 235 * k * (1 + sv(.55, .9, q) * .22), gr[i * 4 + 1] / 235 * k, gr[i * 4 + 2] / 235 * k * .95, gr[i * 4 + 1] / 255 * 1.6, .97]; },
      (u, v) => { const o = Math.sin(v * PI * 26 + am(G, u, v) * 11) * .5 + .5, f = am(F, u * 3, v * 3), c = sv(.9, .97, az(u * 170 | 0, v * 170 | 0)), k = .78 + o * .08 + f * .16 + (am(M, u, v) - .5) * .16 - c * .28; return [k, k * .985, k * .95, o * .55 + f * .4 + am(M, u, v) * .8, .97]; },
      (u, v) => { const x = u * 10, y = v * 6, X = x | 0, Y = y | 0, a = x - X, b = y - Y, t = az(X, Y), ca = Math.sin(a * PI), so = sv(0, .14, b), k = (.62 + t * .3) * (.6 + ca * .4) * (.62 + so * .38) + (am(M, u, v) - .5) * .22 - sv(.66, .85, am(G, u, v)) * .18; return [k * 1.05, k, k * .95, ca * 1.9 + (1 - b) * 1.3, .84]; },
      (u, v) => { const y = v * 12, Y = y | 0, b = y - Y, t = az(Y, 4), U = u + t, x = U * 2, X = Math.floor(x), jt = 1 - sv(.02, .07, Math.min(b, 1 - b)) * sv(.004, .012, Math.min(x - X, 1 - x + X)), ve = am(M, U * .25 + t, v * 3), fi = am(F, U * .12, v * 2 + t), k = .62 + t * .2 + ve * .16 + fi * .18 - jt * .45; return [k * 1.04, k, k * .92, fi * .4 + ve * .2 - jt * 1.4, .8]; },
      (u, v) => { const o = Math.sin(u * PI * 2 * 11), on = sv(-.5, .5, o), fe = sv(.6, .82, am(G, u, v) * .6 + am(M, u * 2, v * .5) * .4), k = .7 + on * .16 + am(F, u, v) * .06; return [lerp(k, .52, fe * .8), lerp(k, .33, fe * .8), lerp(k, .22, fe * .8), on * 2.6, .5 + fe * .4]; },
      (u, v) => { const y = v * 24, Y = y | 0, x = u * 10 + (Y % 2) * .5, X = Math.floor(x), a = x - X, b = y - Y, jt = 1 - sv(.02, .06, Math.min(a, 1 - a)) * sv(.06, .16, Math.min(b, 1 - b)), t = az((X + 10) % 10, Y), k = lerp(.62 + t * .28 + (am(F, u, v) - .5) * .16, .86, jt) + (am(M, u, v) - .5) * .12; return [k * 1.03, k * lerp(.95, 1, jt), k * lerp(.9, .97, jt), (1 - jt) * 1.5 + am(F, u, v) * .45, .92]; },
      (u, v, i) => { const m = am(M, u, v), f = am(F, u, v), q = am(M, u * 3, v * 2), k = .78 + (m - .5) * .16 + f * .1 + (q - .5) * .08 - r3[i] * .24; return [k, k * .99, k * .97, f * .55 + q * .8 - r3[i] * .8, .92]; },
      (u, v) => { const x = u * 3, y = v * 4, X = x | 0, Y = y | 0, a = x - X, b = y - Y, jt = 1 - sv(.004, .014, Math.min(a, 1 - a) * .75) * sv(.004, .014, Math.min(b, 1 - b)), t = az(X, Y + 20), s = az(u * 256 | 0, v * 256 | 0), k = .74 + t * .1 + (s - .5) * .2 + (am(M, u, v) - .5) * .12 - jt * .5; return [k, k, k, t * .15 - jt * 1.5 + s * .06, .52 + s * .16]; },
    ];
    const FO = [1.5, 2.4, 2.2, 2, 3, 2.4, 2.2, 1.8, 1.6, 2.2, 2, 2], h = new Float32Array(T * T);
    for (let l = 0; l < n; l++) { const f = D[l], o = l * T * T * 4, ru = B && new Uint8Array(T * T);
      for (let y = 0, i = 0; y < T; y++) for (let x = 0; x < T; x++, i++) { const c = f(x / T, y / T, i), a = o + i * 4; for (let k = 0; k < 3; k++) A[a + k] = clamp(c[k], 0, 1) * 255; A[a + 3] = 255; h[i] = c[3]; if (ru) ru[i] = clamp(c[4], 0, 1) * 255; }
      if (B) { const s = FO[l] * T / 512; for (let y = 0, i = 0; y < T; y++) for (let x = 0; x < T; x++, i++) { const L = y * T, dx = (h[L + (x + T - 1) % T] - h[L + (x + 1) % T]) * s, dy = (h[((y + T - 1) % T) * T + x] - h[((y + 1) % T) * T + x]) * s, w = 1 / Math.sqrt(dx * dx + dy * dy + 1), a = o + i * 4; B[a] = (dx * w * .5 + .5) * 255; B[a + 1] = (dy * w * .5 + .5) * 255; B[a + 2] = ru[i]; B[a + 3] = 255; } } }
    const mk = (d, cor) => { const t = new THREE.DataArrayTexture(d, T, T, n); t.format = THREE.RGBAFormat; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = relevo === 2 ? 8 : 4; if (cor) t.colorSpace = THREE.SRGBColorSpace; t.needsUpdate = true; return t; };
    this.cor = { value: mk(A, 1) }; this.rel = { value: B && mk(B) };
  },
  // coloca o desenho das camadas num material do three.js
  VERT: s => s.replace('#include <common>', '#include <common>\nattribute float camada;varying float vC;varying vec3 vOb,vNo;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvC=camada;vOb=position;vNo=normal;'),
  get GLSL() { return `
      precision highp sampler2DArray;varying float vC;varying vec3 vOb,vNo;uniform sampler2DArray tCor${GFX.pbr ? ',tRel' : ''};
      const float ESCM[12]=float[12](${this.ESC.map(e => e.toFixed(1)).join(',')});
      vec3 camUV(){vec3 a=abs(vNo);int l=int(vC+.5);vec2 q=a.y>.93?vOb.xz:a.x>a.z?vOb.zy:vOb.xy;return vec3(q/ESCM[l],float(l));}
      vec3 camNor(vec3 t){vec3 a=abs(vNo),T=a.y>.93?vec3(1.,0.,0.):a.x>a.z?vec3(0.,0.,1.):vec3(1.,0.,0.),B=a.y>.93?vec3(0.,0.,1.):vec3(0.,1.,0.);return normalize(vNo+T*t.x+B*t.y);}`; },
  // ---------- folhagem: desenho com recorte ----------
  folhagem() {
    const c = document.createElement('canvas'); c.width = 1024; c.height = 512; const g = c.getContext('2d'), r = semente(23);
    // ramo de folhas (metade esquerda)
    for (let k = 0; k < 250; k++) { const a = r() * 6.3, d = Math.sqrt(r()) * 205, x = 256 + Math.cos(a) * d, y = 256 + Math.sin(a) * d, l = 24 + r() * 20, v = 95 + k / 250 * 120 + r() * 38; g.save(); g.translate(x, y); g.rotate(a + (r() - .5) * 2); g.fillStyle = `rgb(${v * .92},${v},${v * .8})`; g.beginPath(); g.moveTo(-l, 0); g.quadraticCurveTo(0, -l * .62, l, 0); g.quadraticCurveTo(0, l * .62, -l, 0); g.fill(); g.strokeStyle = 'rgba(255,255,230,.3)'; g.lineWidth = 1.6; g.beginPath(); g.moveTo(-l, 0); g.lineTo(l, 0); g.stroke(); g.restore(); }
    // folha de palmeira (terceiro quarto): nervura e folíolos
    g.lineCap = 'round'; for (let k = 0; k < 78; k++) { const t = k / 78, y = 506 - t * 488, w = 118 * Math.pow(Math.sin(Math.min(1, t * .82 + .16) * Math.PI), .6) + 6; for (const s of [-1, 1]) { const v = 135 + r() * 90; g.strokeStyle = `rgb(${v * .95},${v},${v * .74})`; g.lineWidth = 5.4 - t * 2.4; g.beginPath(); g.moveTo(640, y); g.quadraticCurveTo(640 + s * w * .5, y - 26, 640 + s * w * (.82 + r() * .18), y - 6 - r() * 22); g.stroke(); } }
    g.strokeStyle = '#d8d49a'; g.lineWidth = 7; g.beginPath(); g.moveTo(640, 510); g.lineTo(640, 24); g.stroke();
    // casca (último quarto)
    for (let y = 0; y < 512; y += 2) for (let x = 768; x < 1024; x += 3) { const q = az2(x * .11, y * .02) * 60 + r() * 34 + (y % 42 < 5 ? -46 : 0), v = 168 + q * .7; g.fillStyle = `rgb(${v},${v * .97},${v * .92})`; g.fillRect(x, y, 3, 2); }
    function az2(a, b) { return Math.sin(a * 3 + Math.sin(b * 5) * 2) * .5 + Math.sin(a * 7.3 + b) * .5; }
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; const m = new THREE.MeshLambertMaterial({ vertexColors: true, map: t, side: THREE.DoubleSide, alphaTest: .42, alphaToCoverage: GFX.pos });
    m.onBeforeCompile = s => { s.uniforms.tg = GEo.tg; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nuniform float tg;').replace('#include <begin_vertex>', `#include <begin_vertex>
        #ifdef USE_INSTANCING
        {float q=instanceMatrix[3].x*.7+instanceMatrix[3].z*.4,k=smoothstep(1.6,7.,position.y);transformed.x+=k*(sin(tg*1.3+q)*.09+sin(tg*3.7+q+position.z*2.)*.035);transformed.z+=k*sin(tg*1.1+q*1.7+position.x)*.06;}
        #endif`); // luz igual dos dois lados da folha
      s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal=normalize(vNormal);'); };
    m.customProgramCacheKey = () => 'folha'; return m;
  },
  capim() { // tufos de capim
    const c = document.createElement('canvas'); c.width = 128; c.height = 64; const g = c.getContext('2d'), r = semente(3); for (let k = 0; k < 60; k++) { const x = 8 + r() * 112, v = 110 + r() * 110; g.fillStyle = `rgb(${v * .82},${v},${v * .5})`; const h = 26 + r() * 36, d = (r() - .5) * 26; g.beginPath(); g.moveTo(x - 2.4, 64); g.quadraticCurveTo(x, 64 - h * .6, x + d, 64 - h); g.quadraticCurveTo(x + 2, 64 - h * .5, x + 2.4, 64); g.fill(); }
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; const m = new THREE.MeshLambertMaterial({ map: t, side: THREE.DoubleSide, alphaTest: .4, alphaToCoverage: GFX.pos, color: '#b4d488' }); m.onBeforeCompile = s => { s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal=normalize(vNormal);'); }; m.customProgramCacheKey = () => 'capim'; return m;
  },
  tecido() { // trama da roupa e poros da pele, em cinza
    return this._t ||= (() => { const c = Ruido.fi, T = 128; return Ruido.tex(T, (x, y) => { const a = Math.sin((x + y) / T * Math.PI * 32), b = Math.sin((x - y) / T * Math.PI * 32), k = c[y * 2 * Ruido.T + x * 2]; return [150 + a * 38 + b * 26 + k * 40, 120 + k * 110, 128]; }); })();
  },
};

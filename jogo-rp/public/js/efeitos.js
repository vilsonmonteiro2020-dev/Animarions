// Efeitos gráficos escritos para o jogo: texturas de ruído, reflexo planar, partículas,
// chuva e pós-processamento (bloom, raios de luz, motion blur, color grading).
const GFX = { pbr: false, pos: false, refl: false }; // jogo.js define conforme a qualidade

// ---------- ruído procedural (textura que se repete sem emenda) ----------
const Ruido = {
  T: 256,
  campo(per, oit, sem) { // fbm de value noise; devolve alturas 0..1
    const T = this.T, h = new Float32Array(T * T), r = semente(sem); let amp = 1, tot = 0;
    for (let o = 0; o < oit; o++, per *= 2, amp *= .5) {
      const g = new Float32Array(per * per).map(r); tot += amp;
      for (let y = 0; y < T; y++) { const v = y / T * per, y0 = v | 0, fy = v - y0, sy = fy * fy * (3 - 2 * fy), y1 = (y0 + 1) % per;
        for (let x = 0; x < T; x++) { const u = x / T * per, x0 = u | 0, fx = u - x0, sx = fx * fx * (3 - 2 * fx), x1 = (x0 + 1) % per;
          h[y * T + x] += amp * lerp(lerp(g[y0 * per + x0], g[y0 * per + x1], sx), lerp(g[y1 * per + x0], g[y1 * per + x1], sx), sy); } }
    }
    let a = 1e9, b = -1e9; for (const v of h) { a = Math.min(a, v); b = Math.max(b, v); }
    return h.map(v => (v - a) / (b - a));
  },
  tex(T, fn, cor) {
    const d = new Uint8Array(T * T * 4); for (let i = 0; i < T * T; i++) { const c = fn(i % T, i / T | 0, i); d[i * 4] = c[0]; d[i * 4 + 1] = c[1]; d[i * 4 + 2] = c[2]; d[i * 4 + 3] = 255; }
    const t = new THREE.DataTexture(d, T, T); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 4; if (cor) t.colorSpace = THREE.SRGBColorSpace; t.needsUpdate = true; return t;
  },
  normal(h, T, f) { // altura -> normal map
    const a = (x, y) => h[((y + T) % T) * T + (x + T) % T];
    return this.tex(T, (x, y) => { const dx = (a(x - 1, y) - a(x + 1, y)) * f, dy = (a(x, y - 1) - a(x, y + 1)) * f, n = Math.hypot(dx, dy, 1); return [(dx / n * .5 + .5) * 255, (dy / n * .5 + .5) * 255, (1 / n * .5 + .5) * 255]; });
  },
  criar() {
    const T = this.T, grande = this.campo(4, 5, 3), fino = this.campo(64, 2, 5), medio = this.campo(16, 4, 8);
    this.base = this.tex(T, (x, y, i) => [grande[i] * 255, medio[i] * 255, fino[i] * 255]);
    this.albedo = this.tex(T, (x, y, i) => { const v = 205 + (medio[i] * .55 + fino[i] * .45) * 50; return [v, v, v]; }, true);
    this.rug = this.tex(T, (x, y, i) => { const v = 170 + (medio[i] * .6 + fino[i] * .4) * 85; return [v, v, v]; });
    this.nAsfalto = this.normal(fino.map((v, i) => v * .8 + medio[i] * .4), T, 3.2);
    this.nPiso = this.normal(medio.map((v, i) => v * .7 + fino[i] * .3), T, 1.6);
    this.nAreia = this.normal(medio.map((v, i) => Math.sin((i % T) / T * Math.PI * 24 + grande[i] * 9) * .22 + v * .9), T, 2.4);
  },
};

// ---------- material PBR para superfícies em coordenadas de mundo ----------
const GEo = { matR: { value: new THREE.Matrix4() }, tRefl: { value: null }, temR: { value: 0 }, molh: { value: .1 }, tRuido: { value: null } };
function matSuperficie(normalMap, forca, rug, asfalto) {
  if (!GFX.pbr) return matVC;
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, map: Ruido.albedo, normalMap, normalScale: new THREE.Vector2(forca, forca), roughnessMap: Ruido.rug, roughness: rug, metalness: 0, envMapIntensity: .35 });
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, GEo);
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;varying vec4 vR;uniform mat4 matR;').replace('#include <project_vertex>', '#include <project_vertex>\nvec4 mw=modelMatrix*vec4(transformed,1.);vW=mw.xyz;vR=matR*mw;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;varying vec4 vR;uniform sampler2D tRefl,tRuido;uniform float temR,molh;')
      .replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>
        float cima=smoothstep(.7,.95,normalize(vNormal*mat3(viewMatrix)).y);
        float gr=texture2D(tRuido,vW.xz/43.).r*.75+texture2D(tRuido,vW.xz/11.).g*.25;
        float poca=${asfalto ? 'cima*smoothstep(.66-molh*.4,.74-molh*.28,gr)' : '0.'};
        float umi=cima*clamp(molh*${asfalto ? '1.' : '.7'},0.,1.);
        diffuseColor.rgb*=(.86+.28*texture2D(tRuido,vW.xz/27.).g)*(1.-.42*max(poca,umi));
        roughnessFactor=mix(mix(roughnessFactor,.42,umi),.12,poca);`)
      .replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\nnormal=normalize(mix(normal,normalize(vNormal),poca*.93));');
    if (asfalto) s.fragmentShader = s.fragmentShader.replace('#include <opaque_fragment>', `
        vec3 vd=normalize(cameraPosition-vW);float fr=.16+.84*pow(1.-clamp(vd.y,0.,1.),3.);
        vec2 ru=vR.xy/vR.w+(texture2D(tRuido,vW.xz/9.).rg-.5)*vec2(.02,.035);
        outgoingLight=mix(outgoingLight,texture2D(tRefl,ru).rgb,temR*max(poca,umi*.35)*fr*.9);
        #include <opaque_fragment>`);
  };
  m.customProgramCacheKey = () => 'sup' + !!asfalto;
  return m;
}

// ---------- reflexo planar: a cidade é desenhada de novo, espelhada no chão ----------
const Reflexo = {
  cam: new THREE.PerspectiveCamera(), n: 0,
  criar(alta) { this.esc = alta ? .5 : .33; this.alta = alta; this.rt = new THREE.WebGLRenderTarget(64, 64, { type: THREE.HalfFloatType }); GEo.tRefl.value = this.rt.texture; this.cam.layers.set(1); },
  tam(w, h) { this.rt?.setSize(Math.max(16, w * this.esc | 0), Math.max(16, h * this.esc | 0)); },
  desenhar(ren, cena, cam) {
    if (!this.alta && this.n++ % 2) return; // no nível médio, metade dos quadros
    const c = this.cam, P = c.projectionMatrix, Y = .02; cam.updateMatrixWorld();
    const f = this._f ||= new THREE.Vector3(), a = this._a ||= new THREE.Vector3(); cam.getWorldDirection(f);
    c.position.set(cam.position.x, 2 * Y - cam.position.y, cam.position.z); c.up.set(0, 1, 0); a.copy(c.position).add(f.set(f.x, -f.y, f.z)); c.lookAt(a);
    c.near = cam.near; c.far = cam.far; c.updateMatrixWorld(); P.copy(cam.projectionMatrix);
    GEo.matR.value.set(.5, 0, 0, .5, 0, .5, 0, .5, 0, 0, .5, .5, 0, 0, 0, 1).multiply(P).multiply(c.matrixWorldInverse);
    // corta o que está abaixo do chão (plano próximo oblíquo)
    const pl = (this._p ||= new THREE.Plane()).set((this._u ||= new THREE.Vector3()).set(0, 1, 0), -Y).applyMatrix4(c.matrixWorldInverse), v = new THREE.Vector4(pl.normal.x, pl.normal.y, pl.normal.z, pl.constant), e = P.elements;
    const q = new THREE.Vector4((Math.sign(v.x) + e[8]) / e[0], (Math.sign(v.y) + e[9]) / e[5], -1, (1 + e[10]) / e[14]); v.multiplyScalar(2 / v.dot(q)); e[2] = v.x; e[6] = v.y; e[10] = v.z + 1; e[14] = v.w; c.projectionMatrixInverse.copy(P).invert();
    const t = GEo.temR.value, s = ren.shadowMap.autoUpdate; GEo.temR.value = 0; GEo.tRefl.value = null; ren.shadowMap.autoUpdate = false; ren.setRenderTarget(this.rt); ren.clear(); ren.render(cena, c); ren.setRenderTarget(null); ren.shadowMap.autoUpdate = s; GEo.temR.value = t; GEo.tRefl.value = this.rt.texture;
  },
};
const refletir = o => { o.layers.enable(1); return o; };

// ---------- partículas (uma única draw call) ----------
const Part = {
  MAX: 420, i: 0,
  criar(cena, max) {
    const n = this.MAX = max, g = this.g = new THREE.BufferGeometry(); this.d = Array.from({ length: n }, () => ({ v: 0 }));
    for (const [k, t] of [['position', 3], ['cor', 4], ['tam', 1]]) g.setAttribute(k, new THREE.BufferAttribute(new Float32Array(n * t), t).setUsage(THREE.DynamicDrawUsage));
    this.u = { esc: { value: 500 } };
    // premultiplicado: alfa 0 = luz somada (faísca), alfa 1 = fumaça opaca
    const m = new THREE.ShaderMaterial({ uniforms: this.u, transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor,
      vertexShader: 'attribute vec4 cor;attribute float tam;varying vec4 c;uniform float esc;void main(){c=cor;vec4 p=modelViewMatrix*vec4(position,1.);gl_PointSize=min(tam*esc/max(-p.z,.3),220.);gl_Position=projectionMatrix*p;}',
      fragmentShader: `varying vec4 c;void main(){float d=length(gl_PointCoord-.5)*2.;float a=smoothstep(1.,.1,d);gl_FragColor=c*a;
        #include <colorspace_fragment>
        }` });
    this.p = new THREE.Points(g, m); this.p.frustumCulled = false; cena.add(this.p);
  },
  // o: vel [x,y,z], vida, tam, cresce, cor, alfa, luz (soma), grav
  solta(x, y, z, o) { if (!this.ligado || !this.g) return; const p = this.d[this.i = (this.i + 1) % this.MAX]; Object.assign(p, { x, y, z, vx: 0, vy: 0, vz: 0, vida: 1, tam: .4, cresce: 1, alfa: .4, luz: 0, grav: 0 }, o); p.v = p.vida; p.c = (cacheCor[o.cor] ||= new THREE.Color(o.cor)); },
  passo(dt) {
    if (!this.g) return; const P = this.g.attributes.position.array, C = this.g.attributes.cor.array, S = this.g.attributes.tam.array;
    this.d.forEach((p, i) => { if (p.v <= 0) { S[i] = 0; C[i * 4 + 3] = C[i * 4] = C[i * 4 + 1] = C[i * 4 + 2] = 0; return; }
      p.v -= dt; p.vy -= p.grav * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; if (p.grav && p.y < .05) { p.y = .05; p.vy *= -.35; } p.tam += p.cresce * dt; const k = clamp(p.v / p.vida, 0, 1), a = p.alfa * k * Math.min(1, (1 - k) * 8 + .2), b = p.luz || (.45 + .55 * (1 - Mundo.noite));
      P[i * 3] = p.x; P[i * 3 + 1] = p.y; P[i * 3 + 2] = p.z; C[i * 4] = p.c.r * a * b; C[i * 4 + 1] = p.c.g * a * b; C[i * 4 + 2] = p.c.b * a * b; C[i * 4 + 3] = p.luz ? 0 : a; S[i] = p.tam; });
    for (const k in this.g.attributes) this.g.attributes[k].needsUpdate = true;
  },
  fumaca(x, y, z, cor = '#d9d9d6', o) { this.solta(x + rnd(-.2, .2), y, z + rnd(-.2, .2), { vx: rnd(-.5, .5), vy: rnd(.4, 1.1), vz: rnd(-.5, .5), vida: rnd(.7, 1.3), tam: .5, cresce: 1.9, cor, alfa: .34, ...o }); },
  faiscas(x, y, z, n) { for (let i = 0; i < n; i++) this.solta(x, y, z, { vx: rnd(-5, 5), vy: rnd(1, 5), vz: rnd(-5, 5), vida: rnd(.25, .6), tam: .11, cresce: -.05, cor: '#ffb347', alfa: 1, luz: 3, grav: 14 }); },
};
const cacheCor = {};

// ---------- chuva ----------
const Chuva = {
  criar(cena, n) {
    const p = new Float32Array(n * 6), r = semente(4); for (let i = 0; i < n; i++) { const x = r(), y = r(), z = r(); p.set([x, y, z, x, y, z + 2], i * 6); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3)); this.u = { t: { value: 0 }, c: { value: new THREE.Vector3() }, a: { value: 0 } };
    this.m = new THREE.LineSegments(g, new THREE.ShaderMaterial({ uniforms: this.u, transparent: true, depthWrite: false,
      vertexShader: 'uniform float t;uniform vec3 c;void main(){vec3 p=position;float f=step(1.5,p.z);p.z-=f*2.;vec3 b=vec3(26.,15.,26.);vec3 w=p*b;w.y-=t*17.;w.x+=t*1.5;w=mod(w-c,b)-b*.5+c;w.y+=3.+f*.55;w.x-=f*.05;gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);}',
      fragmentShader: 'uniform float a;void main(){gl_FragColor=vec4(.72,.82,.88,a*.34);}' })); this.m.frustumCulled = false; this.m.visible = false; cena.add(this.m);
  },
  passo(cam) { const a = Mundo.chuva; this.m.visible = a > .02; this.u.a.value = a; this.u.t.value = performance.now() / 1000 % 1000; this.u.c.value.copy(cam.position);
    if (a > .2) for (let k = 0; k < 2; k++) { const x = cam.position.x + rnd(-9, 9), z = cam.position.z + rnd(-9, 9); if (!Mundo.dentro(x, .5, z)) Part.solta(x, Mundo.chao(x, z) + .06, z, { vida: .22, tam: .08, cresce: .9, cor: '#cfe0e6', alfa: .3 }); } },
};

// ---------- pós-processamento ----------
const FILTROS = { // sombras, meios, luzes, saturação, contraste
  praia: ['Praia', [.97, 1.0, 1.05], [1.02, 1, .98], [1.05, 1.0, .93], 1.14, 1.07],
  natural: ['Natural', [1, 1, 1], [1, 1, 1], [1, 1, 1], 1, 1],
  cinema: ['Cinema', [.86, 1.02, 1.12], [1, .99, .98], [1.12, 1.01, .86], 1.02, 1.16],
  vibrante: ['Vibrante', [1, 1, 1.04], [1.02, 1.01, 1], [1.03, 1.02, 1], 1.36, 1.1],
  noir: ['Preto e branco', [1, 1, 1], [1, 1, 1], [1, 1, 1], 0, 1.25],
};
const Pos = {
  criar(ren, alta) {
    this.ren = ren; this.alta = alta; const H = THREE.HalfFloatType, rt = () => new THREE.WebGLRenderTarget(8, 8, { type: H, depthBuffer: false });
    this.cena = new THREE.WebGLRenderTarget(8, 8, { type: H, samples: alta ? 4 : 2 }); this.cena.depthTexture = new THREE.DepthTexture(8, 8, THREE.UnsignedIntType);
    this.b = [rt(), rt(), rt(), rt()]; this.raios = rt(); this.tela = new THREE.Mesh(new THREE.BufferGeometry().setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3))); this.tela.frustumCulled = false; this.sc = new THREE.Scene(); this.sc.add(this.tela); this.cam = new THREE.Camera();
    const mat = (u, f) => { const m = new THREE.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: Object.fromEntries(Object.entries(u).map(([k, v]) => [k, { value: v }])), vertexShader: 'varying vec2 u;void main(){u=position.xy*.5+.5;gl_Position=vec4(position.xy,0.,1.);}', fragmentShader: 'precision highp float;varying vec2 u;' + f }); return m; }, V2 = () => new THREE.Vector2(), T = this.cena.texture, D = this.cena.depthTexture;
    this.mClaro = mat({ t: T, px: V2() }, `uniform sampler2D t;uniform vec2 px;void main(){vec3 c=vec3(0.);for(int i=0;i<4;i++){vec2 o=vec2(i<2?-1.:1.,(i==0||i==2)?-1.:1.);c+=min(texture2D(t,u+o*px).rgb,vec3(6.));}c*=.25;float l=max(c.r,max(c.g,c.b));gl_FragColor=vec4(c*smoothstep(.82,1.5,l),1.);}`);
    this.mBlur = mat({ t: null, d: V2() }, 'uniform sampler2D t;uniform vec2 d;void main(){vec3 c=texture2D(t,u).rgb*.227;c+=(texture2D(t,u+d*1.385).rgb+texture2D(t,u-d*1.385).rgb)*.316;c+=(texture2D(t,u+d*3.231).rgb+texture2D(t,u-d*3.231).rgb)*.0703;gl_FragColor=vec4(c,1.);}');
    this.mRaios = mat({ z: D, sol: V2(), asp: 1 }, `uniform sampler2D z;uniform vec2 sol;uniform float asp;void main(){vec2 d=(sol-u)/22.;vec2 p=u+d*fract(sin(dot(gl_FragCoord.xy,vec2(12.98,78.23)))*43758.5);float a=0.,k=1.;
      for(int i=0;i<22;i++){vec2 q=(p-sol)*vec2(asp,1.);if(p.x>0.&&p.x<1.&&p.y>0.&&p.y<1.)a+=step(.99999,texture2D(z,p).x)*exp(-dot(q,q)*9.)*k;k*=.95;p+=d;}gl_FragColor=vec4(vec3(a/15.),1.);}`);
    this.mFim = mat({ t: T, z: D, b1: this.b[0].texture, b2: this.b[2].texture, r: this.raios.texture, inv: new THREE.Matrix4(), ant: new THREE.Matrix4(), foco: new THREE.Vector3(), blur: 0, bloom: 1, fr: 0, corSol: new THREE.Color(), som: new THREE.Vector3(1, 1, 1), mei: new THREE.Vector3(1, 1, 1), luz: new THREE.Vector3(1, 1, 1), sat: 1, con: 1, tempo: 0 }, `
      uniform sampler2D t,z,b1,b2,r;uniform mat4 inv,ant;uniform vec3 foco,corSol,som,mei,luz;uniform float blur,bloom,fr,sat,con,tempo;
      void main(){vec3 c=texture2D(t,u).rgb;
      if(blur>.001){vec4 w=inv*vec4(vec3(u,texture2D(z,u).x)*2.-1.,1.);w/=w.w;vec4 a=ant*w;vec2 v=(u-(a.xy/a.w*.5+.5))*blur*smoothstep(3.2,7.5,distance(w.xyz,foco));float l=length(v);v*=min(1.,.045/max(l,1e-5));
        if(l>.0008){float n=1.;for(int i=1;i<8;i++){vec2 p=u-v*float(i)/7.;c+=texture2D(t,p).rgb;n++;}c/=n;}}
      c+=(texture2D(b1,u).rgb*.55+texture2D(b2,u).rgb*.75)*bloom+texture2D(r,u).r*corSol*fr;
      c=mix(c,.72+.28*(1.-exp(-(c-.72)/.28)),step(.72,c));                     // ombro suave: não estoura o branco
      c=pow(clamp(c,0.,1.),vec3(1./2.2));                                      // grading em espaço perceptual
      float l=dot(c,vec3(.2126,.7152,.0722));vec3 g=mix(som,mei,smoothstep(0.,.45,l));g=mix(g,luz,smoothstep(.45,1.,l));c*=g;
      c=mix(vec3(l),c,sat);c=(c-.45)*con+.45;vec2 q=u-.5;c*=1.-dot(q,q)*.42;
      c+=(fract(sin(dot(gl_FragCoord.xy+tempo,vec2(12.98,78.23)))*43758.5)-.5)*.014;gl_FragColor=vec4(clamp(c,0.,1.),1.);}`);
    this.vp = new THREE.Matrix4();
  },
  tam(w, h) { if (!this.cena) return; this.w = w; this.h = h; this.cena.setSize(w, h); const q = (r, k) => r.setSize(Math.max(4, w / k | 0), Math.max(4, h / k | 0)); q(this.b[0], 4); q(this.b[1], 4); q(this.b[2], 14); q(this.b[3], 14); q(this.raios, 4); this.novo = true; },
  passe(m, alvo) { this.tela.material = m; this.ren.setRenderTarget(alvo); this.ren.render(this.sc, this.cam); },
  borrar(a, b, src) { const u = this.mBlur.uniforms; u.t.value = src; u.d.value.set(1 / a.width, 0); this.passe(this.mBlur, b); u.t.value = b.texture; u.d.value.set(0, 1 / a.height); this.passe(this.mBlur, a); },
  desenhar(cena, cam, fx, foco, dt) {
    const R = this.ren, U = this.mFim.uniforms; R.setRenderTarget(this.cena); R.clear(); R.render(cena, cam); this.info = { ...R.info.render };
    U.bloom.value = fx.bloom ? 1 : 0; if (fx.bloom) { this.mClaro.uniforms.px.value.set(1 / this.w, 1 / this.h); this.passe(this.mClaro, this.b[0]); this.borrar(this.b[0], this.b[1], this.b[0].texture); this.borrar(this.b[2], this.b[3], this.b[0].texture); }
    // raios de sol
    const s = (this._s ||= new THREE.Vector3()).copy(Mundo.cu.sol.value).multiplyScalar(500).add(cam.position).project(cam), d = cam.getWorldDirection(this._d ||= new THREE.Vector3()).dot(Mundo.cu.sol.value); let f = fx.volume ? clamp((d - .15) * 2.4, 0, 1) * (1 - Mundo.noite) * (1 - Mundo.chuva * .9) * (Mundo.cu.sol.value.y > -.05 ? 1 : 0) : 0;
    U.fr.value = f * .34; if (f > .01) { const r = this.mRaios.uniforms; r.sol.value.set(s.x * .5 + .5, s.y * .5 + .5); r.asp.value = this.w / this.h; this.passe(this.mRaios, this.raios); } U.corSol.value.copy(Mundo.sol.color);
    this.vp.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); if (this.novo) { U.ant.value.copy(this.vp); this.novo = false; } U.inv.value.copy(this.vp).invert(); U.blur.value = fx.blur ? clamp(.011 / Math.max(dt, .004), .15, 1) : 0; U.foco.value.set(foco.x, foco.y + 1, foco.z);
    const F = FILTROS[fx.filtro] || FILTROS.praia; U.som.value.fromArray(F[1]); U.mei.value.fromArray(F[2]); U.luz.value.fromArray(F[3]); U.sat.value = F[4]; U.con.value = F[5]; U.tempo.value = performance.now() % 977; this.passe(this.mFim, null); U.ant.value.copy(this.vp);
  },
};

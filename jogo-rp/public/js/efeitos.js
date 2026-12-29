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
    this.gr = grande; this.me = medio; this.fi = fino;
  },
};

// ---------- material PBR para superfícies em coordenadas de mundo ----------
const GEo = { matR: { value: new THREE.Matrix4() }, tRefl: { value: null }, temR: { value: 0 }, molh: { value: .1 }, chv: { value: 0 }, tg: { value: 0 }, tRuido: { value: null } };
function matSuperficie(asfalto) {
  if (!GFX.pbr) { const m = new THREE.MeshLambertMaterial({ vertexColors: true }); m.onBeforeCompile = s => { s.uniforms.tCor = Texturas.cor; s.vertexShader = Texturas.VERT(s.vertexShader); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>' + Texturas.GLSL).replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.rgb*=texture(tCor,camUV()).rgb*1.35;'); }; return m; }
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 0, envMapIntensity: .32 });
  m.onBeforeCompile = s => {
    s.uniforms.tCor = Texturas.cor; s.uniforms.tRel = Texturas.rel; s.vertexShader = Texturas.VERT(s.vertexShader);
    Object.assign(s.uniforms, GEo);
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;varying vec4 vR;uniform mat4 matR;').replace('#include <project_vertex>', '#include <project_vertex>\nvec4 mw=modelMatrix*vec4(transformed,1.);vW=mw.xyz;vR=matR*mw;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>${Texturas.GLSL}
varying vec3 vW;varying vec4 vR;uniform sampler2D tRefl,tRuido;uniform float temR,molh,chv,tg;
        vec2 onda(vec2 p,float s){vec2 c=floor(p),f=fract(p)-.5;float r=fract(sin(dot(c,vec2(12.98,78.23))+s)*43758.5),k=fract(tg*1.5+r);vec2 o=f-(vec2(r,fract(r*57.))-.5)*.5;float d=length(o);return o/max(d,.01)*sin((d-k*.45)*42.)*smoothstep(.09,0.,abs(d-k*.45))*(1.-k);}`)
      .replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>
        vec3 cu=camUV();vec4 tr=texture(tRel,cu);roughnessFactor=tr.b;vec3 tc=texture(tCor,cu).rgb;
        tc*=mix(1.,.72+.56*texture2D(tRuido,vOb.xz/31.+vOb.y/40.).g,.7);diffuseColor.rgb*=tc*1.42; // manchas grandes quebram a repetição
        ${asfalto ? `{vec2 f=abs(mod(vW.xz+${(H + CELL / 2).toFixed(1)},${CELL.toFixed(1)})-${(CELL / 2).toFixed(1)});float r=min(f.x,f.y),t=abs(abs(r-4.4)-.85); // marcas de pneu, óleo no meio da faixa e sujeira na sarjeta
          float sj=texture2D(tRuido,vW.xz/7.).g;diffuseColor.rgb*=1.-.2*smoothstep(.42,.08,t)*(.5+sj*.5)-.22*smoothstep(.5,.0,abs(r-4.4))*smoothstep(.45,.8,sj)-.25*smoothstep(8.2,9.,r)*step(r,9.2);}` : ''}
        float cima=smoothstep(.7,.95,normalize(vNormal*mat3(viewMatrix)).y);
        float gr=texture2D(tRuido,vW.xz/43.).r*.75+texture2D(tRuido,vW.xz/11.).g*.25;
        float poca=${asfalto ? 'cima*smoothstep(.66-molh*.4,.74-molh*.28,gr)' : '0.'};
        float dist_=distance(cameraPosition,vW);
        float baixo=cima*step(vW.y,.4)*step(vColor.g,vColor.r*1.03+${asfalto ? '1.' : '0.'});
        float umi=baixo*clamp((molh-.1)*${asfalto ? '1.15' : '.95'}*(.62+.6*texture2D(tRuido,vW.xz/19.).g),0.,1.);
        ${asfalto ? '' : 'poca=baixo*smoothstep(1.02-molh*.42,1.1-molh*.38,gr+.25);'}
        vec2 rip=chv>.05&&dist_<34.?(onda(vW.xz*1.7,0.)+onda(vW.xz*2.6+9.,3.))*chv*(1.-dist_/34.):vec2(0.);
        diffuseColor.rgb*=1.-.42*max(poca,umi);
        roughnessFactor=mix(mix(roughnessFactor,.42,umi),.12,poca);`)
      .replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\nnormal=normalize((viewMatrix*vec4(camNor(tr.xyz*2.-1.),0.)).xyz);normal=normalize(mix(normal,normalize(vNormal),max(poca*.93,umi*.5)));normal=normalize(normal+mat3(viewMatrix)*vec3(rip.x,0.,rip.y)*.35*max(poca,umi*.4));');
    s.fragmentShader = s.fragmentShader.replace('#include <opaque_fragment>', `
        vec3 vd=normalize(cameraPosition-vW);float fr=.16+.84*pow(1.-clamp(vd.y,0.,1.),3.);
        vec2 ru=vR.xy/vR.w+(texture2D(tRuido,vW.xz/9.).rg-.5)*vec2(.02,.035);
        ru+=rip*.022;
        if(temR>.5&&max(poca,umi)>.01){ // poça = espelho nítido; chão úmido = reflexo borrado e esticado para baixo
          float bo=(1.-poca)*clamp(9./dist_,.25,1.)*.05+.002;vec3 rr=texture2D(tRefl,ru).rgb*.28;
          rr+=(texture2D(tRefl,ru+vec2(0.,bo)).rgb+texture2D(tRefl,ru-vec2(0.,bo)).rgb)*.2+(texture2D(tRefl,ru+vec2(bo*.18,bo*2.1)).rgb+texture2D(tRefl,ru-vec2(bo*.18,bo*2.1)).rgb)*.16;
          outgoingLight=mix(outgoingLight,rr,max(poca,umi*.72)*clamp(fr*1.15,0.,.92));}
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
// luz dos postes em qualquer ponto: a malha da cidade se repete, então dá pra calcular direto no shader
const GLSL_POSTES = `float postes(vec3 w){vec2 m=w.xz+${H.toFixed(1)};if(m.x<0.||m.y<0.||m.x>${(H*2).toFixed(1)}||m.y>${(H*2).toFixed(1)})return 0.;
  vec2 p=mod(m,${CELL.toFixed(1)})-${(CELL/2).toFixed(1)};if(p.x<0.&&abs(p.x)>abs(p.y)||p.y>0.&&abs(p.y)>=abs(p.x))p=-p;
  vec2 d=min(abs(p-vec2(32.,10.)),vec2(99.));float a=dot(d,d),b=dot(p-vec2(10.,-32.),p-vec2(10.,-32.));float h=w.y-5.6;return exp(-sqrt(min(a,b)+h*h)*.42);}`;
const Chuva = {
  criar(cena, n) {
    // cada gota é uma fita fina virada para a câmera; "l" sorteia a camada (perto ou longe)
    const p = new Float32Array(n * 12), q = new Float32Array(n * 12), ix = [], r = semente(4);
    for (let i = 0; i < n; i++) { const x = r(), y = r(), z = r(), l = r(); for (let k = 0; k < 4; k++) { p.set([x, y, z], i * 12 + k * 3); q.set([k & 1 ? 1 : -1, k >> 1, l], i * 12 + k * 3); } const b = i * 4; ix.push(b, b + 1, b + 2, b + 1, b + 3, b + 2); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('q', new THREE.BufferAttribute(q, 3)); g.setIndex(ix);
    this.u = { t: { value: 0 }, c: { value: new THREE.Vector3() }, a: { value: 0 }, noite: { value: 0 }, hor: { value: new THREE.Color() } };
    this.m = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: this.u, transparent: true, depthWrite: false, side: THREE.DoubleSide,
      vertexShader: `uniform float t,a,noite;uniform vec3 c;attribute vec3 q;varying float o,l,b;${GLSL_POSTES}
        void main(){float f=step(.55,q.z);vec3 b3=mix(vec3(20.,13.,20.),vec3(64.,26.,64.),f);float v=mix(15.,19.,fract(q.z*7.));
        vec3 w=position*b3;w.y-=t*v;w.x+=t*2.2+sin(t*.3)*2.;w=mod(w-c,b3)-b3*.5+c;w.y+=b3.y*.28;
        vec3 eixo=normalize(vec3(-2.2,v,0.)),lado=normalize(cross(eixo,cameraPosition-w));float comp=mix(.55,1.1,f);
        l=postes(w)*noite;float d=distance(w,cameraPosition),lar=mix(.0055,.013,f),mn=d*.0011;w+=eixo*q.y*comp+lado*q.x*max(lar,mn);b=q.x; // nunca mais fina que ~1 pixel
        o=step(fract(q.z*13.7),a+.05)*(.35+.65*q.y)*smoothstep(.6,2.2,d)*(1.-smoothstep(b3.x*.32,b3.x*.5,d))*step(0.,w.y);
        gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);}`,
      fragmentShader: 'uniform vec3 hor;varying float o,l,b;void main(){gl_FragColor=vec4(hor*.7+.22+vec3(1.,.74,.42)*max(l,0.)*2.4,clamp(o,0.,1.)*max(1.-b*b,0.)*(.4+clamp(l,0.,1.)*.5));}' })); this.m.frustumCulled = false; this.m.visible = false; cena.add(this.m); this.n = n;
  },
  passo(cam, dt, liga) { const a = Mundo.chuva; this.m.visible = a > .02 && liga; this.u.a.value = a; this.u.t.value = performance.now() / 1000 % 1000; this.u.c.value.copy(cam.position); this.u.noite.value = Mundo.noite; this.u.hor.value.copy(Mundo.cu.hor.value);
    if (a < .15 || !liga) return; const f = cam.getWorldDirection(this._d ||= new THREE.Vector3());
    for (let k = Math.min(5, a * dt * (this.n > 1000 ? 170 : 70) + Math.random()) | 0; k--;) { const d = rnd(3.5, 16), g = Math.atan2(f.x, f.z) + rnd(-.8, .8), x = cam.position.x + Math.sin(g) * d, z = cam.position.z + Math.cos(g) * d; if (Mundo.dentro(x, .5, z)) continue; const y = Mundo.chao(x, z) + .04;
      Part.solta(x, y, z, { vida: .16, tam: .06, cresce: 1.1, cor: '#dbe8ec', alfa: .34 }); Part.solta(x, y, z, { vx: rnd(-.8, .8), vy: rnd(1.1, 2), vz: rnd(-.8, .8), vida: .24, tam: .035, cresce: 0, cor: '#eaf4f6', alfa: .7, grav: 11 }); } },
};

// ---------- pós-processamento ----------
const FILTROS = { // sombras, meios, luzes, saturação, contraste
  praia: ['Praia', [.97, 1.0, 1.05], [1.02, 1, .98], [1.05, 1.0, .93], 1.14, 1.07],
  natural: ['Natural', [1, 1, 1], [1, 1, 1], [1, 1, 1], 1, 1],
  cinema: ['Cinema', [.86, 1.02, 1.12], [1, .99, .98], [1.12, 1.01, .86], 1.02, 1.16],
  vibrante: ['Vibrante', [1, 1, 1.04], [1.02, 1.01, 1], [1.03, 1.02, 1], 1.36, 1.1],
  noir: ['Preto e branco', [1, 1, 1], [1, 1, 1], [1, 1, 1], 0, 1.25],
};
// estilos no espírito do ReShade: nitidez (CAS), vibração, claridade, aberração cromática e barras de cinema
const RESHADE = { // nome, descrição, nitidez, vibração, claridade, aberração, barras
  desligado: ['Desligado', 'Imagem original', 0, 0, 0, 0, 0], realista: ['Realista', 'Nítido e natural', .5, .1, .25, .0003, 0], nitido: ['Ultra nítido', 'Mais detalhe e contraste', 1, .08, .6, 0, 0],
  neon: ['Neon', 'Cores fortes, ótimo à noite', .6, .55, .4, .0016, 0], cinema: ['Filme', 'Barras pretas e lente antiga', .35, .05, .35, .0022, .1],
};
const Pos = {
  criar(ren, alta) {
    this.ren = ren; this.alta = alta; const H = THREE.HalfFloatType, rt = () => new THREE.WebGLRenderTarget(8, 8, { type: H, depthBuffer: false });
    this.cena = new THREE.WebGLRenderTarget(8, 8, { type: H, samples: alta ? 4 : 2 }); this.cena.depthTexture = new THREE.DepthTexture(8, 8, THREE.UnsignedIntType); this.ldr = new THREE.WebGLRenderTarget(8, 8, { depthBuffer: false }); this.ao = [0, 1].map(() => new THREE.WebGLRenderTarget(8, 8, { depthBuffer: false }));
    this.b = [rt(), rt(), rt(), rt()]; this.raios = rt(); this.tela = new THREE.Mesh(new THREE.BufferGeometry().setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3))); this.tela.frustumCulled = false; this.sc = new THREE.Scene(); this.sc.add(this.tela); this.cam = new THREE.Camera();
    const mat = (u, f) => { const m = new THREE.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: Object.fromEntries(Object.entries(u).map(([k, v]) => [k, { value: v }])), vertexShader: 'varying vec2 u;void main(){u=position.xy*.5+.5;gl_Position=vec4(position.xy,0.,1.);}', fragmentShader: 'precision highp float;varying vec2 u;' + f }); return m; }, V2 = () => new THREE.Vector2(), T = this.cena.texture, D = this.cena.depthTexture;
    this.mClaro = mat({ t: T, px: V2() }, `uniform sampler2D t;uniform vec2 px;void main(){vec3 c=vec3(0.);for(int i=0;i<4;i++){vec2 o=vec2(i<2?-1.:1.,(i==0||i==2)?-1.:1.);c+=min(texture2D(t,u+o*px).rgb,vec3(6.));}c*=.25;float l=max(c.r,max(c.g,c.b));gl_FragColor=vec4(c*smoothstep(1.,1.8,l),1.);}`);
    this.mBlur = mat({ t: null, d: V2() }, 'uniform sampler2D t;uniform vec2 d;void main(){vec4 c=texture2D(t,u)*.2268;c+=(texture2D(t,u+d*1.385)+texture2D(t,u-d*1.385))*.3162;c+=(texture2D(t,u+d*3.231)+texture2D(t,u-d*3.231))*.0704;gl_FragColor=c;}');
    this.mRaios = mat({ z: D, sol: V2(), asp: 1 }, `uniform sampler2D z;uniform vec2 sol;uniform float asp;void main(){vec2 d=(sol-u)/22.;vec2 p=u+d*fract(sin(dot(gl_FragCoord.xy,vec2(12.98,78.23)))*43758.5);float a=0.,k=1.;
      for(int i=0;i<22;i++){vec2 q=(p-sol)*vec2(asp,1.);if(p.x>0.&&p.x<1.&&p.y>0.&&p.y<1.)a+=step(.99999,texture2D(z,p).x)*exp(-dot(q,q)*9.)*k;k*=.95;p+=d;}gl_FragColor=vec4(vec3(a/15.),1.);}`);
    // névoa volumétrica: caminha pelo ar somando densidade (ruído + altura) e a luz que chega em cada ponto
    this.nev = [rt(), rt()]; const PS = alta ? 16 : 9;
    this.mNevoa = mat({ z: D, tRuido: Ruido.base, inv: new THREE.Matrix4(), cam: new THREE.Vector3(), sol: new THREE.Vector3(), hor: new THREE.Color(), corSol: new THREE.Color(), den: 0, noite: 0, tg: 0, lz: 1 }, `uniform float lz;uniform sampler2D z,tRuido;uniform mat4 inv;uniform vec3 cam,sol,hor,corSol;uniform float den,noite,tg;${GLSL_POSTES}
      void main(){vec4 w=inv*vec4(vec3(u,texture2D(z,u).x)*2.-1.,1.);vec3 r=w.xyz/w.w-cam;float D=length(r);r/=D;D=min(D,150.);
      float j=fract(52.9829*fract(dot(gl_FragCoord.xy,vec2(.06711,.00583)))),T=1.,ant=0.;vec3 L=vec3(0.);
      float s=max(dot(r,sol),0.);vec3 amb=hor*(.55-noite*.1)+corSol*(pow(s,6.)*.5+.06)*(1.-noite);
      for(int i=0;i<${PS};i++){float k=(float(i)+j)/${PS}.;float d=D*k*k;float dx=max(d-ant,0.);ant=d;vec3 p=cam+r*d;
        float n=texture2D(tRuido,p.xz/74.+vec2(tg*.012,tg*.005)+p.y*.013).r*.7+texture2D(tRuido,p.xz/23.-tg*.02+p.y*.03).g*.3;
        float q=den*exp(-max(p.y,0.)*.17)*smoothstep(.22,.85,n)*2.1;float a=exp(-q*dx);
        L+=T*(1.-a)*amb;L+=T*vec3(1.,.72,.4)*postes(p)*noite*lz*min(dx,5.)*(.028+q*1.6);T*=a;}
      gl_FragColor=vec4(L,T);}`);
    // oclusão ambiente: escurece cantos e contatos (pé no chão, embaixo dos carros) medindo a profundidade em volta de cada ponto
    this.mAO = mat({ z: D, pi: new THREE.Matrix4(), esc: V2(), nf: V2() }, `uniform sampler2D z;uniform mat4 pi;uniform vec2 esc,nf;
      vec3 P(vec2 q){vec4 w=pi*vec4(vec3(q,texture2D(z,q).x)*2.-1.,1.);return w.xyz/w.w;}
      void main(){vec3 p=P(u);float d=-p.z;if(d>70.){gl_FragColor=vec4(1.);return;}vec3 a=dFdx(p),b=dFdy(p),n=normalize(cross(a,b));float j=6.283*fract(52.9829*fract(dot(gl_FragCoord.xy,vec2(.06711,.00583))));
      float o=0.;for(int i=0;i<${alta ? 12 : 7};i++){float k=(float(i)+.5)/${alta ? '12.' : '7.'},g=float(i)*2.3999+j;vec2 q=u+vec2(cos(g),sin(g))*esc*min(k*.62/d,.16);vec3 v=P(q)-p;float l=dot(v,v);o+=max(0.,dot(v,n)-.018-d*.0022)/(l+.012)*smoothstep(.75,.0,l);}
      gl_FragColor=vec4(vec3(clamp(1.-o*${alta ? '.105' : '.18'}*smoothstep(70.,35.,d),0.,1.)),1.);}`);
    // última etapa: suaviza serrilhado, dá nitidez e aplica o estilo escolhido
    this.mShade = mat({ t: this.ldr.texture, z: D, px: V2(), nit: 0, vib: 0, cla: 0, cro: 0, bar: 0, aa: 1, foc: 0, dist: 5, nf: V2(), asp: 1 }, `uniform sampler2D t,z;uniform vec2 px,nf;uniform float nit,vib,cla,cro,bar,aa,foc,dist,asp;
      float lu(vec3 c){return dot(c,vec3(.299,.587,.114));}float prof(vec2 q){float v=texture2D(z,q).x*2.-1.;return 2.*nf.x*nf.y/(nf.y+nf.x-v*(nf.y-nf.x));}
      void main(){vec3 c=texture2D(t,u).rgb,n=texture2D(t,u+vec2(0.,px.y)).rgb,s=texture2D(t,u-vec2(0.,px.y)).rgb,e=texture2D(t,u+vec2(px.x,0.)).rgb,w=texture2D(t,u-vec2(px.x,0.)).rgb;vec3 mn=min(c,min(min(n,s),min(e,w))),mx=max(c,max(max(n,s),max(e,w)));
      if(aa>.5){float a=lu(texture2D(t,u+px*vec2(-1.,1.)).rgb),b=lu(texture2D(t,u+px).rgb),d=lu(texture2D(t,u-px).rgb),f=lu(texture2D(t,u+px*vec2(1.,-1.)).rgb),m=lu(c),lo=min(m,min(min(a,b),min(d,f))),hi=max(m,max(max(a,b),max(d,f)));
        if(hi-lo>max(.045,hi*.11)){vec2 v=vec2(-((a+b)-(d+f)),(a+d)-(b+f));v=clamp(v/(min(abs(v.x),abs(v.y))+max((a+b+d+f)*.03125,.0078)),-6.,6.)*px;vec3 A=.5*(texture2D(t,u+v*(1./3.-.5)).rgb+texture2D(t,u+v*(2./3.-.5)).rgb),B=A*.5+.25*(texture2D(t,u-v*.5).rgb+texture2D(t,u+v*.5).rgb);float l=lu(B);c=(l<lo||l>hi)?A:B;}}
      if(foc>.01){float d=prof(u),k=clamp((d-dist*1.35)/(dist*3.),0.,1.)*foc;if(k>.02){vec3 q=c;float W=1.;for(int i=0;i<14;i++){float r=sqrt((float(i)+.5)/14.)*k*.0085,g=float(i)*2.3999;vec2 p=u+vec2(cos(g)/asp,sin(g))*r;float dq=prof(p),pe=step(dist*1.2,dq);vec3 x=texture2D(t,p).rgb;pe*=1.+2.*smoothstep(.75,1.,lu(x));q+=x*pe;W+=pe;}c=q/W;}}
      if(cro>0.){vec2 q=u-.5,o=q*dot(q,q)*cro*14.;c.r=mix(c.r,texture2D(t,u+o).r,.85);c.b=mix(c.b,texture2D(t,u-o).b,.85);}
      if(nit>0.){vec3 a=sqrt(clamp(min(mn,1.-mx)/max(mx,vec3(.001)),0.,1.))*(-.2*nit)*(1.-foc*.5);c=clamp((c+(n+s+e+w)*a)/(1.+4.*a),0.,1.);}
      if(cla>0.){vec3 g=(texture2D(t,u+px*vec2(9.,4.)).rgb+texture2D(t,u-px*vec2(9.,4.)).rgb+texture2D(t,u+px*vec2(-4.,9.)).rgb+texture2D(t,u-px*vec2(-4.,9.)).rgb)*.25;float l=lu(c);c+=(l-lu(g))*cla*.45*(1.-abs(l*2.-1.));}
      float l=lu(c),sa=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));c=mix(vec3(l),c,1.+vib*(1.-sa)*1.3);
      c*=step(bar,u.y)*step(u.y,1.-bar);gl_FragColor=vec4(clamp(c,0.,1.),1.);}`);
    this.mFim = mat({ ao: this.ao[0].texture, temA: 0, nv: this.nev[0].texture, temN: 0, t: T, z: D, b1: this.b[0].texture, b2: this.b[2].texture, r: this.raios.texture, inv: new THREE.Matrix4(), ant: new THREE.Matrix4(), foco: new THREE.Vector3(), blur: 0, bloom: 1, fr: 0, corSol: new THREE.Color(), som: new THREE.Vector3(1, 1, 1), mei: new THREE.Vector3(1, 1, 1), luz: new THREE.Vector3(1, 1, 1), sat: 1, con: 1, tempo: 0 }, `
      uniform sampler2D t,z,b1,b2,r,nv,ao;uniform float temN,temA;uniform mat4 inv,ant;uniform vec3 foco,corSol,som,mei,luz;uniform float blur,bloom,fr,sat,con,tempo;
      void main(){vec3 c=texture2D(t,u).rgb;
      if(blur>.001){vec4 w=inv*vec4(vec3(u,texture2D(z,u).x)*2.-1.,1.);w/=w.w;vec4 a=ant*w;vec2 v=(u-(a.xy/a.w*.5+.5))*blur*smoothstep(3.2,7.5,distance(w.xyz,foco));float l=length(v);v*=min(1.,.045/max(l,1e-5));
        if(l>.0008){float n=1.;for(int i=1;i<8;i++){vec2 p=u-v*float(i)/7.;c+=texture2D(t,p).rgb;n++;}c/=n;}}
      if(temA>.5){float a=texture2D(ao,u).r;c*=mix(vec3(1.),vec3(a,mix(a,1.,.04),mix(a,1.,.07)),1.-smoothstep(1.,3.,max(c.r,c.g))*.8);}
      if(temN>.5){vec4 f=texture2D(nv,u);c=c*f.a+f.rgb;}
      c+=(texture2D(b1,u).rgb*.55+texture2D(b2,u).rgb*.75)*bloom+texture2D(r,u).r*corSol*fr;
      c=mix(c,.72+.28*(1.-exp(-(c-.72)/.28)),step(.72,c));                     // ombro suave: não estoura o branco
      c=pow(clamp(c,0.,1.),vec3(1./2.2));                                      // grading em espaço perceptual
      float l=dot(c,vec3(.2126,.7152,.0722));vec3 g=mix(som,mei,smoothstep(0.,.45,l));g=mix(g,luz,smoothstep(.45,1.,l));c*=g;
      c=mix(vec3(l),c,sat);c=(c-.45)*con+.45;vec2 q=u-.5;c*=1.-dot(q,q)*.42;
      c+=(fract(sin(dot(gl_FragCoord.xy+tempo,vec2(12.98,78.23)))*43758.5)-.5)*.014;gl_FragColor=vec4(clamp(c,0.,1.),1.);}`);
    this.vp = new THREE.Matrix4();
  },
  tam(w, h) { if (!this.cena) return; this.w = w; this.h = h; this.cena.setSize(w, h); const q = (r, k) => r.setSize(Math.max(4, w / k | 0), Math.max(4, h / k | 0)); q(this.b[0], 4); q(this.b[1], 4); q(this.b[2], 14); q(this.b[3], 14); q(this.raios, 4); for (const n of this.nev) q(n, 4); for (const n of this.ao) q(n, 2); this.ldr.setSize(w, h); this.novo = true; },
  passe(m, alvo) { this.tela.material = m; this.ren.setRenderTarget(alvo); this.ren.render(this.sc, this.cam); },
  borrar(a, b, src) { const u = this.mBlur.uniforms; u.t.value = src; u.d.value.set(1 / a.width, 0); this.passe(this.mBlur, b); u.t.value = b.texture; u.d.value.set(0, 1 / a.height); this.passe(this.mBlur, a); },
  desenhar(cena, cam, fx, foco, dt) {
    const R = this.ren, U = this.mFim.uniforms; R.setRenderTarget(this.cena); R.clear(); R.render(cena, cam); this.info = { ...R.info.render };
    const Kl = Mundo.luzes ?? .35; U.bloom.value = fx.bloom ? .2 + .8 * Kl : 0; if (fx.bloom) { this.mClaro.uniforms.px.value.set(1 / this.w, 1 / this.h); this.passe(this.mClaro, this.b[0]); this.borrar(this.b[0], this.b[1], this.b[0].texture); this.borrar(this.b[2], this.b[3], this.b[0].texture); }
    this.vp.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); U.inv.value.copy(this.vp).invert();
    U.temA.value = fx.ao ? 1 : 0; if (fx.ao) { const n = this.mAO.uniforms, e = cam.projectionMatrix.elements; n.pi.value.copy(cam.projectionMatrixInverse); n.esc.value.set(e[0] * .5, e[5] * .5); this.passe(this.mAO, this.ao[0]); this.borrar(this.ao[0], this.ao[1], this.ao[0].texture); }
    U.temN.value = fx.nevoa ? 1 : 0; if (fx.nevoa) { const n = this.mNevoa.uniforms; n.inv.value.copy(U.inv.value); n.cam.value.copy(cam.position); n.sol.value.copy(Mundo.cu.sol.value); n.hor.value.copy(Mundo.cu.hor.value); n.corSol.value.copy(Mundo.sol.color); n.den.value = Mundo.bruma; n.noite.value = Mundo.noite; n.lz.value = .15 + .85 * Kl; n.tg.value = GEo.tg.value; this.passe(this.mNevoa, this.nev[0]); this.borrar(this.nev[0], this.nev[1], this.nev[0].texture); }
    // raios de sol
    const s = (this._s ||= new THREE.Vector3()).copy(Mundo.cu.sol.value).multiplyScalar(500).add(cam.position).project(cam), d = cam.getWorldDirection(this._d ||= new THREE.Vector3()).dot(Mundo.cu.sol.value); let f = fx.volume ? clamp((d - .15) * 2.4, 0, 1) * (1 - Mundo.noite) * (1 - Mundo.chuva * .9) * (Mundo.cu.sol.value.y > -.05 ? 1 : 0) : 0;
    U.fr.value = f * (.08 + .26 * Kl); if (f > .01) { const r = this.mRaios.uniforms; r.sol.value.set(s.x * .5 + .5, s.y * .5 + .5); r.asp.value = this.w / this.h; this.passe(this.mRaios, this.raios); } U.corSol.value.copy(Mundo.sol.color);
    if (this.novo) { U.ant.value.copy(this.vp); this.novo = false; } U.blur.value = fx.blur ? clamp(.011 / Math.max(dt, .004), .15, 1) : 0; U.foco.value.set(foco.x, foco.y + 1, foco.z);
    const F = FILTROS[fx.filtro] || FILTROS.praia; U.som.value.fromArray(F[1]); U.mei.value.fromArray(F[2]); U.luz.value.fromArray(F[3]); U.sat.value = F[4]; U.con.value = F[5]; U.tempo.value = performance.now() % 977; const Q = RESHADE[fx.shade] || RESHADE.realista, usa = fx.passeFinal !== false && (fx.suave || fx.foco || Q[2]); this.passe(this.mFim, usa ? this.ldr : null);
    if (usa) { const q = this.mShade.uniforms; q.px.value.set(1 / this.w, 1 / this.h); q.nit.value = Q[2]; q.vib.value = Q[3]; q.cla.value = Q[4]; q.cro.value = Q[5]; q.bar.value = Q[6] * (this.w > this.h ? 1 : .4); q.aa.value = fx.suave ? 1 : 0; q.foc.value = fx.foco || 0; q.nf.value.set(cam.near, cam.far); q.asp.value = this.w / this.h; q.dist.value = Math.max(2, cam.position.distanceTo(U.foco.value)); this.passe(this.mShade, null); } U.ant.value.copy(this.vp);
  },
};

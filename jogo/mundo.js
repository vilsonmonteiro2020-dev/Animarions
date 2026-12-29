// Baía do Caju: cidade, modelos e texturas, tudo gerado por código.
THREE.ColorManagement.legacyMode=false; // cores em hex passam a ser lidas como sRGB
const P=64, N=3, RUA=7, BORDA=N*P+RUA+3, PRAIA=236; // ruas em i*P, i de -N a N
let semente=20261;
const rnd=()=>{semente=(semente*16807)%2147483647;return semente/2147483647};
const sorteia=a=>a[Math.floor(rnd()*a.length)];
const V=(x,y,z)=>new THREE.Vector3(x,y,z);

// ---------- geometria: junta peças coloridas numa malha só ----------
function junta(pecas){
  let n=0;const gs=pecas.map(([g,cor,x=0,y=0,z=0,ry=0,rx=0,rz=0])=>{
    g=g.index?g.toNonIndexed():g.clone();
    g.applyMatrix4(new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(rx,ry,rz,'YXZ')).setPosition(x,y,z));
    n+=g.attributes.position.count;return [g,new THREE.Color(cor)]});
  const p=new Float32Array(n*3),m=new Float32Array(n*3),c=new Float32Array(n*3),u=new Float32Array(n*2);let o=0;
  for(const [g,k] of gs){const q=g.attributes.position.count;
    p.set(g.attributes.position.array,o*3);m.set(g.attributes.normal.array,o*3);
    if(g.attributes.uv)u.set(g.attributes.uv.array,o*2);
    for(let i=0;i<q;i++){c[(o+i)*3]=k.r;c[(o+i)*3+1]=k.g;c[(o+i)*3+2]=k.b}
    o+=q}
  const r=new THREE.BufferGeometry();
  for(const [nome,a,t] of [['position',p,3],['normal',m,3],['color',c,3],['uv',u,2]])r.setAttribute(nome,new THREE.BufferAttribute(a,t));
  return r}
const cx=(w,h,d)=>new THREE.BoxGeometry(w,h,d), cil=(a,b,h,s=10)=>new THREE.CylinderGeometry(a,b,h,s), bola=(r,s=10)=>new THREE.SphereGeometry(r,s,Math.ceil(s*.7));
const cone=(r,h,s=8)=>new THREE.ConeGeometry(r,h,s);
const matCor=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.85});

// ---------- texturas ----------
function tela(w,h,f){const c=document.createElement('canvas');c.width=w;c.height=h;f(c.getContext('2d'),w,h);return c}
function tex(c,rx=1,ry=1,cor=true){const t=new THREE.CanvasTexture(c);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.repeat.set(rx,ry);t.anisotropy=4;if(cor)t.encoding=THREE.sRGBEncoding;return t}
function graos(g,w,h,n,a){for(let i=0;i<n;i++){g.fillStyle=`rgba(${rnd()<.5?'0,0,0':'255,255,255'},${rnd()*a})`;g.fillRect(rnd()*w,rnd()*h,1+rnd()*2,1+rnd()*2)}}
const texRua=()=>tela(256,256,(g,w,h)=>{g.fillStyle='#565b60';g.fillRect(0,0,w,h);graos(g,w,h,5000,.13)});
const texPiso=()=>tela(256,256,(g,w,h)=>{ // folhas de cajueiro em pedra clara e escura
  g.fillStyle='#e6dcc6';g.fillRect(0,0,w,h);g.fillStyle='#7d8a86';
  for(let y=0;y<4;y++)for(let x=0;x<4;x++){g.save();g.translate(x*64+32,y*64+32);g.rotate((x+y)%2?.78:-.78);g.beginPath();g.ellipse(0,0,24,9,0,0,7);g.fill();g.fillStyle='#e6dcc6';g.fillRect(-22,-1,44,2);g.fillStyle='#7d8a86';g.restore()}
  graos(g,w,h,2500,.12)});
const texAreia=()=>tela(256,256,(g,w,h)=>{g.fillStyle='#f1d9a2';g.fillRect(0,0,w,h);graos(g,w,h,5000,.1)});
const texGrama=()=>tela(256,256,(g,w,h)=>{g.fillStyle='#6fa544';g.fillRect(0,0,w,h);for(let i=0;i<2600;i++){g.fillStyle=sorteia(['#7fb950','#5d9139','#86bd58']);g.fillRect(rnd()*w,rnd()*h,1.5,5)}});
const texMar=()=>tela(256,256,(g,w,h)=>{g.fillStyle='#16a0a8';g.fillRect(0,0,w,h);g.lineCap='round';
  for(let i=0;i<70;i++){const x=rnd()*w,y=rnd()*h,l=10+rnd()*26;g.strokeStyle=`rgba(225,255,246,${.08+rnd()*.25})`;g.lineWidth=1+rnd()*2;for(const a of[-w,0,w]){g.beginPath();g.moveTo(x+a,y);g.quadraticCurveTo(x+a+l/2,y-5,x+a+l,y);g.stroke()}}});
function fachada(estilo){ // 4x4 janelas; devolve cor + luz noturna
  const acesas=[...Array(16)].map(()=>rnd()<.5);
  const desenha=luz=>tela(512,512,(g)=>{g.fillStyle=luz?'#000':'#fff';g.fillRect(0,0,512,512);if(!luz)graos(g,512,512,3000,.05);
    for(let i=0;i<16;i++){const x=i%4*128,y=(i>>2)*128,l=luz&&acesas[i];
      if(estilo==0){ // casario: janela com folhas de madeira
        if(!luz){g.fillStyle='#f7efdc';g.fillRect(x+28,y+20,72,90);g.fillStyle='#2f6f73';g.fillRect(x+34,y+26,18,78);g.fillRect(x+76,y+26,18,78);g.fillStyle='#24545a';for(let k=0;k<7;k++){g.fillRect(x+36,y+31+k*10,14,3);g.fillRect(x+78,y+31+k*10,14,3)}}
        g.fillStyle=l?'#ffce73':luz?'#000':'#27424c';g.fillRect(x+53,y+26,22,78)
      }else if(estilo==1){ // prédio com varandas
        g.fillStyle=l?'#ffd58a':luz?'#000':'#38606c';g.fillRect(x+16,y+18,96,72);
        if(!luz){g.fillStyle='#9fd0d0';g.fillRect(x+22,y+24,26,60);g.fillStyle='#fff';g.fillRect(x+62,y+18,5,72);g.fillStyle='#d9d2c4';g.fillRect(x+6,y+88,116,8);g.strokeStyle='#4d5b5c';g.lineWidth=3;for(let k=0;k<12;k++){g.beginPath();g.moveTo(x+10+k*10,y+66);g.lineTo(x+10+k*10,y+90);g.stroke()}g.fillStyle='#4d5b5c';g.fillRect(x+6,y+62,116,5)}
      }else{ // escritório: brises horizontais
        g.fillStyle=l?'#e9f3c4':luz?'#000':'#2b5968';g.fillRect(x,y+26,128,70);
        if(!luz){g.fillStyle='#6fb0b4';g.fillRect(x+8,y+30,50,28);g.fillStyle='#f4efe2';for(let k=0;k<3;k++)g.fillRect(x,y+42+k*18,128,5);g.fillRect(x+60,y+26,8,70)}
      }}});
  return new THREE.MeshStandardMaterial({vertexColors:true,map:tex(desenha(false)),emissiveMap:tex(desenha(true)),emissive:0xffffff,emissiveIntensity:0,roughness:.8})}
function placa(txt,fundo,cor,w=512,h=128){const m=new THREE.MeshStandardMaterial({map:tex(tela(w,h,g=>{g.fillStyle=fundo;g.fillRect(0,0,w,h);g.fillStyle=cor;let s=h*.62;do{g.font=`400 ${s}px Chango,sans-serif`;s-=3}while(g.measureText(txt).width>w*.9);g.textAlign='center';g.textBaseline='middle';g.fillText(txt,w/2,h*.54)})),emissive:0xffffff,emissiveIntensity:.12});m.emissiveMap=m.map;return m}

// ---------- carros (modelos inventados) ----------
function perfil(pts,larg){const s=new THREE.Shape();pts.forEach(([a,b],i)=>i?s.lineTo(a,b):s.moveTo(a,b));
  const g=new THREE.ExtrudeGeometry(s,{depth:larg-.16,bevelEnabled:true,bevelSize:.08,bevelThickness:.08,bevelSegments:2});
  g.translate(0,0,-(larg-.16)/2);g.rotateY(-Math.PI/2);return g} // frente do carro em +z
const MODELOS={
  jabuti:{nome:'Jabuti',max:31,ac:13,l:3.7,
    corpo:[[-1.8,.4],[1.8,.4],[1.88,.75],[1.1,.98],[-1.75,1.02]],vidro:[[-1.5,1],[1,.96],[.35,1.58],[-1.1,1.62]]},
  carcara:{nome:'Carcará',max:34,ac:14,l:4.6,
    corpo:[[-2.3,.5],[2.25,.5],[2.3,1.05],[1.3,1.18],[-2.3,1.14]],vidro:[[-.5,1.12],[1.25,1.12],[.75,1.82],[-.35,1.84]]},
  capivara:{nome:'Capivara',max:26,ac:10,l:4.6,
    corpo:[[-2.25,.45],[2.2,.45],[2.28,1],[2,1.3],[-2.25,1.3]],vidro:[[-2.15,1.28],[1.95,1.28],[1.5,2.12],[-2.05,2.16]]},
  siri:{nome:'Siri',max:40,ac:18,l:3.9,
    corpo:[[-1.9,.36],[1.95,.34],[1.98,.55],[.8,.84],[-1.85,.95]],vidro:[[-1.05,.92],[.75,.84],[.05,1.24],[-.75,1.26]]}};
const matVidro=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.25,metalness:.2});
const matFarol=new THREE.MeshStandardMaterial({vertexColors:true,emissive:0xfff0c0,emissiveIntensity:0});
for(const k in MODELOS){const m=MODELOS[k],y=k=='carcara'?.85:k=='siri'?.6:.72,z=m.l/2;
  m.gc=perfil(m.corpo,1.75);
  const teto=Math.max(...m.vidro.map(v=>v[1])),zs=m.vidro.filter(v=>v[1]>teto-.1).map(v=>v[0]);
  m.gt=junta([[m.gc,'#fff'],[cx(1.42,.1,zs[0]-zs[1]+.1),'#fff',0,teto+.05,(zs[0]+zs[1])/2],[cx(.16,.14,.24),'#fff',.98,1.08,.6],[cx(.16,.14,.24),'#fff',-.98,1.08,.6]]);
  const ex=[[perfil(m.vidro,1.5),'#1f3e49'],[cx(1.8,.16,.14),'#33383a',0,.45,z],[cx(1.8,.16,.14),'#33383a',0,.45,-z],[cx(.4,.14,.1),'#d8301f',.6,y+.08,-z+.03],[cx(.4,.14,.1),'#d8301f',-.6,y+.08,-z+.03],[cx(.5,.15,.03),'#f4f1e6',0,.55,z+.08]];
  if(k=='carcara')ex.push([cx(1.45,.06,1.6),'#2a2d2e',0,1.2,-1.4]);
  if(k=='capivara')ex.push([cx(1.2,.1,2.4),'#7d5a3a',0,2.32,-.4]);
  if(k=='siri')ex.push([cx(1.7,.07,.35),'#22282a',0,1.18,-1.8],[cx(.08,.25,.2),'#22282a',.6,1.05,-1.8],[cx(.08,.25,.2),'#22282a',-.6,1.05,-1.8]);
  m.gv=junta(ex);m.gf=junta([[cil(.15,.15,.1,12),'#fffbe0',.6,y,z+.02,0,Math.PI/2],[cil(.15,.15,.1,12),'#fffbe0',-.6,y,z+.02,0,Math.PI/2]])}
const gRoda=junta([[cil(.36,.36,.26,14),'#22262a',0,0,0,0,0,Math.PI/2],[cil(.2,.2,.28,8),'#d5d9d6',0,0,0,0,0,Math.PI/2],[cx(.29,.08,.34),'#7f8685']]);
const CORES=['#f0502f','#ffc531','#0f9aa3','#f4efe0','#3f7d45','#d98a3a','#38566b','#a8c94c','#b8bfbe'];
function fazCarro(tipo,cor,guarda){const m=MODELOS[tipo],o=new THREE.Group();
  const mat=new THREE.MeshStandardMaterial({color:cor,vertexColors:true,roughness:.35,metalness:.15});
  const a=new THREE.Mesh(m.gt,mat),b=new THREE.Mesh(m.gv,matVidro),f=new THREE.Mesh(m.gf,matFarol);a.castShadow=b.castShadow=true;o.add(a,b,f);o.pintura=mat;
  if(guarda){o.luzes=[-1,1].map(s=>{const l=new THREE.Mesh(cx(.5,.18,.25),new THREE.MeshBasicMaterial({color:s<0?'#ff7a1a':'#fff3c0'}));l.position.set(s*.32,1.76,-.35);o.add(l);return l});
    o.add(new THREE.Mesh(junta([[cx(1.95,.16,2.6),'#e8a200',0,.78,0]]),matCor))}
  return o}

// ---------- gente ----------
const gPerna=(calca,pe)=>junta([[cil(.1,.085,.72,8),calca,0,-.36],[cx(.17,.12,.3),pe,0,-.76,.05]]);
const gBraco=(manga,pele)=>junta([[cil(.085,.075,.32,8),manga,0,-.14],[cil(.06,.05,.32,8),pele,0,-.44],[bola(.075,8),pele,0,-.62]]);
function fazGente({pele='#8d5a3b',blusa='#0f9aa3',calca='#38566b',cabelo='#2a1b16',pe='#f4efe0',estilo=0,mochila}={}){
  const t=[[cil(.21,.17,.56,10),blusa,0,1.14],[cil(.17,.18,.16,10),calca,0,.86],[cil(.06,.07,.12,8),pele,0,1.47],[bola(.165,14),pele,0,1.65],[bola(.02,6),'#1b1412',.06,1.67,.153],[bola(.02,6),'#1b1412',-.06,1.67,.153],[cx(.03,.045,.04),pele,0,1.63,.165],[cx(.07,.014,.02),'#7a2f28',0,1.575,.148]];
  if(estilo==0)t.push([bola(.175,12),cabelo,0,1.69,-.03]);
  if(estilo==1)t.push([bola(.18,12),cabelo,0,1.69,-.035],[bola(.13,10),cabelo,.13,1.83,-.07],[bola(.13,10),cabelo,-.13,1.83,-.07]);
  if(estilo==2)t.push([bola(.175,12),cabelo,0,1.67,-.04],[cil(.3,.3,.03,16),'#e9cf8e',0,1.77],[cil(.15,.17,.13,12),'#e9cf8e',0,1.84]);
  if(estilo==3)t.push([bola(.178,12),blusa,0,1.71,-.02],[cx(.24,.03,.18),blusa,0,1.73,.2]);
  if(mochila)t.push([cx(.42,.46,.3),'#ffc531',0,1.2,-.32],[cx(.3,.05,.32),'#f0502f',0,1.25,-.32],[cx(.06,.42,.05),'#f0502f',.13,1.2,.19],[cx(.06,.42,.05),'#f0502f',-.13,1.2,.19]);
  const o=new THREE.Group(),m=g=>{const q=new THREE.Mesh(g,matCor);q.castShadow=true;o.add(q);return q};
  o.t=m(junta(t));const pn=gPerna(calca,pe),br=gBraco(blusa,pele);
  o.p1=m(pn);o.p2=m(pn);o.b1=m(br);o.b2=m(br);
  o.p1.position.set(.1,.83,0);o.p2.position.set(-.1,.83,0);o.b1.position.set(.27,1.36,0);o.b2.position.set(-.27,1.36,0);o.b1.rotation.z=.12;o.b2.rotation.z=-.12;
  o.anda=(f,a)=>{const s=Math.sin(f)*a;o.p1.rotation.x=s;o.p2.rotation.x=-s;o.b1.rotation.x=-s*.9;o.b2.rotation.x=s*.9;o.t.position.y=Math.abs(Math.cos(f))*a*.05};
  return o}

// ---------- cidade ----------
const solidos=[],grade=new Map();
function solido(x,z,w,d,h=99){const s={x0:x-w/2,x1:x+w/2,z0:z-d/2,z1:z+d/2,h};solidos.push(s);
  for(let i=Math.floor((s.x0-3)/16);i<=Math.floor((s.x1+3)/16);i++)for(let j=Math.floor((s.z0-3)/16);j<=Math.floor((s.z1+3)/16);j++){const k=i*1000+j;if(!grade.has(k))grade.set(k,[]);grade.get(k).push(s)}}
const perto=(x,z)=>grade.get(Math.floor(x/16)*1000+Math.floor(z/16))||[];
const naRua=(x,z)=>Math.abs(x)<N*P+RUA&&Math.abs(z)<N*P+RUA&&(Math.abs(x-Math.round(x/P)*P)<RUA||Math.abs(z-Math.round(z/P)*P)<RUA);
const chao=(x,z)=>z>PRAIA-6?.3:naRua(x,z)?0:Math.abs(x)<BORDA&&Math.abs(z)<BORDA?.16:0;
const podeIr=(x,z)=>(Math.abs(x)<PRAIA-2&&z>-PRAIA+2&&z<PRAIA-2)||(Math.abs(x)<5.5&&z>0&&z<277)||(Math.abs(x)<17&&z>=265&&z<297);
const mundo={cajus:[],luzes:[],placas:[]};

function criaMundo(cena){
  const est=[],fach=[[],[],[]],vidros=[],postes=[];const mF=[0,1,2].map(fachada);mundo.fachadas=mF;
  const paredes=['#f6d58c','#f3a989','#9fd4c8','#f7efdc','#c9dca0','#e98f6d','#a7cbd9','#f2c25b'];
  const plano=(w,d,mat,x,y,z)=>{const m=new THREE.Mesh(new THREE.PlaneGeometry(w,d),mat);m.rotation.x=-Math.PI/2;m.position.set(x,y,z);m.receiveShadow=true;cena.add(m);return m};
  const L=N*P*2+RUA*2;
  // mar, areia, ruas
  mundo.mar=plano(2400,2400,new THREE.MeshStandardMaterial({map:tex(texMar(),90,90),roughness:.25,metalness:.1}),0,-.55,0);
  const areia=new THREE.MeshStandardMaterial({map:tex(texAreia(),40,40),roughness:1});
  const base=new THREE.Mesh(new THREE.CylinderGeometry(PRAIA*Math.SQRT2,(PRAIA+14)*Math.SQRT2,1.6,4,1),areia);base.rotation.y=Math.PI/4;base.position.y=-.86;base.receiveShadow=true;cena.add(base);
  plano(L,L,new THREE.MeshStandardMaterial({map:tex(texRua(),50,50),roughness:.95}),0,.1,0).position.y=.07;
  // faixas
  const branco='#f4f0e2';
  for(let i=-N;i<=N;i++)for(let j=-N;j<N;j++){const c=(j+.5)*P;
    for(let k=-4;k<=4;k++){est.push([cx(.18,.02,2.6),'#ffc531',i*P,.08,c+k*5],[cx(2.6,.02,.18),'#ffc531',c+k*5,.08,i*P])}
    for(let k=-3;k<=3;k++)for(const s of[-1,1]){est.push([cx(.9,.02,2.2),branco,i*P+k*1.8,.08,c+s*(P/2-9)],[cx(2.2,.02,.9),branco,c+s*(P/2-9),.08,i*P+k*1.8])}}
  const calc=new THREE.MeshStandardMaterial({map:tex(texPiso(),1,1),roughness:.9}),gCalc=[];
  const bloco=(w,d,x,z)=>{const g=cx(w,.2,d),u=g.attributes.uv,p=g.attributes.position;for(let i=0;i<u.count;i++)u.setXY(i,(p.getX(i)+x)/5,(p.getZ(i)+z)/5);gCalc.push([g,'#fff',x,.06,z])};
  for(const s of[-1,1]){bloco(L+6,3,0,s*(BORDA-1.5));bloco(3,L,s*(BORDA-1.5),0)}

  const predio=(x,z,w,d,h,e,cor)=>{const g=cx(w,h,d),u=g.attributes.uv,nr=g.attributes.normal;
    for(let i=0;i<u.count;i++){const lat=Math.abs(nr.getX(i))>.5?d:w;if(Math.abs(nr.getY(i))>.5)u.setXY(i,.01,.01);else u.setXY(i,u.getX(i)*Math.max(1,Math.round(lat/3.7))/4,u.getY(i)*Math.round(h/3.3)/4)}
    fach[e].push([g,cor,x,h/2+.1,z]);solido(x,z,w,d,h)};
  const palmeira=(x,z,h=7)=>{const a=rnd()*6;for(let k=0;k<5;k++)est.push([cil(.17-k*.015,.2-k*.015,h/5+.05,7),k%2?'#9a7650':'#87663f',x+Math.sin(a)*k*k*.05,h/5*(k+.5),z+Math.cos(a)*k*k*.05]);
    const tx=x+Math.sin(a)*1,tz=z+Math.cos(a)*1;for(let k=0;k<8;k++){const b=k*.785+a;est.push([cone(.5,2.9,4),k%2?'#3f8d45':'#56a64a',tx+Math.sin(b)*1.25,h-.1,tz+Math.cos(b)*1.25,b,1.95])}
    est.push([bola(.2,6),'#8a5a2b',tx+.2,h-.3,tz],[bola(.2,6),'#8a5a2b',tx-.2,h-.3,tz+.1]);solido(x,z,.5,.5,h)};
  const cajueiro=(x,z,s=1)=>{est.push([cil(.2*s,.32*s,2.4*s,7),'#7a5a3e',x,1.2*s,z]);for(let k=0;k<5;k++){const a=k*1.26;est.push([new THREE.IcosahedronGeometry(1.4*s,1),sorteia(['#4d8f3c','#5fa046','#437f38']),x+Math.sin(a)*1.1*s,(3+rnd()*.8)*s,z+Math.cos(a)*1.1*s])}
    for(let k=0;k<6;k++){const a=k*1.05;est.push([bola(.15*s,6),k%2?'#f0502f':'#ffc531',x+Math.sin(a)*2.1*s,2.4*s+rnd()*s,z+Math.cos(a)*2.1*s])}solido(x,z,.7,.7,4)};
  const banco=(x,z,r=0)=>est.push([cx(2,.1,.6),'#a4683a',x,.6,z,r],[cx(2,.5,.1),'#a4683a',x-Math.sin(r)*.3,.95,z-Math.cos(r)*.3,r],[cx(1.6,.45,.4),'#d9d2c4',x,.35,z,r]);
  const letreiro=(txt,x,y,z,ry,w,f,c)=>{const m=new THREE.Mesh(new THREE.PlaneGeometry(w,w/4),placa(txt,f,c));m.position.set(x,y,z);m.rotation.y=ry;cena.add(m);mundo.placas.push(m.material)};
  const loja=(x,z,w,ry)=>{const sx=Math.sin(ry),sz=Math.cos(ry),c=sorteia(['#f0502f','#0f9aa3','#ffc531','#3f7d45']);
    for(let k=0;k<6;k++)est.push([cx(w*.84/6,.08,1.5),k%2?'#fff8e6':c,x+sx*.7+sz*(k-2.5)*w*.14,2.75,z+sz*.7-sx*(k-2.5)*w*.14,ry,.3]);
    est.push([cx(w*.8,2.2,.12),'#27424c',x+sx*.04,1.25,z+sz*.04,ry],[cx(1.1,2.2,.16),c,x+sx*.05,1.25,z+sz*.05,ry])};
  const casa=(x,z,w,d,ry)=>{const h=sorteia([3.6,3.6,6.8]);predio(x,z,w,d,h,0,sorteia(paredes));
    const t=new THREE.CylinderGeometry(.01,1,1,4,1);t.rotateY(Math.PI/4);t.scale((w+1)/Math.SQRT2,2.4,(d+1)/Math.SQRT2);est.push([t,sorteia(['#c65f3a','#b95433','#d27448']),x,h+1.28,z]);
    const sx=Math.sin(ry),sz=Math.cos(ry),q=(sx?w:d)/2;if(rnd()<.45)loja(x+sx*q,z+sz*q,(sx?d:w),ry);else est.push([cx(1.3,2.3,.14),sorteia(['#7a4a2b','#2f6f73','#f0502f']),x+sx*(q+.03),1.25,z+sz*(q+.03),ry],[cx(1.7,.2,.7),'#d9d2c4',x+sx*(q+.4),.2,z+sz*(q+.4),ry])};
  const nomes=['Tapioca da Zuza','Rede & Sossego','Papelaria Siri','Pão da Maré','Ótica Farol','Sorvete Graviola','Banca do Tião','Hotel Jangada'];let nn=0;
  const grama=new THREE.MeshStandardMaterial({map:tex(texGrama(),9,9),roughness:1});

  for(let i=-N;i<N;i++)for(let j=-N;j<N;j++){const x=(i+.5)*P,z=(j+.5)*P,id=i+','+j;bloco(50,50,x,z);
    if(id=='0,0'){ // Praça do Cajueiro
      plano(40,40,grama,x,.19,z);est.push([cx(40,.06,5),'#e6dcc6',x,.18,z],[cx(5,.06,40),'#e6dcc6',x,.18,z],[cil(7,7,.3,24),'#e6dcc6',x,.2,z],[cil(3,3.4,1.2,16),'#fff8e6',x,.8,z]);
      const cj=new THREE.SphereGeometry(2.3,20,14);cj.scale(1,1.35,1);est.push([cj,'#f0502f',x,4.4,z],[bola(1.4,14),'#ffc531',x,3,z]);
      for(let k=0;k<9;k++){const a=k/8*2.6-1.3;est.push([bola(.62-.02*k*(k>4?1:.4),10),'#8b7a4e',x+Math.sin(a)*1.05,8.4-Math.cos(a)*1.0,z])}
      solido(x,z,6.4,6.4,9);for(const a of[-1,1])for(const b of[-1,1]){cajueiro(x+a*13,z+b*13,1.35);banco(x+a*5,z+b*9,a*1.57);palmeira(x+a*19,z+b*5,8)}
    }else if(id=='1,-3'){ // campinho
      plano(46,46,grama,x,.19,z);const l=(w,d,a,b)=>est.push([cx(w,.03,d),branco,x+a,.2,z+b]);l(30,.2,0,-20);l(30,.2,0,20);l(.2,40,-15,0);l(.2,40,15,0);l(30,.2,0,0);
      for(const s of[-1,1]){est.push([cil(.08,.08,2.4),branco,x-3,1.3,z+s*20],[cil(.08,.08,2.4),branco,x+3,1.3,z+s*20],[cx(6.1,.15,.15),branco,x,2.5,z+s*20]);for(let k=0;k<3;k++)est.push([cx(1.6,.6+k*.6,30),k%2?'#0f9aa3':'#ffc531',x+s*(18+k*1.6),.3+k*.3,z]);solido(x+s*19.6,z,4.6,30,2)}
    }else if(id=='-3,1'){ // Mercado
      for(let a=0;a<4;a++)for(let b=0;b<3;b++){const X=x-16+a*10.5,Z=z-14+b*14,c=sorteia(['#f0502f','#ffc531','#0f9aa3']);est.push([cx(5,1,2.2),'#a4683a',X,.65,Z]);
          for(const s of[-1,1])est.push([cil(.07,.07,2.8,6),'#f4efe0',X+s*2.6,1.5,Z+1.4],[cil(.07,.07,2.8,6),'#f4efe0',X+s*2.6,1.5,Z-1.4]);
          for(let k=0;k<6;k++)est.push([cx(.97,.1,3.6),k%2?'#fff8e6':c,X-2.42+k*.97,2.95,Z,0,.14]);
          for(let k=0;k<14;k++)est.push([bola(.22,6),['#f0502f','#ffc531','#7fb950','#d98a3a'][Math.floor(k/4)%4],X-2.1+(k%7)*.7,1.28,Z-.5+Math.floor(k/7)*.8]);solido(X,Z,5,2.2,3)}
      est.push([cx(.5,7,.5),'#f4efe0',x-10,3.6,z-22],[cx(.5,7,.5),'#f4efe0',x+10,3.6,z-22]);letreiro('Mercado da Baía',x,6.2,z-22.3,Math.PI,19,'#ffc531','#12343b');letreiro('Mercado da Baía',x,6.2,z-22,0,19,'#ffc531','#12343b');
    }else if(id=='2,-1'){ // Oficina
      predio(x+8,z,26,40,7,0,'#f2c25b');est.push([cx(14,.5,16),'#0f9aa3',x-10,5.4,z],[cil(.2,.2,5.2),'#f4efe0',x-16,2.7,z-7],[cil(.2,.2,5.2),'#f4efe0',x-16,2.7,z+7],[cx(11,.04,13),'#38566b',x-11,.18,z],[cx(.12,4,9),'#27424c',x-5.05,2.1,z]);letreiro('Oficina Pé de Pano',x-17.2,6.7,z,-Math.PI/2,14,'#f0502f','#fff8e6');for(let k=0;k<4;k++)est.push([new THREE.TorusGeometry(.4,.16,6,12),'#22262a',x-7,.35+k*.32,z+15,0,Math.PI/2]);
      mundo.oficina=[x-11,z];
    }else if(id=='-1,-2'){ // Rádio
      predio(x,z,30,30,16,2,'#f6d58c');for(let k=0;k<9;k++)est.push([cx(2.4-k*.24,.15,.15),k%2?'#fff8e6':'#f0502f',x,17+k*2,z],[cx(.15,.15,2.4-k*.24),k%2?'#fff8e6':'#f0502f',x,17+k*2,z]);est.push([cil(.12,.3,20,6),'#f0502f',x,26,z],[bola(.5,8),'#ff7a1a',x,36,z]);letreiro('Rádio Maré',x,14,z+15.1,0,16,'#0f9aa3','#fff8e6');
    }else{const centro=Math.max(Math.abs(i+.5),Math.abs(j+.5))<2;
      if(centro){for(const a of[-1,1])for(const b of[-1,1]){const h=Math.round(4+rnd()*8)*3.3,e=rnd()<.5?1:2,w=17+rnd()*3,d=17+rnd()*3,X=x+a*11.4,Z=z+b*11.4;predio(X,Z,w,d,h,e,sorteia(paredes));
          est.push([cx(w+.5,.7,d+.5),'#f4efe0',X,h+.3,Z],[cx(w+.3,.5,d+.3),'#d9d2c4',X,3.5,Z],[cil(1.5,1.5,2.2,12),'#3f8fa8',X+3,h+1.7,Z+2],[cx(4,2.6,4),'#d9d2c4',X-4,h+1.9,Z-3]);
          loja(X,Z+b*d/2,w,b>0?0:Math.PI);if(rnd()<.6)letreiro(nomes[nn++%8],X,4.4,Z+b*(d/2+.32),b>0?0:Math.PI,8,sorteia(['#f0502f','#12343b','#0f9aa3']),'#fff8e6')}
      }else{for(const s of[-1,1])for(let k=0;k<3;k++)casa(x+s*13,z-14.6+k*14.6,13+rnd()*3,11+rnd()*2,s*Math.PI/2);cajueiro(x,z-12,.9);cajueiro(x,z+10,.9)}}
    for(const s of[-1,1])for(const t of[-13,13]){postes.push([x+s*24,z+t,-s,0]);if(rnd()<.35&&id!='2,-1')est.push([cx(1.4,.5,1.4),'#d9d2c4',x+t,.35,z+s*23.6],[bola(.8,7),'#5fa046',x+t,1,z+s*23.6])}}
  // postes
  const lamp=[];for(const [x,z,s] of postes){est.push([cil(.08,.12,6,6),'#2f6f73',x,3.1,z],[cx(1.8,.1,.12),'#2f6f73',x-s*.8,6.1,z]);lamp.push([bola(.24,8),'#fff2c4',x-s*1.6,5.95,z]);mundo.luzes.push([x-s*1.6,z])}
  mundo.matLamp=new THREE.MeshStandardMaterial({vertexColors:true,emissive:0xffd98a,emissiveIntensity:0});cena.add(new THREE.Mesh(junta(lamp),mundo.matLamp));
  // poças de luz à noite
  const gl=new THREE.InstancedMesh(new THREE.PlaneGeometry(13,13),mundo.matPoca=new THREE.MeshBasicMaterial({transparent:true,opacity:0,depthWrite:false,blending:THREE.AdditiveBlending,map:tex(tela(64,64,g=>{const r=g.createRadialGradient(32,32,2,32,32,31);r.addColorStop(0,'#ffc56a');r.addColorStop(1,'#000');g.fillStyle=r;g.fillRect(0,0,64,64)}))}),mundo.luzes.length);
  mundo.luzes.forEach(([x,z],i)=>gl.setMatrixAt(i,new THREE.Matrix4().makeRotationX(-Math.PI/2).setPosition(x,.24,z)));cena.add(gl);
  // orla
  for(let k=0;k<54;k++){const l=k%4,t=-215+rnd()*430,q=214+rnd()*6,x=l<2?t:(l==2?q:-q),z=l==0?q:l==1?-q:t;if(Math.abs(x)<12&&z>0)continue;palmeira(x,z,6+rnd()*3)}
  for(let k=0;k<40;k++){const x=-205+k*10.5,z=224+rnd()*6;if(Math.abs(x)<14)continue;const c=sorteia(['#f0502f','#ffc531','#0f9aa3','#f7efdc']);est.push([cil(.05,.05,2.5,6),'#fff8e6',x,1.2,z],[cone(1.7,.7,8),c,x,2.6,z],[cx(.8,.12,2),sorteia(CORES),x+1.7,.4,z,.2],[cx(.8,.1,.8),'#fff8e6',x+1.7,.7,z-1.1,.2,-.8])}
  for(const x of[-120,-60,60,120]){est.push([cil(2.4,2.4,1.1,12),'#a4683a',x,.6,209],[cone(3.6,1.7,12),'#cfa75a',x,3.7,209],[cil(.12,.12,3,6),'#7a5a3e',x,1.6,209]);solido(x,209,4.4,4.4,4)}
  // píer e roda-gigante
  est.push([cx(12,.3,66),'#b98350',0,.13,245],[cx(36,.3,34),'#b98350',0,.13,281]);for(let k=0;k<32;k++)est.push([cx(12,.02,.08),'#7d5734',0,.29,214+k*2]);for(let z=236;z<298;z+=8)for(const s of[-1,1])est.push([cil(.3,.3,4,8),'#7d5734',s*(z>266?17:5.5),-1.6,z],[cil(.08,.08,1.2,6),'#fff8e6',s*(z>266?17.6:5.8),.8,z],[cx(.1,.1,8),'#fff8e6',s*(z>266?17.6:5.8),1.3,z]);
  est.push([cx(.7,18,.7),'#fff8e6',0,8.6,291.8,0,0,.28],[cx(.7,18,.7),'#fff8e6',0,8.6,291.8,0,0,-.28]);solido(0,291,16,5,30);
  const roda=[[new THREE.TorusGeometry(13,.22,6,40),'#ffc531'],[new THREE.TorusGeometry(10.5,.14,6,40),'#fff8e6'],[cil(.9,.9,1.6,12),'#f0502f',0,0,0,0,Math.PI/2]];for(let k=0;k<6;k++)roda.push([cx(.2,26,.2),'#0f9aa3',0,0,0,0,0,k*Math.PI/6]);
  mundo.roda=new THREE.Mesh(junta(roda),matCor);mundo.roda.position.set(0,16.5,290);mundo.roda.castShadow=true;cena.add(mundo.roda);
  const gC=junta([[cil(1.1,.8,1.1,10),'#fff',0,-1.6],[cone(1.4,.7,10),'#fff',0,.1],[cil(.05,.05,1.5,5),'#fff',0,-.6]]);
  mundo.cabines=[...Array(12)].map((_,k)=>{const m=new THREE.Mesh(gC,new THREE.MeshStandardMaterial({color:['#f0502f','#ffc531','#0f9aa3'][k%3]}));cena.add(m);return m});
  // farol e pedras
  for(let k=0;k<24;k++){const a=k*.26;est.push([new THREE.DodecahedronGeometry(3+rnd()*3),sorteia(['#8b8f86','#767b74','#9a9c90']),252+Math.sin(a)*rnd()*13,-.6,-252+Math.cos(a)*rnd()*13])}
  for(let k=0;k<6;k++)est.push([cil(3.6-k*.3,3.9-k*.3,4,16),k%2?'#f0502f':'#fff8e6',252,3+k*4,-252]);est.push([cil(2.7,2.7,.4,16),'#12343b',252,25.2,-252],[cil(1.5,1.5,2.4,12),'#fff2c4',252,26.5,-252],[cone(2.2,1.8,12),'#f0502f',252,28.6,-252]);
  // ilhas ao longe
  for(const [x,z,r] of[[-520,420,90],[-640,300,70],[560,480,110],[700,-300,130],[-600,-560,150],[120,-720,120]]){const g=new THREE.IcosahedronGeometry(r,2),p=g.attributes.position;for(let i=0;i<p.count;i++){const s=1+.12*Math.sin(p.getX(i)*.08+p.getZ(i)*.05);p.setXYZ(i,p.getX(i)*s,p.getY(i)*.55*s,p.getZ(i)*s)}g.computeVertexNormals();est.push([g,'#5b8f68',x,-14,z])}
  // jangadas
  mundo.barcos=[...Array(5)].map((_,k)=>{const s=new THREE.Shape();s.moveTo(0,0);s.quadraticCurveTo(2.6,2,0,6);const m=new THREE.Mesh(junta([[cx(1.8,.4,5),'#a4683a',0,.2],[cil(.08,.08,6.4,6),'#7a5a3e',0,3.2,.8],[new THREE.ShapeGeometry(s),['#f0502f','#ffc531','#fff8e6'][k%3],0,.5,.8,Math.PI/2]]),new THREE.MeshStandardMaterial({vertexColors:true,side:2}));m.position.set(-190+k*90,-.4,275+k%2*40);m.rotation.y=k;cena.add(m);return m});

  const st=new THREE.Mesh(junta(est),matCor);st.castShadow=st.receiveShadow=true;cena.add(st);
  const ca=new THREE.Mesh(junta(gCalc),calc);ca.receiveShadow=true;cena.add(ca);
  fach.forEach((f,i)=>{if(!f.length)return;const m=new THREE.Mesh(junta(f),mF[i]);m.castShadow=m.receiveShadow=true;cena.add(m)});
}

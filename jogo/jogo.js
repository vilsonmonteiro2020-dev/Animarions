// Baía do Caju: regras, controles, trânsito, guarda, missões, som.
{
const $=i=>document.getElementById(i),TAU=Math.PI*2,lim=(v,a,b)=>Math.max(a,Math.min(b,v)),dist=(a,b,c,d)=>Math.hypot(a-c,b-d);
const difAng=(a,b)=>{let d=(a-b)%TAU;if(d>Math.PI)d-=TAU;if(d<-Math.PI)d+=TAU;return d};
const toque=matchMedia('(pointer:coarse)').matches||/[?#]toque/.test(location.href);
if(toque)document.body.classList.add('touch');
let ren;
try{ren=new THREE.WebGLRenderer({canvas:$('c'),antialias:!toque,powerPreference:'high-performance'})}catch(e){$('txt').textContent='Este aparelho não conseguiu abrir gráficos 3D (WebGL). Tente em outro navegador.';throw e}
ren.outputEncoding=THREE.sRGBEncoding;ren.toneMapping=THREE.ACESFilmicToneMapping;ren.toneMappingExposure=1.15;ren.shadowMap.enabled=true;ren.shadowMap.type=THREE.PCFSoftShadowMap;
const cena=new THREE.Scene(),cam=new THREE.PerspectiveCamera(62,1,.2,1500);cena.fog=new THREE.Fog(0xbfe3e0,140,760);
const sol=new THREE.DirectionalLight(0xffefd0,3),ceu=new THREE.HemisphereLight(0xcdeef2,0xb99a68,1);
sol.castShadow=true;sol.shadow.mapSize.setScalar(toque?1024:2048);Object.assign(sol.shadow.camera,{left:-65,right:65,top:65,bottom:-65,near:10,far:260});sol.shadow.bias=-.0006;sol.shadow.normalBias=.06;cena.add(sol,sol.target,ceu);
const domo=new THREE.Mesh(new THREE.SphereGeometry(1300,24,16),new THREE.ShaderMaterial({side:1,depthWrite:false,fog:false,uniforms:{a:{value:new THREE.Color()},b:{value:new THREE.Color()},s:{value:V(0,1,0)},n:{value:0}},
 vertexShader:'varying vec3 d;void main(){d=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:`varying vec3 d;uniform vec3 a,b,s;uniform float n;
 float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5);}
 float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);}
 void main(){vec3 v=normalize(d);float y=max(v.y,0.);vec3 c=mix(b,a,pow(y,.5));float k=max(dot(v,s),0.);c+=vec3(1.,.8,.45)*(smoothstep(.9985,.9992,k)+pow(k,40.)*.25)*(1.-n);
 vec2 q=v.xz/(y+.12)*1.6;float w=ns(q)*.55+ns(q*2.3)*.3+ns(q*5.)*.15;c=mix(c,mix(vec3(1.,.97,.92),vec3(.015,.025,.05),n),smoothstep(.55,.8,w)*smoothstep(.02,.2,y)*.75);
 c+=n*step(.9975,h(floor(v.xz/(y+.3)*170.)))*step(.05,y)*.7;gl_FragColor=vec4(pow(c,vec3(1./2.2)),1.);}`}));domo.renderOrder=-1;cena.add(domo);
criaMundo(cena);

// ---------- estado ----------
const eu={x:32,z:70,y:0,vy:0,h:0,fase:0,vel:0,carro:null};let hora=9,din=0,alerta=0,sumido=0,preso=0,rodando=false,comecou=false,feitas=0,pegos=[],camY=Math.PI,camP=.24,semMexer=9,tJogo=0;
const dada=fazGente({pele:'#7b4a30',blusa:'#0f9aa3',calca:'#f4efe0',cabelo:'#2a1713',pe:'#f0502f',estilo:1,mochila:true});cena.add(dada);
const carros=[],gente=[];
const rodas=new THREE.InstancedMesh(gRoda,matCor,46*4);rodas.castShadow=true;rodas.frustumCulled=false;cena.add(rodas);
function novoCarro(tipo,cor,x,z,h,modo,guarda){const o=fazCarro(tipo,cor,guarda),c={o,tipo,m:MODELOS[tipo],x,z,h,vx:0,vz:0,vf:0,st:0,giro:0,modo,guarda,vida:100,cor,espera:0,ig:0};cena.add(o);carros.push(c);return c}
const no=v=>lim(Math.round(v/P),-N,N),DIRS=[[0,1],[1,0],[0,-1],[-1,0]];
function rota(c,a,d){c.a=a;c.d=d;const b=[a[0]+d[0],a[1]+d[1]];c.alvo=[b[0]*P-d[0]*9-d[1]*3.5,b[1]*P-d[1]*9+d[0]*3.5];c.meio=false}
function poeNaRua(c,a,d,t=.3){rota(c,a,d);c.x=(a[0]+d[0]*t)*P-d[1]*3.5;c.z=(a[1]+d[1]*t)*P+d[0]*3.5;c.h=Math.atan2(d[0],d[1]);c.vx=c.vz=c.vf=0}
const vale=(a,d)=>Math.abs(a[0]+d[0])<=N&&Math.abs(a[1]+d[1])<=N;
const R=Math.random,um=a=>a[Math.floor(R()*a.length)];
for(let i=0;i<20;i++){const c=novoCarro(um(['jabuti','jabuti','carcara','capivara','siri']),um(CORES),0,0,0,'ia');let a,d;do{a=[Math.floor(R()*7)-3,Math.floor(R()*7)-3];d=um(DIRS)}while(!vale(a,d));poeNaRua(c,a,d,.25+R()*.5)}
for(const [t,k,x,z,h] of[['jabuti','#ffc531',38,69.2,Math.PI/2],['siri','#f0502f',5.8,30,0],['carcara','#0f9aa3',-133.8,100,0],['capivara','#fff8e6',-32,-58.2,Math.PI/2],['jabuti','#a8c94c',122.2,20,Math.PI],['siri','#f4efe0',20,186.4,Math.PI/2],['carcara','#d98a3a',90,-133.8,Math.PI/2],['jabuti','#f0502f',-90,-5.8,Math.PI/2]])novoCarro(t,k,x,z,h,'parado');
const patrulha=[0,1,2].map(()=>{const c=novoCarro('carcara','#fff8e6',0,-900,0,'fora',true);c.o.visible=false;return c});
const peles=['#8d5a3b','#c58c64','#5d3a28','#e0ad86','#a9714b'];
for(let i=0;i<26;i++){const o=fazGente({pele:um(peles),blusa:um(CORES),calca:um(['#38566b','#7a5a3e','#f4efe0','#3f7d45']),cabelo:um(['#2a1b16','#4b2f1f','#1d1a19','#8a8480']),estilo:um([0,1,2,3])});cena.add(o);
  const b=[Math.floor(R()*6)-3,Math.floor(R()*6)-3];gente.push({o,b,k:Math.floor(R()*4),t:R(),v:1.1+R()*.8,s:R()<.5?1:-1,cai:0,pula:0,fase:R()*6,x:0,z:0,ox:0,oz:0})}

// cajus escondidos
const gCaju=junta([[(()=>{const g=bola(.42,10);g.scale(1,1.35,1);return g})(),'#f0502f'],[bola(.2,8),'#8b7a4e',.08,-.62],[cone(.12,.4,6),'#5fa046',0,.7]]);
const CAJUS=[[32,20],[32,44],[0,282],[-14,275],[14,270],[-96,-32],[96,-160],[80,-178],[-160,96],[-172,82],[160,-14],[-225,-225],[225,225],[-225,200],[222,-218],[0,-226],[-226,0],[226,40],[-96,160],[-32,-117],[160,160],[96,96],[-160,-96],[60,216]]
 .map(([x,z],i)=>{for(let k=0;k<60;k++){const a=k*2.4,r=k*.25,X=x+Math.sin(a)*r,Z=z+Math.cos(a)*r;if(!perto(X,Z).some(s=>X>s.x0-.8&&X<s.x1+.8&&Z>s.z0-.8&&Z<s.z1+.8)){x=X;z=Z;break}}const m=new THREE.Mesh(gCaju,matCor);m.position.set(x,1.2,z);m.castShadow=true;cena.add(m);return{x,z,m,i}});

// ---------- missões ----------
const praca=[32,57.5],mercado=[-160,71],radio=[-32,-70.5],oficina=mundo.oficina,pier=[0,272],campo=[96,-134],faixa=[190,-225];
const MISSOES=[
 {n:'Primeira entrega',de:'Tia Zuza',em:praca,pg:150,fala:'Dadá, minha tapioca vai esfriar! Pega o Jabuti amarelo aí na rua e leva pro mercado.',p:[{t:'Entre em um carro',carro:1},{t:'Leve as tapiocas ao Mercado da Baía',em:mercado,seg:100,carroJa:1}],fim:'Chegou quentinha! Volta sempre que tiver fome de dinheiro.'},
 {n:'Fita perdida',de:'Bia, da Rádio Maré',em:radio,pg:250,fala:'Voou o programa inteiro pela janela! São quatro fitas espalhadas. Me salva antes do jornal.',p:[{t:'Fita 1 de 4: na praça',em:[32,12.5]},{t:'Fita 2 de 4: no campinho',em:campo},{t:'Fita 3 de 4: na orla leste',em:[212,-64]},{t:'Fita 4 de 4: na rua da oficina',em:[128,-32]},{t:'Volte à Rádio Maré',em:radio}],seg:240,fim:'No ar em três, dois… te devo uma, Dadá!'},
 {n:'Carga barulhenta',de:'Seu Nonato',em:mercado,pg:400,fala:'Esses alto-falantes são da festa. A guarda implicou com o volume. Entrega no píer sem deixar te pararem!',p:[{t:'Entre em um carro',carro:1},{t:'Leve o som até a entrada do píer',em:[0,203],carroJa:1,alerta:2},{t:'Despiste a guarda ou pinte o carro na oficina',limpo:1}],fim:'Ninguém ouviu nada. Hoje à noite, todo mundo vai ouvir!'},
 {n:'Volta da Maré',de:'Caco Pé de Pano',em:oficina,pg:600,fala:'Duvido você dar a volta na baía em menos de um minuto e meio. Pega um Siri e me prova.',p:[{t:'Entre em um carro',carro:1},...[[128,-128],[128,-192],[0,-192],[-128,-192],[-192,-64],[-192,64],[-128,192],[0,192],[128,192],[192,64],[128,-32]].map((e,i)=>({t:`Ponto ${i+1} de 11`,em:e,carroJa:1,r:9}))],seg:115,fim:'Tá bom, tá bom. Você voa baixo!'},
 {n:'A noite da festa',de:'Tia Zuza',em:praca,pg:1000,hora:18.2,fala:'A roda-gigante parou! Busca a peça com o Caco, chama a Bia e corre pro píer antes do povo ir embora.',p:[{t:'Pegue a peça na Oficina Pé de Pano',em:oficina},{t:'Busque a Bia na Rádio Maré',em:radio,alerta:1},{t:'Vá a pé até a roda-gigante, no fim do píer',em:pier,pe:1}],seg:230,fim:'Acendeu! Olha a baía inteira brilhando. Essa festa é sua, Dadá.'}];
let mis=null,passo=0,rel=0;
const farolGeo=cil(1,1,7,24);const matBeac=new THREE.MeshBasicMaterial({color:0xffc531,transparent:true,opacity:.35,side:2,depthWrite:false});farolGeo.translate(0,3.5,0);
const beac=new THREE.Mesh(farolGeo,matBeac),beacO=new THREE.Mesh(farolGeo,new THREE.MeshBasicMaterial({color:0x26c6c9,transparent:true,opacity:.3,side:2,depthWrite:false}));beacO.scale.set(3,.35,3);beacO.position.set(oficina[0],.15,oficina[1]);cena.add(beac,beacO);
let tFala=0,tGrande=0,tDica=0;
const fala=(q,t,s=7)=>{const f=$('fala');f.replaceChildren();const b=document.createElement('b');b.textContent=q+': ';f.append(b,t);f.hidden=false;tFala=s};
const grande=(t,s='')=>{const g=$('grande');g.textContent=t;const m=document.createElement('small');m.textContent=s;g.append(m);g.style.opacity=1;tGrande=2.8};
const alvo=()=>{if(mis){const p=mis.p[passo];return p.em||(p.limpo?oficina:null)}return feitas<MISSOES.length?MISSOES[feitas].em:null};
function comecaMissao(){mis=MISSOES[feitas];passo=0;rel=mis.seg||0;if(mis.hora)hora=mis.hora;fala(mis.de,mis.fala,9);grande(mis.n);som('ok');entraPasso()}
function entraPasso(){const p=mis.p[passo];if(p.seg)rel=p.seg;if(p.alerta)sobe(p.alerta,true)}
function perdeu(m){mis=null;grande('Não foi dessa vez',m);som('ruim')}
function missao(dt){
  const v=eu.carro?Math.abs(eu.carro.vf):0;
  if(!mis){if(feitas<MISSOES.length){const e=MISSOES[feitas].em;if(dist(eu.x,eu.z,...e)<(eu.carro?5:2.6)&&v<4&&!alerta)comecaMissao()}return}
  if(rel>0){rel-=dt;if(rel<=0)return perdeu('O tempo acabou. Volte ao ponto amarelo para tentar de novo.')}
  const p=mis.p[passo];let ok=false;
  if(p.carro)ok=!!eu.carro;else if(p.limpo)ok=!alerta;else if(dist(eu.x,eu.z,...p.em)<(p.r||(eu.carro?5.5:3)))ok=p.pe?!eu.carro:p.carroJa?!!eu.carro:true;
  if(ok){passo++;som('pim');if(passo>=mis.p.length){const m=mis;mis=null;feitas++;din+=m.pg;fala(m.de,m.fim,8);grande(feitas==MISSOES.length?'A festa é sua!':'Missão cumprida','+ R$ '+m.pg);som('ok');salva()}else entraPasso()}}

// ---------- guarda ----------
let infr=0;
function sobe(n=1,fixo){if(!fixo){if(infr>0)return;infr=2.5}const a=alerta;alerta=Math.min(3,fixo?Math.max(alerta,n):alerta+n);sumido=0;if(!a&&alerta)som('apito');
  patrulha.forEach((c,i)=>{if(i<alerta&&c.modo=='fora')traz(c)})}
function traz(c){let m=null,q=1e9;for(let i=-N;i<=N;i++)for(let j=-N;j<=N;j++){const d=Math.abs(dist(i*P,j*P,eu.x,eu.z)-100)+R()*30;if(d<q){q=d;m=[i,j]}}const ds=DIRS.filter(d=>vale(m,d));poeNaRua(c,m,um(ds),.2);c.modo='caca';c.o.visible=true}
function limpa(){alerta=0;preso=0;patrulha.forEach(c=>{c.modo='fora';c.x=0;c.z=-900;c.o.visible=false})}
function pega(){const m=Math.min(din,100+alerta*50);din-=m;limpa();if(eu.carro)sai(true);eu.x=32;eu.z=70;mis&&(mis=null);hora+=2;grande('A guarda te parou','Multa de R$ '+m);som('ruim');salva()}

// ---------- colisão ----------
function empurra(o,r){let nx=0,nz=0;for(const s of perto(o.x,o.z)){const px=lim(o.x,s.x0,s.x1),pz=lim(o.z,s.z0,s.z1);let dx=o.x-px,dz=o.z-pz,d=Math.hypot(dx,dz);if(d>=r)continue;
    if(d<1e-4){const e=[o.x-s.x0,s.x1-o.x,o.z-s.z0,s.z1-o.z],k=e.indexOf(Math.min(...e));dx=k==0?-1:k==1?1:0;dz=k==2?-1:k==3?1:0;const q=e[k]+r;o.x+=dx*q;o.z+=dz*q;nx=dx;nz=dz}
    else{dx/=d;dz/=d;o.x+=dx*(r-d);o.z+=dz*(r-d);nx=dx;nz=dz}}
  return nx||nz?[nx,nz]:null}
function bateMuro(c){const s=Math.sin(c.h),k=Math.cos(c.h);let f=0;for(const q of[1.15,-1.15]){const o={x:c.x+s*q,z:c.z+k*q},n=empurra(o,1);if(n){c.x=o.x-s*q;c.z=o.z-k*q;const v=c.vx*n[0]+c.vz*n[1];if(v<0){c.vx-=v*1.25*n[0];c.vz-=v*1.25*n[1];f=Math.max(f,-v)}}}return f}
function mexe(o,nx,nz){if(podeIr(nx,nz)){o.x=nx;o.z=nz;return true}if(podeIr(nx,o.z)){o.x=nx;return false}if(podeIr(o.x,nz))o.z=nz;return false}

// ---------- controles ----------
const tec={},joy={x:0,y:0},bot={};
const MAPA={KeyW:'c',ArrowUp:'c',KeyS:'b',ArrowDown:'b',KeyA:'e',ArrowLeft:'e',KeyD:'d',ArrowRight:'d',ShiftLeft:'r',ShiftRight:'r',Space:'p'};
addEventListener('keydown',e=>{if(!rodando){if(e.code=='Escape'&&comecou)segue();return}if(MAPA[e.code]){tec[MAPA[e.code]]=1;e.preventDefault()}if(e.repeat)return;if(e.code=='KeyE'||e.code=='KeyF')acao();if(e.code=='KeyR')trocaRadio();if(e.code=='KeyH')som('buzina');if(e.code=='Escape'||e.code=='KeyP')pausa()});
addEventListener('keyup',e=>{if(MAPA[e.code])tec[MAPA[e.code]]=0});
addEventListener('blur',()=>{for(const k in tec)tec[k]=0});document.addEventListener('visibilitychange',()=>document.hidden&&rodando&&pausa());
let arr=null;$('c').addEventListener('pointerdown',e=>{if(toque&&e.clientX<innerWidth*.4&&e.clientY>innerHeight*.35){joyIni(e);return}arr={id:e.pointerId,x:e.clientX,y:e.clientY};$('c').setPointerCapture(e.pointerId)});
$('c').addEventListener('pointermove',e=>{if(e.pointerId===jid){joyMove(e);return}if(!arr||arr.id!=e.pointerId)return;const s=toque?.007:.005;camY-=(e.clientX-arr.x)*s;camP=lim(camP+(e.clientY-arr.y)*s*.7,-.05,1.15);arr.x=e.clientX;arr.y=e.clientY;semMexer=0});
let jid=null;const jEl=$('joy');
function joyIni(e){jid=e.pointerId;$('c').setPointerCapture(jid);joyMove(e)}
function joyMove(e){const r=jEl.getBoundingClientRect();let x=(e.clientX-r.left-r.width/2)/50,y=-(e.clientY-r.top-r.height/2)/50;const l=Math.hypot(x,y);if(l>1){x/=l;y/=l}joy.x=x;joy.y=y;jEl.firstElementChild.style.transform=`translate(${x*40}px,${-y*40}px)`}
const solta=e=>{if(arr&&arr.id==e.pointerId)arr=null;if(jid===e.pointerId){jid=null;joy.x=joy.y=0;jEl.firstElementChild.style.transform=''}};$('c').addEventListener('pointerup',solta);$('c').addEventListener('pointercancel',solta);
const segura=(id,k)=>{const b=$(id);b.addEventListener('pointerdown',e=>{bot[k]=1;b.setPointerCapture(e.pointerId);e.preventDefault()});for(const n of['pointerup','pointercancel'])b.addEventListener(n,()=>bot[k]=0)};segura('bB','p');segura('bR','r');
$('bA').addEventListener('pointerdown',e=>{e.preventDefault();acao()});$('bR').addEventListener('pointerdown',()=>eu.carro&&trocaRadio());
const ent=()=>({x:lim((tec.d||0)-(tec.e||0)+joy.x,-1,1),y:lim((tec.c||0)-(tec.b||0)+joy.y,-1,1),r:tec.r||bot.r,p:tec.p||bot.p});

function carroPerto(){let m=null,q=4;for(const c of carros){if(c.guarda||c.modo=='fora')continue;const d=dist(c.x,c.z,eu.x,eu.z);if(d<q){q=d;m=c}}return m}
function acao(){if(!rodando)return;if(eu.carro)return sai();const c=carroPerto();if(!c)return;if(c.modo=='ia'){fala('Motorista','Ei! Pelo menos devolve com o tanque cheio!',3);if(patrulha.some(p=>p.modo!='fora')||R()<.5)sobe()}c.modo='eu';eu.carro=c;c.vx=c.vz=0;semMexer=9;dada.visible=false;som('porta')}
function sai(forca){const c=eu.carro;if(!forca&&Math.hypot(c.vx,c.vz)>7)return;const lx=Math.cos(c.h),lz=-Math.sin(c.h);for(const s of[1.9,-1.9,2.8,-2.8]){const o={x:c.x+lx*s,z:c.z+lz*s};if(podeIr(o.x,o.z)&&!empurra(o,.35)){eu.x=o.x;eu.z=o.z;break}}
  c.modo='parado';eu.carro=null;eu.h=c.h;dada.visible=true;som('porta')}

// ---------- simulação ----------
function dirige(c,dt,thr,st,freio){const s=Math.sin(c.h),k=Math.cos(c.h);let f=c.vx*s+c.vz*k,l=c.vx*k-c.vz*s;const max=c.m.max*(.45+.55*c.vida/100);
  if(thr>0)f+=(f<0?26:c.m.ac*(1-f/max))*thr*dt;else if(thr<0)f+=(f>0?26:f>-9?9:0)*thr*dt;f*=Math.exp(-(thr?.05:.5)*dt);if(freio)f*=Math.exp(-1.5*dt);
  l*=Math.exp(-(freio?1.6:8)*dt);c.st+=(st-c.st)*Math.min(1,dt*9);
  c.h-=c.st*lim(f/7,-1,1)*(2.5/(1+Math.abs(f)*.035))*(freio?1.35:1)*dt;c.vx=s*f+k*l;c.vz=k*f-s*l;c.vf=f;c.desl=Math.abs(l);
  if(!mexe(c,c.x+c.vx*dt,c.z+c.vz*dt)){c.vx*=.9;c.vz*=.9}return bateMuro(c)}
function segueRota(c,dt,vmax,caca){
  let [ax,az]=c.alvo,d=dist(c.x,c.z,ax,az);
  if(d<3){if(!c.meio){const b=[c.a[0]+c.d[0],c.a[1]+c.d[1]];let op=DIRS.filter(q=>vale(b,q)&&!(q[0]==-c.d[0]&&q[1]==-c.d[1])),q;if(caca)q=op.sort((m,n)=>dist((b[0]+m[0])*P,(b[1]+m[1])*P,eu.x,eu.z)-dist((b[0]+n[0])*P,(b[1]+n[1])*P,eu.x,eu.z))[0];else q=um(op);
      c.prox=[b,q];c.alvo=[b[0]*P+q[0]*9-q[1]*3.5,b[1]*P+q[1]*9+q[0]*3.5];c.meio=true}else rota(c,...c.prox);[ax,az]=c.alvo}
  const q=difAng(Math.atan2(ax-c.x,az-c.z),c.h);let v=vmax*(c.meio?.55:1)*Math.max(.25,1-Math.abs(q)*.7),s=Math.sin(c.h),k=Math.cos(c.h);
  if(c.ig>0)c.ig-=dt;else{let tr=false;const ve=(x,z,r)=>{const dx=x-c.x,dz=z-c.z,f=dx*s+dz*k,l=Math.abs(dx*k-dz*s);if(f>0&&f<r&&l<1.7)tr=true};
    for(const o of carros)if(o!=c&&o.modo!='fora'&&!(caca&&o==eu.carro))ve(o.x,o.z,8);if(!caca){if(!eu.carro)ve(eu.x,eu.z,8);for(const g of gente)ve(g.x,g.z,6)}
    if(tr){v=0;c.espera+=dt;if(c.espera>4){c.espera=0;c.ig=2.5}}else c.espera=0}
  c.vf+=lim(v-c.vf,-22*dt,(caca?14:6)*dt);c.h+=lim(q,-2.6*dt,2.6*dt)*Math.min(1,Math.abs(c.vf)/4);c.st=lim(-q,-1,1);
  // empurrões recebidos somem aos poucos
  c.kx=(c.kx||0)*Math.exp(-3*dt);c.kz=(c.kz||0)*Math.exp(-3*dt);c.vx=Math.sin(c.h)*c.vf+c.kx;c.vz=Math.cos(c.h)*c.vf+c.kz;mexe(c,c.x+c.vx*dt,c.z+c.vz*dt);bateMuro(c)}

function passoJogo(dt){tJogo+=dt;infr-=dt;hora=(hora+dt/38)%24;const i=ent();semMexer+=dt;
  // jogadora
  if(eu.carro){const c=eu.carro,f=dirige(c,dt,i.y,i.x,i.p);if(f>5){c.vida=Math.max(0,c.vida-f*.7);som('bate',f/20)}eu.x=c.x;eu.z=c.z;eu.h=c.h;eu.vel=Math.abs(c.vf);eu.y=0;
    if(semMexer>1.1&&Math.abs(c.vf)>2)camY+=difAng(c.vf<-2?c.h:c.h,camY)*Math.min(1,dt*2.6);if(semMexer>1.1)camP+=(.24-camP)*dt*2}
  else{const m=Math.min(1,Math.hypot(i.x,i.y)),v=m*(i.r?7.4:3.9);eu.vel+=(v-eu.vel)*Math.min(1,dt*10);
    if(m>.08){const a=camY+Math.atan2(-i.x,i.y);eu.h+=difAng(a,eu.h)*Math.min(1,dt*12)}
    mexe(eu,eu.x+Math.sin(eu.h)*eu.vel*dt,eu.z+Math.cos(eu.h)*eu.vel*dt);empurra(eu,.35);
    for(const c of carros){if(c.modo=='fora')continue;const s=Math.sin(c.h),k=Math.cos(c.h);for(const q of[1.1,0,-1.1]){const dx=eu.x-c.x-s*q,dz=eu.z-c.z-k*q,d=Math.hypot(dx,dz);if(d<1.35&&d>0){eu.x+=dx/d*(1.35-d);eu.z+=dz/d*(1.35-d)}}}
    if(i.p&&eu.y<=0){eu.vy=5.4;som('pulo')}eu.vy-=15*dt;eu.y=Math.max(0,eu.y+eu.vy*dt);if(eu.y<=0)eu.vy=0;eu.fase+=eu.vel*dt*2.3;
    if(semMexer>2.5&&m>.3)camY+=difAng(eu.h,camY)*dt*.7}
  // carros
  for(const c of carros){if(c.modo=='ia')segueRota(c,dt,10);else if(c.modo=='parado'){c.vx*=Math.exp(-3*dt);c.vz*=Math.exp(-3*dt);mexe(c,c.x+c.vx*dt,c.z+c.vz*dt);c.vf=0;if(Math.abs(c.vx)+Math.abs(c.vz)>.05)bateMuro(c)}
    else if(c.modo=='caca'){const d=dist(c.x,c.z,eu.x,eu.z);
      if(d<34){const q=difAng(Math.atan2(eu.x-c.x,eu.z-c.z),c.h);c.livre=true;c.re=(c.re||0)-dt;if(c.re>0)dirige(c,dt,-1,-lim(q*2,-1,1)*-1);else{dirige(c,dt,d<6&&!eu.carro?(c.vf>1?-1:0):Math.abs(q)>1.4&&c.vf>9?-.4:.92,lim(-q*2,-1,1));c.pr=Math.abs(c.vf)<1.2&&d>7?(c.pr||0)+dt:0;if(c.pr>1.3){c.re=1.1;c.pr=0}}}
      else{if(c.livre){c.livre=false;const a=[no(c.x),no(c.z)],o=DIRS.filter(q=>vale(a,q)).sort((m,n)=>dist((a[0]+m[0])*P,(a[1]+m[1])*P,eu.x,eu.z)-dist((a[0]+n[0])*P,(a[1]+n[1])*P,eu.x,eu.z))[0];c.prox=[a,o];c.meio=true;c.alvo=[a[0]*P+o[0]*9-o[1]*3.5,a[1]*P+o[1]*9+o[0]*3.5]}segueRota(c,dt,20,true)}}}
  for(let a=0;a<carros.length;a++){const A=carros[a];if(A.modo=='fora')continue;for(let b=a+1;b<carros.length;b++){const B=carros[b];if(B.modo=='fora'||Math.abs(A.x-B.x)>5||Math.abs(A.z-B.z)>5)continue;
    for(const p of[1.1,-1.1])for(const q of[1.1,-1.1]){const dx=B.x+Math.sin(B.h)*q-A.x-Math.sin(A.h)*p,dz=B.z+Math.cos(B.h)*q-A.z-Math.cos(A.h)*p,d=Math.hypot(dx,dz);if(d>=2||d<.001)continue;const nx=dx/d,nz=dz/d,o=(2-d)/2;A.x-=nx*o;A.z-=nz*o;B.x+=nx*o;B.z+=nz*o;
      const rv=(A.vx-B.vx)*nx+(A.vz-B.vz)*nz;if(rv>0){const j=rv*.6;A.vx-=nx*j;A.vz-=nz*j;B.vx+=nx*j;B.vz+=nz*j;A.kx=(A.kx||0)-nx*j;A.kz=(A.kz||0)-nz*j;B.kx=(B.kx||0)+nx*j;B.kz=(B.kz||0)+nz*j;
        if((A.modo=='eu'||B.modo=='eu')&&rv>5){const e=eu.carro,o=A==e?B:A;e.vida=Math.max(0,e.vida-rv*.5);som('bate',rv/20);if(o.modo!='parado')sobe()}}}}}
  // pedestres
  for(const g of gente){if(g.cai>0){g.cai-=dt;continue}const L=47;g.t+=g.s*g.v*dt/L;if(g.t>1){g.t=0;g.k=(g.k+1)%4}if(g.t<0){g.t=1;g.k=(g.k+3)%4}
    const h=L/2,q=-h+g.t*L,[lx,lz]=[[q,-h],[h,q],[-q,h],[-h,-q]][g.k];const bx=(g.b[0]+.5)*P+lx,bz=(g.b[1]+.5)*P+lz;g.ox*=Math.exp(-1.2*dt);g.oz*=Math.exp(-1.2*dt);
    if(eu.carro){const c=eu.carro,dx=g.x-c.x,dz=g.z-c.z,d=Math.hypot(dx,dz);if(d<9&&eu.vel>6&&dx*c.vx+dz*c.vz>0){const s=Math.sign(dx*Math.cos(c.h)-dz*Math.sin(c.h))||1;g.ox+=Math.cos(c.h)*s*9*dt;g.oz-=Math.sin(c.h)*s*9*dt;g.pula=.4}
      if(d<1.7&&eu.vel>4){g.cai=2.6;g.ox+=dx/d*2;g.oz+=dz/d*2;som('bate',.2);sobe()}}
    g.pula=Math.max(0,g.pula-dt);g.x=bx+g.ox;g.z=bz+g.oz;g.h=Math.atan2(...[[1,0],[0,1],[-1,0],[0,-1]][g.k])+(g.s<0?Math.PI:0);g.fase+=g.v*dt*2.6}
  // guarda
  if(alerta){let m=1e9;for(const c of patrulha)if(c.modo=='caca'){m=Math.min(m,dist(c.x,c.z,eu.x,eu.z))}
    sumido=m>62?sumido+dt:Math.max(0,sumido-dt*.4);if(sumido>9){alerta--;sumido=0;patrulha.forEach((c,i)=>{if(i>=alerta){c.modo='fora';c.x=0;c.z=-900;c.o.visible=false}});if(!alerta)fala('Dadá','Ufa. Despistei.',3)}
    preso=m<5.5&&eu.vel<(eu.carro?2.5:5)?preso+dt:Math.max(0,preso-dt*2);if(preso>2.2)pega()}
  // oficina
  if(eu.carro&&dist(eu.x,eu.z,...oficina)<5&&eu.vel<2){const c=eu.carro;if(!c.pintou&&(c.vida<100||alerta)){if(din>=50||alerta||mis){din=Math.max(0,din-50);c.vida=100;c.cor=um(CORES.filter(q=>q!=c.cor));c.o.pintura.color.set(c.cor);limpa();fala('Caco','Novinho! Ninguém reconhece mais.',4);som('ok')}else fala('Caco','São R$ 50, freguesa.',3);c.pintou=true}}else if(eu.carro&&dist(eu.x,eu.z,...oficina)>9)eu.carro.pintou=false;
  for(const c of CAJUS)if(!pegos.includes(c.i)&&dist(c.x,c.z,eu.x,eu.z)<(eu.carro?2.4:1.4)){pegos.push(c.i);din+=25;som('pim');grande(`Caju ${pegos.length} de ${CAJUS.length}`,pegos.length==CAJUS.length?'Você achou todos! + R$ 1.000':'+ R$ 25');if(pegos.length==CAJUS.length)din+=1000;salva()}
  missao(dt)}

// ---------- desenho ----------
const M=new THREE.Matrix4(),M2=new THREE.Matrix4(),E=new THREE.Euler(),Q=new THREE.Quaternion(),UM=V(1,1,1),VP=V(0,0,0),cA=new THREE.Color(),cB=new THREE.Color();
const CEU=[[0,'#071c33','#123a4d'],[4.8,'#0e2c4a','#2a5262'],[6,'#4f9fb8','#ffc08a'],[8,'#2f9cc4','#cdeee6'],[16,'#2f97c2','#d6eee0'],[17.8,'#3d7fa0','#ffb36b'],[19.2,'#143a5a','#5a5f6c'],[20.5,'#071c33','#123a4d'],[24,'#071c33','#123a4d']];
const farois=new THREE.SpotLight(0xfff0c8,0,55,.55,.6,1.2);cena.add(farois,farois.target);
const fum=[...Array(24)].map(()=>{const m=new THREE.Mesh(bola(.4,6),new THREE.MeshBasicMaterial({color:0xe8e4da,transparent:true,opacity:0,depthWrite:false}));m.t=0;cena.add(m);return m});let fi=0;
function clima(){let i=0;while(CEU[i+1][0]<hora)i++;const a=CEU[i],b=CEU[i+1],t=(hora-a[0])/(b[0]-a[0]);domo.material.uniforms.a.value.set(a[1]).lerp(cA.set(b[1]),t);domo.material.uniforms.b.value.set(a[2]).lerp(cB.set(b[2]),t);
  const el=Math.sin((hora-5.6)/12.8*Math.PI),dia=lim(el*4,0,1),noite=1-dia,an=(hora-12)/12*Math.PI;const s=domo.material.uniforms.s.value.set(-Math.sin(an),Math.max(.16,el),.45).normalize();domo.material.uniforms.n.value=noite;
  cena.fog.color.copy(domo.material.uniforms.b.value);sol.color.set('#ff9d52').lerp(cA.set('#fff1d6'),lim(el*1.8,0,1));sol.intensity=.35+dia*2.5;if(noite>.95)sol.color.set('#8fb6d6');ceu.intensity=.38+dia*.62;
  const px=Math.round(eu.x/4)*4,pz=Math.round(eu.z/4)*4;sol.target.position.set(px,0,pz);sol.position.set(px+s.x*130,s.y*130,pz+s.z*130);
  mundo.fachadas.forEach(m=>m.emissiveIntensity=noite*.85);mundo.matLamp.emissiveIntensity=noite*2.4;mundo.matPoca.opacity=noite*.5;matFarol.emissiveIntensity=noite*2;mundo.placas.forEach(m=>m.emissiveIntensity=.1+noite*.6);
  const c=eu.carro;farois.intensity=c?noite*3:0;if(c){const x=Math.sin(c.h),z=Math.cos(c.h);farois.position.set(c.x+x*2,1,c.z+z*2);farois.target.position.set(c.x+x*18,0,c.z+z*18)}}
function livre(x,y,z){if(!perto(x,z).length)return true;return!perto(x,z).some(s=>s.h>5&&s.x1-s.x0>2&&y<s.h&&x>s.x0-.4&&x<s.x1+.4&&z>s.z0-.4&&z<s.z1+.4)}
function camera(dt){if(!comecou){const a=tJogo*.05+2.55;cam.position.set(Math.sin(a)*70,24,205+Math.cos(a)*-60);cam.lookAt(0,9,250);return}
  const car=eu.carro,D=car?7.6+eu.vel*.07:4.4,h=car?1.7:1.55,p=camP,fx=-Math.sin(camY)*Math.cos(p),fz=-Math.cos(camY)*Math.cos(p),fy=Math.sin(p),ty=chao(eu.x,eu.z)+eu.y+h;let d=.6;while(d<D&&livre(eu.x+fx*(d+.4),ty+fy*d,eu.z+fz*(d+.4)))d+=.25;camera.d=Math.min(d,(camera.d||D)+dt*8);d=camera.d;
  cam.position.set(eu.x+fx*d,Math.max(.4,ty+fy*d+(car?.6:.2)),eu.z+fz*d);cam.lookAt(eu.x-fx*3,ty+(car?.1:.05)-fy*2,eu.z-fz*3);const f=62+(car?eu.vel*.35:0)+(innerHeight>innerWidth?10:0);if(Math.abs(cam.fov-f)>.2){cam.fov+=(f-cam.fov)*Math.min(1,dt*4);cam.updateProjectionMatrix()}}
function desenha(dt){
  dada.position.set(eu.x,chao(eu.x,eu.z)+eu.y,eu.z);dada.rotation.y=eu.h;const a=lim(eu.vel/6,0,1);dada.anda(eu.y>.05?1.2:eu.fase,a*.95);if(a<.05){dada.t.position.y=Math.sin(tJogo*2)*.008}
  let n=0;for(const c of carros){const y=c.y=(c.y||0)+(chao(c.x,c.z)-(c.y||0))*Math.min(1,dt*12);c.o.position.set(c.x,y+.02,c.z);c.o.rotation.set(0,c.h,(c.modo=='eu'?c.st*Math.min(1,Math.abs(c.vf)/18)*.055:0),'YXZ');c.giro+=c.vf*dt/.36;
    if(c.o.luzes)c.o.luzes.forEach((l,i)=>l.visible=Math.floor(tJogo*5)%2==i);
    M.makeRotationY(c.h).setPosition(c.x,y+.38,c.z);for(const s of[1,-1])for(const f of[1,-1]){E.set(c.giro,f>0?-c.st*.45:0,0,'YXZ');M2.compose(VP.set(s*.82,0,f*c.m.l*.31),Q.setFromEuler(E),UM).premultiply(M);if(c.modo=='fora')M2.makeScale(0,0,0);rodas.setMatrixAt(n++,M2)}}
  rodas.count=n;rodas.instanceMatrix.needsUpdate=true;
  for(const g of gente){const v=dist(g.x,g.z,eu.x,eu.z)<130;g.o.visible=v;if(!v)continue;g.o.position.set(g.x,chao(g.x,g.z)+(g.cai>0?.2:Math.sin(g.pula*7.8)*.5),g.z);g.o.rotation.set(g.cai>.5?-1.45:g.cai>0?-1.45*g.cai*2:0,g.h||0,0,'YXZ');g.o.anda(g.fase,g.cai>0?0:.5)}
  const c=eu.carro;if(c&&(c.desl>4||c.vida<30)&&R()<dt*30){const f=fum[fi++%24],b=c.vida<30?1.7:-1.7;f.position.set(c.x+Math.sin(c.h)*b,.6,c.z+Math.cos(c.h)*b);f.t=1}
  for(const f of fum)if(f.t>0){f.t-=dt*1.3;f.position.y+=dt;f.scale.setScalar(2.4-f.t*1.6);f.material.opacity=Math.max(0,f.t*.35)}
  mundo.roda.rotation.z=tJogo*.12;mundo.cabines.forEach((m,k)=>{const a=tJogo*.12+k*TAU/12;m.position.set(Math.cos(a)*13,16.5+Math.sin(a)*13,290)});mundo.barcos.forEach((b,k)=>{b.position.y=-.4+Math.sin(tJogo+k)*.15;b.rotation.z=Math.sin(tJogo*.8+k)*.06});mundo.mar.material.map.offset.set(tJogo*.012,Math.sin(tJogo*.3)*.05);
  for(const c of CAJUS){c.m.visible=!pegos.includes(c.i);c.m.rotation.y=tJogo*1.6+c.i;c.m.position.y=1.2+Math.sin(tJogo*2+c.i)*.15}
  const al=alvo();beac.visible=!!al&&comecou;if(al){const r=mis&&mis.p[passo].r?7:2.2;beac.position.set(al[0],.1,al[1]);beac.scale.set(r,1+Math.sin(tJogo*3)*.08,r)}beacO.visible=comecou;
  clima();camera(dt);domo.position.copy(cam.position);ren.render(cena,cam)}

// ---------- painel ----------
const mapa=$('mapa').getContext('2d'),fundo=tela(1040,1040,g=>{g.translate(520,520);g.scale(2,2);g.fillStyle='#0b7f8c';g.fillRect(-260,-260,520,520);g.fillStyle='#f1d9a2';g.fillRect(-PRAIA,-PRAIA,PRAIA*2,PRAIA*2);g.fillStyle='#d6cbb1';g.fillRect(-BORDA,-BORDA,BORDA*2,BORDA*2);g.fillStyle='#6fa544';g.fillRect(9,9,46,46);g.fillRect(73,-183,46,46);g.fillStyle='#b5a788';for(const s of solidos)if(s.x1-s.x0>3)g.fillRect(s.x0,s.z0,s.x1-s.x0,s.z1-s.z0);g.fillStyle='#5a6266';for(let i=-N;i<=N;i++){g.fillRect(i*P-7,-199,14,398);g.fillRect(-199,i*P-7,398,14)}g.fillStyle='#b98350';g.fillRect(-6,205,12,55)});
function painel(dt){const t=(i,v)=>{const e=$(i);if(e.textContent!==v)e.textContent=v};t('din','R$ '+din.toLocaleString('pt-BR'));t('caj',`Cajus ${pegos.length}/${CAJUS.length}`);[...$('alerta').children].forEach((e,i)=>e.className=i<alerta?'on':'');
  if(mis){t('mt',mis.n);t('ms',mis.p[passo].t)}else if(feitas<MISSOES.length){t('mt',MISSOES[feitas].n);t('ms',`Encontre ${MISSOES[feitas].de} no ponto amarelo`)}else{t('mt','Cidade livre');t('ms',pegos.length<CAJUS.length?'Ache os cajus escondidos':'Passeie à vontade')}
  t('tempo',mis&&rel>0?`${Math.floor(rel/60)}:${String(Math.floor(rel%60)).padStart(2,'0')}`:'');
  const c=eu.carro;$('vel').hidden=!c;if(c){t('kmh',String(Math.round(eu.vel*3.6)));t('carro',`${c.m.nome}, lataria ${Math.round(c.vida)}%`)}
  let d='';const p=!c&&carroPerto();if(p)d=toque?`Toque em Entrar: ${p.m.nome}`:`E: entrar no ${p.m.nome}`;if(preso>.4)d='A guarda está te parando. Fuja!';$('dica').hidden=!d;if(d)t('dica',d);
  if(toque){t('bA',c?'Sair':'Entrar');$('bA').style.opacity=c||p?1:.45;t('bB',c?'Freio':'Pular');t('bR',c?'Rádio':'Correr')}
  if(tFala>0&&(tFala-=dt)<=0)$('fala').hidden=true;if(tGrande>0&&(tGrande-=dt)<=0)$('grande').style.opacity=0;
  const g=mapa,e=1.55;g.setTransform(1,0,0,1,0,0);g.fillStyle='#0b7f8c';g.fillRect(0,0,340,340);g.translate(170,170);g.scale(e,e);g.rotate(camY+Math.PI);g.translate(-eu.x,-eu.z);g.drawImage(fundo,-260,-260,520,520);
  const al=alvo();if(al){g.strokeStyle='#ffc531';g.lineWidth=5;g.lineJoin='round';const a=[no(eu.x)*P,no(eu.z)*P],b=[no(al[0])*P,no(al[1])*P];g.beginPath();g.moveTo(eu.x,eu.z);if(dist(eu.x,eu.z,...al)>50){g.lineTo(...a);g.lineTo(b[0],a[1]);g.lineTo(...b)}g.lineTo(...al);g.stroke()}
  const pt=(x,z,k,r)=>{const co=Math.cos(camY+Math.PI),si=Math.sin(camY+Math.PI);let dx=x-eu.x,dz=z-eu.z,l=Math.hypot(dx,dz),q=98;if(l>q){dx*=q/l;dz*=q/l}g.fillStyle=k;g.strokeStyle='#12343b';g.lineWidth=1.5;g.beginPath();g.arc(eu.x+dx,eu.z+dz,r,0,7);g.fill();g.stroke()};
  pt(...oficina,'#26c6c9',5);if(al)pt(...al,'#ffc531',7);for(const c of patrulha)if(c.modo=='caca')pt(c.x,c.z,'#f0502f',5);
  g.translate(eu.x,eu.z);g.rotate(-eu.h);g.fillStyle='#fff8e6';g.strokeStyle='#12343b';g.beginPath();g.moveTo(0,8);g.lineTo(6,-6);g.lineTo(0,-3);g.lineTo(-6,-6);g.closePath();g.fill();g.stroke()}

// ---------- som: tudo sintetizado, melodias sorteadas ----------
let ac,mestre,motor,mg,sirene,sg,ruido,radioN=0,prox=0,bat=0;const RADIOS=['Rádio Maré','Caju Lento','Rádio desligado'];
function ligaSom(){if(ac){ac.resume();return}try{ac=new(window.AudioContext||window.webkitAudioContext)();mestre=ac.createGain();mestre.gain.value=.5;mestre.connect(ac.destination);
  motor=ac.createOscillator();motor.type='sawtooth';const f=ac.createBiquadFilter();f.frequency.value=420;mg=ac.createGain();mg.gain.value=0;motor.connect(f).connect(mg).connect(mestre);motor.start();
  sirene=ac.createOscillator();sirene.type='triangle';sg=ac.createGain();sg.gain.value=0;sirene.connect(sg).connect(mestre);sirene.start();
  ruido=ac.createBuffer(1,ac.sampleRate,ac.sampleRate);const d=ruido.getChannelData(0);for(let i=0;i<d.length;i++)d[i]=R()*2-1;
  const o=ac.createBufferSource(),of=ac.createBiquadFilter(),og=ac.createGain(),lf=ac.createOscillator(),lg=ac.createGain();o.buffer=ruido;o.loop=true;of.frequency.value=500;og.gain.value=.03;lf.frequency.value=.13;lg.gain.value=.02;lf.connect(lg).connect(og.gain);o.connect(of).connect(og).connect(mestre);o.start();lf.start()}catch(e){ac=null}}
function nota(f,t,d,v,tipo='triangle'){const o=ac.createOscillator(),g=ac.createGain();o.type=tipo;o.frequency.setValueAtTime(f,t);g.gain.setValueAtTime(v,t);g.gain.exponentialRampToValueAtTime(.001,t+d);o.connect(g).connect(mestre);o.start(t);o.stop(t+d+.02);return o}
function chiado(t,d,v,fr){const s=ac.createBufferSource(),f=ac.createBiquadFilter(),g=ac.createGain();s.buffer=ruido;f.type='bandpass';f.frequency.value=fr;g.gain.setValueAtTime(v,t);g.gain.exponentialRampToValueAtTime(.001,t+d);s.connect(f).connect(g).connect(mestre);s.start(t,R()*.5,d)}
function som(n,k=1){if(!ac)return;const t=ac.currentTime;if(n=='pim'){nota(880,t,.15,.2);nota(1320,t+.08,.25,.2)}else if(n=='ok')[523,659,784,1047].forEach((f,i)=>nota(f,t+i*.09,.35,.2));else if(n=='ruim')[330,277,220].forEach((f,i)=>nota(f,t+i*.16,.4,.2));else if(n=='bate'){k=lim(k,.15,1);chiado(t,.3,k*.9,500);nota(80,t,.2,k*.5)}else if(n=='porta')chiado(t,.1,.4,300);else if(n=='pulo')nota(260,t,.12,.08).frequency.linearRampToValueAtTime(420,t+.1);else if(n=='apito'){nota(2300,t,.18,.12,'square');nota(2300,t+.25,.4,.12,'square')}else if(n=='buzina'){nota(370,t,.4,.15,'square');nota(466,t,.4,.15,'square')}}
const escala=[0,2,4,7,9,12,14],tom=(n,b)=>b*2**(n/12);let mel=[],acorde=[0,5,7,0];
function musica(){if(!ac||!rodando)return;if(prox<ac.currentTime)prox=ac.currentTime+.05;const lento=radioN==1,st=lento?.2:.135;while(prox<ac.currentTime+.25){if(eu.carro&&radioN<2){const p=bat%16,b=acorde[Math.floor(bat/16)%4];if(bat%64==0)mel=[...Array(16)].map(()=>R()<(lento?.35:.55)?um(escala):null);
    if([0,3,8,11].includes(p)&&(!lento||p%8==0))nota(tom(b,p==3||p==11?82:65),prox,.28,.26,'sine');if(!lento&&p%2==0)chiado(prox,.05,p%4==2?.16:.07,6500);if(p==4||p==12)chiado(prox,.09,.14,1800);if(p%8==(lento?4:6))[0,4,7].forEach(q=>nota(tom(b+q,262),prox,lento?.7:.16,.05));
    const m=mel[p];if(m!=null)nota(tom(m+(bat%64>47?b-12:b),392),prox,lento?.5:.2,.08,lento?'sine':'triangle')}bat++;prox+=st}}
function trocaRadio(){if(!eu.carro)return;radioN=(radioN+1)%3;fala('No ar',RADIOS[radioN],2)}
function audio(){if(!ac)return;const t=ac.currentTime,c=eu.carro;mg.gain.setTargetAtTime(c&&rodando?.05+Math.min(.05,eu.vel*.002):0,t,.08);if(c)motor.frequency.setTargetAtTime(48+(eu.vel%11)*7+eu.vel*2,t,.06);let m=999;if(alerta)for(const p of patrulha)if(p.modo=='caca')m=Math.min(m,dist(p.x,p.z,eu.x,eu.z));sg.gain.setTargetAtTime(rodando?lim(.09-m*.001,0,.07):0,t,.1);sirene.frequency.setTargetAtTime(Math.floor(tJogo*2)%2?620:760,t,.05);musica()}

// ---------- telas e memória ----------
const CH='baia-do-caju-1';
const foto=()=>({din,feitas,pegos,hora});
function salva(){try{localStorage.setItem(CH,JSON.stringify(foto()))}catch(e){}}
function carrega(d){if(!d||typeof d!='object')return;din=+d.din||0;feitas=lim(d.feitas|0,0,MISSOES.length);pegos=Array.isArray(d.pegos)?d.pegos.filter(i=>i>=0&&i<CAJUS.length):[];if(d.hora>=0&&d.hora<24)hora=+d.hora}
const mostra=j=>{$('tela').hidden=j;$('hud').hidden=!j;$('toque').hidden=!j||!toque;$('bP').hidden=!j};
function segue(){ligaSom();comecou=rodando=true;mostra(true)}
function pausa(){rodando=false;joy.x=joy.y=0;for(const k in bot)bot[k]=0;salva();$('go').textContent='Continuar';$('txt').textContent='Jogo pausado. Seu progresso fica salvo neste aparelho.';mostra(false);audio()}
$('go').onclick=segue;$('bP').onclick=pausa;$('novo').onclick=()=>{din=feitas=0;pegos=[];hora=9;mis=null;limpa();if(eu.carro)sai(true);eu.x=32;eu.z=70;camY=Math.PI;salva();segue()};
$('ajuda').textContent=toque?'Alavanca à esquerda para andar e dirigir. Arraste à direita para olhar. Fica melhor com o celular deitado.':'WASD ou setas para andar e dirigir. Shift corre, Espaço pula ou freia, E entra no carro, R troca a rádio, H buzina. Arraste o mouse para olhar.';
let qual=toque?1.5:2;function tam(){ren.setPixelRatio(Math.min(devicePixelRatio,qual));ren.setSize(innerWidth,innerHeight,false);cam.aspect=innerWidth/innerHeight;cam.updateProjectionMatrix()}addEventListener('resize',tam);tam();
let ult=0,lentos=0,quadros=0;function laco(t){requestAnimationFrame(laco);const dt=Math.min(.1,(t-ult)/1000||.016);ult=t;if(rodando){const k=Math.ceil(dt/.02);for(let i=0;i<k&&rodando;i++)passoJogo(dt/k);painel(dt);
    if(quadros++>90){if(dt>.03)lentos++;else lentos=Math.max(0,lentos-1);if(lentos>70&&qual>.75){qual=Math.max(.75,qual-.35);lentos=0;tam()}}}else if(!comecou)tJogo+=dt;audio();desenha(dt)}
function inicia(d){let s=null;try{s=JSON.parse(localStorage.getItem(CH))}catch(e){}carrega(d&&d.feitas!=null?d:s);$('txt').textContent='Você é Dadá, entregadora numa cidade à beira-mar. Faça as entregas, fuja da guarda e salve a noite da festa.';$('go').disabled=false;if(feitas||pegos.length){$('go').textContent='Continuar';$('novo').hidden=false}requestAnimationFrame(laco)}
const hot=window.claude&&window.claude.hot;if(hot&&hot.snapshot)hot.snapshot(foto);if(hot&&hot.ready)hot.ready(inicia);else inicia(hot&&hot.data);
window.jogo={eu,carros,gente,patrulha,tec,joy,MISSOES,CAJUS,passo:passoJogo,acao,sobe,pausa,segue,olha:(y,p)=>{camY=y;camP=p;semMexer=-99},set hora(h){hora=h},get estado(){return{hora,din,alerta,feitas,passo,mis:mis&&mis.n,rel,preso,pegos:pegos.length,calls:ren.info.render.calls,tris:ren.info.render.triangles}}};
}

#!/usr/bin/env python3
"""Interface web do cortador. Rode:  python app.py   e abra http://localhost:8000"""
import json
import os
import re
import sys
import threading
import traceback
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

from cortador.pipeline import processar

AQUI = os.path.dirname(os.path.abspath(__file__))
TRABALHOS = os.path.join(AQUI, 'trabalhos')
ESTADO = {}
SEGURO = re.compile(r'^[A-Za-z0-9_.-]+$')

PAGINA = r"""<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Cortador de Filmes</title>
<style>
:root{--bg:#0e0e11;--card:#18181d;--line:#2a2a31;--txt:#f2f2f4;--sub:#9a9aa5;--acc:#ffd400;--red:#ff3b30}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--txt);font:15px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}
main{max-width:1100px;margin:0 auto;padding:32px 20px 80px}
h1{font-size:28px;margin:0 0 4px}p.sub{color:var(--sub);margin:0 0 24px}
.card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:20px;margin-bottom:20px}
.drop{border:2px dashed var(--line);border-radius:12px;padding:28px;text-align:center;cursor:pointer;color:var(--sub)}
.drop.ok{border-color:var(--acc);color:var(--txt)}.drop:hover{border-color:#555}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:14px;margin-top:16px}
label{display:block;font-size:13px;color:var(--sub)}input[type=number],input[type=text]{width:100%;margin-top:4px;padding:9px 10px;border-radius:8px;border:1px solid var(--line);background:#111;color:var(--txt);font-size:15px}
.chk{display:flex;gap:8px;align-items:center;color:var(--txt);font-size:14px;margin-top:10px}
button{background:var(--acc);color:#000;border:0;border-radius:10px;padding:12px 22px;font-weight:700;font-size:15px;cursor:pointer}
button:disabled{opacity:.5;cursor:default}button.sec{background:#2a2a31;color:var(--txt);padding:6px 12px;font-size:13px;font-weight:600}
.bar{height:10px;background:#222;border-radius:6px;overflow:hidden;margin:12px 0 6px}.bar i{display:block;height:100%;width:0;background:var(--acc);transition:width .4s}
#msg{color:var(--sub)}.erro{color:var(--red);white-space:pre-wrap}
.res{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:20px}
.res video{width:100%;aspect-ratio:9/16;background:#000;border-radius:10px}
.res h3{margin:10px 0 6px;font-size:16px}.tag{display:inline-block;font-size:12px;background:#222;border-radius:6px;padding:2px 7px;margin:0 4px 4px 0;color:var(--sub)}
.campo{font-size:13px;color:var(--sub);margin-top:8px}.campo b{color:var(--txt);font-weight:600}
.linha{display:flex;gap:8px;margin-top:10px;flex-wrap:wrap}a.sec{color:var(--txt);text-decoration:none;background:#2a2a31;border-radius:10px;padding:6px 12px;font-size:13px;font-weight:600}
</style></head><body><main>
<h1>Cortador de Filmes</h1>
<p class="sub">Envie um filme e receba cortes verticais com gancho nos primeiros segundos, legenda animada, final em suspense e pergunta para os comentários.</p>

<div class="card">
  <div class="grid" style="margin-top:0;grid-template-columns:2fr 1fr">
    <div class="drop" id="dv">Clique ou arraste o <b>filme</b> aqui<br><small>mp4, mkv, mov...</small></div>
    <div class="drop" id="ds">Legenda <b>.srt</b> (opcional,<br>melhora muito a análise)</div>
  </div>
  <input type="file" id="fv" accept="video/*,.mkv" hidden><input type="file" id="fs" accept=".srt" hidden>
  <div class="grid">
    <label>Nome do filme<input type="text" id="filme" placeholder="ex.: Tropa de Elite"></label>
    <label>Quantidade de cortes<input type="number" id="qtd" value="5" min="1" max="30"></label>
    <label>Duração mínima (s)<input type="number" id="dmin" value="30" min="10"></label>
    <label>Duração máxima (s)<input type="number" id="dmax" value="60" min="15"></label>
    <label>Zoom do filme<input type="number" id="zoom" value="1" min="1" max="2" step="0.1"></label>
  </div>
  <label class="chk"><input type="checkbox" id="flash" checked> Abrir com o momento mais forte ("momentos antes...")</label>
  <label class="chk"><input type="checkbox" id="transcrever"> Sem .srt: transcrever as falas automaticamente (faster-whisper)</label>
  <label class="chk"><input type="checkbox" id="ia"> Usar o Claude para escolher os cortes e escrever títulos e perguntas</label>
  <div style="margin-top:18px"><button id="go" disabled>Gerar cortes</button></div>
  <div id="prog" hidden><div class="bar"><i id="pb"></i></div><div id="msg"></div></div>
</div>

<div class="res" id="res"></div>

<script>
const $=id=>document.getElementById(id);let video=null,srt=null;
function liga(drop,inp,cb){drop.onclick=()=>inp.click();inp.onchange=()=>inp.files[0]&&cb(inp.files[0]);
 drop.ondragover=e=>{e.preventDefault()};drop.ondrop=e=>{e.preventDefault();e.dataTransfer.files[0]&&cb(e.dataTransfer.files[0])}}
liga($('dv'),$('fv'),f=>{video=f;$('dv').classList.add('ok');$('dv').innerHTML='<b>'+f.name+'</b><br><small>'+(f.size/1e9).toFixed(2)+' GB</small>';$('go').disabled=false;
 if(!$('filme').value)$('filme').value=f.name.replace(/\.[^.]+$/,'').replace(/[._]/g,' ')});
liga($('ds'),$('fs'),f=>{srt=f;$('ds').classList.add('ok');$('ds').innerHTML='<b>'+f.name+'</b>'});
function envia(f,url){return new Promise((ok,err)=>{const x=new XMLHttpRequest();x.open('POST',url);
 x.upload.onprogress=e=>{if(e.lengthComputable){$('pb').style.width=(e.loaded/e.total*100)+'%';$('msg').textContent='Enviando '+f.name+'... '+Math.round(e.loaded/e.total*100)+'%'}};
 x.onload=()=>x.status==200?ok(JSON.parse(x.responseText)):err(x.responseText);x.onerror=()=>err('falha de rede');x.send(f)})}
$('go').onclick=async()=>{
 $('go').disabled=true;$('prog').hidden=false;$('res').innerHTML='';$('msg').className='';
 try{
  const r=await envia(video,'/enviar?nome='+encodeURIComponent(video.name));const id=r.id;
  if(srt)await envia(srt,'/enviar?id='+id+'&nome='+encodeURIComponent(srt.name));
  const op={id,filme:$('filme').value,qtd:+$('qtd').value,dmin:+$('dmin').value,dmax:+$('dmax').value,zoom:+$('zoom').value,
   flash:$('flash').checked,transcrever:$('transcrever').checked,ia:$('ia').checked};
  await fetch('/processar',{method:'POST',body:JSON.stringify(op)});acompanha(id);
 }catch(e){$('msg').className='erro';$('msg').textContent='Erro: '+e;$('go').disabled=false}};
async function acompanha(id){const s=await (await fetch('/status/'+id)).json();
 $('pb').style.width=(s.frac*100)+'%';$('msg').textContent=s.msg||'';
 if(s.erro){$('msg').className='erro';$('msg').textContent='Erro: '+s.erro;$('go').disabled=false;return}
 if(s.cortes){mostra(id,s.cortes);$('go').disabled=false;return}setTimeout(()=>acompanha(id),1500)}
const esc=t=>String(t).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
function mostra(id,cs){$('res').innerHTML=cs.map(c=>{const u='/arquivo/'+id+'/'+c.arquivo;const n=c.notas;
 const post=c.legenda+'\n\n'+c.hashtags;return `<div class="card" style="padding:14px">
 <video src="${u}" controls preload="metadata"></video>
 <h3>Parte ${c.parte}: ${esc(c.titulo)}</h3>
 <span class="tag">${c.inicio_hms} → ${c.fim_hms}</span><span class="tag">${c.duracao}s</span>
 <span class="tag">gancho ${n.gancho}</span><span class="tag">retenção ${n.retencao}</span><span class="tag">final ${n.final}</span>${n.ia!=null?`<span class="tag">IA ${n.ia}/10</span>`:''}
 <div class="campo">Pergunta para fixar nos comentários: <b>${esc(c.pergunta)}</b></div>
 <div class="campo">Legenda do post: <b>${esc(c.legenda)}</b><br>${esc(c.hashtags)}</div>
 ${c.motivo?`<div class="campo">Por quê: ${esc(c.motivo)}</div>`:''}
 <div class="linha"><a class="sec" href="${u}" download>Baixar vídeo</a>
 <button class="sec" data-t="${esc(post)}" onclick="navigator.clipboard.writeText(this.dataset.t);this.textContent='Copiado!'">Copiar legenda</button></div></div>`}).join('')}
</script></main></body></html>"""


def trabalho(op):
    tid = op['id']
    pasta = os.path.join(TRABALHOS, tid)
    arqs = os.listdir(pasta)
    video = next(os.path.join(pasta, a) for a in arqs if a.startswith('video.'))
    srt = next((os.path.join(pasta, a) for a in arqs if a.startswith('legenda.')), None)

    def prog(msg, frac):
        ESTADO[tid].update(msg=msg, frac=frac)

    try:
        res = processar(video, os.path.join(pasta, 'cortes'), legendas=srt,
                        transcrever=bool(op.get('transcrever')) and not srt,
                        qtd=int(op.get('qtd', 5)), dmin=float(op.get('dmin', 30)), dmax=float(op.get('dmax', 60)),
                        flash=bool(op.get('flash', True)), zoom=float(op.get('zoom', 1)),
                        usar_ia=bool(op.get('ia')), filme=op.get('filme', ''), progresso=prog)
        ESTADO[tid]['cortes'] = res
    except Exception as e:
        traceback.print_exc()
        ESTADO[tid]['erro'] = str(e)


class H(BaseHTTPRequestHandler):
    def _json(self, obj, code=200):
        b = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == '/':
            b = PAGINA.encode()
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.send_header('Content-Length', str(len(b)))
            self.end_headers()
            self.wfile.write(b)
        elif u.path.startswith('/status/'):
            tid = u.path.split('/')[2]
            self._json(ESTADO.get(tid, {'erro': 'trabalho não encontrado'}))
        elif u.path.startswith('/arquivo/'):
            partes = u.path.split('/')
            if len(partes) != 4 or not SEGURO.match(partes[2]) or not SEGURO.match(partes[3]):
                return self._json({'erro': 'caminho inválido'}, 400)
            self._arquivo(os.path.join(TRABALHOS, partes[2], 'cortes', partes[3]))
        else:
            self._json({'erro': 'não encontrado'}, 404)

    def _arquivo(self, caminho):
        if not os.path.isfile(caminho):
            return self._json({'erro': 'não encontrado'}, 404)
        tam = os.path.getsize(caminho)
        ini, fim = 0, tam - 1
        m = re.match(r'bytes=(\d*)-(\d*)', self.headers.get('Range', ''))
        if m and (m.group(1) or m.group(2)):
            if m.group(1):
                ini = int(m.group(1))
                fim = int(m.group(2)) if m.group(2) else tam - 1
            else:
                ini = max(0, tam - int(m.group(2)))
            fim = min(fim, tam - 1)
            self.send_response(206)
            self.send_header('Content-Range', f'bytes {ini}-{fim}/{tam}')
        else:
            self.send_response(200)
        self.send_header('Content-Type', 'video/mp4')
        self.send_header('Accept-Ranges', 'bytes')
        self.send_header('Content-Length', str(fim - ini + 1))
        self.end_headers()
        with open(caminho, 'rb') as f:
            f.seek(ini)
            falta = fim - ini + 1
            while falta > 0:
                bloco = f.read(min(1 << 20, falta))
                if not bloco:
                    break
                try:
                    self.wfile.write(bloco)
                except (BrokenPipeError, ConnectionResetError):
                    return
                falta -= len(bloco)

    def do_POST(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        n = int(self.headers.get('Content-Length', 0))
        if u.path == '/enviar':
            nome = os.path.basename(q.get('nome', ['arquivo'])[0])
            ext = os.path.splitext(nome)[1].lower()
            if not re.match(r'^\.[a-z0-9]{1,5}$', ext):
                return self._json({'erro': 'extensão inválida'}, 400)
            tid = q.get('id', [None])[0]
            if tid is None:
                tid = uuid.uuid4().hex[:12]
                destino = 'video' + ext
            elif SEGURO.match(tid) and os.path.isdir(os.path.join(TRABALHOS, tid)):
                destino = 'legenda' + ext
            else:
                return self._json({'erro': 'trabalho inválido'}, 400)
            pasta = os.path.join(TRABALHOS, tid)
            os.makedirs(pasta, exist_ok=True)
            with open(os.path.join(pasta, destino), 'wb') as f:
                while n > 0:
                    b = self.rfile.read(min(1 << 20, n))
                    if not b:
                        break
                    f.write(b)
                    n -= len(b)
            return self._json({'id': tid})
        if u.path == '/processar':
            op = json.loads(self.rfile.read(n) or b'{}')
            tid = op.get('id', '')
            if not SEGURO.match(tid) or not os.path.isdir(os.path.join(TRABALHOS, tid)):
                return self._json({'erro': 'trabalho inválido'}, 400)
            ESTADO[tid] = {'msg': 'Começando...', 'frac': 0.0}
            threading.Thread(target=trabalho, args=(op,), daemon=True).start()
            return self._json({'ok': True})
        self._json({'erro': 'não encontrado'}, 404)

    def log_message(self, *a):
        pass


if __name__ == '__main__':
    porta = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
    os.makedirs(TRABALHOS, exist_ok=True)
    print(f'Cortador de Filmes rodando em http://localhost:{porta}')
    ThreadingHTTPServer(('127.0.0.1', porta), H).serve_forever()

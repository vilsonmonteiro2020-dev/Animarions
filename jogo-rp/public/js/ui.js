// Interface: ajudantes de DOM, avisos, chat, painéis.
const $ = id => document.getElementById(id);
function el(tag, props = {}, ...filhos) { const e = document.createElement(tag); for (const k in props) k.startsWith('on') ? e.addEventListener(k.slice(2), props[k]) : k in e ? e[k] = props[k] : e.setAttribute(k, props[k]); e.append(...filhos.filter(f => f != null)); return e; }
const IC = {
  cel: 'M7 2h10a1 1 0 011 1v18a1 1 0 01-1 1H7a1 1 0 01-1-1V3a1 1 0 011-1zM11 19h2', chat: 'M4 4h16v12H10l-5 4v-4H4z', tela: 'M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5',
  soco: 'M5 11V8a2 2 0 014 0V6a2 2 0 014 0v1a2 2 0 014 0v2a2 2 0 013 2v4a6 6 0 01-6 6h-3a6 6 0 01-6-6zM9 8v4M13 7v5M17 9v3', arma: 'M3 7h17v4h-8l-1 3H8l-1 5H3l2-8H3zM20 7v2', pulo: 'M12 20V5M5 12l7-7 7 7',
  carro: 'M3 16v-4l3-6h12l3 6v4zM3 12h18M6 16v3M18 16v3M7 14h1M16 14h1', gas: 'M12 19V6M6 12l6-6 6 6M6 3h12', re: 'M12 5v13M6 12l6 6 6-6', freio: 'M12 3a9 9 0 100 18 9 9 0 000-18zM10 16V8h3a2.500 2.500 0 010 5h-3', buz: 'M4 10v4h4l7 5V5L8 10zM18 9a4 4 0 010 6', radio: 'M9 18V6l10-2v12M9 18a2.500 2.500 0 11-5 0 2.500 2.500 0 015 0zM19 16a2.500 2.500 0 11-5 0 2.500 2.500 0 015 0z',
  fx: 'M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2 2M16 16l2 2M18 6l-2 2M8 16l-2 2M12 10a2 2 0 100 4 2 2 0 000-4z',
  volta: 'M15 5l-7 7 7 7', x: 'M6 6l12 12M18 6L6 18', mapa: 'M9 4L3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14', trab: 'M3 8h18v12H3zM9 8V4h6v4M3 13h18', banco: 'M3 9l9-5 9 5zM5 9v8M10 9v8M14 9v8M19 9v8M3 20h18', bolsa: 'M5 8h14l1 13H4zM8 8a4 4 0 018 0', id: 'M3 5h18v14H3zM8 10a1.500 1.500 0 100 .1M5.500 16a2.500 2.500 0 015 0M14 10h4M14 14h4', emo: 'M12 3a9 9 0 100 18 9 9 0 000-18zM8 14a4.500 4.500 0 008 0M9 9v1M15 9v1', sos: 'M5 3h4l2 5-3 2a12 12 0 006 6l2-3 5 2v4a2 2 0 01-2 2A17 17 0 013 5a2 2 0 012-2z', gente: 'M8 11a3 3 0 100-6 3 3 0 000 6zM2 20a6 6 0 0112 0M16 5a3 3 0 010 6M17 14a6 6 0 015 6', conf: 'M4 7h10M18 7h2M4 17h2M10 17h10M16 5v4M8 15v4', aju: 'M12 3a9 9 0 100 18 9 9 0 000-18zM9.500 9.500a2.500 2.500 0 113.500 2.300c-.7.3-1 .8-1 1.700M12 17v.1',
};
const ic = n => { const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), p = document.createElementNS(s.namespaceURI, 'path'); s.setAttribute('viewBox', '0 0 24 24'); s.setAttribute('class', 'ic'); p.setAttribute('d', IC[n]); s.append(p); return s; };
for (const [b, i] of Object.entries({ 'b-cel': 'cel', 'b-chat': 'chat', 'b-tela': 'tela', 'b-ataque': 'soco', 'b-arma': 'arma', 'b-pulo': 'pulo', 'b-carro': 'carro', 'b-gas': 'gas', 'b-re': 're', 'b-freio': 'freio', 'b-buz': 'buz', 'b-radio': 'radio', 'p-volta': 'volta', 'p-fecha': 'x' })) $(b).append(ic(i));

const UI = {
  aviso(t, tipo = '') { const p = el('p', { className: tipo, textContent: t }), a = $('avisos'); a.append(p); while (a.children.length > 3) a.firstChild.remove(); setTimeout(() => p.remove(), 3800); tipo === 'ruim' ? Som.erro() : Som.aviso(); },
  log(cls, quem, t) { const p = el('p', { className: cls }); if (quem) p.append(el('b', { textContent: quem + ' ' })); p.append(t); const l = $('log'); l.append(p); while (l.children.length > 6) l.firstChild.remove(); setTimeout(() => p.remove(), 22000); Som.msg(); },
  pilha: [],
  abrir(titulo, monta, raiz = true) { if (raiz) { this.pilha = []; this.em = performance.now(); } this.pilha.push([titulo, monta]); this.render(); $('painel').hidden = false; },
  render() { const t = this.pilha.at(-1); if (!t) return; const y = this._t === t[0] ? $('corpo').scrollTop : 0; this._t = t[0]; $('caixa').querySelector('h2').textContent = t[0]; $('corpo').replaceChildren(); t[1]($('corpo')); $('corpo').scrollTop = y; $('p-volta').style.visibility = this.pilha.length > 1 ? '' : 'hidden'; },
  voltar() { this.pilha.pop(); this.pilha.length ? this.render() : this.fechar(); },
  fechar() { this.pilha = []; this._t = null; $('painel').hidden = true; },
  get aberto() { return !$('painel').hidden || !$('chat').hidden; },
  item(t, sub, preco, fn, sel) { const e = el(fn ? 'button' : 'div', { className: 'item' + (sel ? ' sel' : '') }, el('span', {}, el('b', { textContent: t }), sub ? el('small', { textContent: sub }) : null), preco != null ? el('em', { textContent: typeof preco === 'number' ? reais(preco) : preco }) : null); if (fn) { e.type = 'button'; e.onclick = fn; } return e; },
  valor(rot, max, fn) { // pede um valor em dinheiro
    this.abrir(rot, c => {
      const i = el('input', { type: 'number', inputMode: 'numeric', min: 1, max, placeholder: 'Valor em R$', id: 'v-valor' });
      c.append(el('p', { textContent: max < 1e6 ? `Disponível: ${reais(max)}` : 'Quanto?' }), i, el('button', { className: 'cta', textContent: 'Confirmar', onclick: () => { const v = Math.floor(+i.value); if (!(v > 0 && v <= max)) return this.aviso('Valor inválido', 'ruim'); this.voltar(); fn(v); } }));
    }, false);
  },
  tags: new Map(),
  tag(id, nome, cor, pos, cam, d, bolha) { // nome projetado na tela
    let t = this.tags.get(id); if (!t) { const q = el('q'), s = el('span'); t = { e: el('div', { className: 'tag' }, el('div', {}, q, s)), q, s }; $('tags').append(t.e); this.tags.set(id, t); }
    const v = (this._v ||= new THREE.Vector3()).copy(pos).project(cam), ok = v.z < 1 && d < 38 && Math.abs(v.x) < 1.2;
    t.e.style.display = ok ? '' : 'none'; t.viva = true; if (!ok) return;
    if (t.n !== nome) t.s.textContent = t.n = nome; t.s.style.color = cor;
    const b = bolha && bolha.ate > performance.now() ? bolha : null; if (t.b !== b) { t.b = b; t.q.textContent = b ? b.t : ''; t.q.className = b ? b.c : ''; }
    t.e.style.transform = `translate(${((v.x + 1) / 2 * innerWidth).toFixed(1)}px,${((1 - v.y) / 2 * innerHeight).toFixed(1)}px)`; t.e.style.opacity = d > 26 ? .6 : 1;
  },
  limparTags() { for (const [k, t] of this.tags) { if (!t.viva) { t.e.remove(); this.tags.delete(k); } t.viva = false; } },
};
$('p-fecha').onclick = () => UI.fechar(); $('p-volta').onclick = () => UI.voltar();
$('painel').addEventListener('pointerdown', e => { if (e.target.id === 'painel') UI.fechar(); });
// o toque que abriu o painel não pode "atravessar" e clicar num item dele
$('painel').addEventListener('click', e => { if (performance.now() - UI.em < 400) { e.stopPropagation(); e.preventDefault(); } }, true);

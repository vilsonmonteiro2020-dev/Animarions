// Sons 100% sintetizados (sem arquivos).
const Som = {
  ligar() {
    if (this.a) return void this.a.resume();
    const A = window.AudioContext || window.webkitAudioContext; if (!A) return;
    const a = this.a = new A(), o = (t, f) => { const x = a.createOscillator(); x.type = t; x.frequency.value = f; x.start(); return x; };
    this.g = a.createGain(); this.g.gain.value = this.mudo ? 0 : .5; this.g.connect(a.destination);
    const b = this.ruidoB = a.createBuffer(1, a.sampleRate, a.sampleRate), d = b.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    this.mot = o('sawtooth', 50); this.mot2 = o('square', 25); this.mg = a.createGain(); this.mg.gain.value = 0; const f = this.mf = a.createBiquadFilter(); f.frequency.value = 300; this.mot.connect(f); this.mot2.connect(f); f.connect(this.mg).connect(this.g);
    this.sir = o('triangle', 700); this.sg = a.createGain(); this.sg.gain.value = 0; this.sir.connect(this.sg).connect(this.g);
    const m = a.createBufferSource(); m.buffer = b; m.loop = true; const mf = a.createBiquadFilter(); mf.frequency.value = 420; this.marG = a.createGain(); this.marG.gain.value = 0; m.connect(mf).connect(this.marG).connect(this.g); m.start();
  },
  mudar(m) { this.mudo = m; if (this.a) this.g.gain.value = m ? 0 : .5; },
  tom(f, dur, tipo = 'sine', vol = .2, q = 0, f2) { const a = this.a; if (!a) return; const o = a.createOscillator(), g = a.createGain(), t = a.currentTime + q; o.type = tipo; o.frequency.setValueAtTime(f, t); if (f2) o.frequency.exponentialRampToValueAtTime(f2, t + dur); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur); o.connect(g).connect(this.g); o.start(t); o.stop(t + dur); },
  ruido(dur, freq, vol = .3, q = 0, tipo = 'lowpass') { const a = this.a; if (!a) return; const s = a.createBufferSource(), f = a.createBiquadFilter(), g = a.createGain(), t = a.currentTime + q; s.buffer = this.ruidoB; f.type = tipo; f.frequency.value = freq; g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur); s.connect(f).connect(g).connect(this.g); s.start(t); s.stop(t + dur); },
  tiro(v = 1) { this.ruido(.22, 2600, .5 * v); this.tom(160, .15, 'square', .25 * v, 0, 40); },
  soco() { this.ruido(.1, 700, .4); }, batida(v) { this.ruido(.3, 1300, clamp(v / 25, .08, .6)); this.tom(90, .15, 'square', .1, 0, 40); },
  dinheiro() { this.tom(880, .1, 'triangle', .2); this.tom(1320, .22, 'triangle', .2, .08); }, aviso() { this.tom(620, .09, 'triangle', .15); this.tom(820, .14, 'triangle', .15, .09); },
  erro() { this.tom(220, .2, 'square', .08); }, msg() { this.tom(1000, .06, 'sine', .08); }, buzina() { this.tom(400, .35, 'square', .09); this.tom(505, .35, 'square', .09); },
  quadro(carro, v, acel, sirene, mar) {
    const a = this.a; if (!a) return; const t = a.currentTime, m = v % 13 / 13, f = 42 + m * 75 + v * 1.1;
    this.mot.frequency.setTargetAtTime(f, t, .06); this.mot2.frequency.setTargetAtTime(f / 2, t, .06); this.mf.frequency.setTargetAtTime(220 + v * 16 + (acel ? 380 : 0), t, .1); this.mg.gain.setTargetAtTime(carro ? (acel ? .13 : .07) : 0, t, .1);
    this.sir.frequency.setTargetAtTime(780 + Math.sin(t * 4.2) * 300, t, .02); this.sg.gain.setTargetAtTime(sirene * .1, t, .1); this.marG.gain.setTargetAtTime(mar * .12, t, .4); this.tocarRadio(carro);
  },
  // rádio do carro: duas estações geradas por um sequenciador
  RADIOS: ['Desligado', 'Maresia FM', 'Baile FM'], radio: 1, passo: 0, prox: 0,
  tocarRadio(carro) {
    const a = this.a; if (!carro || !this.radio) return void (this.prox = 0);
    if (!this.prox) this.prox = a.currentTime + .05;
    const nota = n => 55 * 2 ** (n / 12);
    while (this.prox < a.currentTime + .15) {
      const q = this.prox - a.currentTime, p = this.passo++, s = p % 16, c = [0, -4, 3, -2][(p >> 4) % 4];
      if (this.radio === 1) {
        if (s % 2 === 0) this.tom(nota(c + (s % 8 === 6 ? 12 : 0)), .16, 'sawtooth', .09, q); if (s % 8 === 0) this.tom(120, .16, 'sine', .3, q, 42); if (s % 8 === 4) this.ruido(.14, 1800, .13, q, 'highpass');
        this.tom(nota(c + 24 + [0, 7, 12, 15, 19, 15, 12, 7][(p * 3) % 8]), .12, 'square', .022, q); if (s === 0) for (const n of [24, 27, 31]) this.tom(nota(c + n + (c === 3 || c === -2 || c === -4 ? (n === 27 ? 1 : 0) : 0)), 1.7, 'triangle', .035, q); this.prox += .127;
      } else {
        if ([0, 3, 6, 10, 12].includes(s)) this.tom(150, .2, 'sine', .34, q, 45); if ([4, 7, 12, 15].includes(s)) this.ruido(.08, 1500, .17, q, 'bandpass'); if (s % 4 === 2) this.ruido(.03, 7000, .08, q, 'highpass');
        if ([0, 3, 6, 8, 11, 14].includes(s)) this.tom(nota(24 + [0, 0, 3, 0, -2, 0][s % 6]), .1, 'square', .05, q); this.prox += .115;
      }
    }
  },
};

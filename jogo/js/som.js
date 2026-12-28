// Todo o som é sintetizado na hora: motor, mar, sirene, passos e três rádios.
const RADIOS = ['Maré FM · batidão', 'Brisa 90.1 · bossa', 'Neon 88 · synth'];
const Som = (() => {
  let A, saida, ruido, motor, mg, mf, marG, chG, sirG, sirO, radG, passo16 = 0, prox = 0; const nota = n => 440 * 2 ** ((n - 69) / 12);
  const ok = () => A && A.state === 'running' && S.som;
  function liga() {
    if (A) { if (A.state !== 'running') A.resume().catch(() => {}); return; }
    try {
      A = new (window.AudioContext || window.webkitAudioContext)(); saida = A.createGain(); saida.gain.value = S.som ? .7 : 0; const cp = A.createDynamicsCompressor(); saida.connect(cp); cp.connect(A.destination);
      ruido = A.createBuffer(1, A.sampleRate * 2, A.sampleRate); const d = ruido.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
      motor = A.createOscillator(); const m2 = A.createOscillator(); motor.type = 'sawtooth'; m2.type = 'square'; mf = A.createBiquadFilter(); mf.type = 'lowpass'; mf.frequency.value = 300; mg = A.createGain(); mg.gain.value = 0; motor.connect(mf); m2.connect(mf); mf.connect(mg); mg.connect(saida); motor.start(); m2.start(); motor.m2 = m2;
      const laco = (f, tipo) => { const s = A.createBufferSource(), b = A.createBiquadFilter(), g = A.createGain(); s.buffer = ruido; s.loop = true; b.type = tipo; b.frequency.value = f; g.gain.value = 0; s.connect(b); b.connect(g); g.connect(saida); s.start(); return g; };
      marG = laco(520, 'lowpass'); chG = laco(2600, 'highpass');
      sirO = A.createOscillator(); sirO.type = 'triangle'; sirG = A.createGain(); sirG.gain.value = 0; sirO.connect(sirG); sirG.connect(saida); sirO.start(); radG = A.createGain(); radG.gain.value = 0; radG.connect(saida); prox = A.currentTime;
      A.resume().catch(() => {});
    } catch (e) { A = null; }
  }
  function tom(f, dur, vol, tipo = 'sine', t = A.currentTime, ate = 0, dest = saida) { const o = A.createOscillator(), g = A.createGain(); o.type = tipo; o.frequency.setValueAtTime(f, t); if (ate) o.frequency.exponentialRampToValueAtTime(ate, t + dur); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0008, t + dur); o.connect(g); g.connect(dest); o.start(t); o.stop(t + dur + .02); }
  function chiado(dur, vol, f, tipo = 'bandpass', t = A.currentTime, dest = saida) { const s = A.createBufferSource(), b = A.createBiquadFilter(), g = A.createGain(); s.buffer = ruido; b.type = tipo; b.frequency.value = f; g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0008, t + dur); s.connect(b); b.connect(g); g.connect(dest); s.start(t, Math.random()); s.stop(t + dur + .02); }
  function toca(est, p, t) {
    const b = p % 16, c = Math.floor(p / 16) % 4;
    if (est === 0) { if ([0, 3, 6, 10, 12].includes(b)) tom(b % 6 ? 120 : 150, .16, .55, 'sine', t, 42, radG); if ([4, 7, 11, 14].includes(b)) chiado(.07, .3, 1900, 'bandpass', t, radG); if (b % 2) chiado(.03, .1, 7000, 'highpass', t, radG); if ([0, 3, 6, 8, 11].includes(b)) tom(nota([57, 57, 60, 55][c] + [0, 0, 3, 7, 5][[0, 3, 6, 8, 11].indexOf(b)]), .13, .12, 'square', t, 0, radG); }
    if (est === 1) { const ac = [[60, 64, 67, 71], [57, 60, 64, 67], [62, 65, 69, 72], [55, 59, 62, 65]][c]; if ([0, 3, 6, 10, 13].includes(b)) ac.forEach((n, i) => tom(nota(n), .5, .075, 'triangle', t + i * .012, 0, radG)); if (b % 8 === 0) tom(nota(ac[0] - 24 + (b ? 7 : 0)), .5, .3, 'sine', t, 0, radG); if (b % 2 === 0) chiado(.04, .05, 6000, 'highpass', t, radG); if ([2, 7, 11].includes(b)) tom(nota(ac[(b + c) % 4] + 12), .4, .06, 'sine', t, 0, radG); }
    if (est === 2) { const r = [45, 41, 48, 43][c]; tom(nota(r + (b % 4 === 2 ? 12 : 0)), .14, .14, 'sawtooth', t, 0, radG); if (b % 8 === 0) tom(150, .18, .5, 'sine', t, 45, radG); if (b % 8 === 4) chiado(.16, .28, 1700, 'bandpass', t, radG); if (b % 2 === 0) chiado(.03, .07, 8000, 'highpass', t, radG); if (b % 4 === 0) tom(nota(r + 24 + [0, 7, 12, 15][(b / 4 + c) % 4]), .45, .07, 'square', t, 0, radG); }
  }
  return {
    liga, mudo() { if (saida) saida.gain.value = S.som ? .7 : 0; }, pausa(p) { if (A) (p ? A.suspend() : A.resume()).catch(() => {}); },
    quadro(dt) {
      if (!ok()) return; const t = A.currentTime, c = J.carro, v = c ? Math.abs(c.vel) : 0, tr = (v % 9.5) / 9.5, rpm = c ? 42 + tr * 62 + Math.min(v, 9) * 2 : 40;
      motor.frequency.setTargetAtTime(rpm * (c?.tipo === 'moto' ? 1.75 : c?.tipo === 'esportivo' ? 1.3 : 1), t, .05); motor.m2.frequency.setTargetAtTime(rpm * .5, t, .05); mf.frequency.setTargetAtTime(220 + v * 28 + (entrada.gas ? 350 : 0), t, .08); mg.gain.setTargetAtTime(c && c.vida > 0 ? .075 + (entrada.gas ? .05 : 0) : 0, t, .08);
      marG.gain.setTargetAtTime(limita((J.z - 130) / 90, 0, 1) * (.13 + Math.sin(tempo * .6) * .06), t, .3); chG.gain.setTargetAtTime(molhado * .1, t, .4); radG.gain.setTargetAtTime(c && J.radio >= 0 ? .4 : 0, t, .1);
      const bpm = [130, 92, 108][Math.max(0, J.radio)], ps = 60 / bpm / 4; if (prox < t) prox = t + .02; while (prox < t + .12) { if (c && J.radio >= 0) toca(J.radio, passo16, prox); passo16++; prox += ps; }
      if (!c && noite > .6 && Math.random() < dt * .7) tom(4200 + rnd(400), .09, .012, 'sine'); if (!c && noite < .3 && !clima.chove && Math.random() < dt * .22) { const f = rnd(2200, 3400); for (let i = 0; i < 3; i++) tom(f + i * 150, .08, .02, 'sine', t + i * .11, f * 1.3); }
    },
    sirene(v) { if (!ok()) return; sirG.gain.setTargetAtTime(v * .09, A.currentTime, .1); if (v) sirO.frequency.setTargetAtTime(780 + Math.sin(tempo * 5) * 320, A.currentTime, .03); },
    passo(v) { if (ok()) chiado(.05, .05 + v * .012, J.z > 205 ? 500 : 900); }, batida(v) { if (ok()) { chiado(.3, .5 * v, 700, 'lowpass'); tom(90, .2, .4 * v, 'sine', undefined, 35); chiado(.12, .2 * v, 3500); } },
    soco() { if (ok()) { chiado(.08, .35, 500, 'lowpass'); tom(130, .1, .3, 'sine', undefined, 50); } }, chute() { if (ok()) tom(180, .1, .18, 'sine', undefined, 70); }, buzina(v = .5) { if (ok()) { tom(392, .3, .12 * v * 2, 'square'); tom(494, .3, .1 * v * 2, 'square'); } },
    dinheiro() { if (ok()) [76, 81, 88].forEach((n, i) => tom(nota(n), .2, .12, 'triangle', A.currentTime + i * .07)); }, zap() { if (ok()) [79, 84].forEach((n, i) => tom(nota(n), .14, .12, 'sine', A.currentTime + i * .1)); }, toque() { if (ok()) tom(660, .05, .07, 'triangle'); }, erro() { if (ok()) tom(180, .25, .15, 'sawtooth', undefined, 90); }, derrapa() { if (ok()) chiado(.12, .06, 2300); },
  };
})();

// Reduz triângulos sem criar vértices novos, para manter pesos dos ossos e textura.
// Uso: node reduzir_malha.mjs PASTA_MESHOPTIMIZER entrada.bin saida.bin alvo
// entrada: [vértices u32][índices u32] posições f32x3, atributos f32x5 (normal, uv), trava u8, índices u32
import {readFileSync, writeFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
const [, , pasta, entrada, saida, alvo] = process.argv;
const {MeshoptSimplifier: M} = await import(pathToFileURL(pasta + '/meshopt_simplifier.module.js'));
await M.ready;
M.useExperimentalFeatures = true;
const b = readFileSync(entrada);
const a = b.buffer.slice(b.byteOffset, b.byteOffset + b.length);
const [v, n] = new Uint32Array(a, 0, 2);
let o = 8;
const pos = new Float32Array(a, o, v * 3); o += v * 12;
const atr = new Float32Array(a, o, v * 5); o += v * 20;
const ind = new Uint32Array(a, o, n);
const [novo, erro] = M.simplifyWithAttributes(ind, pos, 3, atr, 5, [0.25, 0.25, 0.25, 0.6, 0.6], null, Number(alvo) * 3, 0.05, []);
writeFileSync(saida, Buffer.from(novo.buffer, novo.byteOffset, novo.byteLength));
console.log(`  ${n / 3} -> ${novo.length / 3} triângulos, erro ${erro.toFixed(4)}`);

// Dados do jogo: tudo que dá pra ajustar sem mexer na lógica.
const CELL = 80, N = 7, ROAD = 18, H = N * CELL / 2;      // malha da cidade (metros)
const PRAIA = H + 9;                                      // onde a areia começa (leste)
const LIM = { x0: -H - 17, x1: PRAIA + 58, z0: -H - 17, z1: H + 17 };

const PELES = ['#f3cfb0', '#e0ac82', '#c68a5d', '#a06a42', '#74482c', '#4b2e1e'];
const CABELOS = ['#1c1512', '#4a2c1a', '#8a5a2b', '#d9b25f', '#b5402a', '#e9e6e0', '#2f9e8f'];
const CORTES = ['Curto', 'Longo', 'Black power', 'Boné', 'Careca', 'Social', 'Rabo de cavalo', 'Chanel'];
const CAMISAS = ['#ff5a4e', '#ffffff', '#18a999', '#ffd166', '#23395b', '#f58fb0', '#1d1f24', '#7bbf4a'];
const CALCAS = ['#24344d', '#1d1f24', '#c9b48a', '#6e7682', '#7c3f2c', '#eae6dc'];

// vel = m/s máx, ac = aceleração, dir = giro
const CARROS = {
  brisa:  { nome: 'Brisa 1.0', preco: 6500, vel: 32, ac: 9, dir: 2.0, L: 4.2, W: 1.8 },
  sertao: { nome: 'Sertão 4x4', preco: 16000, vel: 35, ac: 10, dir: 1.8, L: 4.9, W: 2.0 },
  moto:   { nome: 'Moto Zica 160', preco: 3800, vel: 36, ac: 13, dir: 2.5, L: 2.1, W: .8 },
  furia:  { nome: 'Fúria GT', preco: 48000, vel: 52, ac: 17, dir: 2.1, L: 4.4, W: 1.95 },
  van:    { nome: 'Van Carreto', vel: 29, ac: 8, dir: 1.7, L: 5.0, W: 2.0 },
  taxi:   { nome: 'Táxi', vel: 36, ac: 11, dir: 2.0, L: 4.4, W: 1.85, cor: '#ffc928' },
  viatura:{ nome: 'Viatura', vel: 46, ac: 15, dir: 2.1, L: 4.5, W: 1.9, cor: '#f2f4f5' },
  ambulancia:{ nome: 'Ambulância', vel: 38, ac: 11, dir: 1.8, L: 5.2, W: 2.05, cor: '#ffffff' },
};
const CORES_CARRO = ['#e8e6e1', '#23272e', '#d7372f', '#1c7f8c', '#f0a92b', '#5e6b78', '#f28ba8', '#3f7d4e'];

const EMPREGOS = {
  civil:      { nome: 'Civil', cor: '#cfd8dc', desc: 'Sem emprego fixo. Livre pra viver a cidade.' },
  entregador: { nome: 'Entregador', cor: '#ffb347', carro: 'moto', desc: 'Busca pedidos na lanchonete e leva até o cliente.' },
  taxista:    { nome: 'Taxista', cor: '#ffd83d', carro: 'taxi', desc: 'Leva passageiros. Jogadores também podem entrar no seu táxi.' },
  policia:    { nome: 'Policial', cor: '#6fb7ff', carro: 'viatura', desc: 'Persegue suspeitos, algema e prende jogadores procurados.' },
  medico:     { nome: 'Paramédico', cor: '#ff8b8b', carro: 'ambulancia', desc: 'Atende chamados e levanta jogadores caídos.' },
  mecanico:   { nome: 'Mecânico', cor: '#9be08a', carro: 'sertao', desc: 'Conserta carros quebrados na rua e de outros jogadores.' },
};

// Locais especiais: quadra (i,j), i cresce para a praia
const LOCAIS = [
  { id: 'prefeitura', nome: 'Prefeitura', i: 3, j: 3, cor: '#ffe08a', parede: '#efe3cb', h: 13 },
  { id: 'delegacia', nome: 'Delegacia', i: 2, j: 3, cor: '#6fb7ff', parede: '#c9d6df', h: 11 },
  { id: 'hospital', nome: 'Hospital', i: 4, j: 3, cor: '#ff8b8b', parede: '#f4f4f0', h: 19 },
  { id: 'banco', nome: 'Banco da Costa', i: 3, j: 2, cor: '#8fe3a0', parede: '#dcd3bd', h: 16 },
  { id: 'concessionaria', nome: 'Auto Maré', i: 1, j: 4, cor: '#ff9f5a', parede: '#e9eef0', h: 8 },
  { id: 'oficina', nome: 'Oficina do Zé', i: 0, j: 3, cor: '#9be08a', parede: '#b9a58d', h: 8 },
  { id: 'loja', nome: 'Mercado 24h', i: 5, j: 4, cor: '#5ff0d0', parede: '#f1dfc4', h: 7 },
  { id: 'lanchonete', nome: 'Lanches da Orla', i: 5, j: 2, cor: '#ffb347', parede: '#ffd9c2', h: 7 },
  { id: 'arsenal', nome: 'Arsenal', i: 1, j: 1, cor: '#ff6f61', parede: '#8d8f86', h: 7 },
];
for (const l of LOCAIS) {
  l.cx = (l.i + .5) * CELL - H; l.cz = (l.j + .5) * CELL - H;
  l.x = l.cx; l.z = l.cz + 12;                             // marcador na porta
}
const local = id => LOCAIS.find(l => l.id === id);

const EMOTES = { acenar: 7, dancar: 6, maos: 5, sentar: 8, deitar: 4, breque: 13, luta: 14, rir: 15, chorar: 16 };
const rnd = (a, b) => a + Math.random() * (b - a);
const pick = a => a[Math.random() * a.length | 0];
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const lerp = (a, b, t) => a + (b - a) * t;
const angDif = (a, b) => { let d = (b - a) % (Math.PI * 2); if (d > Math.PI) d -= Math.PI * 2; if (d < -Math.PI) d += Math.PI * 2; return d; };
const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const reais = v => 'R$ ' + Math.round(v).toLocaleString('pt-BR');
function semente(s) { return () => { s |= 0; s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function bairro(x, z) {
  if (x > PRAIA) return 'Praia do Sol';
  const i = Math.floor((x + H) / CELL);
  if (i >= 6) return 'Orla';
  if (i <= 0) return 'Zona Portuária';
  if (Math.abs(z) > CELL * 1.5) return z < 0 ? 'Vila Palmeira' : 'Jardim Coral';
  return 'Centro';
}

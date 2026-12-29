# Costa Neon RP

Jogo 3D de mundo aberto com modo roleplay, online, que roda no navegador do celular ou do computador. Cidade, nomes e personagens são originais.

## Rodar

```bash
cd jogo-rp
npm install
npm start          # http://localhost:3000
```

Para testar no celular na mesma rede Wi-Fi, abra `http://IP-DO-COMPUTADOR:3000`.

## Colocar na internet (qualquer pessoa entra pelo link)

Precisa de uma hospedagem que rode Node e aceite WebSocket. No Render: **New > Blueprint**, escolha este repositório; o `render.yaml` da raiz traz a configuração.
Quem abrir `https://seu-endereco/?cidade=amigos` cai direto na cidade "amigos". Limite por cidade: variável `MAX_JOGADORES` (padrão 40).

## O que tem

- Criação de personagem, identidade, carteira, banco, fome e sede
- Carros, moto, trânsito, pedestres, rádio, dia e noite iguais para todos
- Empregos: entregador, taxista, policial, paramédico, mecânico
- Procurado por estrelas, perseguição, prisão, hospital
- Chuva em 2 de cada 3 dias do jogo, igual para todos
- Pessoas com corpo, rosto, cabelo em mechas e roupa, animadas por captura de movimento de pessoas reais: andar, correr, pular, socar, dançar, break, artes marciais, rir e chorar (os demais gestos são feitos à mão)
- Texturas com relevo em toda a cidade (tijolo, reboco, asfalto, pedra portuguesa, grama, telha, madeira, metal) e luzes com três forças em Efeitos
- Veículos com lataria curva, vidro, interior com motorista, rodas girando e suspensão
- Estilos no espírito do ReShade (não é o programa): nitidez, vibração, claridade, aberração cromática, antisserrilhado, sombra de contato e foco de cinema
- Névoa volumétrica, chuva em gotas e chão molhado que reflete
- Gráficos: ruído procedural, normal map e roughness, céu HDR gerado por código iluminando os materiais, bloom, reflexo planar, partículas, luz volumétrica, motion blur e color grading
- Entre jogadores: chat por proximidade, `/me`, `/do`, rádio da profissão, carona, dinheiro, cobrança, algemas, reanimação

## Arquivos (`public/js`)

- `dados.js`: preços, carros, empregos e locais
- `efeitos.js`: texturas de ruído, reflexo, partículas, chuva e pós-processamento
- `mundo.js`: cidade e céu
- `texturas.js`: materiais desenhados por código (cor, relevo e aspereza) e folhagem
- `gente.js` + pasta `gente/`: pessoas detalhadas (malhas, texturas, movimento)
- `carros.js`: veículos, gerados por código
- `atores.js`: pessoa simples, usada enquanto a detalhada carrega
- `rede.js`: online
- `som.js`: áudio
- `ui.js`: painéis
- `jogo.js`: regras

## Desempenho

Três níveis em Ajustes: leve (sem pós-processamento), médio (padrão no celular) e alto (sombras e reflexo completo, padrão no computador). Cada efeito tem chave própria no app Efeitos. Se o aparelho engasgar, o jogo desliga reflexo, depois motion blur e sombra de contato, luz volumétrica e névoa, e por fim bloom e o estilo ReShade, e reduz a resolução.

## Limites

O personagem é salvo no aparelho e o servidor só retransmite os jogadores. Quem souber mexer no código do navegador consegue trapacear no dinheiro ou no dano. Para um servidor público grande, é preciso criar contas e passar essas regras para o `server.js`.

## Créditos

Corpos, rostos, cabelos e roupas (`public/gente/`) vêm do [MakeHuman](http://www.makehumancommunity.org), liberados em CC0 1.0 (domínio público) por Data Collection AB, Joel Palmius e Jonas Hauquier, e foram convertidos a partir do pacote npm `ara3d-data`. O 3D usa three.js (MIT).

Movimentos (`public/gente/mov.json`): gravações do [CMU Graphics Lab Motion Capture Database](http://mocap.cs.cmu.edu), criado com apoio da NSF (EIA-0196217), de uso livre. Foram adaptadas ao esqueleto do jogo a partir dos pacotes npm `ara3d` (MIT) e `jp.keijiro.cmu-mocap`.

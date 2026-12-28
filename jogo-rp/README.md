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
- Entre jogadores: chat por proximidade, `/me`, `/do`, rádio da profissão, carona, dinheiro, cobrança, algemas, reanimação

## Arquivos (`public/js`)

- `dados.js`: preços, carros, empregos e locais
- `mundo.js`: cidade e céu
- `atores.js`: pessoas e veículos
- `rede.js`: online
- `som.js`: áudio
- `ui.js`: painéis
- `jogo.js`: regras

## Limites

O personagem é salvo no aparelho e o servidor só retransmite os jogadores. Quem souber mexer no código do navegador consegue trapacear no dinheiro ou no dano. Para um servidor público grande, é preciso criar contas e passar essas regras para o `server.js`.

# GDD: Documento de Design do Jogo

**Título provisório:** Último Despertar (pode ser trocado a qualquer momento)
**Gênero:** sobrevivência em mundo aberto, zumbis, realista e sombrio
**Plataforma:** Android primeiro, iOS depois. Um jogador, 100% offline
**Motor:** Godot 4.8, GDScript tipado, renderizador Mobile

Os números deste documento são pontos de partida. Todos ficam em arquivos `.tres`, para ajustar sem mexer no código.

## 1. Ideia central

Você acorda sozinho de um coma, fraco e desarmado, num hospital tomado por mortos-vivos. Não é um jogo de tiro com zumbis: é um jogo de **decidir quando vale a pena fazer barulho**.

Três pilares, usados para resolver qualquer dúvida de design:

1. **Barulho é moeda.** Tiro, corrida, motor e buzina resolvem um problema e criam outro.
2. **Tudo se gasta.** Arma, roupa, gasolina, comida e o próprio corpo.
3. **Gente é imprevisível.** Zumbis seguem regras que se aprendem; humanos, não.

**Ciclo de jogo:** sair do abrigo → explorar e se arriscar → voltar com o que der para carregar → consertar, fabricar, curar, dormir → sair mais longe.

## 2. História

O jogador é um paciente sem nome conhecido: a ficha do leito está rasgada. A história é contada por bilhetes, prontuários e gravações, nunca por longas cenas. O hospital mostra os primeiros dias do surto; a cidade mostra o que as pessoas fizeram depois.

### Hospital (tutorial, 20 a 30 minutos)

| Área | O que o jogador aprende | O que encontra |
|---|---|---|
| Quarto | olhar, andar, trocar de câmera | roupa de hospital, primeiro bilhete |
| Corredores | agachar e se esconder | primeiro zumbi, de longe |
| Enfermaria | procurar itens, inventário | bandagem, prontuários |
| Farmácia | escolher por peso | antibiótico, analgésico |
| Cozinha | fome, sede, comida estragada | comida, faca |
| Necrotério | lutar no escuro, se soltar do agarrão | chave da garagem |
| Garagem | religar o gerador, que faz barulho | cano, combustível |
| Recepção | fugir da horda atraída pelo gerador | a saída, e o mundo aberto |

**Abertura:** primeira pessoa, visão embaçada, som abafado, luz piscando, monitor cardíaco falhando. O jogador anda a 60% da velocidade normal e melhora ao comer, beber e se tratar.

## 3. Câmeras

- **Primeira pessoa:** mãos e arma visíveis, balanço leve (pode ser desligado), mira pela arma.
- **Terceira pessoa:** sobre o ombro direito; a câmera se aproxima quando há parede atrás.
- Alternância a qualquer momento, com transição rápida e suave. As duas funcionam nos veículos.
- Nenhuma é obrigatória, exceto a primeira pessoa na abertura.

## 4. Movimento

| Modo | Velocidade | Barulho (raio) |
|---|---|---|
| Agachado | 1,3 m/s | 2 m |
| Andando | 2,6 m/s | 6 m |
| Correndo | 5,4 m/s | 14 m |
| Pulo (queda) | 0,9 m de altura | 10 m |

Peso carregado, ferimentos e traje diminuem a velocidade e aumentam o barulho.

## 5. Sobrevivência

| Status | Esvazia em | Quando chega a zero |
|---|---|---|
| Fome | 3 dias de jogo | perde vida devagar, stamina máxima cai |
| Sede | 1,5 dia de jogo | perde vida, visão turva |
| Sono | 1 dia de jogo | mira tremida, cochilos |
| Stamina | 12 s correndo | não corre nem golpeia forte |
| Temperatura | depende de clima e roupa | frio gasta fome; calor gasta sede |
| Infecção | sobe após mordida, 2 dias até o fim | morte |

Um dia de jogo dura 48 minutos reais (ajustável).

**Ferimentos:** sangramento (bandagem; também atrai zumbis pelo cheiro), fratura (tala; impede correr), mordida (antibiótico retarda; soro raro cura).

**Inventário:** por peso. Sem mochila 8 kg; pequena 15 kg; média 25 kg; militar 40 kg. Passar do limite deixa o jogador lento.

## 6. Armas

- **Corpo a corpo:** cano, faca, taco, machado, facão. Diferem em alcance, peso, dano e gasto.
- **Fogo:** pistola, revólver, escopeta, rifle. Cada uma com recuo, recarga e som próprios.
- **Arremesso:** molotov, garrafa, despertador.
- Durabilidade de 0 a 100. Abaixo de 40, armas de fogo podem emperrar.
- **Peças:** silenciador, mira, lanterna, carregador estendido, empunhadura, lâmina reforçada.
- **Bancada:** conserta, instala peças e fabrica com sucata, fita, pano, madeira e peças.

O silenciador reduz o barulho, mas não o elimina, e se gasta.

## 7. Traje anti-mordida

Seis partes (cabeça, pescoço, tronco, braços, mãos, pernas) e cinco materiais.

| Material | Resistência a mordida | Peso | Barulho |
|---|---|---|---|
| Pano | 10% | baixo | nenhum |
| Couro | 35% | médio | baixo |
| Proteção esportiva | 50% | médio | médio |
| Kevlar | 65% | alto | baixo |
| Tático | 80% | alto | médio |

O zumbi morde uma parte do corpo; se o traje segurar, perde durabilidade no lugar da mordida. As peças aparecem no personagem. A da cabeça é a máscara de beisebol (decisão do dono do projeto, no lugar do capacete).

## 8. Zumbis

**Sentidos:** visão (cone, piora no escuro e na neblina), som (raio do barulho), cheiro (sangue).
**Estados:** parado, vagando, investigando, perseguindo, atacando, comendo.

| Tipo | Característica |
|---|---|
| Lento | comum; perigoso em grupo |
| Corredor | rápido e frágil |
| Rastejante | baixo, difícil de ver, agarra a perna |
| Blindado | policial ou soldado; precisa acertar partes sem proteção |
| Gritador | fraco, mas o grito chama todos em volta |

Tiro ou golpe na cabeça mata; na perna, derruba. À noite enxergam menos, mas escutam mais longe e correm mais. O agarrão abre uma disputa curta de toques; stamina baixa dificulta.

## 9. Humanos

- **Saqueadores:** usam cobertura, flanqueiam, fogem feridos, podem se render.
- **Sobreviventes:** raros; trocam, dão missões, podem morar no abrigo.
- **Neutros:** reagem a arma apontada, reputação e atitudes.
- Alguns fingem precisar de ajuda para armar emboscada. Sempre há **pistas** para quem observa.
- **Reputação** de -100 a +100, geral e por grupo. Muda diálogos, preços e ataques.
- Humanos e zumbis lutam entre si, e o jogador pode provocar isso.

## 10. Veículos

Carro popular, picape, van, viatura e moto. Estado separado de motor, pneus, tanque, bateria e lataria. Para funcionar: chave (ou ligação direta, um minigame fictício de combinar símbolos), gasolina, bateria e pneus.

Buzina, alarme, rádio, farol e motor atraem zumbis. Ligar o alarme e fugir para outro lado é uma estratégia oficial do jogo. Melhorias: grade frontal, vidros protegidos, tanque maior.

Estado em 0.8.0: só o 4x4 laranja de duas portas se dirige; os outros entram conforme o usuário mandar as fotos.

## 11. Mundo

A **Costa da Bruma**, um lugar inventado no litoral, com 2,3 por 1,8 km, morros de até 44 m, dividido em blocos de 64 m carregados conforme o jogador anda. A história começa num **acampamento na mata de pinheiros**. Ao sul fica o mar, com praia, trapiche, barcos e farol, e a cidade de **Porto Bruma** (hospital, supermercado, posto, delegacia, oficina, escola, capela, lojas e casas). Em volta há vilas, seis fazendas com roças onde dá para se esconder, uma estação de trem, um castelo em ruínas e, no alto, uma **base militar com pista de pouso**: o melhor saque e o maior perigo. Todas as construções abrem. Sem marcas reais. Itens coerentes com o lugar.

Dia e noite, chuva, neblina e tempestade mudam o alcance da visão e do som, para o jogador e para os zumbis. Eventos aleatórios: tiroteio, pedido de socorro, queda de suprimentos, horda passando.

**Abrigo:** qualquer casa pode virar abrigo. Tábuas em portas e janelas, cama, baú, bancada, coletor de chuva. Zumbis que caçam entram por portas e janelas; à noite um bando pode cercar a casa. Quem confia no jogador pode ir morar com ele e ajuda uma vez por dia.

## 12. Interface

- Analógico à esquerda, arrasto à direita. Botões reposicionáveis, com tamanho e transparência.
- Dá para girar a câmera com o mesmo dedo que segura um botão de ação.
- HUD discreto: os status só aparecem quando importam.
- Suporte a notch, telas largas e controle Bluetooth.

## 13. Dificuldades

| | Fácil | Normal | Difícil | Morte permanente |
|---|---|---|---|---|
| Itens no mundo | 150% | 100% | 60% | 60% |
| Dano recebido | 60% | 100% | 150% | 150% |
| Tempo de infecção | 4 dias | 2 dias | 1 dia | 1 dia |
| Ao morrer | volta ao último salvamento | idem | idem | apaga o salvamento |

## 14. Limites técnicos

- 30 FPS estáveis em celular intermediário; 60 em celular bom.
- Até 25 zumbis completos na tela (ajustável). Os distantes são simplificados.
- Orçamento por quadro no celular intermediário: até 150 mil triângulos e 200 chamadas de desenho.

## 15. Fora do escopo

Multijogador, compras no aplicativo, anúncios, qualquer função que exija internet, e conteúdo copiado de outros jogos.

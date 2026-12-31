# Assets que faltam

O jogo usa peças provisórias, feitas por código e fáceis de trocar. Licença exigida: CC0 de preferência; outras licenças livres só com crédito.

Os sites de assets não estão liberados na internet do ambiente de desenvolvimento. Há dois caminhos: **você baixa** e coloca numa pasta do projeto, ou **libera o site** nas configurações do ambiente. Confira sempre a licença na página de cada item.

| Prioridade | O que falta | Hoje no jogo | Precisa ter | Onde procurar | Fase |
|---|---|---|---|---|---|
| 1 | Animações: parado, andar, correr, agachar, pular, golpear, cair | calculadas por código (`jogador/corpo_personagem.gd`) | mesmo esqueleto do personagem | Quaternius, Universal Animation Library (CC0) | 2 ou 3 |
| 2 | Texturas de parede, piso, concreto, asfalto, madeira | `mundo/materiais/` | cor, normal e rugosidade, 1024 px | ambientCG, Poly Haven (CC0) | 2 |
| 2 | Móveis de hospital: cama, maca, armário, soro, monitor | montados por código, com peças chanfradas | até 2 mil triângulos cada | Poly Haven, Sketchfab com filtro CC0 | 2 |
| 2 | Portas e gavetas (modelos); monitor, gerador e portão (sons e modelos) | caixas; sons sintéticos. Porta e gaveta já têm som real | modelos e `.wav` reais | Freesound e Sketchfab com filtro CC0 | 3 a 6 |
| 3 | Interiores de andares altos; mais modelos de casas e lojas | 16 construções feitas por código | até 15 mil triângulos cada, com portas separadas | Poly Haven, Sketchfab com filtro CC0 | 9 |
| 3 | Vozes das gravações | só texto, com chiado | leitura em português, com autorização de quem gravar | gravação própria | 9 |
| 3 | Vozes das pessoas (cumprimentos, avisos, gritos de briga) | texto na tela; só dor, morte e socorro têm som | frases em português, com autorização de quem gravar | gravação própria | 9 |
| 2 | Passos por tipo de piso, grito, alarme; respiração | sons sintéticos; respiração sem som | `.wav` ou `.ogg` | Freesound com filtro CC0, Kenney | 2 e 3 |

**Aparência do protagonista:** vem de `ferramentas/referencias/protagonista.png`. A imagem só mostra a frente; uma imagem das costas e uma de perfil do mesmo homem deixariam esses lados fiéis também.

# Assets que faltam

O jogo usa peças provisórias, feitas por código e fáceis de trocar. Licença exigida: CC0 de preferência; outras licenças livres só com crédito.

Os sites de assets não estão liberados na internet do ambiente de desenvolvimento. Há dois caminhos: **você baixa** e coloca numa pasta do projeto, ou **libera o site** nas configurações do ambiente. Confira sempre a licença na página de cada item.

| Prioridade | O que falta | Hoje no jogo | Precisa ter | Onde procurar | Fase |
|---|---|---|---|---|---|
| 1 | Personagem humano realista com esqueleto | `jogador/corpo_provisorio.gd` | `.glb`, até 15 mil triângulos, esqueleto humanoide, partes do corpo separáveis para o traje | MakeHuman / MPFB (modelos exportados são CC0) | 2 ou 3 |
| 1 | Animações: parado, andar, correr, agachar, pular, golpear, cair | calculadas por código | mesmo esqueleto do personagem | Quaternius, Universal Animation Library (CC0) | 2 ou 3 |
| 1 | Mãos em primeira pessoa | `camera/maos_primeira_pessoa.gd` | `.glb` com dedos articulados | recorte do personagem acima | 4 |
| 2 | Texturas de parede, piso, concreto, asfalto, madeira | `mundo/materiais/` | cor, normal e rugosidade, 1024 px | ambientCG, Poly Haven (CC0) | 2 |
| 2 | Móveis de hospital: cama, maca, armário, soro, monitor | caixas simples | até 2 mil triângulos cada | Poly Haven, Sketchfab com filtro CC0 | 2 |
| 2 | Passos por tipo de piso, respiração, ambiente | sem som | `.wav` ou `.ogg` | Freesound com filtro CC0, Kenney | 2 e 3 |

**Como trocar o personagem:** a cena nova substitui o nó `Corpo` em `jogador/jogador.tscn` e precisa das funções `iniciar(jogador, guinada)` e `definir_visivel(visivel)`.

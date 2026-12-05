# Sem editor — Claude como diretor (tipografia cinética)

**Formato:** 9:16 (1080x1920), ~56 s, 30 fps
**Estilo (igual à referência):** fundo branco com grade, letras pretas e **vermelhas**, tipografia cinética (Unbounded), explosões de linhas, formas 3D em wireframe, câmera fluida com transições em chicote; selo no topo "Ae riscado · Claude · Opus 5.5"
**CTA:** Comenta "GERADOR" que eu te mando o código.

## Narração

> Fala a verdade, trouxa.
> Quanto tempo você já passou rolando o Instagram hoje?
> E eu aqui, postando vídeo todo dia, sem nem abrir editor de vídeo.
> E não, não é o Claude controlando o After Effects por plugin.
> Isso é o Claude virando diretor.
> Você descreve o que quer. O diretor faz o resto: roteiro, voz, animação, efeitos sonoros, legenda e render.
> Eu dei esse prompt: faz um vídeo com fundo branco, letras vermelhas, tipografia cinética, formas 3D e câmera fluida.
> *(PORR\* + bipe)*
> Seu fluxo antes: After Effects, camadas, keyframes, editor de gráfico, render.
> Agora: Claude, prompt, gerar, render. Sem keyframe.
> E esse vídeo? O Claude fez da primeira ideia ao último frame.
> Sem After. Só Claude.
> Comenta GERADOR, que eu te mando o código.

## Cenas
| Cena | O que aparece |
|---|---|
| kkk | "kkkkk" vermelho passando borrado com glitch |
| fala | "FALA" esmagando a tela → "FALA A VERDADE," + "TROUXA." em vermelho com tremida |
| insta | pergunta em 3 linhas, contador 04 → 63 HRS, ampulheta escoando, gráfico da semana |
| euaqui | "POSTANDO / VÍDEO TODO DIA." + ícone de editor riscado e carimbo "NEM ABRI" |
| plugin | "E não," + corrente CLAUDE → PLUGIN → AFTER FX riscada |
| diretor | moldura de câmera com REC, "DIRETOR" gigante |
| descreve / resto | caixa de chat digitando → lista de tarefas com barras e checks |
| prompt | terminal digitando o prompt no ritmo da voz, formas 3D girando sobre um chão em perspectiva |
| porra | "PORR\*" com explosão, anéis e bipe |
| ficha | FICHA 2-B: fluxo antigo riscado com linha ondulada × fluxo novo, carimbo "SEM KEYFRAME" |
| esse | card do vídeo, curva "da primeira ideia" → "ao último frame" |
| sem / cta | "SEM AFTER. SÓ CLAUDE." → "Comenta “GERADOR”" com campo de comentário e coração |

## Como gerar
```
cd gerador/cinetico
# fontes (uma vez): @fontsource/unbounded e @fontsource/poppins do npm em fonts/unbounded e fonts/poppins
SSL_CERT_FILE=/root/.ccr/ca-bundle.crt python3 tts.py   # narração + tempos das palavras
python3 audio.py                                        # batida + efeitos -> audio/mix.wav
python3 render.py mudo.mp4                              # imagem
ffmpeg -i mudo.mp4 -i audio/mix.wav -c:v copy -c:a aac -shortest ../../videos/sem-editor-diretor.mp4
```

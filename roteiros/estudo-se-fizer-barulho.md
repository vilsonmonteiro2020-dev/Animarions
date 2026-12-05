# Estudo: "Se fizer BARULHO, eles te caçam" (referência, 58,7 s)

## Formato
- 1080x1920, 30 fps, 58,7 s, **~165 palavras (~2,8 palavras/s)**: narração rápida, sem pausas longas, música de fundo contínua.
- **Animação 3D** com personagens de blocos (cabeça cúbica, tronco, braços e pernas retangulares, cantos arredondados), cenários de apartamento com luz quente amarelada, chão de madeira, tapetes; cenas noturnas azuladas com lua.
- **Câmera:** um plano a cada ~1,5–3 s, sempre com leve aproximação (push-in) ou travelling lento; cortes secos no ritmo da fala.
- **Legenda:** uma palavra por vez, centralizada no topo (~y 300), fonte grossa branca com contorno preto; palavras-chave em **amarelo** (caçam, espirro, sinais, estranhas, pantufas, oito, papel, eles, aquilo, festa, bater) ou **roxo** (celular, prato, mãe, vassoura, terceiro, barulho, minuto, gritou, quarenta, Curte).
- **Elementos gráficos 2D por cima:** relógio digital ciano (07:59 → 08:00 → 08:01; 22:00 → 22:01), número grande "40", balão "AAAH!!", confete, ícones de like e sino no final.

## Estrutura da história (tempo a tempo)
| Tempo | Narração (lida das legendas) | Imagem |
|---|---|---|
| 0,0–3,0 | "Neste mundo, se você faz barulho, eles te caçam." | Rua à noite, garoto de moletom laranja assustado; sombra enorme de criatura com garras; sobra só um presente caído na calçada |
| 3,0–5,0 | "O celular do vizinho do quinto andar tocou…" | Janela: vizinho com celular → janela vazia, celular tocando sozinho |
| 5,0–6,8 | "O [vizinho] … deixou escapar um espirro." | Varanda com cacto: velho de pijama listrado → varanda vazia |
| 6,8–8,6 | "Meu primo deixou cair um prato." | Garoto de boné, prato quebrado no chão → só os pés da criatura |
| 8,6–12,8 | "Minha família sobrevive descalça, por caminhos de areia, e falando por sinais." | Sala com trilhas de areia no chão, família andando na ponta dos pés, gestos |
| 12,8–15,2 | "Faz dez anos que eu não ouço a voz da minha mãe." | Close na mãe com a mão na boca |
| 15,2–19,4 | "Mas as criaturas eram estranhas. Antes de atacar, davam três batidas." | Silhueta contra a lua; "garras" brilhantes batendo |
| 19,4–22,4 | "Como? Usavam vassoura com pantufas. De ficar em casa." | Revelação cômica: as garras eram uma vassoura; pantufas cor-de-rosa |
| 22,4–25,4 | "E caçavam das dez da noite às oito da manhã." | Relógio 07:59 na janela, sombra da vassoura |
| 25,4–31,6 | "Até que eu encontrei um papel muito velho: 'Pede-se silêncio a partir das dez. Assinado: os vizinhos do terceiro B.'" | Mural de cortiça; zoom no aviso amarelado |
| 31,6–38,4 | "As criaturas eram eles. Os vizinhos que sempre reclamavam de barulho. De tanto reclamar, acabaram virando aquilo." | Personagem de terno surpreso; casal de idosos reclamando → viram as criaturas |
| 38,4–41,0 | "Esperamos até as oito e um minuto…" | Família ao redor do relógio 08:00 → 08:01 |
| 41,0–46,4 | "E fizemos a festa mais barulhenta da história. Minha mãe gritou. Meu pai pôs a música no máximo." | Festa com confete, mãe gritando (balão AAAH!!), caixa de som no MAX |
| 46,4–49,0 | "E lá em cima só podiam bater no chão." | Corte em seção (casa de boneca): idosos em cima batendo no chão, família festejando embaixo |
| 49,0–52,0 | "Agora eu tenho quarenta anos, e vizinhos novos lá em cima." | Narrador adulto (idosa de roxo), "40" grande |
| 52,0–55,8 | "E ontem à noite, às dez e um minuto, eu peguei a vassoura." | Relógio 22:00 → 22:01, ela pega a vassoura (o ciclo se repete) |
| 55,8–58,7 | "Curte e se inscreve, mas sem fazer barulho." | Ícones de like e sino |

## O que faz o vídeo funcionar
1. **Gancho com regra de mundo** em 3 s ("se fizer barulho, eles te caçam").
2. **Três exemplos rápidos** (celular, espirro, prato) que provam a regra.
3. **Mistério → revelação cômica** (as garras são vassoura com pantufas).
4. **Virada** (os monstros são os vizinhos chatos) e **vingança** (festa às 08:01).
5. **Final em loop** (o narrador virou o vizinho chato) e CTA ligado ao tema ("sem fazer barulho").

## Produção aqui
- 3D em Blender (bpy 5.3) renderizando em CPU com Cycles: ~38 s por quadro em 1080x1920. Para caber no tempo: render em 720x1280 com poucas amostras + denoise e upscale, ou 15 fps interpolado.

# Round 6 em blocos: "Quem ri, se mexe" (paródia, 58 s)

**Formato:** 1080x1920, 24 fps, 58 s · 3D em Blender (Cycles, CPU) com bonecos de blocos, no estilo do vídeo de referência "Se fizer barulho"
**Voz:** pt-BR-ThalitaMultilingualNeural (troque com `VOZ=... python3 tts.py`; depois é só refazer `audio.py` e `montagem.py`, sem renderizar o 3D de novo)

## Narração
> Neste jogo, se você se mexer na hora errada, você é eliminado. O jogador 101 coçou o nariz. Eliminado. O 212 espirrou. Eliminado. O 333 tropeçou no cadarço. Eliminado. Mas o 456 percebeu uma coisa estranha. A boneca gigante sempre virava a cabeça três segundos depois do apito. Ele contou: um, dois, três… e só corria nessa hora. Até que achou um papel velho nas costas dela: proibido rir em campo. Por quê? Porque quem ri, se mexe. Na rodada final, ele fez o que ninguém tinha tentado: contou uma piada. A boneca riu. Os guardas riram. E todo mundo se mexeu. Só ele ficou parado. Agora o 456 é o dono do jogo. E ontem chegou um convite novo: jogador 457. Curte e se inscreve. Mas não se mexe.

## Planos
| Plano | Imagem |
|---|---|
| regra | campo de areia com paredes de céu e nuvens, jogadores de agasalho verde, boneca gigante e guardas no fundo |
| j101 / j212 / j333 | close em cada jogador (coça o nariz / espirra / tropeça) e ele explode em blocos |
| percebeu | close no 456 olhando de lado |
| boneca | boneca gigante virando a cabeça, "PRIIII!" e cronômetro 03s |
| contou | 456 com 1-2-3 no relógio azul e depois correndo |
| papel | aviso "PROIBIDO RIR EM CAMPO" nas costas da boneca |
| porque | fila de guardas vermelhos com X na máscara, um tremendo |
| piada | 456 sozinho no campo, balão "O que o zero disse pro oito?" → "Que cinto bonito!" |
| riram | boneca e guardas rindo (KKKK) e explodindo em blocos: "SE MEXERAM!" |
| parado | câmera girando em volta do 456, confete |
| dono / convite / cta | 456 de coroa no trono, convite "JOGADOR 457" na mesa, joinha + sino e "shhh…" |

## Como gerar
```
cd gerador/round6
pip install bpy==5.3.0
SSL_CERT_FILE=/root/.ccr/ca-bundle.crt python3 tts.py
python3 cena3d.py --res 540          # ~7 s por quadro, ~2h40 (pode parar e continuar; pula os quadros prontos)
python3 audio.py
python3 montagem.py ../../videos/round6-em-blocos.mp4
```

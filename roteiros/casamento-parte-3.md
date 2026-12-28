# Casamento: Parte 3

**Vídeo:** `videos/casamento-parte-3-1min.mp4` (9:16, 1080x1920, 55 s)
**Legenda da capa:** "A vó tava DORMINDO… então quem mandou? PARTE 3"

| Tempo | Cena | Narração | Em vermelho |
|---|---|---|---|
| 0.0 a 4.3 s | Quarto escuro, 03:00 no relógio. Ele acorda com o celular | Uma semana depois do casamento, três da manhã... o celular vibrou. | vibrou |
| 4.3 a 8.0 s | Chat: "oi, sumido... saudade" | Era a Gatinha: oi, sumido. Saudade. | saudade |
| 8.0 a 11.0 s | Chat: "vó, vai dormir kkkk" | Eu ri e respondi: vó, vai dormir! | dormir |
| 11.0 a 13.3 s | Chat: "que vó?" e close no susto dele | Aí ela mandou: que vó? | vó |
| 13.3 a 17.8 s | Corredor até a porta da vó; ela roncando | Eu levantei e fui até o quarto da minha vó. Ela tava dormindo. | dormindo |
| 17.8 a 21.4 s | Zoom no celular desligado na mesinha | E o celular dela tava em cima da mesinha... desligado. | desligado |
| 21.4 a 25.0 s | Chat: "olha pra trás" | Na mesma hora chegou outra mensagem: olha pra trás. | trás |
| 25.0 a 29.2 s | Dois olhos no escuro, depois a silhueta de capuz | Eu fui virando bem devagar... e vi duas orelhas de gato no escuro. | orelhas |
| 29.2 a 32.6 s | A luz acende: a esposa de tiara de gatinho | Acendi a luz. Era a minha esposa! | esposa |
| 32.6 a 38.3 s | Ela explica; os dois juntos, corações | Ela falou: a sua vó me deu a conta dela. Agora é a minha vez de cuidar de você. | conta |
| 38.3 a 43.5 s | Risada; a vó acorda gritando | Eu comecei a rir tão alto que a minha vó gritou: vão dormir, vocês dois! | gritou |
| 43.5 a 49.3 s | O celular vibra; a esposa levanta as mãos vazias | Só que aí o celular vibrou de novo. E a minha esposa tava com as mãos vazias. | vazias |
| 49.3 a 55.4 s | Vulto de gato na janela, "que casal fofo...", cartela PARTE 4 | Então quem mandou essa mensagem? Segue pra ver a parte quatro. | quatro |

**Gancho para a parte 4:** quem mandou a última mensagem? O vulto na janela é a pista.

## Gerar de novo

Precisa de `edge-tts`, `pillow`, `numpy`, `ffmpeg` e a fonte `@fontsource/poppins@5.0.8` (`FONTES` aponta para a pasta `files` dela). Em `gerador/`:

```
mkdir -p audio3 && PARTE=3 python3 tts.py audio3
python3 render3.py timeline && python3 audio3.py
python3 render3.py chunk 0 1 video.mp4
ffmpeg -i video.mp4 -i mix3.wav -c:v copy -c:a aac -shortest final.mp4
```

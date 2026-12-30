# Como testar

## No celular Android (mais fácil)
1. Passe o arquivo `ultimo-despertar.apk` para o celular e toque nele.
   Se já tinha a versão anterior e a instalação falhar, desinstale a antiga antes.
2. O Android avisa sobre "fontes desconhecidas". Permita para o aplicativo que você usou para abrir.
3. O jogo abre deitado, já com os botões na tela.

Precisa de Android com processador de 64 bits (quase todos desde 2017) e suporte a Vulkan.

## No computador, com a Godot
1. Baixe a **Godot 4.8** em https://godotengine.org/download (versão "Standard", não a ".NET").
2. Descompacte e abra o programa. Não tem instalador.
3. Na tela inicial, clique em **Importar** e escolha `jogo/project.godot`.
4. Espere terminar a importação e aperte **F5**.

| Tecla | Ação |
|---|---|
| WASD | andar |
| Shift (segurar) | correr |
| E | usar o que está à frente |
| I ou Tab | abrir a mochila |
| C ou Ctrl | agachar e levantar |
| Espaço | pular |
| V | trocar de câmera |
| Botão direito (segurar) | mirar |
| Esc | pausar |
| F2 | mostrar os controles de toque e usar o mouse como dedo |

## Se o jogo não instalar ou não abrir
Use `ultimo-despertar-leve.apk`. Ele aceita celulares de 32 e 64 bits e usa o modo gráfico mais compatível (OpenGL). Instala ao lado do outro, com o nome "Último Despertar Leve". Para gerar: `godot --headless --export-debug "Android leve" saida/ultimo-despertar-leve.apk`.

Precisa de Android 7 ou mais novo. APK não funciona em iPhone.

## O que conferir na Fase 2
- [ ] O personagem em terceira pessoa (botão da câmera): rosto, andar, correr, agachar
- [ ] A abertura: ela prende? Está longa? (dá para pular)
- [ ] Ler a ficha sobre a mesa do quarto e seguir os objetivos sem ajuda
- [ ] Abrir gavetas e armários, beber, comer e sentir o personagem ficar mais rápido
- [ ] Pisar no vidro em pé e tratar o corte com bandagem
- [ ] Ver se está escuro demais no seu celular
- [ ] Olhar o FPS na enfermaria, na garagem e do lado de fora
- [ ] Pausa → **Testes**: causar mordida, fratura e passar 6 horas

<details><summary>Caminho completo, se você travar (estraga a surpresa)</summary>

1. Quarto: ficha na mesa, água na gaveta ao lado da cama, casaco no armário.
2. Enfermaria: chave da farmácia na gaveta esquerda atrás do balcão; mochila no armário direito.
3. Necrotério: chave da garagem na segunda gaveta de baixo, contando da parede da direita de quem entra.
4. Corredor: passe agachado por baixo da barricada. Farmácia e cozinha ficam depois dela.
5. Garagem (antes da barricada, porta vermelha): galão perto da ambulância; use-o no gerador.
6. Recepção: abra o portão e saia.
</details>

## O que conferir na Fase 1
- [ ] Andar, correr (empurrando o analógico até o fim) e parar
- [ ] Andar com um dedo e girar a câmera com outro
- [ ] Trocar de câmera no corredor, encostado nas paredes
- [ ] No pátio: passagem baixa agachado, caixotes pulando, escada e rampa
- [ ] Pausa → **Editar botões**: mover, mudar o tamanho, fechar o jogo e abrir de novo
- [ ] Olhar o número de FPS no canto, no corredor e no pátio
- [ ] Nada importante escondido atrás do notch

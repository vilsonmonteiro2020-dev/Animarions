# Como testar

## No celular Android (mais fácil)
1. Passe o arquivo `ultimo-despertar.apk` para o celular e toque nele.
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
| C ou Ctrl | agachar e levantar |
| Espaço | pular |
| V | trocar de câmera |
| Botão direito (segurar) | mirar |
| Esc | pausar |
| F2 | mostrar os controles de toque e usar o mouse como dedo |

## O que conferir na Fase 1
- [ ] Andar, correr (empurrando o analógico até o fim) e parar
- [ ] Andar com um dedo e girar a câmera com outro
- [ ] Trocar de câmera no corredor, encostado nas paredes
- [ ] No pátio: passagem baixa agachado, caixotes pulando, escada e rampa
- [ ] Pausa → **Editar botões**: mover, mudar o tamanho, fechar o jogo e abrir de novo
- [ ] Olhar o número de FPS no canto, no corredor e no pátio
- [ ] Nada importante escondido atrás do notch

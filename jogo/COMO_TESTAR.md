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
| R | recarregar ou destravar |
| Q | trocar de arma |
| F | lanterna da arma |
| M | mapa da cidade |
| Botão direito (segurar) | mirar |
| Esc | pausar |
| F2 | mostrar os controles de toque e usar o mouse como dedo |

## Jogar no navegador (sem instalar)
Abra `ultimo-despertar.html` no Chrome, com o celular deitado, e toque em **Jogar**. É um arquivo só e funciona sem internet. No navegador o jogo tende a ser mais lento que no aplicativo e usa resolução 3D de 70%.

Para gerar (precisa dos moldes Web do Godot 4.8 e da pasta `saida/web`):
```
godot --headless --export-release "Navegador" saida/web/index.html
python3 ferramentas/montar_html.py saida/web/index.html saida/ultimo-despertar.html saida/publicar
```
O terceiro caminho é opcional: uma pasta pronta para publicar em um site.

## Se o jogo não instalar ou não abrir
Use `ultimo-despertar-leve-0.11.0.apk` (32 e 64 bits, modo gráfico OpenGL). Precisa de Android 7 ou mais novo. APK não funciona em iPhone.

1. Desinstale versões antigas e apague os APKs antigos dos Downloads.
2. Instale pelo app **Meus Arquivos** do Samsung.
3. Se recusar, instale `teste-de-instalacao.apk`. Se ele também falhar, a causa não está no conteúdo do jogo.

A versão 0.2.3 não tem o menu **Testes** da pausa, que só existe nos APKs de depuração.

**Situação:** a recusa em um Samsung ("Ocorreu um problema no arquivo desse app") ainda não foi reproduzida nem explicada. A 0.2.2 elimina as suspeitas encontradas: provedores com endereço repetido, valores malformados no manifesto, modo de depuração e chave genérica.

Para gerar, é preciso a chave de assinatura, que fica fora do repositório:
```
godot --headless --export-release "Android leve" /tmp/bruto.apk
CHAVE_APK=... SENHA_APK=... python3 ferramentas/finalizar_apk.py /tmp/bruto.apk saida/ultimo-despertar-leve-0.5.3.apk
```
O `--export-release` lê a chave das variáveis `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` e `_PASSWORD`.

## O que conferir na Fase 9 (0.11.0)
1. **Medir o desempenho:** entre no jogo, fique num lugar seguro, e abra Pausa > Opções > **Medir desempenho**. A câmera dá três voltas sozinha, em 30 segundos. No fim, toque em **Copiar resultado** e mande para nós.
2. Mate alguns zumbis: cada um deve cair de um jeito. Atropele um.
3. Ande em madeira, azulejo, grama, lama e asfalto: o som do passo muda.
4. Corra até cansar: a respiração fica pesada.
5. Deixe um zumbi perseguir você: a música entra, e some quando ele perde seu rastro.
6. Em Opções há **Música** e **Corpos caem com física**.

## O que conferir na 0.5.3 (prédios ocos)

1. Abra a partida salva. Se ela parou dentro do prédio sem chão, você aparece na calçada mais próxima.
2. Ande espremido contra as paredes ao lado das lojas, principalmente nas quinas: não dá mais para atravessar.

## O que conferir na 0.5.2 (mundo aberto, interiores e efeitos)
1. Saia do hospital a pé, dê uma volta na rua e entre de novo. Não há tela de viagem.
2. Pare em um lugar que você reconheça, feche o jogo de verdade e abra. Você tem que estar no mesmo lugar.
3. Olhe para dentro das vitrines, entre em vários prédios e procure saque. 
4. Chegue perto das árvores da praça e veja se ainda parecem papel.
5. Pausa > **Opções**: desligue e ligue cada efeito para ver a diferença. Na qualidade **baixa**, névoa com volume, borrão e sombras não aparecem; use média ou alta.
6. Feche os olhos perto de um zumbi: dá para saber de que lado ele está? E atrás da parede, o som fica abafado?
7. Se travar, desligue primeiro **Sombras**, depois **Névoa com volume** e **Borrão de movimento**, e me diga o FPS.

## O que conferir na 0.10.0 (Fase 8: abrigo, menus e dificuldades)
O jogo agora abre num menu. Sua partida antiga está em **Continuar**, na dificuldade normal.
1. **Novo jogo** > escolha a dificuldade. A partida nova usa uma vaga livre: a antiga não se perde. Veja **Partidas**.
2. Junte madeira (depósitos, oficinas, cabanas e tábuas arrancadas de janelas), sucata, pano e peças.
3. Entre numa casa, abra a **mochila** e toque na aba **Abrigo**. Ela diz quantas entradas a casa tem e quantas estão fechadas.
4. Em **Tábuas**, toque em **Montar**, olhe para uma janela ou porta fechada e toque em **Colocar**. Três vezes deixa mais forte. Usar a janela arranca as tábuas.
5. Monte a **cama** e o **baú**. Verde é onde dá; vermelho diz o motivo. **Girar** vira o móvel. O **coletor** só vai ao ar livre e enche com chuva.
6. Fique em casa de noite, ou durma com janelas abertas: um bando pode aparecer. Veja se dá tempo de reagir.
7. Ajude a Célia, o Rui ou a Tainá até a pessoa confiar em você, monte **duas camas** e convide na conversa. Volte mais tarde: ela estará lá, e no dia seguinte haverá algo no baú.
8. Pausa > **Salvar jogo**: é para cá que você volta se morrer. Com perigo por perto, não salva.
9. Diga: as tábuas duram pouco ou muito? O cerco assusta ou irrita? Os botões de montar atrapalham?

## O que conferir na 0.9.0 (Fase 7: pessoas)
Sua partida salva continua valendo. Leve uma pistola, bandagens e comida para trocar.
1. Vá à **capela da Vila da Serra** e fale com a **Célia** (chegue perto e toque no botão de usar). Aceite o pedido, abra a mochila e veja a aba **Diário**.
2. Toque em "Vamos trocar alguma coisa?". Ponha coisas suas e dela na mesa até a conta ficar verde.
3. Aponte uma arma para ela por um segundo: ela levanta as mãos, e a fama cai um pouco.
4. **Rui** está na fazenda São Jorge e **Tainá** no farol. Cada um tem pedidos e coisas diferentes.
5. No **castelo** e na **estação** ficam os **Corvos**. Eles gritam antes de atirar. Teste as três saídas: pagar, ir embora e brigar.
6. Na briga, fique atrás de um muro e veja se eles se escondem e se um dá a volta. O arco vermelho mostra de onde veio o tiro. Ferido, o Corvo foge ou se rende; rendido, dá para conversar.
7. Atraia zumbis para perto deles com barulho e assista.
8. Ande pelas estradas até ouvir um **pedido de socorro**. Antes de ajudar, toque em "Observar com atenção". Pode ser armadilha.
9. Diga: os Corvos estão fáceis ou difíceis demais? As vozes combinam? Qual o FPS durante um tiroteio?

## O que conferir na 0.8.2 (janelas, estradas, tiros, atropelamento)
1. Chegue de frente a uma janela de casa ou vitrine: aparece "Pular a janela". Toque no botão de usar ou no de pular. O vidro quebra e você passa.
2. Janela com tábuas: toque três vezes para arrancá-las, depois pule.
3. No mapa, linha cheia é asfalto e linha marrom tracejada é terra. Vá a uma fazenda de carro: a estrada é asfaltada até a porteira.
4. Atire com cada arma: o som é de tiro gravado, sem o tilintar no fim.
5. Dirija de dia em primeira pessoa: continua claro.
6. Acelere acima de 25 km/h e atropele um zumbi numa estrada livre: câmera lenta, vista de fora e o corpo voando de lado. Um toque corta a cena. Para desligar: Pausa > Opções > "Cena em câmera lenta ao atropelar".

## O que conferir na 0.8.1 (GPS)
1. Abra o **mapa** e dê um toque rápido em qualquer lugar: cai um pino vermelho e a rota aparece em azul. Tocar em um símbolo marca o lugar exato dele.
2. Entre no 4x4. No canto de cima, à direita, aparece o **mini mapa**: ele gira com o carro, a linha azul é o caminho e embaixo está a próxima curva e quanto falta.
3. Saia da rota de propósito: em um ou dois segundos ela se refaz.
4. Chegue ao pino: o jogo avisa e apaga o destino. Para desistir antes, toque no pino ou em **Apagar destino**.
5. Diga se o mini mapa está de bom tamanho no seu celular e se atrapalha algum botão.

## O que conferir na 0.8.0 (Fase 6: dirigir)
Escolha **Novo jogo**. Só o 4x4 laranja anda; os outros carros ainda são cenário.
1. No acampamento, pegue a **chave** no chão, perto do pé do catre. O 4x4 está na trilha, a uns 25 passos.
2. Um pneu de trás está vazio. Abra o **porta-malas** (atrás) e pegue o pneu, o galão e a fita. No **capô** (na frente), toque em **Trocar o pior pneu**. Ponha a gasolina pelo lado do tanque.
3. Entre pela porta do motorista e toque no botão do **motor**. O pedal grande acelera, o outro freia e dá ré, e o analógico vira.
4. Troque de câmera dirigindo. Veja se as mãos seguram o volante e se a vista incomoda.
5. Atropele zumbis devagar e depressa. Bata em um muro: a lataria e o motor caem, e você se machuca.
6. Pare, abra o capô e toque em **Armar alarme**. Fuja para o outro lado e veja os zumbis irem até o carro.
7. Ache outro 4x4 (nas fazendas, na cidade, na base). Sem chave, o botão do motor abre a **ligação direta**.
8. Pare ao lado de uma bomba do **posto** e use a bomba.
9. Saia do jogo dirigindo e volte: você tem que estar no volante, com a mesma gasolina.
10. Anote o FPS na estrada, na cidade e na mata. Diga se a direção está leve ou pesada demais no toque.

| Tecla no carro | Ação |
|---|---|
| W / S | acelerar / frear e dar ré |
| A / D | virar |
| Espaço | freio de mão |
| R | ligar e desligar o motor |
| F | farol |
| H | buzina |
| T | rádio |
| E | sair |

## O que conferir na 0.7.0 (Costa da Bruma)
Escolha **Novo jogo** para ver o começo. Quem tinha partida salva continua com a mochila, mas acorda no acampamento novo.
1. Você acorda na mata de pinheiros, com a pistola de um lado do catre e a munição do outro. Abra o **mapa** e escolha para onde ir.
2. Desça até **Porto Bruma** e siga até a praia. Entre na água: você anda devagar e só vai até onde dá pé. Ande no trapiche até a ponta.
3. Suba a pé o **farol**, a **torre do castelo** e a **torre de controle** da base. Diga se emperrou em algum degrau.
4. Entre na **base militar** pelos portões: quartéis, hangar e barracas têm o melhor saque e muitos zumbis.
5. Siga os trilhos até a **estação** e entre nos vagões.
6. Fique no andar de cima de um sobrado e faça barulho: agora os zumbis sobem.
7. Anote o FPS em três lugares: na mata, na praia e no meio da cidade.

## O que conferir na 0.6.0 (mapa anterior)
Escolha **Novo jogo** para ver o começo. Quem tinha partida salva continua com a mochila, mas acorda no acampamento novo.
1. Você acorda debaixo de uma lona, na **Mata das Corujas**. A pistola está de um lado do catre e a munição do outro. Leia o bilhete e abra as duas malas.
2. Abra o **mapa** (folha dobrada no alto, ou tecla M). Arraste com um dedo, aproxime com dois. **Onde estou** volta para você.
3. Siga a trilha até a **Fazenda Boa Vista**. Entre na casa, no celeiro, no galpão e no galinheiro. Entre no **milharal** abaixado: os zumbis custam mais a ver você.
4. Vá pela Rodovia do Vale até **Santa Aurora**. O hospital fica na Avenida Central, na entrada da cidade, e está aberto: entre e saia à vontade.
5. Suba e desça morros, calçadas e soleiras. Diga se em algum ponto você emperra ou afunda no chão.
6. Durma em qualquer cama. Antes disso, quem morre volta ao acampamento.
7. Anote o FPS em três lugares: na mata, na fazenda e no meio da cidade.

## O que conferir na Fase 5 (noite, tempo e eventos)
1. Ande até o supermercado, o posto e a oficina. Entre, abra os móveis, saia para longe e volte: o que você pegou continua pego.
2. Fique até anoitecer. Veja se ainda dá para enxergar o caminho no seu celular; o brilho fica em Opções.
3. Espere o tempo mudar. Na chuva os zumbis ouvem menos; na neblina enxergam menos.
4. Dê um tiro e espere: quem está longe vem. A cada quatro a sete minutos acontece um evento.

## O que conferir na 0.4.2
1. Comece uma história nova. Ao levantar, há uma pistola no criado-mudo ao lado da cama e munição no do outro lado, perto da cortina.
2. Abra e feche a gaveta dos criados-mudos e o armário de metal do quarto.
3. Abra e feche a porta do quarto de pé e depois agachado: agachado ela vai devagar e faz menos barulho.

## O que conferir na Fase 4 (0.4.1)
Jeito rápido: Pausa > **Ir para a floresta**. Perto de onde você começa há uma bancada e três caixas com todas as armas, munição, peças, traje e materiais. O peso é limitado: leve um pouco por vez.
1. Pegue a pistola e a munição. Segure **mirar** e atire na cabeça; solte e veja a mira abrir. Recarregue.
2. Teste revólver, escopeta e rifle: as balas entram uma a uma, e atirar interrompe a recarga.
3. Use o botão de **trocar arma** (as duas setas) entre taco, machado e facão.
4. Com o molotov, segure mirar para ver a curva e jogue num grupo. Jogue o despertador longe de você: eles vão até ele.
5. Na bancada: aba **Peças** para pôr silenciador, mira ou lanterna; aba **Consertar**; aba **Fabricar**.
6. Mochila > **Traje**: vista as seis partes, troque para terceira pessoa e gire a câmera. Deixe um zumbi agarrar você e veja se o traje segura.
7. No hospital: pistola na recepção, bancada na garagem, escopeta no pátio.
8. Anote o FPS na floresta atirando e com fogo no chão.

## O que conferir na 0.3.1
1. Bata em um zumbi com a faca ou o cano: o sangue jorra, mancha chão e parede, e suja a arma e a mão.
2. Deixe um zumbi ferir você. Sangrando, pinga no chão e o braço mostra o corte.
3. Abra a mochila (itens com imagem), toque na **bandagem** e em **Usar**: ela fecha e as mãos enrolam a faixa. Teste também analgésico, água e comida.
4. Opções > **Sangue** desliga o efeito.

## O que conferir na Fase 3 (0.3.0)
1. Saia do quarto agachado. Há uma zumbi comendo no corredor, de costas. O **olho** no alto mostra a desconfiança: enche, fica laranja e depois vermelho.
2. Chegue por trás, agachado, e bata: é o golpe furtivo. Com a faca, mata de uma vez.
3. Mire na cabeça para mais dano; nas pernas para derrubar.
4. Deixe um agarrar você e toque rápido no punho.
5. Corra de um zumbi, perca-o de vista e use **Esconder-se** no armário do fim do corredor ou embaixo de uma cama.
6. Feche a porta com um deles atrás de você: ele a derruba em poucos segundos.
7. No pátio, encoste no carro vermelho e use **Disparar o alarme**; depois saia de perto.
8. Pausa > Opções: experimente desligar **Ajuda de mira nos golpes**.
9. Anote o FPS no pátio e na floresta, em cada qualidade.

## O que conferir na floresta
1. Pausa > **Ir para a floresta**. A partida do hospital recomeça quando você voltar.
2. Ande pela estrada. Há zumbis logo à frente e em volta dela.
3. Agache para chegar mais perto sem ser notado. Correr chama atenção de longe.
4. Deixe um alcançar você: ele dá o bote, tira vida e às vezes morde. Afaste-se durante o bote para escapar.
5. Fique perto da estrada quando o jipe passar: ele derruba os zumbis, que depois levantam.
6. Bata com o botão do punho: sem arma são socos. O zumbi cai de vez depois de uns 8 socos.
7. No hospital, pegue a **faca** (cozinha) ou o **cano**: vão direto para a mão. Troque na mochila com "Colocar".
8. Repare nas mãos: gire a câmera, corra, pule, encoste na parede, beba água, use uma bandagem.
9. Anote o FPS do canto em cada qualidade.

## O que conferir no visual novo (0.2.3)
1. Dentro do hospital: a chuva se ouve abafada e o trovão, ao longe.
2. No pátio: chuva forte, poças, neblina e relâmpagos.
3. Pausa > Opções: troque a **Qualidade dos gráficos** e veja o número de FPS no canto.
4. Se clarões na tela incomodam você, desligue **Relâmpagos** antes de ir ao pátio.
5. Se o jogo ficar abaixo de 24 FPS por 6 segundos, ele baixa um nível sozinho e avisa.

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

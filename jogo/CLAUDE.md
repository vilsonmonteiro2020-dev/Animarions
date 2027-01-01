# Padrões do projeto

Jogo de sobrevivência 3D para Android, em Godot 4.8. Leia `GDD.md` (o que fazer) e `PLAN.md` (em que ordem). A raiz do projeto Godot é esta pasta, `jogo/`; o resto do repositório é outro projeto e não deve ser alterado.

## Com quem você fala
O dono do projeto não é programador experiente. Responda em português simples, diga como testar e diga claramente o que falta. Só comece uma fase depois da aprovação da anterior.

## Comandos (rodar dentro de `jogo/`)
```
godot --headless --import                                   # primeira vez, ou após criar class_name/arquivos novos
sh testes/rodar_todos.sh                                    # todos os testes juntos; sai com código 0 se tudo passou
godot                                                       # abre o jogo
godot --headless --export-debug "Android" saida/jogo.apk # APK de teste
```
`-- --sem-toque` esconde e `-- --toque` mostra os controles de toque no PC.

## Pastas
Um sistema por pasta. Cada pasta guarda cenas, scripts e dados (`.tres`) daquele sistema.
- `nucleo/`: autoloads. `Configuracoes` (opções salvas), `Entrada` (toque, mouse, controle), `TempoJogo` (relógio) e `Sons`
- `jogador/`: movimento, corpo provisório, dados de movimento
- `camera/`: câmera única que faz 1ª e 3ª pessoa
- `sobrevivencia/`: necessidades, ferimentos, frio, vidro no chão
- `itens/`: `DadosItem` (tipo), `PilhaItem` (unidades), `Inventario`; um `.tres` por item em `itens/dados/`
- `combate/`: `Combate` (golpe, alcance, dano), `ArmaNaMao` e um `.tres` por arma. Arma nova = item com `lugar = 3` e `arma`
- `itens/modelos/`: modelos e textura única **gerados** por `ferramentas/gerar_itens.py`; item novo precisa de peça lá
- `combate/` de fogo: `Tiro` (gatilho, recarga, engasgo), `Balistica` (para onde vai), `ModeloArma` (partes que se mexem), `MaosNaArma` (mãos por arma), `Arremesso`, `Fogo`. Números em `combate/*.tres`
- `bancada/`: `Bancada` (objeto), `Oficina` (regras: consertar, instalar, fabricar), `TelaBancada` e `receitas/`
- `traje/`: `Traje` veste as peças no corpo e nas mãos de perto; `traje/modelos/` é **gerado** por `ferramentas/gerar_traje.py`. Luva esconde a pele da mão; peça nova precisa cobrir o que some
- `jogador/pulso_macio.gd`: osso extra que evita o pulso fino quando a mão dobra; vem de `ferramentas/pulso_macio.py`
- `interacao/`: tudo que o botão "interagir" aciona; herda de `Interagivel`
- Janelas: `DadosPredio.janelas` (gerado) diz por onde se passa; `Janela` é o que se aciona, `SaltoJanela` move o jogador, `JanelaQuebrada` recorta a malha daquela casa e `Cacos` são os estilhaços. Quebradas ficam em `Carregador.memoria` com chave `x_z_predio_jN`
- `historia/`: documentos, objetivos e a cena de acordar (`Abertura`)
- `sons/`: efeitos em `.wav`
- `interface/`: controles de toque, HUD, menus, telas (`TelaModal`) e efeitos de visão
- `interface/gps/`: `Gps` (destino marcado, rota pelas vias, próxima curva; não desenha nada) e `MiniMapa` (só no carro). `folha.jpg` é `icones/vale.jpg` reduzida para 2304 x 1792: mudou o mapa, refaça as duas
- Vias: em `ferramentas/moldar_vale.py`, nome que começa com "Estrada" é asfaltado; trilha, caminho e subida são de terra e saem tracejados no mapa. `teste_janelas` confere
- `Carregador.coberto()` é telhado de casa (escurece, abafa); `telhados_perto()` inclui a capota do carro e só serve para a chuva
- `mundo/`: peças de construção (`Bloco`, `Escada`) e cenários
- `mundo/floresta/`: estrada na floresta com zumbis e jipe, à parte da história; abre pelo menu de pausa
- `mundo/cidade/`: o mapa aberto, a Costa da Bruma (inventada; os arquivos ainda se chamam `vale`). `PlantaCidade` (consulta o mapa: quadras, **`altura()` do chão**, estradas, terras, lugares), `BlocoCidade` (monta uma quadra de 64 m), `Arvoredo` (plantas em grupos de 16 m), `VistaCidade` (o mapa inteiro ao longe, o mar e o capim), `Acampamento` (onde se começa), `Carregador` (o que está montado, portas, móveis, itens e memória), `HordaCidade`, `EventosCidade`, `ClimaCidade` (hora e tempo). São **gerados**: `quadras/`, `vistas/`, `caminhos/`, `predios/`, `modelos/`, `vale.res`, `vale/*.png`, `vale/alturas.res` e as fotos de `materiais/`
- `mundo/cidade/saque/`: tabelas do que se acha em cada tipo de móvel; `tempos/`: um `.tres` por tempo
- `nucleo/partida.gd`: autoload `Partida`, o que passa de um cenário ao outro e o ponto de volta
- `Partida` tem três vagas (`abrir_vaga`, `resumo`) e a `dificuldade` (`dificuldades/*.tres`). Campo novo no arquivo salvo se lê com `.get(campo, padrão)`, para partidas antigas abrirem
- `abrigo/`: `Abrigo` (móveis montados, moradores, risco e cerco), `Montador` (prévia e lugar), `Tabuas` (filha de cada `Porta` e `Janela`; a força fica em `Carregador.memoria`, chave + `_t`). Móvel novo: um `.tres` em `moveis/`, um caso em `Abrigo.modelo` e a imagem, com `ferramentas/fotografar_moveis.tscn`
- Zumbi em casa: `cercar()` faz tentar portas e janelas; `Janela` tem três `NavigationLink3D` na camada 4, que só quem caça ou cerca usa
- `interface/menu_inicial/`: a primeira cena do jogo. O mundo é `mundo/cidade/cidade.tscn`
- `veiculos/`: `VeiculoVivo` é o carro que se dirige; `EstadoVeiculo` guarda peças, gasolina, porta-malas e vai para o jogo salvo; `ChassiVeiculo` é só a aparência; `Frota` cria perto e guarda longe; `Mecanica` conserta (`servicos/*.tres`). Veículo novo: uma ficha em `dados/` e o modelo; não precisa de código. `modelar_jipe.py` gera o 4x4
- `veiculos/cena_atropelo.gd`: câmera lenta do atropelamento. Mexe em `Engine.time_scale` e em `camera.de_fora`; `terminar()` devolve tudo
- `veiculos/veiculo.gd`: `Veiculo` (cenário: parado, com luzes e alarme). `veiculos/modelos/` é **gerado** por `ferramentas/gerar_veiculos.py`
- `sangue/`: `Sangue.de(no)` (gotas e manchas em lotes), `Feridas` (pele de um corpo) e `Sangramento` (jogador). `sangue.png` é **gerado** por `ferramentas/gerar_sangue.py`
- `camera/cuidados.gd`: gestos de curar, comer e beber; `jogador/pegada.gd` calcula os dedos pelo tamanho do modelo
- `nucleo/barulho.gd`: tudo que faz barulho chama `Barulho.fazer(lugar, alcance, quem)`; som sem isso não é ouvido por zumbi
- `zumbis/`: `Zumbi` (sentidos e comportamento), `CorpoZumbi` (animação), `Horda` (fichas, reserva de corpos e limite), `Nascimento` (lugar de cada um) e um `.tres` por tipo. `zumbis/modelos/` é **gerado** por `ferramentas/gerar_zumbis.py`
- `combate/alvo.gd`: `Alvo`, a base de tudo que apanha (`Zumbi` e `Humano`), no grupo `alvo`. `CorpoArticulado` é a base das duas animações e `GestoDeTiro` a da arma na mão do jogador (`Tiro`) e dos outros (`ArmaDeGente`). `Balistica.disparar` serve para qualquer um
- `combate/corpo_solto.gd`: `CorpoSolto`, o corpo com física. `CorpoArticulado.soltar()` o cria ao morrer e `_recolher_solto()` desfaz quando o corpo é reaproveitado. Joelho e cotovelo têm faixa com sinal: trocar inverte a dobra. Velocidade tem teto, porque a câmera lenta muda o passo da física
- `nucleo/trilha.gd`: música em camadas do mesmo tamanho, tocando juntas; só o volume muda. `sentir` diz o tom
- `interface/medidor/`: `Medidor`, mede três qualidades no aparelho. `set_process(false)` vai no `_ready`: a Godot liga o `_process` ao entrar na árvore
- `humanos/`: `Humano` (sentidos, tática, fuga, rendição), `CorpoHumano` (animação), `Cobertura` (acha abrigo com raios, sem pontos marcados no mapa), `Gente` (fichas, corpos e luta em grupo), `Encontros` (cenas de estrada), `Reputacao`, `Missoes`. Pessoa, pedido, assunto e posto novos são `.tres` em `humanos/dados/`; os textos seguem o nome (`FALA_<falas>_*`, `ASSUNTO_<ID>`, `MISSAO_<ID>_P/_O/_F`). `humanos/modelos/` é **gerado** por `ferramentas/gerar_zumbis.py`
- `Humano` também é reaproveitado: todo estado novo precisa voltar ao zero em `encarnar()`, e o que deve durar vai para `Gente.Ficha`
- `textos/`: traduções
- `jogador/personagem/`: modelo e texturas **gerados** por `ferramentas/gerar_personagem.py`; não edite à mão. `EsqueletoHumano` põe os ossos em pose; `CorpoPersonagem` anima
- `ferramentas/`: scripts Python que geram texturas, sons e o hospital. Rodar `gerar_hospital.py` **apaga** mudanças feitas à mão em `hospital.tscn`
- `testes/`: cenas de teste (`teste_*.tscn`, base em `TesteBase`) e de fotos (`capturas*.tscn`)

## Código
- GDScript **tipado** sempre: variáveis, parâmetros e retornos. Avisos de tipo estão ligados como erro.
- Nomes em português sem acento: `snake_case` para funções e arquivos, `PascalCase` para classes.
- Comentário explica o porquê, não o óbvio.
- Sistemas conversam por sinais ou por classes; nada de `get_node("../../..")`.
- Sem função vazia. O que não existe ainda fica no `PLAN.md`, e a interface avisa o jogador.
- Números de balanceamento ficam em `Resource` (`.tres`), nunca soltos no código.

## Regras técnicas
- Movimento em `_physics_process`; câmera em `_process`, usando `get_global_transform_interpolated()` (interpolação de física ligada).
- Todo controle vira uma **ação** do InputMap. O jogador nunca lê toque, tecla ou botão direto.
- Botões do mouse são tratados em `Entrada`, e não no InputMap: no celular, cada toque também gera um clique emulado, que dispararia ataques.
- Escada tem colisão de **rampa**: use a peça `Escada`.
- Camadas de física: 1 mundo, 2 jogador, 3 zumbis, 4 humanos, 5 veículos, 6 itens, 7 projéteis.
- Frente do personagem e da câmera: -Z.

- Chuva e respingos são uma malha só, movida pelo shader (`mundo/clima/`). Não trocar por partículas sem medir.
- Cômodo fechado por porta declara `area` e `portas`; `Visibilidade` esconde o resto.
- Textura de modelo entra com compressão VRAM e mipmaps (`compress/mode=2`); o teste da oficina reprova a que não tiver.
- Efeito novo que pesa ou pisca precisa de chave em `Configuracoes` e linha em `painel_opcoes.gd`.
- Mudou parede, porta ou móvel do hospital? Rode `godot --headless -s ferramentas/assar_caminhos.gd` depois do gerador, ou os zumbis andam pelo mapa antigo.
- Zumbi é reaproveitado: todo estado novo precisa voltar ao zero em `Zumbi.renascer()`.
- `hospital.tscn` é gerado: mude `ferramentas/gerar_hospital.py`, nunca a cena.

- Modelos e fotos da floresta saem de `ferramentas/preparar_floresta.py`; `floresta.tscn` se edita à mão.
- Trocar material dentro de um `.glb` instanciado exige `[editable path="..."]` no fim da cena; sem isso a exportação perde a troca.
- A exportação já perdeu dados que o editor lê (materiais, uma lista `PackedVector2Array`). Depois de exportar para a web, rode `cp ferramentas/conferir_pacote.gd /tmp && cd /tmp && godot --headless --main-pack CAMINHO/saida/web/index.pck -s conferir_pacote.gd`.
- Efeito de tela perto da câmera (chuva, borrifo, bruma) fica na camada 2, fora do reflexo das poças.

## Receitas
- **Peça miúda de cenário:** passe por `PecaMalha.so_de_perto(no, alcance)`, que tira a sombra e some de longe. Prédio faz sombra por `BlocoCidade._sombra_de`, não pelas paredes.
- **Pacote da loja:** `godot --headless --install-android-build-template --export-release "Loja Android" saida/ultimo-despertar.aab`, com o Android SDK 36 instalado e a chave nas variáveis `GODOT_ANDROID_KEYSTORE_RELEASE_*`. A chave nunca entra no repositório.
- **Mapa do vale:** `moldar_vale.py PASTA` (relevo, estradas, fazendas, cidade e o mapa da tela; precisa de numpy, scipy, shapely, mapbox_earcut e pillow) → `godot --headless -s ferramentas/assar_vale.gd -- PASTA k/3` (k = 0, 1 e 2, ao mesmo tempo) → `godot --headless -s ferramentas/assar_cidade.gd -- PASTA` (caminhos dos zumbis; aceita `x,z` de algumas quadras). PASTA fica fora do projeto. O chão não é plano: some `PlantaCidade.altura()` a qualquer y.
- **Árvore, milho e capim:** o cartão de longe (`vale/ao_longe.gdshader`) e o grupo de 16 m do `BlocoCidade` trocam na mesma distância; mudou um, mude o outro.
- **Interior novo ou mudado:** mude `ferramentas/assar_predios.gd`, rode `godot --headless -s ferramentas/assar_predios.gd -- nome` e refaça os caminhos. Objetos de rua: `assar_rua.gd`.
- **Marcas reais não entram** no mapa, nem nomes de lugares reais.
- **Térreos novos (barbearia, bar, hotel...):** `ferramentas/assar_terreos.gd`, igual ao `assar_predios.gd`. Celeiros, silos e o acampamento: `assar_fazendas.gd`. Base militar, castelo, farol, estação, vagões e trapiche: `assar_litoral.gd` (`-- nome` para só alguns). Depois de mexer em colisão de prédio, refaça os caminhos das quadras dele. Passagem de escada: 1,2 m livres e nenhuma fresta com o piso de cima, ou os zumbis não sobem. Quem escolhe onde cada um fica é `moldar_vale.py`.
- **Efeito que se liga e desliga:** chave em `PADROES` (`nucleo/configuracoes.gd`), em `CHAVES` (`painel_opcoes.gd`), texto `OPCAO_*` e uma conferência em `testes/teste_efeitos.gd`. Tremor e campo de visão só em impacto ou corrida (`camera.abalar`), nunca ao andar, e nunca mexem na mira.
- **Som no espaço:** som curto em `AudioStreamPlayer3D` chama `Sons.situar(voz, volume)` antes de tocar (`Sons.tocar_em` já faz). Sons contínuos (fogo, gerador, motor) ainda não são abafados por parede.
- **Textura ou móvel da cidade:** `ferramentas/preparar_cidade.py`, com os originais da Poly Haven; rugosidade e sombra miúda: `preparar_rugosidade.py`.
- **Teste que usa caminhos:** o mapa de navegação se refaz em tempo real, não em quadros; espere com `OS.delay_msec`.
- **Item novo:** crie `itens/dados/<id>.tres` e os textos `ITEM_<ID>` e `ITEM_<ID>_DESC`; rode `ferramentas/fotografar_itens.tscn` para a imagem da mochila e importe.
- **Objeto interativo novo:** herde de `Interagivel`; `texto_acao()` vazio significa "nada a fazer agora".
- **Tela nova:** herde de `TelaModal`, que pausa o jogo e cuida do botão voltar.
- **Cômodo novo:** ponha os `Bloco` como filhos diretos de um `Comodo`, que junta as malhas ao carregar.

## Textos
Nada de texto fixo na tela. Use chaves (`MENU_CONTINUAR`) com `tr()` e registre em `textos/pt_BR.po`.

## Assets
Só licença livre, CC0 de preferência, registrados em `CREDITS.md`. Provisórios vão em `ASSETS_NEEDED.md`. Nada copiado de outros jogos.

## Fim de fase
1. Importar e rodar os testes de **todas** as fases, sem erro nem aviso.
2. Olhar uma captura de tela do jogo rodando.
3. Atualizar `PLAN.md`, `CREDITS.md` e `ASSETS_NEEDED.md`.
4. Commit, instruções de teste e espera pela aprovação.

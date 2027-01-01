# PLAN: tarefas por fase

Legenda: `[x]` pronto e testado · `[~]` parcial, com o que falta descrito · `[ ]` não começou

**Regra:** cada fase termina jogável e só avança com a aprovação do dono do projeto.

## Fase 1: projeto, movimento, toque e câmeras
- [x] Projeto Godot 4.8, renderizador Mobile, física Jolt, uma pasta por sistema
- [x] Andar, correr, agachar e pular, com números em `jogador/movimento_padrao.tres`
- [x] Não levanta sem espaço; sobe escadas e rampas; volta ao início se cair do mapa
- [x] Primeira e terceira pessoa com troca suave; a câmera não atravessa paredes
- [x] Analógico virtual, câmera por arrasto e nove botões, com vários dedos ao mesmo tempo
- [x] Editor de botões: posição, tamanho e transparência, salvos no aparelho
- [x] Teclado e mouse; opções; menu de pausa; contador de FPS
- [x] Textos em português, prontos para tradução
- [x] Área de teste: corredor com quartos e pátio com escada, rampa, caixotes e passagem baixa
- [x] 63 verificações automáticas em `testes/teste_fase1.tscn`
- [x] APK de teste gerado e assinado (modo de depuração)
- [~] Botões atacar, recarregar e interagir: respondem ao toque, mas só mostram um aviso. A interação chega na Fase 2, os golpes na 3 e a recarga na 4
- [x] Mirar: aproxima a câmera; a mira pela arma chegou na Fase 4
- [~] Controle Bluetooth, vibração e notch: programados e testados só por simulação; falta um aparelho real
- [~] Desempenho: ainda não medido em celular
- [x] Protagonista realista, feito a partir da imagem escolhida: modelo com esqueleto, mãos com dedos, piscar, andar, correr, agachar e guarda

## Fase 2: hospital, interação, inventário e sobrevivência
- [x] Hospital com as oito áreas, mais um segundo quarto e o lado de fora da entrada
- [x] Abertura em primeira pessoa: visão embaçada, som abafado, luz piscando, monitor falhando; pode ser pulada
- [x] Interação: portas, chaves, armários, gavetas, interruptores, torneiras, camas, gerador e portão
- [x] 23 itens em `itens/dados/*.tres`; inventário por peso; mochilas de 15, 25 e 40 kg
- [x] Vida, fome, sede, stamina, sono, temperatura e infecção, com símbolos que só aparecem quando importam
- [x] Sangramento, fratura e mordida, cada um com tratamento; antibiótico retarda e soro raro cura
- [x] Comida que estraga; água suja pode adoecer
- [x] Fraqueza do coma: anda a 60% e melhora ao comer, beber e se tratar
- [x] Onze documentos: bilhetes, prontuários e gravações
- [x] Sete objetivos, do quarto até a saída; morte com "tentar de novo"
- [x] 141 verificações automáticas novas, incluindo uma partida completa andando pelo hospital
- [x] Primeira arma: a faca e o cano vão direto para a mão e batem
- [~] Gravações: aparecem como texto com chiado de fita. Não há vozes gravadas
- [~] Calor e mochila militar: existem, mas nada no hospital usa ainda; servem na cidade
- [~] Desempenho: ainda não medido em celular. O corredor passa muito do orçamento (cerca de 490 desenhos por quadro, para um limite de 200) e a garagem passa um pouco (214). O protagonista tem 45 mil triângulos de perto, acima dos 15 mil planejados; de longe a Godot usa versões mais leves
- [~] Costas e lados do protagonista foram completados por cálculo, porque a imagem só mostra a frente
- [~] Móveis, itens e sons são provisórios (veja `ASSETS_NEEDED.md`)

## Fase 3: zumbis, som, furtividade e combate (0.3.0, aguarda aprovação)
- [x] Barulho: cada ação tem um alcance; parede e chuva abafam. Passos com som próprio em azulejo, concreto, lama, mato e água; vidro estala
- [x] Visão (cone, luz, postura), audição e cheiro de sangue; desconfiança que cresce antes da certeza
- [x] Seis estados: parado, vagando, investigando, perseguindo, atacando, comendo. Mais agarrando, gritando, tonto e caído
- [x] À noite veem menos, ouvem mais longe e correm mais (o relógio anda, mas a luz da cena ainda não muda: Fase 5)
- [x] Navegação no hospital com mapa pronto; arrombam porta destrancada em cinco pancadas
- [~] Na floresta não há mapa de navegação: contornam árvores por tentativa
- [x] Cinco tipos em `.tres`: lento, corredor, rastejante, blindado, gritador
- [x] Dano por parte: cabeça, tronco, pernas; capacete e colete protegem
- [~] Nenhum membro se solta e o ferimento não aparece no corpo
- [x] Agarrão com disputa de toques; perder é ser mordido
- [x] Esconderijos: quatro armários e embaixo de sete camas; quem viu entrar tira você de lá
- [x] Golpe furtivo pelas costas; desgaste e quebra de arma. Conserto chegou na Fase 4
- [x] Reserva de corpos e limite de 9, 16 ou 25 zumbis, conforme a qualidade
- [x] Ajuda de mira opcional: aumenta o alvo e nunca mexe na câmera
- [x] 17 zumbis no hospital e 25 na floresta; o primeiro quarto é seguro
- [x] Atirar objetos para distrair: chegou na Fase 4 (garrafa e despertador)
- [ ] Desempenho: não medido em celular. Na média, a floresta passa de 300 desenhos por quadro, acima do orçamento

## Sangue, curativos, pegada e mochila (0.3.1, pedido do usuário)
- [x] Sangue líquido: gotas com peso, respingos, escorridos na parede e poças que crescem, secam e somem na chuva (`sangue/`)
- [x] Feridas que mancham e escorrem no zumbi; sangue na mão e na arma, que a chuva lava
- [x] Jogador ferido: corte no braço, rastro de pingos e gotas na vista. Opção **Sangue** desliga tudo
- [x] Em primeira pessoa: faixa enrolada volta por volta, comprimidos na palma, tala, garrafa e comida na mão (`camera/cuidados.gd`)
- [x] `Pegada`: cada dedo dobra até tocar o objeto; serve para item novo sem ajuste à mão
- [x] Mochila em quadrinhos com imagem, nome pequeno em cima, quantidade e estado da arma
- [ ] Em terceira pessoa o corpo ainda não faz esses gestos
- [ ] O efeito do remédio vale na hora, antes de o gesto acabar; interromper não desfaz
- [ ] A fratura não tem tala visível na perna depois do gesto
- [ ] FPS do sangue não medido em celular

## Veículos no cenário (0.3.0, pedido do usuário)
- [x] Seis carros e quatro motos realistas, sem marca: 10 no hospital e 6 na floresta
- [x] Pintura com verniz, reflexo, gotas de chuva, barro e poeira; faróis, giroflex e pisca-alerta acesos
- [x] Dois carros com alarme, que atrai zumbis
- [x] Entrar e dirigir chegou na Fase 6, com o 4x4 laranja. Estes continuam cenário e saem quando chegarem os novos

## Fase 4: armas, melhorias, bancada e traje (0.4.0, aguarda aprovação)
- [x] Quatro armas de fogo: pistola, revólver, escopeta e rifle. Munição de cada uma, recuo, espalhamento, cápsula, clarão e marca na parede
- [x] Recarga na mão: carregador na pistola, bala por bala nas outras; atirar interrompe
- [x] Abaixo de 40 de durabilidade a arma pode emperrar; o botão de recarregar destrava
- [x] Mira pela arma em primeira pessoa; a vista levanta com o tiro e volta sozinha
- [x] Taco, machado e facão; coronhada quando acaba a munição
- [x] Garrafa, molotov e despertador: a curva mostra onde cai. O fogo queima, o despertador atrai zumbis
- [x] Seis tipos de peça, que aparecem na arma: silenciador, mira, lanterna, carregador estendido, empunhadura, lâmina reforçada
- [x] Bancada na garagem do hospital e na floresta: consertar, instalar peças e fabricar
- [x] Traje em seis partes e cinco materiais. A mordida pega uma parte; se o traje segura, ele se gasta e rasga
- [x] A peça da cabeça é a máscara de beisebol, a pedido; zumbis blindados continuam com capacete
- [x] Pulso, cotovelo e dedos ajustados em cada arma; couro, metal e madeira com desgaste e brilho
- [x] Texturas de armas, traje e três zumbis agora comprimidas: antes gastavam memória demais do celular
- [x] Botões novos: trocar de arma e lanterna. O contador de balas só aparece com arma na mão
- [~] Em terceira pessoa a recarga é mais simples que em primeira
- [~] O traje da mão esquerda e direita é uma peça só; não há dano separado por lado
- [ ] Sons de tiro e recarga são sintéticos (veja `ASSETS_NEEDED.md`)
- [ ] Desempenho: não medido em celular. A floresta segue acima do orçamento, com cerca de 370 desenhos por quadro
- [ ] Balanceamento de dano, munição e materiais: só conta de papel, falta alguém jogar

## Fase 5: mundo aberto, blocos, dia/noite e clima (0.5.0, aguarda aprovação)
- [x] Mapa aberto com todos os locais do plano. Na 0.7.0 virou a Costa da Bruma (seção abaixo)
- [x] Carregamento por blocos de 64 m, aos poucos, sem tela de espera; longe os prédios viram uma versão simples
- [x] Onze tipos de construção com interior, portas, móveis de guardar e itens próprios de cada lugar; o que se abre ou pega continua assim na volta
- [~] Os andares de cima dos prédios são só fachada; o hospital, visto da cidade, é fachada fechada
- [~] Os interiores repetem os mesmos modelos, mudando de lugar e de vizinhos
- [x] Dia e noite com sol, lua e estrelas; limpo, nublado, neblina, chuva e tempestade mudam sozinhos e mudam a visão e a audição dos zumbis
- [x] Mais de novecentos zumbis no mapa; só 9, 16 ou 25 têm corpo. Longe, andam pelas ruas em conta simples, vão até barulho alto e formam bandos
- [x] Eventos: caixa de paraquedas, bando passando, tiroteio ao longe e alarme de carro
- [x] Pedidos de socorro e outros sobreviventes: chegaram na Fase 7
- [x] Mapa da cidade, nome do lugar na chegada, seis objetivos
- [x] A saída do hospital leva à cidade com mochila, roupa e ferimentos. Dormir marca o ponto de volta depois de morrer
- [~] Tudo fica só na memória: fechar o jogo perde a partida (gravar é da Fase 8). Bandos, eventos e corpos também recomeçam depois de morrer
- [ ] Desempenho em celular não medido. Números do mapa novo na seção abaixo

## Costa da Bruma (0.7.0, pedido do usuário: "mapa igual do DayZ", aguarda aprovação)
Substitui o Vale de Santa Aurora. Lugar inventado no estilo do DayZ (litoral, vilas, base militar, mata), sem copiar o mapa dele. 2,3 por 1,8 km, gerado por `ferramentas/moldar_vale.py`.
- [x] Mar com ondas e som, praia, barcos e trapiche; dá para entrar na água até onde dá pé, andando devagar
- [x] Porto Bruma (a cidade), vilas menores, seis fazendas, matas de pinheiro e cabanas
- [x] Base militar com quartéis, hangar, torre de controle, barracas, cercas e pista de pouso
- [x] Castelo em ruínas, farol e torres de vigia: sobe-se a pé até o alto
- [x] Ferrovia com estação, vagões e passagens de nível
- [x] 269 construções abertas com saque, 22 mil árvores (três em cada quatro são pinheiros), 930 zumbis
- [x] Mapa da tela redesenhado no mesmo estilo satélite
- [x] Zumbis chegam aos andares de cima (antes uma fresta na escada os barrava)
- [x] Teste novo `testes/teste_fase5_costa.gd`: mar, estradas, trapiche e escadas, andando de verdade
- [~] Não se nada: água funda é barrada. Barcos, trem e avião são cenário
- [~] As construções repetem modelos; as novas do litoral são as únicas daqui
- [ ] Desempenho em celular não medido

## Vale de Santa Aurora (0.6.0, pedido do usuário; substituído na 0.7.0)
Substitui Manhattan. Lugar inventado, 1,8 por 1,5 km, gerado por `ferramentas/moldar_vale.py`.
- [x] Começo num acampamento na mata, com pistola de um lado do catre e munição do outro
- [x] Cidadezinha no centro com hospital, supermercado, posto, delegacia, oficina, escola, capela, lojas e casas
- [x] Sete fazendas com casa, celeiro, silo, galpão, galinheiro, moinho, cercas e roças; quatro matas e cabanas
- [x] 154 construções, todas abertas e com saque; o milharal esconde quem se abaixa
- [x] Morros, rodovias, estradas de terra, postes, serra no horizonte, 15 mil árvores
- [x] Mapa em tela cheia no estilo satélite, com terras coloridas, símbolos, zoom de dois dedos
- [x] Partidas antigas continuam com a mochila, mas recomeçam no acampamento
- [x] Jogador e zumbis sobem degraus e calçadas sem emperrar
- [~] Fora das casas, os interiores repetem modelos; o hospital por dentro é o mesmo de antes
- [~] Não há rio nem lago, e a borda do mapa é uma parede invisível atrás da mata
- [~] Os bichos das fazendas não existem
- [ ] Desempenho em celular não medido. Na qualidade alta: 90 a 460 desenhos por quadro e 85 a 390 mil triângulos; a mata fechada é o lugar mais pesado

## Fase 6: veículos
O carro que anda é o 4x4 laranja das fotos do usuário. Os outros modelos esperam as fotos que ele vai mandar; até lá, os carros antigos continuam parados como cenário.
- [~] Cinco veículos com estado por peça: o sistema aceita qualquer veículo por ficha (`veiculos/dados/`), mas só o 4x4 está pronto. **Faltam quatro**
- [x] Motor, lataria, tanque, bateria e quatro pneus se gastam, quebram e se consertam em separado
- [x] Chave (no acampamento ou no quebra-sol), ligação direta por pares de sinais, gasolina, bateria e pneus
- [x] Direção, ré, freio de mão, consumo, batida que amassa e fere, água que afoga o motor, atropelamento
- [x] Porta-malas de 190 kg; grade frontal, tela nos vidros e galões extras, que aparecem no carro
- [x] Motor, buzina, rádio, farol e alarme atraem zumbis; o alarme espera alguns segundos para dar tempo de fugir
- [x] As duas câmeras, mãos no volante, painel, sete botões de toque só para dirigir, teclado e controle
- [x] Nove 4x4 no mapa; os que você encontra ficam marcados no mapa e tudo é lembrado ao sair do jogo
- [x] Bombas do posto enchem o galão ou o carro, até secar
- [x] Teste novo `testes/teste_fase6_veiculos.gd`, dirigindo de verdade
- [x] GPS (0.8.1, pedido do usuário): um toque no mapa marca o destino; no carro, um mini mapa no canto de cima à direita gira com você, mostra a rota pelas estradas, a próxima curva e quanto falta. Teste: `testes/teste_gps.gd`
- [~] O GPS é só visual, sem voz; a pé a rota aparece apenas no mapa grande

## Janelas, estradas, tiros e atropelamento (0.8.2, pedidos do usuário)
- [x] Pular janelas: 88 janelas em 27 tipos de prédio, dos dois lados, pelo botão de usar ou o de pular. O vidro se quebra (barulho que atrai) e fica quebrado no jogo salvo. Do andar de cima se cai na rua
- [x] Janela pregada: três puxões arrancam as tábuas
- [x] Tudo o que se chama estrada, rodovia, rua ou avenida é asfaltado de ponta a ponta; trilhas, caminhos e a subida do castelo são de terra e aparecem tracejados no mapa
- [x] Tiros, recarga, ferrolho, bomba, tambor e gatilho seco são gravações reais; o tilintar da cápsula saiu
- [x] Corrigido: dentro do carro a luz caía como se fosse noite, porque a capota contava como telhado de casa
- [x] Atropelar a 25 km/h ou mais joga o morto de lado, com cena em câmera lenta (no máximo uma a cada 25 s, só com a pista livre; dá para cortar com um toque e desligar nas opções)
- [ ] O hospital não tem janela por onde passar: por dentro ele é outra construção
- [ ] Os zumbis não pulam janelas: continuam usando as portas
- [ ] Sons escolhidos pelo gráfico, sem escutar: conferir no celular
- [~] Zumbis batem no carro, mas não sobem nele. Não dá para atirar dirigindo nem levar passageiro
- [~] Os espelhos têm cor de espelho, mas não mostram o que está atrás
- [~] As luzes e o amassado mudam a pintura, mas a forma da lataria não entorta
- [~] A moto terá direção própria quando o modelo dela entrar
- [ ] Desempenho e direção no toque não medidos em celular

## Fase 7: humanos (0.9.0, aprovada)
- [x] Saqueadores ("Os Corvos") com cobertura, flanco, fuga e rendição. Avisam antes de atirar; dá para pagar, ir embora ou brigar
- [x] Sobreviventes com lugar fixo: Célia (capela da Vila da Serra), Rui (fazenda São Jorge) e Tainá (farol)
- [x] Neutros: viajantes na estrada, que trocam, dão notícias e levantam as mãos com arma apontada
- [x] Emboscadas com pistas: sem sangue no chão, olhar para o esconderijo, estacas com pano preto e fumaça. "Observar com atenção" ajuda
- [x] Reputação de -100 a +100, geral e em três grupos; muda cumprimento, preço, assuntos e quem ataca
- [x] Diálogos, troca por valor e cinco pedidos (três tipos de tarefa e um recado), com diário, mapa e GPS
- [x] Pessoas e zumbis se atacam; o barulho dos tiros atrai mais mortos
- [x] Eventos: socorro, tiroteio com gente de verdade, patrulha e viajante
- [x] Tudo isso fica no jogo salvo, menos quem está só de passagem
- [x] Sobrevivente morar no abrigo (feito na Fase 8)
- [ ] Falas são só texto. Dor, morte e grito de socorro são gravações reais, escolhidas pelo gráfico, sem escutar
- [~] Pessoas não dirigem, não pulam janelas nem jogam garrafas. São nove modelos: viajantes e Corvos repetem rosto
- [~] O jogador não toma reféns nem dá ordens a companheiros
- [~] No computador de teste, um tiroteio com 8 pessoas e 10 zumbis dobra o custo da lógica; limite de 5, 8 ou 11 pessoas conforme a qualidade. Falta medir no celular

## Fase 8: abrigo, salvamento, menus e dificuldades (0.10.0, aguarda aprovação)
- [x] Tábuas em portas e janelas, em até três camadas; quebram com pancada, devolvem madeira ao serem arrancadas
- [x] Cama, baú sem limite, bancada e coletor de chuva, montados onde o jogador escolher, com prévia verde ou vermelha; desmontar devolve metade
- [x] Zumbis que caçam entram por janelas e portas; à noite um bando pode cercar o abrigo, e dormir mal protegido é arriscado
- [x] Célia, Rui e Tainá podem morar no abrigo: precisam confiar no jogador e ter cama. Cada um ajuda uma vez por dia
- [x] Salvamento automático (a cada 20 s, ao pausar e ao sair) e pelo menu de pausa
- [x] Menu inicial com continuar, novo jogo, três partidas, opções e créditos com a licença da Godot
- [x] Quatro dificuldades: itens, força das pancadas, prazo da infecção; na última, morrer apaga a partida
- [x] Corrigido: na 0.9.0, recompensas e trocas também caíam no chão, em dobro
- [~] As portas e janelas do hospital não aceitam tábuas
- [~] Móveis montados ao ar livre não entram no caminho calculado dos zumbis: eles esbarram e contornam
- [~] Zumbis não quebram móveis; Corvos não invadem o abrigo; moradores só mudam de conversa em poucos assuntos
- [ ] Equilíbrio das dificuldades e do cerco: precisa de alguém jogando

## Fase 9: visual, áudio, otimização e APK final (0.11.0, aguarda aprovação)
- [x] Corpos que caem com física (ragdoll): onze partes presas por juntas, limite de 2, 4 ou 7 por vez conforme a qualidade; os demais usam a queda calculada. Opção para desligar
- [x] Gravações reais no lugar dos sons sintéticos de zumbis, passos (agora também em madeira), vidro, martelo, gerador, portão e fôlego curto
- [x] Música em três camadas que acompanha o perigo: silêncio, calma, tensão e perseguição; volume próprio
- [x] Poças de sangue deixam de ficar rosadas ao sol
- [x] Medidor em Pausa > Opções > **Medir desempenho**: 30 segundos, três qualidades, resultado para copiar e qualidade recomendada
- [x] Menos desenhos por quadro: sombra de prédio numa peça só, miudezas de porta e móvel só de perto, prédios distantes trocam antes na baixa e na média. Nos dois pontos medidos, o pior caso da média caiu de 400 para 263
- [~] Ainda passa dos 200 desenhos na média em ruas cheias, e dentro do hospital e na floresta
- [~] Luz e sombra fixas ("assadas") **não foram feitas**: exigem placa de vídeo, e o dia que passa mudaria a luz. Ficam a sombra de contato e as luzes de verdade
- [~] Animações seguem calculadas por código; bastão e pessoas não têm captura de movimento
- [ ] Medição em aparelhos reais: depende de alguém rodar o medidor num celular e mandar o resultado
- [~] Pacote da loja (AAB): a receita "Loja Android" está pronta, mas **o pacote ainda não foi montado**: falta aceitar a licença do Android SDK do Google
- [~] iPhone: receita criada em `export_presets.cfg`, **nunca testada**. Exige um Mac com Xcode e uma conta paga de desenvolvedor da Apple
- [x] Qualidade baixa, média e alta (feito no pacote visual)

## Pacote visual (0.2.3, pedido do usuário antes da Fase 3)
- [x] Texturas próprias com cor, relevo e brilho; cantos chanfrados; carros, ambulância, camas, portas e pátio remodelados
- [x] Tempestade no pátio do hospital: chuva forte, respingos, poças, neblina, relâmpago e trovão
- [x] Luz, céu nublado e acabamento de imagem (brilho das lâmpadas, cor, bordas, grão)
- [x] Opções: três qualidades, ajuste automático, brilho, e liga/desliga de cada efeito
- [x] Cômodos atrás de porta fechada não são desenhados
- [ ] Medir FPS em celular de verdade (aqui não há placa de vídeo)
- [ ] Baixar para 200 desenhos por quadro: na qualidade média, o corredor tem cerca de 235 e a entrada vista de longe passa de 300
- O clima ainda é fixo: chove sempre. Clima que muda e dia/noite continuam na Fase 5.

## Correção dos prédios ocos (0.5.3)

- [x] As paredes sólidas dos prédios barravam só por um lado: em cerca de 140 pontos, ao lado das lojas, dava para entrar no vão sem piso
- [x] Quem já estava preso no vão, até numa partida salva, volta sozinho para a calçada
- [x] Teste novo: forçar a parede ao lado de uma loja não atravessa

## Mundo aberto, interiores e efeitos (0.5.2, pedidos do usuário, aguarda aprovação)
- [x] Hospital e cidade são um mapa só: entra e sai a pé. Saiu a opção "Ir para a cidade"
- [x] Ao fechar o jogo, a partida continua no mesmo lugar, com hora, tempo, mochila e zumbis por perto
- [x] Fachadas, luz do dia, entardecer e noite refeitos; quartos aparecem pelas janelas de cima (são desenho, não se entra)
- [x] Árvores com volume, folhas e casca de fotos reais
- [x] Todo prédio com frente reta para a rua tem térreo com porta, móveis e saque: 927 entradas de 27 tipos, todas conferidas por script
- [ ] Um em cada dez prédios da área segue fechado: sem frente reta de 4,8 m, sem fundo ou na beira do mapa. Andares de cima não abrem
- [x] Vidro transparente nas vitrines; asfalto com brilho de polimento, piche, óleo e pedrinhas
- [x] Dez opções de efeito, todas ligadas: texturas PBR, luzes dinâmicas, sombras, névoa com volume, poeira, som espacial, tremor, campo de visão, borrão e acabamento de cinema (`testes/teste_efeitos.gd`)
- A névoa com volume é feita de véus: o modo gráfico leve não tem névoa volumétrica de verdade. Na qualidade baixa, véus, borrão e sombras ficam desligados mesmo com a opção ligada
- [ ] Medir FPS no celular. Na praça cheia de árvores: 197 mil triângulos na baixa, 202 mil na média, 346 mil na alta; até cerca de 425 desenhos por quadro, acima do orçamento

## Floresta dos zumbis (0.2.5, pedido do usuário)
Área à parte, aberta por Pausa > "Ir para a floresta". Fora da história. Na 0.2.4 havia dinossauros, retirados a pedido.
- [x] Estrada de lama, mata, tempestade, poças com reflexo, bruma e jipe com faróis e borrifo
- [x] Quatro aparências de zumbi; a principal vem da imagem enviada pelo usuário
- [x] Zumbi lento: vaga, vê, ouve passos, persegue, contorna árvores, ataca, pode morder; o jipe derruba
- [x] Soco, cano e faca machucam, atordoam, derrubam e matam
- [ ] O jipe daqui anda sozinho; o que se dirige é o 4x4 do mapa aberto
- [ ] Desempenho: na média, cerca de 330 desenhos e até 346 mil triângulos por quadro, acima do orçamento

## Mãos, pegada e texturas (0.2.6, pedido do usuário)
- [x] Mãos com peso: atrasam no giro, acompanham passos, corrida, respiração, frio e susto; recuam da parede
- [x] Gestos de pegar, comer, beber e enfaixar
- [x] Punho fechado e pegada calculados: dedos em volta do cabo, polegar por cima
- [x] A trava das armas ("golpes na Fase 3") saiu. Não existe sistema de níveis
- [x] 23 itens com modelo, textura e brilho de metal (`ferramentas/gerar_itens.py`)
- [x] Protagonista com trama de tecido, costuras, amassados, veias, sujeira e brilho de chuva
- [ ] Ícones dos itens na mochila: hoje a lista é só texto
- [ ] Item na mão ao comer ou beber: o gesto existe, o objeto não aparece

## Pegada do rifle e da 12 (0.4.1, pedido do usuário, com dois vídeos de referência)
- [x] A mão direita abraça a coronha, com os dedos por baixo e o polegar por cima; a esquerda cruza a madeira
- [x] Mirando, o olho fica colado na arma: as costas da caixa aparecem inteiras e a mão do gatilho sai da vista
- [x] Rifle: a arma sai do olho enquanto a mão puxa o ferrolho. 12: desce e deita para o lado no bombeio
- [x] Costas da caixa da 12 modeladas: tampa, ferrolho redondo, trilhos e trava
- [ ] Recarga do rifle com lâmina de cinco balas, como no vídeo: hoje entra uma bala por vez

## Pistola no quarto e sons reais (0.4.2, pedido do usuário)
- [x] Pistola no criado-mudo ao lado da cama; munição em outro criado-mudo, do outro lado
- [x] Porta, gaveta, armário, geladeira, caixa e fechadura com gravações reais CC0: abrir e fechar separados, por material, com versões que se alternam
- [x] A batida gravada cai no instante em que a porta ou a gaveta encosta; agachado, a porta fecha devagar e baixo
- [ ] Ouvir no celular: a escolha foi pelo gráfico do som, sem escutar
- [x] Passos, zumbis, gerador e portão: gravações reais na Fase 9

## Pendência urgente
- [ ] Confirmar que o APK 0.2.2 ou 0.2.3 instala no celular do usuário (a 0.2.1 foi recusada; causa não confirmada)

## Riscos conhecidos

1. **Visual realista depende de modelos prontos.** Código não substitui um personagem bem feito e animado. Veja `ASSETS_NEEDED.md`.
2. **FPS só se mede em celular de verdade.** O ambiente de desenvolvimento não tem placa de vídeo; os testes automáticos provam que funciona, não que está rápido.
3. **O escopo é grande.** Se uma fase ficar pesada demais, ela será dividida em partes menores, com aviso.

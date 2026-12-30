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
- [~] Mirar: aproxima a câmera e levanta as mãos. Mira pela arma chega na Fase 4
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
- [~] Primeira arma: a faca e o cano podem ser pegos, mas os golpes chegam na Fase 3
- [~] Mordida: funciona por inteiro, mas só o menu de testes provoca. Quem morde chega na Fase 3
- [~] Se esconder e fugir: o hospital ainda não tem inimigos (Fase 3)
- [~] Gravações: aparecem como texto com chiado de fita. Não há vozes gravadas
- [~] Calor e mochila militar: existem, mas nada no hospital usa ainda (Fase 5)
- [~] Desempenho: ainda não medido em celular. O corredor passa muito do orçamento (cerca de 490 desenhos por quadro, para um limite de 200) e a garagem passa um pouco (214). O protagonista tem 45 mil triângulos de perto, acima dos 15 mil planejados; de longe a Godot usa versões mais leves
- [~] Costas e lados do protagonista foram completados por cálculo, porque a imagem só mostra a frente
- [~] Móveis, itens e sons são provisórios (veja `ASSETS_NEEDED.md`)

## Fase 3: zumbis, som, furtividade e combate
- [ ] Sistema de barulho e passos conforme o piso
- [ ] Visão, audição e cheiro; seis estados de comportamento
- [ ] Navegação nos cenários
- [ ] Cinco tipos de zumbi em `.tres`
- [ ] Dano por parte do corpo, agarrão, esconderijos
- [ ] Corpo a corpo com cano e faca
- [ ] Reaproveitamento (pooling) e limite de 25 zumbis
- [ ] Assistência de mira opcional

## Fase 4: armas, melhorias, bancada e traje
- [ ] Armas de fogo, munição, recuo, recarga, emperrar
- [ ] Taco, machado, facão, arremessáveis
- [ ] Mira pela arma em primeira pessoa
- [ ] Seis tipos de peça, durabilidade e conserto
- [ ] Bancada e fabricação
- [ ] Traje por partes, visível no personagem

## Fase 5: mundo aberto, blocos, dia/noite e clima
- [ ] Mapa de 1 km² com os dez locais
- [ ] Carregamento por blocos de 64 m
- [ ] Interiores exploráveis e itens por local
- [ ] Dia e noite, chuva, neblina, tempestade
- [ ] Hordas migrando; IA distante simplificada
- [ ] Eventos aleatórios que não dependem de humanos

## Fase 6: veículos
- [ ] Cinco veículos com estado por peça
- [ ] Chave, ligação direta, gasolina, bateria, pneus
- [ ] Direção, dano, consumo, atropelamento
- [ ] Porta-malas e melhorias
- [ ] Buzina, alarme, rádio, farol e motor como distração
- [ ] As duas câmeras e controles de toque ao dirigir

## Fase 7: humanos
- [ ] Saqueadores com cobertura, flanco, fuga e rendição
- [ ] Sobreviventes, neutros e emboscadas com pistas
- [ ] Reputação, diálogos, trocas e missões
- [ ] Luta entre humanos e zumbis
- [ ] Eventos de tiroteio e pedido de socorro

## Fase 8: abrigo, salvamento, menus e dificuldades
- [ ] Barricadas, cama, baú, bancada, coletor de água
- [ ] Salvamento automático e manual
- [ ] Menu inicial, novo jogo, continuar
- [ ] Quatro dificuldades

## Fase 9: visual, áudio, otimização e APK final
- [ ] Modelos, texturas e animações definitivos; ragdoll
- [ ] Luz assada, sujeira, sangue (com opção de desligar)
- [ ] Áudio 3D completo e música que reage ao perigo
- [ ] LOD, occlusion culling, MultiMesh, texturas comprimidas
- [x] Qualidade baixa, média e alta (feito no pacote visual)
- [ ] Medição de FPS em aparelhos reais
- [ ] APK/AAB assinado para publicação; preparação para iOS

## Pacote visual (0.2.3, pedido do usuário antes da Fase 3)
- [x] Texturas próprias com cor, relevo e brilho; cantos chanfrados; carros, ambulância, camas, portas e pátio remodelados
- [x] Tempestade no pátio do hospital: chuva forte, respingos, poças, neblina, relâmpago e trovão
- [x] Luz, céu nublado e acabamento de imagem (brilho das lâmpadas, cor, bordas, grão)
- [x] Opções: três qualidades, ajuste automático, brilho, e liga/desliga de cada efeito
- [x] Cômodos atrás de porta fechada não são desenhados
- [ ] Medir FPS em celular de verdade (aqui não há placa de vídeo)
- [ ] Baixar para 200 desenhos por quadro: na qualidade média, o corredor tem cerca de 235 e a entrada vista de longe passa de 300
- O clima ainda é fixo: chove sempre. Clima que muda e dia/noite continuam na Fase 5.

## Floresta dos dinossauros (0.2.4, pedido do usuário)
Área à parte, aberta por Pausa > "Ir para a floresta". Fora da história e da Fase 3.
- [x] Modelos glTF livres: T-rex, raptor e jipe velho, separados em peças com cor própria
- [x] Fotos do Poly Haven: casca, folhas, lama, plantas e pedras; escamas miúdas na pele
- [x] Tinta brilhante, pele molhada e poças que refletem a cena (qualidade média e alta)
- [x] Céu de tempestade, faróis com facho, bruma entre as árvores
- [x] Chuva inclinada, respingos e borrifo atrás das rodas
- [ ] Dinossauros andando e atacando: hoje são cenário, só respiram, mexem a cauda e viram a cabeça
- [ ] Dirigir o jipe (Fase 6): hoje ele anda sozinho
- [ ] Desempenho: na média, 310 a 370 desenhos e até 355 mil triângulos por quadro; na baixa, cerca de 150 e 90 mil

## Pendência urgente
- [ ] Confirmar que o APK 0.2.2 ou 0.2.3 instala no celular do usuário (a 0.2.1 foi recusada; causa não confirmada)

## Riscos conhecidos

1. **Visual realista depende de modelos prontos.** Código não substitui um personagem bem feito e animado. Veja `ASSETS_NEEDED.md`.
2. **FPS só se mede em celular de verdade.** O ambiente de desenvolvimento não tem placa de vídeo; os testes automáticos provam que funciona, não que está rápido.
3. **O escopo é grande.** Se uma fase ficar pesada demais, ela será dividida em partes menores, com aviso.

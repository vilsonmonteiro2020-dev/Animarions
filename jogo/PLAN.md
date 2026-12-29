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
- [~] Personagem e mãos são provisórios, feitos de formas simples (veja `ASSETS_NEEDED.md`)

## Fase 2: hospital, interação, inventário e sobrevivência
- [ ] Planta do hospital com as oito áreas
- [ ] Abertura em primeira pessoa (visão embaçada, som abafado, luz piscando)
- [ ] Sistema de interação: portas, gavetas, armários, interruptores
- [ ] Itens em `.tres`; inventário por peso; mochilas
- [ ] Vida, fome, sede, stamina, sono, temperatura, infecção
- [ ] Sangramento, fratura e mordida, com tratamentos
- [ ] Comida que estraga, água suja ou limpa
- [ ] Movimento fraco no começo, que melhora com o tratamento
- [ ] Bilhetes, prontuários e gravações
- [ ] Objetivos: remédios, comida, gerador, escapar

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
- [ ] Qualidade baixa, média e alta
- [ ] Medição de FPS em aparelhos reais
- [ ] APK/AAB assinado para publicação; preparação para iOS

## Riscos conhecidos

1. **Visual realista depende de modelos prontos.** Código não substitui um personagem bem feito e animado. Veja `ASSETS_NEEDED.md`.
2. **FPS só se mede em celular de verdade.** O ambiente de desenvolvimento não tem placa de vídeo; os testes automáticos provam que funciona, não que está rápido.
3. **O escopo é grande.** Se uma fase ficar pesada demais, ela será dividida em partes menores, com aviso.

# Como surgiram os carros — EP.1 (tipografia cinética)

**Formato:** 9:16 (1080x1920), ~67 s, 30 fps · mesmo estilo de `sem-editor-diretor`; voz pt-BR-ThalitaMultilingualNeural (troque com VOZ=... python3 tts.py)
**Extra:** régua de anos no topo (1769 → 1886 → 1888 → 1900 → 1913 → HOJE) que avança a cada cena
**CTA:** Comenta "CARRO" que eu faço a parte dois.

## Narração
> Diz a lenda que o primeiro carro da história bateu num muro.
> Foi em 1769, na França. Um trator a vapor do Nicolas Cugnot, feito pra puxar canhão.
> Andava a uns quatro quilômetros por hora. Do jeito que você anda a pé.
> Mais de cem anos depois, em 1886, o alemão Karl Benz patenteou o primeiro carro a gasolina.
> Três rodas. Menos de um cavalo de potência.
> E ninguém queria. Até que a esposa dele, Bertha, pegou o carro sem avisar, em 1888,
> e dirigiu mais de cem quilômetros com os filhos. Comprou combustível na farmácia.
> Agora o plot twist: por volta de 1900, um em cada três carros nos Estados Unidos era elétrico.
> Mas aí veio Henry Ford. Em 1913, a linha de montagem fez o Modelo T ficar pronto em uma hora e meia, e não mais em doze.
> O preço despencou, e o carro deixou de ser coisa de rico.
> Hoje são mais de um bilhão rodando por aí. E tudo começou com um trator a vapor batendo num muro.
> Comenta CARRO, que eu faço a parte dois.

## Fatos usados
- 1769: *fardier à vapeur* de Nicolas-Joseph Cugnot, feito para o exército francês puxar artilharia; ~2–4 km/h. A batida no muro é contada como lenda.
- 1886: patente DRP 37435 do Benz Patent-Motorwagen — 3 rodas, motor a gasolina de menos de 1 cv.
- 1888: Bertha Benz dirige de Mannheim a Pforzheim (~104–106 km) com os dois filhos; compra ligroína numa farmácia em Wiesloch.
- ~1900: nos EUA, cerca de um terço dos carros eram elétricos (o resto, a vapor e a gasolina).
- 1913: linha de montagem móvel da Ford reduz a montagem do Model T de ~12 h para ~1h30.
- Hoje: mais de 1 bilhão de veículos em circulação.

## Cenas
| Cena | O que aparece |
|---|---|
| hook | trator a vapor soltando fumaça vai até um muro de tijolos e bate (rachadura, cacos, tremida) |
| cugnot | "1769" + selo FRANÇA, trator a vapor andando com canhão engatado |
| lento | velocímetro sobe e cai pra **4 KM/H**, bonequinho andando "= você a pé" |
| benz | "+100 ANOS DEPOIS", ano rolando 1769→1886, KARL BENZ, folha de patente, carimbo GASOLINA |
| specs | Motorwagen de perfil, "3 RODAS" com diagrama visto de cima, "MENOS DE 1 CAVALO" |
| ninguem / bertha | "E NINGUÉM QUERIA." com gráfico de vendas zerado → BERTHA BENZ, carimbo SEM AVISAR, carro saindo |
| viagem | mapa Mannheim → Pforzheim desenhando a rota, contador +100 KM, cruz da farmácia em Wiesloch |
| twist | PLOT TWIST, três carrinhos, o primeiro fica vermelho com um raio: "1 EM CADA 3 ERA ELÉTRICO" |
| ford / linha | HENRY FORD → esteira com vários Modelos T passando, 1h30 × 12h riscado |
| preco | gráfico de preço despencando, "COISA DE RICO" riscado |
| bilhao / muro | contador até +1.000.000.000, grade de carrinhos → volta ao trator batendo no muro |
| cta | Comenta "CARRO", campo de comentário com coração |

## Como gerar
```
cd gerador/carros        # usa gerador/cinetico/kit.py e as fontes de gerador/cinetico/fonts
SSL_CERT_FILE=/root/.ccr/ca-bundle.crt python3 tts.py
python3 audio.py
python3 render.py mudo.mp4
ffmpeg -i mudo.mp4 -i audio/mix.wav -c:v copy -c:a aac -shortest ../../videos/como-surgiram-os-carros.mp4
```

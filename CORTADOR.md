# Cortador de Filmes

Pega um filme longo e gera vídeos curtos verticais (1080x1920) para TikTok, Reels e Shorts,
escolhendo os trechos que prendem a pessoa até o fim e puxam comentários.

## O que ele faz em cada corte

| Recurso | Para quê |
|---|---|
| **Escolha automática dos trechos** | Mede volume do áudio, picos súbitos (gritos, tiros), ritmo de cortes de cena e as falas (palavras fortes como *mentiu, segredo, corre, arma*, perguntas e exclamações). |
| **Nota de gancho** | Os primeiros 3 s precisam começar fortes, já com fala e sem silêncio. |
| **Nota de final** | Prefere terminar com a tensão subindo ou com uma pergunta no ar, antes da resolução, pra pessoa querer a parte 2. |
| **Abertura "momentos antes..."** | O vídeo abre com o momento mais forte do próprio corte e depois volta ao começo. |
| **Título-gancho na tela** | Texto curto no topo nos primeiros segundos. |
| **Legenda palavra por palavra** | A palavra falada fica em amarelo e as palavras fortes em vermelho. |
| **Barra de progresso** | Mostra que o vídeo é curto e ajuda a pessoa a ficar até o fim. |
| **Tela final** | "COMENTA AQUI:" + pergunta que divide opiniões + "PARTE 2 NO PERFIL". |
| **Relatório** | `relatorio.md` e `cortes.json` com legenda do post, hashtags e pergunta para fixar nos comentários. |

## Instalar

Precisa de Python 3.9+ e [ffmpeg](https://ffmpeg.org/download.html) no PATH.

```bash
pip install -r requirements.txt
pip install faster-whisper   # opcional: para filmes sem .srt
pip install anthropic        # opcional: para usar o Claude (--ia)
```

## Usar pelo navegador

```bash
python app.py
```

Abra http://localhost:8000, arraste o filme (e o `.srt`, se tiver) e clique em **Gerar cortes**.
Os vídeos aparecem na própria página com botões de baixar e copiar a legenda.

## Usar pelo terminal

```bash
# Melhor resultado: com o arquivo de legenda do filme
python cortar.py filme.mp4 --legendas filme.srt --filme "Nome do Filme"

# Sem legenda: transcreve automaticamente
python cortar.py filme.mp4 --transcrever --idioma pt

# 8 cortes de 40 a 75 s, com o filme maior na tela
python cortar.py filme.mp4 --legendas filme.srt --qtd 8 --min 40 --max 75 --zoom 1.3

# Com o Claude escolhendo os cortes e escrevendo título/pergunta/legenda
ant auth login   # ou defina ANTHROPIC_API_KEY
python cortar.py filme.mp4 --legendas filme.srt --ia
```

Os arquivos saem em `cortes/`: `corte_01.mp4`, `corte_02.mp4`... mais `relatorio.md` e `cortes.json`.
Use `--so-analisar` para ver só o relatório, sem renderizar, e `python cortar.py -h` para ver todas as opções.

## Dicas para engajar

- Poste na ordem (Parte 1 primeiro): cada vídeo termina chamando o próximo.
- Fixe nos comentários a pergunta do relatório e responda os primeiros comentários logo na primeira hora.
- Com o `.srt` a análise fica bem melhor do que só com o áudio, porque ela entende as falas.

## Direitos autorais

Publicar trechos de filmes pode infringir direitos autorais e levar à remoção dos vídeos ou ao bloqueio
da conta. Use com filmes que você tem direito de publicar (domínio público, licenciados ou próprios).

## Arquivos

- `cortar.py` — linha de comando
- `app.py` — interface web
- `cortador/midia.py` — leitura do vídeo, volume e cortes de cena (ffmpeg)
- `cortador/transcricao.py` — leitura de `.srt` e transcrição com faster-whisper
- `cortador/ganchos.py` — notas de gancho, retenção e final; escolha dos trechos; títulos e perguntas
- `cortador/ia.py` — análise opcional com o Claude
- `cortador/render.py` — montagem do vídeo vertical
- `cortador/pipeline.py` — junta tudo

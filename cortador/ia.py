"""Análise opcional com Claude: relê as falas dos melhores candidatos, escolhe os de maior potencial
de engajamento, ajusta início/fim para terminar no suspense e escreve título, pergunta e legenda.

Precisa de: pip install anthropic   e   ant auth login (ou a variável ANTHROPIC_API_KEY).
"""
import json

MODELO = 'claude-opus-5-5'

ESQUEMA = {
    'type': 'object',
    'properties': {
        'cortes': {
            'type': 'array',
            'items': {
                'type': 'object',
                'properties': {
                    'id': {'type': 'integer'},
                    'nota_engajamento': {'type': 'number', 'description': '0 a 10'},
                    'motivo': {'type': 'string'},
                    'inicio': {'type': 'number', 'description': 'segundos no filme'},
                    'fim': {'type': 'number', 'description': 'segundos no filme'},
                    'titulo': {'type': 'string', 'description': 'texto-gancho na tela, até 60 caracteres'},
                    'pergunta': {'type': 'string', 'description': 'pergunta polêmica para os comentários'},
                    'legenda': {'type': 'string', 'description': 'legenda do post'},
                    'hashtags': {'type': 'string'},
                },
                'required': ['id', 'nota_engajamento', 'motivo', 'inicio', 'fim', 'titulo', 'pergunta',
                             'legenda', 'hashtags'],
                'additionalProperties': False,
            },
        },
    },
    'required': ['cortes'],
    'additionalProperties': False,
}

INSTRUCOES = """Você é editor de cortes de filmes para TikTok, Reels e Shorts em português do Brasil.
Recebe trechos candidatos de um filme (com as falas e o tempo de cada uma) e escolhe os que vão
prender a pessoa até o último segundo e gerar comentários.

Critérios:
- Gancho: os primeiros 3 segundos precisam criar uma pergunta na cabeça de quem assiste
  (conflito, ameaça, revelação, frase forte). Comece direto na ação, nunca em diálogo morno.
- Retenção: o trecho precisa fazer sentido sozinho, sem conhecer o filme.
- Final: corte no auge da tensão, ANTES da resolução, para a pessoa querer a parte 2.
- Comentários: prefira cenas que dividem opiniões (quem está certo, você perdoaria, o que faria).

Para cada candidato escolhido, você pode mover o início e o fim (em segundos do filme), mas
apenas dentro dos limites do candidato, sem cortar uma fala no meio. Mantenha a duração pedida.
O título vai escrito na tela nos primeiros segundos: curto, curioso, sem dar spoiler, sem emoji.
Não invente acontecimentos que não estão nas falas."""


def _fmt(t):
    return f'{int(t // 60)}:{t % 60:04.1f}'


def refinar(candidatos, falas_de, qtd, dmin, dmax, filme=''):
    """candidatos: lista com inicio/fim/notas. falas_de(ini, fim) -> falas do trecho.
    Retorna lista de dicts do esquema, já limitados aos candidatos."""
    import anthropic

    blocos = []
    for i, c in enumerate(candidatos):
        linhas = '\n'.join(f"  [{f['inicio']:.1f}s] {f['texto']}" for f in falas_de(c['inicio'], c['fim']))
        blocos.append(f"### Candidato {i}  ({c['inicio']:.1f}s a {c['fim']:.1f}s, "
                      f"{_fmt(c['inicio'])} a {_fmt(c['fim'])}; nota automática {c['notas']['total']:.2f})\n"
                      f"{linhas or '  (sem falas: cena de ação/música)'}")
    pedido = (f"Filme: {filme or 'não informado'}\nEscolha os {qtd} melhores cortes, com duração entre "
              f"{dmin:.0f} e {dmax:.0f} segundos, do maior para o menor potencial.\n\n" + '\n\n'.join(blocos))

    client = anthropic.Anthropic()
    resp = client.beta.messages.create(
        model=MODELO,
        max_tokens=16000,
        betas=['server-side-fallback-2026-07-01'],
        fallbacks='default',
        output_config={'effort': 'medium', 'format': {'type': 'json_schema', 'schema': ESQUEMA}},
        system=INSTRUCOES,
        messages=[{'role': 'user', 'content': pedido}],
    )
    if resp.stop_reason == 'refusal':
        raise RuntimeError('O Claude recusou analisar este conteúdo.')
    if resp.stop_reason == 'max_tokens':
        raise RuntimeError('A resposta do Claude foi cortada (max_tokens).')
    texto = next(b.text for b in resp.content if b.type == 'text')
    out = []
    for r in json.loads(texto)['cortes']:
        if not 0 <= r['id'] < len(candidatos):
            continue
        c = candidatos[r['id']]
        r['inicio'] = min(max(r['inicio'], c['inicio'] - 2), c['fim'] - dmin)
        r['fim'] = max(min(r['fim'], c['fim'] + 2), r['inicio'] + dmin)
        out.append(r)
    return out[:qtd]

"""Junta a exportação "Navegador" em um único HTML que abre sem internet.

Uso: python3 ferramentas/montar_html.py saida/web/index.html saida/jogo.html
Com um terceiro argumento, também cria uma pasta pronta para publicar em um
site, com o pacote do jogo comprimido e dividido em partes de até 20 MB.
"""
import re
import base64
import gzip
import json
import pathlib
import sys

# Muda a cada versão: a página antiga continua abrindo até a nova ficar completa.
MARCA = re.search(r'config/version="([^"]+)"', (pathlib.Path(__file__).resolve().parent.parent / "project.godot").read_text())[1]

PARTE = 20_000_000


def main():
    if len(sys.argv) not in (3, 4):
        raise SystemExit(__doc__)
    origem = pathlib.Path(sys.argv[1])
    base = origem.with_suffix("")
    html = origem.read_text("utf-8")

    def ler(sufixo):
        return pathlib.Path(str(base) + sufixo)

    def dado(nome, conteudo):
        if "</script" in conteudo.lower():
            raise SystemExit(f"{nome} contém </script e quebraria a página.")
        return f'<script type="text/plain" id="{nome}">{conteudo}</script>\n'

    def compacto(sufixo):
        return base64.b64encode(gzip.compress(ler(sufixo).read_bytes(), 9, mtime=0)).decode()

    dados = dado("d-wasm", compacto(".wasm")) + dado("d-pck", compacto(".pck"))
    motor = ler(".js").read_text("utf-8")
    if "</script" in motor.lower():
        raise SystemExit("O motor contém </script e quebraria a página.")
    chamada = f'<script src="{base.name}.js"></script>'
    for trecho in ("<!--DADOS-->", chamada):
        if html.count(trecho) != 1:
            raise SystemExit(f"Trecho esperado não encontrado: {trecho}")
    html = html.replace(chamada, "<script>" + motor + "</script>").replace("<!--DADOS-->", dados)
    destino = pathlib.Path(sys.argv[2])
    destino.write_text(html, "utf-8")
    print(f"{destino}: {destino.stat().st_size / 1e6:.1f} MB")

    if len(sys.argv) == 4:
        publicar(origem, pathlib.Path(sys.argv[3]))


def publicar(origem, pasta):
    pasta.mkdir(parents=True, exist_ok=True)
    base = origem.with_suffix("")
    for sufixo in (".js", ".audio.worklet.js", ".audio.position.worklet.js"):
        (pasta / (base.name + sufixo)).write_bytes(pathlib.Path(str(base) + sufixo).read_bytes())
    # O motor também vai comprimido: são uns 24 MB a menos para baixar.
    motor = f"motor-{MARCA}.bin"
    (pasta / motor).write_bytes(gzip.compress(pathlib.Path(str(base) + ".wasm").read_bytes(), 9, mtime=0))
    pacote = gzip.compress(pathlib.Path(str(base) + ".pck").read_bytes(), 9, mtime=0)
    partes = []
    for i in range(0, len(pacote), PARTE):
        partes.append(f"dados-{MARCA}-{len(partes) + 1}.bin")
        (pasta / partes[-1]).write_bytes(pacote[i:i + PARTE])
    html = origem.read_text("utf-8")
    (pasta / "index.html").write_text(
        html.replace("<!--DADOS-->", f"<script>window.PARTES = {json.dumps(partes)}; window.MOTOR = {json.dumps(motor)};</script>"), "utf-8")
    print("Pasta para publicar:", pasta)


if __name__ == "__main__":
    main()

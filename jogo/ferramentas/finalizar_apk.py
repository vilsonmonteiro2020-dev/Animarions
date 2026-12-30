"""Corrige o manifesto do APK exportado pelo Godot, alinha, assina e confere.

Uso:
  CHAVE_APK=/caminho/chave.p12 SENHA_APK=... \
      python3 ferramentas/finalizar_apk.py entrada.apk saida.apk

A chave de assinatura é secreta: fica FORA do repositório.
"""
import os
import struct
import subprocess
import sys
import tempfile
import zipfile

NENHUM = 0xFFFFFFFF
TEXTO, BOOLEANO = 0x03, 0x12


def ler_textos(d, o):
    tam, n, estilos, marcas, inicio = struct.unpack("<IIIII", d[o + 4:o + 24])
    if marcas & 0x100 or estilos:
        raise SystemExit("Formato de manifesto inesperado (UTF-8 ou estilos).")
    textos = []
    for x in struct.unpack(f"<{n}I", d[o + 28:o + 28 + 4 * n]):
        p = o + inicio + x
        c = struct.unpack("<H", d[p:p + 2])[0]
        if c & 0x8000:
            raise SystemExit("Texto longo demais no manifesto.")
        textos.append(d[p + 2:p + 2 + 2 * c].decode("utf-16le"))
    return textos, tam


def gravar_textos(textos):
    posicoes, dados = [], b""
    for t in textos:
        posicoes.append(len(dados))
        b = t.encode("utf-16le")
        dados += struct.pack("<H", len(b) // 2) + b + b"\0\0"
    dados += b"\0" * (-len(dados) % 4)
    inicio = 28 + 4 * len(textos)
    return struct.pack("<HHIIIIII", 1, 28, inicio + len(dados), len(textos), 0, 0, inicio, 0) \
        + struct.pack(f"<{len(textos)}I", *posicoes) + dados


def percorrer(d):
    """Devolve os textos e, por elemento, {atributo: (posição, tipo, valor)}."""
    textos, tam = ler_textos(d, 8)
    o, elementos = 8 + tam, []
    while o < len(d):
        tipo, _, t = struct.unpack("<HHI", d[o:o + 8])
        if tipo == 0x102:
            nome, ini, passo, qtd = struct.unpack("<IHHH", d[o + 20:o + 30])
            at = {}
            for k in range(qtd):
                q = o + 16 + ini + k * passo
                chave, _, _, _, ty, v = struct.unpack("<IIHBBI", d[q + 4:q + 20])
                at[textos[chave]] = (q, ty, v)
            elementos.append((textos[nome], at))
        o += t
    return textos, tam, elementos


def corrigir(d):
    textos, tam, elementos = percorrer(d)
    d = bytearray(d)
    pacote = next(textos[a["package"][2]] for n, a in elementos if n == "manifest")
    for nome, at in elementos:
        if "required" in at and at["required"][1] == TEXTO:
            q, _, v = at["required"]
            certo = NENHUM if textos[v] == "true" else 0
            d[q + 8:q + 20] = struct.pack("<IHBBI", NENHUM, 8, 0, BOOLEANO, certo)
        if nome == "provider" and textos[at["name"][2]] == "androidx.startup.InitializationProvider":
            q = at["authorities"][0]
            textos.append(pacote + ".androidx-startup")
            i = len(textos) - 1
            d[q + 8:q + 20] = struct.pack("<IHBBI", i, 8, 0, TEXTO, i)
    corpo = gravar_textos(textos) + bytes(d[8 + tam:])
    return struct.pack("<HHI", 3, 8, 8 + len(corpo)) + corpo


def conferir(apk):
    with zipfile.ZipFile(apk) as z:
        if z.testzip():
            raise SystemExit("ERRO: arquivo compactado com defeito.")
        textos, _, elementos = percorrer(z.read("AndroidManifest.xml"))
        if z.getinfo("resources.arsc").compress_type != zipfile.ZIP_STORED:
            raise SystemExit("ERRO: resources.arsc não pode estar comprimido.")
    enderecos = [textos[a["authorities"][2]] for n, a in elementos if n == "provider"]
    if len(set(enderecos)) != len(enderecos):
        raise SystemExit("ERRO: dois provedores com o mesmo endereço.")
    for n, a in elementos:
        if "required" in a and a["required"][1] != BOOLEANO:
            raise SystemExit("ERRO: 'required' não é verdadeiro/falso.")
        if n == "application" and a.get("debuggable", (0, 0, 0))[2]:
            raise SystemExit("ERRO: o APK está em modo de depuração.")


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    entrada, saida = sys.argv[1:]
    chave = os.environ["CHAVE_APK"]
    os.environ["SENHA_APK"]  # falha cedo se faltar
    with tempfile.TemporaryDirectory() as pasta:
        solto = os.path.join(pasta, "solto.apk")
        with zipfile.ZipFile(entrada) as a, zipfile.ZipFile(solto, "w") as b:
            for item in a.infolist():
                if item.filename.startswith("META-INF/") and \
                        item.filename.endswith((".SF", ".RSA", "MANIFEST.MF")):
                    continue
                dados = a.read(item)
                if item.filename == "AndroidManifest.xml":
                    dados = corrigir(dados)
                novo = zipfile.ZipInfo(item.filename, (2020, 1, 1, 0, 0, 0))
                novo.compress_type = item.compress_type
                b.writestr(novo, dados)
        subprocess.run(["zipalign", "-f", "4", solto, saida], check=True)
    subprocess.run(["apksigner", "sign", "--ks", chave, "--ks-pass", "env:SENHA_APK",
                    "--min-sdk-version", "24", "--v1-signing-enabled", "true",
                    "--v2-signing-enabled", "true", "--v3-signing-enabled", "true",
                    "--v4-signing-enabled", "false", saida], check=True)
    subprocess.run(["zipalign", "-c", "4", saida], check=True)
    subprocess.run(["apksigner", "verify", "--min-sdk-version", "24", saida], check=True)
    conferir(saida)
    print("APK pronto e conferido:", saida)


if __name__ == "__main__":
    main()

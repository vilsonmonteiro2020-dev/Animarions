class_name DadosMovel
extends Resource
## Uma coisa que se monta no abrigo. Cada uma é um .tres em abrigo/moveis/.
##
## Textos: MOVEL_<ID> e MOVEL_<ID>_DESC. Imagem: abrigo/icones/<id>.png.

enum Tipo { TABUAS, CAMA, BAU, BANCADA, COLETOR }

@export var id: StringName
@export var tipo: Tipo = Tipo.CAMA
@export var custo: Array[ItemQuantidade] = []
## Largura, altura e fundura, em metros.
@export var tamanho: Vector3 = Vector3.ONE
## Só debaixo de um telhado; o coletor de chuva é o contrário.
@export var debaixo_de_teto: bool = true
## Ordem na lista.
@export var ordem: int = 0
@export_group("Tábuas")
## Pancadas que cada camada aguenta, e quantas camadas cabem.
@export var resistencia: int = 30
@export var camadas: int = 3
@export_group("Coletor")
## Garrafas de água que cabem, e quantas enchem por hora de chuva forte.
@export var cabem: float = 8.0
@export var por_hora: float = 2.5


func nome() -> StringName:
	return "MOVEL_" + String(id).to_upper()


func descricao() -> StringName:
	return "MOVEL_%s_DESC" % String(id).to_upper()


func icone() -> Texture2D:
	var caminho: String = "res://abrigo/icones/%s.png" % id
	return load(caminho) as Texture2D if ResourceLoader.exists(caminho) else null

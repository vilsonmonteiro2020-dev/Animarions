class_name Horda
extends Node3D
## Espalha zumbis pelos lugares marcados. A qualidade gráfica limita quantos existem.

const CENA: PackedScene = preload("res://zumbis/zumbi.tscn")
const LIMITE: Array[int] = [7, 11, 14]

@export var lugares: Array[Vector2] = []

var zumbis: Array[Zumbi] = []


func montar(terreno: Terreno, jogador: Jogador, jipe: Jipe) -> void:
	for indice: int in lugares.size():
		var zumbi: Zumbi = CENA.instantiate()
		zumbi.aparencia = Zumbi.APARENCIAS[indice % Zumbi.APARENCIAS.size()]
		zumbi.jogador = jogador
		zumbi.jipe = jipe
		zumbi.position = Vector3(lugares[indice].x, terreno.altura(lugares[indice]) + 0.05, lugares[indice].y)
		zumbi.rotation.y = randf() * TAU
		add_child(zumbi)
		zumbis.append(zumbi)
	Configuracoes.mudou.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	var limite: int = LIMITE[clampi(Configuracoes.obter_int(&"qualidade"), 0, LIMITE.size() - 1)]
	for indice: int in zumbis.size():
		var ligado: bool = indice < limite
		zumbis[indice].visible = ligado
		zumbis[indice].process_mode = Node.PROCESS_MODE_INHERIT if ligado else Node.PROCESS_MODE_DISABLED

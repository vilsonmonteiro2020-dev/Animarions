class_name IndicadoresCorpo
extends Control
## Fileira discreta de símbolos: cada um só aparece quando precisa de atenção.

const RAIO: float = 19.0
const ESPACO: float = 48.0
const COR_NORMAL: Color = Color(0.92, 0.92, 0.88)
const COR_ALERTA: Color = Color(0.95, 0.68, 0.22)
const COR_CRITICO: Color = Color(0.95, 0.24, 0.18)
const PASTA: String = "res://interface/icones/corpo_%s.svg"

var corpo: Sobrevivencia
var _icones: Dictionary[StringName, Texture2D] = {}


func _process(_delta: float) -> void:
	queue_redraw()


## Lista do que mostrar agora: nome do ícone, quanto do anel, cor.
func visiveis() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if corpo.vida < 95.0:
		_somar(lista, &"vida", corpo.vida)
	if corpo.stamina < corpo.stamina_maxima() - 1.0:
		lista.append({&"nome": &"stamina", &"parte": corpo.stamina / 100.0, &"cor": COR_NORMAL})
	if corpo.fome < 40.0:
		_somar(lista, &"fome", corpo.fome)
	if corpo.sede < 40.0:
		_somar(lista, &"sede", corpo.sede)
	if corpo.sono < 35.0:
		_somar(lista, &"sono", corpo.sono)
	if corpo.temperatura < Sobrevivencia.FRIO:
		lista.append({&"nome": &"frio", &"parte": 1.0, &"cor": COR_ALERTA})
	elif corpo.temperatura > Sobrevivencia.CALOR:
		lista.append({&"nome": &"calor", &"parte": 1.0, &"cor": COR_ALERTA})
	if corpo.sangrando:
		lista.append({&"nome": &"sangue", &"parte": 1.0, &"cor": COR_CRITICO})
	if corpo.fratura:
		lista.append({&"nome": &"fratura", &"parte": 1.0,
			&"cor": COR_ALERTA if corpo.fratura_imobilizada else COR_CRITICO})
	if corpo.infectado:
		lista.append({&"nome": &"infeccao", &"parte": corpo.infeccao / 100.0, &"cor": COR_CRITICO})
	if corpo.minutos_doente > 0.0:
		lista.append({&"nome": &"doente", &"parte": 1.0, &"cor": COR_ALERTA})
	return lista


func _somar(lista: Array[Dictionary], nome: StringName, valor: float) -> void:
	var cor: Color = COR_NORMAL
	if valor < Sobrevivencia.LIMITE_CRITICO:
		cor = COR_CRITICO
	elif valor < 35.0:
		cor = COR_ALERTA
	lista.append({&"nome": nome, &"parte": valor / 100.0, &"cor": cor})


func _draw() -> void:
	var lista: Array[Dictionary] = visiveis()
	var x: float = size.x * 0.5 - (lista.size() - 1) * ESPACO * 0.5
	for dado: Dictionary in lista:
		var centro: Vector2 = Vector2(x, size.y - RAIO - 10.0)
		var cor: Color = dado[&"cor"]
		var nome: StringName = dado[&"nome"]
		draw_circle(centro, RAIO, Color(0.03, 0.035, 0.035, 0.6), true, -1.0, true)
		draw_arc(centro, RAIO, 0.0, TAU, 32, Color(cor, 0.22), 3.0, true)
		draw_arc(centro, RAIO, -PI * 0.5, -PI * 0.5 + TAU * (dado[&"parte"] as float), 32, cor, 3.0, true)
		if not _icones.has(nome):
			_icones[nome] = load(PASTA % nome)
		draw_texture_rect(_icones[nome], Rect2(centro - Vector2.ONE * 11.0, Vector2.ONE * 22.0), false, cor)
		x += ESPACO

extends Node
## O que passa de um lugar para o outro: mochila, corpo, papéis e hora. Autoload "Partida".
##
## Fica só na memória. Gravar no aparelho é da Fase 8.

const DO_CORPO: Array[StringName] = [&"vida", &"fome", &"sede", &"sono", &"temperatura", &"infeccao", &"sangrando", &"fratura",
	&"fratura_imobilizada", &"mordida", &"infectado", &"fraqueza", &"minutos_analgesico", &"minutos_antibiotico", &"minutos_doente"]

## Muda a sorte dos itens da cidade a cada partida.
var semente: int = 1
var guardada: bool = false
## Onde acordar na cidade, e o que já foi aberto por lá.
var lugar: Vector3 = Vector3.INF
var mundo: Dictionary[String, Variant] = {}

var _corpo: Dictionary[StringName, Variant] = {}
var _pilhas: Array[PilhaItem] = []
var _vestido: Dictionary[DadosItem.Lugar, PilhaItem] = {}
var _papeis: Array[DadosDocumento] = []
var _minutos: float = 0.0


func nova() -> void:
	guardada = false
	lugar = Vector3.INF
	mundo = {}
	semente = randi()


## Tira um retrato do jogador. Ao morrer, a cidade volta a este ponto.
func guardar(jogador: Jogador) -> void:
	guardada = true
	_minutos = TempoJogo.minutos
	for estado: StringName in DO_CORPO:
		_corpo[estado] = jogador.sobrevivencia.get(estado)
	_pilhas = []
	for pilha: PilhaItem in jogador.inventario.pilhas:
		_pilhas.append(pilha.copiar())
	_vestido = {}
	for parte: DadosItem.Lugar in jogador.inventario.equipados:
		_vestido[parte] = jogador.inventario.equipados[parte].copiar()
	_papeis = jogador.documentos.duplicate()


## Também guarda a cidade: o lugar da cama e os armários como estão agora.
func guardar_na_cidade(jogador: Jogador, memoria: Dictionary[String, Variant]) -> void:
	guardar(jogador)
	lugar = jogador.global_position
	mundo = copiar_mundo(memoria)


static func copiar_mundo(memoria: Dictionary[String, Variant]) -> Dictionary[String, Variant]:
	var copia: Dictionary[String, Variant] = {}
	for chave: String in memoria:
		var valor: Variant = memoria[chave]
		copia[chave] = (valor as Array).map(func(pilha: PilhaItem) -> PilhaItem: return pilha.copiar()) if valor is Array else valor
	return copia


## Depois de morrer: volta em condição de lutar, para ninguém ficar preso morrendo na mesma cama.
func aliviar() -> void:
	if not guardada:
		return
	for estado: StringName in [&"vida", &"fome", &"sede", &"sono", &"temperatura"]:
		_corpo[estado] = maxf(_corpo[estado], 45.0 if estado != &"temperatura" else 36.0)
	_corpo[&"sangrando"] = false
	_corpo[&"infeccao"] = minf(_corpo[&"infeccao"], 40.0)


func devolver(jogador: Jogador) -> void:
	if not guardada:
		return
	TempoJogo.minutos = _minutos
	for estado: StringName in DO_CORPO:
		jogador.sobrevivencia.set(estado, _corpo[estado])
	jogador.sobrevivencia.stamina = jogador.sobrevivencia.stamina_maxima()
	var mochila: Inventario = jogador.inventario
	mochila.equipados = {}
	for parte: DadosItem.Lugar in _vestido:
		mochila.equipados[parte] = _vestido[parte].copiar()
	mochila.pilhas = []
	for pilha: PilhaItem in _pilhas:
		mochila.pilhas.append(pilha.copiar())
	jogador.documentos = _papeis.duplicate()
	mochila.mudou.emit()
	jogador.sobrevivencia.mudou.emit()

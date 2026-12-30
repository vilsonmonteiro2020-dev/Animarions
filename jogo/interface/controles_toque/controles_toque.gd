class_name ControlesToque
extends Control
## Recebe todos os dedos e decide: botão, analógico ou câmera.
##
## Também serve de editor: com editando = true, arrastar move os botões.

signal botao_selecionado(botao: BotaoToque)

## Parte da tela, a partir da esquerda, onde o dedo vira analógico.
const FAIXA_ANALOGICO: float = 0.42
const ESCALA_MINIMA: float = 0.6
const ESCALA_MAXIMA: float = 1.8

@export var layout: LayoutToque

var editando: bool = false:
	set(valor):
		editando = valor
		_soltar_dedos()
		_selecionar(null)
		_atualizar_visibilidade()
## Esconde tudo durante cenas, sem depender do dispositivo em uso.
var oculto: bool = false:
	set(valor):
		oculto = valor
		_atualizar_visibilidade()
## No carro, os botões de andar e lutar dão lugar aos pedais.
var dirigindo: bool = false:
	set(valor):
		dirigindo = valor
		_soltar_dedos()
		_atualizar_visibilidade()
## Área que o editor não pode cobrir, porque ali está o painel de ajustes.
var area_bloqueada: Rect2 = Rect2()

## Só esta camada aparece e some. O nó principal fica sempre visível, senão o
## contêiner não calcula o tamanho dele e o primeiro toque cai no lugar errado.
var _camada: Control
var _analogico: AnalogicoVirtual
var _botoes: Array[BotaoToque] = []
var _selecionado: BotaoToque
## Ações sem serventia agora, como a lanterna sem lanterna.
var _sem_uso: Array[StringName] = []
## Dedo → controle que ele segura. Ausente = câmera ou nada.
var _dedos: Dictionary[int, BotaoToque] = {}
var _dedos_camera: Dictionary[int, bool] = {}
## Último ponto de cada dedo. Não usamos o "relative" do evento: no navegador, com
## dois dedos na tela, ele mistura a posição de um com a do outro e a câmera salta.
var _ultimo_ponto: Dictionary[int, Vector2] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada = Control.new()
	_camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_camada)
	_analogico = AnalogicoVirtual.new(layout.analogico)
	_camada.add_child(_analogico)
	for dados: DadosBotaoToque in layout.botoes:
		var botao: BotaoToque = BotaoToque.new(dados)
		_botoes.append(botao)
		_camada.add_child(botao)
	resized.connect(_organizar)
	Configuracoes.mudou.connect(_organizar)
	Entrada.dispositivo_mudou.connect(_ao_mudar_dispositivo)
	_organizar()
	_atualizar_visibilidade()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED
			or what == NOTIFICATION_EXIT_TREE):
		_soltar_dedos()


func _input(evento: InputEvent) -> void:
	if (get_tree().paused or oculto) and not editando:
		return
	if evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		var ponto: Vector2 = _para_local(toque.position)
		if toque.pressed:
			_ultimo_ponto[toque.index] = ponto
			_dedo_desceu(toque.index, ponto)
		else:
			_dedo_subiu(toque.index)
	elif evento is InputEventScreenDrag:
		var arrasto: InputEventScreenDrag = evento
		var ponto: Vector2 = _para_local(arrasto.position)
		var relativo: Vector2 = ponto - (_ultimo_ponto.get(arrasto.index, ponto) as Vector2)
		_ultimo_ponto[arrasto.index] = ponto
		_dedo_arrastou(arrasto.index, ponto, relativo)


## Acende ou apaga o botão de um estado, como correr e agachar.
func marcar(acao: StringName, ligado: bool) -> void:
	for botao: BotaoToque in _botoes:
		if botao.dados.acao == acao and botao.ligado != ligado:
			botao.ligado = ligado


## Mostra ou esconde um botão que só serve às vezes. No editor aparecem todos.
func oferecer(acao: StringName, util: bool) -> void:
	if util:
		_sem_uso.erase(acao)
	elif not _sem_uso.has(acao):
		_sem_uso.append(acao)
	_atualizar_visibilidade()


func botao_da_acao(acao: StringName) -> BotaoToque:
	for botao: BotaoToque in _botoes:
		if botao.dados.acao == acao:
			return botao
	return null


func mostrando() -> bool:
	return _camada.visible


func analogico() -> AnalogicoVirtual:
	return _analogico


func definir_escala_selecionado(escala: float) -> void:
	if _selecionado == null:
		return
	var escalas: Dictionary = Configuracoes.obter_dicionario(&"botoes_escala").duplicate()
	escalas[_selecionado.dados.id] = clampf(escala, ESCALA_MINIMA, ESCALA_MAXIMA)
	Configuracoes.definir(&"botoes_escala", escalas)


func escala_de(botao: BotaoToque) -> float:
	var valor: Variant = Configuracoes.obter_dicionario(&"botoes_escala").get(botao.dados.id, 1.0)
	return clampf(valor as float, ESCALA_MINIMA, ESCALA_MAXIMA) if valor is float else 1.0


func restaurar_layout() -> void:
	Configuracoes.definir(&"botoes_posicao", {})
	Configuracoes.definir(&"botoes_escala", {})
	_selecionar(null)


func _para_local(ponto_tela: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * ponto_tela


func _dedo_desceu(dedo: int, ponto: Vector2) -> void:
	if editando and area_bloqueada.has_point(ponto):
		return
	var alvo: BotaoToque = _controle_em(ponto)
	if editando:
		_selecionar(alvo)
		if alvo != null:
			_dedos[dedo] = alvo
		return
	if alvo != null and alvo != _analogico:
		_dedos[dedo] = alvo
		alvo.apertado = true
		Input.action_press(alvo.dados.acao)
		Entrada.vibrar(12, 0.3)
	elif ((alvo == _analogico or ponto.x < size.x * FAIXA_ANALOGICO)
			and not _dedos.values().has(_analogico)):
		_dedos[dedo] = _analogico
		_analogico.comecar(ponto)
		_enviar_analogico()
	else:
		_dedos_camera[dedo] = true


func _dedo_arrastou(dedo: int, ponto: Vector2, relativo: Vector2) -> void:
	if not _dedos.has(dedo):
		if _dedos_camera.has(dedo):
			Entrada.somar_olhar_toque(relativo)
		return
	var alvo: BotaoToque = _dedos[dedo]
	if editando:
		_mover_botao(alvo, alvo.position + relativo)
	elif alvo == _analogico:
		_analogico.mover_para(ponto)
		_enviar_analogico()
	elif alvo.dados.gira_camera:
		Entrada.somar_olhar_toque(relativo)


func _dedo_subiu(dedo: int) -> void:
	_dedos_camera.erase(dedo)
	_ultimo_ponto.erase(dedo)
	if not _dedos.has(dedo):
		return
	var alvo: BotaoToque = _dedos[dedo]
	_dedos.erase(dedo)
	if editando:
		return
	if alvo == _analogico:
		_analogico.soltar()
		_enviar_analogico()
	elif not _dedos.values().has(alvo):
		alvo.apertado = false
		Input.action_release(alvo.dados.acao)


func _enviar_analogico() -> void:
	Entrada.definir_mover_toque(_analogico.valor)
	Entrada.correr_forcado = (_analogico.empurrado
		and Configuracoes.obter_bool(&"correr_ao_empurrar"))


func _soltar_dedos() -> void:
	for botao: BotaoToque in _dedos.values():
		if botao != _analogico:
			botao.apertado = false
			Input.action_release(botao.dados.acao)
	_dedos.clear()
	_dedos_camera.clear()
	_ultimo_ponto.clear()
	if _analogico != null:
		_analogico.soltar()
		_enviar_analogico()


func _controle_em(ponto: Vector2) -> BotaoToque:
	var melhor: BotaoToque = null
	var menor: float = INF
	for botao: BotaoToque in _botoes:
		var distancia: float = ponto.distance_to(botao.position)
		if botao.visible and botao.contem(ponto) and distancia < menor:
			melhor = botao
			menor = distancia
	if melhor == null and _analogico.contem(ponto):
		return _analogico
	return melhor


func _organizar() -> void:
	if size == Vector2.ZERO:
		return
	modulate.a = Configuracoes.obter_float(&"opacidade_botoes")
	_posicionar(_analogico)
	for botao: BotaoToque in _botoes:
		_posicionar(botao)


func _posicionar(botao: BotaoToque) -> void:
	# Um dedo no analógico não pode perder o controle se algo reorganizar a tela.
	if botao == _analogico and _analogico.apertado:
		return
	var deslocamento: Vector2 = botao.dados.deslocamento
	var salvo: Variant = Configuracoes.obter_dicionario(&"botoes_posicao").get(botao.dados.id)
	if salvo is Vector2:
		deslocamento = salvo
	var raio: float = botao.dados.raio * escala_de(botao)
	var centro: Vector2 = botao.dados.ancora * size + deslocamento
	botao.posicionar(_dentro_da_tela(centro, raio), raio)


func _mover_botao(botao: BotaoToque, centro: Vector2) -> void:
	var posicoes: Dictionary = Configuracoes.obter_dicionario(&"botoes_posicao").duplicate()
	centro = _dentro_da_tela(centro, botao.raio)
	# Salva relativo ao canto: continua certo em telas de outra proporção.
	posicoes[botao.dados.id] = centro - botao.dados.ancora * size
	Configuracoes.definir(&"botoes_posicao", posicoes)


func _dentro_da_tela(centro: Vector2, raio: float) -> Vector2:
	return centro.clamp(Vector2.ONE * raio, (size - Vector2.ONE * raio).max(Vector2.ONE * raio))


func _selecionar(botao: BotaoToque) -> void:
	if _selecionado != null:
		_selecionado.selecionado = false
	_selecionado = botao
	if botao != null:
		botao.selecionado = true
	botao_selecionado.emit(botao)


func _da_vez(dados: DadosBotaoToque) -> bool:
	return dados.quando == DadosBotaoToque.Quando.SEMPRE or (dados.quando == DadosBotaoToque.Quando.DIRIGINDO) == dirigindo


func _ao_mudar_dispositivo(_dispositivo: int) -> void:
	_atualizar_visibilidade()


func _atualizar_visibilidade() -> void:
	if _camada == null:
		return
	for botao: BotaoToque in _botoes:
		botao.visible = _da_vez(botao.dados) and (editando or botao.dados.acao not in _sem_uso)
	_camada.visible = editando or (
		not oculto and Entrada.dispositivo == Entrada.Dispositivo.TOQUE)
	if not _camada.visible:
		_soltar_dedos()

class_name TesteBase
extends Node
## Ferramentas comuns aos testes: carregar um cenário, simular dedos e conferir.

const OPCOES_TESTE: String = "user://opcoes_teste_%d.cfg"

var _area: Node3D
## Só nos testes do hospital: ele mora dentro da cidade, e os lugares dele são medidos a partir da base.
var _hospital: Hospital
var _base: Transform3D = Transform3D.IDENTITY
var _jogador: Jogador
var _interface: InterfaceJogo
var _controles: ControlesToque
var _falhas: int = 0
var _total: int = 0


func _preparar(cenario: PackedScene) -> void:
	# Continua rodando com o jogo pausado, para testar os menus.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Um arquivo por processo: os testes podem rodar ao mesmo tempo.
	Configuracoes.caminho = OPCOES_TESTE % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	# Nenhum teste mexe na partida salva de quem joga.
	Partida.caminho = ""
	Partida.nova()
	_area = cenario.instantiate()
	_area.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_area)
	_jogador = _area.get_node(^"Jogador")
	_interface = _area.get_node(^"InterfaceJogo")
	_controles = _interface.controles
	await _fisica(30)


const AO_LADO_DA_CAMA: Vector3 = Vector3(2.9, 0.02, -4.4)


func _preparar_hospital() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	(_area as Cidade).acampamento.abertura.pular()
	_ir_ao_hospital()
	await _fisica(3)


## O jogo começa na mata; os testes do hospital começam no quarto do leito 11.
func _ir_ao_hospital() -> void:
	_hospital = (_area as Cidade).hospital
	_base = _hospital.global_transform
	_jogador.global_position = _base * AO_LADO_DA_CAMA
	_jogador.camera.guinada = _hospital.global_rotation.y - 2.75
	(_area as Cidade).carregador.montar_agora()
	(_area as Cidade).horda.atualizar()


## O jogador, medido de dentro do hospital.
func _aqui() -> Vector3:
	return _base.affine_inverse() * _jogador.global_position


## Tira os zumbis do caminho de quem só confere o cenário.
func _sem_zumbis() -> void:
	var horda: Horda = _area.get_node(^"%Horda")
	horda.set_physics_process(false)
	for zumbi: Zumbi in horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
		zumbi.global_position.y = -50.0


func _terminar() -> void:
	DirAccess.remove_absolute(Configuracoes.caminho)
	print("RESULTADO: %d de %d verificações passaram" % [_total - _falhas, _total])
	# Desmonta tudo antes de sair, para um vazamento de memória de verdade aparecer.
	_area.queue_free()
	for voz: Node in Sons.get_children():
		voz.queue_free()
	await _quadros(3)
	# O áudio roda em tempo real, em outra linha de execução: precisa de um instante.
	OS.delay_msec(150)
	await _quadros(3)
	get_tree().quit(1 if _falhas > 0 else 0)


func _checar(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
	print("  %s %s" % ["ok   " if condicao else "FALHA", descricao])


func _quase(valor: float, esperado: float, folga: float, descricao: String) -> void:
	_checar(absf(valor - esperado) <= folga, "%s (%.2f, esperado %.2f)" % [descricao, valor, esperado])


func _olhos() -> Vector3:
	return _jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos()


func _distancia_camera() -> float:
	return _jogador.camera.global_position.distance_to(_olhos())


func _levar(posicao: Vector3, guinada: float) -> void:
	_jogador.global_position = _base * posicao
	_jogador.velocity = Vector3.ZERO
	_jogador.reset_physics_interpolation()
	_jogador.camera.guinada = guinada + _base.basis.get_euler().y
	_jogador.camera.inclinacao = 0.0
	await _fisica(15)


func _fisica(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().physics_frame


func _quadros(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().process_frame


func _segurar(acao: StringName, ticks: int) -> void:
	Input.action_press(acao)
	await _fisica(ticks)
	Input.action_release(acao)
	await _fisica(12)


## Toca no botão da tela que corresponde à ação.
func _apertar(acao: StringName) -> void:
	var ponto: Vector2 = _controles.botao_da_acao(acao).position
	await _tocar(9, ponto, true)
	await _fisica(3)
	await _tocar(9, ponto, false)
	await _fisica(3)


func _na_tela(ponto: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * (_controles.get_global_transform_with_canvas() * ponto)


func _tocar(dedo: int, ponto: Vector2, desceu: bool) -> void:
	var toque: InputEventScreenTouch = InputEventScreenTouch.new()
	toque.index = dedo
	toque.position = _na_tela(ponto)
	toque.pressed = desceu
	Input.parse_input_event(toque)
	await _quadros(2)


func _arrastar(dedo: int, de: Vector2, ate: Vector2) -> void:
	var arrasto: InputEventScreenDrag = InputEventScreenDrag.new()
	arrasto.index = dedo
	arrasto.position = _na_tela(ate)
	arrasto.relative = _na_tela(ate) - _na_tela(de)
	Input.parse_input_event(arrasto)
	await _quadros(2)

class_name Hospital
extends Node3D
## O hospital por dentro. Fica dentro do mapa, no prédio dele, e se entra e sai a pé pela recepção.
##
## Sabe se pôr no lugar, conduzir a cena de abertura e contar o que mudou nele para o salvamento.

## O portão da recepção, em relação ao centro da fachada.
const RECUO: Vector3 = Vector3(-37.0, 0.0, -11.9)
const ESTADO_INICIAL: Dictionary[StringName, float] = {
	&"vida": 55.0, &"fome": 32.0, &"sede": 24.0, &"sono": 70.0, &"fraqueza": 1.0}
## Ao lado da cama, para onde se levanta.
const AO_LADO_DA_CAMA: Vector3 = Vector3(2.9, 0.02, -4.4)
const OLHANDO: float = -2.75

@onready var abertura: Abertura = %Abertura
@onready var gerador: Gerador = %Gerador
@onready var portao: PortaoEletrico = $Recepcao/Portao
@onready var visibilidade: Visibilidade = %Visibilidade
@onready var mortos: Node3D = %Mortos
@onready var rede: RedeEletrica = %RedeEletrica


func _enter_tree() -> void:
	transform = PlantaCidade.procurar("l")[0].translated_local(RECUO)


func dentro(ponto: Vector3) -> bool:
	return visibilidade.dentro(ponto)


## Quanto a câmera está longe da luz do dia: 1 no fundo, menos perto do portão aberto, 0 na rua.
func penumbra(camera: Camera3D) -> float:
	if camera == null or not dentro(camera.global_position):
		return 0.0
	if portao.fechado() or not visibilidade.rua_a_vista:
		return 1.0
	return snappedf(smoothstep(1.5, 13.0, camera.global_position.distance_to(portao.global_position)), 0.02)


## Começo da história: o jogador fraco, deitado na cama do quarto.
func acordar(jogador: Jogador, interface: InterfaceJogo) -> void:
	jogador.global_position = to_global(AO_LADO_DA_CAMA)
	jogador.camera.guinada = global_rotation.y + OLHANDO
	var corpo: Sobrevivencia = jogador.sobrevivencia
	for estado: StringName in ESTADO_INICIAL:
		corpo.set(estado, ESTADO_INICIAL[estado])
	corpo.stamina = corpo.stamina_maxima()
	abertura.iniciar(jogador, interface)


# --- Salvamento ----------------------------------------------------------------

## Tudo o que o jogador mudou aqui dentro, só com números e textos.
func retrato() -> Dictionary:
	var moveis: Dictionary = {}
	var itens: Dictionary = {}
	var portas: Dictionary = {}
	var luzes: Dictionary = {}
	for no: Node in _interagiveis():
		var caminho: String = str(get_path_to(no))
		if no is Recipiente:
			moveis[caminho] = PilhaItem.guardar_varias((no as Recipiente).inventario.pilhas)
		elif no is ItemNoChao and not no.is_queued_for_deletion():
			itens[caminho] = (no as ItemNoChao).pilha.quantidade
		elif no is Porta:
			portas[caminho] = [(no as Porta).aberta, String((no as Porta).chave)]
		elif no is Interruptor:
			luzes[caminho] = (no as Interruptor).ligado
	return {"moveis": moveis, "itens": itens, "portas": portas, "luzes": luzes, "energia": rede.ligada, "portao": portao.aberto}


func restaurar(antes: Dictionary) -> void:
	for no: Node in _interagiveis():
		var caminho: String = str(get_path_to(no))
		if no is Recipiente and (antes["moveis"] as Dictionary).has(caminho):
			(no as Recipiente).inventario.pilhas = PilhaItem.refazer_varias(antes["moveis"][caminho] as Array)
		elif no is ItemNoChao:
			if (antes["itens"] as Dictionary).has(caminho):
				(no as ItemNoChao).pilha.quantidade = antes["itens"][caminho]
			else:
				no.queue_free()
		elif no is Porta and (antes["portas"] as Dictionary).has(caminho):
			(no as Porta).refazer(antes["portas"][caminho][0] as bool, StringName(antes["portas"][caminho][1] as String))
		elif no is Interruptor and not (antes["luzes"] as Dictionary).get(caminho, true):
			(no as Interruptor).por(false)
	portao.por(antes["portao"])
	if antes["energia"]:
		gerador.ligar_ja()


func _interagiveis() -> Array[Node]:
	return find_children("*", "Node3D", true, false).filter(func(no: Node) -> bool: return no is Interagivel)

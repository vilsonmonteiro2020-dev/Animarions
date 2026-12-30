extends TesteBase
## Fase 3 no hospital: caminhos, portas, esconderijos, população e veículos do pátio.

const HOSPITAL: PackedScene = preload("res://mundo/hospital/hospital.tscn")
const LENTO: DadosZumbi = preload("res://zumbis/lento.tres")

var _hospital: Hospital
var _zumbi: Zumbi


func _ready() -> void:
	await _preparar(HOSPITAL)
	_hospital = _area as Hospital
	Configuracoes.definir(&"ajuste_automatico", false)
	_jogador.sobrevivencia.vida = 100.0
	while _jogador.bloqueado:
		await _fisica(10)
	_testar_populacao()
	var horda: Horda = _hospital.get_node(^"%Horda")
	horda.set_physics_process(false)
	for zumbi: Zumbi in horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
		zumbi.global_position.y = -50.0
	_zumbi = horda.zumbis[0]
	await _testar_caminho()
	await _testar_porta()
	await _testar_parede()
	await _testar_esconderijo()
	await _testar_patio()
	_terminar()


func _por(lugar: Vector3, tipo: DadosZumbi = LENTO) -> void:
	_zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	_zumbi.renascer(tipo, lugar, Zumbi.Estado.PARADO)
	_zumbi._tempo = 60.0


func _testar_populacao() -> void:
	print("População")
	var horda: Horda = _hospital.get_node(^"%Horda")
	_checar(horda.fichas.size() == 17, "17 zumbis no hospital")
	var tipos: Dictionary[DadosZumbi, bool] = {}
	var quarto_livre: bool = true
	for ficha: Horda.Ficha in horda.fichas:
		tipos[ficha.tipo] = true
		quarto_livre = quarto_livre and not Rect2(-0.5, -7.5, 7.0, 8.0).has_point(Vector2(ficha.lugar.x, ficha.lugar.z))
	_checar(tipos.size() == 5, "dos cinco tipos")
	_checar(quarto_livre, "o primeiro quarto é seguro")
	var presos: Array[Vector3] = []
	var espaco: PhysicsDirectSpaceState3D = _jogador.get_world_3d().direct_space_state
	for ficha: Horda.Ficha in horda.fichas:
		var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var forma: CapsuleShape3D = CapsuleShape3D.new()
		forma.radius = 0.28
		forma.height = 0.6 if ficha.tipo.rasteja else 1.7
		consulta.shape = forma
		consulta.transform.origin = ficha.lugar + Vector3.UP * (forma.height * 0.5 + 0.06)
		consulta.collision_mask = 1
		if ficha.zumbi == null and not espaco.intersect_shape(consulta, 1).is_empty():
			presos.append(ficha.lugar)
	_checar(presos.is_empty(), "nenhum nasce dentro de um móvel %s" % [presos])


func _testar_caminho() -> void:
	print("Caminhos")
	await _levar(Vector3(42.0, 0.05, 11.5), 0.0)
	_por(Vector3(38.0, 0.05, 1.5))
	_zumbi._investigar(Vector3(31.4, 0.05, 11.0))
	await _fisica(1100)
	_checar(_zumbi.global_position.distance_to(Vector3(31.4, 0.0, 11.0)) < 2.5, "contorna o balcão e chega ao barulho (parou em %s)" % _zumbi.global_position)


func _testar_porta() -> void:
	print("Portas")
	var porta: Porta = _hospital.get_node(^"Corredor/Porta3")
	await _levar(Vector3(18.0, 0.05, -2.6), 0.0)
	_por(Vector3(18.6, 0.05, 1.8))
	_zumbi._cacar()
	_zumbi.dados = LENTO.duplicate() as DadosZumbi
	_zumbi.dados.memoria = 60.0
	_checar(porta.fechada(), "a porta da enfermaria está fechada")
	var espera: int = 0
	while porta.fechada() and espera < 1200:
		await _fisica(10)
		espera += 10
	_checar(not porta.fechada(), "o zumbi arromba a porta destrancada em %.0f s" % (espera / 60.0))
	await _fisica(240)
	_checar(_zumbi.global_position.z < -0.2, "e entra (%s)" % _zumbi.global_position)
	var trancada: Porta = _hospital.get_node(^"Corredor/Porta4")
	for vez: int in 12:
		trancada.levar_batida(_zumbi)
	_checar(trancada.fechada(), "a porta trancada aguenta")


func _testar_parede() -> void:
	print("Paredes")
	_por(Vector3(14.0, 0.05, 1.6))
	Barulho.fazer(Vector3(14.0, 0.0, 6.5), 7.0, _jogador)
	_checar(_zumbi.estado == Zumbi.Estado.PARADO, "a parede abafa o barulho")
	Barulho.fazer(Vector3(14.0, 0.0, 6.5), 12.0, _jogador)
	_checar(_zumbi.estado == Zumbi.Estado.INVESTIGANDO, "mas um barulho forte atravessa")


func _testar_esconderijo() -> void:
	print("Esconderijos")
	if _jogador.agarrao.ativo():
		_jogador.agarrao._terminar(true)
	_jogador.agarrao._folga = 0.0
	_jogador.sobrevivencia.vida = 100.0
	var armario: Esconderijo = _hospital.get_node(^"Corredor/ArmarioVestiario")
	_zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	await _levar(Vector3(2.0, 0.05, 1.2), PI)
	await _fisica(6)
	_checar(_jogador.detector.alvo == armario, "o armário pode ser usado")
	armario.interagir(_jogador)
	await _fisica(50)
	_checar(_jogador.escondido == armario and _jogador.camera.global_position.distance_to(armario.global_position + Vector3.UP * 1.6) < 0.4, "a câmera entra no armário")
	_por(Vector3(3.6, 0.05, 1.4))
	_zumbi.rotation.y = PI * 0.5
	await _fisica(90)
	_checar(not _zumbi.cacando(), "quem não viu entrar não encontra")
	Input.action_press(&"interagir")
	await _fisica(3)
	Input.action_release(&"interagir")
	await _fisica(45)
	_checar(_jogador.escondido == null and not _jogador.bloqueado and _jogador.camera.peso_cena == 0.0, "o botão de usar sai do armário")
	_por(Vector3(5.6, 0.05, 1.4))
	_zumbi._cacar()
	await _fisica(4)
	armario.interagir(_jogador)
	var achou: bool = false
	for vez: int in 60:
		await _fisica(10)
		if _jogador.agarrao.ativo():
			achou = true
			break
	_checar(achou and _jogador.escondido == null, "quem viu entrar abre o armário e agarra")
	_jogador.agarrao._terminar(true)
	_zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	_zumbi.global_position.y = -50.0
	await _fisica(40)
	var cama: Esconderijo = _hospital.get_node(^"Enfermaria/SobACama2")
	await _levar(Vector3(13.3, 0.05, -2.9), 0.0)
	_jogador.camera.inclinacao = -0.9
	await _fisica(6)
	_checar(_jogador.detector.alvo == cama, "dá para entrar embaixo da cama (alvo %s, vida %.0f, em %s)" % [_jogador.detector.alvo, _jogador.sobrevivencia.vida, _jogador.global_position])
	cama.interagir(_jogador)
	await _fisica(50)
	_checar(_jogador.camera.global_position.y < 0.3, "a câmera fica rente ao chão")
	cama.sair()
	await _fisica(40)


func _testar_patio() -> void:
	print("Pátio")
	var veiculos: Array[Node] = _hospital.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Veiculo)
	_checar(veiculos.size() == 10, "7 veículos no pátio e 3 na garagem")
	var motos: int = veiculos.filter(func(n: Node) -> bool: return (n as Veiculo).eh_moto()).size()
	_checar(motos == 4, "entre eles, 4 motos")
	await _levar(Vector3(37.0, 0.1, 21.0), PI)
	var livre: Vector3 = _jogador.global_position
	Input.action_press(&"mover_frente")
	await _fisica(60)
	Input.action_release(&"mover_frente")
	_checar(_jogador.global_position.distance_to(livre) > 1.2, "o pátio continua livre para andar")

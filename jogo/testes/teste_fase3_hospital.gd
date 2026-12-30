extends TesteBase
## Fase 3 no hospital: caminhos, portas, esconderijos, população e veículos do pátio.

const LENTO: DadosZumbi = preload("res://zumbis/lento.tres")

var _zumbi: Zumbi


func _ready() -> void:
	await _preparar_hospital()
	Configuracoes.definir(&"ajuste_automatico", false)
	_jogador.sobrevivencia.vida = 100.0
	while _jogador.bloqueado:
		await _fisica(10)
	_testar_populacao()
	var horda: Horda = _area.get_node(^"%Horda")
	_sem_zumbis()
	_zumbi = horda.zumbis[0]
	await _testar_caminho()
	await _testar_porta()
	await _testar_parede()
	await _testar_esconderijo()
	await _testar_saida()
	_terminar()


func _por(lugar: Vector3, tipo: DadosZumbi = LENTO) -> void:
	_zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	_zumbi.renascer(tipo, _base * lugar, Zumbi.Estado.PARADO)
	_zumbi._tempo = 60.0


func _testar_populacao() -> void:
	print("População")
	var horda: Horda = _area.get_node(^"%Horda")
	var daqui: Array[Horda.Ficha] = horda.fichas.slice(0, _hospital.mortos.get_child_count())
	_checar(daqui.size() == 10, "10 zumbis no hospital, os outros %d na cidade" % (horda.fichas.size() - daqui.size()))
	var tipos: Dictionary[DadosZumbi, bool] = {}
	var quarto_livre: bool = true
	for ficha: Horda.Ficha in daqui:
		tipos[ficha.tipo] = true
		quarto_livre = quarto_livre and not Rect2(-0.5, -7.5, 7.0, 8.0).has_point(_no_plano(ficha.lugar))
	_checar(tipos.size() >= 3, "de %d tipos" % tipos.size())
	_checar(quarto_livre, "o primeiro quarto é seguro")
	var presos: Array[Vector3] = []
	var espaco: PhysicsDirectSpaceState3D = _jogador.get_world_3d().direct_space_state
	for ficha: Horda.Ficha in daqui:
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


func _no_plano(lugar: Vector3) -> Vector2:
	var local: Vector3 = _base.affine_inverse() * lugar
	return Vector2(local.x, local.z)


## O zumbi, medido de dentro do hospital.
func _dele() -> Vector3:
	return _base.affine_inverse() * _zumbi.global_position


func _testar_caminho() -> void:
	print("Caminhos")
	await _levar(Vector3(42.0, 0.05, 11.5), 0.0)
	_por(Vector3(38.0, 0.05, 1.5))
	_zumbi._investigar(_base * Vector3(31.4, 0.05, 11.0))
	await _fisica(1100)
	_checar(_dele().distance_to(Vector3(31.4, 0.0, 11.0)) < 2.5, "contorna o balcão e chega ao barulho (parou em %s)" % _dele())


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
	_checar(_dele().z < -0.2, "e entra (%s)" % _dele())
	var trancada: Porta = _hospital.get_node(^"Corredor/Porta4")
	for vez: int in 12:
		trancada.levar_batida(_zumbi)
	_checar(trancada.fechada(), "a porta trancada aguenta")


func _testar_parede() -> void:
	print("Paredes")
	_por(Vector3(14.0, 0.05, 1.6))
	Barulho.fazer(_base * Vector3(14.0, 0.0, 6.5), 7.0, _jogador)
	_checar(_zumbi.estado == Zumbi.Estado.PARADO, "a parede abafa o barulho")
	Barulho.fazer(_base * Vector3(14.0, 0.0, 6.5), 12.0, _jogador)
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
	_checar(_jogador.camera.global_position.y < 0.4, "a câmera fica rente ao chão")
	cama.sair()
	await _fisica(40)


func _testar_saida() -> void:
	print("Porta da rua")
	var veiculos: Array[Node] = _hospital.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Veiculo)
	_checar(veiculos.size() == 3, "3 veículos na garagem")
	# Atraído por um barulho na calçada, o zumbi sai sozinho pela porta aberta.
	# Longe da vista: se o zumbi enxerga alguém no caminho, vai atrás dele.
	await _levar(Vector3(13.3, 0.05, -2.9), 0.0)
	_por(Vector3(37.0, 0.05, 8.0))
	_zumbi._investigar(_base * Vector3(37.0, 0.0, 15.0))
	await _fisica(900)
	_checar(_dele().z > 12.6, "os mortos também passam pela porta (parou em %s)" % _dele())
	_hospital.portao.por(false)
	_por(Vector3(37.0, 0.05, 8.0))
	_zumbi._investigar(_base * Vector3(37.0, 0.0, 15.0))
	await _fisica(600)
	_checar(_dele().z < 12.8, "com o portão fechado, não (parou em %s)" % _dele())

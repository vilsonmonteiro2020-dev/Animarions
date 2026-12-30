extends TesteBase
## O mundo da costa: mar, praia, estradas no morro, base militar, castelo, farol, trem e trapiche.

var _cidade: Cidade
var _blocos: Carregador


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	_cidade = _area as Cidade
	_blocos = _cidade.carregador
	_cidade.acampamento.abertura.pular()
	_sem_zumbis()
	_testar_lugares()
	await _testar_estradas()
	await _testar_mar()
	await _testar_escadas()
	_terminar()


func _testar_lugares() -> void:
	print("Lugares")
	var na_agua: int = 0
	var pinheiros: int = 0
	var arvores: int = 0
	var fora_da_terra: int = 0
	for casa: Vector2i in PlantaCidade.casas():
		var q: PlantaCidade.Quarteirao = PlantaCidade.montar(casa)
		for morto: Vector3 in q.zumbis:
			na_agua += int(PlantaCidade.altura(PlantaCidade.origem(casa) + morto) < PlantaCidade.MAR)
		for arvore: Vector3 in q.arvores:
			arvores += 1
			pinheiros += int(Arvoredo.tipo_de(arvore) >= Arvoredo.PINHEIRO)
			fora_da_terra += int(PlantaCidade.altura(PlantaCidade.origem(casa) + arvore) < -1.0)
	_checar(na_agua == 0, "nenhum morto começa dentro do mar")
	_checar(fora_da_terra == 0, "nenhuma árvore nasce na areia molhada")
	_checar(pinheiros > arvores * 0.3, "%d pinheiros entre %d árvores" % [pinheiros, arvores])
	for via: String in ["Rodovia do Litoral", "Estrada da Serra", "Estrada da Base", "Pista de Pouso", "Estrada do Farol", "Subida do Castelo"]:
		_checar(PlantaCidade.dados().nomes.has(via), "existe a " + via)
	# Do acampamento sai um caminho até cada fazenda, a base, o farol e o castelo.
	var de: Vector3 = PlantaCidade.procurar("a")[0].origin
	var chegam: int = 0
	var destinos: Array[Vector3] = []
	for letra: String in ["l", "q", "e", "k", "f", "d"]:
		destinos.append(PlantaCidade.procurar(letra)[0].origin)
	for destino: Vector3 in destinos:
		var rota: PackedVector3Array = PlantaCidade.rota(de, destino)
		chegam += int(rota.size() > 4 and Vector2(rota[-1].x - destino.x, rota[-1].z - destino.z).length() < 60.0)
	_checar(chegam == destinos.size(), "há estrada do acampamento até %d de %d lugares" % [chegam, destinos.size()])


## As vias sobem morro sem degrau nem rampa impossível, e pisa-se nelas na altura certa.
func _testar_estradas() -> void:
	print("Estradas")
	var tudo: DadosCidade = PlantaCidade.dados()
	var pior: float = 0.0
	var onde: Vector2 = Vector2.ZERO
	var meio: Array[Vector2] = []
	for qual: int in tudo.nomes.size():
		if not (tudo.nomes[qual].begins_with("Rodovia") or tudo.nomes[qual].begins_with("Estrada")):
			continue
		var linha: PackedVector2Array = tudo.linhas[qual]
		for passo: int in range(1, linha.size()):
			var longe: float = linha[passo - 1].distance_to(linha[passo])
			for vez: int in int(longe / 6.0):
				var a: Vector2 = linha[passo - 1].lerp(linha[passo], vez * 6.0 / longe)
				var b: Vector2 = linha[passo - 1].lerp(linha[passo], minf((vez + 1) * 6.0 / longe, 1.0))
				var ladeira: float = absf(PlantaCidade.altura(Vector3(a.x, 0.0, a.y)) - PlantaCidade.altura(Vector3(b.x, 0.0, b.y))) / maxf(a.distance_to(b), 1.0)
				if ladeira > pior:
					pior = ladeira
					onde = a
		meio.append(linha[linha.size() / 2])
	_checar(pior < 0.3, "a ladeira mais forte de estrada tem %.0f%% (em %s)" % [pior * 100.0, onde])
	var firmes: int = 0
	for lugar: Vector2 in meio:
		var aqui: Vector3 = Vector3(lugar.x, 0.0, lugar.y)
		aqui.y = PlantaCidade.altura(aqui) + 0.3
		await _ir(aqui)
		await _fisica(20)
		firmes += int(_jogador.is_on_floor() and absf(_jogador.global_position.y - PlantaCidade.altura(_jogador.global_position)) < 0.3)
	_checar(firmes == meio.size(), "pisa-se firme em %d de %d estradas" % [firmes, meio.size()])


func _testar_mar() -> void:
	print("Mar")
	await _ir(Vector3(-20.0, PlantaCidade.altura(Vector3(-20.0, 0.0, 204.0)) + 0.1, 204.0))
	await _fisica(20)
	_checar(_cidade._perto_do_mar > 0.0, "na praia se ouvem as ondas")
	_jogador.camera.guinada = PI
	await _segurar(&"mover_frente", 420)
	var fundo: float = PlantaCidade.altura(_jogador.global_position)
	_checar(fundo < PlantaCidade.MAR - 0.5, "dá para entrar na água (até %.1f m de fundura)" % (PlantaCidade.MAR - fundo))
	_checar(fundo > PlantaCidade.NAO_DA_PE - 0.35, "mas só até onde dá pé")
	_checar(_jogador.na_agua > 0.5, "e na água se anda devagar")
	_checar(PlantaCidade.piso_em(_jogador.global_position) == Passos.Piso.AGUA, "com barulho de água")
	var terra: Vector3 = PlantaCidade.chao_mais_perto(Vector3(300.0, 0.0, 500.0))
	_checar(PlantaCidade.altura(terra) > PlantaCidade.MAR - 0.2, "ninguém é devolvido ao meio do mar")
	# O trapiche se anda até a ponta, e o corrimão segura.
	var trapiche: Transform3D = PlantaCidade.procurar("d")[0]
	await _ir(trapiche * Vector3(0.0, 0.2, -18.0))
	await _andar(trapiche, [Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, 17.0)])
	var ali: Vector3 = trapiche.affine_inverse() * _jogador.global_position
	_checar(absf(ali.y) < 0.3 and ali.z > 15.0, "anda-se no trapiche até a ponta (%s)" % ali)
	_jogador.camera.guinada = PI
	await _segurar(&"mover_frente", 150)
	ali = trapiche.affine_inverse() * _jogador.global_position
	_checar(absf(ali.y) < 0.3, "e não se cai no mar por acaso")


## Sobe de verdade, andando, até o alto de cada torre.
func _testar_escadas() -> void:
	print("Escadas")
	await _subir("f", "farol", Vector3.ZERO, 1.85, 9, [Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, 2.0)], Vector3(-1.85, 0.0, -3.4))
	await _subir("t", "torre de controle", Vector3.ZERO, 1.85, 6, [Vector3(-1.05, 0.0, 5.0), Vector3(-1.05, 0.0, 1.9)], Vector3(3.0, 0.0, 1.85))
	await _subir("k", "torre do castelo", Vector3(-14.0, 0.0, -12.0), 1.9, 6, [Vector3(-15.45, 0.0, -6.0), Vector3(-15.45, 0.0, -10.2)], Vector3(-11.2, 0.0, -9.4))
	for ficha: Array in [["torre_vigia", Vector3(0.0, 0.0, 8.0), Vector3(0.0, 0.0, 0.4), 3.4], ["vagao", Vector3(0.3, -0.2, 4.6), Vector3(0.3, 0.0, 0.0), 1.1]]:
		var predio: Transform3D = _achar(ficha[0])
		await _ir(predio * (ficha[1] as Vector3) + Vector3.UP * 0.2)
		await _andar(predio, [ficha[2]])
		var alto: float = (predio.affine_inverse() * _jogador.global_position).y
		_quase(alto, ficha[3], 0.35, "sobe-se a pé: " + String(ficha[0]))


func _subir(letra: String, nome: String, meio: Vector3, raio: float, lances: int, entrada: Array[Vector3], fim: Vector3) -> void:
	var predio: Transform3D = PlantaCidade.procurar(letra)[0]
	await _ir(predio * entrada[0] + Vector3.UP * 0.2)
	_abrir_portas()
	var caminho: Array[Vector3] = entrada.slice(1)
	for lance: int in lances + 1:
		caminho.append(meio + [Vector3(-raio, 0, raio), Vector3(-raio, 0, -raio), Vector3(raio, 0, -raio), Vector3(raio, 0, raio)][lance % 4])
	caminho.append(fim)
	await _andar(predio, caminho)
	var alto: float = (predio.affine_inverse() * _jogador.global_position).y
	_quase(alto, lances * 1.6, 0.4, "sobe-se a pé até o alto: " + nome)


func _abrir_portas() -> void:
	for porta: Node in _cidade.find_children("*", "Porta", true, false):
		if (porta as Node3D).global_position.distance_to(_jogador.global_position) < 10.0:
			porta.process_mode = Node.PROCESS_MODE_DISABLED
			for corpo: Node in porta.find_children("*", "CollisionShape3D", true, false):
				(corpo as CollisionShape3D).disabled = true


func _achar(nome: String) -> Transform3D:
	for casa: Vector2i in PlantaCidade.casas():
		for predio: Array in PlantaCidade.montar(casa).predios:
			if predio[0] == nome:
				return PlantaCidade.no_mundo(predio[1], casa)
	return Transform3D.IDENTITY


func _ir(aqui: Vector3) -> void:
	_jogador.global_position = aqui
	_blocos.montar_agora()
	await _levar(aqui, 0.0)


## Anda em linha reta até cada ponto, medido a partir do prédio.
func _andar(predio: Transform3D, pontos: Array[Vector3]) -> void:
	Input.action_press(&"mover_frente")
	for ponto: Vector3 in pontos:
		var ali: Vector3 = predio * ponto
		for vez: int in 700:
			var falta: Vector3 = ali - _jogador.global_position
			falta.y = 0.0
			if falta.length() < 0.25:
				break
			_jogador.camera.guinada = atan2(-falta.x, -falta.z)
			await get_tree().physics_frame
	Input.action_release(&"mover_frente")
	await _fisica(20)

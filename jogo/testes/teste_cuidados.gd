extends TesteBase
## Sangue líquido, curativos nas mãos, pegada dos objetos e mochila com imagens.

const CENA: PackedScene = preload("res://mundo/floresta/floresta.tscn")
const LENTO: DadosZumbi = preload("res://zumbis/lento.tres")

var _maos: MaosPrimeiraPessoa


func _ready() -> void:
	await _preparar(CENA)
	Configuracoes.definir(&"ajuste_automatico", false)
	var floresta: Floresta = _area as Floresta
	for zumbi: Zumbi in floresta.horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	floresta.horda.set_physics_process(false)
	_maos = _jogador.camera.maos
	_testar_imagens()
	await _testar_pegada()
	await _testar_gestos()
	await _testar_golpe(floresta.horda)
	await _testar_sangramento()
	await _testar_opcao()
	await _testar_mochila()
	_terminar()


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id) as DadosItem


func _testar_imagens() -> void:
	print("Imagens dos itens")
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		var item: DadosItem = load("res://itens/dados/" + arquivo)
		_checar(item.icone() != null, "%s tem imagem" % item.id)


## Dedos e polegar encostam no objeto sem entrar nele.
func _testar_pegada() -> void:
	print("Pegada")
	for id: String in ["agua_limpa", "garrafa_vazia", "lata_feijao", "antibiotico", "maca", "analgesico"]:
		var gesto: MaosPrimeiraPessoa.Gesto = (MaosPrimeiraPessoa.Gesto.COMPRIMIDO if _item(id).categoria == DadosItem.Categoria.REMEDIO
			else MaosPrimeiraPessoa.Gesto.BOCA)
		_maos.fazer(gesto, 1, Vector3.ZERO, _item(id))
		var lado: int = _maos._cuidados._mao
		var pegada: Pegada = _maos._cuidados._pegadas[lado]
		var tocam: int = 0
		var entra: float = 0.0
		for dedo: int in range(1, 6):
			var giros: Array[Quaternion] = []
			giros.assign(pegada.polegar if dedo == 1 else pegada.dedos[dedo - 2])
			var pontos: Array[Vector3] = _maos._ossos.seguir(lado, dedo, giros)
			var perto: float = INF
			for parte: int in 3:
				perto = minf(perto, pegada.distancia(pontos[parte].lerp(pontos[parte + 1], 0.7)))
				perto = minf(perto, pegada.distancia(pontos[parte + 1]))
			tocam += 1 if perto < 0.016 else 0
			entra = maxf(entra, -perto)
		_checar(tocam >= 4, "%s: %d dedos encostam" % [id, tocam])
		_checar(entra < 0.004, "%s: nenhum dedo atravessa (%.1f mm)" % [id, entra * 1000.0])
	_maos._parar_gesto()
	await _quadros(2)


func _testar_gestos() -> void:
	print("Curativos")
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	corpo.sangrar()
	await _fisica(5)
	_checar(_maos._corte != null and not _maos._pele.lista.is_empty(), "sangrando, o braço mostra o corte")
	_jogador.inventario.adicionar(PilhaItem.new(_item("bandagem"), 2))
	_jogador.usar(_jogador.inventario.pilhas.back() as PilhaItem)
	_checar(_maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.ENFAIXAR and not corpo.sangrando, "a bandagem estanca e começa a enrolar")
	await _fisica(120)
	var cuidados: Cuidados = _maos._cuidados
	_checar(cuidados._rolo.visible and cuidados._manga.visible and cuidados._tira.visible, "rolo, tira e voltas aparecem")
	var volta: float = cuidados._voltas_dadas(_maos._parte_do_gesto())
	_checar(volta > 0.5 and volta < Cuidados.VOLTAS, "a faixa está no meio do caminho (%.1f voltas)" % volta)
	await _fisica(190)
	_checar(_maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.NENHUM and cuidados.enfaixado, "termina e o braço fica enfaixado")
	_checar(cuidados.sangue_na_faixa > 0.2 and _maos._corte == null, "o pano fica manchado e o corte some")
	corpo.fraturar()
	corpo.minutos_analgesico = 0.0
	_jogador.inventario.adicionar(PilhaItem.new(_item("analgesico")))
	_jogador.usar(_jogador.inventario.pilhas.back() as PilhaItem)
	_checar(_maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.COMPRIMIDO, "o analgésico usa as duas mãos")
	await _fisica(105)
	_checar(cuidados._pilulas[0].visible and cuidados._pilulas[1].visible, "dois comprimidos caem na palma")
	await _fisica(130)
	_checar(not cuidados._pilulas[0].visible and _maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.NENHUM, "toma e guarda a caixa")
	_jogador.inventario.adicionar(PilhaItem.new(_item("tala")))
	_jogador.usar(_jogador.inventario.pilhas.back() as PilhaItem)
	_checar(_maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.TALA, "a tala tem o próprio gesto")
	await _fisica(20)
	_jogador.combate.atacar()
	_checar(_maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.NENHUM, "atacar interrompe o gesto")
	await _fisica(60)


func _testar_golpe(horda: Horda) -> void:
	print("Sangue do golpe")
	var zumbi: Zumbi = horda.zumbis.filter(func(z: Zumbi) -> bool: return z.aparencia in LENTO.aparencias)[0]
	var centro: Vector3 = Estrada.ponto(0.27)
	var rumo: Vector3 = (Estrada.ponto(0.275) - centro).normalized()
	await _levar(centro + Vector3.UP * 0.1, atan2(-rumo.x, -rumo.z))
	zumbi.renascer(LENTO, centro + rumo * 1.0 + Vector3.UP * 0.1, Zumbi.Estado.PARADO)
	zumbi._tempo = 60.0
	zumbi.visible = true
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	await _fisica(3)
	_checar(zumbi._corpo._feridas.lista.is_empty(), "quem renasce vem sem ferida")
	zumbi.vida = 500.0
	var sangue: Sangue = Sangue.de(self)
	var antes: int = sangue.manchas.size()
	_jogador.inventario.adicionar(PilhaItem.new(_item("faca_cozinha")))
	await _fisica(3)
	_jogador.combate.atacar()
	await _fisica(roundi(_jogador.combate.arma.duracao * _jogador.combate.arma.momento * 60.0) + 2)
	_checar(sangue.gotas.size() >= 20, "o corte jorra (%d gotas)" % sangue.gotas.size())
	_checar(zumbi._corpo._feridas.lista.size() == 1, "abre uma ferida no corpo")
	_checar(_maos._sujeira > 0.0, "suja a mão e a arma")
	await _fisica(120)
	_checar(sangue.manchas.size() > antes, "as gotas viram manchas (%d)" % (sangue.manchas.size() - antes))
	antes = sangue.manchas.size()
	zumbi.levar_golpe(5000.0, _jogador.combate.arma, _jogador.global_position)
	await _fisica(90)
	_checar(zumbi._corpo._empocou, "morto, o sangue empoça embaixo dele")
	for vez: int in 40:
		sangue.jorrar(_jogador.global_position + Vector3.UP * 1.4, Vector3(randf_range(-1.0, 1.0), 0.4, randf_range(-1.0, 1.0)), 1.0)
		if vez % 4 == 0:
			await _fisica(6)
	await _fisica(120)
	_checar(sangue.manchas.size() <= Sangue.QUADRAS[1] * Sangue.MANCHAS_POR_QUADRA and sangue.gotas.size() <= Sangue.GOTAS[1],
		"respeita o limite do celular (%d manchas)" % sangue.manchas.size())
	zumbi.process_mode = Node.PROCESS_MODE_DISABLED


func _testar_sangramento() -> void:
	print("Rastro")
	var sangue: Sangue = Sangue.de(self)
	# O zumbi do teste anterior pode ter ferido o jogador antes de morrer.
	_jogador.sobrevivencia.sangrando = false
	await _fisica(130)
	_checar(sangue.gotas.is_empty(), "sem sangramento, nada pinga")
	_jogador.sobrevivencia.sangrar()
	var pingou: bool = false
	for vez: int in 60:
		await _fisica(1)
		pingou = pingou or not sangue.gotas.is_empty()
	_checar(pingou, "sangrando, pinga no chão")
	_checar(_maos._cuidados.sangue_na_faixa > 0.3, "a faixa velha ensopa")
	_jogador.sobrevivencia.sangrando = false
	_jogador.sobrevivencia.vida = 100.0
	await _quadros(2)
	_jogador.sobrevivencia.ferir(20.0, &"MORTE_ZUMBI")
	await _quadros(2)
	_checar(not _interface.visao._sangue.gotas.is_empty() and _interface.visao._sangue.size.x > 100.0, "ferido, o sangue bate na vista")


func _testar_opcao() -> void:
	print("Opção")
	Configuracoes.definir(&"sangue", false)
	var sangue: Sangue = Sangue.de(self)
	await _fisica(130)
	sangue.jorrar(_jogador.global_position + Vector3.UP, Vector3.UP, 1.0)
	_checar(sangue.gotas.is_empty(), "desligado nas opções, não sai sangue")
	Configuracoes.definir(&"sangue", true)


func _testar_mochila() -> void:
	print("Mochila")
	var tela: TelaInventario = _interface.inventario
	_jogador.inventario.adicionar(PilhaItem.new(_item("chave_farmacia")))
	tela.mostrar()
	await _quadros(3)
	var celulas: Array[Node] = tela._conteudo.find_children("*", "CelulaItem", true, false)
	_checar(celulas.size() == _jogador.inventario.pilhas.size() + _jogador.inventario.equipados.size(), "um quadrinho por item (%d)" % celulas.size())
	var celula: CelulaItem = celulas[0]
	var foto: TextureRect = celula.find_children("*", "TextureRect", true, false)[0]
	var nome: Label = celula.find_children("*", "Label", true, false)[0]
	_checar(foto.texture != null and nome.position.y < foto.position.y, "o nome fica em cima da imagem")
	_jogador.sobrevivencia.sangrar()
	for pilha: PilhaItem in _jogador.inventario.pilhas:
		if pilha.item.id == &"bandagem":
			tela._selecionar(pilha)
			break
	tela._usar()
	_checar(not tela.visible and not get_tree().paused, "usar remédio fecha a mochila e mostra as mãos")
	await _quadros(2)

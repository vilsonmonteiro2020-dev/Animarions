extends TesteBase
## Fase 4 na floresta: tiro, munição, recarga, engasgo, peças na arma, arremesso, fogo e despertador.

const CENA: PackedScene = preload("res://mundo/floresta/floresta.tscn")
const LENTO: DadosZumbi = preload("res://zumbis/lento.tres")

var _horda: Horda


func _ready() -> void:
	await _preparar(CENA)
	Configuracoes.definir(&"ajuste_automatico", false)
	_horda = (_area as Floresta).horda
	_horda.set_physics_process(false)
	(_area as Floresta).jipe.process_mode = Node.PROCESS_MODE_DISABLED
	for zumbi: Zumbi in _horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
		zumbi.visible = false
	_testar_dados()
	await _testar_tiro()
	await _testar_recarga()
	await _testar_uma_a_uma()
	await _testar_engasgo()
	await _testar_pecas()
	await _testar_troca()
	await _testar_arremesso()
	await _testar_despertador()
	_terminar()


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id) as DadosItem


func _empunhar(id: String, balas: int = -1) -> PilhaItem:
	var pilha: PilhaItem = PilhaItem.new(_item(id))
	pilha.municao = pilha.capacidade() if balas < 0 else balas
	_jogador.inventario.pilhas.clear()
	_jogador.inventario.equipados[DadosItem.Lugar.MAO] = pilha
	_jogador.inventario.mudou.emit()
	await _fisica(20)
	return pilha


## Um zumbi parado na frente do jogador, sem reagir.
func _alvo(longe: float) -> Zumbi:
	var zumbi: Zumbi = _horda.zumbis.filter(func(z: Zumbi) -> bool: return z.aparencia in LENTO.aparencias)[0]
	var centro: Vector3 = Estrada.ponto(0.27)
	var rumo: Vector3 = (Estrada.ponto(0.275) - centro).normalized()
	_jogador.sobrevivencia.vida = 100.0
	_jogador.sobrevivencia.stamina = 100.0
	await _levar(centro + Vector3.UP * 0.1, atan2(-rumo.x, -rumo.z))
	zumbi.renascer(LENTO, centro + rumo * longe + Vector3.UP * 0.1, Zumbi.Estado.PARADO)
	zumbi.rotation.y = atan2(rumo.x, rumo.z)
	zumbi.visible = true
	await _fisica(3)
	return zumbi


func _mirar_em(ponto: Vector3) -> void:
	var de: Vector3 = _olhos()
	_jogador.camera.guinada = atan2(-(ponto.x - de.x), -(ponto.z - de.z))
	_jogador.camera.inclinacao = atan2(ponto.y - de.y, Vector2(ponto.x - de.x, ponto.z - de.z).length())


func _testar_dados() -> void:
	print("Dados")
	for id: String in ["pistola", "revolver", "escopeta", "rifle"]:
		var fogo: DadosArmaFogo = _item(id).arma as DadosArmaFogo
		_checar(fogo != null and fogo.municao != null and fogo.coronhada != null, "%s tem munição e coronhada" % id)
	_checar(is_zero_approx(Tiro.chance_de_emperrar(40.0)) and Tiro.chance_de_emperrar(10.0) > 0.1,
		"só abaixo de 40 de durabilidade a arma engasga")


func _testar_tiro() -> void:
	print("Tiro")
	var pilha: PilhaItem = await _empunhar("pistola")
	var zumbi: Zumbi = await _alvo(8.0)
	Input.action_press(&"mirar")
	await _fisica(30)
	_mirar_em(zumbi.ponto_da_cabeca())
	var antes: float = zumbi.vida
	Input.action_press(&"atacar")
	await _fisica(3)
	_checar(_jogador.camera.lente.rotation.x > 0.01, "o recuo levanta a vista")
	Input.action_release(&"atacar")
	await _fisica(12)
	_checar(pilha.municao == pilha.capacidade() - 1, "cada tiro gasta uma bala")
	_checar(zumbi.vida <= antes - 40.0 * 2.0, "na cabeça dói muito mais (%.0f de vida perdida)" % (antes - zumbi.vida))
	_checar(absf(_jogador.camera.lente.rotation.x) < 0.01, "e ela volta sozinha para o lugar")
	_checar(pilha.durabilidade < 100.0, "atirar gasta a arma")
	var parado: float = _jogador.tiro.espalha()
	Input.action_release(&"mirar")
	await _fisica(40)
	_checar(_jogador.tiro.espalha() > parado, "sem mirar o tiro espalha mais")
	zumbi = await _alvo(3.5)
	await _empunhar("escopeta")
	_mirar_em(zumbi.global_position + Vector3.UP * 1.2)
	antes = zumbi.vida
	await _segurar(&"atacar", 2)
	_checar(antes - zumbi.vida > 17.0 * 2.0, "vários chumbos da escopeta acertam de perto")


func _testar_recarga() -> void:
	print("Recarga")
	var pilha: PilhaItem = await _empunhar("pistola", 0)
	_levar(Estrada.ponto(0.27) + Vector3.UP * 0.1, 0.0)
	_jogador.tiro.recarregar()
	_checar(not _jogador.tiro.recarregando(), "sem munição não recarrega")
	_jogador.inventario.adicionar(PilhaItem.new(_item("municao_pistola"), 10))
	await _segurar(&"recarregar", 2)
	_checar(_jogador.tiro.recarregando(), "o botão começa a recarga")
	_checar(pilha.municao == 0, "a bala só entra quando o carregador encaixa")
	await _fisica(150)
	_checar(pilha.municao == 8 and _jogador.inventario.contar(&"municao_pistola") == 2, "encheu e gastou da mochila")


func _testar_uma_a_uma() -> void:
	print("Bala por bala")
	var pilha: PilhaItem = await _empunhar("escopeta", 1)
	_jogador.inventario.adicionar(PilhaItem.new(_item("cartucho_escopeta"), 8))
	_jogador.tiro.recarregar()
	await _fisica(95)
	_checar(pilha.municao > 1 and pilha.municao < 5, "os cartuchos entram um de cada vez (%d)" % pilha.municao)
	_jogador.tiro.puxar_gatilho()
	var tinha: int = pilha.municao
	await _fisica(110)
	_checar(not _jogador.tiro.recarregando() and pilha.municao <= tinha + 1, "o gatilho interrompe a recarga")


func _testar_engasgo() -> void:
	print("Engasgo")
	var pilha: PilhaItem = await _empunhar("pistola")
	pilha.durabilidade = 1.5
	pilha.emperrada = true
	var balas: int = pilha.municao
	_jogador.tiro.puxar_gatilho()
	_checar(pilha.municao == balas, "emperrada não atira")
	_jogador.tiro.recarregar()
	_checar(_jogador.tiro.destravando, "recarregar destrava")
	await _fisica(70)
	_checar(not pilha.emperrada and pilha.municao == balas, "destravou sem perder munição")
	pilha.durabilidade = 0.3
	_jogador.tiro.puxar_gatilho()
	_checar(_jogador.inventario.na_mao() == pilha and pilha.durabilidade <= 0.0, "a arma acabada fica na mão, para o conserto")
	await _fisica(30)
	balas = pilha.municao
	_jogador.tiro.puxar_gatilho()
	_checar(pilha.municao == balas, "sem conserto ela não atira")


func _testar_pecas() -> void:
	print("Peças na arma")
	var pilha: PilhaItem = await _empunhar("pistola")
	var bolsa: Inventario = _jogador.inventario
	var largo: float = _jogador.tiro.espalha()
	for id: String in ["silenciador", "mira_ponto", "lanterna", "carregador_estendido"]:
		var peca: PilhaItem = PilhaItem.new(_item(id))
		bolsa.pilhas.append(peca)
		_checar(Oficina.instalar(bolsa, pilha, peca), "%s encaixa na pistola" % id)
	_checar(bolsa.pilhas.is_empty() and pilha.pecas.size() == 4, "as peças saíram da mochila e foram para a arma")
	var lamina: PilhaItem = PilhaItem.new(_item("lamina_reforcada"))
	_checar(not Oficina.instalar(bolsa, pilha, lamina), "lâmina não serve em pistola")
	_checar(pilha.capacidade() == 15, "o carregador estendido leva 15 balas")
	_checar(pilha.fator(&"barulho") < 0.5, "o silenciador abafa o tiro")
	_checar(_jogador.tiro.espalha() < largo, "a mira melhora a precisão")
	await _segurar(&"lanterna", 2)
	_checar(_jogador.tiro.lanterna_acesa(), "a lanterna acende")
	pilha.municao = 15
	Oficina.remover(bolsa, pilha, pilha.peca(DadosPeca.Tipo.CARREGADOR))
	_checar(pilha.municao == 8 and bolsa.contar(&"municao_pistola") == 7, "tirar o carregador maior devolve as balas")
	var dura: float = pilha.peca(DadosPeca.Tipo.SILENCIADOR).durabilidade
	await _segurar(&"atacar", 2)
	_checar(pilha.peca(DadosPeca.Tipo.SILENCIADOR).durabilidade < dura, "o silenciador se gasta a cada tiro")
	var facao: PilhaItem = await _empunhar("facao")
	_checar(Oficina.instalar(bolsa, facao, lamina), "a lâmina reforçada serve no facão")


func _testar_troca() -> void:
	print("Trocar de arma")
	await _empunhar("taco")
	_jogador.inventario.pilhas.append(PilhaItem.new(_item("machado")))
	await _segurar(&"trocar_arma", 2)
	_checar(_jogador.inventario.na_mao().item.id == &"machado", "o botão passa para a próxima arma")
	await _segurar(&"trocar_arma", 2)
	_checar(_jogador.inventario.na_mao().item.id == &"taco", "e volta para a primeira")
	for id: String in ["taco", "machado", "facao"]:
		await _empunhar(id)
		var zumbi: Zumbi = await _alvo(1.2)
		var antes: float = zumbi.vida
		_jogador.combate.atacar()
		await _fisica(70)
		_checar(zumbi.vida < antes or zumbi.morto(), "%s acerta (%.0f)" % [id, antes - zumbi.vida])


func _testar_arremesso() -> void:
	print("Molotov")
	var zumbi: Zumbi = await _alvo(7.0)
	await _empunhar("molotov")
	_mirar_em(zumbi.global_position + Vector3.UP * 0.9)
	Input.action_press(&"mirar")
	await _fisica(20)
	_checar(_jogador.find_children("*", "Arremesso", true, false).any(func(a: Node3D) -> bool: return a.visible), "mirando aparece a curva")
	await _segurar(&"atacar", 2)
	Input.action_release(&"mirar")
	await _fisica(110)
	_checar(_jogador.inventario.na_mao() == null, "o molotov saiu da mão")
	var fogos: Array[Node] = _area.find_children("*", "Fogo", true, false)
	_checar(fogos.size() == 1, "pegou fogo onde quebrou")
	if fogos.is_empty():
		return
	var antes: float = zumbi.vida
	zumbi.global_position = (fogos[0] as Node3D).global_position
	await _fisica(90)
	_checar(zumbi.vida < antes or zumbi.morto(), "o fogo queima o zumbi")
	(fogos[0] as Node).queue_free()
	await _fisica(3)


func _testar_despertador() -> void:
	print("Despertador")
	var zumbi: Zumbi = await _alvo(14.0)
	zumbi.rotation.y += PI
	await _empunhar("despertador")
	_jogador.camera.guinada += PI * 0.5
	_jogador.camera.inclinacao = -0.3
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	await _segurar(&"atacar", 2)
	var foi: bool = false
	for vez: int in 330:
		await _fisica(1)
		foi = foi or zumbi.estado == Zumbi.Estado.INVESTIGANDO
	var jogados: Array[Node] = _area.find_children("*", "Arremessado", true, false)
	_checar(jogados.size() == 1, "o despertador fica no chão tocando")
	_checar(foi, "e atrai o zumbi para longe")
	zumbi.process_mode = Node.PROCESS_MODE_DISABLED

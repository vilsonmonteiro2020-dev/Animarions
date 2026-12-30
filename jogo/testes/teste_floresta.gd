extends TesteBase
## Floresta: chão, mata, jipe, zumbis, poças e a ida e volta pelo menu.

const CENA: PackedScene = preload("res://mundo/floresta/floresta.tscn")

var _floresta: Floresta
## Zumbi comum que bate, mas não agarra: o agarrão tem teste próprio.
var _manso: DadosZumbi = (load("res://zumbis/lento.tres") as DadosZumbi).duplicate() as DadosZumbi


func _ready() -> void:
	await _preparar(CENA)
	_floresta = _area as Floresta
	# Em máquina lenta o jogo baixaria a qualidade no meio do teste.
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	# Mapa e jipe se conferem sem ninguém atacando no meio.
	for zumbi: Zumbi in _floresta.horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	_manso.chance_de_agarrar = 0.0
	_floresta.horda.set_physics_process(false)
	await _testar_mapa()
	await _testar_jipe()
	await _testar_zumbis()
	await _testar_golpes()
	await _testar_maos()
	await _testar_efeitos()
	_testar_menu()
	await _testar_morte()
	_terminar()


func _testar_mapa() -> void:
	print("Mapa")
	var terreno: Terreno = _floresta.get_node(^"Terreno")
	_checar(_jogador.is_on_floor(), "o jogador começa de pé no chão")
	_checar(_floresta.mata.arvores > 250, "a mata tem %d árvores" % _floresta.mata.arvores)
	var plana: bool = true
	for passo: int in 60:
		var lugar: Vector3 = Estrada.ponto(passo / 60.0)
		plana = plana and absf(terreno.altura(Vector2(lugar.x, lugar.z))) < 0.05
	_checar(plana, "a estrada é plana na volta inteira")
	var morro: Vector2 = Vector2(2.0, 2.0)
	await _levar(Vector3(morro.x, terreno.altura(morro) + 0.3, morro.y), 0.0)
	await _fisica(40)
	_quase(_jogador.global_position.y, terreno.altura(morro), 0.12, "o chão que se vê é o chão em que se pisa")


func _testar_jipe() -> void:
	print("Jipe")
	var jipe: Jipe = _floresta.jipe
	var antes: float = jipe.volta
	await _fisica(240)
	_checar(jipe.volta != antes and jipe.velocidade > 5.0, "o jipe anda sozinho")
	_checar(_floresta.is_editable_instance(jipe.get_node(^"Modelo")), "o jipe mantém as cores no jogo exportado")
	_checar(jipe._nos_das_rodas.size() == 4, "as quatro rodas giram")
	_checar(jipe.find_children("*", "SpotLight3D", true, false).size() == 2, "os dois faróis estão acesos")
	await _levar(jipe.to_global(Vector3(0.0, 0.05, -8.0)), 0.0)
	await _fisica(120)
	_checar(jipe.velocidade == 0.0, "para quando há alguém na frente")
	var folga: float = -jipe.to_local(_jogador.global_position).z
	_checar(folga > 2.4, "para antes de encostar (%.1f m)" % folga)
	await _levar(Vector3(2.0, 1.5, 2.0), 0.0)
	await _fisica(120)
	_checar(jipe.velocidade > 1.0, "volta a andar com a estrada livre")


## Deixa só um zumbi no mapa, na clareira da estrada, olhando para o jogador a esta distância.
func _duelo(longe: float) -> Zumbi:
	for outro: Zumbi in _floresta.horda.zumbis:
		outro.process_mode = Node.PROCESS_MODE_DISABLED
	_floresta.jipe.process_mode = Node.PROCESS_MODE_DISABLED
	_floresta.jipe.velocidade = 0.0
	var zumbi: Zumbi = _floresta.horda.zumbis.filter(func(z: Zumbi) -> bool: return z.aparencia == &"faminto")[0]
	var centro: Vector3 = Estrada.ponto(0.27)
	var rumo: Vector3 = (Estrada.ponto(0.275) - centro).normalized()
	await _levar(centro + Vector3.UP * 0.1, 0.0)
	zumbi.global_position = centro + rumo * longe + Vector3.UP * 0.1
	zumbi.rotation.y = atan2(rumo.x, rumo.z)
	zumbi.reset_physics_interpolation()
	zumbi.renascer(_manso, zumbi.global_position, Zumbi.Estado.PARADO)
	zumbi._tempo = 60.0
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	return zumbi


func _testar_zumbis() -> void:
	print("Zumbis")
	var horda: Horda = _floresta.horda
	_checar(horda.zumbis.size() > 5, "há zumbis por perto (%d)" % horda.zumbis.size())
	var pintados: bool = true
	for zumbi: Zumbi in horda.zumbis:
		for no: Node in zumbi.find_children("*", "MeshInstance3D", true, false):
			var tinta: Material = (no as MeshInstance3D).material_override
			var foto: Variant = null
			if tinta is BaseMaterial3D:
				foto = (tinta as BaseMaterial3D).albedo_texture
			elif tinta is ShaderMaterial:
				foto = (tinta as ShaderMaterial).get_shader_parameter(&"cor")
			pintados = pintados and foto is Texture2D
	_checar(pintados, "todos têm pele e roupa pintadas")

	var zumbi: Zumbi = await _duelo(6.0)
	await _fisica(80)
	_checar(zumbi.estado == Zumbi.Estado.PERSEGUINDO, "quem vê o jogador passa a perseguir")
	var antes: float = zumbi.global_position.distance_to(_jogador.global_position)
	await _fisica(90)
	var depois: float = zumbi.global_position.distance_to(_jogador.global_position)
	_checar(depois < antes - 0.8, "e chega perto (%.1f m para %.1f m)" % [antes, depois])
	_checar(zumbi.dados.rapidez_perseguindo < _jogador.dados.velocidade_andar, "dá para fugir andando")
	var vida: float = _jogador.sobrevivencia.vida
	await _fisica(420)
	_checar(_jogador.sobrevivencia.vida < vida - 8.0, "o ataque tira vida")
	_checar(depois > 0.6 and zumbi.global_position.distance_to(_jogador.global_position) > 0.45, "sem atravessar o jogador")

	zumbi = await _duelo(1.0)
	zumbi._atacar()
	vida = _jogador.sobrevivencia.vida
	await _fisica(4)
	await _levar(Estrada.ponto(0.25), 0.0)
	await _fisica(60)
	_checar(_jogador.sobrevivencia.vida > vida - 5.0, "quem se afasta a tempo escapa do golpe")

	zumbi = await _duelo(7.0)
	zumbi.rotation.y += PI
	await _fisica(60)
	_checar(zumbi.estado == Zumbi.Estado.PARADO, "de costas, não percebe quem está parado")

	zumbi = await _duelo(12.0)
	zumbi.dados = zumbi.dados.duplicate() as DadosZumbi
	zumbi.dados.memoria = 0.5
	zumbi.estado = Zumbi.Estado.PERSEGUINDO
	await _levar(Vector3(0.0, 1.5, 0.0), 0.0)
	await _fisica(90)
	_checar(zumbi.estado != Zumbi.Estado.PERSEGUINDO, "perde o interesse quando o jogador some")

	zumbi = await _duelo(12.0)
	var jipe: Jipe = _floresta.jipe
	jipe.process_mode = Node.PROCESS_MODE_INHERIT
	jipe.jogador = null
	jipe.volta = 0.262
	jipe.velocidade = jipe.rapidez
	zumbi.global_position = Estrada.ponto(0.275) + Vector3.UP * 0.1
	await _levar(Vector3(0.0, 1.5, 0.0), 0.0)
	await _fisica(70)
	_checar(zumbi.estado == Zumbi.Estado.CAIDO, "o jipe atropela e derruba")
	jipe.jogador = _jogador
	zumbi._tempo = 0.1
	await _fisica(20)
	_checar(zumbi.estado != Zumbi.Estado.CAIDO, "o zumbi levanta de novo")
	for outro: Zumbi in horda.zumbis:
		outro.process_mode = Node.PROCESS_MODE_DISABLED


func _golpear(vezes: int = 1) -> void:
	for vez: int in vezes:
		_jogador.sobrevivencia.stamina = 100.0
		_jogador.combate.atacar()
		await _fisica(65)


func _testar_golpes() -> void:
	print("Golpes")
	var cano: DadosItem = load("res://itens/dados/cano.tres")
	var faca: DadosItem = load("res://itens/dados/faca_cozinha.tres")
	var zumbi: Zumbi = await _duelo(1.0)
	zumbi.dados = zumbi.dados.duplicate() as DadosZumbi
	zumbi.dados.dano = 0.0
	zumbi.dados.chance_de_morder = 0.0
	_jogador.sobrevivencia.vida = 100.0
	var rumo: Vector3 = zumbi.global_position - _jogador.global_position
	_jogador.camera.guinada = atan2(-rumo.x, -rumo.z)
	# Mira no peito: na cabeça o dano dobra.
	_jogador.camera.inclinacao = -0.6
	var folego: float = _jogador.sobrevivencia.stamina
	_jogador.combate.atacar()
	await _fisica(20)
	_checar(is_equal_approx(zumbi.vida, 86.0), "o soco machuca o zumbi (%.0f)" % zumbi.vida)
	_checar(_jogador.sobrevivencia.stamina < folego - 3.0, "bater cansa")
	await _fisica(40)

	zumbi.global_position = _jogador.global_position - rumo
	zumbi.estado = Zumbi.Estado.PARADO
	zumbi.vida = 100.0
	await _golpear()
	_checar(zumbi.vida == 100.0, "não acerta quem está atrás")

	_jogador.inventario.adicionar(PilhaItem.new(cano))
	await _quadros(2)
	_checar(_jogador.inventario.arma() == cano.arma, "a primeira arma vai direto para a mão, sem nível nem fase")
	_checar(_jogador.camera.maos.find_children("*", "ArmaNaMao", true, false).size() == 1
		and _jogador.camera.maos._arma._malha != null, "o cano aparece na mão")
	_jogador.inventario.adicionar(PilhaItem.new(faca))
	await _quadros(2)
	_checar(_jogador.inventario.arma() == cano.arma, "a segunda arma espera na mochila")
	_jogador.usar(_jogador.inventario.pilhas.filter(func(p: PilhaItem) -> bool: return p.item == faca)[0] as PilhaItem)
	_checar(_jogador.inventario.arma() == faca.arma and _jogador.inventario.tem(&"cano"), "dá para trocar de arma na mochila")
	_jogador.usar(_jogador.inventario.pilhas.filter(func(p: PilhaItem) -> bool: return p.item == cano)[0] as PilhaItem)

	var golpes: int = 0
	while not zumbi.morto() and golpes < 6:
		zumbi.global_position = _jogador.global_position + rumo
		await _golpear()
		golpes += 1
	_checar(golpes == 2 or golpes == 3, "o cano mata em até três golpes no corpo (%d)" % golpes)
	await _fisica(120)
	_checar(zumbi.quanto_caido() == 1.0 and zumbi._colisao.disabled, "o morto fica no chão e não atrapalha a passagem")
	_checar(not zumbi.is_physics_processing(), "e para de gastar processamento")
	zumbi.derrubar(_jogador.global_position)
	_checar(zumbi.morto(), "nem o jipe o levanta")


func _testar_maos() -> void:
	print("Mãos")
	var maos: MaosPrimeiraPessoa = _jogador.camera.maos
	await _quadros(10)
	_checar(maos.visible, "as mãos aparecem")
	maos.olhar(Vector2(3.0, 0.0) * 0.016, 0.016)
	maos.animar(0.0, 0.0, 0.05)
	var atraso: float = maos._atraso.x
	for quadro: int in 60:
		maos.animar(0.0, 0.0, 0.016)
	_checar(absf(atraso) > 0.005 and absf(maos._atraso.x) < 0.002, "ficam para trás no giro e voltam ao lugar")
	_jogador.pegou.emit(_jogador.global_position + Vector3.UP)
	_checar(maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.ALCANCAR, "a mão se estica para pegar")
	_jogador.consumiu.emit(load("res://itens/dados/agua_limpa.tres") as DadosItem)
	_checar(maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.BOCA, "leva a bebida à boca")
	_jogador.consumiu.emit(load("res://itens/dados/bandagem.tres") as DadosItem)
	_checar(maos.gesto_atual() == MaosPrimeiraPessoa.Gesto.ENFAIXAR, "enrola a bandagem no braço")
	var ossos: EsqueletoHumano = maos._ossos
	for lado: int in 2:
		var ponta: Vector3 = ossos._juntas_do_dedo(lado, 3, 1.0)[3]
		var palma: Vector3 = (ossos.repouso("mao_" + EsqueletoHumano.LADOS[lado])
			+ ossos.repouso("dedo31_" + EsqueletoHumano.LADOS[lado])) * 0.5
		_checar(ponta.distance_to(palma) < 0.06, "com o punho fechado, os dedos encostam na palma")
	_checar(_jogador.molhado > 0.5, "a chuva molha o personagem")


func _testar_morte() -> void:
	print("Morte")
	var zumbi: Zumbi = await _duelo(1.0)
	_jogador.sobrevivencia.vida = 5.0
	zumbi._atacar()
	await _fisica(60)
	_checar(_jogador.sobrevivencia.morto(), "um golpe mata quem está quase sem vida")
	_checar(_interface.mensagem.visible, "aparece a tela de morte com a opção de tentar de novo")


func _testar_efeitos() -> void:
	print("Efeitos")
	var espelho: Espelho = _floresta.get_node(^"%Espelho")
	_checar(espelho.ligado(), "as poças refletem a cena na qualidade média")
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.BAIXA)
	_checar(not espelho.ligado(), "na baixa, o reflexo caro desliga")
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	_checar(_floresta.clima.fora == 1.0 and _floresta.clima.chovendo(), "chove no mapa inteiro")
	Configuracoes.definir(&"neblina", false)
	_checar(not _floresta.mata._bruma.visible, "desligar a neblina tira a bruma das árvores")
	Configuracoes.definir(&"neblina", true)
	Configuracoes.definir(&"chuva_forte", false)
	_checar(not _floresta.jipe._borrifo.visible, "sem chuva, as rodas não jogam água")
	await _quadros(2)


func _testar_menu() -> void:
	print("Menu")
	_checar(_interface.menu.find_children("MENU_IR_*", "Button", true, false).size() == 2, "o menu oferece os outros dois lugares")
	_checar(ResourceLoader.exists(MenuPausa.HOSPITAL) and ResourceLoader.exists(MenuPausa.FLORESTA), "os dois destinos existem")

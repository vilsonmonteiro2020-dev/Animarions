extends TesteBase
## Floresta: chão, mata, jipe, zumbis, poças e a ida e volta pelo menu.

const CENA: PackedScene = preload("res://mundo/floresta/floresta.tscn")

var _floresta: Floresta


func _ready() -> void:
	await _preparar(CENA)
	_floresta = _area as Floresta
	# Em máquina lenta o jogo baixaria a qualidade no meio do teste.
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	# Mapa e jipe se conferem sem ninguém atacando no meio.
	for zumbi: Zumbi in _floresta.horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	await _testar_mapa()
	await _testar_jipe()
	await _testar_zumbis()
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
	var zumbi: Zumbi = _floresta.horda.zumbis[0]
	var centro: Vector3 = Estrada.ponto(0.27)
	var rumo: Vector3 = (Estrada.ponto(0.275) - centro).normalized()
	await _levar(centro + Vector3.UP * 0.1, 0.0)
	zumbi.global_position = centro + rumo * longe + Vector3.UP * 0.1
	zumbi.rotation.y = atan2(rumo.x, rumo.z)
	zumbi.reset_physics_interpolation()
	zumbi.estado = Zumbi.Estado.PARADO
	zumbi._tempo = 60.0
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	return zumbi


func _testar_zumbis() -> void:
	print("Zumbis")
	var horda: Horda = _floresta.horda
	_checar(horda.zumbis.size() == 14, "há 14 zumbis espalhados")
	var pintados: bool = true
	for zumbi: Zumbi in horda.zumbis:
		for no: Node in zumbi.find_children("*", "MeshInstance3D", true, false):
			var tinta: StandardMaterial3D = (no as MeshInstance3D).material_override as StandardMaterial3D
			pintados = pintados and tinta != null and tinta.albedo_texture != null
	_checar(pintados, "todos têm pele e roupa pintadas")
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.BAIXA)
	var ativos: int = horda.zumbis.filter(func(z: Zumbi) -> bool: return z.visible).size()
	_checar(ativos == Horda.LIMITE[0], "na qualidade baixa ficam só %d" % ativos)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)

	var zumbi: Zumbi = await _duelo(6.0)
	await _fisica(40)
	_checar(zumbi.estado == Zumbi.Estado.PERSEGUINDO, "quem vê o jogador passa a perseguir")
	var antes: float = zumbi.global_position.distance_to(_jogador.global_position)
	await _fisica(90)
	var depois: float = zumbi.global_position.distance_to(_jogador.global_position)
	_checar(depois < antes - 0.8, "e chega perto (%.1f m para %.1f m)" % [antes, depois])
	_checar(zumbi.dados.rapidez_perseguindo < _jogador.dados.velocidade_andar, "dá para fugir andando")
	var vida: float = _jogador.sobrevivencia.vida
	await _fisica(300)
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
	_checar(_interface.menu.na_floresta(), "o menu sabe que está na floresta")
	_checar(ResourceLoader.exists(MenuPausa.HOSPITAL) and ResourceLoader.exists(MenuPausa.FLORESTA), "os dois destinos existem")

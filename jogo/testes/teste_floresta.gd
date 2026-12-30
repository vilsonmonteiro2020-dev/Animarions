extends TesteBase
## Floresta: chão, mata, jipe, dinossauros, poças e a ida e volta pelo menu.

const CENA: PackedScene = preload("res://mundo/floresta/floresta.tscn")

var _floresta: Floresta


func _ready() -> void:
	await _preparar(CENA)
	_floresta = _area as Floresta
	# Em máquina lenta o jogo baixaria a qualidade no meio do teste.
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	await _testar_mapa()
	await _testar_jipe()
	await _testar_bichos()
	await _testar_efeitos()
	_testar_menu()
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


func _testar_bichos() -> void:
	print("Dinossauros")
	for nome: String in ["TRex", "Raptor"]:
		var bicho: Dinossauro = _floresta.get_node("%" + nome)
		_checar(bicho._peles.size() >= 4, "%s tem %d peças, cada uma com sua cor" % [nome, bicho._peles.size()])
		_checar(_floresta.is_editable_instance(bicho.get_node(^"Modelo")), "%s mantém as cores no jogo exportado" % nome)
		bicho.alvos = [_jogador]
		await _levar(bicho.to_global(Vector3(5.0, 0.3, 6.0)), 0.0)
		await _fisica(200)
		_checar(bicho.olhar > 0.3, "%s vira a cabeça para o jogador" % nome)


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

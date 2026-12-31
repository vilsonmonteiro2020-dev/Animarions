class_name InterfaceJogo
extends CanvasLayer
## Liga o jogador à HUD, aos controles de toque, às telas e ao menu de pausa.

signal pular_cena
## Terminou de dormir.
signal acordou

@export var jogador: Jogador

var _em_cena: bool = false

@onready var visao: EfeitosVisao = %EfeitosVisao
@onready var controles: ControlesToque = %ControlesToque
@onready var hud: Hud = %Hud
@onready var menu: MenuPausa = %MenuPausa
@onready var inventario: TelaInventario = %TelaInventario
@onready var bancada: TelaBancada = %TelaBancada
@onready var veiculo: TelaVeiculo = %TelaVeiculo
@onready var ligacao: TelaLigacao = %TelaLigacao
@onready var painel: PainelDirecao = %PainelDirecao
@onready var mini_mapa: MiniMapa = %MiniMapa
@onready var mapa: TelaMapa = %TelaMapa
@onready var conversa: TelaConversa = %TelaConversa
@onready var troca: TelaTroca = %TelaTroca
@onready var documento: TelaDocumento = %TelaDocumento
@onready var mensagem: TelaMensagem = %TelaMensagem
@onready var _pular: Button = %PularCena
@onready var _legenda: Label = %Legenda


func _ready() -> void:
	add_to_group(&"interface_jogo")
	visao.corpo = jogador.sobrevivencia
	hud.iniciar(jogador)
	(%Agarrao as TelaAgarrao).jogador = jogador
	inventario.iniciar(jogador)
	bancada.jogador = jogador
	veiculo.jogador = jogador
	ligacao.jogador = jogador
	painel.jogador = jogador
	conversa.jogador = jogador
	conversa.troca = troca
	troca.jogador = jogador
	(%LadoDoTiro as LadoDoTiro).iniciar(jogador)
	jogador.conversa_aberta.connect(conversa.mostrar)
	jogador.ouviu_fala.connect(hud.mostrar_fala)
	mini_mapa.jogador = jogador
	jogador.veiculo_aberto.connect(veiculo.mostrar)
	jogador.fiacao_aberta.connect(_mexer_nos_fios)
	ligacao.fechou.connect(func() -> void: controles.oculto = _em_cena)
	jogador.volante_mudou.connect(_ao_mudar_volante)
	controles.oferecer.call_deferred(&"mapa", tem_mapa())
	jogador.bancada_aberta.connect(func(_onde: Bancada) -> void: bancada.mostrar())
	jogador.inventario.mudou.connect(_ao_mudar_arma)
	jogador.tiro.mudou.connect(_ao_mudar_arma)
	_ao_mudar_arma.call_deferred()
	menu.iniciar(controles, jogador)
	jogador.aviso.connect(hud.mostrar_aviso)
	jogador.estado_mudou.connect(_ao_mudar_estado)
	jogador.recipiente_aberto.connect(inventario.mostrar)
	jogador.documento_aberto.connect(documento.mostrar)
	jogador.dormir_pedido.connect(_dormir)
	jogador.sobrevivencia.morreu.connect(_ao_morrer)
	jogador.detector.foco_mudou.connect(_ao_mudar_foco)
	_pular.pressed.connect(pular_cena.emit)
	_pular.visible = false
	_legenda.modulate.a = 0.0


func _process(_delta: float) -> void:
	if (Input.is_action_just_pressed(&"mochila") and not get_tree().paused
			and not jogador.bloqueado
			and TelaModal.quadro_fechamento != Engine.get_process_frames()):
		inventario.mostrar()
	elif Input.is_action_just_pressed(&"mapa") and tem_mapa() and not get_tree().paused and not jogador.bloqueado \
			and TelaModal.quadro_fechamento != Engine.get_process_frames():
		mapa.mostrar()


## Só a cidade tem mapa.
func tem_mapa() -> bool:
	return get_parent() is Cidade


## Durante uma cena, some com HUD e controles e oferece o botão de pular.
func modo_cena(ligado: bool) -> void:
	_em_cena = ligado
	hud.visible = not ligado
	%PontoMira.visible = not ligado
	controles.oculto = ligado
	_pular.visible = ligado
	Entrada.em_cena = ligado
	Entrada.atualizar_mouse()


func legenda(chave: StringName) -> void:
	_legenda.text = chave
	var animacao: Tween = create_tween()
	animacao.tween_property(_legenda, ^"modulate:a", 1.0, 0.4)
	animacao.tween_interval(2.6)
	animacao.tween_property(_legenda, ^"modulate:a", 0.0, 0.6)


## As pessoas do mundo, para as telas de conversa, troca, mapa e diário.
func acompanhar_gente(gente: Gente, missoes: Missoes, encontros: Encontros, gps: Gps) -> void:
	conversa.gente = gente
	conversa.missoes = missoes
	conversa.encontros = encontros
	conversa.gps = gps
	troca.gente = gente
	mapa.gente = gente
	mapa.missoes = missoes
	inventario.gente = gente
	inventario.missoes = missoes
	missoes.avancou.connect(func(missao: DadosMissao) -> void: hud.mostrar_recado(tr(&"AVISO_MISSAO_PRONTA") % tr(missao.texto())))
	gente.reputacao.mudou.connect(func(grupo: StringName, quanto: int) -> void:
		if absi(quanto) >= 3:
			hud.mostrar_recado(tr(&"AVISO_FAMA_SUBIU" if quanto > 0 else &"AVISO_FAMA_CAIU") % tr("GRUPO_" + String(grupo).to_upper())))


func acompanhar_objetivos(objetivos: Objetivos) -> void:
	inventario.objetivos = objetivos
	hud.acompanhar_objetivos(objetivos)


func _dormir() -> void:
	jogador.bloqueado = true
	controles.oculto = true
	var animacao: Tween = create_tween()
	animacao.tween_property(visao, ^"palpebra", 1.0, 1.2)
	await animacao.finished
	var corpo: Sobrevivencia = jogador.sobrevivencia
	var horas: float = ceilf(corpo.dados.horas_para_dormir_tudo * (100.0 - corpo.sono) / 100.0)
	corpo.passar_minutos(horas * 60.0, true)
	TempoJogo.avancar(horas * 60.0)
	if corpo.morto():
		return
	animacao = create_tween()
	animacao.tween_interval(0.8)
	animacao.tween_property(visao, ^"palpebra", 0.0, 1.2)
	await animacao.finished
	jogador.bloqueado = false
	controles.oculto = false
	hud.mostrar_aviso(&"AVISO_ACORDOU")
	acordou.emit()


func _ao_morrer(causa: StringName) -> void:
	jogador.bloqueado = true
	Sons.tocar(&"dor")
	mensagem.pode_voltar = false
	mensagem.mostrar(&"MORTE_TITULO", causa, {&"MORTE_TENTAR": _recomecar})


func _recomecar() -> void:
	if tem_mapa():
		Partida.voltar_a_cama()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _ao_mudar_estado() -> void:
	controles.marcar(&"correr", jogador.correndo)
	controles.marcar(&"agachar", jogador.agachado)
	controles.marcar(&"mirar", jogador.mirando)
	hud.marcar_mirando(jogador.mirando)


## O botão da lanterna só existe para quem tem uma presa na arma.
func _ao_mudar_arma() -> void:
	var arma: PilhaItem = jogador.tiro.arma()
	controles.oferecer(&"lanterna", arma != null and arma.peca(DadosPeca.Tipo.LANTERNA) != null)
	controles.marcar(&"lanterna", jogador.tiro.lanterna_acesa())


func _mexer_nos_fios(carro: VeiculoVivo) -> void:
	controles.oculto = true
	ligacao.mostrar(carro)


## No carro não há mira nem munição na tela; os pedais tomam o lugar dos golpes.
func _ao_mudar_volante() -> void:
	var no_carro: bool = jogador.dirigindo != null
	controles.dirigindo = no_carro
	hud.no_carro = no_carro
	%PontoMira.visible = not no_carro
	if no_carro:
		_ouvir_motor(jogador.dirigindo)
		hud.mostrar_ajuda_do_carro()


func _ouvir_motor(carro: VeiculoVivo) -> void:
	var marcar: Callable = func() -> void:
		controles.marcar(&"ligar_motor", carro.ligado)
		controles.marcar(&"farol", carro.farol)
		controles.marcar(&"radio", carro.radio)
	if not carro.has_meta(&"no_painel"):
		carro.set_meta(&"no_painel", true)
		carro.motor_mudou.connect(marcar)
	marcar.call()


func _ao_mudar_foco(alvo: Interagivel) -> void:
	controles.marcar(&"interagir", alvo != null)
	hud.mostrar_acao(jogador.detector.texto)

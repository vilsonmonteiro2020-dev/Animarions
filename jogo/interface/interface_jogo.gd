class_name InterfaceJogo
extends CanvasLayer
## Liga o jogador à HUD, aos controles de toque, às telas e ao menu de pausa.

signal pular_cena
## Terminou de dormir.
signal acordou

@export var jogador: Jogador

var abrigo: Abrigo
var medidor: Medidor = Medidor.new()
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
	_criar_medidor()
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


func _criar_medidor() -> void:
	medidor.jogador = jogador
	medidor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	medidor.grow_horizontal = Control.GROW_DIRECTION_BOTH
	medidor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(medidor)
	menu.medir.connect(func() -> void:
		if jogador.bloqueado or jogador.dirigindo != null:
			hud.mostrar_aviso(&"AVISO_MEDIR_AGORA_NAO")
			return
		controles.oculto = true
		medidor.comecar())
	medidor.interrompida.connect(func() -> void:
		controles.oculto = false
		hud.mostrar_aviso(&"AVISO_MEDIR_PAROU"))
	medidor.terminou.connect(_mostrar_medida)


func _mostrar_medida(relatorio: String, melhor: int) -> void:
	controles.oculto = false
	var conselho: String = tr(&"MEDIDOR_NENHUMA") if melhor < 0 else tr(&"MEDIDOR_MELHOR") % tr(Medidor.NOMES[melhor])
	mensagem.pode_voltar = true
	mensagem.mostrar(&"MEDIDOR_TITULO", relatorio + "\n\n" + conselho, {
		&"MEDIDOR_USAR": func() -> void:
			Configuracoes.definir(&"qualidade", maxi(melhor, 0))
			Configuracoes.salvar()
			mensagem.fechar(),
		&"MEDIDOR_COPIAR": func() -> void: DisplayServer.clipboard_set(relatorio),
		&"MENU_VOLTAR": mensagem.fechar,
	})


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


func acompanhar_abrigo(novo: Abrigo) -> void:
	abrigo = novo
	conversa.abrigo = novo
	mapa.abrigo = novo
	inventario.abrigo = novo
	(%BarraMontagem as BarraMontagem).acompanhar(novo.montador)


func acompanhar_objetivos(objetivos: Objetivos) -> void:
	inventario.objetivos = objetivos
	hud.acompanhar_objetivos(objetivos)


func _dormir() -> void:
	var cidade: Cidade = get_parent() as Cidade
	if cidade != null and cidade.em_perigo():
		hud.mostrar_aviso(&"AVISO_DORMIR_PERIGO")
		return
	jogador.bloqueado = true
	controles.oculto = true
	var animacao: Tween = create_tween()
	animacao.tween_property(visao, ^"palpebra", 1.0, 1.2)
	await animacao.finished
	var corpo: Sobrevivencia = jogador.sobrevivencia
	var horas: float = ceilf(corpo.dados.horas_para_dormir_tudo * (100.0 - corpo.sono) / 100.0)
	# Mal protegido, a noite pode acabar antes da hora.
	var visita: bool = abrigo != null and not cidade.hospital.dentro(jogador.global_position) \
		and _pega_noite(horas) and randf() < abrigo.risco(jogador.global_position)
	if visita:
		horas = maxf(floorf(horas * randf_range(0.35, 0.75)), 1.0)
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
	if visita:
		# O ponto de volta é gravado antes de os mortos chegarem.
		acordou.emit()
		abrigo.visita()
		hud.mostrar_aviso(&"AVISO_ACORDOU_VISITA")
		return
	hud.mostrar_aviso(&"AVISO_ACORDOU")
	acordou.emit()


## O sono, a partir de agora, passa pela noite?
func _pega_noite(horas: float) -> bool:
	for vez: int in int(horas) + 1:
		var hora: int = floori(TempoJogo.minutos / 60.0 + vez) % 24
		if hora < 5 or hora >= 20:
			return true
	return false


func _ao_morrer(causa: StringName) -> void:
	jogador.bloqueado = true
	Sons.tocar(&"dor")
	mensagem.pode_voltar = false
	var acabou: bool = tem_mapa() and Partida.dificuldade.permanente
	if tem_mapa():
		# Já: fechar o jogo nesta tela não desfaz a morte.
		Partida.voltar_a_cama()
	if acabou:
		mensagem.mostrar(&"MORTE_FIM_TITULO", causa, {&"MENU_INICIAL": menu.ir_ao_inicio.bind(false)})
		return
	mensagem.mostrar(&"MORTE_TITULO", causa, {&"MORTE_TENTAR": _recomecar, &"MENU_INICIAL": menu.ir_ao_inicio.bind(false)})


func _recomecar() -> void:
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

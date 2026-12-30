class_name TelaVeiculo
extends TelaOficina
## Diante do capô: o estado de cada peça, os consertos, as melhorias e o alarme.

const BOM: Color = Color(0.62, 0.85, 0.50)
const MEDIO: Color = Color(0.95, 0.76, 0.32)

var _veiculo: VeiculoVivo
var _pecas: VBoxContainer
var _servicos: VBoxContainer
var _aviso: Label
var _alarme: Button


func _ready() -> void:
	super()
	var tudo: VBoxContainer = VBoxContainer.new()
	tudo.custom_minimum_size = Vector2(1080.0, 0.0)
	_painel.add_child(tudo)
	var topo: HBoxContainer = HBoxContainer.new()
	topo.add_theme_constant_override(&"separation", 8)
	tudo.add_child(topo)
	var titulo: Label = _rotulo(&"VEICULO_TITULO", 26)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(titulo)
	_alarme = _botao(&"VEICULO_ALARME", _armar)
	topo.add_child(_alarme)
	topo.add_child(_botao(&"MENU_FECHAR", fechar))
	var meio: HBoxContainer = HBoxContainer.new()
	meio.custom_minimum_size.y = 430.0
	meio.add_theme_constant_override(&"separation", 22)
	tudo.add_child(meio)
	_pecas = VBoxContainer.new()
	_pecas.custom_minimum_size.x = 260.0
	_pecas.add_theme_constant_override(&"separation", 7)
	meio.add_child(_pecas)
	var coluna: VBoxContainer = _coluna(&"VEICULO_DICA")
	meio.add_child(coluna)
	_servicos = _lista_rolavel(coluna)
	_aviso = _rotulo("", 20)
	_aviso.modulate = Color(1.0, 0.78, 0.35)
	tudo.add_child(_aviso)


func mostrar(veiculo: VeiculoVivo) -> void:
	_veiculo = veiculo
	_aviso.text = ""
	_atualizar()
	abrir()
	_alarme.grab_focus()


func _atualizar() -> void:
	for lista: VBoxContainer in [_pecas, _servicos]:
		for antigo: Node in lista.get_children():
			lista.remove_child(antigo)
			antigo.queue_free()
	var estado: EstadoVeiculo = _veiculo.estado
	for peca: StringName in EstadoVeiculo.PECAS:
		_barra(tr("VEICULO_" + String(peca).to_upper()), estado.pecas[peca] / 100.0, "%d%%" % ceili(estado.pecas[peca]))
	_barra(tr(&"VEICULO_GASOLINA"), estado.gasolina / estado.cabe_no_tanque(), "%d L" % roundi(estado.gasolina))
	for servico: DadosServicoVeiculo in Mecanica.servicos():
		if not Mecanica.precisa(servico, estado):
			continue
		var nome: String = tr(servico.nome())
		if servico.melhoria == &"":
			var agora: float = estado.pecas[Mecanica.peca_de(servico, estado)]
			nome = "%s\n%d%% → %d%%" % [nome, ceili(agora), ceili(minf(agora + servico.recupera, 100.0))]
		_linha_de_trabalho(_servicos, servico.gasta[0].item.icone(), nome, servico.gasta,
			&"VEICULO_CONSERTAR" if servico.melhoria == &"" else &"VEICULO_INSTALAR", _fazer.bind(servico))


func _barra(nome: String, quanto: float, texto: String) -> void:
	var linha: VBoxContainer = VBoxContainer.new()
	linha.add_theme_constant_override(&"separation", 1)
	var letra: HBoxContainer = HBoxContainer.new()
	var esquerda: Label = _rotulo(nome, 16)
	esquerda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	letra.add_child(esquerda)
	letra.add_child(_rotulo(texto, 16))
	linha.add_child(letra)
	var fundo: ColorRect = ColorRect.new()
	fundo.color = Color(1.0, 1.0, 1.0, 0.14)
	fundo.custom_minimum_size = Vector2(260.0, 8.0)
	var cheio: ColorRect = ColorRect.new()
	cheio.color = FALTA if quanto < 0.3 else (MEDIO if quanto < 0.6 else BOM)
	cheio.size = Vector2(260.0 * clampf(quanto, 0.0, 1.0), 8.0)
	fundo.add_child(cheio)
	linha.add_child(fundo)
	_pecas.add_child(linha)


func _fazer(servico: DadosServicoVeiculo) -> void:
	if Mecanica.fazer(jogador.inventario, _veiculo.estado, servico):
		_aviso.text = &"AVISO_CARRO_CONSERTADO" if servico.melhoria == &"" else &"AVISO_CARRO_MELHORADO"
		Sons.tocar(&"tampa_metal_fecha" if Sons.existe(&"tampa_metal_fecha") else &"destranca", -4.0)
		Barulho.fazer(_veiculo.global_position, 9.0, jogador)
	_atualizar()


func _armar() -> void:
	if _veiculo.armar_alarme():
		jogador.aviso.emit(&"AVISO_ALARME_ARMADO")
		fechar()
	else:
		_aviso.text = &"AVISO_SEM_BATERIA"

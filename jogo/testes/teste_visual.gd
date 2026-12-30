extends TesteBase
## Chuva, neblina, relâmpago, qualidade e o que fica escondido atrás das portas.


func _ready() -> void:
	await _preparar_hospital()
	await _fisica(60)
	await _testar_clima()
	await _testar_comodos()
	await _testar_graficos()
	_terminar()


func _testar_clima() -> void:
	print("Clima")
	var clima: ClimaCidade = (_area as Cidade).clima
	var ceu: Environment = clima.ambiente.environment
	clima.definir(clima.tempos[-1], true)
	_checar(clima.chovendo(), "a tempestade traz chuva")
	_quase(clima.fora, 0.0, 0.01, "dentro do quarto não é lado de fora")
	_checar(clima.no_fundo > 0.95, "no fundo do hospital é penumbra")
	await _levar(Vector3(37, 0.05, 17), PI)
	await _fisica(90)
	_quase(clima.fora, 1.0, 0.01, "na calçada é lado de fora")
	_checar(clima.no_fundo < 0.05, "e a claridade é a do dia")
	clima.trovejar()
	await _quadros(5)
	_checar(clima.raio.visible and clima.raio.light_energy > 0.2, "o relâmpago ilumina")
	await _fisica(90)
	_checar(not clima.raio.visible, "o relâmpago apaga")
	Configuracoes.definir(&"chuva_forte", false)
	await _quadros(2)
	_checar(clima._sem_chuva, "dá para desligar a chuva")
	Configuracoes.definir(&"chuva_forte", true)
	Configuracoes.definir(&"neblina", false)
	_checar(not ceu.fog_enabled, "dá para desligar a neblina")
	Configuracoes.definir(&"neblina", true)


func _testar_comodos() -> void:
	print("Cômodos escondidos")
	var quarto: Comodo = _hospital.get_node(^"Quarto")
	var corredor: Comodo = _hospital.get_node(^"Corredor")
	var ruas: Carregador = (_area as Cidade).carregador
	_checar(not quarto.mostrando(), "da rua não se desenha o quarto")
	await _levar(Vector3(4.5, 0.05, -1.2), PI)
	await _quadros(5)
	_checar(quarto.mostrando() and not corredor.mostrando(), "com a porta fechada, só o quarto")
	var porta: Porta = _hospital.get_node(^"Corredor/Porta")
	porta.interagir(_jogador)
	await _quadros(5)
	_checar(corredor.mostrando(), "ao abrir a porta, o corredor aparece")
	var clima: ClimaCidade = (_area as Cidade).clima
	_checar(not clima.sol.visible, "o sol não atravessa as paredes")
	_checar(not ruas.visible, "dali não se vê a rua, e ela não é desenhada")
	await _fisica(60)
	await _levar(Vector3(4.5, 0.05, 1.5), 0.0)
	await _quadros(5)
	_checar(quarto.mostrando(), "do corredor se vê o quarto aberto")
	await _levar(Vector3(37.0, 0.05, 6.0), PI)
	await _quadros(12)
	_checar(ruas.visible, "da recepção se vê a rua pela porta")
	var vao: VaoDaPorta = _area.find_children("*", "VaoDaPorta", true, false)[0]
	_checar(vao._fora.size() > 10, "mas só a fatia que cabe nela (%d peças de fora)" % vao._fora.size())
	_hospital.portao.por(false)
	await _quadros(3)
	_checar(not ruas.visible, "com o portão fechado, a rua não é desenhada")
	_hospital.portao.por(true)
	await _levar(Vector3(37.0, 0.05, 17.0), 0.0)
	await _quadros(12)
	_checar(vao._fora.is_empty() and _hospital.visible, "na calçada, volta tudo")


func _testar_graficos() -> void:
	print("Qualidade")
	var graficos: Graficos = _area.get_node(^"%Graficos")
	var ceu: Environment = graficos.ambiente.environment
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.ALTA)
	_checar(ceu.glow_enabled and graficos.sol.shadow_enabled, "a qualidade alta liga brilho e sombra")
	Configuracoes.definir(&"brilho", 1.5)
	_quase(ceu.tonemap_exposure, 1.5, 0.01, "a barra de brilho clareia a imagem")
	Configuracoes.definir(&"pos_processamento", false)
	_checar(not ceu.glow_enabled and not ceu.adjustment_enabled, "dá para desligar o acabamento")
	graficos.conferir(15.0, 3.0)
	graficos.conferir(60.0, 0.1)
	graficos.conferir(15.0, 4.0)
	_checar(Configuracoes.obter_int(&"qualidade") == Graficos.Qualidade.ALTA, "um engasgo curto não muda nada")
	graficos.conferir(15.0, 4.0)
	_checar(Configuracoes.obter_int(&"qualidade") == Graficos.Qualidade.MEDIA, "travando, a qualidade baixa sozinha")

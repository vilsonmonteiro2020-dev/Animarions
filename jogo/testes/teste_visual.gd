extends TesteBase
## Chuva, neblina, relâmpago, qualidade e o que fica escondido atrás das portas.

const HOSPITAL: PackedScene = preload("res://mundo/hospital/hospital.tscn")

var _hospital: Hospital


func _ready() -> void:
	await _preparar(HOSPITAL)
	_hospital = _area as Hospital
	_hospital.abertura.pular()
	await _fisica(60)
	await _testar_clima()
	await _testar_comodos()
	await _testar_graficos()
	_terminar()


func _testar_clima() -> void:
	print("Clima")
	var clima: Clima = _hospital.get_node(^"%Clima")
	var ceu: Environment = clima.ambiente.environment
	_checar(clima.chovendo(), "chove desde o começo")
	_quase(clima.fora, 0.0, 0.01, "dentro do quarto não é lado de fora")
	var dentro: float = ceu.fog_density
	await _levar(Vector3(37, 0.05, 22), PI)
	await _fisica(90)
	_quase(clima.fora, 1.0, 0.01, "no pátio é lado de fora")
	_checar(ceu.fog_density > dentro * 2.0, "a neblina engrossa na rua")
	clima.trovejar()
	await _quadros(5)
	_checar(clima.raio.visible and clima.raio.light_energy > 0.2, "o relâmpago ilumina")
	await _fisica(90)
	_checar(not clima.raio.visible, "o relâmpago apaga")
	Configuracoes.definir(&"chuva_forte", false)
	_checar(not clima.chovendo(), "dá para desligar a chuva")
	Configuracoes.definir(&"chuva_forte", true)
	Configuracoes.definir(&"neblina", false)
	_checar(not ceu.fog_enabled, "dá para desligar a neblina")
	Configuracoes.definir(&"neblina", true)


func _testar_comodos() -> void:
	print("Cômodos escondidos")
	var quarto: Comodo = _hospital.get_node(^"Quarto")
	var corredor: Comodo = _hospital.get_node(^"Corredor")
	var patio: Comodo = _hospital.get_node(^"Exterior")
	_checar(not quarto.mostrando(), "do pátio não se desenha o quarto")
	await _levar(Vector3(4.5, 0.05, -1.2), PI)
	await _quadros(5)
	_checar(quarto.mostrando() and not corredor.mostrando(), "com a porta fechada, só o quarto")
	var porta: Porta = _hospital.get_node(^"Corredor/Porta")
	porta.interagir(_jogador)
	await _quadros(5)
	_checar(corredor.mostrando(), "ao abrir a porta, o corredor aparece")
	var clima: Clima = _hospital.get_node(^"%Clima")
	_checar(not clima.sol.visible, "o sol não atravessa as paredes")
	_checar(not patio.mostrando(), "com o portão fechado, o pátio não é desenhado")
	await _fisica(60)
	await _levar(Vector3(4.5, 0.05, 1.5), 0.0)
	await _quadros(5)
	_checar(quarto.mostrando(), "do corredor se vê o quarto aberto")


func _testar_graficos() -> void:
	print("Qualidade")
	var graficos: Graficos = _hospital.get_node(^"%Graficos")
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

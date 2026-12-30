class_name Veiculo
extends Interagivel
## Carro ou moto parado no cenário. Os que ainda têm bateria disparam o alarme e atraem zumbis.
##
## A frente fica em -Z. Modelos saem de ferramentas/gerar_veiculos.py.

enum Luzes {APAGADAS, FAROIS, GIROFLEX, PISCA_ALERTA}

const PASTA: String = "res://veiculos/modelos/"
## Mesmo carro com outra pintura.
const PINTADOS: Dictionary[StringName, StringName] = {&"taxi": &"seda"}
const DURACAO: float = 14.0
const ALCANCE: float = 40.0
const LONGE: float = 42.0

@export var modelo: StringName = &"carro_popular"
@export var tem_alarme: bool = false
@export var luzes: Luzes = Luzes.APAGADAS
@export_range(0.0, 1.0) var barro: float = 0.6
## Na garagem não chove nem há céu para refletir.
@export var coberto: bool = false

## Daqui em diante o carro some da vista (m).
var some_a: float = LONGE
var _resta: float = 0.0
var _toque: float = 0.0
var _relogio: float = 0.0
var _molhado: float = -1.0
var _luz: Light3D
var _tinta: ShaderMaterial
var _malha: MeshInstance3D
var _som: AudioStreamPlayer3D


func _ready() -> void:
	var cena: Node3D = (load(PASTA + PINTADOS.get(modelo, modelo) + ".glb") as PackedScene).instantiate()
	add_child(cena)
	_malha = cena.find_children("*", "MeshInstance3D", true, false)[0]
	_tinta = (load(PASTA + modelo + ".tres") as ShaderMaterial).duplicate() as ShaderMaterial
	_tinta.set_shader_parameter(&"barro", barro)
	if coberto:
		_tinta.set_shader_parameter(&"ceu", Color(0.30, 0.33, 0.34))
	_malha.material_override = _tinta
	_malha.visibility_range_end = some_a
	_malha.lod_bias = 0.35
	if modelo == &"taxi":
		var luminoso: MeshInstance3D = MeshInstance3D.new()
		luminoso.mesh = BlocoCidade.malha_do_movel("luminoso_taxi")
		luminoso.position = Vector3(0.0, _malha.mesh.get_aabb().end.y - 0.03, 0.1)
		luminoso.visibility_range_end = some_a
		add_child(luminoso)
	_relogio = randf() * 2.0
	_criar_luz()
	_iluminar()
	var medida: AABB = _malha.mesh.get_aabb()
	foco = Vector3(-medida.size.x * 0.5, 0.95, -0.1)
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	add_child(corpo)
	if eh_moto():
		_caixa(corpo, Vector3(0.45, medida.size.y * 0.75, medida.size.z * 0.95), Vector3.ZERO)
	elif modelo == &"ambulancia":
		_caixa(corpo, medida.size * Vector3(0.92, 0.42, 1.0), Vector3.ZERO)
		_caixa(corpo, medida.size * Vector3(0.95, 0.98, 0.62), Vector3(0.0, 0.0, medida.size.z * 0.19))
	else:
		_caixa(corpo, medida.size * Vector3(0.9, 0.62, 0.98), Vector3.ZERO)
		_caixa(corpo, medida.size * Vector3(0.7, 0.94, 0.42), Vector3(0.0, 0.0, medida.size.z * 0.06))


func eh_moto() -> bool:
	return modelo.begins_with("moto")


func apitando() -> bool:
	return _resta > 0.0


func texto_acao(_jogador: Jogador) -> StringName:
	return &"ACAO_ALARME" if tem_alarme and not apitando() else &""


func interagir(jogador: Jogador) -> void:
	disparar()
	jogador.aviso.emit(&"AVISO_ALARME")


## Também dispara quando alguém bate no carro.
func disparar() -> void:
	if not tem_alarme or apitando():
		return
	_resta = DURACAO
	_toque = 0.0
	if _som == null:
		_som = AudioStreamPlayer3D.new()
		_som.stream = Sons.obter(&"alarme")
		_som.bus = &"Mundo"
		_som.max_distance = 60.0
		_som.unit_size = 7.0
		_som.position.y = 0.8
		add_child(_som)
	_som.play()


func _physics_process(delta: float) -> void:
	if not apitando():
		return
	_resta -= delta
	_toque -= delta
	if _toque <= 0.0:
		_toque = 1.5
		Barulho.fazer(global_position, ALCANCE, self)
	if not apitando():
		_som.stop()


func _process(delta: float) -> void:
	_relogio += delta
	if not _malha.is_visible_in_tree():
		return
	_iluminar()
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	var agua: float = 0.0 if coberto or clima == null or not clima.chovendo() else 1.0
	if agua != _molhado:
		_molhado = agua
		_tinta.set_shader_parameter(&"molhado", agua)


## Uma luz só por veículo: farol que alumia o chão, giroflex que gira nas paredes ou pisca-alerta.
func _criar_luz() -> void:
	if luzes == Luzes.APAGADAS and not tem_alarme:
		return
	var frente: float = _malha.mesh.get_aabb().size.z * 0.5
	if luzes == Luzes.FAROIS:
		var facho: SpotLight3D = SpotLight3D.new()
		facho.spot_range = 16.0
		facho.spot_angle = 34.0
		facho.spot_attenuation = 0.8
		facho.position = Vector3(0.0, 0.85, -frente - 0.05)
		facho.rotation.x = -0.10
		facho.light_color = Color(1.0, 0.92, 0.76)
		_luz = facho
	else:
		var bola: OmniLight3D = OmniLight3D.new()
		bola.omni_range = 10.0 if luzes == Luzes.GIROFLEX else 5.5
		bola.position = Vector3(0.0, 2.1, 0.0) if luzes == Luzes.GIROFLEX else Vector3(0.0, 0.9, -frente - 0.5)
		_luz = bola
	_luz.distance_fade_enabled = true
	_luz.distance_fade_begin = 26.0
	_luz.distance_fade_length = 8.0
	add_child(_luz)


func _iluminar() -> void:
	var pisca: float = 1.0 if fmod(_relogio, 0.9) < 0.45 else 0.0
	var tipo: Luzes = Luzes.PISCA_ALERTA if apitando() else luzes
	var farol: float = 0.0
	var lanterna: float = 0.0
	var giro: Vector2 = Vector2.ZERO
	var forca: float = 0.0
	var cor: Color = Color(1.0, 0.92, 0.76)
	match tipo:
		Luzes.FAROIS:
			# Bateria no fim: o farol fraqueja de vez em quando.
			farol = 2.0 * (0.35 if sin(_relogio * 1.7) * sin(_relogio * 0.53) > 0.86 and fmod(_relogio, 0.16) < 0.08 else 1.0)
			lanterna = 1.4
			forca = farol * 2.4
		Luzes.GIROFLEX:
			# Dois lampejos de cada lado, como nas viaturas de verdade.
			var fase: float = fmod(_relogio, 0.9) / 0.9
			var lampejo: float = 1.0 if fmod(fase * 2.0, 1.0) < 0.55 and fmod(fase * 8.0, 1.0) < 0.6 else 0.0
			giro = Vector2(lampejo, 0.0) if fase < 0.5 else Vector2(0.0, lampejo)
			cor = Color(0.18, 0.34, 1.0) if fase < 0.5 else Color(1.0, 0.10, 0.07)
			forca = lampejo * 3.4
			giro *= 5.0
		Luzes.PISCA_ALERTA:
			farol = pisca * 1.3
			lanterna = pisca * 1.6
			cor = Color(1.0, 0.52, 0.12)
			forca = pisca * 2.6
	_tinta.set_shader_parameter(&"farol_aceso", farol)
	_tinta.set_shader_parameter(&"lanterna_acesa", lanterna)
	_tinta.set_shader_parameter(&"giro_aceso", giro)
	if _luz != null:
		_luz.light_energy = forca
		_luz.light_color = cor
		_luz.visible = forca > 0.0


func _caixa(corpo: StaticBody3D, tamanho: Vector3, centro: Vector3) -> void:
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tamanho
	colisao.shape = forma
	colisao.position = centro + Vector3.UP * tamanho.y * 0.5
	corpo.add_child(colisao)

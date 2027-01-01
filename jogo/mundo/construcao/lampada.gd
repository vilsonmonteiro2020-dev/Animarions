class_name Lampada
extends Node3D
## Luminária de teto: acende com a rede elétrica ou, se for de emergência, sempre.

enum Tipo { REDE, EMERGENCIA, FALHANDO }

const CARCACA: Material = preload("res://mundo/materiais/metal.tres")
const COR_REDE: Color = Color(0.82, 0.95, 0.86)
const COR_EMERGENCIA: Color = Color(1.0, 0.42, 0.24)

@export var tipo: Tipo = Tipo.REDE
@export var energia: float = 0.95
@export var alcance: float = 5.5
## Lâmpadas do mesmo circuito obedecem ao mesmo interruptor. Vazio = sempre ligada.
@export var circuito: StringName = &""

var _luz: OmniLight3D
var _material: StandardMaterial3D
var _interruptor_ligado: bool = true
var _espera: float = 0.0
var _piscadas: int = 0


func _ready() -> void:
	add_to_group(&"lampadas")
	var cor: Color = COR_EMERGENCIA if tipo == Tipo.EMERGENCIA else COR_REDE
	_luz = OmniLight3D.new()
	_luz.light_color = cor
	_luz.omni_range = alcance
	_luz.omni_attenuation = 1.3
	_luz.position.y = -0.15
	_luz.distance_fade_enabled = true
	_luz.distance_fade_begin = 22.0
	_luz.distance_fade_length = 6.0
	_luz.distance_fade_shadow = 7.0
	_luz.shadow_bias = 0.06
	Configuracoes.mudou.connect(_ajustar_sombra)
	_ajustar_sombra()
	add_child(_luz)
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.7, 0.72, 0.7)
	_material.emission_enabled = true
	_material.emission = cor
	if tipo == Tipo.EMERGENCIA:
		add_child(PecaMalha.nova_caixa(Vector3(0.3, 0.17, 0.07), Vector3.ZERO, CARCACA))
		add_child(PecaMalha.nova_caixa(Vector3(0.24, 0.11, 0.11), Vector3.ZERO, _material, 0.03))
	else:
		# Calha de chapa com dois tubos.
		add_child(PecaMalha.nova_caixa(Vector3(0.34, 0.05, 1.3), Vector3(0.0, 0.035, 0.0), CARCACA))
		var tubos: SurfaceTool = SurfaceTool.new()
		tubos.begin(Mesh.PRIMITIVE_TRIANGLES)
		for lado: float in [-0.085, 0.085]:
			PecaMalha.caixa(tubos, Vector3(lado, -0.012, 0.0), Vector3(0.045, 0.045, 1.2), 0.02)
		var par: MeshInstance3D = MeshInstance3D.new()
		par.mesh = tubos.commit()
		par.material_override = _material
		add_child(par)
	PecaMalha.so_de_perto(self, 40.0)
	set_process(tipo == Tipo.FALHANDO)
	RedeEletrica.de(self).mudou.connect(func(_ligada: bool) -> void: _atualizar())
	_atualizar()


func _process(delta: float) -> void:
	# Com a energia de volta, a lâmpada ruim para de piscar.
	if RedeEletrica.de(self).ligada:
		return
	_espera -= delta
	if _espera > 0.0:
		return
	_piscadas = randi_range(2, 6) * 2 if _piscadas == 0 else _piscadas - 1
	_brilhar(energia * 0.8 if _piscadas % 2 == 0 else 0.02)
	_espera = randf_range(0.03, 0.18) if _piscadas > 0 else randf_range(1.0, 4.0)


func alternar_circuito(ligado: bool) -> void:
	_interruptor_ligado = ligado
	_atualizar()


## Quanto esta lâmpada ilumina um ponto, sem contar paredes.
func clareia(ponto: Vector3) -> float:
	var parte: float = 1.0 - _luz.global_position.distance_to(ponto) / alcance
	return maxf(parte, 0.0) * _luz.light_energy * 0.6


func acesa() -> bool:
	return _luz.light_energy > 0.1


## Sombra de lâmpada é o efeito mais pesado do jogo: só na qualidade alta.
func _ajustar_sombra() -> void:
	_luz.shadow_enabled = (tipo != Tipo.EMERGENCIA and Configuracoes.obter_bool(&"sombras")
		and Configuracoes.obter_int(&"qualidade") == Graficos.Qualidade.ALTA)


func _atualizar() -> void:
	var tem_energia: bool = tipo != Tipo.REDE or RedeEletrica.de(self).ligada
	_brilhar(energia if tem_energia and _interruptor_ligado else 0.0)


func _brilhar(forca: float) -> void:
	_luz.light_energy = forca
	_luz.visible = forca > 0.0
	_material.emission_energy_multiplier = forca * 1.6

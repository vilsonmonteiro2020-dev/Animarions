class_name MaosPrimeiraPessoa
extends Node3D
## Antebraços e mãos vistos em primeira pessoa: os mesmos do corpo do protagonista.

const POSICAO_SOLTA: Vector3 = Vector3(0.2, -0.215, -0.4)
const POSICAO_GUARDA: Vector3 = Vector3(0.13, -0.17, -0.37)

var _guarda: float = 0.0
var _ossos: EsqueletoHumano


func _ready() -> void:
	var modelo: Node = (load(EsqueletoHumano.CENA) as PackedScene).instantiate()
	add_child(modelo)
	var malhas: Dictionary[String, MeshInstance3D] = EsqueletoHumano.vestir(modelo)
	for nome: String in malhas:
		if nome != "bracos" and nome != "relogio":
			malhas[nome].queue_free()
			continue
		var malha: MeshInstance3D = malhas[nome]
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# As mãos saem do lugar que têm no corpo; sem esta margem a Godot acharia que saíram da tela.
		malha.extra_cull_margin = 4.0
		malha.material_override = _de_perto(malha.material_override as StandardMaterial3D)
	_ossos = EsqueletoHumano.new(modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)


func balancar(fase: float, forca: float, mirando: bool, delta: float) -> void:
	_guarda = lerpf(_guarda, 1.0 if mirando else 0.0, 1.0 - exp(-10.0 * delta))
	var respiracao: float = sin(Time.get_ticks_msec() * 0.0016) * 0.004
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var base: Vector3 = POSICAO_SOLTA.lerp(POSICAO_GUARDA, _guarda)
		var passo: float = sin(fase * 0.5) * x * forca * (1.0 - 0.7 * _guarda)
		var punho: Vector3 = Vector3(
			base.x * x, base.y + respiracao + absf(passo) * 0.03, base.z - passo * 0.12)
		var giro: Basis = Basis.from_euler(Vector3(
			lerpf(0.25, 0.7, _guarda) + passo * 0.25, lerpf(0.2, 0.3, _guarda) * x, 0.0))
		_posicionar(lado, x, punho, giro)
		_ossos.fechar_mao(lado, lerpf(0.3, 0.95, _guarda))


## Move o braço inteiro, sem dobrar, até o punho ficar na posição pedida, apontando para a frente.
func _posicionar(lado: int, x: float, punho: Vector3, giro: Basis) -> void:
	var l: String = EsqueletoHumano.LADOS[lado]
	var mao: Vector3 = _ossos.repouso("mao_" + l)
	var nos_dos_dedos: Vector3 = _ossos.repouso("dedo51_" + l) - _ossos.repouso("dedo21_" + l)
	var antes: Basis = EsqueletoHumano.quadro(mao - _ossos.repouso("antebraco_" + l), nos_dos_dedos)
	# As palmas olham para baixo e um pouco para dentro.
	var palma: Vector3 = giro * Vector3(x, -0.55, 0.0)
	var movimento: Basis = EsqueletoHumano.quadro(giro * Vector3.FORWARD, palma) * antes.inverse()
	var braco: int = _ossos.osso("braco_" + l)
	var repouso: Vector3 = _ossos.repouso("braco_" + l)
	_ossos.esqueleto.set_bone_global_pose(braco,
		Transform3D(movimento, punho + movimento * (repouso - mao)))


func _de_perto(material: StandardMaterial3D) -> StandardMaterial3D:
	var novo: StandardMaterial3D = material.duplicate() as StandardMaterial3D
	# Desenha as mãos "mais perto" do que estão, para não entrarem na parede,
	# e com lente própria, para não esticarem quando o zoom muda.
	novo.use_z_clip_scale = true
	novo.z_clip_scale = 0.3
	novo.use_fov_override = true
	novo.fov_override = 55.0
	return novo

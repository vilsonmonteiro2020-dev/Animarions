class_name PulsoMacio
extends SkeletonModifier3D
## Gira o osso do meio do pulso metade do que a mão girou, para a pele não murchar na dobra.
## O osso vem de ferramentas/pulso_macio.py.

## Quanto o pulso engrossa quando dobra tudo: na pele de verdade os tendões e a palma se juntam ali.
const ENGROSSA: float = 0.10

## Pares de ossos: a mão e o meio do pulso.
var _pares: Array[Vector2i] = []


static func por(esqueleto: Skeleton3D) -> void:
	if esqueleto.find_bone("punho_L") < 0:
		return
	var novo: PulsoMacio = PulsoMacio.new()
	for l: String in EsqueletoHumano.LADOS:
		novo._pares.append(Vector2i(esqueleto.find_bone("mao_" + l), esqueleto.find_bone("punho_" + l)))
	esqueleto.add_child(novo)


func _process_modification_with_delta(_delta: float) -> void:
	var esqueleto: Skeleton3D = get_skeleton()
	for par: Vector2i in _pares:
		var parado: Quaternion = esqueleto.get_bone_rest(par.y).basis.get_rotation_quaternion()
		var girado: Quaternion = esqueleto.get_bone_pose_rotation(par.x)
		var dobra: float = clampf(parado.angle_to(girado) / (PI * 0.5), 0.0, 1.0)
		esqueleto.set_bone_pose(par.y, Transform3D(
			Basis(parado.slerp(girado, 0.5)).scaled_local(Vector3.ONE * (1.0 + ENGROSSA * dobra)),
			esqueleto.get_bone_pose_position(par.x)))

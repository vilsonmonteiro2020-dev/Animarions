class_name Degrau
extends RefCounted
## Subir calçadas, soleiras e pedras baixas sem pular. Vale para o jogador e para os zumbis.

const ALTO: float = 0.26
const ADIANTE: float = 0.1


## Chame depois de move_and_slide(), com o rumo que o corpo queria tomar.
static func subir(corpo: CharacterBody3D, rumo: Vector3) -> void:
	var passo: Vector3 = Vector3(rumo.x, 0.0, rumo.z)
	if passo.length() < 0.2 or not corpo.is_on_wall() or not corpo.is_on_floor():
		return
	passo = passo.normalized() * ADIANTE
	var em_cima: Transform3D = corpo.global_transform.translated(Vector3.UP * ALTO)
	if corpo.test_move(corpo.global_transform, Vector3.UP * ALTO) or corpo.test_move(em_cima, passo):
		return
	em_cima = em_cima.translated(passo)
	var chao: KinematicCollision3D = KinematicCollision3D.new()
	if corpo.test_move(em_cima, Vector3.DOWN * ALTO, chao) and chao.get_normal().y > 0.6:
		corpo.global_position = em_cima.origin + chao.get_travel()

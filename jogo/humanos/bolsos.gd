class_name Bolsos
extends Recipiente
## O que uma pessoa carrega, e o ponto por onde se fala com ela. De pé, conversa; caída, dá para revistar.

var dono: Humano


func _ready() -> void:
	nome = &"RECIPIENTE_BOLSOS"
	foco = Vector3(0.0, 1.25, 0.0)
	inventario.sem_limite = true


func ponto_foco() -> Vector3:
	return dono.global_position + Vector3.UP * (0.25 if dono.morto() else 0.6 if dono.no_chao() else 1.3)


func texto_acao(_jogador: Jogador) -> StringName:
	if not dono.is_visible_in_tree():
		return &""
	if dono.morto():
		return &"ACAO_REVISTAR" if dono.quanto_caido() >= 1.0 else &""
	return &"ACAO_CONVERSAR" if dono.conversa_agora() else &""


func interagir(jogador: Jogador) -> void:
	if dono.morto():
		Barulho.fazer(global_position, 2.0, jogador)
		animar(true)
		jogador.recipiente_aberto.emit(self)
	elif dono.conversa_agora():
		jogador.conversa_aberta.emit(dono)


## Um corpo não tem porta para abrir: só o barulho do pano.
func animar(abrir: bool) -> void:
	if abrir:
		Sons.tocar_em(&"roupa", ponto_foco(), -6.0)

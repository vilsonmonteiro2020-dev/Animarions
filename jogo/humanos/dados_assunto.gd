class_name DadosAssunto
extends Resource
## Uma pergunta que se pode fazer a alguém. Textos: ASSUNTO_<ID> e ASSUNTO_<ID>_R.

@export var id: StringName
## Só responde a quem tem esta reputação com o grupo.
@export var reputacao: int = -100
## Lugar que a resposta mostra no mapa, pela letra da planta. Vazio = nenhum.
@export var mostra: String = ""


func pergunta() -> StringName:
	return "ASSUNTO_" + String(id).to_upper()


func resposta() -> StringName:
	return "ASSUNTO_%s_R" % String(id).to_upper()

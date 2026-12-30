class_name DadosDocumento
extends Resource
## Texto da história. As frases vêm da tradução: DOC_<ID> e DOC_<ID>_TEXTO.

enum Tipo { BILHETE, PRONTUARIO, GRAVACAO }

@export var id: StringName
@export var tipo: Tipo = Tipo.BILHETE


func titulo() -> StringName:
	return "DOC_" + String(id).to_upper()


func texto() -> StringName:
	return "DOC_%s_TEXTO" % String(id).to_upper()

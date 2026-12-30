class_name VistaCidade
extends Node3D
## As fachadas de Manhattan inteira, em pedaços de 256 m: o que se vê no fim de cada avenida.
##
## Fica sempre montada. As janelas são desenhadas pelo material, então a cidade toda pesa pouco.

const PASTA: String = "res://mundo/cidade/vistas/"


func _init() -> void:
	name = "Vista"
	for arquivo: String in ResourceLoader.list_directory(PASTA):
		if not arquivo.ends_with(".res"):
			continue
		var pedaco: MeshInstance3D = MeshInstance3D.new()
		pedaco.mesh = load(PASTA + arquivo)
		add_child(pedaco)

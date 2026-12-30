class_name Molhavel
extends RefCounted
## Escurece e dá brilho a um grupo de materiais conforme a chuva encharca o jogador.

var _materiais: Array[StandardMaterial3D] = []
var _aspero: Array[float] = []
var _reflexo: Array[float] = []
var _cor: Array[Color] = []
var _atual: float = 0.0


func juntar(material: StandardMaterial3D) -> StandardMaterial3D:
	_materiais.append(material)
	_aspero.append(material.roughness)
	_reflexo.append(material.metallic_specular)
	_cor.append(material.albedo_color)
	return material


func molhar(quanto: float) -> void:
	if absf(quanto - _atual) < 0.02 and quanto > 0.0 and quanto < 1.0 or quanto == _atual:
		return
	_atual = quanto
	for i: int in _materiais.size():
		_materiais[i].roughness = _aspero[i] * lerpf(1.0, 0.5, quanto)
		_materiais[i].metallic_specular = lerpf(_reflexo[i], 0.75, quanto)
		_materiais[i].albedo_color = _cor[i] * Color.WHITE.lerp(Color(0.76, 0.78, 0.82), quanto)

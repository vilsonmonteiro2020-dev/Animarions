extends SceneTree
## Calcula por onde os zumbis podem andar em cada quarteirão e guarda em mundo/cidade/caminhos/.
##
##   godot --headless -s ferramentas/assar_cidade.gd [-- x,z x,z…]
## Rode depois de mudar mundo/cidade/planta.gd ou os prédios. Vários quarteirões ao mesmo tempo.


func _initialize() -> void:
	_assar.call_deferred()


func _assar() -> void:
	((load("res://ferramentas/caminhos_cidade.gd") as GDScript).new() as RefCounted).call(&"assar")
	quit()

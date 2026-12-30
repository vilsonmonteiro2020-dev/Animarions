extends SceneTree
## Calcula por onde os zumbis podem andar em cada quadra e guarda em mundo/cidade/caminhos/.
##
##   godot --headless -s ferramentas/assar_cidade.gd -- PASTA_DOS_MOLDES [x,z x,z…]
## Rode depois de assar_manhattan.gd ou de mudar os prédios. Várias quadras ao mesmo tempo.


func _initialize() -> void:
	_assar.call_deferred()


func _assar() -> void:
	((load("res://ferramentas/caminhos_cidade.gd") as GDScript).new() as RefCounted).call(&"assar")
	quit()

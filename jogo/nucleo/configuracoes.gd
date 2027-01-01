extends Node
## Opções do jogador, salvas no aparelho. Autoload "Configuracoes".

signal mudou

const CAMINHO_PADRAO: String = "user://configuracoes.cfg"

## Valor inicial de cada opção. O tipo daqui também serve para validar o arquivo salvo.
const PADROES: Dictionary[StringName, Variant] = {
	&"sensibilidade_toque": 1.0,
	&"sensibilidade_mouse": 1.0,
	&"sensibilidade_controle": 1.0,
	&"volume": 0.8,
	&"musica": 0.7,
	&"inverter_vertical": false,
	&"vibracao": true,
	&"balanco_camera": true,
	&"correr_ao_empurrar": true,
	&"assistencia_mira": true,
	&"opacidade_botoes": 0.6,
	&"limite_fps": 60,
	&"mostrar_fps": true,
	&"qualidade": 1,
	&"ajuste_automatico": true,
	&"brilho": 1.0,
	&"chuva_forte": true,
	&"neblina": true,
	&"relampagos": true,
	&"sangue": true,
	&"corpos_soltos": true,
	&"pos_processamento": true,
	&"texturas_pbr": true,
	&"sombras": true,
	&"luz_dinamica": true,
	&"neblina_volumetrica": true,
	&"poeira": true,
	&"som_espacial": true,
	&"tremor_camera": true,
	&"cena_atropelo": true,
	&"campo_dinamico": true,
	&"borrao_movimento": true,
	&"primeira_pessoa": true,
	&"botoes_posicao": {},
	&"botoes_escala": {},
}

## Os testes trocam este caminho para não mexer nas opções de quem joga.
var caminho: String = CAMINHO_PADRAO

var _valores: Dictionary[StringName, Variant] = {}


func _ready() -> void:
	carregar()


func obter(chave: StringName) -> Variant:
	return _valores[chave]


func obter_float(chave: StringName) -> float:
	return _valores[chave]


func obter_bool(chave: StringName) -> bool:
	return _valores[chave]


func obter_int(chave: StringName) -> int:
	return _valores[chave]


func obter_dicionario(chave: StringName) -> Dictionary:
	return _valores[chave]


func definir(chave: StringName, valor: Variant) -> void:
	assert(PADROES.has(chave), "Opção desconhecida: %s" % chave)
	if _valores[chave] == valor:
		return
	_valores[chave] = valor
	_aplicar()
	mudou.emit()


func restaurar_padroes() -> void:
	_valores = PADROES.duplicate(true)
	_aplicar()
	mudou.emit()


func carregar() -> void:
	_valores = PADROES.duplicate(true)
	var arquivo: ConfigFile = ConfigFile.new()
	if arquivo.load(caminho) == OK:
		for chave: StringName in PADROES:
			var valor: Variant = arquivo.get_value("opcoes", chave, PADROES[chave])
			# Arquivo antigo ou corrompido não pode derrubar o jogo.
			if typeof(valor) == typeof(PADROES[chave]):
				_valores[chave] = valor
	_aplicar()
	mudou.emit()


func salvar() -> void:
	var arquivo: ConfigFile = ConfigFile.new()
	for chave: StringName in _valores:
		arquivo.set_value("opcoes", chave, _valores[chave])
	var erro: Error = arquivo.save(caminho)
	if erro != OK:
		push_warning("Não foi possível salvar as opções: %s" % error_string(erro))


func _aplicar() -> void:
	Engine.max_fps = obter_int(&"limite_fps")
	AudioServer.set_bus_volume_db(0, linear_to_db(obter_float(&"volume")))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Musica"), linear_to_db(obter_float(&"musica")))

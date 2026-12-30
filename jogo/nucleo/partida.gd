extends Node
## O jogo salvo. Autoload "Partida".
##
## São dois retratos no mesmo arquivo: "agora", de onde se parou, e "cama", para onde se volta ao morrer.
## Quem tira e devolve o retrato da cidade é a Cidade; aqui ficam o jogador, o arquivo e a sorte dos itens.

const VERSAO: int = 1
const DO_CORPO: Array[StringName] = [&"vida", &"fome", &"sede", &"sono", &"temperatura", &"infeccao", &"sangrando", &"fratura",
	&"fratura_imobilizada", &"mordida", &"infectado", &"fraqueza", &"minutos_analgesico", &"minutos_antibiotico", &"minutos_doente"]

## Vazio = não grava nada. Os testes usam outro arquivo.
var caminho: String = "user://partida.dat"
## Muda a sorte dos itens da cidade a cada partida.
var semente: int = 1
var agora: Dictionary = {}
var cama: Dictionary = {}


func _ready() -> void:
	carregar()


## Começa do zero, na cama do hospital, e apaga o jogo salvo.
func nova() -> void:
	agora = {}
	cama = {}
	semente = randi()
	if caminho != "" and FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(caminho)


func tem_salvo() -> bool:
	return not agora.is_empty()


## O navegador pode não deixar guardar nada (janela anônima, por exemplo).
func dura() -> bool:
	return caminho != "" and OS.is_userfs_persistent()


func carregar() -> void:
	agora = {}
	cama = {}
	semente = randi()
	if caminho == "" or not FileAccess.file_exists(caminho):
		return
	var arquivo: FileAccess = FileAccess.open(caminho, FileAccess.READ)
	if arquivo == null:
		return
	# Os primeiros oito números conferem o resto: arquivo cortado ou estragado é ignorado.
	var conferencia: int = arquivo.get_64() if arquivo.get_length() > 8 else 0
	var bruto: PackedByteArray = arquivo.get_buffer(arquivo.get_length() - 8) if arquivo.get_length() > 8 else PackedByteArray()
	arquivo.close()
	if bruto.is_empty() or conferencia != hash(bruto):
		return
	var tudo: Variant = bytes_to_var(bruto)
	if tudo is not Dictionary or (tudo as Dictionary).get("versao") != VERSAO:
		return
	semente = tudo["semente"]
	agora = tudo["agora"]
	cama = tudo["cama"]


## Escreve num arquivo ao lado e só depois troca: se a bateria acabar no meio, o antigo continua inteiro.
func guardar(retrato: Dictionary) -> void:
	agora = retrato
	if caminho == "":
		return
	var rascunho: String = caminho + ".novo"
	var arquivo: FileAccess = FileAccess.open(rascunho, FileAccess.WRITE)
	if arquivo == null:
		push_warning("não deu para gravar o jogo: %s" % error_string(FileAccess.get_open_error()))
		return
	var bruto: PackedByteArray = var_to_bytes({"versao": VERSAO, "semente": semente, "agora": agora, "cama": cama})
	arquivo.store_64(hash(bruto))
	arquivo.store_buffer(bruto)
	arquivo.close()
	DirAccess.rename_absolute(rascunho, caminho)


## Dormiu: além do lugar de agora, este vira o ponto de volta de quem morre.
func guardar_na_cama(retrato: Dictionary) -> void:
	cama = retrato
	guardar(retrato)


## Morreu: volta à última cama, em condição de lutar, para ninguém ficar preso morrendo no mesmo lugar.
func voltar_a_cama() -> void:
	if cama.is_empty():
		nova()
		return
	var volta: Dictionary = cama.duplicate(true)
	var corpo: Dictionary = volta["jogador"]["corpo"]
	for estado: StringName in [&"vida", &"fome", &"sede", &"sono", &"temperatura"]:
		corpo[estado] = maxf(corpo[estado] as float, 45.0 if estado != &"temperatura" else 36.0)
	corpo[&"sangrando"] = false
	corpo[&"infeccao"] = minf(corpo[&"infeccao"] as float, 40.0)
	guardar(volta)


# --- Jogador -----------------------------------------------------------------

func retrato_do_jogador(jogador: Jogador) -> Dictionary:
	var corpo: Dictionary = {}
	for estado: StringName in DO_CORPO:
		corpo[estado] = jogador.sobrevivencia.get(estado)
	var vestido: Dictionary = {}
	for parte: DadosItem.Lugar in jogador.inventario.equipados:
		vestido[int(parte)] = jogador.inventario.equipados[parte].em_dados()
	return {
		"corpo": corpo,
		"mochila": PilhaItem.guardar_varias(jogador.inventario.pilhas),
		"vestido": vestido,
		"papeis": jogador.documentos.map(func(papel: DadosDocumento) -> Array: return [String(papel.id), int(papel.tipo)]),
		"lugar": jogador.global_position,
		"guinada": jogador.camera.guinada,
		"inclinacao": jogador.camera.inclinacao,
		"agachado": jogador.agachado,
	}


func devolver_ao_jogador(jogador: Jogador, antes: Dictionary) -> void:
	for estado: StringName in DO_CORPO:
		jogador.sobrevivencia.set(estado, antes["corpo"][estado])
	jogador.sobrevivencia.stamina = jogador.sobrevivencia.stamina_maxima()
	var mochila: Inventario = jogador.inventario
	mochila.equipados = {}
	for parte: int in antes["vestido"]:
		var peca: PilhaItem = PilhaItem.de_dados(antes["vestido"][parte] as Dictionary)
		if peca != null:
			mochila.equipados[parte as DadosItem.Lugar] = peca
	mochila.pilhas = PilhaItem.refazer_varias(antes["mochila"] as Array)
	jogador.documentos = []
	for papel: Array in antes["papeis"]:
		var documento: DadosDocumento = DadosDocumento.new()
		documento.id = StringName(papel[0] as String)
		documento.tipo = papel[1]
		jogador.documentos.append(documento)
	jogador.global_position = antes["lugar"]
	jogador.camera.guinada = antes["guinada"]
	jogador.camera.inclinacao = antes["inclinacao"]
	if antes["agachado"]:
		jogador.ja_agachado()
	mochila.mudou.emit()
	jogador.sobrevivencia.mudou.emit()

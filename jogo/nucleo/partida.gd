extends Node
## O jogo salvo. Autoload "Partida".
##
## São dois retratos no mesmo arquivo: "agora", de onde se parou, e "cama", para onde se volta ao morrer
## (a última vez que se dormiu ou que se salvou pelo menu). Há três vagas, cada uma com a sua partida.
## Quem tira e devolve o retrato da cidade é a Cidade; aqui ficam o jogador, o arquivo e a sorte dos itens.

const VERSAO: int = 1
const VAGAS: int = 3
const DIFICULDADES: Array[DadosDificuldade] = [preload("res://dificuldades/facil.tres"), preload("res://dificuldades/normal.tres"),
	preload("res://dificuldades/dificil.tres"), preload("res://dificuldades/permanente.tres")]
const DO_CORPO: Array[StringName] = [&"vida", &"fome", &"sede", &"sono", &"temperatura", &"infeccao", &"sangrando", &"fratura",
	&"fratura_imobilizada", &"mordida", &"infectado", &"fraqueza", &"minutos_analgesico", &"minutos_antibiotico", &"minutos_doente"]

## Vazio = não grava nada. Os testes usam outro arquivo.
var caminho: String = "user://partida.dat"
## Muda a sorte dos itens da cidade a cada partida.
var semente: int = 1
var agora: Dictionary = {}
var cama: Dictionary = {}
var dificuldade: DadosDificuldade = DIFICULDADES[1]
## Segundos de jogo nesta partida.
var jogado: float = 0.0
## Pasta e começo do nome dos arquivos das vagas. Os testes usam outro.
var pasta: String = "user://partida"


func _ready() -> void:
	var recente: int = mais_recente()
	caminho = caminho_da_vaga(maxi(recente, 0))
	carregar()


# --- Vagas -------------------------------------------------------------------

## A primeira tem o nome de sempre: quem já jogava continua de onde estava.
func caminho_da_vaga(qual: int) -> String:
	return pasta + (".dat" if qual == 0 else "_%d.dat" % (qual + 1))


func abrir_vaga(qual: int) -> void:
	caminho = caminho_da_vaga(qual)
	carregar()


## A vaga em que se jogou por último, ou -1 se não há nenhuma partida boa.
func mais_recente() -> int:
	var melhor: int = -1
	var quando: int = -1
	for qual: int in VAGAS:
		var data: int = FileAccess.get_modified_time(caminho_da_vaga(qual)) if FileAccess.file_exists(caminho_da_vaga(qual)) else -1
		if data > quando and not resumo(qual).is_empty():
			melhor = qual
			quando = data
	return melhor


## O que o menu mostra de uma vaga. Vazio = livre.
func resumo(qual: int) -> Dictionary:
	var tudo: Dictionary = _ler(caminho_da_vaga(qual))
	if tudo.is_empty() or (tudo["agora"] as Dictionary).is_empty():
		return {}
	var retrato: Dictionary = tudo["agora"]
	var lugar: Vector3 = retrato["jogador"]["lugar"]
	return {"minutos": retrato["minutos"], "lugar": PlantaCidade.nome_do_lugar(lugar), "dificuldade": _dificuldade(tudo),
		"jogado": tudo.get("jogado", 0.0)}


## A primeira vaga sem partida, ou -1.
func vaga_livre() -> int:
	for qual: int in VAGAS:
		if resumo(qual).is_empty():
			return qual
	return -1


func apagar_vaga(qual: int) -> void:
	_apagar(caminho_da_vaga(qual))


func _apagar(qual: String) -> void:
	if qual != "" and FileAccess.file_exists(qual):
		DirAccess.remove_absolute(qual)


## Partida de antes da escolha de dificuldade conta como normal.
static func _dificuldade(tudo: Dictionary) -> DadosDificuldade:
	for opcao: DadosDificuldade in DIFICULDADES:
		if String(opcao.id) == tudo.get("dificuldade", "normal"):
			return opcao
	return DIFICULDADES[1]


# --- Arquivo -----------------------------------------------------------------

## Começa do zero, no acampamento, e apaga o jogo salvo.
func nova(como: DadosDificuldade = DIFICULDADES[1]) -> void:
	agora = {}
	cama = {}
	semente = randi()
	dificuldade = como
	jogado = 0.0
	_apagar(caminho)


func tem_salvo() -> bool:
	return not agora.is_empty()


## O navegador pode não deixar guardar nada (janela anônima, por exemplo).
func dura() -> bool:
	return caminho != "" and OS.is_userfs_persistent()


func carregar() -> void:
	agora = {}
	cama = {}
	semente = randi()
	dificuldade = DIFICULDADES[1]
	jogado = 0.0
	var tudo: Dictionary = _ler(caminho)
	if tudo.is_empty():
		return
	semente = tudo["semente"]
	agora = tudo["agora"]
	cama = tudo["cama"]
	dificuldade = _dificuldade(tudo)
	jogado = tudo.get("jogado", 0.0)


## Tudo o que está no arquivo. Vazio se ele falta, está cortado ou é de outra versão.
static func _ler(qual: String) -> Dictionary:
	if qual == "" or not FileAccess.file_exists(qual):
		return {}
	var arquivo: FileAccess = FileAccess.open(qual, FileAccess.READ)
	if arquivo == null:
		return {}
	# Os primeiros oito números conferem o resto: arquivo cortado ou estragado é ignorado.
	var conferencia: int = arquivo.get_64() if arquivo.get_length() > 8 else 0
	var bruto: PackedByteArray = arquivo.get_buffer(arquivo.get_length() - 8) if arquivo.get_length() > 8 else PackedByteArray()
	arquivo.close()
	if bruto.is_empty() or conferencia != hash(bruto):
		return {}
	var tudo: Variant = bytes_to_var(bruto)
	if tudo is not Dictionary or (tudo as Dictionary).get("versao") != VERSAO:
		return {}
	return tudo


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
	var bruto: PackedByteArray = var_to_bytes({"versao": VERSAO, "semente": semente, "agora": agora, "cama": cama,
		"dificuldade": String(dificuldade.id), "jogado": jogado})
	arquivo.store_64(hash(bruto))
	arquivo.store_buffer(bruto)
	arquivo.close()
	DirAccess.rename_absolute(rascunho, caminho)


## Dormiu ou salvou pelo menu: além do lugar de agora, este vira o ponto de volta de quem morre.
func guardar_na_cama(retrato: Dictionary) -> void:
	cama = retrato
	guardar(retrato)


## Morreu: volta à última cama, em condição de lutar, para ninguém ficar preso morrendo no mesmo lugar.
func voltar_a_cama() -> void:
	if cama.is_empty() or dificuldade.permanente:
		nova(dificuldade)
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

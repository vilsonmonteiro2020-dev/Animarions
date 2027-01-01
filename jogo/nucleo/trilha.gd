class_name Trilha
extends Node
## Música que acompanha o perigo. São três camadas do mesmo tamanho, tocando juntas:
## calma, tensão e perseguição. Só o volume de cada uma muda, por isso nunca há corte.
##
## Sem perigo, o jogo fica quase sempre em silêncio: a camada calma aparece de vez em quando.

enum Tom {SILENCIO, CALMA, TENSAO, CACA}

const PASTA: String = "res://sons/musica/%s.ogg"
const CAMADAS: Array[StringName] = [&"calma", &"tensao", &"caca"]
const MUDO: float = -60.0
## Volume de cada camada (dB) em cada tom.
const MISTURA: Dictionary[Tom, Array] = {
	Tom.SILENCIO: [MUDO, MUDO, MUDO],
	Tom.CALMA: [-7.0, MUDO, MUDO],
	Tom.TENSAO: [-14.0, -4.0, MUDO],
	Tom.CACA: [MUDO, -9.0, -2.0],
}
## Quanto sobe e desce por segundo (dB). O susto chega depressa e vai embora devagar.
const SOBE: float = 34.0
const DESCE: float = 7.0
## Depois que o perigo passa, a tensão fica no ar mais um pouco (s).
const SEGURA_CACA: float = 5.0
const SEGURA_TENSAO: float = 9.0
const CALMA_DURA: float = 62.0
const SILENCIO_DURA: Vector2 = Vector2(110.0, 240.0)

## Devolve o tom que o momento pede. Quem monta a cena escolhe a conta.
var sentir: Callable
var agora: Tom = Tom.SILENCIO

var _vozes: Array[AudioStreamPlayer] = []
var _olhar: float = 0.0
var _segura: float = 0.0
var _ate_mudar: float = 45.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nome: StringName in CAMADAS:
		var voz: AudioStreamPlayer = AudioStreamPlayer.new()
		var faixa: AudioStreamOggVorbis = load(PASTA % nome)
		faixa.loop = true
		voz.stream = faixa
		voz.bus = &"Musica"
		voz.volume_db = MUDO
		add_child(voz)
		_vozes.append(voz)
	for voz: AudioStreamPlayer in _vozes:
		voz.play()


func _process(delta: float) -> void:
	if not get_tree().paused:
		_olhar -= delta
		_segura -= delta
		_ate_mudar -= delta
		if _olhar <= 0.0:
			_olhar = 0.4
			_escolher()
	for indice: int in _vozes.size():
		var alvo: float = MISTURA[agora][indice]
		# Muito baixo já não se ouve: volta dali, e não do zero, para a subida ser imediata.
		var volume: float = maxf(_vozes[indice].volume_db, -34.0) if alvo > MUDO else _vozes[indice].volume_db
		_vozes[indice].volume_db = move_toward(volume, alvo, (SOBE if alvo > volume else DESCE) * delta)


func volume_de(camada: StringName) -> float:
	return _vozes[CAMADAS.find(camada)].volume_db


func _escolher() -> void:
	var pede: Tom = Tom.SILENCIO if not sentir.is_valid() else sentir.call() as Tom
	if pede >= Tom.TENSAO:
		if pede >= agora:
			agora = pede
			_segura = SEGURA_CACA if pede == Tom.CACA else SEGURA_TENSAO
		elif _segura <= 0.0:
			agora = pede
			_segura = SEGURA_TENSAO
		return
	if agora >= Tom.TENSAO:
		if _segura > 0.0:
			return
		# Da perseguição não se passa direto para o silêncio.
		if agora == Tom.CACA:
			agora = Tom.TENSAO
			_segura = SEGURA_TENSAO
			return
		agora = Tom.SILENCIO
		_ate_mudar = randf_range(SILENCIO_DURA.x, SILENCIO_DURA.y)
	elif _ate_mudar <= 0.0:
		agora = Tom.SILENCIO if agora == Tom.CALMA else Tom.CALMA
		_ate_mudar = CALMA_DURA if agora == Tom.CALMA else randf_range(SILENCIO_DURA.x, SILENCIO_DURA.y)


## A conta comum: quem caça o jogador, e quem está perto e desconfiado.
static func pelo_perigo(jogador: Jogador, horda: Horda, gente: Gente = null) -> Tom:
	if jogador.sobrevivencia.morto():
		return Tom.SILENCIO
	if jogador.agarrao.ativo() or (gente != null and gente.brigando_com_o_jogador()):
		return Tom.CACA
	var tom: Tom = Tom.SILENCIO
	var perto: int = 0
	for ficha: Horda.Ficha in horda.fichas:
		if ficha.zumbi == null or ficha.zumbi.morto():
			continue
		var longe: float = ficha.zumbi.global_position.distance_to(jogador.global_position)
		if longe > 32.0:
			continue
		if ficha.zumbi.cacando() and ficha.zumbi.presa == null:
			return Tom.CACA
		perto += 1
		if ficha.zumbi.cercando() or ficha.zumbi.suspeita > 0.25 or longe < 9.0 or perto >= 5:
			tom = Tom.TENSAO
	return tom

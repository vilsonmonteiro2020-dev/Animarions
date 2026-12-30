class_name Gerador
extends Interagivel
## Gerador a gasolina: precisa de um galão e devolve a energia do prédio.

signal ligou

const COMBUSTIVEL: StringName = &"galao_gasolina"

## O motor ligado é ouvido do prédio inteiro (m).
const BARULHO: float = 26.0

var ligando: bool = false
var _espera: float = 0.0


func _ready() -> void:
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0:
		_espera = 4.0
		Barulho.fazer(global_position, BARULHO, self)


func texto_acao(jogador: Jogador) -> StringName:
	if ligando:
		return &""
	return (&"ACAO_LIGAR_GERADOR" if jogador.inventario.tem(COMBUSTIVEL)
		else &"ACAO_EXAMINAR_GERADOR")


func interagir(jogador: Jogador) -> void:
	if ligando:
		return
	if not jogador.inventario.gastar(COMBUSTIVEL):
		jogador.aviso.emit(&"AVISO_FALTA_GASOLINA")
		return
	ligando = true
	Sons.tocar_em(&"gerador_partida", global_position, 4.0)
	Entrada.vibrar(200, 0.4)
	await get_tree().create_timer(2.5, false).timeout
	ligar_ja()
	jogador.aviso.emit(&"AVISO_ENERGIA_VOLTOU")
	ligou.emit()


## Funcionando, sem gastar gasolina: usado também ao voltar a um jogo salvo.
func ligar_ja() -> void:
	ligando = true
	var motor: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	motor.stream = Sons.obter(&"gerador")
	motor.bus = &"Mundo"
	motor.max_distance = 45.0
	motor.unit_size = 6.0
	add_child(motor)
	motor.play()
	RedeEletrica.de(self).ligada = true
	set_physics_process(true)

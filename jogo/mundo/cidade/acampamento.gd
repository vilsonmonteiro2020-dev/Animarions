class_name Acampamento
extends Node3D
## Onde o jogo começa: o catre debaixo da lona, na Mata das Corujas. A barraca é a construção "acampamento" do mapa;
## aqui ficam a cena de acordar e o que espera o jogador de cada lado da cama.

const ESTADO_INICIAL: Dictionary[StringName, float] = {
	&"vida": 55.0, &"fome": 32.0, &"sede": 24.0, &"sono": 70.0, &"fraqueza": 1.0}
## Ao pé do catre, para onde se levanta, olhando a mata.
const AO_PE_DA_CAMA: Vector3 = Vector3(0.0, 0.08, -0.1)
## Em cima do caixote de cada lado.
const A_ARMA: Vector3 = Vector3(-0.85, 0.452, -2.18)
const A_MUNICAO: Vector3 = Vector3(0.85, 0.452, -2.18)
const PISTOLA: DadosItem = preload("res://itens/dados/pistola.tres")
const MUNICAO: DadosItem = preload("res://itens/dados/municao_pistola.tres")
const BALAS: int = 12
## No chão, perto do pé do catre: a chave do carro largado na trilha.
const A_CHAVE: Vector3 = Vector3(0.85, 0.08, -0.9)

@onready var abertura: Abertura = $Abertura


func _enter_tree() -> void:
	transform = PlantaCidade.procurar("a")[0]


## Põe o jogador de pé no acampamento, com a arma de um lado e a munição do outro.
func receber(jogador: Jogador, cidade: Node3D) -> void:
	jogador.global_position = to_global(AO_PE_DA_CAMA)
	jogador.camera.guinada = global_rotation.y + PI
	jogador.camera.inclinacao = 0.0
	ItemNoChao.largar(PilhaItem.new(PISTOLA), cidade, to_global(A_ARMA))
	ItemNoChao.largar(PilhaItem.new(MUNICAO, BALAS), cidade, to_global(A_MUNICAO))
	ItemNoChao.largar(PilhaItem.new(Frota.CHAVE), cidade, to_global(A_CHAVE))


## Começo da história: o jogador fraco, deitado no catre.
func acordar(jogador: Jogador, interface: InterfaceJogo) -> void:
	var corpo: Sobrevivencia = jogador.sobrevivencia
	for estado: StringName in ESTADO_INICIAL:
		corpo.set(estado, ESTADO_INICIAL[estado])
	corpo.stamina = corpo.stamina_maxima()
	abertura.iniciar(jogador, interface)

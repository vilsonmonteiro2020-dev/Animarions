class_name DadosArmaFogo
extends DadosArma
## Arma de fogo. "dano" vale para cada projétil e "duracao" é o tempo entre dois tiros.
##
## As posições usam o espaço do modelo: +X é a ponta do cano, +Y é para cima e +Z é a direita.

enum Familia {PISTOLA, REVOLVER, BOMBA, FERROLHO}

@export var familia: Familia
@export var municao: DadosItem
@export var capacidade: int = 8
## Balas a mais com o carregador estendido.
@export var capacidade_extra: int = 0
## Projéteis por tiro: a escopeta solta vários.
@export var chumbos: int = 1
## Quantos corpos um projétil atravessa.
@export var atravessa: int = 1
@export var alcance_do_tiro: float = 60.0
## Abertura dos tiros, em graus: sem mirar e mirando.
@export var dispersao: float = 3.0
@export var dispersao_mirando: float = 0.5
## Coice, em radianos: a imagem sobe e volta. A mira nunca sai do lugar.
@export var coice: float = 0.05
## Segundos para recarregar tudo, ou para cada bala se for uma a uma.
@export var recarga: float = 2.0
@export var uma_a_uma: bool = false
@export var som: StringName = &"tiro_pistola"
## Golpe com a coronha, para quem está encostado ou sem balas.
@export var coronhada: DadosArma

@export_group("Partes do modelo")
@export var partes: Array[StringName] = []
@export var boca: Vector3
## Por onde sai a cápsula.
@export var janela: Vector3
## Linha da mira: o olho fica atrás deste ponto.
@export var mira: Vector3
## Distância do olho até a mira.
@export var olho: float = 0.40

@export_group("Mãos")
## Meio do punho e metade das medidas dele: altura, frente e lado.
@export var punho: Vector3
@export var punho_medidas: Vector3 = Vector3(0.042, 0.020, 0.0155)
## Quanto o punho tomba para trás, em radianos.
@export var punho_inclina: float = 0.25
## Coronha comprida: para onde a madeira aponta, em radianos a partir da vertical. Zero é punho de pistola.
@export var coronha_eixo: float = 0.0
## Quanto a palma direita encosta de lado: 1,57 é só de lado; menos que isso, também por cima e por trás.
@export var punho_tombo: float = 1.22
## Quanto do punho fica para dentro da mão, a partir da base dos dedos.
@export var punho_recuo: float = 0.022
@export var gatilho: Vector3
## Meio do lugar da mão esquerda e metade das medidas: comprimento, altura e lado.
@export var apoio: Vector3
@export var apoio_medidas: Vector3 = Vector3(0.05, 0.020, 0.022)
## Onde a mão esquerda põe a munição.
@export var boca_de_carga: Vector3

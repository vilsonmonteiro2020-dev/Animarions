class_name DadosBotaoToque
extends Resource
## Descreve um controle de toque: o que faz e onde fica por padrão.

enum Quando { A_PE, DIRIGINDO, SEMPRE }

@export var id: StringName
## Ação do InputMap disparada pelo botão. Vazia no analógico.
@export var acao: StringName
@export var icone: Texture2D
## Canto da tela ao qual o botão fica preso: (0,0) alto-esquerda, (1,1) baixo-direita.
@export var ancora: Vector2 = Vector2.ONE
## Distância do canto até o centro do botão, em pixels da interface.
@export var deslocamento: Vector2 = Vector2.ZERO
@export var raio: float = 40.0
## Se verdadeiro, o dedo que aperta o botão também gira a câmera ao arrastar.
@export var gira_camera: bool = true
@export var quando: Quando = Quando.A_PE

class_name Tabuas
extends StaticBody3D
## Tábuas pregadas numa porta ou janela pelo jogador. Quem quer entrar precisa quebrá-las antes.
##
## A origem é o meio do vão, na base dele. O número guardado é a força que resta, com o sinal do lado
## em que foram pregadas: positivo em +Z.

signal mudou(valor: int)

const DADOS: DadosMovel = preload("res://abrigo/moveis/tabuas.tres")
const MADEIRA: DadosItem = preload("res://itens/dados/madeira.tres")
const TINTA: Material = preload("res://mundo/cidade/materiais/tabuas.tres")
const PREGO: Material = preload("res://mundo/materiais/metal_escuro.tres")
const PUXOES: int = 3
const POR_CAMADA: int = 2
const BARULHO: float = 9.0

var largura: float = 1.0
var alto: float = 2.0
var forca: int = 0
var lado: float = 1.0

var _puxoes: int = 0
var _malha: MeshInstance3D
var _forma: CollisionShape3D
var _desenhadas: int = -1


func _init(nova_largura: float = 1.0, novo_alto: float = 2.0) -> void:
	largura = nova_largura
	alto = novo_alto
	collision_mask = 0
	_malha = MeshInstance3D.new()
	PecaMalha.so_de_perto(_malha, 46.0)
	add_child(_malha)
	_forma = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(largura, alto, 0.08)
	_forma.shape = caixa
	_forma.position.y = alto * 0.5
	_forma.disabled = true
	add_child(_forma)


func por(valor: int) -> void:
	forca = absi(valor)
	lado = -1.0 if valor < 0 else 1.0
	_desenhar()


func valor() -> int:
	return int(forca * lado)


func camadas() -> int:
	return ceili(float(forca) / DADOS.resistencia)


## Cabe outra camada, ou a de agora está rachada?
func aceita_mais() -> bool:
	return forca <= DADOS.resistencia * DADOS.camadas - DADOS.resistencia / 2.0


func pregar(de_que_lado: float) -> void:
	if forca == 0:
		lado = de_que_lado
	_puxoes = 0
	_mudar(mini(forca + DADOS.resistencia, DADOS.resistencia * DADOS.camadas))


## Volta à força inteira das camadas que tem.
func consertar() -> bool:
	var cheia: int = camadas() * DADOS.resistencia
	if forca == cheia:
		return false
	_mudar(cheia)
	return true


## Uma pancada de fora. Devolve verdadeiro enquanto ainda há tábua no caminho.
func bater(quem: Node3D) -> bool:
	if forca <= 0:
		return false
	var antes: int = camadas()
	_mudar(forca - 1)
	Sons.tocar_em(&"batida_porta", _meio(), -3.0)
	Barulho.fazer(_meio() + Vector3.DOWN, BARULHO, quem)
	if camadas() < antes:
		Sons.tocar_em(&"impacto", _meio(), 0.0)
	var treme: Tween = create_tween()
	treme.tween_property(_malha, ^"position:z", 0.02 * lado, 0.04)
	treme.tween_property(_malha, ^"position:z", 0.0, 0.1)
	return true


## O jogador arranca uma camada em três puxões e fica com metade da madeira.
func arrancar(jogador: Jogador) -> void:
	_puxoes += 1
	Sons.tocar_em(&"batida_porta", _meio(), -5.0)
	Barulho.fazer(global_position, BARULHO, jogador)
	jogador.camera.tranco(Vector2(-0.02, 0.015))
	Entrada.vibrar(70, 0.6)
	if _puxoes < PUXOES:
		return
	_puxoes = 0
	_mudar((camadas() - 1) * DADOS.resistencia)
	Missoes.dar(jogador, PilhaItem.new(MADEIRA, 1))
	if forca == 0:
		jogador.aviso.emit(&"AVISO_TABUAS_SOLTAS")


func _meio() -> Vector3:
	return global_position + Vector3.UP * alto * 0.5


func _mudar(nova: int) -> void:
	forca = maxi(nova, 0)
	_desenhar()
	mudou.emit(valor())


func _desenhar() -> void:
	_forma.set_deferred(&"disabled", forca <= 0)
	_forma.position.z = 0.09 * lado
	var quantas: int = camadas() * POR_CAMADA
	if quantas * int(lado) == _desenhadas:
		return
	_desenhadas = quantas * int(lado)
	_malha.mesh = null if quantas == 0 else _criar_malha(quantas)


## Tábuas tortas, cada uma com quatro pregos. A mesma quantidade dá sempre o mesmo desenho.
func _criar_malha(quantas: int) -> ArrayMesh:
	var madeira: SurfaceTool = SurfaceTool.new()
	var ferro: SurfaceTool = SurfaceTool.new()
	madeira.begin(Mesh.PRIMITIVE_TRIANGLES)
	ferro.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = 7 + int(largura * 100.0)
	var cabem: int = DADOS.camadas * POR_CAMADA
	# Espalha: as primeiras ficam no meio e as outras preenchem.
	var ordem: Array[int] = [3, 1, 4, 0, 2, 5]
	for vez: int in quantas:
		var y: float = alto * (0.1 + 0.8 * (ordem[vez % ordem.size()] + 0.5) / cabem) + sorte.randf_range(-0.03, 0.03)
		var comprida: float = largura + sorte.randf_range(0.16, 0.3)
		var gira: Basis = Basis(Vector3.BACK, sorte.randf_range(-0.09, 0.09))
		var onde: Vector3 = Vector3(sorte.randf_range(-0.04, 0.04), y, (0.075 + 0.026 * (vez % 2)) * lado)
		var tabua: SurfaceTool = SurfaceTool.new()
		tabua.begin(Mesh.PRIMITIVE_TRIANGLES)
		PecaMalha.caixa(tabua, Vector3.ZERO, Vector3(comprida, sorte.randf_range(0.13, 0.17), 0.026), 0.004, onde)
		madeira.append_from(tabua.commit(), 0, Transform3D(gira, onde))
		for ponta: float in [-1.0, 1.0]:
			for alta: float in [-0.035, 0.035]:
				PecaMalha.caixa(ferro, onde + gira * Vector3(ponta * (comprida * 0.5 - 0.055), alta, 0.015 * lado), Vector3(0.012, 0.012, 0.008), 0.001)
	madeira.generate_tangents()
	madeira.set_material(TINTA)
	var malha: ArrayMesh = madeira.commit()
	ferro.set_material(PREGO)
	return ferro.commit(malha)

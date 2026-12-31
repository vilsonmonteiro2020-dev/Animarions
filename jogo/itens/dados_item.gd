class_name DadosItem
extends Resource
## Descreve um tipo de item. Cada item é um arquivo .tres em itens/dados/.
##
## Nome e descrição vêm da tradução: ITEM_<ID> e ITEM_<ID>_DESC.

enum Categoria { REMEDIO, COMIDA, BEBIDA, EQUIPAMENTO, ARMA, CHAVE, MATERIAL, MUNICAO, PECA }
enum Lugar { NENHUM, MOCHILA, ROUPA, MAO, CABECA, PESCOCO, TRONCO, BRACOS, MAOS, PERNAS }

@export var id: StringName
@export var categoria: Categoria = Categoria.MATERIAL
## Peso de uma unidade, em kg.
@export var peso: float = 0.1
## Quanto vale numa troca. Zero = ninguém quer.
@export var valor: int = 1
@export var maximo_por_pilha: int = 1
@export var cor: Color = Color(0.6, 0.6, 0.6)
## Medidas do modelo, em metros.
@export var tamanho: Vector3 = Vector3(0.12, 0.08, 0.12)

@export_group("Ao usar")
@export var vida: float = 0.0
@export var fome: float = 0.0
@export var sede: float = 0.0
@export var sono: float = 0.0
## Quanto da fraqueza do coma este item cura, de 0 a 1.
@export var recuperacao: float = 0.0
@export var estanca_sangramento: bool = false
@export var imobiliza_fratura: bool = false
## Trata a ferida da mordida; sozinho, não cura a infecção.
@export var limpa_mordida: bool = false
## Horas de jogo sem sentir dor.
@export var horas_analgesico: float = 0.0
## Horas de jogo em que a infecção quase para.
@export var horas_antibiotico: float = 0.0
@export var cura_infeccao: bool = false
## Chance de passar mal, de 0 a 1.
@export_range(0.0, 1.0) var risco_doenca: float = 0.0
## O que sobra na mão, como a garrafa vazia.
@export var sobra: DadosItem

@export_group("Comida")
## Horas de jogo até estragar. Zero = nunca estraga.
@export var horas_para_estragar: float = 0.0

@export_group("Equipamento")
@export var lugar: Lugar = Lugar.NENHUM
## Capacidade total com esta mochila, em kg.
@export var capacidade: float = 0.0
## Quantos graus a roupa esquenta.
@export var aquecimento: float = 0.0
## Só para armas: como ela bate, atira ou voa.
@export var arma: DadosArma
## Só para o traje: quanto segura uma mordida.
@export var protecao: DadosProtecao
## Só para peças de arma, como o silenciador.
@export var peca: DadosPeca

@export_group("Conserto")
## O que a bancada gasta em cada conserto. Vazio = não tem conserto.
@export var conserto: Array[ItemQuantidade] = []
## Quanto cada conserto recupera, de 100.
@export var conserta: float = 40.0


func nome() -> StringName:
	return "ITEM_" + String(id).to_upper()


func descricao() -> StringName:
	return "ITEM_%s_DESC" % String(id).to_upper()


## Foto do modelo, feita por ferramentas/fotografar_itens.tscn.
func icone() -> Texture2D:
	var caminho: String = "res://itens/icones/%s.png" % id
	return load(caminho) as Texture2D if ResourceLoader.exists(caminho) else null


## Cada unidade tem a própria durabilidade, munição e peças: nunca se junta em pilha.
func tem_estado() -> bool:
	return protecao != null or peca != null or (arma != null and arma is not DadosArremesso)


func eh_consumivel() -> bool:
	return categoria in [Categoria.REMEDIO, Categoria.COMIDA, Categoria.BEBIDA]

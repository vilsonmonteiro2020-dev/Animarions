@abstract
class_name TelaOficina
extends TelaModal
## Base das telas de trabalho, a da bancada e a do carro: uma faixa por serviço, com o que ele gasta.

const FALTA: Color = Color(1.0, 0.45, 0.35)

var jogador: Jogador
var largura_do_nome: float = 330.0


## Foto, nome, o que gasta e o botão, em uma faixa.
func _linha_de_trabalho(lista: VBoxContainer, foto: Texture2D, nome: String, gasta: Array[ItemQuantidade],
		texto: StringName, acao: Callable) -> void:
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override(&"separation", 14)
	linha.add_child(_foto(foto, 64.0))
	var rotulo: Label = _rotulo(nome, 20)
	rotulo.custom_minimum_size.x = largura_do_nome
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha.add_child(rotulo)
	for parte: ItemQuantidade in gasta:
		var tem: int = jogador.inventario.contar(parte.item.id)
		var caixa: VBoxContainer = VBoxContainer.new()
		caixa.custom_minimum_size.x = 112.0
		caixa.tooltip_text = parte.item.nome()
		caixa.add_child(_foto(parte.item.icone(), 44.0))
		var quanto: Label = _rotulo("%s %d/%d" % [tr(parte.item.nome()), tem, parte.quantidade], 13)
		quanto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quanto.modulate = Color.WHITE if tem >= parte.quantidade else FALTA
		caixa.add_child(quanto)
		linha.add_child(caixa)
	var vao: Control = Control.new()
	vao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(vao)
	var botao: Button = _botao(texto, acao)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_END
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao.disabled = not jogador.inventario.tem_tudo(gasta)
	linha.add_child(botao)
	lista.add_child(linha)


func _foto(imagem: Texture2D, lado: float) -> TextureRect:
	var foto: TextureRect = TextureRect.new()
	foto.texture = imagem
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.custom_minimum_size = Vector2(lado, lado)
	return foto

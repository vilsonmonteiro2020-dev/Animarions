class_name Jogador
extends CharacterBody3D
## Movimento do jogador. Lê ações, nunca teclas ou toques diretamente.

## Avisa a interface para acender os botões de agachar, correr e mirar.
signal estado_mudou
## Pede para a HUD mostrar um texto. Recebe a chave de tradução.
signal aviso(chave: StringName)
signal recipiente_aberto(recipiente: Recipiente)
signal documento_aberto(documento: DadosDocumento)
signal dormir_pedido
signal bancada_aberta(bancada: Bancada)
signal veiculo_aberto(veiculo: VeiculoVivo)
## Sem chave: abre a fiação debaixo do volante.
signal fiacao_aberta(veiculo: VeiculoVivo)
## Entrou em um veículo ou saiu dele.
signal volante_mudou
## As mãos acompanham o que o jogador faz.
signal pegou(ponto: Vector3)
signal consumiu(item: DadosItem)
## Levou um tiro vindo dali: a tela mostra de que lado.
signal ferido_de(lugar: Vector3)
## Abre a conversa com uma pessoa.
signal conversa_aberta(quem: Humano)
## Alguém por perto falou: a tela mostra o nome e a frase.
signal ouviu_fala(quem: StringName, frase: StringName)

const LIMITE_QUEDA: float = -30.0
## Velocidade de queda, em m/s, a partir da qual machuca e a que quebra a perna.
const QUEDA_MACHUCA: float = 9.5
const QUEDA_FRATURA: float = 12.0
const CHANCE_DE_SANGRAR: float = 0.3

@export var dados: DadosMovimento

var agachado: bool = false
var correndo: bool = false
var mirando: bool = false
## Verdadeiro em cenas, dormindo ou morto: o jogador não obedece aos controles.
var bloqueado: bool = false
## Escolhendo onde montar um móvel: anda e olha, mas não ataca nem usa nada.
var construindo: bool = false
## 0 seco, 1 encharcado. Só muda a aparência.
var molhado: float = 0.0
## Onde está escondido, ou null.
var escondido: Esconderijo
## O veículo que está dirigindo, ou null.
var dirigindo: VeiculoVivo
## Quanto da perna está dentro do mar, de 0 a 1: anda-se mais devagar.
var na_agua: float = 0.0
var inventario: Inventario = Inventario.new()
var documentos: Array[DadosDocumento] = []

var _quer_correr: bool = false
var _tempo_no_ar: float = 0.0
var _tempo_pulo_pedido: float = INF
var _ponto_inicial: Vector3

@onready var camera: CameraJogador = $CameraJogador
@onready var corpo: CorpoPersonagem = $Corpo
@onready var sobrevivencia: Sobrevivencia = $Sobrevivencia
@onready var detector: DetectorInteracao = $Detector
@onready var combate: Combate = $Combate
@onready var tiro: Tiro = $Tiro
@onready var arremesso: Arremesso = $Arremesso
@onready var agarrao: Agarrao = $Agarrao
@onready var salto: SaltoJanela = $Salto
@onready var furtividade: Furtividade = $Furtividade
@onready var passos: Passos = $Passos
@onready var _colisao: CollisionShape3D = $Colisao
@onready var _capsula: CapsuleShape3D = _colisao.shape


func _ready() -> void:
	add_to_group(&"jogador")
	_ponto_inicial = global_position
	_ajustar_capsula(dados.altura_em_pe)
	# O corpo começa virado para onde o cenário mandou; a câmera assume esse ângulo.
	camera.iniciar(self, rotation.y)
	corpo.iniciar(self, rotation.y)
	rotation.y = 0.0
	sobrevivencia.aviso.connect(aviso.emit)
	inventario.mudou.connect(_ao_mudar_inventario)
	inventario.item_recebido.connect(_ao_receber_item)
	inventario.arma_quebrou.connect(_ao_quebrar_arma)
	inventario.peca_rasgou.connect(_ao_rasgar)
	inventario.arma_gasta.connect(aviso.emit.bind(&"AVISO_ARMA_GASTA"))


func _physics_process(delta: float) -> void:
	if dirigindo != null:
		_dirigir()
		return
	if salto.ativo:
		_parar_acoes()
		_pegar_chuva(delta)
		salto.mover(delta)
		return
	var preso: bool = bloqueado or agarrao.ativo()
	var entrada: Vector2 = Vector2.ZERO if preso else Entrada.mover()
	if escondido != null and Input.is_action_just_pressed(&"interagir"):
		escondido.sair()
	elif preso:
		_parar_acoes()
	else:
		_atualizar_estados(entrada)
	_mover(entrada, delta)
	_pular(delta)
	_pegar_chuva(delta)
	if correndo:
		sobrevivencia.gastar_correndo(delta)
	var queda: float = -velocity.y
	var estava_no_ar: bool = not is_on_floor()
	var rumo: Vector3 = velocity
	move_and_slide()
	Degrau.subir(self, rumo)
	if estava_no_ar and is_on_floor() and queda > 4.0:
		camera.impacto_queda(queda)
		passos.cair(queda)
		Entrada.vibrar(40, 0.5)
		_machucar_queda(queda)
	if global_position.y < LIMITE_QUEDA:
		voltar_ao_inicio()


## Passando pela janela: o corpo se dobra e não esbarra em nada até o outro lado.
func encolher() -> void:
	agachado = true
	collision_layer = 0
	_colisao.disabled = true


func desencolher(continua_agachado: bool) -> void:
	collision_layer = 2
	_colisao.disabled = false
	_ajustar_capsula(dados.altura_agachado)
	agachado = continua_agachado or not tem_espaco_para_levantar()
	if not agachado:
		_ajustar_capsula(dados.altura_em_pe)
	estado_mudou.emit()


## Entra num esconderijo, ou sai dele com null. Escondido, ninguém o vê nem esbarra nele.
func esconder(onde: Esconderijo) -> void:
	escondido = onde
	bloqueado = onde != null
	collision_layer = 0 if onde != null else 2
	velocity = Vector3.ZERO
	detector.procurar()


## Dentro do carro é ele quem anda; o jogador só vai junto.
func assumir_volante(veiculo: VeiculoVivo) -> void:
	dirigindo = veiculo
	_parar_acoes()
	if agachado:
		agachado = false
		_ajustar_capsula(dados.altura_em_pe)
		estado_mudou.emit()
	collision_layer = 0
	_colisao.disabled = true
	velocity = Vector3.ZERO
	camera.entrar_no_veiculo()
	detector.procurar()
	volante_mudou.emit()


func largar_volante(lugar: Vector3) -> void:
	dirigindo = null
	collision_layer = 2
	_colisao.disabled = false
	global_position = lugar
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	detector.procurar()
	volante_mudou.emit()


func _dirigir() -> void:
	if bloqueado:
		return
	if Input.is_action_just_pressed(&"trocar_camera"):
		camera.alternar()
	if Input.is_action_just_pressed(&"interagir"):
		if absf(dirigindo.rapidez) < 2.0:
			dirigindo.sair()
		else:
			aviso.emit(&"AVISO_PARE_O_CARRO")


## O lugar de agora vira o ponto de volta.
func fixar_inicio() -> void:
	_ponto_inicial = global_position
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func voltar_ao_inicio() -> void:
	salto.cancelar()
	if escondido != null:
		escondido.sair()
	if dirigindo != null:
		dirigindo.motorista = null
		largar_volante(_ponto_inicial)
	global_position = _ponto_inicial
	velocity = Vector3.ZERO
	reset_physics_interpolation()


## Começa agachado, sem animação: quem saiu do jogo embaixo de uma mesa volta embaixo dela.
func ja_agachado() -> void:
	agachado = true
	_ajustar_capsula(dados.altura_agachado)
	estado_mudou.emit()


func usar(pilha: PilhaItem) -> void:
	var item: DadosItem = pilha.item
	if item.lugar != DadosItem.Lugar.NENHUM:
		inventario.equipar(pilha)
		Sons.tocar(&"pegar_arma" if item.arma is DadosArmaFogo else &"roupa")
		return
	if not item.eh_consumivel():
		return
	if not sobrevivencia.precisa_de(item):
		aviso.emit(&"AVISO_SEM_NECESSIDADE")
		return
	var estado: PilhaItem.Estado = pilha.estado()
	inventario.retirar(pilha, 1)
	sobrevivencia.aplicar(item, estado)
	consumiu.emit(item)
	if item.sobra != null:
		inventario.adicionar(PilhaItem.new(item.sobra))
	match item.categoria:
		DadosItem.Categoria.COMIDA:
			Sons.tocar(&"comer")
		DadosItem.Categoria.BEBIDA:
			Sons.tocar(&"beber")
		_:
			_som_do_remedio(item)


func _som_do_remedio(item: DadosItem) -> void:
	if item.estanca_sangramento:
		Sons.tocar(&"faixa")
	elif item.horas_analgesico > 0.0 or item.horas_antibiotico > 0.0:
		Sons.tocar(&"comprimido")
	elif item.imobiliza_fratura:
		Sons.tocar(&"bandagem")
	else:
		Sons.tocar(&"beber")


func largar(pilha: PilhaItem) -> void:
	var solta: PilhaItem = pilha.copiar()
	inventario.retirar(pilha, pilha.quantidade)
	var frente: Vector3 = Basis(Vector3.UP, camera.guinada) * Vector3(randf_range(-0.2, 0.2), 0.0, -0.45)
	# Contra a parede, o item cai nos pés, para não ir parar do outro lado.
	if test_move(global_transform, frente):
		frente = Vector3.ZERO
	ItemNoChao.largar(solta, get_parent(), global_position + frente)


func guardar_documento(documento: DadosDocumento) -> void:
	if not documentos.any(func(papel: DadosDocumento) -> bool: return papel.id == documento.id):
		documentos.append(documento)


func velocidade_no_chao() -> float:
	return Vector2(velocity.x, velocity.z).length()


func altura_dos_olhos() -> float:
	return dados.olhos_agachado if agachado else dados.olhos_em_pe


func tem_espaco_para_levantar() -> bool:
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	# Um pouco mais fina e alta que o chão, para paredes e piso não contarem como teto.
	capsula.radius = _capsula.radius - 0.04
	capsula.height = dados.altura_em_pe - 0.1
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = capsula
	consulta.transform = Transform3D(
		Basis.IDENTITY, global_position + Vector3.UP * (dados.altura_em_pe * 0.5 + 0.05))
	consulta.collision_mask = collision_mask
	consulta.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


func _atualizar_estados(entrada: Vector2) -> void:
	var antes: Array[bool] = [agachado, correndo, mirando]

	if Input.is_action_just_pressed(&"trocar_camera"):
		camera.alternar()
	if Input.is_action_just_pressed(&"agachar"):
		if agachado:
			_levantar()
		else:
			agachado = true
			_quer_correr = false
			_ajustar_capsula(dados.altura_agachado)

	mirando = _ler_botao(&"mirar", mirando)
	_quer_correr = _ler_botao(&"correr", _quer_correr)
	if Entrada.usa_alternancia() and entrada.length() < 0.2:
		_quer_correr = false

	var pode_correr: bool = entrada.length() > 0.6 and entrada.y < 0.2 and not mirando \
		and sobrevivencia.pode_correr()
	correndo = pode_correr and (_quer_correr or Entrada.correr_forcado)
	if correndo and agachado and not _levantar():
		correndo = false

	if construindo:
		if antes != [agachado, correndo, mirando]:
			estado_mudou.emit()
		return
	if Input.is_action_just_pressed(&"atacar"):
		if tiro.arma() != null:
			tiro.puxar_gatilho()
		else:
			combate.atacar()
	if Input.is_action_just_pressed(&"recarregar"):
		tiro.recarregar()
	if Input.is_action_just_pressed(&"trocar_arma"):
		trocar_arma()
	if Input.is_action_just_pressed(&"lanterna"):
		tiro.alternar_lanterna()
	if Input.is_action_just_pressed(&"interagir"):
		detector.procurar()
		if detector.alvo != null:
			pegou.emit(detector.alvo.ponto_foco())
			detector.alvo.interagir(self)
		else:
			aviso.emit(&"AVISO_NADA_INTERAGIR")

	if antes != [agachado, correndo, mirando]:
		estado_mudou.emit()


func _pegar_chuva(delta: float) -> void:
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	var chuva: float = clima.fora if clima != null and clima.chovendo() else 0.0
	# Encharca em poucos segundos e demora bem mais para secar.
	molhado = move_toward(molhado, chuva, delta * (0.15 if chuva > molhado else 0.015))


func _parar_acoes() -> void:
	combate.cancelar()
	tiro.cancelar()
	if correndo or mirando:
		correndo = false
		mirando = false
		_quer_correr = false
		estado_mudou.emit()


func _machucar_queda(queda: float) -> void:
	if queda < QUEDA_MACHUCA:
		return
	sobrevivencia.ferir((queda - QUEDA_MACHUCA) * 9.0 + 8.0, &"MORTE_QUEDA")
	if queda >= QUEDA_FRATURA and not sobrevivencia.morto():
		sobrevivencia.fraturar()


func _ao_mudar_inventario() -> void:
	sobrevivencia.aquecimento_roupa = inventario.aquecimento()


## A primeira arma vai direto para a mão; as outras se trocam na mochila.
func _ao_receber_item(item: DadosItem, _quantidade: int) -> void:
	if item.arma != null and item.arma is not DadosArremesso and inventario.arma() == null:
		for pilha: PilhaItem in inventario.pilhas:
			if pilha.item == item:
				inventario.equipar.call_deferred(pilha)
				return


func _ao_quebrar_arma(_item: DadosItem) -> void:
	aviso.emit(&"AVISO_ARMA_QUEBROU")
	Sons.tocar(&"porta_trancada", -2.0)
	pegar_outra(null)


## Puxa da mochila outra igual ou, se não houver, a próxima arma de verdade.
func pegar_outra(igual: DadosItem) -> void:
	for pilha: PilhaItem in inventario.pilhas:
		if igual != null and pilha.item == igual:
			inventario.equipar.call_deferred(pilha)
			return
	for pilha: PilhaItem in inventario.pilhas:
		if pilha.item.arma != null and pilha.item.arma is not DadosArremesso:
			inventario.equipar.call_deferred(pilha)
			return


## Passa para a próxima arma da mochila; a da mão vai para o fim da fila.
func trocar_arma() -> void:
	if combate.batendo():
		return
	for pilha: PilhaItem in inventario.pilhas:
		if pilha.item.arma != null and (inventario.na_mao() == null or pilha.item != inventario.na_mao().item):
			inventario.equipar(pilha)
			Sons.tocar(&"pegar_arma" if pilha.item.arma is DadosArmaFogo else &"roupa", -8.0)
			return
	aviso.emit(&"AVISO_SEM_OUTRA_ARMA")


## Uma mordida cai em uma parte do corpo. Devolve verdadeiro se passou pelo traje.
func ser_mordido(rasteja: bool, agarrado: bool) -> bool:
	var lugar: DadosItem.Lugar = Protecao.sortear(rasteja, agarrado)
	var peca: PilhaItem = inventario.equipados.get(lugar)
	var segurou: bool = randf() < Protecao.chance(peca)
	if peca != null:
		inventario.gastar_peca(lugar, peca.item.protecao.desgaste * randf_range(0.8, 1.2))
	if segurou:
		Sons.tocar(&"rasgo", -4.0)
		aviso.emit(&"AVISO_TRAJE_SEGUROU")
		return false
	sobrevivencia.levar_mordida()
	return true


## Um tiro de outra pessoa. O colete segura parte do que vai no tronco, e se gasta com isso.
func levar_tiro(dano: float, parte: Alvo.Parte, de_onde: Vector3) -> void:
	if sobrevivencia.morto():
		return
	var lugar: DadosItem.Lugar = DadosItem.Lugar.TRONCO
	if parte == Alvo.Parte.CABECA:
		lugar = DadosItem.Lugar.CABECA
	elif parte == Alvo.Parte.PERNAS:
		lugar = DadosItem.Lugar.PERNAS
	var peca: PilhaItem = inventario.equipados.get(lugar)
	if peca != null and peca.item.protecao != null:
		dano *= 1.0 - 0.6 * Protecao.chance(peca)
		inventario.gastar_peca(lugar, peca.item.protecao.desgaste * 2.0)
	if randf() < CHANCE_DE_SANGRAR and dano > 6.0:
		sobrevivencia.sangrar()
	sobrevivencia.ferir(dano, &"MORTE_TIRO")
	Sons.tocar(&"golpe_corpo", -2.0)
	Sons.tocar(&"dor", -4.0)
	Entrada.vibrar(160, 1.0)
	camera.abalar(0.35, 1.2)
	ferido_de.emit(de_onde)


func _ao_rasgar(_item: DadosItem) -> void:
	aviso.emit.call_deferred(&"AVISO_TRAJE_RASGOU")
	Sons.tocar(&"rasgo")


func _ler_botao(acao: StringName, valor_atual: bool) -> bool:
	if not Entrada.usa_alternancia():
		return Input.is_action_pressed(acao)
	return not valor_atual if Input.is_action_just_pressed(acao) else valor_atual


func _levantar() -> bool:
	if not tem_espaco_para_levantar():
		aviso.emit(&"AVISO_SEM_ESPACO")
		return false
	agachado = false
	_ajustar_capsula(dados.altura_em_pe)
	return true


func _ajustar_capsula(altura: float) -> void:
	_capsula.height = altura
	_colisao.position.y = altura * 0.5


func _mover(entrada: Vector2, delta: float) -> void:
	var rapidez: float = dados.velocidade_andar
	if agachado:
		rapidez = dados.velocidade_agachado
	elif mirando:
		rapidez = dados.velocidade_mirando
	elif correndo:
		rapidez = dados.velocidade_correr
	if entrada.y > 0.0:
		rapidez *= lerpf(1.0, dados.fator_para_tras, entrada.y)
	rapidez *= sobrevivencia.fator_velocidade() * inventario.fator_velocidade() * lerpf(1.0, 0.45, na_agua)

	var direcao: Vector3 = (Basis(Vector3.UP, camera.guinada)
		* Vector3(entrada.x, 0.0, entrada.y))
	var alvo: Vector3 = direcao * rapidez
	var taxa: float = dados.aceleracao if entrada != Vector2.ZERO else dados.desaceleracao
	if not is_on_floor():
		taxa = dados.aceleracao_no_ar
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(alvo, taxa * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _pular(delta: float) -> void:
	if is_on_floor():
		_tempo_no_ar = 0.0
	else:
		_tempo_no_ar += delta
		velocity.y -= dados.gravidade * delta

	_tempo_pulo_pedido += delta
	if Input.is_action_just_pressed(&"pular") and not bloqueado and not agarrao.ativo():
		var janela: Janela = salto.na_frente()
		if janela != null:
			janela.interagir(self)
			return
		# Agachado, o botão de pulo só levanta, como a maioria dos jogadores espera.
		if agachado:
			_levantar()
			estado_mudou.emit()
			return
		if sobrevivencia.stamina < sobrevivencia.dados.custo_pulo or sobrevivencia.fratura:
			aviso.emit(&"AVISO_SEM_FORCA")
			return
		_tempo_pulo_pedido = 0.0

	if (_tempo_pulo_pedido <= dados.memoria_pulo
			and _tempo_no_ar <= dados.tolerancia_beirada and not agachado):
		sobrevivencia.gastar_stamina(sobrevivencia.dados.custo_pulo)
		velocity.y = sqrt(2.0 * dados.gravidade * dados.altura_pulo)
		_tempo_pulo_pedido = INF
		_tempo_no_ar = INF

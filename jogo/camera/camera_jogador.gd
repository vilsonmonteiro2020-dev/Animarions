class_name CameraJogador
extends Node3D
## Uma única câmera que faz primeira e terceira pessoa e desliza entre as duas.

signal modo_mudou(primeira_pessoa: bool)

@export var dados: DadosCamera

## Ângulo horizontal, em radianos. O jogador usa para saber o que é "frente".
var guinada: float = 0.0
## Ângulo vertical, em radianos. Positivo olha para cima.
var inclinacao: float = 0.0

## Posição imposta por uma cena, como o jogador deitado. Vale conforme peso_cena.
var pose_cena: Transform3D = Transform3D.IDENTITY
var peso_cena: float = 0.0
## De dentro do esconderijo dá para espiar um pouco para os lados.
var _espiada: Vector2 = Vector2.ZERO

var _jogador: Jogador
var _primeira: bool = true
## 0 = primeira pessoa, 1 = terceira pessoa.
var _mistura: float = 0.0
var _altura_olhos: float = 1.66
var _distancia: float = 0.0
var _fase_balanco: float = 0.0
var _forca_balanco: float = 0.0
var _afundar: float = 0.0
## Tranco curto ao acertar ou apanhar. Só mexe na imagem, nunca na mira.
var _tranco: Vector2 = Vector2.ZERO
var _forma_colisao: SphereShape3D = SphereShape3D.new()

@onready var lente: Camera3D = $Lente
@onready var maos: MaosPrimeiraPessoa = $Lente/Maos


func iniciar(jogador: Jogador, guinada_inicial: float) -> void:
	_jogador = jogador
	guinada = guinada_inicial
	_primeira = Configuracoes.obter_bool(&"primeira_pessoa")
	_mistura = 0.0 if _primeira else 1.0
	_altura_olhos = jogador.altura_dos_olhos()
	_distancia = dados.distancia
	_forma_colisao.radius = dados.raio_colisao
	lente.make_current()
	maos.iniciar(jogador, lente)
	jogador.combate.acertou.connect(func(_zumbi: Zumbi) -> void: tranco(Vector2(-0.018, 0.012)))


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	_girar(delta)
	_mistura = move_toward(_mistura, 0.0 if _primeira else 1.0, delta / dados.tempo_troca)
	var peso: float = smoothstep(0.0, 1.0, _mistura)
	_altura_olhos = lerpf(_altura_olhos, _jogador.altura_dos_olhos(), 1.0 - exp(-12.0 * delta))
	_afundar = lerpf(_afundar, 0.0, 1.0 - exp(-9.0 * delta))

	var giro: Basis = Basis.from_euler(Vector3(inclinacao, guinada, 0.0))
	var olhos: Vector3 = (_jogador.get_global_transform_interpolated().origin
		+ Vector3.UP * (_altura_olhos - _afundar))
	var perto: Vector3 = olhos + giro * _calcular_balanco(delta)
	var longe: Vector3 = _posicao_terceira(olhos, giro, delta) if peso > 0.0 else perto
	global_transform = Transform3D(giro, perto.lerp(longe, peso))
	if peso_cena > 0.0:
		global_transform = global_transform.interpolate_with(
			pose_cena * Transform3D(Basis.from_euler(Vector3(_espiada.y, _espiada.x, 0.0)), Vector3.ZERO), peso_cena)

	_tranco = _tranco.lerp(Vector2.ZERO, 1.0 - exp(-11.0 * delta))
	lente.rotation = Vector3(_tranco.x, 0.0, _tranco.y)
	_atualizar_lente(peso, delta)
	_atualizar_visibilidade(olhos)


func alternar() -> void:
	_primeira = not _primeira
	Configuracoes.definir(&"primeira_pessoa", _primeira)
	Configuracoes.salvar()
	modo_mudou.emit(_primeira)


func em_primeira_pessoa() -> bool:
	return _primeira


## Muda a câmera sem gravar como preferência do jogador.
func impor_primeira_pessoa() -> void:
	_primeira = true
	_mistura = 0.0


func voltar_a_preferencia() -> void:
	_primeira = Configuracoes.obter_bool(&"primeira_pessoa")


func impacto_queda(velocidade: float) -> void:
	_afundar = clampf(velocidade * 0.02, 0.0, 0.25)


func tranco(forca: Vector2) -> void:
	if Configuracoes.obter_bool(&"balanco_camera"):
		_tranco += forca


func _girar(delta: float) -> void:
	var olhar: Vector2 = Entrada.consumir_olhar(delta)
	if _jogador.escondido != null:
		_espiada = (_espiada - Vector2(olhar.x, olhar.y)).clamp(Vector2(-0.6, -0.25), Vector2(0.6, 0.25))
	else:
		_espiada = Vector2.ZERO if peso_cena <= 0.0 else _espiada
	if _jogador.bloqueado:
		return
	if _jogador.agarrao.ativo():
		_encarar(_jogador.agarrao.zumbi, delta)
		return
	if _jogador.mirando:
		olhar *= dados.fator_sensibilidade_mira
	maos.olhar(olhar, delta)
	guinada = wrapf(guinada - olhar.x, -PI, PI)
	var limite: float = deg_to_rad(dados.limite_vertical)
	inclinacao = clampf(inclinacao - olhar.y, -limite, limite)


## Agarrado, o jogador é virado para quem o segura. Só nessa hora a câmera gira sozinha.
func _encarar(quem: Zumbi, delta: float) -> void:
	var ate: Vector3 = quem.ponto_da_cabeca() - (_jogador.global_position + Vector3.UP * _altura_olhos)
	var suave: float = 1.0 - exp(-9.0 * delta)
	guinada = lerp_angle(guinada, atan2(-ate.x, -ate.z), suave)
	inclinacao = lerpf(inclinacao, clampf(atan2(ate.y, Vector2(ate.x, ate.z).length()), -0.9, 0.3), suave)


func _calcular_balanco(delta: float) -> Vector3:
	var ligado: bool = Configuracoes.obter_bool(&"balanco_camera")
	var velocidade: float = _jogador.velocidade_no_chao() if _jogador.is_on_floor() else 0.0
	var alvo: float = clampf(velocidade / 5.0, 0.0, 1.0) if ligado else 0.0
	_forca_balanco = lerpf(_forca_balanco, alvo, 1.0 - exp(-8.0 * delta))
	_fase_balanco = fmod(_fase_balanco + velocidade * delta * dados.balanco_por_metro, TAU * 2.0)
	if maos.visible:
		maos.animar(_fase_balanco, _forca_balanco, delta)
	return Vector3(
		sin(_fase_balanco * 0.5) * dados.balanco_lateral,
		sin(_fase_balanco) * dados.balanco_vertical, 0.0) * _forca_balanco


## Sai da cabeça, vai até o ombro e recua, parando antes de qualquer parede.
func _posicao_terceira(olhos: Vector3, giro: Basis, delta: float) -> Vector3:
	var lateral: float = dados.ombro_mirando if _jogador.mirando else dados.ombro
	var recuo: float = dados.distancia_mirando if _jogador.mirando else dados.distancia
	var para_ombro: Vector3 = Basis(Vector3.UP, guinada) * Vector3(lateral, dados.altura_extra, 0.0)
	var ombro: Vector3 = olhos + para_ombro * _trecho_livre(olhos, para_ombro)
	var para_tras: Vector3 = giro * Vector3(0.0, 0.0, recuo)
	var livre: float = recuo * _trecho_livre(ombro, para_tras)
	# Aproxima na hora, para nunca atravessar a parede; afasta devagar, para não dar tranco.
	if livre < _distancia:
		_distancia = livre
	else:
		_distancia = lerpf(_distancia, livre, 1.0 - exp(-dados.rapidez_afastar * delta))
	return ombro + para_tras.normalized() * _distancia


## Quanto do caminho está livre, de 0 a 1, para uma esfera do tamanho da câmera.
func _trecho_livre(origem: Vector3, movimento: Vector3) -> float:
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = _forma_colisao
	consulta.transform = Transform3D(Basis.IDENTITY, origem)
	consulta.motion = movimento
	consulta.collision_mask = dados.camadas_colisao
	consulta.exclude = [_jogador.get_rid()]
	var resultado: PackedFloat32Array = (
		get_world_3d().direct_space_state.cast_motion(consulta))
	return resultado[0]


func _atualizar_lente(peso: float, delta: float) -> void:
	var campo: float = lerpf(dados.campo_primeira, dados.campo_terceira, peso)
	if _jogador.mirando:
		campo -= dados.zoom_mira
	elif _jogador.correndo:
		campo += dados.abertura_corrida
	lente.fov = lerpf(lente.fov, campo, 1.0 - exp(-10.0 * delta))


func _atualizar_visibilidade(olhos: Vector3) -> void:
	# Encostada na parede, a câmera entraria na cabeça do personagem: melhor escondê-lo.
	# Numa cena, a câmera é o próprio jogador deitado: o corpo em pé não pode aparecer.
	var longe: bool = (peso_cena <= 0.0
		and global_position.distance_to(olhos) > dados.distancia_esconder_corpo)
	_jogador.corpo.definir_visivel(longe)
	maos.visible = _primeira and not longe and not _jogador.bloqueado

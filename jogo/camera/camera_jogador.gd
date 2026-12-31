class_name CameraJogador
extends Node3D
## Uma única câmera que faz primeira e terceira pessoa e desliza entre as duas.

signal modo_mudou(primeira_pessoa: bool)

const FORMA_FACHO: Shader = preload("res://mundo/floresta/feixe.gdshader")

@export var dados: DadosCamera

## Ângulo horizontal, em radianos. O jogador usa para saber o que é "frente".
var guinada: float = 0.0
## Ângulo vertical, em radianos. Positivo olha para cima.
var inclinacao: float = 0.0

## Posição imposta por uma cena, como o jogador deitado. Vale conforme peso_cena.
var pose_cena: Transform3D = Transform3D.IDENTITY
var peso_cena: float = 0.0
## A cena é vista por outra pessoa, e não pelos olhos do jogador: o corpo dele aparece inteiro.
var de_fora: bool = false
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
## Susto da câmera, de 0 a 1: some sozinho. O tremor cresce com o quadrado dele.
var _abalo: float = 0.0
## Graus somados ao campo de visão por um instante, no tiro ou na pancada.
var _chute: float = 0.0
var _campo: float = 62.0
var _vida: float = -1.0
var _facho: MeshInstance3D
## 0 a pé, 1 sentado no carro. Ao entrar e sair, a vista desliza.
var _no_carro: float = 0.0
var _de_fora: Vector3 = Vector3.ZERO
var _rumo_do_carro: float = 0.0
var _lanterna: SpotLight3D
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
	_lanterna = _criar_lanterna()
	jogador.combate.acertou.connect(func(_zumbi: Zumbi) -> void:
		tranco(Vector2(-0.018, 0.012))
		abalar(0.28, -1.2))
	jogador.tiro.atirou.connect(func() -> void: abalar(0.42, 3.2))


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
	var carro: VeiculoVivo = _jogador.dirigindo
	if carro != null:
		giro = _acompanhar(carro, peso)
		olhos = carro.chassi.get_global_transform_interpolated() * carro.dados.olhos
		_no_carro = move_toward(_no_carro, 1.0, delta / 0.45)
		olhos = _de_fora.lerp(olhos, smoothstep(0.0, 1.0, _no_carro))
	else:
		_de_fora = olhos
	var perto: Vector3 = olhos + giro * _calcular_balanco(delta)
	var longe: Vector3 = _posicao_terceira(olhos, giro, delta) if peso > 0.0 else perto
	global_transform = Transform3D(giro, perto.lerp(longe, peso))
	if peso_cena > 0.0:
		global_transform = global_transform.interpolate_with(
			pose_cena * Transform3D(Basis.from_euler(Vector3(_espiada.y, _espiada.x, 0.0)), Vector3.ZERO), peso_cena)

	_tranco = _tranco.lerp(Vector2.ZERO, 1.0 - exp(-11.0 * delta))
	if _jogador.sobrevivencia.vida < _vida - 3.0:
		abalar(clampf((_vida - _jogador.sobrevivencia.vida) * 0.03, 0.3, 0.8), -2.0)
	_vida = _jogador.sobrevivencia.vida
	lente.rotation = Vector3(_tranco.x, 0.0, _tranco.y) + _tremer(delta)
	_atualizar_lente(peso, delta)
	_atualizar_visibilidade(olhos)
	_iluminar(olhos, giro)


func entrar_no_veiculo() -> void:
	_no_carro = 0.0
	_rumo_do_carro = _jogador.dirigindo.global_rotation.y
	guinada = _rumo_do_carro
	inclinacao = -0.13 if _primeira else -0.05


## No carro a vista vira junto com ele, e a pessoa ainda olha para onde quiser.
func _acompanhar(carro: VeiculoVivo, peso: float) -> Basis:
	var corpo: Basis = carro.chassi.get_global_transform_interpolated().basis.orthonormalized()
	var rumo: float = atan2(corpo.z.x, corpo.z.z)
	guinada = wrapf(guinada + angle_difference(_rumo_do_carro, rumo), -PI, PI)
	_rumo_do_carro = rumo
	var tomba: Basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, corpo.y), 1.0 - peso))
	return tomba * Basis.from_euler(Vector3(inclinacao, guinada, 0.0))


func _criar_lanterna() -> SpotLight3D:
	var luz: SpotLight3D = SpotLight3D.new()
	luz.top_level = true
	luz.light_color = Color(1.0, 0.95, 0.84)
	luz.light_energy = 5.0
	luz.spot_range = 24.0
	luz.spot_angle = 27.0
	luz.spot_angle_attenuation = 0.8
	luz.spot_attenuation = 0.8
	luz.visible = false
	add_child(luz)
	# O facho que a névoa e a poeira deixam ver.
	_facho = MeshInstance3D.new()
	_facho.mesh = Jipe.criar_cone(7.0, 0.04, 2.4)
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = FORMA_FACHO
	tinta.set_shader_parameter(&"cor", Color(1.0, 0.95, 0.84))
	_facho.material_override = tinta
	_facho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	luz.add_child(_facho)
	Configuracoes.mudou.connect(_ajustar_lanterna)
	_ajustar_lanterna.call_deferred()
	return luz


func _ajustar_lanterna() -> void:
	# Sombra de lanterna é cara: só na qualidade alta.
	_lanterna.shadow_enabled = (Configuracoes.obter_bool(&"sombras") and Configuracoes.obter_bool(&"luz_dinamica")
		and Configuracoes.obter_int(&"qualidade") == Graficos.Qualidade.ALTA)
	_facho.visible = Configuracoes.obter_bool(&"neblina_volumetrica")
	(_facho.material_override as ShaderMaterial).set_shader_parameter(&"forca", 0.13)


## O facho sai da arma, e não da cabeça, para as sombras do cenário ficarem naturais.
func _iluminar(olhos: Vector3, giro: Basis) -> void:
	_lanterna.visible = _jogador.tiro.lanterna_acesa()
	if _lanterna.visible:
		var atraso: Basis = lente.global_basis if _primeira else giro
		_lanterna.global_transform = Transform3D(atraso, olhos + giro * Vector3(0.12, -0.12, -0.45))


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
	if velocidade > 4.0:
		abalar(clampf(velocidade * 0.05, 0.2, 0.7), 1.5)


## Impacto: treme por um instante e abre (ou fecha) o campo de visão. Nunca acontece só por andar.
func abalar(quanto: float, graus: float = 0.0) -> void:
	if Configuracoes.obter_bool(&"tremor_camera"):
		_abalo = clampf(_abalo + quanto, 0.0, 1.0)
	if Configuracoes.obter_bool(&"campo_dinamico"):
		_chute = clampf(_chute + graus, -5.0, 6.0)


func _tremer(delta: float) -> Vector3:
	_abalo = move_toward(_abalo, 0.0, delta * 1.9)
	if _abalo <= 0.0:
		return Vector3.ZERO
	var t: float = Time.get_ticks_msec() * 0.001
	# Somas de ondas que não se repetem: treme sem parecer um motor.
	var onda: Vector3 = Vector3(sin(t * 61.0) + sin(t * 37.0 + 1.3), sin(t * 53.0 + 0.7) + sin(t * 41.0), sin(t * 47.0 + 2.1) + sin(t * 29.0))
	return onda * Vector3(0.011, 0.011, 0.016) * _abalo * _abalo


func tranco(forca: Vector2) -> void:
	if Configuracoes.obter_bool(&"balanco_camera"):
		_tranco += forca


func _girar(delta: float) -> void:
	var olhar: Vector2 = Entrada.consumir_olhar(delta)
	if _jogador.escondido != null:
		_espiada = (_espiada - Vector2(olhar.x, olhar.y)).clamp(Vector2(-0.6, -0.25), Vector2(0.6, 0.25))
	else:
		_espiada = Vector2.ZERO if peso_cena <= 0.0 or de_fora else _espiada
	if _jogador.bloqueado:
		return
	if _jogador.agarrao.ativo():
		_encarar(_jogador.agarrao.zumbi, delta)
		return
	if de_fora:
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
	if _jogador.dirigindo != null:
		return _atras_do_carro(_jogador.dirigindo, giro, delta)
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


func _atras_do_carro(carro: VeiculoVivo, giro: Basis, delta: float) -> Vector3:
	var meio: Vector3 = carro.get_global_transform_interpolated() * Vector3(0.0, carro.dados.tamanho.y * 0.80, 0.0)
	var recuo: float = carro.dados.tamanho.z * 1.35
	var para_tras: Vector3 = giro * Vector3(0.0, 0.14, 1.0).normalized() * recuo
	var livre: float = recuo * _trecho_livre(meio, para_tras)
	_distancia = livre if livre < _distancia else lerpf(_distancia, livre, 1.0 - exp(-dados.rapidez_afastar * delta))
	return meio + para_tras.normalized() * _distancia


## Quanto do caminho está livre, de 0 a 1, para uma esfera do tamanho da câmera.
func _trecho_livre(origem: Vector3, movimento: Vector3) -> float:
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = _forma_colisao
	consulta.transform = Transform3D(Basis.IDENTITY, origem)
	consulta.motion = movimento
	consulta.collision_mask = dados.camadas_colisao
	consulta.exclude = [_jogador.get_rid()]
	if _jogador.dirigindo != null:
		consulta.exclude = [_jogador.get_rid(), _jogador.dirigindo.get_rid()]
	var resultado: PackedFloat32Array = (
		get_world_3d().direct_space_state.cast_motion(consulta))
	return resultado[0]


func _atualizar_lente(peso: float, delta: float) -> void:
	var campo: float = lerpf(dados.campo_primeira, dados.campo_terceira, peso)
	if _jogador.mirando:
		campo -= dados.zoom_mira + _aproximacao()
	elif de_fora:
		campo = 44.0
		_campo = campo
	elif _jogador.dirigindo != null:
		if Configuracoes.obter_bool(&"campo_dinamico"):
			campo += 9.0 * clampf(absf(_jogador.dirigindo.rapidez) / 24.0, 0.0, 1.0)
	elif _jogador.correndo and Configuracoes.obter_bool(&"campo_dinamico"):
		campo += dados.abertura_corrida
	# O chute vem inteiro na hora e volta depressa; o resto muda com calma.
	_campo = lerpf(_campo, campo, 1.0 - exp(-8.0 * delta))
	_chute = lerpf(_chute, 0.0, 1.0 - exp(-13.0 * delta))
	lente.fov = _campo + _chute


## A mira de ponto vermelho aproxima mais, só em primeira pessoa.
func _aproximacao() -> float:
	var arma: PilhaItem = _jogador.tiro.arma()
	var mira: PilhaItem = arma.peca(DadosPeca.Tipo.MIRA) if arma != null else null
	return mira.item.peca.aproxima if mira != null and _primeira else 0.0


func _atualizar_visibilidade(olhos: Vector3) -> void:
	# Encostada na parede, a câmera entraria na cabeça do personagem: melhor escondê-lo.
	# Numa cena, a câmera é o próprio jogador deitado: o corpo em pé não pode aparecer.
	var longe: bool = de_fora or (peso_cena <= 0.0
		and global_position.distance_to(olhos) > dados.distancia_esconder_corpo)
	# Sentado ao volante o corpo aparece sempre; em primeira pessoa, sem a cabeça.
	var sentado: bool = _jogador.dirigindo != null
	_jogador.corpo.definir_visivel(longe or sentado)
	_jogador.corpo.sem_cabeca = sentado and not longe
	maos.visible = not sentado and _primeira and not longe and not _jogador.bloqueado

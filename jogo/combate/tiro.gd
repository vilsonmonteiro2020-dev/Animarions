class_name Tiro
extends Node
## Arma de fogo na mão: gatilho, recuo, recarga e engasgo. Quem escolhe o que o disparo acerta é
## Balistica; as mãos leem daqui o tempo de cada coisa para se mexer.

signal atirou
signal mudou

enum Fase {NENHUMA, ABRE, CARGA, FECHA}

## Abaixo disso a arma começa a engasgar.
const DURABILIDADE_BOA: float = 40.0
const CHANCE_DE_EMPERRAR: float = 0.22
const TEMPO_ABRE: float = 0.55
const TEMPO_FECHA: float = 0.65
## Em que parte da recarga o carregador novo encaixa.
const ENCAIXE: float = 0.66
const TEMPO_DESTRAVA: float = 0.9
const RECUPERA_ABERTURA: float = 1.9
## Andar, correr e mirar mudam o espalhamento.
const ABRE_ANDANDO: float = 1.5
const ABRE_CORRENDO: float = 2.6
const FECHA_AGACHADO: float = 0.75

var fase: Fase = Fase.NENHUMA
## Segundos desde o último tiro; grande quando faz tempo.
var desde_o_tiro: float = 100.0
var lanterna: bool = false
## Destravando uma arma emperrada: o mesmo gesto do ferrolho, sem trocar munição.
var destravando: bool = false

var _tempo: float = 0.0
var _abertura: float = 0.0
var _parar: bool = false
var _voltas: int = 0
var _de: PilhaItem

@onready var _jogador: Jogador = get_parent()


## A arma de fogo na mão, ou null.
func arma() -> PilhaItem:
	var pilha: PilhaItem = _jogador.inventario.na_mao()
	return pilha if pilha != null and pilha.item.arma is DadosArmaFogo else null


func recarregando() -> bool:
	return fase != Fase.NENHUMA


## De 0 a 1 dentro da fase atual.
func parte() -> float:
	return clampf(_tempo / _duracao(), 0.0, 1.0)


func voltas_do_tambor() -> int:
	return _voltas


## Coice de agora, de 0 a 1.
func coice() -> float:
	return exp(-desde_o_tiro * 11.0) * smoothstep(0.0, 0.02, desde_o_tiro)


## Metade da abertura dos tiros agora, em radianos. O ponto de mira mostra isto.
func espalha() -> float:
	var pilha: PilhaItem = arma()
	if pilha == null:
		return 0.0
	var dados: DadosArmaFogo = pilha.item.arma
	var graus: float = dados.dispersao_mirando if _jogador.mirando else dados.dispersao
	if _jogador.correndo:
		graus *= ABRE_CORRENDO
	elif _jogador.velocidade_no_chao() > 0.4:
		graus *= ABRE_ANDANDO
	if _jogador.agachado:
		graus *= FECHA_AGACHADO
	graus += _abertura * (2.2 if not _jogador.mirando else 0.9)
	return deg_to_rad(graus * pilha.fator(&"dispersao"))


func puxar_gatilho() -> void:
	var pilha: PilhaItem = arma()
	var dados: DadosArmaFogo = pilha.item.arma
	if recarregando():
		# Um toque interrompe a recarga de bala em bala.
		_parar = dados.uma_a_uma and pilha.municao > 0
		return
	if desde_o_tiro < dados.duracao or _jogador.combate.batendo():
		return
	if pilha.municao <= 0 or pilha.emperrada or pilha.durabilidade <= 0.0:
		if _jogador.combate.tem_alvo(dados.coronhada):
			_jogador.combate.atacar(dados.coronhada)
			return
		Sons.tocar(&"arma_seca", -6.0)
		if pilha.durabilidade <= 0.0:
			_jogador.aviso.emit(&"AVISO_ARMA_SEM_CONSERTO")
		elif pilha.emperrada:
			_jogador.aviso.emit(&"AVISO_EMPERROU")
		else:
			recarregar()
		return
	_atirar(pilha, dados)


func _atirar(pilha: PilhaItem, dados: DadosArmaFogo) -> void:
	pilha.municao -= 1
	_voltas += 1
	var silencio: float = pilha.fator(&"barulho")
	var abafado: bool = silencio < 1.0
	Balistica.disparar(_jogador, pilha, espalha())
	EfeitosTiro.de(_jogador).clarear(_ponta_do_cano(), 0.15 if abafado else 1.0)
	desde_o_tiro = 0.0
	_abertura = minf(_abertura + dados.coice * 9.0, 1.6)
	Sons.tocar(&"tiro_abafado" if abafado else dados.som, -3.0)
	Barulho.fazer(_jogador.global_position, dados.barulho * silencio, _jogador)
	Entrada.vibrar(roundi(40.0 + 500.0 * dados.coice), 0.8)
	var forca: float = dados.coice * pilha.fator(&"coice")
	_jogador.camera.tranco(Vector2(forca, randf_range(-0.25, 0.25) * forca))
	_gastar(pilha, dados)
	atirou.emit()
	mudou.emit()


func _ponta_do_cano() -> Vector3:
	var giro: Basis = Basis.from_euler(Vector3(_jogador.camera.inclinacao, _jogador.camera.guinada, 0.0))
	return _jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos() + giro * Vector3(0.05, -0.08, -0.8)


## A arma e o silenciador se gastam; arma ruim às vezes engasga.
func _gastar(pilha: PilhaItem, dados: DadosArmaFogo) -> void:
	_jogador.inventario.gastar_arma(dados.desgaste)
	if pilha.gastar_pecas():
		_jogador.aviso.emit(&"AVISO_PECA_ACABOU")
	if pilha.durabilidade <= 0.0:
		_jogador.aviso.emit(&"AVISO_ARMA_SEM_CONSERTO")
	elif randf() < chance_de_emperrar(pilha.durabilidade):
		pilha.emperrada = true
		_jogador.aviso.emit(&"AVISO_EMPERROU")


static func chance_de_emperrar(durabilidade: float) -> float:
	return CHANCE_DE_EMPERRAR * clampf(1.0 - durabilidade / DURABILIDADE_BOA, 0.0, 1.0)


func recarregar() -> void:
	var pilha: PilhaItem = arma()
	if pilha == null:
		_jogador.aviso.emit(&"AVISO_NADA_RECARREGAR")
		return
	if recarregando() or desde_o_tiro < (pilha.item.arma as DadosArmaFogo).duracao * 0.6:
		return
	destravando = pilha.emperrada
	if not destravando:
		if pilha.municao >= pilha.capacidade():
			_jogador.aviso.emit(&"AVISO_ARMA_CHEIA")
			return
		if not _jogador.inventario.tem((pilha.item.arma as DadosArmaFogo).municao.id):
			_jogador.aviso.emit(&"AVISO_SEM_MUNICAO")
			return
	_de = pilha
	_parar = false
	_entrar(Fase.ABRE if (pilha.item.arma as DadosArmaFogo).uma_a_uma and not destravando else Fase.CARGA)


func cancelar() -> void:
	if recarregando():
		fase = Fase.NENHUMA
		destravando = false
		mudou.emit()


func alternar_lanterna() -> void:
	var pilha: PilhaItem = arma()
	if pilha == null or pilha.peca(DadosPeca.Tipo.LANTERNA) == null:
		_jogador.aviso.emit(&"AVISO_SEM_LANTERNA")
		return
	lanterna = not lanterna
	Sons.tocar(&"interruptor", -8.0)
	mudou.emit()


func lanterna_acesa() -> bool:
	return lanterna and arma() != null and arma().peca(DadosPeca.Tipo.LANTERNA) != null and not _jogador.bloqueado


func _physics_process(delta: float) -> void:
	desde_o_tiro += delta
	_abertura = move_toward(_abertura, 0.0, RECUPERA_ABERTURA * delta)
	if not recarregando():
		return
	if arma() == null or arma() != _de:
		cancelar()
		return
	var antes: float = parte()
	_tempo += delta
	var agora: float = parte()
	_soar(antes, agora)
	var dados: DadosArmaFogo = _de.item.arma
	if fase == Fase.CARGA and not destravando and antes < ENCAIXE and agora >= ENCAIXE:
		_encher(dados)
	if agora < 1.0:
		return
	match fase:
		Fase.ABRE:
			_entrar(Fase.CARGA)
		Fase.CARGA:
			if destravando:
				_de.emperrada = false
				cancelar()
			elif dados.uma_a_uma:
				var acabou: bool = _parar or _de.municao >= _de.capacidade() or not _jogador.inventario.tem(dados.municao.id)
				_entrar(Fase.FECHA if acabou else Fase.CARGA)
			else:
				cancelar()
		Fase.FECHA:
			cancelar()


func _encher(dados: DadosArmaFogo) -> void:
	var falta: int = 1 if dados.uma_a_uma else _de.capacidade() - _de.municao
	_de.municao += _jogador.inventario.consumir(dados.municao.id, falta)
	mudou.emit()


func _entrar(nova: Fase) -> void:
	fase = nova
	_tempo = 0.0


func _duracao() -> float:
	match fase:
		Fase.ABRE:
			return TEMPO_ABRE
		Fase.FECHA:
			return TEMPO_FECHA
	return TEMPO_DESTRAVA if destravando else (_de.item.arma as DadosArmaFogo).recarga


## Cada som sai no instante em que a mão faz o gesto.
func _soar(antes: float, agora: float) -> void:
	var dados: DadosArmaFogo = _de.item.arma
	var momentos: Dictionary[float, StringName] = {}
	if destravando:
		momentos = {0.35: &"ferrolho_pistola", 0.7: &"ferrolho_pistola"}
	elif fase == Fase.CARGA:
		match dados.familia:
			DadosArmaFogo.Familia.PISTOLA:
				momentos = {0.14: &"pente_fora", 0.62: &"pente_dentro", 0.84: &"ferrolho_pistola"}
			DadosArmaFogo.Familia.REVOLVER:
				momentos = {0.08: &"tambor", 0.24: &"capsulas", 0.62: &"cartucho", 0.84: &"tambor"}
			_:
				momentos = {0.62: &"cartucho"}
	elif dados.familia == DadosArmaFogo.Familia.FERROLHO:
		if fase == Fase.ABRE:
			momentos = {0.1: &"ferrolho_abre"}
		else:
			momentos = {0.1: &"ferrolho_fecha"}
	elif fase == Fase.FECHA:
		momentos = {0.45: &"bomba"}
	for quando: float in momentos:
		if antes < quando and agora >= quando:
			Sons.tocar(momentos[quando], -7.0)
			Barulho.fazer(_jogador.global_position, 2.5, _jogador)

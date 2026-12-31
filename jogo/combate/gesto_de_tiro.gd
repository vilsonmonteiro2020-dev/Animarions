@abstract
class_name GestoDeTiro
extends Node
## O tempo de cada gesto com uma arma de fogo: tiro, coice, recarga e destrava. As mãos leem daqui.
##
## Vale para o jogador (Tiro) e para as outras pessoas (ArmaDeGente).

signal mudou

enum Fase {NENHUMA, ABRE, CARGA, FECHA}

const TEMPO_ABRE: float = 0.55
const TEMPO_FECHA: float = 0.65
## Em que parte da recarga o carregador novo encaixa.
const ENCAIXE: float = 0.66
const TEMPO_DESTRAVA: float = 0.9

var fase: Fase = Fase.NENHUMA
## Segundos desde o último tiro; grande quando faz tempo.
var desde_o_tiro: float = 100.0
## Destravando uma arma emperrada: o mesmo gesto do ferrolho, sem trocar munição.
var destravando: bool = false

var _tempo: float = 0.0
var _parar: bool = false
var _voltas: int = 0
var _de: PilhaItem


## A arma de fogo na mão, ou null.
@abstract func arma() -> PilhaItem


## Há munição fora da arma?
@abstract func _tem_reserva(municao: DadosItem) -> bool


## Tira munição da reserva e devolve quantas saíram.
@abstract func _tirar_da_reserva(municao: DadosItem, quantas: int) -> int


## O estalo de cada parte da arma, no instante em que a mão faz o gesto.
@abstract func _estalar(nome: StringName) -> void


func lanterna_acesa() -> bool:
	return false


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


func cancelar() -> void:
	if recarregando():
		fase = Fase.NENHUMA
		destravando = false
		mudou.emit()


func _comecar_recarga(pilha: PilhaItem) -> void:
	_de = pilha
	_parar = false
	_entrar(Fase.ABRE if (pilha.item.arma as DadosArmaFogo).uma_a_uma and not destravando else Fase.CARGA)


func _physics_process(delta: float) -> void:
	desde_o_tiro += delta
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
				var acabou: bool = _parar or _de.municao >= _de.capacidade() or not _tem_reserva(dados.municao)
				_entrar(Fase.FECHA if acabou else Fase.CARGA)
			else:
				cancelar()
		Fase.FECHA:
			cancelar()


func _encher(dados: DadosArmaFogo) -> void:
	var falta: int = 1 if dados.uma_a_uma else _de.capacidade() - _de.municao
	_de.municao += _tirar_da_reserva(dados.municao, falta)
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
			_estalar(momentos[quando])

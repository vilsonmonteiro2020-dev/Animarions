class_name Sobrevivencia
extends Node
## Estado do corpo do jogador: necessidades, ferimentos e doenças.
##
## Tudo vai de 0 a 100. Em infecção, 100 é a morte; nos outros, 0 é o pior.

signal mudou
signal morreu(causa: StringName)
signal aviso(chave: StringName)

const TEMPERATURA_NORMAL: float = 36.8
const FRIO: float = 35.5
const FRIO_PERIGOSO: float = 34.0
const CALOR: float = 38.5
const CALOR_PERIGOSO: float = 40.0
const AMBIENTE_PADRAO: float = 19.0
const AMBIENTE_CONFORTAVEL: float = 18.0
const LIMITE_CRITICO: float = 20.0
## Minutos de jogo até o osso com tala sarar.
const TALA: float = 2.0 * 1440.0

@export var dados: DadosSobrevivencia

var vida: float = 100.0
var fome: float = 100.0
var sede: float = 100.0
var sono: float = 100.0
var stamina: float = 100.0
## Temperatura do corpo, em graus.
var temperatura: float = TEMPERATURA_NORMAL
var infeccao: float = 0.0

var sangrando: bool = false
var fratura: bool = false
## Fratura com tala: ainda incomoda, mas permite andar normalmente.
var fratura_imobilizada: bool = false
var mordida: bool = false
var infectado: bool = false
## 1 = acabou de sair do coma; 0 = recuperado.
var fraqueza: float = 0.0

## A do tempo lá fora. Um lugar muito frio ou quente manda mais que ela.
var temperatura_ambiente: float = AMBIENTE_PADRAO:
	get:
		return temperatura_ambiente if temperatura_do_lugar == INF else temperatura_do_lugar
var temperatura_do_lugar: float = INF
var aquecimento_roupa: float = 0.0

var minutos_analgesico: float = 0.0
var minutos_antibiotico: float = 0.0
var minutos_doente: float = 0.0
var _minutos_fratura: float = 0.0
var _espera_stamina: float = 0.0
var _ofegante: bool = false
var _avisados: Dictionary[StringName, bool] = {}


func _physics_process(delta: float) -> void:
	if morto():
		return
	passar_minutos(delta * TempoJogo.MINUTOS_POR_SEGUNDO)
	_espera_stamina -= delta
	if _espera_stamina <= 0.0:
		stamina = minf(stamina + dados.recarga * delta, stamina_maxima())
	stamina = minf(stamina, stamina_maxima())
	if _ofegante and stamina >= minf(dados.minimo_para_correr, stamina_maxima()):
		_ofegante = false


func morto() -> bool:
	return vida <= 0.0


## Aplica a passagem do tempo no corpo. Dormir chama direto, com muitos minutos.
func passar_minutos(minutos: float, dormindo: bool = false) -> void:
	# Passos curtos: em um sono longo, a sede precisa zerar antes de causar dano.
	while minutos > 0.0 and not morto():
		var passo: float = minf(minutos, 10.0)
		minutos -= passo
		_passar(passo, dormindo)


func _passar(minutos: float, dormindo: bool) -> void:
	var gasto: float = minutos * (dados.fator_dormindo if dormindo else 1.0)
	var doente: float = 3.0 if minutos_doente > 0.0 else 1.0
	fome = _limitar(fome - _por_dia(dados.dias_fome) * gasto * (2.0 if temperatura < FRIO else 1.0))
	sede = _limitar(sede
		- _por_dia(dados.dias_sede) * gasto * doente * (2.0 if temperatura > CALOR else 1.0))
	if dormindo:
		sono = _limitar(sono + 100.0 / (dados.horas_para_dormir_tudo * 60.0) * minutos)
	else:
		sono = _limitar(sono - _por_dia(dados.dias_sono) * minutos)

	_passar_temperatura(minutos)
	_passar_doencas(minutos)

	if fome <= 0.0:
		_perder_vida(dados.dano_fome * minutos, &"MORTE_FOME")
	if sede <= 0.0:
		_perder_vida(dados.dano_sede * minutos, &"MORTE_SEDE")
	if sangrando:
		_perder_vida(dados.dano_sangramento * minutos, &"MORTE_SANGUE")
	if temperatura < FRIO_PERIGOSO:
		_perder_vida(dados.dano_temperatura * minutos, &"MORTE_FRIO")
	elif temperatura > CALOR_PERIGOSO:
		_perder_vida(dados.dano_temperatura * minutos, &"MORTE_CALOR")
	if infeccao >= 100.0:
		_perder_vida(100.0, &"MORTE_INFECCAO")
	if not morto() and not sangrando and not infectado and fome > 50.0 and sede > 50.0:
		vida = _limitar(vida + dados.cura_natural * minutos * (3.0 if dormindo else 1.0))

	_avisar_se(&"AVISO_FOME", fome < LIMITE_CRITICO)
	_avisar_se(&"AVISO_SEDE", sede < LIMITE_CRITICO)
	_avisar_se(&"AVISO_SONO", sono < LIMITE_CRITICO)
	_avisar_se(&"AVISO_FRIO", temperatura < FRIO)
	_avisar_se(&"AVISO_CALOR", temperatura > CALOR)


func _passar_temperatura(minutos: float) -> void:
	var sentida: float = temperatura_ambiente + aquecimento_roupa - AMBIENTE_CONFORTAVEL
	# Alguns graus de diferença o corpo compensa sozinho.
	var excesso: float = signf(sentida) * maxf(absf(sentida) - 5.0, 0.0)
	var alvo: float = TEMPERATURA_NORMAL + excesso * 0.35
	temperatura = clampf(move_toward(temperatura, alvo, 0.06 * minutos), 30.0, 42.0)


func _passar_doencas(minutos: float) -> void:
	if infectado:
		var fator: float = dados.fator_com_antibiotico if minutos_antibiotico > 0.0 else 1.0
		infeccao = _limitar(infeccao + _por_dia(Partida.dificuldade.dias_infeccao) * minutos * fator)
	minutos_antibiotico = maxf(minutos_antibiotico - minutos, 0.0)
	minutos_analgesico = maxf(minutos_analgesico - minutos, 0.0)
	minutos_doente = maxf(minutos_doente - minutos, 0.0)
	if fratura and fratura_imobilizada:
		_minutos_fratura -= minutos
		if _minutos_fratura <= 0.0:
			fratura = false
			fratura_imobilizada = false
			mudou.emit()


# --- Ferimentos ------------------------------------------------------------

func ferir(dano: float, causa: StringName) -> void:
	if not morto():
		_perder_vida(dano * Partida.dificuldade.dano, causa)
		mudou.emit()


## Alguém que entende do assunto limpou, costurou e imobilizou.
func receber_cuidado(quanto: float) -> void:
	sangrando = false
	mordida = false
	if fratura and not fratura_imobilizada:
		fratura_imobilizada = true
		_minutos_fratura = TALA
	vida = _limitar(vida + quanto)
	mudou.emit()


func sangrar() -> void:
	if not sangrando:
		sangrando = true
		aviso.emit(&"AVISO_SANGRANDO")
		mudou.emit()


func fraturar() -> void:
	fratura = true
	fratura_imobilizada = false
	aviso.emit(&"AVISO_FRATURA")
	mudou.emit()


func levar_mordida() -> void:
	mordida = true
	infectado = true
	infeccao = maxf(infeccao, 1.0)
	aviso.emit(&"AVISO_MORDIDA")
	sangrar()
	mudou.emit()


func adoecer() -> void:
	minutos_doente = dados.horas_doente * 60.0
	aviso.emit(&"AVISO_DOENTE")
	mudou.emit()


## Diz se o item faria algum efeito agora, para não desperdiçar remédio raro.
func precisa_de(item: DadosItem) -> bool:
	return ((item.vida > 0.0 and vida < 99.0)
		or (item.fome > 0.0 and fome < 97.0) or (item.sede > 0.0 and sede < 97.0)
		or (item.sono > 0.0 and sono < 90.0)
		or (item.recuperacao > 0.0 and fraqueza > 0.0)
		or (item.estanca_sangramento and sangrando)
		or (item.imobiliza_fratura and fratura and not fratura_imobilizada)
		or (item.limpa_mordida and mordida)
		or (item.horas_analgesico > 0.0 and minutos_analgesico <= 0.0 and (fratura or vida < 60.0))
		or (item.horas_antibiotico > 0.0 and minutos_antibiotico < 60.0
			and (infectado or minutos_doente > 0.0))
		or (item.cura_infeccao and infectado))


func aplicar(item: DadosItem, estado: PilhaItem.Estado) -> void:
	var fraqueza_antes: float = fraqueza
	var aproveita: float = 1.0
	var risco: float = item.risco_doenca
	if estado == PilhaItem.Estado.PASSADO:
		aproveita = 0.7
		risco = maxf(risco, 0.15)
	elif estado == PilhaItem.Estado.ESTRAGADO:
		aproveita = 0.3
		risco = maxf(risco, 0.8)
	vida = _limitar(vida + item.vida)
	fome = _limitar(fome + item.fome * aproveita)
	sede = _limitar(sede + item.sede)
	sono = _limitar(sono + item.sono)
	fraqueza = clampf(fraqueza - item.recuperacao * aproveita, 0.0, 1.0)
	if item.estanca_sangramento:
		sangrando = false
	if item.imobiliza_fratura and fratura and not fratura_imobilizada:
		fratura_imobilizada = true
		_minutos_fratura = TALA
	if item.limpa_mordida:
		mordida = false
	minutos_analgesico = maxf(minutos_analgesico, item.horas_analgesico * 60.0)
	if item.horas_antibiotico > 0.0:
		minutos_antibiotico = maxf(minutos_antibiotico, item.horas_antibiotico * 60.0)
		minutos_doente = 0.0
	if item.cura_infeccao:
		infectado = false
		mordida = false
		infeccao = 0.0
	if randf() < risco:
		adoecer()
	if fraqueza_antes > 0.0 and fraqueza <= 0.0:
		aviso.emit(&"AVISO_RECUPERADO")
	mudou.emit()


# --- Movimento -------------------------------------------------------------

func stamina_maxima() -> float:
	var maxima: float = 100.0 * lerpf(1.0, dados.stamina_fraco, fraqueza)
	if fome <= 0.0:
		maxima *= 0.6
	if sono <= 0.0:
		maxima *= 0.6
	if minutos_doente > 0.0:
		maxima *= 0.7
	return maxima


func fator_velocidade() -> float:
	var fator: float = lerpf(1.0, dados.velocidade_fraco, fraqueza)
	var sente_dor: bool = minutos_analgesico <= 0.0
	if fratura and not fratura_imobilizada:
		fator *= 0.75 if not sente_dor else 0.5
	elif fratura:
		fator *= 0.9
	if vida < 25.0 and sente_dor:
		fator *= 0.8
	return fator


func pode_correr() -> bool:
	return not _ofegante and not fratura


func gastar_correndo(delta: float) -> void:
	gastar_stamina(100.0 / dados.segundos_correndo * delta)


func gastar_stamina(quanto: float) -> void:
	stamina = maxf(stamina - quanto, 0.0)
	_espera_stamina = dados.espera_recarga
	if stamina <= 0.0 and not _ofegante:
		_ofegante = true
		aviso.emit(&"AVISO_CANSADO")


# --- Internas --------------------------------------------------------------

func _perder_vida(quanto: float, causa: StringName) -> void:
	if morto():
		return
	vida = _limitar(vida - quanto)
	if morto():
		mudou.emit()
		morreu.emit(causa)


func _limitar(valor: float) -> float:
	return clampf(valor, 0.0, 100.0)


func _por_dia(dias: float) -> float:
	return 100.0 / (dias * 1440.0)


## Avisa uma vez quando o problema começa e rearma quando ele passa.
func _avisar_se(chave: StringName, problema: bool) -> void:
	if problema and not _avisados.get(chave, false):
		aviso.emit(chave)
	_avisados[chave] = problema

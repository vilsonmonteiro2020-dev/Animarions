class_name PoseArmaFogo
extends RefCounted
## Onde ficam a arma, as mãos e as partes que se mexem em cada instante de atirar e recarregar.
##
## Serve às duas câmeras: tudo é medido na arma, e quem usa só diz onde ela está. "pega" é o lugar do
## objeto na mão, como em Pegada: X do mínimo para o indicador, Y saindo da palma.

## A mão de apoio também cruza a madeira na diagonal, com os dedos um pouco para a frente.
const CRUZA_NO_APOIO: float = 0.30

var mirando: float = 0.0
## 0 fechado, 1 todo para trás. Também é a bomba da escopeta.
var ferrolho: float = 0.0
## Giro da alavanca do rifle.
var alavanca: float = 0.0
var pente: float = 0.0
var tambor: float = 0.0
var volta_do_tambor: float = 0.0
var cao: float = 0.0
## Dedo no gatilho.
var aperta: float = 0.0
## 0: indicador esticado ao lado da arma; 1: pousado no gatilho.
var no_gatilho: float = 0.0
## Quanto a arma vira para mostrar o lado da recarga (inclinação, guinada e rolagem).
var vira: Vector3 = Vector3.ZERO
var desloca: Vector3 = Vector3.ZERO
## 1: a arma sai da frente do olho para a mão trabalhar no ferrolho, mesmo mirando.
var baixa: float = 0.0
var direita: Transform3D
var esquerda: Transform3D
## 0 mão aberta, 1 na pega.
var fecha_direita: float = 1.0
var fecha_esquerda: float = 1.0
## Mão que leva munição: -1 nenhuma, 0 esquerda, 1 direita.
var leva: int = -1

var _dados: DadosArmaFogo
var _punho: Transform3D
var _apoio: Transform3D
## Fora da tela, na altura do bolso, medido na arma.
var _bolso: Transform3D


func _init(dados: DadosArmaFogo) -> void:
	_dados = dados
	var cima: Vector3 = Vector3(sin(dados.punho_inclina), cos(dados.punho_inclina), 0.0)
	var frente: Vector3 = Vector3(cima.y, -cima.x, 0.0)
	_punho = _quadro(cima, frente * cos(dados.punho_tombo) + Vector3.FORWARD * sin(dados.punho_tombo), dados.punho)
	if curta():
		_apoio = _quadro(cima, frente * 0.42 + Vector3.BACK * 0.91, dados.apoio)
	else:
		_apoio = _quadro(Vector3(cos(CRUZA_NO_APOIO), 0.0, -sin(CRUZA_NO_APOIO)),
			Vector3.UP * 0.92 + Vector3.BACK * 0.38, dados.apoio)
	_bolso = _quadro(Vector3(0.75, 0.65, 0.0), Vector3(0.5, -0.4, 0.75), dados.apoio + Vector3(-0.12, -0.34, -0.10))


## Pistola e revólver: as duas mãos no mesmo punho.
func curta() -> bool:
	return _dados.familia in [DadosArmaFogo.Familia.PISTOLA, DadosArmaFogo.Familia.REVOLVER]


## A mão direita no punho, sem nenhum gesto.
func direita_parada() -> Transform3D:
	return _punho


## A madeira vista por cada palma: serve para os dedos fecharem em volta dela, e não da mão.
func madeira_na_palma(lado: int) -> Basis:
	if lado == 0:
		return _apoio.basis.inverse() * _quadro(Vector3.RIGHT, Vector3.UP, Vector3.ZERO).basis
	var eixo: Vector3 = Vector3(sin(_dados.coronha_eixo), cos(_dados.coronha_eixo), 0.0)
	return _punho.basis.inverse() * _quadro(eixo, Vector3.FORWARD, Vector3.ZERO).basis


static func _quadro(x: Vector3, palma: Vector3, lugar: Vector3) -> Transform3D:
	x = x.normalized()
	var y: Vector3 = (palma - x * palma.dot(x)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), lugar)


func calcular(tiro: GestoDeTiro, com_empunhadura: bool) -> void:
	ferrolho = 0.0
	alavanca = 0.0
	pente = 0.0
	tambor = 0.0
	vira = Vector3.ZERO
	desloca = Vector3.ZERO
	baixa = 0.0
	direita = _punho
	esquerda = _apoio
	if com_empunhadura and not curta():
		# A mão desce para o apoio vertical.
		esquerda = _quadro(Vector3.UP, Vector3(0.75, 0.0, 0.66), _dados.apoio + Vector3(-0.004, -0.055, 0.0))
	fecha_direita = 1.0
	fecha_esquerda = 1.0
	leva = -1
	var desde: float = tiro.desde_o_tiro
	aperta = 1.0 - smoothstep(0.05, 0.22, desde)
	no_gatilho = maxf(mirando, 1.0 - smoothstep(0.9, 1.4, desde))
	var tranco: float = _sobe_e_desce(desde, 0.0, 0.03, 0.05, 0.28)
	# A mão de apoio cede com o tranco e volta a firmar; de tempos em tempos os dedos se ajeitam.
	esquerda.origin += Vector3(-0.007, -0.002, 0.0) * tranco
	fecha_esquerda -= 0.10 * tranco
	var ajeita: float = fmod(Time.get_ticks_msec() * 0.001, 7.3)
	if not tiro.recarregando() and desde > 2.0:
		var solta: float = _sobe_e_desce(ajeita, 0.0, 0.22, 0.30, 0.62) * (1.0 - 0.7 * mirando)
		fecha_esquerda -= 0.20 * solta
		esquerda.origin.y -= 0.004 * solta
	cao = 1.0 - smoothstep(0.02, 0.06, desde) if desde < 0.06 else 0.0
	volta_do_tambor = (tiro.voltas_do_tambor() - 1.0 + smoothstep(0.08, 0.26, desde)) * PI / 3.0
	if tiro.recarregando():
		no_gatilho = 0.0
		aperta = 0.0
	if not tiro.recarregando():
		_depois_do_tiro(desde)
	elif tiro.destravando:
		_correr_ferrolho(tiro.parte())
	else:
		match _dados.familia:
			DadosArmaFogo.Familia.PISTOLA:
				_trocar_pente(tiro.parte())
			DadosArmaFogo.Familia.REVOLVER:
				_encher_tambor(tiro.parte())
			DadosArmaFogo.Familia.BOMBA:
				_por_cartuchos(tiro.fase, tiro.parte())
			DadosArmaFogo.Familia.FERROLHO:
				_por_balas(tiro.fase, tiro.parte())


## A pistola corre o ferrolho sozinha; escopeta e rifle precisam da mão.
func _depois_do_tiro(desde: float) -> void:
	match _dados.familia:
		DadosArmaFogo.Familia.PISTOLA:
			ferrolho = _sobe_e_desce(desde, 0.0, 0.025, 0.045, 0.10)
		DadosArmaFogo.Familia.BOMBA:
			ferrolho = _sobe_e_desce(desde, 0.26, 0.42, 0.48, 0.66)
			esquerda.origin.x -= 0.080 * ferrolho
			# A arma desce do olho e deita para o lado enquanto a mão puxa a bomba.
			baixa = 0.34 * _sobe_e_desce(desde, 0.12, 0.34, 0.50, 0.84)
			vira += Vector3(0.05, 0.0, 0.30) * _sobe_e_desce(desde, 0.14, 0.36, 0.48, 0.80)
		DadosArmaFogo.Familia.FERROLHO:
			_correr_ferrolho(clampf((desde - 0.22) / 0.95, 0.0, 1.0))
			baixa = _sobe_e_desce(desde, 0.08, 0.34, 0.96, 1.24)
			vira += Vector3(-0.04, 0.03, -0.10) * baixa
			desloca = Vector3(0.17, 0.0, -0.01) * baixa


## A mão direita (ou a esquerda, na pistola) puxa o ferrolho e solta.
func _correr_ferrolho(t: float) -> void:
	if t <= 0.0 or t >= 1.0:
		return
	ferrolho = _sobe_e_desce(t, 0.34, 0.48, 0.54, 0.70)
	match _dados.familia:
		DadosArmaFogo.Familia.FERROLHO:
			alavanca = _sobe_e_desce(t, 0.20, 0.32, 0.72, 0.84)
			_mao_na_alavanca(_sobe_e_desce(t, 0.0, 0.20, 0.84, 1.0))
		DadosArmaFogo.Familia.BOMBA:
			esquerda.origin.x -= 0.080 * ferrolho
		DadosArmaFogo.Familia.PISTOLA:
			_mao_no_ferrolho(_sobe_e_desce(t, 0.0, 0.26, 0.60, 0.95))
		DadosArmaFogo.Familia.REVOLVER:
			tambor = _sobe_e_desce(t, 0.2, 0.4, 0.6, 0.8)
			ferrolho = 0.0
	vira.z = -0.25 * _sobe_e_desce(t, 0.0, 0.25, 0.75, 1.0)


func _mao_na_alavanca(peso: float) -> void:
	var giro: Basis = Basis(Vector3.RIGHT, -1.15 * alavanca)
	var bola: Vector3 = ModeloArma.EIXO_FERROLHO + giro * Vector3(0.0, -0.030, 0.034)
	bola += Vector3(-0.224 - 0.085 * ferrolho, 0.0, 0.0)
	var na_bola: Transform3D = _quadro(Vector3(0.85, 0.5, 0.15), Vector3(0.25, -0.45, -0.85), bola + Vector3(-0.022, -0.012, 0.026))
	direita = _punho.interpolate_with(na_bola, peso)
	fecha_direita = lerpf(1.0, 0.72, peso)
	aperta = 0.0


func _mao_no_ferrolho(peso: float) -> void:
	var em_cima: Transform3D = _quadro(Vector3(-0.35, 0.0, 0.94), Vector3(0.35, -0.92, 0.15), Vector3(0.002 - 0.034 * ferrolho, 0.066, 0.0))
	esquerda = esquerda.interpolate_with(em_cima, peso)
	fecha_esquerda = lerpf(1.0, 0.65, peso)


func _trocar_pente(t: float) -> void:
	var mostra: float = _sobe_e_desce(t, 0.0, 0.12, 0.68, 0.80)
	vira = Vector3(0.24, 0.10, 0.42) * mostra
	desloca = Vector3(-0.03, 0.055, 0.02) * mostra
	pente = _sobe_e_desce(t, 0.12, 0.27, 0.46, 0.63)
	var no_pente: Transform3D = _quadro(Vector3(0.95, -0.2, 0.0), Vector3(0.2, 0.98, 0.1),
		_dados.boca_de_carga + Vector3(-0.20, -0.98, 0.0) * ModeloArma.PENTE_CAI * pente)
	esquerda = _apoio.interpolate_with(no_pente, _sobe_e_desce(t, 0.02, 0.12, 0.70, 0.78))
	esquerda = esquerda.interpolate_with(_bolso, _sobe_e_desce(t, 0.22, 0.34, 0.38, 0.50))
	ferrolho = _sobe_e_desce(t, 0.80, 0.86, 0.885, 0.91)
	if t > 0.70:
		_mao_no_ferrolho(_sobe_e_desce(t, 0.70, 0.79, 0.88, 1.0))
	fecha_esquerda = minf(fecha_esquerda, 1.0 - 0.45 * _sobe_e_desce(t, 0.02, 0.12, 0.62, 0.72))


func _encher_tambor(t: float) -> void:
	tambor = _sobe_e_desce(t, 0.06, 0.16, 0.80, 0.90)
	# Cano para cima para as cápsulas caírem; depois para baixo, para encher.
	vira = Vector3(0.95 * _sobe_e_desce(t, 0.14, 0.24, 0.28, 0.40) - 0.38 * _sobe_e_desce(t, 0.36, 0.48, 0.74, 0.86), 0.0, 0.25 * tambor)
	desloca = Vector3(-0.02, 0.05, 0.03) * tambor
	var na_carga: Transform3D = _quadro(Vector3(-0.62, 0.78, -0.1), Vector3(0.05, 0.1, 1.0), _dados.boca_de_carga + Vector3(-0.062, -0.034, -0.014))
	esquerda = _apoio.interpolate_with(na_carga, _sobe_e_desce(t, 0.0, 0.12, 0.86, 1.0))
	esquerda = esquerda.interpolate_with(_bolso, _sobe_e_desce(t, 0.28, 0.40, 0.44, 0.56))
	fecha_esquerda = 1.0 - 0.35 * _sobe_e_desce(t, 0.0, 0.12, 0.86, 1.0)
	leva = 0 if t > 0.44 and t < 0.68 else -1


func _por_cartuchos(fase: GestoDeTiro.Fase, t: float) -> void:
	var mostra: float = 1.0
	var vai: float
	match fase:
		GestoDeTiro.Fase.ABRE:
			mostra = smoothstep(0.0, 0.8, t)
			esquerda = _apoio.interpolate_with(_bolso, smoothstep(0.1, 1.0, t))
		GestoDeTiro.Fase.CARGA:
			vai = _sobe_e_desce(t, 0.10, 0.52, 0.72, 0.98)
			var na_janela: Transform3D = _quadro(Vector3(0.90, 0.25, 0.30), Vector3(0.05, 0.95, 0.25),
				_dados.boca_de_carga + Vector3(-0.030 + 0.045 * smoothstep(0.50, 0.68, t), -0.022, 0.0))
			esquerda = _bolso.interpolate_with(na_janela, vai)
			leva = 0 if t > 0.05 and t < 0.64 else -1
		GestoDeTiro.Fase.FECHA:
			mostra = 1.0 - smoothstep(0.1, 0.6, t)
			ferrolho = _sobe_e_desce(t, 0.40, 0.58, 0.64, 0.84)
			esquerda = _bolso.interpolate_with(_apoio, smoothstep(0.0, 0.38, t))
			esquerda.origin.x -= 0.080 * ferrolho
	vira = Vector3(0.20, 0.12, 0.62) * mostra
	desloca = Vector3(-0.02, 0.045, 0.02) * mostra
	fecha_esquerda = 1.0 - 0.35 * mostra


func _por_balas(fase: GestoDeTiro.Fase, t: float) -> void:
	var bolso: Transform3D = _quadro(Vector3(0.75, 0.65, 0.0), Vector3(0.5, -0.4, -0.75), _dados.punho + Vector3(-0.02, -0.30, 0.10))
	var mostra: float = 1.0
	match fase:
		GestoDeTiro.Fase.ABRE:
			mostra = smoothstep(0.0, 0.7, t)
			alavanca = smoothstep(0.35, 0.60, t)
			ferrolho = smoothstep(0.60, 0.95, t)
			_mao_na_alavanca(smoothstep(0.0, 0.32, t))
		GestoDeTiro.Fase.CARGA:
			alavanca = 1.0
			ferrolho = 1.0
			var vai: float = _sobe_e_desce(t, 0.10, 0.52, 0.70, 0.98)
			var em_cima: Transform3D = _quadro(Vector3(-0.45, 0.15, -0.88), Vector3(0.25, -0.95, -0.2),
				_dados.boca_de_carga + Vector3(-0.010, 0.020 - 0.022 * smoothstep(0.50, 0.66, t), 0.012))
			direita = bolso.interpolate_with(em_cima, vai)
			leva = 1 if t > 0.05 and t < 0.64 else -1
			fecha_direita = 0.70
			aperta = 0.0
		GestoDeTiro.Fase.FECHA:
			mostra = 1.0 - smoothstep(0.3, 1.0, t)
			ferrolho = 1.0 - smoothstep(0.22, 0.45, t)
			alavanca = 1.0 - smoothstep(0.48, 0.66, t)
			_mao_na_alavanca(1.0 - smoothstep(0.70, 1.0, t))
			if t < 0.22:
				direita = bolso.interpolate_with(direita, smoothstep(0.0, 0.22, t))
	vira = Vector3(-0.10, 0.05, -0.30) * mostra
	# Vai para a frente do rosto: o ferrolho aberto e a mão ficam à vista.
	desloca = Vector3(0.24, 0.0, -0.02) * mostra
	no_gatilho = 0.0


## Trapézio macio: sobe entre a e b, fica, e desce entre c e d.
static func _sobe_e_desce(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))

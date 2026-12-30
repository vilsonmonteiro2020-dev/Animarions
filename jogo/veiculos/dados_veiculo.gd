class_name DadosVeiculo
extends Resource
## Um veículo que se dirige: medidas do modelo, números de direção e onde ficam banco, volante e janelas.
## Medidas em metros, a partir do chão no meio do veículo. A frente é -Z.

@export var id: StringName
@export var moto: bool = false
@export var tamanho: Vector3 = Vector3(1.8, 1.5, 4.4)
@export_group("Rodas")
@export var rodas: Array[Vector3] = []
@export var raio: float = 0.32
@export var meia_roda: float = 0.12
## Meio do pneu reserva pendurado atrás. Zero = não tem.
@export var estepe: Vector3
@export_group("Direção")
## Arrancada (m/s²) e velocidade máxima (m/s).
@export var motor: float = 4.5
@export var maxima: float = 30.0
@export var massa: float = 1300.0
## 1 = anda na terra como no asfalto.
@export_range(0.2, 1.0) var na_terra: float = 0.7
@export_group("Gasto e carga")
## Litros no tanque e litros a cada 100 m. O dia do jogo é curto: gasta mais que na vida real.
@export var tanque: float = 50.0
@export var gasta: float = 0.14
## Quilos que cabem no porta-malas.
@export var porta_malas: float = 120.0
@export var casco: float = 150.0
@export var sirene: bool = false
@export_group("Motorista")
@export var assento: Vector3
@export var olhos: Vector3
## Onde os pés pousam, medido do banco; y é a altura do assoalho.
@export var pedais: Vector3 = Vector3(0.0, 0.7, -0.7)
@export var volante: Vector3
## Do meio ao aro do volante.
@export var aro: float = 0.185
## "volante" ou "guidao".
@export var direcao: String = "volante"
@export var interior: String = ""
@export var cabine: Vector3
@export var janelas_do_lado: Array[PackedVector2Array] = []
@export var janelas_da_frente: Array[PackedVector2Array] = []

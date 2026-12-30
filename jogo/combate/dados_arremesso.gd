class_name DadosArremesso
extends DadosArma
## Coisa que se joga: garrafa, molotov ou despertador. "dano" vale para quem ela acerta em cheio.

enum Tipo {GARRAFA, MOLOTOV, DESPERTADOR}

@export var tipo: Tipo
## Velocidade de saída (m/s).
@export var rapidez: float = 11.0
## Raio do objeto (m).
@export var raio: float = 0.05

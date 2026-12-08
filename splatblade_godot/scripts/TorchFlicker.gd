extends OmniLight3D

@export var base_energy := 2.4
@export var flicker_amount := 0.35
@export var flicker_speed := 7.5

var _seed := 0.0

func _ready() -> void:
	_seed = randf() * 100.0

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 * flicker_speed + _seed
	light_energy = base_energy + (sin(t) * 0.6 + sin(t * 2.37) * 0.4) * flicker_amount

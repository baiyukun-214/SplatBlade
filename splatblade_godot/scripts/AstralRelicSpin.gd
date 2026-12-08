extends MeshInstance3D

@export var spin_speed := 0.08
@export var pulse_speed := 0.9

var _time := 0.0

func _process(delta: float) -> void:
	_time += delta
	rotate_z(spin_speed * delta)
	var mat := get_surface_override_material(0) as StandardMaterial3D
	if mat != null:
		mat.emission_energy_multiplier = 3.0 + sin(_time * pulse_speed) * 0.55

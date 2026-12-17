extends RefCounted
## Observe the rendered sprite without advancing the action or touching the
## battle clock. Capture both the cell sequence and its on-screen position.
var poses: Array[int] = []
var _sprite: Sprite3D
var _file: String
var _valid := true
var _height := 0.
var _label := ""
var _restored := false

func _init(unit: Dictionary, branch: String, label: String) -> void:
	_sprite = unit.animator._sprite
	_file = "res://assets/sprites/hero_%s_job_%s.png"%[unit.id,branch]
	_height = _sprite.pixel_size*float(TacticsSpriteAnimator.logical_height(_sprite.texture))
	_label = label

func sample(tick: int) -> void:
	var tex := _sprite.texture
	if tex.resource_path != _file:
		if not poses.is_empty() and tex.resource_path.ends_with("_combat_idle.png"):
			_restored = true
		return
	var mat := _sprite.material_override as ShaderMaterial
	var entry := TacticsSpriteAnimator._sheet_entry(tex)
	var expected_size := Vector2(float(entry.cell[0])*float(entry.frames), float(entry.cell[1])) if entry.has("cell") and entry.has("frames") else Vector2(1248,128)
	var logical_h := float(TacticsSpriteAnimator.logical_height(tex))
	if tex.get_size()!=expected_size or _sprite.hframes!=6 or not is_equal_approx(_height, _sprite.pixel_size*logical_h):
		_valid=false
	if mat==null or mat.get_shader_parameter("sprite_tex")!=tex or int(mat.get_shader_parameter("frame_count"))!=6 or int(mat.get_shader_parameter("current_frame"))!=_sprite.frame:
		_valid=false
	if poses.is_empty() or poses.back()!=_sprite.frame:
		var screen := _sprite.get_viewport().get_camera_3d().unproject_position(_sprite.global_position)
		print("JOB_CELL ",_label," tick=",tick," cell=",_sprite.frame," xy=",screen," flip=",_sprite.flip_h)
		poses.append(_sprite.frame)

func finished() -> bool:
	sample(-1)
	print("JOB_POSE ",_label," ",_file.get_file()," cells=",poses," material=",_valid," idle=",_restored)
	if not _valid or not _restored: return false
	return poses==[0,1,2,3,4,5]

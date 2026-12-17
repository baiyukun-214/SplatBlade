extends Sprite3D
## PixelFX sheets share a 12 Hz clock. No per-frame resource allocation.
const FPS := 12.0
var _elapsed := 0.0
var _repeat := true

static func attach(parent: Node3D, label: String, sheet: Texture2D, grid: Vector2i,
		center: Vector3, metres_per_pixel: float, repeat: bool = true) -> Sprite3D:
	var sprite := new()
	sprite.name = label
	sprite.texture = sheet
	sprite.hframes = grid.x
	sprite.vframes = grid.y
	sprite.position = center
	sprite.pixel_size = metres_per_pixel
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite._repeat = repeat
	parent.add_child(sprite)
	return sprite

func _process(delta: float) -> void:
	_elapsed += delta
	var index := int(_elapsed * FPS)
	var count := hframes * vframes
	if not _repeat and index >= count:
		hide()
		queue_free()
		return
	if frame != index % count:
		frame = index % count

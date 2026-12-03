class_name SmokeScreen
extends ColorRect
## Smoke over the whole screen while the player is blind (Player.blindness, BossSmoke).
## The HUD sets `amount` every frame; hidden at 0, so it costs nothing then.

const SHADER: Shader = preload("res://scenes/ui/hud/smoke_screen.gdshader")

var amount: float = 0.0:
	set(value):
		amount = clampf(value, 0.0, 1.0)
		visible = amount > 0.0
		if _material:
			_material.set_shader_parameter("amount", amount)

var _material: ShaderMaterial


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material
	visible = false
	resized.connect(func() -> void:
		_material.set_shader_parameter("aspect", size.x / maxf(1.0, size.y)))

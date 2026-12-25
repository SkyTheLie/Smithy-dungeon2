class_name DungeonSky
extends MeshInstance3D
## What the player sees above the walls (the rooms have no ceiling on purpose): a dome around the
## camera, painted by dungeon_sky.gdshader. Which one: the theme's "sky" (floors.json), its look
## stands in floors.json "skies" (a cavern with stalactites, a night over the moor, mountains …).
## It gets darker together with the light of the view (WorldEnvironment ambient): dark
## Mysterium-Raum, Irrlichtkönigin, the scenes of the boss halls.

## Inside the camera's far plane (80 m), outside of every room.
const RADIUS: float = 70.0
const SHADER: Shader = preload("res://scenes/run/dungeon_sky.gdshader")

var _material := ShaderMaterial.new()
var _holder: WorldEnvironment = null
## The light when the floor was built: dim = light now / this.
var _full_light: float = 1.0
var _dim: float = 1.0


## `look` = one entry of floors.json "skies"; `holder` = the view's environment.
func setup(look: Dictionary, holder: WorldEnvironment) -> void:
	_holder = holder
	if holder and holder.environment:
		_full_light = maxf(0.01, holder.environment.ambient_light_energy)
	_material.shader = SHADER
	for key: String in look:
		var value: Variant = look[key]
		if value is Array and (value as Array).size() == 3:
			value = Color(float(value[0]), float(value[1]), float(value[2]))
		elif key == "shape":
			value = int(value)
		_material.set_shader_parameter(key, value)


func _ready() -> void:
	var dome := SphereMesh.new()
	dome.radius = RADIUS
	dome.height = RADIUS * 2.0
	dome.radial_segments = 32
	dome.rings = 16
	mesh = dome
	material_override = _material
	# Drawn first, behind everything.
	_material.render_priority = -100
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_follow()


func _process(_delta: float) -> void:
	_follow()


## Stays around the camera and takes the light of the view over.
func _follow() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position
	if _holder == null or _holder.environment == null:
		return
	var now: float = clampf(_holder.environment.ambient_light_energy / _full_light, 0.0, 1.0)
	if not is_equal_approx(now, _dim):
		_dim = now
		_material.set_shader_parameter("dim", now)


## How bright the sky is now, 0..1 (tests).
func brightness() -> float:
	return _dim

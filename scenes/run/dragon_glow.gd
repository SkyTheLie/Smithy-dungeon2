class_name DragonGlow
extends Sprite3D
## The fire glow of the hoard dragon (DragonHoard): only the glowing line of its belly and throat
## (taken out of the dragon's own picture, glow_sheet), added on top of it. It follows the picture
## it lies on frame by frame (`target`). charge(time): the glow climbs from the belly to the
## mouth and gets very bright (before it breathes fire), then it sinks back to a slow glow.
## The shader is scenes/run/dragon_glow.gdshader.

const SHADER: Shader = preload("res://scenes/run/dragon_glow.gdshader")
const IDLE_STRENGTH: float = 0.7
const FULL_STRENGTH: float = 2.4
## Seconds it stays bright after a charge (the fire), and to calm down.
const HOLD: float = 1.4
const CALM: float = 0.6

## The picture it lies on (the dragon's Sprite3D).
var target: Sprite3D
var reveal: float = 1.0
var strength: float = IDLE_STRENGTH

var _material: ShaderMaterial
var _source: Texture2D = null
var _tween: Tween = null

static var _sheets: Dictionary[String, Texture2D] = {}


func _ready() -> void:
	name = "DragonGlow"
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shaded = false
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material_override = _material
	_follow()


## The glowing pixels (bright orange) of `sheet` as a picture of their own, a little wider and
## softer so it shines. Made once per sheet (read-only cache).
static func glow_sheet(sheet: Texture2D) -> Texture2D:
	var key: String = sheet.resource_path if not sheet.resource_path.is_empty() else str(sheet.get_instance_id())
	if _sheets.has(key):
		return _sheets[key]
	# Made beforehand next to the sheet: <sheet>_glow.png (fast); else worked out here.
	var ready_made: String = key.get_basename() + "_glow.png"
	if key.ends_with(".png") and ResourceLoader.exists(ready_made):
		_sheets[key] = load(ready_made) as Texture2D
		return _sheets[key]
	var image: Image = sheet.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var width: int = image.get_width()
	var height: int = image.get_height()
	var glow := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var hot: Array[Vector2i] = []
	for y in height:
		for x in width:
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.8 and c.r > 0.78 and c.g > 0.33 and c.b < 0.36:
				hot.append(Vector2i(x, y))
	# A soft rim first (2 pixels around), then the hot core on top.
	for point: Vector2i in hot:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var at := Vector2i(point.x + dx, point.y + dy)
				if at.x < 0 or at.y < 0 or at.x >= width or at.y >= height:
					continue
				var fade: float = 0.35 if absi(dx) + absi(dy) <= 2 else 0.15
				var old: Color = glow.get_pixelv(at)
				if old.a < fade:
					glow.set_pixelv(at, Color(1.0, 0.35, 0.05, fade))
	for point: Vector2i in hot:
		glow.set_pixelv(point, Color(1.0, 0.75, 0.3, 1.0))
	var made := ImageTexture.create_from_image(glow)
	_sheets[key] = made
	return made


func _process(_delta: float) -> void:
	_follow()


## Same sheet, frame, mirror, place and size as the dragon's picture.
func _follow() -> void:
	if target == null or not is_instance_valid(target) or target.texture == null:
		visible = false
		return
	visible = target.visible and target.modulate.a > 0.5
	if target.texture != _source:
		_source = target.texture
		texture = DragonGlow.glow_sheet(_source)
		_material.set_shader_parameter("glow_texture", texture)
	hframes = target.hframes
	vframes = target.vframes
	frame = target.frame
	flip_h = target.flip_h
	pixel_size = target.pixel_size
	position = target.position
	scale = target.scale
	# A hair in front of the dragon, so it is drawn on top.
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera:
		var toward: Vector3 = (camera.global_position - global_position) * Vector3(1, 0, 1)
		if toward.length() > 0.01:
			position += (get_parent() as Node3D).global_basis.inverse() * toward.normalized() * 0.05 if get_parent() is Node3D else Vector3.ZERO
	_material.set_shader_parameter("reveal", reveal)
	_material.set_shader_parameter("strength", strength)


## The glow climbs from the belly to the mouth in `time` seconds and gets very bright, stays for
## the fire, then calms down again.
func charge(time: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	reveal = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "reveal", 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "strength", FULL_STRENGTH, time)
	_tween.tween_interval(HOLD)
	_tween.tween_property(self, "strength", IDLE_STRENGTH, CALM)


## Dark (asleep) or the slow glow (awake).
func set_awake(awake: bool) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	reveal = 1.0 if awake else 0.0
	strength = IDLE_STRENGTH if awake else 0.0

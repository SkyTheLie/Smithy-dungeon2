class_name Vfx
extends RefCounted
## The animated effect pictures (assets/sprites/battle/vfx, described in data/effects.json): hits,
## slams, clouds, auras. play() shows one once and removes it, loop() keeps it running on a node.
## Which effect belongs to whom is data: the "element" of an enemy, "attacks", "statuses" …

const FILE: String = "effects"
const RUNE_TURN: float = 1.4
## Closer to the eyes than this (metres) an effect is not drawn: it would fill the whole view.
const NEAREST: float = 1.2
const GROUP: StringName = &"vfx"

static var _rune: Texture2D = null
static var _wave: Texture2D = null


static func data() -> Dictionary:
	return Content.get_file(FILE)


static func sheet(id: String) -> Dictionary:
	return (data().get("sheets", {}) as Dictionary).get(id, {})


## The effects of an element (fire, ice, poison …): color, hit, charge, slam, cast.
static func element(id: String) -> Dictionary:
	var all: Dictionary = data().get("elements", {})
	return all.get(id, all.get("physical", {}))


static func element_color(id: String) -> Color:
	var list: Array = element(id).get("color", [1.0, 1.0, 1.0])
	return Color(float(list[0]), float(list[1]), float(list[2]))


## How a boss attack looks: lead, hold, effect, front (all optional).
static func attack(id: String) -> Dictionary:
	return (data().get("attacks", {}) as Dictionary).get(id, {})


static func arrival(key: String) -> float:
	return float((data().get("arrival", {}) as Dictionary).get(key, 0.0))


## Loads the pictures of these elements (and of the hits) before a fight, so nothing is read from
## the disk in the middle of it.
static func warm(elements: Array[String]) -> void:
	for id: String in elements:
		var look: Dictionary = element(id)
		for key: String in ["hit", "charge", "slam", "cast"]:
			_texture(String(look.get(key, "")))
	for id: Variant in (data().get("statuses", {}) as Dictionary).values() + (data().get("player_hits", {}) as Dictionary).values():
		_texture(String(id))


## Keeps loaded pictures (a texture nobody holds would be read again at the next use).
static var _textures: Dictionary = {}


static func _texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var path: String = String(sheet(id).get("texture", ""))
		_textures[id] = load(path) as Texture2D if not path.is_empty() else null
	return _textures[id]


## The picture of effect `id`, `height` metres high (0 = its own height), not yet moving.
static func sprite(id: String, height: float = 0.0, tint: Color = Color.WHITE) -> Sprite3D:
	var look: Dictionary = sheet(id)
	var texture: Texture2D = _texture(id)
	if texture == null:
		return null
	var frame: Array = look.get("frame", [16, 16])
	var node := Sprite3D.new()
	node.texture = texture
	node.hframes = maxi(1, texture.get_width() / int(frame[0]))
	node.vframes = maxi(1, texture.get_height() / int(frame[1]))
	node.pixel_size = (height if height > 0.0 else float(look.get("height", 1.0))) / float(frame[1])
	node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	node.shaded = false
	node.transparent = true
	node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	node.modulate = tint
	node.visibility_range_begin = NEAREST
	# The pivot of the picture lies on the node (0.83 = the floor is near its lower edge).
	node.offset.y = (float(look.get("pivot", 0.5)) - 0.5) * float(frame[1])
	return node


## Shows effect `id` once at `at` and removes it. Too many at once: nothing (returns null).
static func play(parent: Node3D, id: String, at: Vector3, height: float = 0.0, tint: Color = Color.WHITE) -> Sprite3D:
	if parent == null or not parent.is_inside_tree() or id.is_empty():
		return null
	if parent.get_tree().get_node_count_in_group(GROUP) >= int(data().get("max_active", 48)):
		return null
	var node: Sprite3D = sprite(id, height, tint)
	if node == null:
		return null
	node.add_to_group(GROUP)
	parent.add_child(node)
	node.global_position = at
	var frames: int = maxi(1, int(sheet(id).get("frames", 1)))
	var tween := node.create_tween()
	tween.tween_method(func(f: float) -> void: node.frame = mini(int(f), frames - 1), 0.0, float(frames), frames / maxf(1.0, float(sheet(id).get("fps", 12))))
	tween.tween_callback(node.queue_free)
	return node


## The same, running until the node (or `parent`) is freed. `at` is a place on the parent.
static func loop(parent: Node3D, id: String, at: Vector3, height: float = 0.0, tint: Color = Color.WHITE) -> Sprite3D:
	var node: Sprite3D = sprite(id, height, tint)
	if node == null:
		return null
	parent.add_child(node)
	node.position = at
	var frames: int = maxi(1, int(sheet(id).get("frames", 1)))
	var tween := node.create_tween().set_loops()
	tween.tween_method(func(f: float) -> void: node.frame = mini(int(f), frames - 1), 0.0, float(frames), frames / maxf(1.0, float(sheet(id).get("fps", 12))))
	return node


## A round sign that lights up on the floor where an enemy is about to appear: it grows, turns,
## gets brighter and closes when the time is up.
static func rune(parent: Node3D, at: Vector3, radius: float, color: Color, time: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.albedo_texture = _rune_texture()
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.lerp(Color.WHITE, 0.3), 0.0)
	node.material_override = material
	parent.add_child(node)
	node.global_position = Vector3(at.x, 0.035, at.z)
	node.scale = Vector3(0.3, 1.0, 0.3)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE, time * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(material, "albedo_color:a", 1.0, time * 0.6)
	tween.parallel().tween_property(node, "rotation:y", RUNE_TURN * time, time)
	tween.tween_property(node, "scale", Vector3(0.1, 1.0, 0.1), 0.18)
	tween.tween_callback(node.queue_free)
	return node


## A ring of light that runs outwards flat over the floor (a stomp, shots all around).
static func shockwave(parent: Node3D, at: Vector3, radius: float, color: Color, time: float = 0.45) -> MeshInstance3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var node := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * 2.0
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.albedo_texture = _wave_texture()
	material.albedo_color = color.lerp(Color.WHITE, 0.2)
	node.material_override = material
	parent.add_child(node)
	node.global_position = Vector3(at.x, 0.05, at.z)
	node.scale = Vector3(0.2, 1.0, 0.2)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3(radius, 1.0, radius), time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)
	return node


static func _wave_texture() -> Texture2D:
	if _wave != null:
		return _wave
	var size: int = 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var middle: float = (size - 1) / 2.0
	for y in size:
		for x in size:
			var r: float = Vector2(x - middle, y - middle).length() / middle
			if r > 1.0:
				continue
			# Bright at the edge, fading inwards in a few steps.
			var alpha: float = clampf((r - 0.55) / 0.42, 0.0, 1.0)
			alpha = 1.0 if r > 0.93 else floor(alpha * 4.0) / 4.0 * 0.6
			if alpha > 0.0:
				image.set_pixel(x, y, Color(1, 1, 1, alpha))
	_wave = ImageTexture.create_from_image(image)
	return _wave


## Two circles with strokes between them, drawn once pixel by pixel.
static func _rune_texture() -> Texture2D:
	if _rune != null:
		return _rune
	var size: int = 48
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var middle: float = (size - 1) / 2.0
	for y in size:
		for x in size:
			var away := Vector2(x - middle, y - middle)
			var r: float = away.length()
			var turn: float = fposmod(away.angle() / TAU, 1.0)
			var alpha: float = 0.0
			if r <= 23.5 and r > 21.8:
				alpha = 1.0
			elif r <= 16.5 and r > 15.2:
				alpha = 0.9
			elif r > 16.5 and r <= 21.8:
				# Eight signs in the band, each a little different.
				var part: float = turn * 8.0
				var sign_id: int = int(part)
				var across: float = absf(part - sign_id - 0.5)
				alpha = 0.95 if across < 0.09 or (across < 0.24 and int(r) % (3 + sign_id % 2) == 0) else 0.12
			elif r <= 15.2:
				# A star of lines inside, and a soft glow.
				var spoke: float = absf(fposmod(turn * 6.0, 1.0) - 0.5)
				alpha = 0.55 if spoke * r < 0.55 and r > 4.0 else 0.2 * (1.0 - r / 15.2) + 0.06
			if alpha > 0.0:
				image.set_pixel(x, y, Color(1, 1, 1, alpha))
	_rune = ImageTexture.create_from_image(image)
	return _rune

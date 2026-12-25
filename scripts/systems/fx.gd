class_name Fx
extends RefCounted
## Small pictures and effects: the player's fireball and the explosion (sheets from
## assets/sprites/effects), balls made in code (enemy orbs, sparks, puffs), a flash of light. Textures are made once and kept
## (read-only cache, not game state).

const MARK_GROUP: StringName = &"floor_marks"
const FIRE_SIZE: int = 12
## The player's fireball: 8 pictures of 32 px in a 3 × 3 sheet; the ball fills about this part of
## a picture (the rest are sparks), so it looks as big as the old round ball.
const FIREBALL_SHEET: Texture2D = preload("res://assets/sprites/effects/fireball.png")
const FIREBALL_GRID: Vector2i = Vector2i(3, 3)
const FIREBALL_FRAMES: int = 8
const FIREBALL_FILL: float = 0.62
## One turn of the fireball animation in seconds.
const FIREBALL_LOOP: float = 0.55
## The explosion: 10 pictures of 96 px in a 4 × 3 sheet, played once.
const EXPLOSION_SHEET: Texture2D = preload("res://assets/sprites/effects/fireball_explosion.png")
const EXPLOSION_GRID: Vector2i = Vector2i(4, 3)
const EXPLOSION_FRAMES: int = 10
const EXPLOSION_TIME: float = 0.55
## The thrown star: 2 pictures of 16 px side by side (straight and turned), switched fast = spinning.
const SHURIKEN_SHEET: Texture2D = preload("res://assets/sprites/effects/shuriken.png")
const SHURIKEN_SPIN: float = 0.12
## Width of the body rings on the floor (Fx.ring), in metres.
const RING_WIDTH: float = 0.04

static var _textures: Dictionary[String, Texture2D] = {}
## One flat square for every ground shadow (shadow()).
static var _shadow_mesh: PlaneMesh = null
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.6)
## Colour -> halo material (read-only cache).
static var _halo_materials: Dictionary[String, StandardMaterial3D] = {}


## Round pixel ball: white-yellow core, orange, red rim. `kind` "fire", "enemy" (purple),
## "spark" (small yellow), "heal" (green, a potion), "grass" (blades flying up), "ghost_puff" (pale, a ghost fades), "dust" (grey-brown, from the ceiling).
static func ball_texture(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var colors: Array[Color] = [Color(1, 0.97, 0.75), Color(1, 0.75, 0.25), Color(0.95, 0.38, 0.12), Color(0.6, 0.12, 0.08)]
	if kind == "enemy":
		colors = [Color(0.95, 0.85, 1), Color(0.75, 0.45, 1), Color(0.5, 0.2, 0.8), Color(0.25, 0.08, 0.4)]
	elif kind == "spark":
		colors = [Color(1, 1, 0.9), Color(1, 0.9, 0.4), Color(1, 0.65, 0.2), Color(0.8, 0.35, 0.1)]
	elif kind == "heal":
		colors = [Color(0.9, 1, 0.9), Color(0.5, 1, 0.55), Color(0.2, 0.8, 0.35), Color(0.1, 0.45, 0.2)]
	elif kind == "ghost_puff":
		colors = [Color(1, 1, 1), Color(0.85, 0.9, 1), Color(0.6, 0.7, 0.95), Color(0.35, 0.4, 0.6)]
	elif kind == "dust":
		colors = [Color(0.8, 0.75, 0.68), Color(0.65, 0.6, 0.55), Color(0.5, 0.46, 0.42), Color(0.35, 0.32, 0.3)]
	elif kind == "grass":
		colors = [Color(0.75, 0.9, 0.45), Color(0.45, 0.7, 0.25), Color(0.3, 0.5, 0.15), Color(0.2, 0.35, 0.1)]
	return _make_ball(kind, colors)


## A ball like ball_texture, in its own colours: `core` in the middle, `color` outside (two
## steps in between and a darker rim). Kept under `kind`, so Fx.puff(…, kind, …) can use it too.
static func colored_ball(kind: String, core: Color, color: Color) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var colors: Array[Color] = [core, core.lerp(color, 0.55), color, color.darkened(0.5)]
	return _make_ball(kind, colors)


## Like colored_ball, but in a shape (for players who cannot tell the colours apart): "dot"
## (small), "ball", "diamond", "star" (four points), "cross" (an x). Made once per kind.
static func colored_shape(kind: String, shape: String, core: Color, color: Color) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var colors: Array[Color] = [core, core.lerp(color, 0.55), color, color.darkened(0.5)]
	var image := Image.create(FIRE_SIZE, FIRE_SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(FIRE_SIZE, FIRE_SIZE) / 2.0 - Vector2(0.5, 0.5)
	for y in FIRE_SIZE:
		for x in FIRE_SIZE:
			var p: Vector2 = (Vector2(x, y) - center) / (FIRE_SIZE / 2.0)
			var d: float = p.length()
			var edge: float = 1.0
			match shape:
				"dot":
					edge = 0.55
				"diamond":
					d = absf(p.x) + absf(p.y)
				"star":
					edge = 1.0 - 0.62 * absf(sin(2.0 * p.angle()))
				"cross":
					if absf(p.x - p.y) > 0.42 and absf(p.x + p.y) > 0.42:
						continue
			if d > edge:
				continue
			var index: int = clampi(int(d / edge * 4.0), 0, 3)
			image.set_pixel(x, y, colors[index])
	var texture := ImageTexture.create_from_image(image)
	_textures[kind] = texture
	return texture


static func _make_ball(kind: String, colors: Array[Color]) -> Texture2D:
	var image := Image.create(FIRE_SIZE, FIRE_SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(FIRE_SIZE, FIRE_SIZE) / 2.0 - Vector2(0.5, 0.5)
	for y in FIRE_SIZE:
		for x in FIRE_SIZE:
			var d: float = Vector2(x, y).distance_to(center) / (FIRE_SIZE / 2.0)
			if d > 1.0:
				continue
			var index: int = clampi(int(d * 4.0), 0, 3)
			image.set_pixel(x, y, colors[index])
	var texture := ImageTexture.create_from_image(image)
	_textures[kind] = texture
	return texture


## A billboard sprite (always faces the camera) with sharp pixels.
static func billboard(texture: Texture2D, world_height: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.pixel_size = world_height / float(maxi(1, texture.get_height()))
	return sprite


## A billboard that shows one picture of a sheet (`grid` columns × rows) at a time.
## `world_height`: the height of one picture in metres.
static func sheet_billboard(texture: Texture2D, grid: Vector2i, world_height: float) -> Sprite3D:
	var sprite := billboard(texture, world_height * grid.y)
	sprite.hframes = grid.x
	sprite.vframes = grid.y
	return sprite


## The player's burning fireball (animated, loops). `ball_height`: how big the ball looks.
static func fireball(ball_height: float) -> Sprite3D:
	var sprite := sheet_billboard(FIREBALL_SHEET, FIREBALL_GRID, ball_height / FIREBALL_FILL)
	sprite.frame = randi() % FIREBALL_FRAMES
	var tween := sprite.create_tween().set_loops()
	tween.tween_method(func(f: float) -> void: sprite.frame = int(f) % FIREBALL_FRAMES, 0.0, float(FIREBALL_FRAMES) - 0.01, FIREBALL_LOOP)
	return sprite


## A spinning throwing star (loops). `height`: how big it looks.
static func shuriken(height: float) -> Sprite3D:
	var sprite := sheet_billboard(SHURIKEN_SHEET, Vector2i(2, 1), height)
	sprite.frame = randi() % 2
	var tween := sprite.create_tween().set_loops()
	tween.tween_callback(func() -> void: sprite.frame = 1 - sprite.frame).set_delay(SHURIKEN_SPIN / 2.0)
	return sprite


## Makes a sprite partly see-through (`alpha` 0..1), so enemies behind it stay visible.
## A cut-out sprite (ALPHA_CUT_DISCARD) ignores alpha, so it is switched to real blending.
static func see_through(sprite: SpriteBase3D, alpha: float) -> void:
	if alpha >= 1.0:
		return
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.transparent = true
	sprite.modulate.a = alpha


## An arrow made of three boxes, pointing along -Z (turn it with Basis.looking_at): a wooden
## shaft, a tip in `tip` (glowing by `tip_glow`) and feathers in `feather` at the back.
## `length` in metres; tip and feathers grow with it.
static func arrow_model(length: float, tip: Color, feather: Color, tip_glow: float = 0.0) -> Node3D:
	var holder := Node3D.new()
	var size: float = length / 0.7
	var shaft := MeshInstance3D.new()
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(0.04, 0.04, length) * Vector3(size, size, 1.0)
	shaft.mesh = shaft_mesh
	shaft.material_override = RoomBuilder.color_material(Color(0.55, 0.38, 0.2))
	holder.add_child(shaft)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.08, 0.08, 0.12) * size
	head.mesh = head_mesh
	head.material_override = RoomBuilder.color_material(tip, tip_glow)
	head.position.z = -length / 2.0
	holder.add_child(head)
	var fletching := MeshInstance3D.new()
	var fletching_mesh := BoxMesh.new()
	fletching_mesh.size = Vector3(0.12, 0.02, 0.14) * size
	fletching.mesh = fletching_mesh
	fletching.material_override = RoomBuilder.color_material(feather)
	fletching.position.z = length / 2.0 - 0.07 * size
	holder.add_child(fletching)
	# A second feather pair upright, so the arrow seen from behind is a cross, not a line.
	var upright := MeshInstance3D.new()
	var upright_mesh := BoxMesh.new()
	upright_mesh.size = Vector3(0.02, 0.12, 0.14) * size
	upright.mesh = upright_mesh
	upright.material_override = RoomBuilder.color_material(feather)
	upright.position.z = fletching.position.z
	holder.add_child(upright)
	return holder


## Turns `node` (an arrow_model) to fly along `velocity`.
static func point_along(node: Node3D, velocity: Vector3) -> void:
	if velocity.length() < 0.01:
		return
	var direction: Vector3 = velocity.normalized()
	var up: Vector3 = Vector3.UP if absf(direction.y) < 0.99 else Vector3.FORWARD
	node.basis = Basis.looking_at(direction, up)


## Soft glow around something bright (fireball, torch flame): a camera-facing square with a round,
## stepped (pixel-look) light spot, added on top of what is behind it. `size` in metres.
## (Real glow of the WorldEnvironment is almost invisible in GL Compatibility for unshaded sprites.)
static func halo(color: Color, size: float) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	mesh_instance.mesh = quad
	mesh_instance.material_override = _halo_material(color)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_instance


## The white soft dot of the halo (32 x 32), e.g. for glowing particles.
static func soft_dot() -> Texture2D:
	return _halo_texture()


static func _halo_material(color: Color) -> StandardMaterial3D:
	var key: String = "halo|%s" % color
	if _halo_materials.has(key):
		return _halo_materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.disable_fog = true
	material.albedo_texture = _halo_texture()
	material.albedo_color = color
	_halo_materials[key] = material
	return material


## White round spot, 32 x 32, brightness in 6 steps towards the rim.
static func _halo_texture() -> Texture2D:
	if _textures.has("halo"):
		return _textures["halo"]
	const SIZE: int = 32
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(SIZE, SIZE) / 2.0 - Vector2(0.5, 0.5)
	for y in SIZE:
		for x in SIZE:
			var d: float = Vector2(x, y).distance_to(center) / (SIZE / 2.0)
			if d >= 1.0:
				continue
			var strength: float = ceilf((1.0 - d) * (1.0 - d) * 6.0) / 6.0
			image.set_pixel(x, y, Color(1, 1, 1, strength))
	var texture := ImageTexture.create_from_image(image)
	_textures["halo"] = texture
	return texture


## A short flash of light (fades out and removes itself).
static func flash(parent: Node3D, at: Vector3, color: Color, energy: float, light_range: float, time: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	parent.add_child(light)
	light.global_position = at
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, time)
	tween.tween_callback(light.queue_free)


## Explosion: the explosion sheet played once (fire ring, then smoke) and a flash. At its widest
## it is about 2.4 × `radius` across, like the old growing ball.
static func explosion(parent: Node3D, at: Vector3, radius: float) -> void:
	var sprite := sheet_billboard(EXPLOSION_SHEET, EXPLOSION_GRID, radius * 3.2)
	parent.add_child(sprite)
	sprite.global_position = at + Vector3(0, radius * 1.1, 0)
	var tween := sprite.create_tween()
	tween.tween_method(func(f: float) -> void: sprite.frame = mini(int(f), EXPLOSION_FRAMES - 1), 0.0, float(EXPLOSION_FRAMES), EXPLOSION_TIME)
	tween.tween_callback(sprite.queue_free)
	flash(parent, at + Vector3(0, 0.8, 0), Color(1, 0.6, 0.25), 5.0, radius * 3.0, 0.4)


## Small puff where a fireball ends or an enemy appears.
static func puff(parent: Node3D, at: Vector3, kind: String, size: float) -> void:
	var sprite := billboard(ball_texture(kind), size)
	sprite.transparent = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	parent.add_child(sprite)
	sprite.global_position = at
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "scale", Vector3.ONE * 2.0, 0.2)
	tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.2)
	tween.tween_callback(sprite.queue_free)


## Little square sparks that stay behind something flying (child of it). One mesh and one material
## per colour for all of them.
static func sparks(color: Color, spread: float) -> CPUParticles3D:
	if not _spark_meshes.has(color):
		var mesh := QuadMesh.new()
		mesh.size = Vector2(0.07, 0.07)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.albedo_color = color
		mesh.material = material
		_spark_meshes[color] = mesh
	var node := CPUParticles3D.new()
	node.mesh = _spark_meshes[color]
	node.amount = 7
	node.lifetime = 0.45
	node.local_coords = false
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	node.emission_sphere_radius = spread * 0.5
	node.direction = Vector3.UP
	node.spread = 60.0
	node.gravity = Vector3(0, 0.4, 0)
	node.initial_velocity_min = 0.1
	node.initial_velocity_max = 0.5
	node.scale_amount_min = 0.5
	node.scale_amount_max = 1.2
	node.scale_amount_curve = _shrinking()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static var _spark_meshes: Dictionary = {}
static var _shrink_curve: Curve = null


static func _shrinking() -> Curve:
	if _shrink_curve == null:
		_shrink_curve = Curve.new()
		_shrink_curve.add_point(Vector2(0.0, 1.0))
		_shrink_curve.add_point(Vector2(1.0, 0.0))
	return _shrink_curve


## Pieces of a broken crate, barrel …: the picture cut into 2×2 parts that fly apart and fall.
## `height`: the picture's height in metres (its feet stand at `at`).
static func shards(parent: Node3D, at: Vector3, texture: Texture2D, height: float) -> void:
	if texture == null:
		return
	var half := Vector2(texture.get_width(), texture.get_height()) / 2.0
	for i in 4:
		var column: int = i % 2
		var row: int = 1 if i >= 2 else 0
		var piece := AtlasTexture.new()
		piece.atlas = texture
		piece.region = Rect2(Vector2(column, row) * half, half)
		var sprite := billboard(piece, height / 2.0)
		sprite.shaded = true
		parent.add_child(sprite)
		var start: Vector3 = at + Vector3((column - 0.5) * height * 0.4, height * (0.75 - 0.5 * row), 0.0)
		sprite.global_position = start
		var away := Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))
		var tween := sprite.create_tween()
		tween.tween_property(sprite, "global_position", start + away + Vector3(0, 0.35, 0), 0.18).set_ease(Tween.EASE_OUT)
		tween.tween_property(sprite, "global_position", Vector3(start.x, 0.05, start.z) + away * 1.3, 0.3).set_ease(Tween.EASE_IN)
		tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
		tween.tween_callback(sprite.queue_free)
	puff(parent, at + Vector3(0, height * 0.4, 0), "spark", height)


## Colours of the confetti when an enemy dies (and of the level-up burst).
const CONFETTI_COLORS: Array[Color] = [Color(1.0, 0.35, 0.3), Color(1.0, 0.8, 0.25), Color(0.4, 0.95, 0.45), Color(0.35, 0.75, 1.0), Color(0.85, 0.45, 1.0)]


## A number that pops up at `at`, rises and fades: the damage of a hit. `big` (a strong hit) is
## bigger and golden, `killed` red-orange. Always readable (in front of walls, same size near
## and far).
static func damage_number(parent: Node3D, at: Vector3, amount: float, big: bool, killed: bool) -> void:
	var label := Label3D.new()
	label.text = str(roundi(amount)) if amount >= 10.0 or is_equal_approx(amount, roundf(amount)) else String.num(amount, 1)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.003
	label.font_size = 44 if big else 32
	label.outline_size = 10
	label.outline_modulate = Color(0.1, 0.03, 0.02)
	label.modulate = Color(1.0, 0.85, 0.2) if big else (Color(1.0, 0.45, 0.25) if killed else Color(1.0, 1.0, 1.0))
	label.render_priority = 10
	label.outline_render_priority = 9
	parent.add_child(label)
	var side: float = randf_range(-0.25, 0.25)
	label.global_position = at + Vector3(side, 0.2, side * 0.5)
	label.scale = Vector3.ONE * 0.4
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector3.ONE * (1.25 if big else 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "global_position:y", label.global_position.y + 0.9, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.4)
	tween.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.3).set_delay(0.4)
	tween.tween_callback(label.queue_free)


## A short burst of coloured sparks at `at` (an enemy dies): small squares fly out and fall.
static func confetti(parent: Node3D, at: Vector3, amount: int = 14) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = 0.7
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 4.0
	particles.gravity = Vector3(0, -9.0, 0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.07, 0.07)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.material = material
	particles.mesh = mesh
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0])
	ramp.colors = PackedColorArray([CONFETTI_COLORS[0]])
	for i in range(1, CONFETTI_COLORS.size()):
		ramp.add_point(float(i) / float(CONFETTI_COLORS.size() - 1), CONFETTI_COLORS[i])
	particles.color_initial_ramp = ramp
	parent.add_child(particles)
	particles.global_position = at
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


## `node` moves in _physics_process: draw it (and its children) smoothly between two physics steps,
## so it does not stutter on monitors faster than 60 Hz. Call it once in _ready (where it is put in
## the same frame counts as its start). After a teleport later on call settle(), else it slides
## there from its old place for one step.
static func smooth(node: Node3D) -> void:
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	settle.call_deferred(node)


static func settle(node: Variant) -> void:
	if is_instance_valid(node) and (node as Node3D).is_inside_tree():
		node.reset_physics_interpolation()


## A soft dark spot on the floor under something standing there (child of `parent`): it stands on
## the floor instead of floating in front of it. `radius` in metres.
static func shadow(parent: Node3D, radius: float) -> MeshInstance3D:
	if _shadow_mesh == null:
		_shadow_mesh = PlaneMesh.new()
		_shadow_mesh.size = Vector2(2.0, 2.0)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.albedo_texture = _halo_texture()
		material.albedo_color = SHADOW_COLOR
		# Under the rings, marks and traps.
		material.render_priority = -1
		_shadow_mesh.material = material
	var spot := MeshInstance3D.new()
	spot.name = "Shadow"
	spot.mesh = _shadow_mesh
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.scale = Vector3(radius, 1.0, radius)
	spot.position.y = 0.012
	parent.add_child(spot)
	return spot


## A red disc on the floor for `time` seconds (where a boss will land).
static func marker(parent: Node3D, at: Vector3, radius: float, time: float) -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	disc.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.15, 0.1, 0.45)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = material
	# Who wants to know where something is about to land (the balance bot) finds it here.
	disc.add_to_group(MARK_GROUP)
	disc.set_meta(&"radius", radius)
	parent.add_child(disc)
	disc.global_position = Vector3(at.x, 0.03, at.z)
	var tween := disc.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.8, time)
	tween.tween_callback(disc.queue_free)


## A thin ring lying on the floor (child of `parent`, centred under it): shows how big the
## body of an enemy or the player is. `radius` in metres.
static func ring(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var ring_node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = maxf(0.01, radius - RING_WIDTH)
	mesh.rings = 32
	mesh.ring_segments = 4
	ring_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_node.material_override = material
	ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_node.position.y = 0.03
	parent.add_child(ring_node)
	return ring_node


## A filled quarter of a disc on the floor (90 degrees around local -Z), for where an enemy
## looks (Enemy: turned with rotation.y). Built once per enemy, not every frame.
static func facing_wedge(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var steps: int = 8
	var inner: float = radius * 0.25
	for i in steps:
		var a0: float = -PI / 4.0 + PI / 2.0 * float(i) / float(steps)
		var a1: float = -PI / 4.0 + PI / 2.0 * float(i + 1) / float(steps)
		var p0 := Vector3(sin(a0), 0, -cos(a0))
		var p1 := Vector3(sin(a1), 0, -cos(a1))
		# Two triangles per step: from the inner edge out to the ring (a quarter of a ring, so the
		# middle under the sprite stays free).
		vertices.append_array([p0 * inner, p1 * inner, p1 * radius, p0 * inner, p1 * radius, p0 * radius])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "FacingWedge"
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position.y = 0.025
	parent.add_child(node)
	return node

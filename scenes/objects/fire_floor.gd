class_name FireFloor
extends Node3D
## A burning room (data/floors.json "fire_floors"): the whole floor inside the walls is on fire.
## Only a few stone slabs ("tiles", 3) are safe; they wander one after another along a loop from
## door to door (all four directions, a real door at the wall, otherwise near the middle). A slab
## carries whoever stands on it. Standing in the fire hurts ("damage" half hearts, the usual pause
## after a hit counts); flying players are safe. The doorways themselves are safe, so you wait
## there for a slab. Fire crackles all the time (3D), embers rise.
## Dungeon calls tick() every physics frame while the player is in this room.

const TILE_HEIGHT: float = 0.06
## How far around the player's feet still counts as standing on a slab.
const FEET: float = 0.25
## Non-door directions: the loop turns this far from the middle (share of the half room).
const INNER_TURN: float = 0.3
const CRACKLE := {"wave": "noise", "freq": 900, "slide": 0.6, "length": 0.18, "noise": 1.0, "rough": 1, "rise": 0.02, "fade": 3.0}

var player: Player
var dungeon: Dungeon
## Local points of the loop (the slabs follow them in order and start again).
var points: Array[Vector3] = []
var tile_size: float = 1.8
var speed: float = 1.4
var damage: int = 2
## floors.json "fire_floors" (also its pictures: "texture" flames, "tile_textures" slabs).
var _rules: Dictionary = {}
## Half size of the burning area (local, around the middle).
var half: Vector2 = Vector2(6.5, 4.5)

var _tiles: Array[MeshInstance3D] = []
## Distance along the loop of each slab.
var _along: Array[float] = []
var _length: float = 0.0
var _fire_mat: StandardMaterial3D
var _time: float = 0.0
var _crackle_wait: float = 0.0
var _rng := RandomNumberGenerator.new()
## The slab the player stood on last frame (-1 = none).
var _riding: int = -1


## `rules` = floors.json "fire_floors"; `doors` = directions with a door the player can use.
func setup(rules: Dictionary, doors: Array[Vector2i], seed_value: int) -> void:
	_rules = rules
	tile_size = float(rules.get("tile_size", 1.8))
	speed = float(rules.get("speed", 1.4))
	damage = int(rules.get("damage", 2))
	half = Vector2(RoomBuilder.ROOM_W / 2.0 - RoomBuilder.WALL_T, RoomBuilder.ROOM_D / 2.0 - RoomBuilder.WALL_T)
	_rng.seed = seed_value
	points = FireFloor.loop_points(doors, half, tile_size)
	_length = 0.0
	for i in points.size():
		_length += points[i].distance_to(points[(i + 1) % points.size()])
	var count: int = int(rules.get("tiles", 3))
	_along.clear()
	for i in count:
		_along.append(_length * i / float(count))


## The loop through all four directions (west, north, east, south): a real door at the wall (the
## slab touches the doorway), otherwise a turn near the middle.
static func loop_points(doors: Array[Vector2i], room_half: Vector2, tile: float) -> Array[Vector3]:
	var reach := Vector2(room_half.x - tile / 2.0, room_half.y - tile / 2.0)
	var result: Array[Vector3] = []
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		var share: float = 1.0 if doors.has(dir) else INNER_TURN
		result.append(Vector3(dir.x * reach.x * share, 0.0, dir.y * reach.y * share))
	return result


func _ready() -> void:
	_build_fire()
	for i in _along.size():
		var tile := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(tile_size, TILE_HEIGHT, tile_size)
		tile.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.22, 0.2, 0.2)
		var slabs: Array = _rules.get("tile_textures", [])
		if not slabs.is_empty():
			material.albedo_texture = load(String(slabs[_rng.randi() % slabs.size()])) as Texture2D
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			material.albedo_color = Color.WHITE
			# A box spreads its UVs over 3 x 2 faces: this gives every face the whole picture.
			material.uv1_scale = Vector3(3, 2, 1)
		material.roughness = 0.95
		material.emission_enabled = true
		material.emission = Color(1.0, 0.4, 0.1)
		material.emission_energy_multiplier = 0.12
		tile.material_override = material
		add_child(tile)
		_tiles.append(tile)
		# A dark rim so the edge stands out against the fire.
		var rim := MeshInstance3D.new()
		var rim_box := BoxMesh.new()
		rim_box.size = Vector3(tile_size + 0.12, TILE_HEIGHT * 0.6, tile_size + 0.12)
		rim.mesh = rim_box
		rim.material_override = RoomBuilder.color_material(Color(0.08, 0.06, 0.06))
		rim.position.y = -TILE_HEIGHT * 0.3
		tile.add_child(rim)
	_place_tiles()


## The burning floor: a glowing patch with a pixel fire pattern that moves, rising embers, light.
func _build_fire() -> void:
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = half * 2.0
	patch.mesh = plane
	_fire_mat = StandardMaterial3D.new()
	# The flames picture of the data, else the pattern made in code.
	var picture: Texture2D = FireFloor.fire_texture()
	if _rules.has("texture"):
		var loaded := load(String(_rules["texture"])) as Texture2D
		if loaded:
			picture = loaded
	_fire_mat.albedo_texture = picture
	_fire_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_fire_mat.uv1_scale = Vector3(half.x / 2.0, half.y / 2.0, 1.0)
	_fire_mat.emission_enabled = true
	_fire_mat.emission_texture = _fire_mat.albedo_texture
	_fire_mat.emission = Color.WHITE
	_fire_mat.emission_energy_multiplier = 1.4
	_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	patch.material_override = _fire_mat
	patch.position.y = 0.025
	add_child(patch)
	var embers := CPUParticles3D.new()
	embers.amount = 60
	embers.lifetime = 1.6
	embers.preprocess = 1.6
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(half.x, 0.05, half.y)
	embers.direction = Vector3.UP
	embers.spread = 15.0
	embers.gravity = Vector3(0, 0.6, 0)
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 1.2
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	ramp.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	embers.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.12, 0.12)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.vertex_color_use_as_albedo = true
	ember_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = ember_mat
	embers.mesh = mesh
	add_child(embers)
	for x: float in [-0.5, 0.5]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.5, 0.15)
		light.light_energy = 1.2
		light.omni_range = 7.0
		light.position = Vector3(x * half.x, 1.2, 0.0)
		add_child(light)


## A 32×32 pixel fire pattern (red, orange, yellow flecks), made once (read-only cache).
static var _fire_texture: Texture2D = null
static func fire_texture() -> Texture2D:
	if _fire_texture:
		return _fire_texture
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.12
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			# Seamless: blend the four corners of the noise.
			var value: float = noise.get_noise_2d(x, y) * 0.5 + 0.5
			var color := Color(0.55, 0.08, 0.02)
			if value > 0.62:
				color = Color(1.0, 0.85, 0.35)
			elif value > 0.5:
				color = Color(1.0, 0.5, 0.1)
			elif value > 0.38:
				color = Color(0.85, 0.22, 0.04)
			image.set_pixel(x, y, color)
	_fire_texture = ImageTexture.create_from_image(image)
	return _fire_texture


## Where the slab number `index` is now (local).
func tile_position(index: int) -> Vector3:
	return _point_at(_along[index])


func _point_at(distance: float) -> Vector3:
	var left: float = fposmod(distance, maxf(0.01, _length))
	for i in points.size():
		var from: Vector3 = points[i]
		var to: Vector3 = points[(i + 1) % points.size()]
		var part: float = from.distance_to(to)
		if left <= part:
			return from.lerp(to, left / maxf(0.01, part))
		left -= part
	return points[0]


func _place_tiles() -> void:
	for i in _tiles.size():
		_tiles[i].position = tile_position(i) + Vector3(0, TILE_HEIGHT / 2.0 + 0.03, 0)


## Index of the slab under `local` (feet, local position), -1 if none.
func tile_under(local: Vector3) -> int:
	var reach: float = tile_size / 2.0 + FEET
	for i in _tiles.size():
		var at: Vector3 = tile_position(i)
		if absf(local.x - at.x) <= reach and absf(local.z - at.z) <= reach:
			return i
	return -1


## true if `local` is in the burning area (inside the walls; the doorways are not).
func burns_at(local: Vector3) -> bool:
	return absf(local.x) < half.x and absf(local.z) < half.y and tile_under(local) < 0


## Every physics frame while the player is in this room: slabs move (and carry the player), the
## fire burns whoever stands in it.
func tick(delta: float) -> void:
	_time += delta
	_fire_mat.uv1_offset = Vector3(_time * 0.05, -_time * 0.18, 0.0)
	_fire_mat.emission_energy_multiplier = 1.3 + 0.2 * sin(_time * 7.0) + 0.1 * sin(_time * 13.0)
	var feet: Vector3 = to_local(player.global_position)
	var riding: int = tile_under(feet)
	var before: Vector3 = tile_position(riding) if riding >= 0 else Vector3.ZERO
	for i in _along.size():
		_along[i] += speed * delta
	_place_tiles()
	if riding >= 0 and not player.flying():
		var moved: Vector3 = tile_position(riding) - before
		player.global_position += Vector3(moved.x, 0.0, moved.z)
	_riding = riding
	_crackle(delta)
	if player.flying() or dungeon.run.is_dead():
		return
	if burns_at(to_local(player.global_position)):
		player.take_hit(damage, "trap")


## The fire crackles here and there in the room (3D), now and then.
func _crackle(delta: float) -> void:
	_crackle_wait -= delta
	if _crackle_wait > 0.0:
		return
	_crackle_wait = _rng.randf_range(0.25, 0.7)
	var at := Vector3(_rng.randf_range(-half.x, half.x), 0.2, _rng.randf_range(-half.y, half.y))
	AudioManager.play_stream_at(SoundSynth.make(CRACKLE, "fire_crackle"), to_global(at), dungeon.effects, _rng.randf_range(0.7, 1.3), -10.0)

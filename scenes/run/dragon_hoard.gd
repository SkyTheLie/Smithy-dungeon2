class_name DragonHoard
extends DungeonRoom
## Der Drachenhort (data/dragon_hoard.json): the end hall of the Glutschlund (dungeons.json
## "end_room": "dragon_hoard"). Almost pitch dark; the light comes from the dragon itself, from its
## fire and later from the cracks and the lava under the floor.
##
## The scene when the player comes in (letterbox, no control):
##   1. Silence. A huge mountain of gold at the far end, something breathes in it (slow breath,
##      a heartbeat), the gold glints.
##   2. Coins slide down the mountain, the ground trembles.
##   3. A green eye opens in the gold.
##   4. The dragon rises out of the gold ("rise" picture); the gold bursts and rains over the whole
##      hall (it stays lying there and glints in its light; a few piles are real coins). Its red
##      light grows and lights up the hall.
##   5. The glow climbs from its belly over the chest and the throat to the mouth (DragonGlow).
##   6. It roars: the hall shakes, fire bursts out of its mouth, the music starts, the fight begins.
## Phases (BossBrain, Enemy.phase_entered):
##   2. Rage: it screams, the earth quakes, cracks open in the floor and glow from below (as if a
##      lava lake lay under it). They run exactly where the floor will break later.
##   3. The floor breaks: the plates of "collapse" ('.') glow red and shake (warn seconds), then
##      they fall into the lava lake one level down. Falling in there is death (flying players are
##      safe). The dragon stays on its perch in front of the gold (no more flying).
## The floor is made of plates (tile metres); the player keeps their height by themselves, an
## invisible floor carries enemies and stops shots. Dungeon builds the hall the first time
## (enter_dragon_hoard), calls tick() every physics frame while the player is in it, on_cleared()
## after the dragon and on_leave() when the player is taken out (admin menu).

signal cutscene_changed(active: bool)

const TYPE: String = "dragon_hoard"
enum Step { SLEEPING, SCENE, FIGHT, DONE }
const RISE_FRAMES: int = 9
const RISE_FPS: float = 5.0
const BAR_HEIGHT: float = 34.0
const GATE_HEIGHT: float = 3.4
## How long the boss stands frozen after the scene (its bar fills).
const WAKE_TIME: float = 0.8
## How far over the edge of a plate the player may stand before falling.
const EDGE: float = 0.25
const MAX_CRACK_LIGHTS: int = 8

var dungeon: Dungeon
var player: Player
var settings: Dictionary = {}
var half: Vector2 = Vector2(12.0, 9.0)
var tile: float = 2.0
var step: int = Step.SLEEPING
var falling: bool = false
## The fight's dragon (Enemy), once the scene is over.
var dragon: Enemy = null
## Plates (column, row) -> the plate; the ones that broke away.
var floor_plates: Dictionary[Vector2i, MeshInstance3D] = {}
var collapsed: Dictionary[Vector2i, bool] = {}

var _environment: Environment
var _ambient_base: float = 1.0
var _mountain: Sprite3D
var _buried: Sprite3D
var _eye: Sprite3D
var _eye_light: OmniLight3D
var _scene_dragon: Sprite3D
var _scene_glow: DragonGlow
var _light: OmniLight3D
var _mouth_flare: MeshInstance3D
var _lava_mat: StandardMaterial3D
var _lava_lights: Array[OmniLight3D] = []
var _plate_mats: Dictionary[Vector2i, StandardMaterial3D] = {}
var _crack_mat: StandardMaterial3D
var _cracks: Node3D
var _gold: Node3D
var _cinema: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _black: ColorRect
var _tweens: Array[Tween] = []
var _skipping: bool = false
var _time: float = 0.0
var _breath_wait: float = 1.0
var _light_energy: float = 3.0
var _breaking: bool = false
var _break_time: float = 0.0
## A warm golden light in front of the mountain (so the gold reads as gold in the dark) and the
## glints on it; both go when the dragon rises.
var _gold_light: OmniLight3D
var _glints: CPUParticles3D
var _rng := RandomNumberGenerator.new()


# --- Building ---------------------------------------------------------------------------

func setup(the_dungeon: Dungeon, the_player: Player, at_cell: Vector2i) -> void:
	dungeon = the_dungeon
	player = the_player
	settings = Content.get_file("dragon_hoard")
	cell = at_cell
	type = TYPE
	name = "DragonHoard"
	half = _pair("half")
	tile = float(settings.get("tile", 2.0))
	_rng.seed = hash([dungeon.run.seed_value, "hoard"])


func _ready() -> void:
	position = RoomBuilder.cell_center(cell)
	_build_floor()
	_build_lava()
	_build_walls()
	_build_mountain()
	_build_light()
	_build_air()
	_build_cinema()
	_cracks = Node3D.new()
	_cracks.name = "Cracks"
	add_child(_cracks)
	_gold = Node3D.new()
	_gold.name = "Gold"
	add_child(_gold)
	var holder := dungeon.get_parent().get_node_or_null("Environment") as WorldEnvironment if dungeon else null
	if holder and holder.environment:
		holder.environment = holder.environment.duplicate() as Environment
		_environment = holder.environment
		_ambient_base = _environment.ambient_light_energy


func _pair(key: String) -> Vector2:
	var list: Array = settings.get(key, [1.0, 1.0])
	return Vector2(float(list[0]), float(list[1]))


func _color(key: String) -> Color:
	var list: Array = settings.get(key, [1.0, 1.0, 1.0])
	return Color(float(list[0]), float(list[1]), float(list[2]))


## Number of plates across (x) and deep (z).
func grid() -> Vector2i:
	return Vector2i(roundi(half.x * 2.0 / tile), roundi(half.y * 2.0 / tile))


## Middle of plate (column, row), local.
func plate_center(at: Vector2i) -> Vector3:
	return Vector3(-half.x + tile * (at.x + 0.5), 0.0, -half.y + tile * (at.y + 0.5))


## The plate under `local` (x/z), or (-1, -1) outside.
func plate_at(local: Vector3) -> Vector2i:
	var column: int = floori((local.x + half.x) / tile)
	var row: int = floori((local.z + half.y) / tile)
	var size: Vector2i = grid()
	if column < 0 or row < 0 or column >= size.x or row >= size.y:
		return Vector2i(-1, -1)
	return Vector2i(column, row)


## true if plate `at` breaks away in phase 3 ("collapse": '.').
func breaks(at: Vector2i) -> bool:
	var rows: Array = settings.get("collapse", [])
	if at.y < 0 or at.y >= rows.size():
		return false
	var row: String = String(rows[at.y])
	return at.x >= 0 and at.x < row.length() and row[at.x] == "."


## The plates of the floor (dark obsidian), each its own piece so it can break away; an invisible
## floor under them carries enemies and stops shots.
func _build_floor() -> void:
	var texture_path: String = String(settings.get("floor_texture", ""))
	var size: Vector2i = grid()
	for row in size.y:
		for column in size.x:
			var at := Vector2i(column, row)
			var material := RoomBuilder.tiled_material(texture_path, Vector3(1.0, 1.0, 1.0) / tile)
			# Plates that break later glow red before: they need a material of their own.
			if breaks(at):
				material = material.duplicate() as StandardMaterial3D
				material.emission_enabled = true
				material.emission = _color("crack_color")
				material.emission_energy_multiplier = 0.0
				_plate_mats[at] = material
			var plate := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(tile, 0.4, tile)
			plate.mesh = box
			plate.material_override = material
			plate.position = plate_center(at) + Vector3(0, -0.2, 0)
			add_child(plate)
			floor_plates[at] = plate
	var body := StaticBody3D.new()
	body.collision_layer = RoomBuilder.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(half.x * 2.0, 0.2, half.y * 2.0)
	shape.shape = box_shape
	shape.position.y = -0.1
	body.add_child(shape)
	add_child(body)


## The lava lake one level down (only seen where the floor broke away).
func _build_lava() -> void:
	var lava := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = half * 2.0
	lava.mesh = plane
	_lava_mat = StandardMaterial3D.new()
	_lava_mat.albedo_texture = FireFloor.fire_texture()
	_lava_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_lava_mat.uv1_scale = Vector3(half.x / 3.0, half.y / 3.0, 1.0)
	_lava_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lava_mat.albedo_color = _color("lava_color")
	lava.material_override = _lava_mat
	lava.position.y = -float(settings.get("lava_depth", 2.6))
	# Hidden until the floor breaks (the bright lava would show through the joints).
	lava.visible = false
	lava.name = "Lava"
	add_child(lava)


## High dark walls down to the lava, the gate in the south wall. No torches: the dragon is the light.
func _build_walls() -> void:
	var height: float = float(settings.get("wall_height", 8.0))
	var depth: float = float(settings.get("lava_depth", 2.6)) + 0.5
	var material := RoomBuilder.tiled_material(String(settings.get("wall_texture", "")), Vector3(2.0, 3.0, 2.0))
	var outer: Vector2 = half + Vector2(RoomBuilder.WALL_T, RoomBuilder.WALL_T)
	var mid_y: float = (height - depth) / 2.0
	for side: float in [-1.0, 1.0]:
		RoomBuilder.box(self, Vector3(outer.x * 2.0, height + depth, RoomBuilder.WALL_T), Vector3(0, mid_y, side * (outer.y - RoomBuilder.WALL_T / 2.0)), material, RoomBuilder.LAYER_WORLD)
		RoomBuilder.box(self, Vector3(RoomBuilder.WALL_T, height + depth, outer.y * 2.0), Vector3(side * (outer.x - RoomBuilder.WALL_T / 2.0), mid_y, 0), material, RoomBuilder.LAYER_WORLD)
	var gate := Fx.billboard(load(String(settings.get("gate", ""))) as Texture2D, GATE_HEIGHT)
	gate.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	gate.shaded = true
	gate.rotation.y = PI
	gate.position = Vector3(0, GATE_HEIGHT / 2.0, half.y - 0.02)
	add_child(gate)


## The gold mountain with the buried dragon in it, the eye, the dragon that will rise (hidden).
func _build_mountain() -> void:
	var width: float = float(settings.get("mountain_width", 11.0))
	var pixel: float = width / 256.0
	var at := Vector3(0, 192.0 * pixel / 2.0 - (192.0 - 166.0) * pixel, float(settings.get("mountain_z", -5.5)))
	_mountain = _picture("res://assets/sprites/props/gold_mountain.png", pixel, at, true)
	_buried = _picture("res://assets/sprites/npcs/dragon_buried.png", pixel, at + Vector3(0, 0, 0.02), true)
	_eye = _picture("res://assets/sprites/npcs/dragon_eye.png", pixel, at + Vector3(0, 0, 0.04), false)
	_eye.modulate.a = 0.0
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Color(0.4, 1.0, 0.4)
	_eye_light.light_energy = 0.0
	_eye_light.omni_range = 2.5
	# The eye sits at the left of the mountain (pixel 65, 134 of the picture).
	_eye_light.position = at + Vector3((65.0 - 128.0) * pixel, (96.0 - 134.0) * pixel, 0.6)
	add_child(_eye_light)
	var dragon_height: float = float(settings.get("dragon_height", 7.5))
	var rise_pixel: float = dragon_height / 192.0
	_scene_dragon = _picture("res://assets/sprites/npcs/dragon_rise.png", rise_pixel, Vector3(0, dragon_height / 2.0, at.z), false)
	_scene_dragon.hframes = RISE_FRAMES
	_scene_dragon.frame = 0
	_scene_dragon.visible = false
	_scene_glow = DragonGlow.new()
	_scene_glow.target = _scene_dragon
	add_child(_scene_glow)
	_scene_glow.set_awake(false)
	_gold_light = OmniLight3D.new()
	_gold_light.light_color = Color(1.0, 0.78, 0.35)
	_gold_light.light_energy = 0.9
	_gold_light.omni_range = 7.0
	_gold_light.position = at + Vector3(0, 0.5, 3.0)
	add_child(_gold_light)
	_glints = _make_glints(at, width)
	add_child(_glints)
	_mouth_flare = Fx.halo(Color(1.0, 0.55, 0.15, 0.0), 2.6)
	# Own copy: the halo materials are shared, this one fades in.
	_mouth_flare.material_override = _mouth_flare.material_override.duplicate()
	_mouth_flare.position = Vector3(0, dragon_height * 0.62, at.z + 0.3)
	_mouth_flare.visible = false
	add_child(_mouth_flare)


## Tiny white sparkles over the gold mountain (glints in the dark).
func _make_glints(at: Vector3, width: float) -> CPUParticles3D:
	var glints := CPUParticles3D.new()
	glints.amount = 18
	glints.lifetime = 0.9
	glints.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	glints.emission_box_extents = Vector3(width * 0.38, 1.2, 0.1)
	glints.position = at + Vector3(0, -0.6, 0.3)
	glints.gravity = Vector3.ZERO
	glints.initial_velocity_min = 0.0
	glints.initial_velocity_max = 0.0
	glints.scale_amount_min = 0.6
	glints.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.7, 0.0))
	ramp.add_point(0.5, Color(1.0, 1.0, 0.85, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(1.0, 0.9, 0.5, 0.0))
	glints.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.09, 0.09)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = material
	glints.mesh = mesh
	return glints


## A picture standing upright (turns only around Y). `shaded`: lit by the lights of the hall.
func _picture(path: String, pixel: float, at: Vector3, shaded_by_light: bool) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = load(path) as Texture2D
	sprite.pixel_size = pixel
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = shaded_by_light
	sprite.position = at
	add_child(sprite)
	return sprite


## The dragon's red light (it follows the dragon); off while it sleeps, a faint glow under the gold.
func _build_light() -> void:
	var rules: Dictionary = settings.get("dragon_light", {})
	var color: Array = rules.get("color", [1.0, 0.35, 0.1])
	_light_energy = float(rules.get("energy", 3.0))
	_light = OmniLight3D.new()
	_light.light_color = Color(float(color[0]), float(color[1]), float(color[2]))
	_light.light_energy = 0.25
	_light.omni_range = float(rules.get("range", 22.0))
	_light.omni_attenuation = 1.4
	_light.position = Vector3(0, 2.5, float(settings.get("mountain_z", -5.5)) + 1.5)
	add_child(_light)


## Ash and sparks drifting in the dark.
func _build_air() -> void:
	var embers := CPUParticles3D.new()
	embers.amount = 70
	embers.lifetime = 6.0
	embers.preprocess = 6.0
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(half.x, 3.0, half.y)
	embers.position.y = 3.0
	embers.direction = Vector3.UP
	embers.spread = 40.0
	embers.gravity = Vector3(0, 0.15, 0)
	embers.initial_velocity_min = 0.05
	embers.initial_velocity_max = 0.3
	embers.scale_amount_min = 0.4
	embers.scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.6, 0.2, 0.0))
	ramp.add_point(0.3, Color(1.0, 0.5, 0.15, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.8, 0.2, 0.05, 0.0))
	embers.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.06, 0.06)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = material
	embers.mesh = mesh
	add_child(embers)


func _build_cinema() -> void:
	_cinema = CanvasLayer.new()
	_cinema.layer = 2
	add_child(_cinema)
	_bar_top = ColorRect.new()
	_bar_bottom = ColorRect.new()
	for bar: ColorRect in [_bar_top, _bar_bottom]:
		bar.color = Color.BLACK
		bar.size = Vector2(640, 0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cinema.add_child(bar)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema.add_child(_black)
	_cinema.visible = false


# --- Places ------------------------------------------------------------------------------

func inner_rect(margin: float) -> Rect2:
	var center := Vector2(global_position.x, global_position.z)
	var inside: Vector2 = half - Vector2(margin, margin)
	return Rect2(center - inside, inside * 2.0)


## In front of the gate in the south, looking north at the gold.
func arrival_point() -> Vector3:
	return global_position + Vector3(0, 0, half.y - 1.5)


## Where the dragon rises and later sits (in front of the gold).
func boss_spot() -> Vector3:
	return global_position + Vector3(0, 0, float(settings.get("mountain_z", -5.5)))


## The golden light after the fight (local, on a plate that stays).
func reward_spot() -> Vector3:
	var spot: Vector2 = _pair("reward_spot")
	return Vector3(spot.x, 0, spot.y)


# --- Entering, leaving ------------------------------------------------------------------

## The player came in: dark, silent, the gate shuts; the scene starts (only the first time).
func on_enter() -> void:
	_cinema.visible = true
	match step:
		Step.SLEEPING:
			_set_ambient(_ambient("dark"), 0.0)
			AudioManager.play_music(String((settings.get("music", {}) as Dictionary).get("sleep", "")))
			AudioManager.play_sound("gate", 0.7)
			_black.color.a = 1.0
			create_tween().tween_property(_black, "color:a", 0.0, 1.0)
			_play_scene()
		Step.DONE:
			_set_ambient(_ambient("won"), 0.0)
		_:
			_set_ambient(_ambient("awake"), 0.0)


## Taken out (admin menu, test room): normal light again, a fall stops.
func on_leave() -> void:
	_cinema.visible = false
	if _environment:
		_environment.ambient_light_energy = _ambient_base
	if falling:
		falling = false
		player.global_position.y = 0.0
		player.set_physics_process(true)
		player.controls_enabled = true


## The dragon is beaten: its light sinks to embers, the hall gets a little lighter.
func on_cleared() -> void:
	step = Step.DONE
	_set_ambient(_ambient("won"), 2.0)
	create_tween().tween_property(_light, "light_energy", _light_energy * 0.3, 2.5)
	if _crack_mat:
		create_tween().tween_property(_crack_mat, "emission_energy_multiplier", 0.6, 2.5)


func _ambient(key: String) -> float:
	return float((settings.get("ambient", {}) as Dictionary).get(key, 0.1))


func _set_ambient(factor: float, time: float) -> void:
	if _environment == null:
		return
	var target: float = _ambient_base * factor
	if time <= 0.0:
		_environment.ambient_light_energy = target
		return
	create_tween().tween_property(_environment, "ambient_light_energy", target, time)


# --- The scene ---------------------------------------------------------------------------

func _play_scene() -> void:
	step = Step.SCENE
	cutscene_changed.emit(true)
	player.controls_enabled = false
	player.invulnerable = 999.0
	player.velocity = Vector3.ZERO
	_letterbox(true)
	var timing: Dictionary = settings.get("scene", {})
	var spot: Vector3 = boss_spot()
	_turn_view(spot + Vector3(0, 2.0, 0), 1.6)
	# 1. Silence: it breathes in the gold.
	if not await _wait(float(timing.get("sleep", 2.5))):
		return
	# 2. Coins slide down, the ground trembles.
	_sound("rumble", spot, 0.0)
	_sound("coin_rain", spot, -4.0)
	player.shake(float(timing.get("coins", 1.6)))
	_slide_coins(14)
	if not await _wait(float(timing.get("coins", 1.6))):
		return
	# 3. A green eye opens in the gold.
	_sound("eye_open", spot, -6.0)
	var eye := _track(create_tween()).set_parallel(true)
	eye.tween_property(_eye, "modulate:a", 1.0, 0.8)
	eye.tween_property(_eye_light, "light_energy", 1.2, 0.8)
	if not await _wait(float(timing.get("eye", 1.4))):
		return
	# 4. It rises out of the gold, the gold bursts through the hall, its light grows.
	_rise(float(timing.get("rise", 2.0)))
	if not await _wait(float(timing.get("rise", 2.0))):
		return
	# 5. The glow climbs from its belly to its mouth.
	var glow_time: float = float(timing.get("glow", 1.8))
	_scene_glow.strength = 0.4
	_track(create_tween()).tween_property(_scene_glow, "reveal", 1.0, glow_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_track(create_tween()).tween_property(_scene_glow, "strength", 2.4, glow_time)
	_mouth_flare.visible = true
	var flare := _mouth_flare.material_override as StandardMaterial3D
	if flare:
		_track(create_tween()).tween_property(flare, "albedo_color:a", 0.9, glow_time).set_ease(Tween.EASE_IN)
	_track(create_tween()).tween_property(_light, "light_energy", _light_energy * 1.3, glow_time)
	_sound("rumble", spot, 2.0)
	player.shake(glow_time)
	if not await _wait(glow_time):
		return
	# 6. The roar: the hall shakes, fire bursts out of its mouth, the fight begins.
	_roar(spot)
	if not await _wait(float(timing.get("roar", 1.6))):
		return
	_start_fight()


## The gold slides off, the dragon rises ("rise" picture), the gold flies through the hall.
func _rise(time: float) -> void:
	_sound("rumble", boss_spot(), 3.0)
	_sound("coin_rain", boss_spot(), 0.0)
	player.shake(time)
	_scene_dragon.visible = true
	_scene_dragon.modulate = Color(0.35, 0.2, 0.2, 0.0)
	_scene_dragon.frame = 0
	var shed := _track(create_tween()).set_parallel(true)
	shed.tween_property(_mountain, "modulate:a", 0.0, time * 0.6)
	shed.tween_property(_buried, "modulate:a", 0.0, time * 0.4)
	shed.tween_property(_eye, "modulate:a", 0.0, time * 0.4)
	shed.tween_property(_eye_light, "light_energy", 0.0, time * 0.4)
	shed.tween_property(_gold_light, "light_energy", 0.0, time * 0.6)
	_glints.emitting = false
	shed.tween_property(_scene_dragon, "modulate", Color(1, 1, 1, 1), time * 0.6)
	shed.tween_property(_light, "light_energy", _light_energy, time)
	_track(create_tween()).tween_method(func(t: float) -> void:
		if is_instance_valid(_scene_dragon):
			_scene_dragon.frame = mini(RISE_FRAMES - 1, int(t)), 0.0, float(RISE_FRAMES - 1), (RISE_FRAMES - 1) / RISE_FPS)
	_set_ambient(_ambient("awake"), time)
	_scatter_gold()


## The roar: sound, shaking, fire out of the mouth, the music starts.
func _roar(spot: Vector3) -> void:
	_sound("roar", spot, 4.0)
	player.shake(1.2)
	var mouth: Vector3 = spot + Vector3(0, float(settings.get("dragon_height", 7.5)) * 0.62, 0.6)
	for i in 14:
		var dir := Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.6, 1.2), _rng.randf_range(0.2, 0.9))
		var puff_at: Vector3 = mouth + dir * _rng.randf_range(0.5, 2.5)
		Fx.puff(dungeon.effects, puff_at, "fire", _rng.randf_range(0.9, 1.6))
	Fx.explosion(dungeon.effects, mouth + Vector3(0, 0, 1.0), 2.0)
	_black.color = Color(1.0, 0.6, 0.3, 0.35)
	create_tween().tween_property(_black, "color:a", 0.0, 0.5)
	_play_phase_music(1)


## The end of the scene: the fight's dragon takes the place of the scene's one.
func _start_fight() -> void:
	if step != Step.SCENE:
		return
	step = Step.FIGHT
	_scene_dragon.visible = false
	_scene_glow.visible = false
	_mouth_flare.visible = false
	_letterbox(false)
	cutscene_changed.emit(false)
	dragon = dungeon.start_boss_fight(boss_spot())
	if dragon == null:
		player.controls_enabled = true
		return
	_play_phase_music(1)
	_dress_dragon(dragon)
	dragon.set_physics_process(false)
	await get_tree().create_timer(WAKE_TIME, false).timeout
	if not is_inside_tree():
		return
	if is_instance_valid(dragon):
		dragon.set_physics_process(true)
	player.controls_enabled = true
	player.invulnerable = Player.INVULNERABLE_TIME


## Puts the glow on the fight's dragon and listens to its phases.
func _dress_dragon(enemy: Enemy) -> void:
	var glow := DragonGlow.new()
	glow.target = enemy.picture()
	enemy.add_child(glow)
	glow.set_awake(true)
	enemy.phase_entered.connect(_on_phase)


## Admin menu, tests: straight to the fight (everything awake).
func skip_intro() -> void:
	if step == Step.SLEEPING:
		step = Step.SCENE
		cutscene_changed.emit(true)
	if step != Step.SCENE:
		return
	_skipping = true
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_mountain.modulate.a = 0.0
	_buried.modulate.a = 0.0
	_eye.modulate.a = 0.0
	_eye_light.light_energy = 0.0
	_gold_light.light_energy = 0.0
	_glints.emitting = false
	_light.light_energy = _light_energy
	if _gold.get_child_count() == 0:
		_scatter_gold()
	_set_ambient(_ambient("awake"), 0.0)
	_start_fight()
	_skipping = false


# --- Gold --------------------------------------------------------------------------------

## A few coins tumble down the slope of the mountain.
func _slide_coins(count: int) -> void:
	var width: float = float(settings.get("mountain_width", 11.0))
	var foot: Vector3 = boss_spot() - global_position
	for i in count:
		var coin := _coin(0.18)
		var x: float = _rng.randf_range(-width * 0.25, width * 0.25)
		coin.position = foot + Vector3(x * 0.4, 4.0, 0.4)
		var land: Vector3 = foot + Vector3(x * 1.4, 0.1, _rng.randf_range(0.8, 2.0))
		var fall := _track(create_tween())
		fall.tween_interval(_rng.randf_range(0.0, 1.0))
		fall.tween_property(coin, "position", land, _rng.randf_range(0.5, 0.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The gold bursts out of the mountain and rains over the hall, where it stays and glints; a few
## piles are real coins ("coins" [min, max] gold each).
func _scatter_gold() -> void:
	var from: Vector3 = boss_spot() - global_position + Vector3(0, 2.5, 0)
	for i in int(settings.get("scatter", 40)):
		var coin := _coin(_rng.randf_range(0.18, 0.32))
		coin.position = from
		var land := Vector3(_rng.randf_range(-half.x + 0.6, half.x - 0.6), 0.1, _rng.randf_range(-half.y + 0.6, half.y - 2.0))
		var time: float = _rng.randf_range(0.7, 1.3)
		var peak: float = _rng.randf_range(3.0, 6.0)
		var arc := func(t: float) -> void:
			if is_instance_valid(coin):
				coin.position = from.lerp(land, t) + Vector3(0, sin(PI * t) * peak, 0)
		_track(create_tween()).tween_method(arc, 0.0, 1.0, time)
	var coins: Array = settings.get("coins", [12, 20])
	for i in 3:
		var at := Vector3(_rng.randf_range(-half.x + 2.0, half.x - 2.0), 0, _rng.randf_range(-1.0, half.y - 3.0))
		dungeon.drop_gold(self, global_position + at, _rng.randi_range(int(coins[0]), int(coins[-1])))


## One glinting coin (a tiny golden billboard, lit by the dragon's light).
func _coin(size: float) -> Sprite3D:
	var coin := Fx.billboard(load(String(Content.material(Bag.GOLD).get("icon", ""))) as Texture2D, size)
	coin.shaded = true
	coin.modulate = Color(1.0, 0.85, 0.4)
	_gold.add_child(coin)
	return coin


# --- Phases ------------------------------------------------------------------------------

func _on_phase(phase: int) -> void:
	if not is_inside_tree():
		return
	_play_phase_music(phase)
	match phase:
		2:
			_rage()
		3:
			_break_floor()


func _play_phase_music(phase: int) -> void:
	var music: String = String((settings.get("music", {}) as Dictionary).get(str(phase), ""))
	if not music.is_empty():
		AudioManager.play_music(music)
	AudioManager.set_music_intensity(float((settings.get("intensity", {}) as Dictionary).get(str(phase), 1.0)))


## Phase 2: it screams, the earth quakes, cracks open where the floor will break later and glow
## from below.
func _rage() -> void:
	var spot: Vector3 = boss_spot()
	_sound("roar", spot, 4.0)
	_sound("rumble", spot, 4.0)
	player.shake(1.6)
	var color: Color = _color("crack_color")
	_crack_mat = StandardMaterial3D.new()
	_crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crack_mat.albedo_color = color
	_crack_mat.emission_enabled = true
	_crack_mat.emission = color
	_crack_mat.emission_energy_multiplier = 2.0
	var broken: Array[Vector2i] = []
	for at: Vector2i in floor_plates:
		if breaks(at):
			broken.append(at)
	broken.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y)
	var lights: int = 0
	for i in broken.size():
		var at: Vector2i = broken[i]
		var delay: float = 0.3 + 1.4 * float(i) / maxf(1.0, broken.size())
		for j in int(settings.get("cracks", 2)):
			_crack(plate_center(at), delay + j * 0.08)
		# Light from below under some of them (the lava lake shines through).
		if i % maxi(1, broken.size() / MAX_CRACK_LIGHTS) == 0 and lights < MAX_CRACK_LIGHTS:
			lights += 1
			var glow := OmniLight3D.new()
			glow.light_color = color
			glow.light_energy = 0.0
			glow.omni_range = 4.5
			glow.position = plate_center(at) + Vector3(0, 0.4, 0)
			_cracks.add_child(glow)
			_track(create_tween()).tween_property(glow, "light_energy", 1.3, 1.5).set_delay(delay)


## One glowing crack (a zigzag of 2–3 thin pieces) on the plate around `center` (local), after
## `delay` seconds, with a crackle.
func _crack(center: Vector3, delay: float) -> void:
	var holder := Node3D.new()
	holder.position = center + Vector3(_rng.randf_range(-0.5, 0.5), 0.015, _rng.randf_range(-0.5, 0.5))
	holder.rotation.y = _rng.randf() * TAU
	holder.scale = Vector3(1, 1, 0.01)
	_cracks.add_child(holder)
	var at := Vector3.ZERO
	var turn: float = 0.0
	for i in _rng.randi_range(2, 3):
		var length: float = _rng.randf_range(0.35, 0.75)
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, 0.02, length)
		piece.mesh = box
		piece.material_override = _crack_mat
		piece.rotation.y = turn
		piece.position = at + Vector3(sin(turn), 0, cos(turn)) * length / 2.0
		holder.add_child(piece)
		at += Vector3(sin(turn), 0, cos(turn)) * length
		turn += _rng.randf_range(-0.9, 0.9)
	var grow := _track(create_tween())
	grow.tween_interval(delay)
	grow.tween_callback(func() -> void:
		if is_inside_tree():
			_sound("crack", global_position + center, -6.0))
	grow.tween_property(holder, "scale:z", 1.0, 0.25)


## Phase 3: the plates of "collapse" glow red and shake, then fall into the lava; the dragon
## stays on its perch.
func _break_floor() -> void:
	_breaking = true
	var spot: Vector3 = boss_spot()
	_sound("roar", spot, 5.0)
	_sound("rumble", spot, 5.0)
	var warn: float = float(settings.get("warn", 2.5))
	player.shake(warn + 0.6)
	if dragon and is_instance_valid(dragon):
		dragon.move_to(spot)
		dragon.pinned = true
	_break_time = 0.0
	if _crack_mat:
		_track(create_tween()).tween_property(_crack_mat, "emission_energy_multiplier", 4.0, warn)
	var fall := _track(create_tween())
	fall.tween_interval(warn)
	fall.tween_callback(_drop_plates)


func _drop_plates() -> void:
	if not is_inside_tree():
		return
	_breaking = false
	(get_node("Lava") as Node3D).visible = true
	_sound("rumble", boss_spot(), 6.0)
	AudioManager.play_sound("explosion", 0.6)
	player.shake(0.8)
	var depth: float = float(settings.get("lava_depth", 2.6))
	var count: int = 0
	for at: Vector2i in floor_plates:
		if not breaks(at):
			continue
		collapsed[at] = true
		var plate: MeshInstance3D = floor_plates[at]
		var sink := create_tween()
		sink.tween_interval(_rng.randf_range(0.0, 0.35))
		sink.tween_property(plate, "position:y", -depth - 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		sink.parallel().tween_property(plate, "rotation", Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)), 0.7)
		sink.tween_callback(plate.hide)
		if count % 3 == 0:
			Fx.puff(dungeon.effects, global_position + plate_center(at) + Vector3(0, 0.3, 0), "dust", 1.6)
		count += 1
	# The cracks of these plates fall with them.
	for child: Node in _cracks.get_children():
		var node := child as Node3D
		if node and breaks(plate_at(node.position)):
			if node is OmniLight3D:
				node.position.y = -depth + 1.0
			else:
				node.queue_free()
	# The lava shines up through the holes.
	var color: Color = _color("lava_color")
	for x: float in [-0.6, 0.0, 0.6]:
		for z: float in [-0.4, 0.4]:
			var light := OmniLight3D.new()
			light.light_color = color
			light.light_energy = 1.8
			light.omni_range = 7.0
			light.position = Vector3(x * half.x, -depth + 1.2, z * half.y)
			add_child(light)
			_lava_lights.append(light)


# --- Every frame ----------------------------------------------------------------------------

## Every physics frame while the player is in the hall: the light flickers and follows the
## dragon, the lava flows, the sleeping dragon breathes; a player over a hole falls into the lava.
func tick(delta: float) -> void:
	_time += delta
	_lava_mat.uv1_offset = Vector3(_time * 0.02, _time * 0.035, 0.0)
	_flicker()
	if step == Step.SLEEPING or step == Step.SCENE:
		_breathe(delta)
	for light: OmniLight3D in _lava_lights:
		light.light_energy = 1.8 + 0.3 * sin(_time * 2.0 + light.position.x)
	if _breaking:
		# The plates that will fall glow hotter and hotter, pulsing, and shake.
		_break_time += delta
		var heat: float = clampf(_break_time / maxf(0.1, float(settings.get("warn", 2.5))), 0.0, 1.0)
		var pulse: float = 0.06 + heat * (0.2 + 0.15 * sin(_time * (8.0 + heat * 16.0)))
		for at: Vector2i in floor_plates:
			if breaks(at) and not collapsed.has(at):
				_plate_mats[at].emission_energy_multiplier = pulse
				floor_plates[at].position.x = plate_center(at).x + sin(_time * 50.0 + at.x * 3.0) * 0.03 * heat
	if falling or collapsed.is_empty() or player.flying() or dungeon.run.is_dead():
		return
	if over_hole(to_local(player.global_position)):
		_fall_into_lava()


## true if `local` (x/z) stands on a broken plate (a little over the edge of a good one is fine).
func over_hole(local: Vector3) -> bool:
	if not collapsed.has(plate_at(local)):
		return false
	for dx: float in [-EDGE, 0.0, EDGE]:
		for dz: float in [-EDGE, 0.0, EDGE]:
			var near: Vector2i = plate_at(local + Vector3(dx, 0, dz))
			if near.x >= 0 and not collapsed.has(near):
				return false
	return true


## The dragon's light: follows it (chest height, higher when it flies), flickers like fire, much
## brighter while it breathes fire.
func _flicker() -> void:
	var flicker: float = 1.0 + 0.12 * sin(_time * 11.0) + 0.08 * sin(_time * 23.0 + 1.3)
	if dragon and is_instance_valid(dragon) and dragon.alive:
		_light.global_position = dragon.mouth_point() + Vector3(0, -1.5, 0.8)
		var glow: DragonGlow = dragon.get_node_or_null("DragonGlow") as DragonGlow
		var heat: float = glow.strength / DragonGlow.FULL_STRENGTH if glow else 0.3
		_light.light_energy = _light_energy * (0.75 + 0.6 * heat) * flicker
	elif step == Step.FIGHT and (dragon == null or not is_instance_valid(dragon)):
		pass
	elif step == Step.SLEEPING:
		_light.light_energy = 0.25 * flicker


## While it sleeps: a slow breath and a heartbeat out of the gold, now and then.
func _breathe(delta: float) -> void:
	_breath_wait -= delta
	if _breath_wait > 0.0:
		return
	_breath_wait = 2.8
	_sound("breath", boss_spot(), -10.0)
	_sound("heartbeat", boss_spot(), -8.0)
	create_tween().tween_property(_light, "light_energy", 0.5, 1.0).set_trans(Tween.TRANS_SINE)


## Off a plate: down into the lava, a burst of fire, dead (an extra life puts the player back
## on the nearest good plate).
func _fall_into_lava() -> void:
	falling = true
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	AudioManager.play_sound("rope_fall", 0.6)
	var depth: float = float(settings.get("lava_depth", 2.6))
	var fall := create_tween()
	fall.tween_property(player, "global_position:y", -depth + 0.4, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	if not falling or not is_inside_tree():
		return
	Fx.explosion(dungeon.effects, player.global_position, 1.6)
	_sound("roar", player.global_position, -2.0)
	falling = false
	var run: RunState = dungeon.run
	run.last_hit_cause = "trap"
	run.fall_to_death()
	if run.is_dead():
		return
	player.global_position = global_position + _nearest_good(to_local(player.global_position))
	player.set_physics_process(true)
	player.controls_enabled = true
	player.invulnerable = Player.INVULNERABLE_TIME * 2.0


## The middle of the good plate nearest to `local`.
func _nearest_good(local: Vector3) -> Vector3:
	var best: Vector3 = reward_spot()
	var best_distance: float = INF
	for at: Vector2i in floor_plates:
		if collapsed.has(at):
			continue
		var center: Vector3 = plate_center(at)
		var distance: float = Vector2(center.x - local.x, center.z - local.z).length()
		if distance < best_distance:
			best_distance = distance
			best = center
	return best


# --- Helpers ---------------------------------------------------------------------------------

func _sound(key: String, at: Vector3, volume_db: float) -> void:
	var voice: Dictionary = settings.get(key, {})
	if voice.is_empty() or not is_inside_tree():
		return
	AudioManager.play_stream_at(SoundSynth.make(voice, "hoard_" + key), at + Vector3(0, 1.0, 0), dungeon.effects, randf_range(0.95, 1.05), volume_db)


func _wait(seconds: float) -> bool:
	if _skipping or not is_inside_tree():
		return false
	await get_tree().create_timer(seconds, false).timeout
	return is_inside_tree() and not _skipping and step == Step.SCENE


func _track(tween: Tween) -> Tween:
	_tweens.append(tween)
	return tween


func _turn_view(target: Vector3, time: float) -> void:
	var eye: Vector3 = player.camera.global_position
	var flat := Vector3(target.x - eye.x, 0, target.z - eye.z)
	if flat.length() < 0.01:
		return
	var yaw: float = atan2(-flat.x, -flat.z)
	var pitch: float = clampf(atan2(target.y - eye.y, flat.length()), -Player.PITCH_LIMIT, Player.PITCH_LIMIT)
	var start_yaw: float = player.rotation.y
	var start_pitch: float = player.camera.rotation.x
	var turn := func(t: float) -> void:
		if is_instance_valid(player):
			player.rotation.y = lerp_angle(start_yaw, yaw, t)
			player.camera.rotation.x = lerpf(start_pitch, pitch, t)
	_track(create_tween()).tween_method(turn, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _letterbox(on: bool) -> void:
	var view: Vector2 = _cinema.get_viewport().get_visible_rect().size if _cinema.is_inside_tree() else Vector2(640, 360)
	var height: float = BAR_HEIGHT if on else 0.0
	_bar_top.size.x = view.x
	_bar_bottom.size.x = view.x
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_bar_top, "size:y", height, 0.6)
	tween.tween_property(_bar_bottom, "size:y", height, 0.6)
	tween.tween_property(_bar_bottom, "position:y", view.y - height, 0.6)
	_bar_bottom.position.y = view.y - _bar_bottom.size.y

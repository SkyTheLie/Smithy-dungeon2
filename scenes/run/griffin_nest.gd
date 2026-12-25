class_name GriffinNest
extends DungeonRoom
## Der Greifenhorst (data/griffin_nest.json): the end hall of the Frostgipfel (dungeons.json
## "end_room": "griffin_nest"). A big dark hall; glowing orbs float through the air, a bird's
## nest of twigs lies in the middle.
##
## The scene when the player comes in (letterbox, no control):
##   1. Silence, the view goes to the nest.
##   2. A feather falls from the sky, swaying (a soft airy tone), into the nest.
##   3. It touches the nest: the nest lights up (a chime, its light grows).
##   4. A lightning bolt strikes the same spot: white flash, thunder, the hall shakes.
##   5. The Greif sits in the nest, flies up (wing beats), hovers, lands (thud, dust).
##   6. It screeches: the music starts, the fight begins (the fight's Greif takes its place).
## Dungeon builds the hall the first time (enter_griffin_nest), calls tick() every physics frame
## while the player is in it, on_cleared() after the Greif and on_leave() when the player is taken
## out (admin menu, test room).

signal cutscene_changed(active: bool)

const TYPE: String = "griffin_nest"
const BAR_HEIGHT: float = 34.0
const GATE_HEIGHT: float = 3.4
## Seconds the fight's Greif stands still after the scene (the player gets ready).
const WAKE_TIME: float = 0.6
## How high the feather starts.
const FEATHER_TOP: float = 12.0
const FEATHER_SIZE: float = 0.7

enum Step { SLEEPING, SCENE, FIGHT, DONE }

var dungeon: Dungeon
var player: Player
var settings: Dictionary = {}
var half: Vector2 = Vector2(12.0, 12.0)
var step: int = Step.SLEEPING
## The Greif of the fight (null before).
var griffin: Enemy = null

var _environment: Environment
var _ambient_base: float = 1.0
var _nest_material: StandardMaterial3D
var _nest_light: OmniLight3D
var _feather: Sprite3D
var _scene_griffin: Sprite3D
var _bolt: Node3D
var _bolt_light: OmniLight3D
## Floating orbs: {"node": Node3D, "base": Vector3, "phase": float, "speed": float}.
var _orbs: Array[Dictionary] = []
var _cinema: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _black: ColorRect
var _tweens: Array[Tween] = []
var _skipping: bool = false
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


# --- Building ---------------------------------------------------------------------------

func setup(the_dungeon: Dungeon, the_player: Player, at_cell: Vector2i) -> void:
	dungeon = the_dungeon
	player = the_player
	settings = Content.get_file("griffin_nest")
	cell = at_cell
	type = TYPE
	name = "GriffinNest"
	half = _pair(settings, "half", Vector2(12.0, 12.0))
	_rng.seed = hash([dungeon.run.seed_value, "griffin_nest"])


func _ready() -> void:
	position = RoomBuilder.cell_center(cell)
	_build_room()
	_build_nest()
	_build_orbs()
	_build_scene_pieces()
	_build_cinema()
	var holder := dungeon.get_parent().get_node_or_null("Environment") as WorldEnvironment if dungeon else null
	if holder and holder.environment:
		holder.environment = holder.environment.duplicate() as Environment
		_environment = holder.environment
		_ambient_base = _environment.ambient_light_energy


static func _pair(from: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var list: Array = from.get(key, [])
	return Vector2(float(list[0]), float(list[1])) if list.size() >= 2 else fallback


static func _color(list: Array) -> Color:
	return Color(float(list[0]), float(list[1]), float(list[2])) if list.size() >= 3 else Color.WHITE


## Floor, high walls, the gate in the south wall. No torches: the orbs are the light.
func _build_room() -> void:
	var floor_material := RoomBuilder.tiled_material(String(settings.get("floor_texture", "")), Vector3(2.0, 2.0, 2.0))
	RoomBuilder.box(self, Vector3(half.x * 2.0, 0.4, half.y * 2.0), Vector3(0, -0.2, 0), floor_material, RoomBuilder.LAYER_WORLD)
	var height: float = float(settings.get("wall_height", 10.0))
	var material := RoomBuilder.tiled_material(String(settings.get("wall_texture", "")), Vector3(2.0, 3.0, 2.0))
	var outer: Vector2 = half + Vector2(RoomBuilder.WALL_T, RoomBuilder.WALL_T)
	for side: float in [-1.0, 1.0]:
		RoomBuilder.box(self, Vector3(outer.x * 2.0, height, RoomBuilder.WALL_T), Vector3(0, height / 2.0, side * (outer.y - RoomBuilder.WALL_T / 2.0)), material, RoomBuilder.LAYER_WORLD)
		RoomBuilder.box(self, Vector3(RoomBuilder.WALL_T, height, outer.y * 2.0), Vector3(side * (outer.x - RoomBuilder.WALL_T / 2.0), height / 2.0, 0), material, RoomBuilder.LAYER_WORLD)
	var gate := Fx.billboard(load(String(settings.get("gate", ""))) as Texture2D, GATE_HEIGHT)
	gate.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	gate.shaded = true
	gate.rotation.y = PI
	gate.position = Vector3(0, GATE_HEIGHT / 2.0, half.y - 0.02)
	add_child(gate)


## The nest in the middle: a bowl and a ring of crossed twigs (they glow when the feather lands).
func _build_nest() -> void:
	var rules: Dictionary = settings.get("nest", {})
	var radius: float = float(rules.get("radius", 2.3))
	var rim: float = float(rules.get("height", 0.7))
	_nest_material = StandardMaterial3D.new()
	_nest_material.albedo_color = _color(rules.get("color", [0.36, 0.25, 0.15]))
	_nest_material.roughness = 1.0
	_nest_material.emission_enabled = true
	_nest_material.emission = _color(rules.get("glow", [1.0, 0.85, 0.45]))
	_nest_material.emission_energy_multiplier = 0.0
	var bowl := MeshInstance3D.new()
	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = radius * 0.8
	bowl_mesh.bottom_radius = radius * 0.55
	bowl_mesh.height = rim * 0.4
	bowl.mesh = bowl_mesh
	bowl.material_override = _nest_material
	bowl.position.y = rim * 0.2
	add_child(bowl)
	for i in int(rules.get("twigs", 90)):
		var twig := MeshInstance3D.new()
		var stick := BoxMesh.new()
		stick.size = Vector3(0.07, 0.07, _rng.randf_range(0.8, 1.6))
		twig.mesh = stick
		twig.material_override = _nest_material
		var angle: float = _rng.randf() * TAU
		var at: float = _rng.randf_range(radius * 0.6, radius)
		twig.position = Vector3(cos(angle) * at, _rng.randf_range(0.08, rim), sin(angle) * at)
		# Roughly along the rim, crossed and tilted.
		twig.rotation = Vector3(_rng.randf_range(-0.35, 0.35), -angle + _rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.3, 0.3))
		add_child(twig)
	_nest_light = OmniLight3D.new()
	_nest_light.light_color = _nest_material.emission
	_nest_light.light_energy = 0.0
	_nest_light.omni_range = 9.0
	_nest_light.position = Vector3(0, 1.2, 0)
	add_child(_nest_light)


## Glowing orbs, floating slowly through the dark; a few of them light up the hall.
func _build_orbs() -> void:
	var rules: Dictionary = settings.get("orbs", {})
	var colors: Array = rules.get("colors", [[0.6, 0.8, 1.0]])
	var size: Vector2 = _pair(rules, "size", Vector2(0.08, 0.2))
	var height: Vector2 = _pair(rules, "height", Vector2(1.5, 8.0))
	var lit: int = int(rules.get("lit", 6))
	for i in int(rules.get("count", 20)):
		var color: Color = _color(colors[_rng.randi_range(0, colors.size() - 1)])
		var orb := MeshInstance3D.new()
		var ball := SphereMesh.new()
		var radius: float = _rng.randf_range(size.x, size.y)
		ball.radius = radius
		ball.height = radius * 2.0
		ball.radial_segments = 10
		ball.rings = 6
		orb.mesh = ball
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		orb.material_override = material
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base := Vector3(_rng.randf_range(-half.x + 1.0, half.x - 1.0), _rng.randf_range(height.x, height.y), _rng.randf_range(-half.y + 1.0, half.y - 1.0))
		orb.position = base
		add_child(orb)
		if i < lit:
			var light := OmniLight3D.new()
			light.light_color = color
			light.light_energy = 0.9
			light.omni_range = float(rules.get("light_range", 6.0))
			orb.add_child(light)
		Fx.smooth(orb)
		_orbs.append({"node": orb, "base": base, "phase": _rng.randf() * TAU, "speed": _rng.randf_range(0.2, 0.5)})


## The feather, the Greif of the scene and the lightning bolt (all hidden at first).
func _build_scene_pieces() -> void:
	_feather = Fx.billboard(load(String(settings.get("feather", ""))) as Texture2D, FEATHER_SIZE)
	_feather.visible = false
	add_child(_feather)
	Fx.smooth(_feather)
	var data: Dictionary = Content.enemy(_griffin_id())
	_scene_griffin = Fx.billboard(Content.enemy_icon(_griffin_id()), float(data.get("height", 2.6)))
	_scene_griffin.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_scene_griffin.visible = false
	add_child(_scene_griffin)
	_bolt = Node3D.new()
	_bolt.visible = false
	add_child(_bolt)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.85, 0.92, 1.0)
	# A jagged line from high up down into the nest.
	var top := Vector3(_rng.randf_range(-1.0, 1.0), FEATHER_TOP + 2.0, _rng.randf_range(-1.0, 1.0))
	var points: Array[Vector3] = [top]
	for i in 7:
		var t: float = float(i + 1) / 8.0
		points.append(top.lerp(Vector3(0, 0.3, 0), t) + Vector3(_rng.randf_range(-0.7, 0.7), 0, _rng.randf_range(-0.7, 0.7)))
	points.append(Vector3(0, 0.3, 0))
	for i in points.size() - 1:
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		var length: float = points[i].distance_to(points[i + 1])
		box.size = Vector3(0.12, 0.12, length)
		piece.mesh = box
		piece.material_override = material
		_bolt.add_child(piece)
		piece.position = (points[i] + points[i + 1]) / 2.0
		piece.look_at_from_position(piece.position, points[i + 1], Vector3.RIGHT)
	_bolt_light = OmniLight3D.new()
	_bolt_light.light_color = Color(0.8, 0.9, 1.0)
	_bolt_light.light_energy = 0.0
	_bolt_light.omni_range = 26.0
	_bolt_light.position = Vector3(0, 4.0, 0)
	add_child(_bolt_light)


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


func _griffin_id() -> String:
	if dungeon and not dungeon.end_boss_id.is_empty():
		return dungeon.end_boss_id
	return Content.end_boss()


# --- Places ------------------------------------------------------------------------------

func inner_rect(margin: float) -> Rect2:
	var center := Vector2(global_position.x, global_position.z)
	var inside: Vector2 = half - Vector2(margin, margin)
	return Rect2(center - inside, inside * 2.0)


## In front of the gate in the south, looking north at the nest.
func arrival_point() -> Vector3:
	return global_position + Vector3(0, 0, half.y - 1.5)


## The nest in the middle: where the Greif wakes and lands.
func boss_spot() -> Vector3:
	return global_position


## The golden light after the fight (local).
func reward_spot() -> Vector3:
	var spot: Vector2 = _pair(settings, "reward_spot", Vector2(0.0, 4.0))
	return Vector3(spot.x, 0, spot.y)


# --- Entering, leaving ------------------------------------------------------------------

## The player came in: dark, the gate shuts; the scene starts (only the first time).
func on_enter() -> void:
	_cinema.visible = true
	match step:
		Step.SLEEPING:
			_set_ambient(_ambient("dark"), 0.0)
			AudioManager.play_music("")
			AudioManager.play_sound("gate", 0.7)
			_black.color = Color(0, 0, 0, 1)
			create_tween().tween_property(_black, "color:a", 0.0, 1.0)
			_play_scene()
		Step.DONE:
			_set_ambient(_ambient("won"), 0.0)
		_:
			_set_ambient(_ambient("awake"), 0.0)


## Taken out (admin menu, test room): normal light again.
func on_leave() -> void:
	_cinema.visible = false
	if _environment:
		_environment.ambient_light_energy = _ambient_base


## The Greif is beaten: the nest glows softly, the hall gets a little lighter.
func on_cleared() -> void:
	step = Step.DONE
	_set_ambient(_ambient("won"), 2.0)
	create_tween().tween_property(_nest_material, "emission_energy_multiplier", 0.4, 2.0)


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


## Every physics frame while the player is in the hall: the orbs float.
func tick(delta: float) -> void:
	_time += delta
	var drift: float = float((settings.get("orbs", {}) as Dictionary).get("drift", 0.8))
	for orb: Dictionary in _orbs:
		var node: Node3D = orb["node"]
		var t: float = _time * float(orb["speed"]) + float(orb["phase"])
		node.position = Vector3(orb["base"]) + Vector3(sin(t) * drift, sin(t * 1.7) * drift * 0.4, cos(t * 0.8) * drift)


# --- The scene ---------------------------------------------------------------------------

func _play_scene() -> void:
	step = Step.SCENE
	cutscene_changed.emit(true)
	player.controls_enabled = false
	player.invulnerable = 999.0
	player.velocity = Vector3.ZERO
	_letterbox(true)
	var timing: Dictionary = settings.get("scene", {})
	var nest: Vector3 = boss_spot()
	_turn_view(nest + Vector3(0, 1.5, 0), 1.4)
	# 1. Silence: the orbs float, the nest lies in the dark.
	if not await _wait(float(timing.get("look", 1.6))):
		return
	# 2. A feather falls from the sky into the nest, swaying.
	var fall: float = float(timing.get("feather", 3.2))
	_feather.visible = true
	_feather.position = Vector3(1.2, FEATHER_TOP, -0.6)
	_sound("feather_sound", nest + Vector3(0, 6.0, 0), -6.0)
	_turn_view(nest + Vector3(0, 6.0, 0), 0.8)
	_track(create_tween()).tween_method(_float_feather, 0.0, 1.0, fall)
	_track(create_tween()).tween_callback(func() -> void: _turn_view(nest + Vector3(0, 1.0, 0), fall * 0.6)).set_delay(0.9)
	if not await _wait(fall):
		return
	# 3. It touches the nest: the nest lights up.
	_sound("chime", nest, -2.0)
	_track(create_tween()).tween_property(_nest_material, "emission_energy_multiplier", 1.6, 0.5)
	_track(create_tween()).tween_property(_nest_light, "light_energy", 2.5, 0.5)
	Fx.puff(dungeon.effects, nest + Vector3(0, 0.6, 0), "spark", 1.4)
	if not await _wait(float(timing.get("glow", 0.9))):
		return
	# 4. Lightning strikes the same spot.
	_strike()
	if not await _wait(float(timing.get("bolt", 0.7))):
		return
	# 5. The Greif sits in the nest, flies up, hovers, lands.
	_feather.visible = false
	_wake(float(timing.get("wake", 0.8)), float(timing.get("rise", 0.9)), float(timing.get("rise_height", 3.5)), float(timing.get("hover", 0.5)), float(timing.get("land", 0.35)))
	var flight: float = float(timing.get("wake", 0.8)) + float(timing.get("rise", 0.9)) + float(timing.get("hover", 0.5)) + float(timing.get("land", 0.35))
	if not await _wait(flight):
		return
	# 6. It screeches: the fight begins.
	_sound("screech", nest + Vector3(0, 2.0, 0), 3.0)
	player.shake(0.6)
	AudioManager.play_music(AudioManager.boss_music(_griffin_id(), "boss"))
	if not await _wait(float(timing.get("screech", 1.0))):
		return
	_start_fight()


## The feather on its way down (t 0..1): sways from side to side, turns slowly.
func _float_feather(t: float) -> void:
	if not is_instance_valid(_feather):
		return
	var sway: float = (1.0 - t) * 1.2
	_feather.position = Vector3(sin(t * TAU * 2.0) * sway, lerpf(FEATHER_TOP, 0.55, t), cos(t * TAU * 1.5) * sway * 0.5)
	_feather.rotation.z = sin(t * TAU * 2.0) * 0.6


## The lightning bolt: white flash, thunder, the hall shakes.
func _strike() -> void:
	_bolt.visible = true
	_bolt_light.light_energy = 6.0
	_sound("thunder", boss_spot() + Vector3(0, 3.0, 0), 6.0)
	player.shake(0.8)
	_black.color = Color(1, 1, 1, 0.85)
	_track(create_tween()).tween_property(_black, "color:a", 0.0, 0.45)
	var flicker := _track(create_tween())
	flicker.tween_callback(func() -> void: _bolt.visible = false).set_delay(0.08)
	flicker.tween_callback(func() -> void: _bolt.visible = true).set_delay(0.06)
	flicker.tween_callback(func() -> void: _bolt.visible = false).set_delay(0.12)
	flicker.parallel().tween_property(_bolt_light, "light_energy", 0.0, 0.4)
	Fx.puff(dungeon.effects, boss_spot() + Vector3(0, 0.5, 0), "spark", 2.2)
	Fx.puff(dungeon.effects, boss_spot() + Vector3(0, 0.4, 0), "dust", 2.0)
	_set_ambient(_ambient("awake"), 0.6)


## The Greif appears in the nest, flies up (wing beats), hovers and lands.
func _wake(wake: float, rise: float, height: float, hover: float, land: float) -> void:
	var stand: float = _scene_griffin.pixel_size * _scene_griffin.texture.get_height() * 0.5 if _scene_griffin.texture else 1.3
	_scene_griffin.visible = true
	_scene_griffin.position = Vector3(0, stand + 0.3, 0)
	_scene_griffin.modulate = Color(1, 1, 1, 0)
	var flight := _track(create_tween())
	flight.tween_property(_scene_griffin, "modulate:a", 1.0, wake * 0.5)
	flight.tween_interval(wake * 0.5)
	flight.tween_callback(func() -> void: _sound("wings", boss_spot() + Vector3(0, 2.0, 0), 0.0))
	flight.tween_property(_scene_griffin, "position:y", stand + height, rise).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	flight.tween_callback(func() -> void: _sound("wings", boss_spot() + Vector3(0, height, 0), -2.0))
	flight.tween_property(_scene_griffin, "position:y", stand + height + 0.3, hover).set_trans(Tween.TRANS_SINE)
	flight.tween_property(_scene_griffin, "position:y", stand, land).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_callback(_landed)


func _landed() -> void:
	player.shake(0.4)
	AudioManager.play_sound_at("boss_land", boss_spot() + Vector3(0, 0.5, 0), dungeon.effects, 1.0)
	Fx.puff(dungeon.effects, boss_spot() + Vector3(0, 0.3, 0), "dust", 2.4)


## The end of the scene: the fight's Greif takes the place of the scene's one.
func _start_fight() -> void:
	if step != Step.SCENE:
		return
	step = Step.FIGHT
	_scene_griffin.visible = false
	_feather.visible = false
	_bolt.visible = false
	_letterbox(false)
	cutscene_changed.emit(false)
	griffin = dungeon.start_boss_fight(boss_spot())
	if griffin == null:
		player.controls_enabled = true
		return
	griffin.set_physics_process(false)
	await get_tree().create_timer(WAKE_TIME, false).timeout
	if not is_inside_tree():
		return
	if is_instance_valid(griffin):
		griffin.set_physics_process(true)
	player.controls_enabled = true
	player.invulnerable = Player.INVULNERABLE_TIME


## Admin menu, tests: straight to the fight.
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
	_nest_material.emission_energy_multiplier = 1.6
	_nest_light.light_energy = 2.5
	_bolt_light.light_energy = 0.0
	_black.color.a = 0.0
	_set_ambient(_ambient("awake"), 0.0)
	AudioManager.play_music(AudioManager.boss_music(_griffin_id(), "boss"))
	_start_fight()
	_skipping = false


# --- Helpers ---------------------------------------------------------------------------------

func _sound(key: String, at: Vector3, volume_db: float) -> void:
	var voice: Dictionary = settings.get(key, {})
	if voice.is_empty() or not is_inside_tree():
		return
	AudioManager.play_stream_at(SoundSynth.make(voice, "nest_" + key), at, dungeon.effects, randf_range(0.95, 1.05), volume_db)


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

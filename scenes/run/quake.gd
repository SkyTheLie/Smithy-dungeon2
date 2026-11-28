class_name Quake
extends Node
## Glutschlund: now and then during a fight the ground shakes (theme "quake": true, rules in
## floors.json "quake"): the view shakes, a rumble, and a few stones fall from the ceiling. A dark
## shadow grows where each one will land (one close to the player); then it hits: the player loses
## "damage" half hearts if standing in it (enemies too), and the stone breaks into dust.
## Only in normal rooms and the boss room, never in the halls of the end bosses. Pauses with the
## game; own random numbers, so the dungeon's random order stays the same.

const FALL_HEIGHT: float = 5.0
const FALL_TIME: float = 0.35

var dungeon: Dungeon
var _rules: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _wait: float = 0.0
var _stone: Texture2D


func setup(the_dungeon: Dungeon, rules: Dictionary, rng_seed: int) -> void:
	dungeon = the_dungeon
	_rules = rules
	_rng.seed = rng_seed
	_stone = load(String(rules.get("stone", ""))) as Texture2D if ResourceLoader.exists(String(rules.get("stone", ""))) else null
	_reset_wait()


func _reset_wait() -> void:
	var every: Array = _rules.get("every", [9.0, 15.0])
	_wait = _rng.randf_range(float(every[0]), float(every[-1]))


func _process(delta: float) -> void:
	if dungeon == null or not dungeon.is_fighting() or dungeon.in_end_hall() or dungeon.run.is_dead():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_reset_wait()
	shake()


## The ground shakes now: rumble, the view shakes, stones fall. Returns the landing spots (tests).
func shake() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if dungeon.player == null:
		return spots
	var warn: float = float(_rules.get("warn", 1.2))
	dungeon.player.shake(warn + FALL_TIME)
	var voice: Dictionary = _rules.get("voice", {})
	if not voice.is_empty():
		AudioManager.play_stream(SoundSynth.make(voice, "quake"), _rng.randf_range(0.9, 1.1), float(voice.get("volume", -6.0)))
	dungeon.message.emit("Die Erde bebt!")
	var around: Vector3 = dungeon.player.global_position
	var rect: Rect2 = dungeon.room_rect(0.6)
	var count_range: Array = _rules.get("stones", [3, 5])
	for i in _rng.randi_range(int(count_range[0]), int(count_range[-1])):
		# The first one aims at the player (a step off), the others anywhere in the room.
		var spot := Vector3(_rng.randf_range(rect.position.x, rect.end.x), 0.0, _rng.randf_range(rect.position.y, rect.end.y))
		if i == 0:
			spot = around + Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6))
		spots.append(spot)
		_drop_stone(spot, warn + _rng.randf_range(0.0, 0.5))
	return spots


## A shadow grows at `at` for `warn` seconds, then the stone falls and hits.
func _drop_stone(at: Vector3, warn: float) -> void:
	var radius: float = float(_rules.get("radius", 0.8))
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	shadow.mesh = disc
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = material
	dungeon.effects.add_child(shadow)
	shadow.global_position = Vector3(at.x, 0.03, at.z)
	shadow.scale = Vector3(0.2, 1.0, 0.2)
	# The stone hangs out of sight above the shadow and falls in the last moment.
	var stone := Node3D.new()
	if _stone:
		var picture := Fx.billboard(_stone, radius * 1.4)
		picture.shaded = true
		stone.add_child(picture)
	shadow.add_child(stone)
	stone.position.y = FALL_HEIGHT * 3.0
	# One tween on the shadow does it all (it goes away with the room, nothing waits on its own).
	var steps := shadow.create_tween()
	steps.tween_property(shadow, "scale", Vector3.ONE, warn - FALL_TIME)
	steps.parallel().tween_property(material, "albedo_color:a", 0.6, warn - FALL_TIME)
	steps.tween_property(stone, "position:y", FALL_HEIGHT, 0.0)
	steps.tween_property(stone, "position:y", radius * 0.7, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	steps.tween_callback(land.bind(at))
	steps.tween_callback(shadow.queue_free)


## The stone hits the floor at `at`: dust, a thud, damage to the player and enemies in reach.
func land(at: Vector3) -> void:
	var radius: float = float(_rules.get("radius", 0.8))
	Fx.puff(dungeon.effects, at + Vector3(0, 0.4, 0), "spark", radius * 1.6)
	AudioManager.play_sound_at("rock_fall", at, dungeon.effects, _rng.randf_range(0.9, 1.1))
	if dungeon.run.is_dead():
		return
	var to_player: Vector3 = (dungeon.player.global_position - at) * Vector3(1, 0, 1)
	if to_player.length() < radius + Player.RADIUS and not dungeon.player.flying():
		dungeon.player.take_hit(int(_rules.get("damage", 1)), "rock")
	for enemy: Enemy in dungeon.get_enemies().duplicate():
		var to_enemy: Vector3 = (enemy.global_position - at) * Vector3(1, 0, 1)
		if to_enemy.length() < radius + enemy.radius and not enemy.is_boss:
			enemy.take_damage(float(_rules.get("enemy_damage", 3.0)), to_enemy.normalized() * 2.0, false)

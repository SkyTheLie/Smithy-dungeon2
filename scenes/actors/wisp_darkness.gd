class_name WispDarkness
extends Node3D
## The Irrlichtkönigin's "Lichter aus" (BossBrain attack "lights_out"; values: enemies.json, the
## boss's "lights_out").
##   dark     the room's light sinks to `dark` in `fade` seconds (a falling hum, the torches
##            flicker); with a pale flash she and `decoys` false queens ("decoy", `decoys_angry`
##            from phase 2) stand in a ring round the player, `ring` metres away, she at a random
##            place. The false ones look almost like her (a bit greener, a bit smaller,
##            enemies.json), have very little life and circle the player like her.
##   volleys  every `volley` seconds all of them shake together (a chime: the warning), then all
##            shoot a fan of `spray` at the player at the same moment. Only her shots hurt; the
##            false ones' shots are harmless (EnemyShot.harmless).
##   light    after `time` seconds (or when every false one is shot) the light comes back and the
##            false ones vanish.

const HUM := {"wave": "sine", "freq": 420, "slide": 0.35, "length": 0.9, "noise": 0.1, "vibrato": 0.5, "rise": 0.05, "fade": 1.2}
const CHIME := {"wave": "sine", "freq": 1300, "slide": 1.0, "length": 0.25, "noise": 0.05, "vibrato": 0.3, "rise": 0.01, "fade": 2.5, "repeat": 2, "gap": 0.07, "repeat_pitch": 1.25}

var boss: Enemy
var player: Player
var dungeon: Dungeon
var _rules: Dictionary = {}
## The false queens (untyped: they may be freed meanwhile).
var _decoys: Array = []
var _age: float = 0.0
var _volley_left: float = 0.0
var _warned: bool = false
var _placed: bool = false
var _ended: bool = false
var _environment: Environment = null
var _ambient_base: float = 1.0
## The room lights it turned off (only these come back on).
## (untyped: a light may be freed meanwhile).
var _dimmed: Array = []


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_volley_left = float(rules.get("fade", 0.6)) + float(rules.get("volley", 1.8))


## Seconds the darkness lasts at most.
func total_time() -> float:
	return float(_rules.get("fade", 0.6)) + float(_rules.get("time", 9.0)) + 0.3


func _ready() -> void:
	var holder := dungeon.get_parent().get_node_or_null("Environment") as WorldEnvironment if dungeon.get_parent() else null
	if holder and holder.environment:
		_environment = holder.environment
		_ambient_base = _environment.ambient_light_energy
		create_tween().tween_property(_environment, "ambient_light_energy", _ambient_base * float(_rules.get("dark", 0.12)), float(_rules.get("fade", 0.6)))
	_set_room_lights(false)
	boss.cry("attack")
	AudioManager.play_stream_at(SoundSynth.make(HUM, "wisp_dark"), boss.aim_point(), dungeon.effects, 1.0, 0.0)


func _physics_process(delta: float) -> void:
	_age += delta
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		end()
		return
	var fade: float = float(_rules.get("fade", 0.6))
	if not _placed and _age >= fade:
		_place()
	if not _placed:
		return
	if _age >= fade + float(_rules.get("time", 9.0)) or (decoys_left() == 0 and _age > fade + 0.5):
		end()
		return
	_volley_left -= delta
	var warn: float = 0.45
	if not _warned and _volley_left <= warn:
		_warned = true
		boss.wobble(warn)
		for decoy: Enemy in _living():
			decoy.wobble(warn)
		AudioManager.play_stream_at(SoundSynth.make(CHIME, "wisp_chime"), player.global_position + Vector3(0, 2.0, 0), dungeon.effects, 1.0, -2.0)
	if _volley_left <= 0.0:
		_warned = false
		_volley_left = float(_rules.get("volley", 1.8))
		var count: int = int(_rules.get("spray", 3))
		boss.shoot_spray(count, 14.0, {})
		for decoy: Enemy in _living():
			decoy.shoot_spray(count, 14.0, {"harmless": true})


## She and the false ones appear in a ring round the player.
func _place() -> void:
	_placed = true
	var count: int = int(_rules.get("decoys_angry" if boss.boss_phase() >= 2 else "decoys", 3))
	var ring: float = float(_rules.get("ring", 4.5))
	var turn: float = boss.rng.randf() * TAU
	var her: int = boss.rng.randi_range(0, count)
	var rect: Rect2 = dungeon.room_rect(1.0)
	Fx.flash(dungeon.effects, player.global_position + Vector3(0, 2.0, 0), Color(0.7, 1.0, 0.85), 3.0, 8.0, 0.25)
	for i in count + 1:
		var at: Vector3 = player.global_position + Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / float(count + 1)) * ring
		at = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0.0, clampf(at.z, rect.position.y, rect.end.y))
		if i == her:
			boss.move_to(at)
			Fx.puff(dungeon.effects, boss.aim_point(), "ghost_puff", 1.2)
			continue
		var decoy: Enemy = dungeon.spawn_enemy(String(_rules.get("decoy", "wisp_decoy")), at)
		if decoy:
			_decoys.append(decoy)


func _living() -> Array[Enemy]:
	var list: Array[Enemy] = []
	for entry: Variant in _decoys:
		if is_instance_valid(entry) and (entry as Enemy).alive:
			list.append(entry as Enemy)
	return list


## False queens still there.
func decoys_left() -> int:
	return _living().size()


## The light comes back, the false ones vanish.
func end() -> void:
	if _ended:
		return
	_ended = true
	if _environment:
		# On the tree, not on this node (it is gone in a moment).
		var tween := get_tree().create_tween()
		tween.tween_property(_environment, "ambient_light_energy", _ambient_base, 0.5)
	_set_room_lights(true)
	for decoy: Enemy in _living():
		Fx.puff(dungeon.effects, decoy.aim_point(), "ghost_puff", 1.0)
		decoy.die_now()
	if boss and is_instance_valid(boss) and boss.alive:
		AudioManager.play_stream_at(SoundSynth.make(HUM, "wisp_dark"), boss.aim_point(), dungeon.effects, 1.6, -4.0)
	queue_free()


## The lights of the room (torches, the arena light) go out and come back.
func _set_room_lights(on: bool) -> void:
	if on:
		for light: Variant in _dimmed:
			if is_instance_valid(light):
				(light as Light3D).visible = true
		_dimmed.clear()
		return
	var room: Node = dungeon.rooms.get(dungeon.current_cell)
	if room == null:
		return
	for node: Node in room.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		# Not the lights of enemies (they stand in the room too).
		if light.visible and not light.get_parent() is Enemy:
			light.visible = false
			_dimmed.append(light)


## The ambient light before it got dark (tests).
func ambient_base() -> float:
	return _ambient_base

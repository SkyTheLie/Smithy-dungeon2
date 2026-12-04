class_name IceWall
extends Node3D
## The Frostgolem's ice wall (BossBrain attack "ice_wall"; values: enemies.json, the boss's
## "ice_wall"). It winds up (`charge` seconds: shakes, a cracking crackle from it), then shoots
## a big ice ball along the floor at the player (a normal enemy shot: it hurts on a hit). Behind
## the ball, every `gap` metres, an ice pillar grows out of the floor (Rock with `melt` fireballs
## to melt; a crack of ice each): a wall that blocks walking and shots. Never right on the player
## or the boss. After `life` seconds the pillars thaw away (a drip, they sink).

const CRACKLE := {"wave": "noise", "freq": 2600, "slide": 0.8, "length": 0.12, "noise": 1.0, "rough": 2, "rise": 0.05, "fade": 3.0, "repeat": 4, "gap": 0.08, "repeat_pitch": 0.9}
const GROW_TIME: float = 0.25
const KEEP_CLEAR: float = 1.1

var boss: Enemy
var player: Player
var dungeon: Dungeon

var _rules: Dictionary = {}
var _charge: float = 0.6
var _gap: float = 0.9
var _life: float = 8.0
var _time: float = 0.0
var _shot: EnemyShot = null
var _shot_id: int = 0
var _last: Vector3 = Vector3.INF
var _fired: bool = false
var _done_at: float = -1.0
var _room: DungeonRoom
## Its pillars (untyped: melted ones are freed by Dungeon.melt_rock meanwhile).
var _rocks: Array = []


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_charge = float(rules.get("charge", 0.6))
	_gap = maxf(0.6, float(rules.get("gap", 0.9)))
	_life = float(rules.get("life", 8.0))


## Seconds until the ice ball flies.
func throw_time() -> float:
	return _charge


func _ready() -> void:
	_room = dungeon.rooms.get(dungeon.current_cell)
	boss.wobble(_charge)
	boss.swell(_charge)
	AudioManager.play_stream_at(SoundSynth.make(CRACKLE, "ice_crackle"), boss.global_position + Vector3(0, 1.5, 0), dungeon.effects, 1.0, -1.0)


func _physics_process(delta: float) -> void:
	_time += delta
	if not _fired:
		if _time >= _charge:
			_fire()
		return
	if _done_at < 0.0:
		_follow_shot()
	elif _time >= _done_at + _life:
		_thaw()


## The ice ball: big, slow-ish, straight at the player.
func _fire() -> void:
	_fired = true
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		queue_free()
		return
	var aim: Vector3 = (player.global_position - boss.global_position) * Vector3(1, 0, 1)
	var direction: Vector3 = aim.normalized() if aim.length() > 0.05 else Vector3.FORWARD
	var before: int = dungeon.effects.get_child_count()
	boss.shoot(direction, {"speed": float(_rules.get("speed", 1.2)), "size": 1.8, "damage": int(_rules.get("damage", 2)), "life": float(_rules.get("range", 14.0)) / maxf(1.0, float(boss.data.get("shot_speed", 4.0)) * float(_rules.get("speed", 1.2)))})
	# The shot shoot() just added.
	for i in range(dungeon.effects.get_child_count() - 1, before - 1, -1):
		var shot := dungeon.effects.get_child(i) as EnemyShot
		if shot:
			_shot = shot
			_shot_id = shot.get_instance_id()
			break
	_last = boss.global_position
	if _shot == null:
		_done_at = _time


## Behind the ball: a pillar every `gap` metres (not on the player, not in the boss).
func _follow_shot() -> void:
	if _shot_id == 0 or not is_instance_id_valid(_shot_id) or _shot.is_queued_for_deletion():
		_done_at = _time
		return
	var at: Vector3 = _shot.global_position * Vector3(1, 0, 1)
	if Vector2(at.x - _last.x, at.z - _last.z).length() < _gap:
		return
	_last = at
	var to_player: float = Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
	var to_boss: float = Vector2(at.x - boss.global_position.x, at.z - boss.global_position.z).length() if is_instance_valid(boss) else 99.0
	if to_player < KEEP_CLEAR or to_boss < boss.radius + KEEP_CLEAR or _room == null:
		return
	_grow_pillar(at)


func _grow_pillar(at: Vector3) -> void:
	var rock := Rock.new()
	rock.texture_path = String(_rules.get("texture", ""))
	rock.melt_hits = int(_rules.get("melt", 3))
	_room.add_child(rock)
	rock.global_position = at
	_room.rocks.append(rock)
	_rocks.append(rock)
	# The picture grows out of the floor (the body stands at once: no scaled physics).
	for child: Node in rock.get_children():
		var picture := child as Sprite3D
		if picture:
			picture.scale = Vector3(1.0, 0.05, 1.0)
			rock.create_tween().tween_property(picture, "scale:y", 1.0, GROW_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AudioManager.play_sound_at("ice_hit", at + Vector3(0, 0.5, 0), dungeon.effects, randf_range(0.7, 0.9))
	Fx.puff(dungeon.effects, at + Vector3(0, 0.3, 0), "spark", 0.7)


## Its time is up: the pillars that are left thaw away.
func _thaw() -> void:
	for entry: Variant in _rocks:
		if not is_instance_valid(entry):
			continue
		var rock := entry as Rock
		if rock.is_queued_for_deletion():
			continue
		if _room and is_instance_valid(_room):
			_room.remove_rock(rock)
		AudioManager.play_sound_at("ice_melt", rock.global_position + Vector3(0, 0.5, 0), dungeon.effects, randf_range(0.9, 1.1))
		Fx.puff(dungeon.effects, rock.global_position + Vector3(0, 0.6, 0), "spark", 0.6)
		rock.queue_free()
	_rocks.clear()
	queue_free()


## Pillars of this wall still standing (tests).
func pillars() -> int:
	var count: int = 0
	for entry: Variant in _rocks:
		if is_instance_valid(entry) and not (entry as Rock).is_queued_for_deletion():
			count += 1
	return count

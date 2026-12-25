class_name BossSmoke
extends Node3D
## Varrik's smoke bomb (BossBrain attack "smoke"). Values: enemies.json, the boss's "smoke".
##   1. Aim (`aim` seconds): the boss shakes, the fuse of a bomb over his hand hisses and sparks
##      (3D sound from the boss); the target follows the player. For the last `lock` seconds it
##      stays put and a red disc on the floor shows where the bomb will land: step out of it.
##   2. Throw: the bomb flies in an arc (`flight` seconds, `arc` metres high) onto the disc,
##      trailing smoke. Touching the player on the way, it bursts there.
##   3. Burst: a puff (sound) and a cloud of `radius` metres that stays `cloud_time` seconds. A
##      player in the cloud is blind (Player.blind: the HUD's smoke screen) and stays blind for
##      `blind` seconds after leaving it, the last `clear` seconds it thins out. A direct hit also
##      costs `damage` half hearts.
## `side` shifts the target sideways (metres; with more bombs in phase 2+).

const GROUP: StringName = &"boss_smokes"
const HAND_HEIGHT: float = 1.6
const BOMB_SIZE: float = 0.4
## Puffs that make up the cloud (sprites that drift and swell).
const CLOUD_PUFFS: int = 14
const FUSE := {"wave": "noise", "freq": 5200, "slide": 0.85, "length": 0.14, "noise": 1.0, "rough": 2, "tremolo": 45, "rise": 0.02, "fade": 1.5}
const LOCK := {"wave": "square", "freq": 760, "slide": 1.0, "length": 0.07, "noise": 0.1, "repeat": 2, "gap": 0.05}
const THROW := {"wave": "noise", "freq": 700, "slide": 1.5, "length": 0.25, "noise": 1.0, "rough": 1, "rise": 0.3, "fade": 2.0}
const BURST := {"wave": "noise", "freq": 380, "slide": 0.45, "length": 0.7, "noise": 1.0, "rough": 1, "rise": 0.03, "fade": 1.2}

enum State { AIM, FLY, CLOUD }

var boss: Enemy
var player: Player
var dungeon: Dungeon
## Where the bomb lands (floor).
var target: Vector3 = Vector3.ZERO

var _rules: Dictionary = {}
var _state: State = State.AIM
var _time: float = 0.0
var _aim_time: float = 0.8
var _lock_time: float = 0.45
var _flight: float = 0.9
var _arc: float = 2.4
var _radius: float = 2.6
var _cloud_time: float = 5.0
var _blind: float = 2.5
var _clear: float = 1.2
var _side: float = 0.0
var _locked: bool = false
var _fuse_wait: float = 0.0
var _trail_wait: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _bomb: Sprite3D
var _spark: Sprite3D
var _puffs: Array[Sprite3D] = []
var _drift: Array[Vector3] = []


## `rules` = the boss's "smoke" in enemies.json.
func setup(the_boss: Enemy, rules: Dictionary, side: float) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_side = side
	_aim_time = float(rules.get("aim", 0.8))
	_lock_time = float(rules.get("lock", 0.45))
	_flight = float(rules.get("flight", 0.9))
	_arc = float(rules.get("arc", 2.4))
	_radius = float(rules.get("radius", 2.6))
	_cloud_time = float(rules.get("cloud_time", 5.0))
	_blind = float(rules.get("blind", 2.5))
	_clear = float(rules.get("clear", 1.2))


## Seconds from the start until the bomb flies.
func throw_time() -> float:
	return _aim_time


## Cloud radius in metres.
func radius() -> float:
	return _radius


## true while the cloud is there (after the burst).
func is_cloud() -> bool:
	return _state == State.CLOUD


func _ready() -> void:
	add_to_group(GROUP)
	_bomb = Fx.billboard(Fx.colored_ball("smoke_bomb", Color(0.5, 0.5, 0.55), Color(0.15, 0.15, 0.18)), BOMB_SIZE)
	add_child(_bomb)
	Fx.smooth(_bomb)
	_spark = Fx.billboard(Fx.ball_texture("spark"), 0.16)
	add_child(_spark)
	Fx.smooth(_spark)
	boss.wobble(_aim_time)
	_aim_target()
	_place_bomb(_hand())


func _physics_process(delta: float) -> void:
	_time += delta
	if player == null or not is_instance_valid(player):
		queue_free()
		return
	match _state:
		State.AIM:
			_aim(delta)
		State.FLY:
			_fly(delta)
		State.CLOUD:
			_cloud(delta)


func _hand() -> Vector3:
	if boss == null or not is_instance_valid(boss):
		return _from
	return boss.global_position + Vector3(0, HAND_HEIGHT, 0)


func _place_bomb(at: Vector3) -> void:
	_bomb.global_position = at
	_spark.global_position = at + Vector3(0, BOMB_SIZE * 0.55, 0)
	_spark.visible = fmod(_time * 20.0, 2.0) < 1.3
	_spark.scale = Vector3.ONE * randf_range(0.7, 1.3)


## The player's spot, shifted by `_side` across the throw, and never behind a wall.
func _aim_target() -> void:
	var start: Vector3 = boss.global_position * Vector3(1, 0, 1)
	var want: Vector3 = player.global_position * Vector3(1, 0, 1)
	var across: Vector3 = (want - start).cross(Vector3.UP).normalized()
	want += across * _side
	var offset: Vector3 = want - start
	if offset.length() < 0.05:
		target = want
		return
	var reach: float = _wall_distance(start + Vector3(0, 0.5, 0), offset.normalized(), offset.length())
	target = start + offset.normalized() * maxf(0.0, reach - 0.3)


## Fuse burns: the target follows the player, then locks (beep, red disc on the floor).
func _aim(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		queue_free()
		return
	if _time < _aim_time - _lock_time:
		_aim_target()
	elif not _locked:
		_locked = true
		Fx.marker(dungeon.effects, target, _radius, _lock_time + _flight)
		AudioManager.play_stream_at(SoundSynth.make(LOCK, "smoke_lock"), _hand(), dungeon.effects, 1.0, -3.0)
	_fuse_wait -= delta
	if _fuse_wait <= 0.0:
		_fuse_wait = 0.1
		AudioManager.play_stream_at(SoundSynth.make(FUSE, "smoke_fuse"), _hand(), dungeon.effects, randf_range(0.9, 1.15), -4.0)
	_place_bomb(_hand())
	if _time >= _aim_time:
		_state = State.FLY
		_time = 0.0
		_from = _hand()
		boss.sound("swing", 0.9)
		AudioManager.play_stream_at(SoundSynth.make(THROW, "smoke_throw"), _from, dungeon.effects, 1.0, -1.0)


## The arc onto the target; bursts early on the player.
func _fly(delta: float) -> void:
	var t: float = clampf(_time / maxf(0.05, _flight), 0.0, 1.0)
	var at: Vector3 = _from.lerp(target + Vector3(0, 0.2, 0), t)
	at.y += _arc * 4.0 * t * (1.0 - t)
	_place_bomb(at)
	_trail_wait -= delta
	if _trail_wait <= 0.0:
		_trail_wait = 0.05
		Fx.puff(dungeon.effects, at, "dust", 0.3)
	if player.is_hit_by(at, BOMB_SIZE * 0.6) and player.invulnerable <= 0.0 and not player.is_guarded():
		player.take_hit(boss.hit_damage(int(_rules.get("damage", 1))) if is_instance_valid(boss) else 1, "enemy:" + (boss.id if is_instance_valid(boss) else "bandit_varrik"))
		target = at * Vector3(1, 0, 1)
		_burst()
		return
	if t >= 1.0:
		_burst()


## The bomb pops: sound, a ring of puffs, the cloud stays.
func _burst() -> void:
	_state = State.CLOUD
	_time = 0.0
	_bomb.visible = false
	_spark.visible = false
	AudioManager.play_stream_at(SoundSynth.make(BURST, "smoke_burst"), target + Vector3(0, 0.6, 0), dungeon.effects, randf_range(0.9, 1.05), 2.0)
	var texture: Texture2D = Fx.colored_ball("smoke_cloud", Color(0.78, 0.78, 0.76), Color(0.45, 0.45, 0.48))
	for i in CLOUD_PUFFS:
		var angle: float = TAU * float(i) / CLOUD_PUFFS + randf_range(-0.3, 0.3)
		var away: float = _radius * sqrt(randf_range(0.05, 0.75))
		var puff := Fx.billboard(texture, _radius * randf_range(0.7, 1.05))
		puff.transparent = true
		puff.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		puff.modulate = Color(1, 1, 1, 0.0)
		add_child(puff)
		puff.global_position = target + Vector3(cos(angle) * away, randf_range(0.5, 1.6), sin(angle) * away)
		_puffs.append(puff)
		_drift.append(Vector3(cos(angle), randf_range(0.05, 0.2), sin(angle)) * randf_range(0.1, 0.3))
	_check_player()


## The cloud: puffs drift and swell, fade out at the end; a player inside is blind.
func _cloud(delta: float) -> void:
	var left: float = _cloud_time - _time
	var alpha: float = minf(1.0, _time / 0.2) * clampf(left / 1.0, 0.0, 1.0) * 0.85
	for i in _puffs.size():
		var puff: Sprite3D = _puffs[i]
		puff.global_position += _drift[i] * delta
		puff.scale = Vector3.ONE * (1.0 + 0.08 * _time)
		puff.modulate.a = alpha
	_check_player()
	if left <= 0.0:
		queue_free()


func _check_player() -> void:
	# The cloud thins out in its last second: no new blindness then.
	if _cloud_time - _time < 1.0:
		return
	var offset: Vector3 = (player.global_position - target) * Vector3(1, 0, 1)
	if offset.length() <= _radius:
		player.blind(_blind, _clear)


## true if `at` is inside a smoke cloud (any boss).
static func in_cloud(tree: SceneTree, at: Vector3) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var smoke := node as BossSmoke
		if smoke and smoke.is_cloud() and ((at - smoke.target) * Vector3(1, 0, 1)).length() <= smoke.radius():
			return true
	return false


## The first wall or rock along `direction` from `from`, at most `reach` metres away.
func _wall_distance(from: Vector3, direction: Vector3, reach: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return reach if hit.is_empty() else from.distance_to(Vector3(hit["position"]))

class_name BossChain
extends Node3D
## The Minotaurus's chain (BossBrain attack "chain"). Values: enemies.json, the boss's "chain".
##   1. Aim (`aim` seconds): the boss shakes and rattles its chain (3D sound from the boss), a thin
##      line shows where it will throw and follows the player. For the last `lock` seconds the line
##      stops following and blinks: now step aside (or dash).
##   2. Throw: the hook flies very fast (`speed` m/s) along the locked line (a whoosh). A wall or
##      `range` metres = missed, it is pulled back.
##   3. Caught: the player takes `damage` half hearts and is chained to the boss (Player.tether_to):
##      never farther than `length` metres from its middle; farther away they are pulled in. The
##      chain runs from the boss's hand down to the player's ankle.
##   4. Shoot it off: only the part near the ankle can be hit (`zone` metres), so the player has to
##      look down at their feet. It has `hp` life (the player's damage, like on an enemy); each hit
##      clanks and sparks. At 0 it breaks. After `max_hold` seconds it rusts apart by itself.
## One chain per boss at a time. When the boss dies the chain falls off.
## "aim": 0 = no warning at all: no line, no rattle; the hook flies at once (only the whoosh of
## the throw). The Minotaurus throws it that way at random moments (BossBrain, "surprise").

const GROUP: StringName = &"boss_chains"
const HAND_HEIGHT: float = 1.3
const FLY_HEIGHT: float = 0.9
const ANKLE_HEIGHT: float = 0.15
const LINK_GAP: float = 0.17
const MAX_LINKS: int = 140
## How far the chain sags in the middle while it holds the player.
const SAG: float = 0.35
## Seconds the hook takes to be pulled back after a miss or when the chain breaks.
const BACK_TIME: float = 0.25
## Extra width for hits on the chain (it is easier to hit than its thin links look).
const HIT_SLACK: float = 0.12
const RATTLE := {"wave": "noise", "freq": 2600, "slide": 0.9, "length": 0.16, "noise": 1.0, "rough": 1, "tremolo": 30, "rise": 0.05, "fade": 3.0}
const WHOOSH := {"wave": "noise", "freq": 900, "slide": 1.8, "length": 0.28, "noise": 1.0, "rough": 2, "rise": 0.4, "fade": 2.0}
const LOCK := {"wave": "square", "freq": 880, "slide": 1.0, "length": 0.08, "noise": 0.1, "repeat": 2, "gap": 0.05}
const CLANK := {"wave": "square", "freq": 620, "slide": 0.7, "length": 0.12, "noise": 0.5, "rough": 1, "rise": 0.02, "fade": 3.5}

enum State { AIM, FLY, HELD, BACK }

var boss: Enemy
var player: Player
var dungeon: Dungeon
var hp: float = 6.0
var max_hp: float = 6.0
var length: float = 3.5

var _rules: Dictionary = {}
var _state: State = State.AIM
var _time: float = 0.0
var _aim_time: float = 0.85
var _lock_time: float = 0.3
var _speed: float = 24.0
var _range: float = 14.0
var _max_hold: float = 10.0
var _zone: float = 1.6
var _dir: Vector3 = Vector3.FORWARD
var _head: Vector3 = Vector3.ZERO
var _back_from: Vector3 = Vector3.ZERO
var _flown: float = 0.0
var _rattle_wait: float = 0.0
var _locked: bool = false
var _hit_flash: float = 0.0
var _links: Array[MeshInstance3D] = []
var _link_mesh: TorusMesh
var _material: StandardMaterial3D
var _aim_line: MeshInstance3D
var _aim_box: BoxMesh
var _aim_material: StandardMaterial3D
var _hook: Sprite3D


## `rules` = the boss's "chain" in enemies.json; `angry` (phase 2+): a shorter lock.
func setup(the_boss: Enemy, rules: Dictionary, angry: bool) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	length = float(rules.get("length", 3.5))
	max_hp = float(rules.get("hp", 6.0))
	hp = max_hp
	_aim_time = float(rules.get("aim", 0.85))
	_lock_time = float(rules.get("lock_angry" if angry else "lock", 0.3))
	_speed = float(rules.get("speed", 24.0))
	_range = float(rules.get("range", 14.0))
	_max_hold = float(rules.get("max_hold", 10.0))
	_zone = float(rules.get("zone", 1.6))


## Seconds from the start until the hook flies.
func throw_time() -> float:
	return _aim_time


## A chain of `the_boss` that is still out (aiming, flying or holding), or null.
static func of_boss(the_boss: Enemy) -> BossChain:
	for node: Node in the_boss.get_tree().get_nodes_in_group(GROUP):
		var chain := node as BossChain
		if chain and chain.boss == the_boss and chain._state != State.BACK:
			return chain
	return null


## true while it holds the player.
func holding() -> bool:
	return _state == State.HELD


func _ready() -> void:
	add_to_group(GROUP)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = Color(0.55, 0.55, 0.6)
	_link_mesh = TorusMesh.new()
	_link_mesh.inner_radius = 0.045
	_link_mesh.outer_radius = 0.085
	_link_mesh.rings = 8
	_link_mesh.ring_segments = 6
	_aim_box = BoxMesh.new()
	_aim_material = StandardMaterial3D.new()
	_aim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_material.albedo_color = Color(0.85, 0.85, 0.9, 0.35)
	_aim_line = MeshInstance3D.new()
	_aim_line.mesh = _aim_box
	_aim_line.material_override = _aim_material
	_aim_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aim_line)
	_hook = Fx.billboard(Fx.colored_shape("chain_hook", "diamond", Color(0.95, 0.95, 1.0), Color(0.45, 0.45, 0.55)), 0.32)
	_hook.visible = false
	add_child(_hook)
	Fx.smooth(_hook)
	if _aim_time > 0.0:
		boss.wobble(_aim_time)
	else:
		_aim_line.visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	if boss == null or not is_instance_valid(boss) or not boss.alive or player == null or not is_instance_valid(player):
		_release(false)
		queue_free()
		return
	match _state:
		State.AIM:
			_aim(delta)
		State.FLY:
			_fly(delta)
		State.HELD:
			_hold(delta)
		State.BACK:
			_pull_back()


func _hand() -> Vector3:
	return boss.global_position + Vector3(0, HAND_HEIGHT, 0) + _dir * boss.radius * 0.6


## Where the chain holds the player: the ankle, a little towards the boss (so it shows when the
## player looks down).
func ankle() -> Vector3:
	var to_boss: Vector3 = ((boss.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	return player.global_position + to_boss * 0.2 + Vector3(0, ANKLE_HEIGHT, 0)


## Aiming: the line follows the player, then locks and blinks; the chain rattles.
func _aim(delta: float) -> void:
	var to_player: Vector3 = (player.global_position - boss.global_position) * Vector3(1, 0, 1)
	if _aim_time <= 0.0:
		# No warning: straight at the player, now.
		if to_player.length() > 0.05:
			_dir = to_player.normalized()
		_throw(boss.global_position + Vector3(0, FLY_HEIGHT, 0))
		return
	if _time < _aim_time - _lock_time and to_player.length() > 0.05:
		_dir = to_player.normalized()
	elif not _locked:
		_locked = true
		AudioManager.play_stream_at(SoundSynth.make(LOCK, "chain_lock"), boss.global_position + Vector3(0, HAND_HEIGHT, 0), dungeon.effects, 1.0, -2.0)
	_rattle_wait -= delta
	if _rattle_wait <= 0.0:
		_rattle_wait = 0.12 if _locked else 0.2
		AudioManager.play_stream_at(SoundSynth.make(RATTLE, "chain_rattle"), boss.global_position + Vector3(0, HAND_HEIGHT, 0), dungeon.effects, randf_range(0.9, 1.15), -3.0)
	var blink: bool = _locked and fmod(_time * 14.0, 2.0) < 1.0
	_aim_material.albedo_color = Color(1.0, 0.3, 0.25, 0.7) if blink else Color(0.85, 0.85, 0.9, 0.35)
	var from: Vector3 = boss.global_position + Vector3(0, FLY_HEIGHT, 0)
	_show_line(from, from + _dir * _wall_distance(from, _dir, _range), 0.05 if not _locked else 0.08)
	if _time >= _aim_time:
		_throw(from)


## The hook leaves the hand (`from`): it flies, a whoosh.
func _throw(from: Vector3) -> void:
	_state = State.FLY
	_aim_line.visible = false
	_hook.visible = true
	_head = from + _dir * boss.radius
	_flown = 0.0
	boss.sound("swing", 0.7)
	AudioManager.play_stream_at(SoundSynth.make(WHOOSH, "chain_whoosh"), _head, dungeon.effects, 1.0, 0.0)


## The hook flies; it catches the player or misses at a wall / after `range` metres.
func _fly(delta: float) -> void:
	var step: Vector3 = _dir * _speed * delta
	var wall: float = _wall_distance(_head, _dir, step.length() + 0.2)
	var reached: bool = wall < step.length() + 0.2
	# Checked along the way (it moves far in one frame).
	var parts: int = 4
	for i in parts:
		var at: Vector3 = _head + step * float(i + 1) / parts
		if player.is_hit_by(at, 0.25) and player.invulnerable <= 0.0 and not player.is_guarded():
			_head = at
			_catch()
			return
	_head += step if not reached else _dir * maxf(0.0, wall - 0.2)
	_flown += step.length()
	_hook.global_position = _head
	_draw_chain(_hand(), _head, 0.0)
	if reached or _flown >= _range:
		AudioManager.play_stream_at(SoundSynth.make(CLANK, "chain_clank"), _head, dungeon.effects, 0.7, -2.0)
		_go_back()


func _catch() -> void:
	_state = State.HELD
	_time = 0.0
	_hook.visible = false
	player.take_hit(boss.hit_damage(int(_rules.get("damage", 1))), "enemy:" + boss.id)
	player.tether_to(boss, length)
	player.shake(0.2)
	AudioManager.play_stream_at(SoundSynth.make(CLANK, "chain_clank"), player.global_position, dungeon.effects, 0.55, 2.0)
	Fx.puff(dungeon.effects, ankle(), "spark", 0.5)
	if not bool(boss.dungeon.get_meta("chain_hint_shown", false)):
		boss.dungeon.set_meta("chain_hint_shown", true)
		boss.dungeon.message.emit("Angekettet! Schau nach unten und schieß die Kette ab!")


## Holding: the chain hangs from the hand to the ankle; rusts apart after `max_hold` seconds.
func _hold(_delta: float) -> void:
	_dir = ((player.global_position - boss.global_position) * Vector3(1, 0, 1)).normalized()
	_draw_chain(_hand(), ankle(), SAG)
	if _time >= _max_hold:
		break_off()


## A hit of the player on the chain (near the ankle): `amount` like on an enemy.
func take_hit(amount: float) -> void:
	if _state != State.HELD or amount <= 0.0:
		return
	hp -= amount
	_hit_flash = 0.1
	var at: Vector3 = ankle()
	Fx.puff(dungeon.effects, at, "spark", 0.35)
	Fx.damage_number(dungeon.effects, at + Vector3(0, 0.3, 0), amount, false, hp <= 0.0)
	AudioManager.play_stream_at(SoundSynth.make(CLANK, "chain_clank"), at, dungeon.effects, randf_range(0.95, 1.15), -1.0)
	if hp <= 0.0:
		break_off()


## The chain breaks (shot off or rusted): the player is free, the rest is pulled back.
func break_off() -> void:
	if _state != State.HELD:
		return
	var at: Vector3 = ankle()
	_release(true)
	Fx.puff(dungeon.effects, at, "spark", 0.9)
	AudioManager.play_sound_at("blocked", at, dungeon.effects, 0.7)
	_head = at
	_go_back()


func _release(_broke: bool) -> void:
	if player and is_instance_valid(player) and player.is_tethered_to(boss):
		player.untether()


func _go_back() -> void:
	_state = State.BACK
	_time = 0.0
	_back_from = _head
	_hook.visible = true


func _pull_back() -> void:
	var t: float = clampf(_time / BACK_TIME, 0.0, 1.0)
	_head = _back_from.lerp(_hand(), t)
	_hook.global_position = _head
	_draw_chain(_hand(), _head, 0.0)
	if t >= 1.0:
		queue_free()


func _exit_tree() -> void:
	_release(false)


## The first wall or rock along `direction` from `from`, at most `reach` metres away.
func _wall_distance(from: Vector3, direction: Vector3, reach: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return reach if hit.is_empty() else from.distance_to(Vector3(hit["position"]))


func _show_line(from: Vector3, to: Vector3, width: float) -> void:
	var span: float = from.distance_to(to)
	_aim_line.visible = span > 0.05
	if not _aim_line.visible:
		return
	_aim_box.size = Vector3(width, width, span)
	_aim_line.global_position = (from + to) * 0.5
	_aim_line.look_at(to, Vector3.UP)


## Links from `from` to `to`, hanging down by `sag` in the middle; turned every other one.
func _draw_chain(from: Vector3, to: Vector3, sag: float) -> void:
	var span: float = from.distance_to(to)
	var count: int = mini(MAX_LINKS, maxi(2, int(span / LINK_GAP)))
	while _links.size() < count:
		var link := MeshInstance3D.new()
		link.mesh = _link_mesh
		link.material_override = _material
		link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(link)
		Fx.smooth(link)
		_links.append(link)
	_material.albedo_color = Color(1.0, 0.85, 0.6) if _hit_flash > 0.0 else Color(0.55, 0.55, 0.6)
	var along: Vector3 = (to - from).normalized()
	for i in _links.size():
		var link: MeshInstance3D = _links[i]
		link.visible = i < count
		if not link.visible:
			continue
		var t: float = (i + 0.5) / count
		var at: Vector3 = point_on(from, to, sag, t)
		link.global_position = at
		if along.length() > 0.01 and absf(along.dot(Vector3.UP)) < 0.99:
			link.look_at(at + along, Vector3.UP)
		# A torus lies flat: stand it up along the chain, every other one turned by 90 degrees.
		link.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		if i % 2 == 1:
			link.rotate_object_local(Vector3.UP, PI * 0.5)


## The point `t` (0..1) along a chain from `from` to `to` that sags by `sag` in the middle.
static func point_on(from: Vector3, to: Vector3, sag: float, t: float) -> Vector3:
	var at: Vector3 = from.lerp(to, t)
	at.y = maxf(0.05, at.y - sag * 4.0 * t * (1.0 - t))
	return at


## The part of the chain that can be hit: from the ankle `zone` metres towards the boss.
func hit_part() -> PackedVector3Array:
	var from: Vector3 = _hand()
	var to: Vector3 = ankle()
	var span: float = Vector2(to.x - from.x, to.z - from.z).length()
	# Never more than the lower part (close to the boss a shot straight ahead must not reach it).
	var share: float = clampf(_zone / maxf(span, 0.01), 0.0, 0.6)
	return PackedVector3Array([to, point_on(from, to, SAG, 1.0 - share)])


## A hit from `from` to `to` (a shot's flight this frame, a beam, a bullet) of `width`: the first
## holding chain whose ankle part it touches takes `amount`. true if one did.
static func hit_segment(tree: SceneTree, from: Vector3, to: Vector3, width: float, amount: float) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var chain := node as BossChain
		if chain == null or not chain.holding():
			continue
		var part: PackedVector3Array = chain.hit_part()
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to, part[0], part[1])
		if closest[0].distance_to(closest[1]) <= width + HIT_SLACK:
			chain.take_hit(amount)
			return true
	return false


## Where a straight line (a bullet) from `from` along `direction` first touches a holding chain
## within `reach` metres: the distance, or -1.
static func ray_distance(tree: SceneTree, from: Vector3, direction: Vector3, reach: float) -> float:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var chain := node as BossChain
		if chain == null or not chain.holding():
			continue
		var part: PackedVector3Array = chain.hit_part()
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, from + direction * reach, part[0], part[1])
		if closest[0].distance_to(closest[1]) <= HIT_SLACK + 0.05:
			return from.distance_to(closest[0])
	return -1.0


## A melee swing of the player looking down (aim below `-0.45`): the chain holding them takes it.
static func strike_down(the_player: Player, amount: float) -> bool:
	if the_player.aim_direction().y > -0.45:
		return false
	for node: Node in the_player.get_tree().get_nodes_in_group(GROUP):
		var chain := node as BossChain
		if chain and chain.holding() and chain.player == the_player:
			chain.take_hit(amount)
			return true
	return false

class_name EmberRing
extends Node3D
## The Glutdrache's Funkenhülle (BossBrain attack "ember_ring"; values: enemies.json, the boss's
## "ember_ring"). `count` fireballs circle round him (turning `spin` radians per second); `gap`
## of the places stay empty: the gap to slip through. The ring breathes: from `min` metres it
## swells to `max` and back, `breathe` seconds each time (a roaring whoosh every time it starts to
## swell, the gap is the way out or in). A fireball touching the player hurts (`damage`).
##   grow  `grow` seconds: the balls come out of him (a roar, they light up) - the warning.
##   ring  `time` seconds of circling and breathing.
##   out   they shrink back into him and go out.

const WHOOSH := {"wave": "noise", "freq": 500, "slide": 1.6, "length": 0.7, "noise": 0.9, "rough": 2, "rise": 0.4, "fade": 1.2}
const CRACKLE := {"wave": "noise", "freq": 2400, "slide": 0.9, "length": 0.06, "noise": 1.0, "rough": 3, "repeat": 3, "gap": 0.05}
const BALL_HEIGHT: float = 1.0

var boss: Enemy
var player: Player
var dungeon: Dungeon
var _rules: Dictionary = {}
var _balls: Array[Node3D] = []
var _age: float = 0.0
var _grow: float = 0.8
var _time: float = 6.0
var _crackle_wait: float = 0.0
var _cycle: int = -1
var _angle: float = 0.0


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_grow = float(rules.get("grow", 0.8))
	_time = float(rules.get("time", 6.0))


func total_time() -> float:
	return _grow * 2.0 + _time


func _ready() -> void:
	var count: int = maxi(3, int(_rules.get("count", 12)))
	var gap: int = clampi(int(_rules.get("gap", 2)), 1, count - 1)
	_angle = boss.rng.randf() * TAU
	for i in count - gap:
		var ball := Node3D.new()
		ball.add_child(Fx.fireball(0.55))
		ball.add_child(Fx.halo(Color(1.0, 0.5, 0.15, 0.5), 1.1))
		if i % 3 == 0:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.55, 0.2)
			light.light_energy = 0.8
			light.omni_range = 2.5
			ball.add_child(light)
		add_child(ball)
		Fx.smooth(ball)
		ball.set_meta("slot", i)
		_balls.append(ball)
	boss.wobble(_grow)
	boss.cry("attack")
	AudioManager.play_stream_at(SoundSynth.make(WHOOSH, "ember_whoosh"), boss.aim_point(), dungeon.effects, 0.8, 2.0)
	_place(0.0)


## How far out the ring is right now (metres).
func radius_now() -> float:
	var low: float = float(_rules.get("min", 1.6))
	var high: float = float(_rules.get("max", 5.5))
	if _age < _grow:
		return lerpf(boss.radius * 0.5, low, _age / _grow)
	var ring_age: float = _age - _grow
	if ring_age > _time:
		return lerpf(low, boss.radius * 0.5, clampf((ring_age - _time) / _grow, 0.0, 1.0))
	var breathe: float = maxf(0.5, float(_rules.get("breathe", 2.4)))
	return low + (high - low) * (0.5 - 0.5 * cos(TAU * ring_age / breathe))


func _physics_process(delta: float) -> void:
	_age += delta
	if boss == null or not is_instance_valid(boss) or not boss.alive or _age >= total_time():
		_go_out()
		return
	_angle += float(_rules.get("spin", 1.1)) * delta
	_place(radius_now())
	# A whoosh each time it starts to swell.
	if _age >= _grow and _age - _grow <= _time:
		var cycle: int = int((_age - _grow) / maxf(0.5, float(_rules.get("breathe", 2.4))))
		if cycle != _cycle:
			_cycle = cycle
			AudioManager.play_stream_at(SoundSynth.make(WHOOSH, "ember_whoosh"), boss.aim_point(), dungeon.effects, 1.0 + 0.05 * cycle, -1.0)
	_crackle_wait -= delta
	if _crackle_wait <= 0.0 and not _balls.is_empty():
		_crackle_wait = 0.4
		AudioManager.play_stream_at(SoundSynth.make(CRACKLE, "ember_crackle"), _nearest_ball(), dungeon.effects, randf_range(0.8, 1.2), -6.0)
	if _age >= _grow * 0.6:
		_touch_player()


func _place(radius: float) -> void:
	var count: int = maxi(3, int(_rules.get("count", 12)))
	var center: Vector3 = boss.global_position
	for ball: Node3D in _balls:
		var slot: int = int(ball.get_meta("slot"))
		var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _angle + TAU * slot / float(count))
		ball.global_position = center + dir * radius + Vector3(0, BALL_HEIGHT, 0)


func _nearest_ball() -> Vector3:
	var best: Vector3 = _balls[0].global_position
	for ball: Node3D in _balls:
		if ball.global_position.distance_to(player.global_position) < best.distance_to(player.global_position):
			best = ball.global_position
	return best


## A ball touching the player hurts.
func _touch_player() -> void:
	for ball: Node3D in _balls:
		var offset := Vector2(ball.global_position.x - player.global_position.x, ball.global_position.z - player.global_position.z)
		if offset.length() < 0.3 + player.hit_radius():
			player.take_hit(boss.hit_damage(int(_rules.get("damage", 2))), "enemy:" + boss.id)
			return


func _go_out() -> void:
	for ball: Node3D in _balls:
		Fx.puff(dungeon.effects, ball.global_position, "fire", 0.5)
	queue_free()


## Fireballs in the ring (tests).
func ball_positions() -> Array[Vector3]:
	var list: Array[Vector3] = []
	for ball: Node3D in _balls:
		list.append(ball.global_position)
	return list

class_name BossCheese
extends ShotTarget
## The Rattenkönig's cheese (BossBrain attack "cheese"; values: enemies.json, the boss's
## "cheese"). He throws it in an arc near the player (a red disc shows where, `throw` seconds);
## it lands with a thud and smells: every rat (his "summon") within `lure` metres runs to it
## (Enemy.lure_id) and nibbles there (a nibble sound now and then). A shot of the player knocks it
## `knock` metres along the shot (it slides, a squeak of the rats) and they run after it: so the
## player leads them away. After `life` seconds it is eaten up.

const THUD := {"wave": "sine", "freq": 180, "slide": 0.5, "length": 0.15, "noise": 0.4, "rise": 0.01, "fade": 3.0}
const NIBBLE := {"wave": "noise", "freq": 2600, "slide": 1.0, "length": 0.04, "noise": 0.9, "repeat": 3, "gap": 0.05, "repeat_pitch": 1.05}
const SNIFF := {"wave": "triangle", "freq": 1700, "slide": 1.3, "length": 0.09, "noise": 0.25, "vibrato": 0.5, "repeat": 2, "gap": 0.08, "repeat_pitch": 1.1}

var boss: Enemy
var dungeon: Dungeon
var _rules: Dictionary = {}
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _throw: float = 0.8
var _landed: bool = false
var _slide_from: Vector3 = Vector3.ZERO
var _slide_to: Vector3 = Vector3.ZERO
var _slide_left: float = 0.0
var _nibble_wait: float = 0.5
var _wedge: MeshInstance3D
const SLIDE_TIME: float = 0.3


func setup(the_boss: Enemy, rules: Dictionary, target: Vector3) -> void:
	boss = the_boss
	dungeon = boss.dungeon
	_rules = rules
	_throw = float(rules.get("throw", 0.8))
	var rect: Rect2 = dungeon.room_rect(0.8)
	_to = Vector3(clampf(target.x, rect.position.x, rect.end.x), 0.0, clampf(target.z, rect.position.y, rect.end.y))


## Seconds until it lands.
func throw_time() -> float:
	return _throw


func _ready() -> void:
	# A yellow wedge with holes (a prism lying on the floor).
	_wedge = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.55, 0.35, 0.4)
	prism.left_to_right = 0.0
	_wedge.mesh = prism
	_wedge.material_override = RoomBuilder.color_material(Color(1.0, 0.82, 0.25), 0.3)
	_wedge.position.y = 0.18
	add_child(_wedge)
	for i in 3:
		var hole := MeshInstance3D.new()
		var dot := SphereMesh.new()
		dot.radius = 0.045
		dot.height = 0.09
		hole.mesh = dot
		hole.material_override = RoomBuilder.color_material(Color(0.8, 0.6, 0.1))
		hole.position = Vector3(-0.12 + i * 0.1, 0.12 + (i % 2) * 0.06, 0.2)
		_wedge.add_child(hole)
	_from = boss.aim_point()
	global_position = _from
	Fx.smooth(self)
	boss.mark(_to, 0.6, _throw)
	boss.sound("swing", 0.8)


func _physics_process(delta: float) -> void:
	_age += delta
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		_eaten()
		return
	if not _landed:
		var t: float = clampf(_age / _throw, 0.0, 1.0)
		# An arc: from his hand down to the floor, 2 m high in the middle.
		var flat: Vector3 = _from.lerp(_to, t)
		global_position = Vector3(flat.x, maxf(0.0, lerpf(_from.y, 0.0, t) + sin(PI * t) * 2.0), flat.z)
		_wedge.rotation.y += delta * 9.0
		if t >= 1.0:
			_land()
		return
	if _slide_left > 0.0:
		_slide_left -= delta
		global_position = _slide_to.lerp(_slide_from, maxf(0.0, _slide_left) / SLIDE_TIME)
	_lure_rats()
	_nibble_wait -= delta
	if _nibble_wait <= 0.0:
		_nibble_wait = randf_range(0.5, 1.0)
		if _nibblers() > 0:
			AudioManager.play_stream_at(SoundSynth.make(NIBBLE, "cheese_nibble"), global_position + Vector3(0, 0.2, 0), dungeon.effects, randf_range(0.9, 1.15), -4.0)
	if _age >= _throw + float(_rules.get("life", 7.0)):
		_eaten()


func _land() -> void:
	_landed = true
	global_position = _to
	_wedge.rotation.y = randf() * TAU
	AudioManager.play_stream_at(SoundSynth.make(THUD, "cheese_thud"), _to + Vector3(0, 0.2, 0), dungeon.effects, 1.0, 0.0)
	AudioManager.play_stream_at(SoundSynth.make(SNIFF, "cheese_sniff"), _to + Vector3(0, 0.5, 0), dungeon.effects, 1.0, -3.0)
	Fx.puff(dungeon.effects, _to + Vector3(0, 0.2, 0), "dust", 0.7)


## Every rat close enough runs to it.
func _lure_rats() -> void:
	var kind: String = String(boss.data.get("summon", "rat"))
	var reach: float = float(_rules.get("lure", 9.0))
	var me: int = get_instance_id()
	for enemy: Enemy in dungeon.get_enemies():
		if enemy.id == kind and enemy.alive and enemy.lure_id != me and enemy.global_position.distance_to(global_position) < reach:
			enemy.lure_id = me


## Rats standing at it right now.
func _nibblers() -> int:
	var count: int = 0
	var me: int = get_instance_id()
	for enemy: Enemy in dungeon.get_enemies():
		if enemy.lure_id == me and enemy.global_position.distance_to(global_position) < enemy.radius + 0.5:
			count += 1
	return count


func center() -> Vector3:
	return global_position + Vector3(0, 0.2, 0)


func touches(at: Vector3, ball_radius: float) -> bool:
	return _landed and at.distance_to(global_position + Vector3(0, 0.2, 0)) < 0.45 + ball_radius


## A shot knocks it away along the shot (it slides; the rats squeak and follow).
func take_shot(_damage: float, velocity: Vector3) -> void:
	var flat: Vector3 = velocity * Vector3(1, 0, 1)
	if flat.length() < 0.01:
		return
	var rect: Rect2 = dungeon.room_rect(0.6)
	var target: Vector3 = global_position + flat.normalized() * float(_rules.get("knock", 3.5))
	_slide_from = global_position
	_slide_to = Vector3(clampf(target.x, rect.position.x, rect.end.x), 0.0, clampf(target.z, rect.position.y, rect.end.y))
	_slide_left = SLIDE_TIME
	AudioManager.play_stream_at(SoundSynth.make(THUD, "cheese_thud"), global_position + Vector3(0, 0.2, 0), dungeon.effects, 1.4, -2.0)
	AudioManager.play_stream_at(SoundSynth.make(SNIFF, "cheese_sniff"), global_position + Vector3(0, 0.5, 0), dungeon.effects, 1.2, 0.0)
	Fx.puff(dungeon.effects, global_position + Vector3(0, 0.2, 0), "spark", 0.5)


## Eaten up (or the boss is gone): the rats go back to the player.
func _eaten() -> void:
	var me: int = get_instance_id()
	for enemy: Enemy in dungeon.get_enemies():
		if enemy.lure_id == me:
			enemy.lure_id = 0
	Fx.puff(dungeon.effects, global_position + Vector3(0, 0.2, 0), "dust", 0.6)
	queue_free()


## true once it lies on the floor (tests).
func landed() -> bool:
	return _landed

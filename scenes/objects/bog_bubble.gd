class_name BogBubble
extends Node3D
## A Moorblase of the Moormutter (BossBrain attack "bubbles"; values: enemies.json, the boss's
## "bubbles").
##   grow   `grow` seconds: a green bubble swells out of the floor, it blubbers (a rising gurgle
##          from there) and a red disc lies under it: the warning.
##   pop    it bursts (a wet pop) into a poison cloud of `radius` metres.
##   cloud  `cloud` seconds: a player inside loses `damage` half hearts every `tick` seconds
##          (gas: flying does not help). Then the cloud drifts apart.

const GURGLE := {"wave": "sine", "freq": 120, "slide": 1.8, "length": 0.14, "noise": 0.35, "vibrato": 0.5, "repeat": 6, "gap": 0.09, "repeat_pitch": 1.07}
const POP := {"wave": "noise", "freq": 900, "slide": 0.4, "length": 0.18, "noise": 0.8, "rise": 0.01, "fade": 3.0}
const CLOUD_COLOR := Color(0.45, 0.85, 0.25, 0.35)

var boss: Enemy
var player: Player
var dungeon: Dungeon
var _rules: Dictionary = {}
var _age: float = 0.0
var _grow: float = 1.3
var _radius: float = 1.3
var _bubble: MeshInstance3D
var _material: StandardMaterial3D
var _cloud: Array[Node3D] = []
var _popped: bool = false
var _tick_left: float = 0.0


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_grow = float(rules.get("grow", 1.3))
	_radius = float(rules.get("radius", 1.3))


func _ready() -> void:
	_bubble = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	_bubble.mesh = sphere
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(0.4, 0.75, 0.25, 0.55)
	_bubble.material_override = _material
	_bubble.scale = Vector3.ONE * 0.1
	add_child(_bubble)
	Fx.marker(dungeon.effects, global_position, _radius, _grow)
	AudioManager.play_stream_at(SoundSynth.make(GURGLE, "bog_gurgle"), global_position + Vector3(0, 0.3, 0), dungeon.effects, randf_range(0.9, 1.1), 0.0)


func _physics_process(delta: float) -> void:
	_age += delta
	if not _popped:
		var t: float = clampf(_age / _grow, 0.0, 1.0)
		var size: float = lerpf(0.1, 1.4, t) * (1.0 + 0.06 * sin(_age * 18.0))
		_bubble.scale = Vector3(size, size * 0.85, size)
		_bubble.position.y = size * 0.4
		if t >= 1.0:
			_pop()
		return
	var cloud_time: float = float(_rules.get("cloud", 3.5))
	var spent: float = _age - _grow
	for i in _cloud.size():
		var puff: Node3D = _cloud[i]
		puff.position.y = 0.6 + 0.15 * sin(_age * 2.0 + i)
		puff.rotation.y += delta * (0.3 + 0.1 * i)
	if spent >= cloud_time:
		queue_free()
		return
	if spent > cloud_time - 0.6:
		for puff: Node3D in _cloud:
			puff.scale = Vector3.ONE * maxf(0.05, (cloud_time - spent) / 0.6)
	_tick_left -= delta
	if _tick_left <= 0.0 and covers(player.global_position):
		_tick_left = float(_rules.get("tick", 1.0))
		player.take_hit(boss.hit_damage(int(_rules.get("damage", 1))) if is_instance_valid(boss) else 1, "enemy:bog_mother")


## true if `at` (world, height ignored) is inside the cloud.
func covers(at: Vector3) -> bool:
	return _popped and Vector2(at.x - global_position.x, at.z - global_position.z).length() < _radius


func _pop() -> void:
	_popped = true
	_bubble.queue_free()
	AudioManager.play_stream_at(SoundSynth.make(POP, "bog_pop"), global_position + Vector3(0, 0.5, 0), dungeon.effects, randf_range(0.9, 1.1), 2.0)
	Fx.puff(dungeon.effects, global_position + Vector3(0, 0.6, 0), "heal", 1.6)
	# The cloud: a few soft green spots around.
	for i in 5:
		var puff := Node3D.new()
		var glow: MeshInstance3D = Fx.halo(CLOUD_COLOR, _radius * 1.5)
		puff.add_child(glow)
		add_child(puff)
		var angle: float = TAU * i / 5.0
		puff.position = Vector3(cos(angle), 0.6, sin(angle)) * Vector3(_radius * 0.45, 1.0, _radius * 0.45)
		_cloud.append(puff)
	var middle: MeshInstance3D = Fx.halo(CLOUD_COLOR, _radius * 2.0)
	var holder := Node3D.new()
	holder.add_child(middle)
	add_child(holder)
	holder.position.y = 0.8
	_cloud.append(holder)


## true once the bubble burst (tests).
func popped() -> bool:
	return _popped

class_name RatSewers
extends Node3D
## The Rattenkönig's gullys (enemies.json, the boss's "sewers"). `count` iron grates lie in the
## floor of his room. His attack "sewer_dive" (BossBrain):
##   run    he hurries to the nearest grate (at most `run` seconds, then he is just there),
##   down   he dives in with a splash (cannot be hurt), `under` seconds under the floor;
##   squeak `squeak` seconds before he comes up, the grate he picked (never the one he went in)
##          squeaks and rattles, a red disc lies on it,
##   up     he bursts out of it with a splash: a ring of `shots` shots, hurts the player close by.

const SPLASH := {"wave": "noise", "freq": 700, "slide": 0.5, "length": 0.4, "noise": 1.0, "rough": 2, "rise": 0.01, "fade": 2.0}
const SQUEAK := {"wave": "triangle", "freq": 1900, "slide": 1.4, "length": 0.12, "noise": 0.2, "vibrato": 0.7, "repeat": 3, "gap": 0.06, "repeat_pitch": 1.1}
const RATTLE := {"wave": "noise", "freq": 1500, "slide": 1.0, "length": 0.05, "noise": 0.8, "rough": 4, "repeat": 5, "gap": 0.04}
const GRATE_SIZE: float = 1.3

var boss: Enemy
var dungeon: Dungeon
var _rules: Dictionary = {}
var _spots: Array[Vector3] = []
## Dive state: 0 run, 1 under, 2 squeaked, 3 up; time in the step; the grates in and out.
var _step: int = -1
var _time: float = 0.0
var _in: int = 0
var _out: int = 0


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	dungeon = boss.dungeon
	_rules = rules


func _ready() -> void:
	var rect: Rect2 = dungeon.room_rect(1.6)
	var count: int = maxi(2, int(_rules.get("count", 3)))
	for i in count:
		# Spread along the room: left, right and the far middle (more go round).
		var angle: float = PI + TAU * float(i) / float(count)
		var spot := Vector3(rect.get_center().x + cos(angle) * rect.size.x * 0.42, 0.0, rect.get_center().y + sin(angle) * rect.size.y * 0.38)
		_spots.append(spot)
		_build_grate(spot)


func _build_grate(spot: Vector3) -> void:
	var grate := Node3D.new()
	add_child(grate)
	grate.global_position = spot
	var hole := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(GRATE_SIZE, 0.02, GRATE_SIZE)
	hole.mesh = plate
	hole.material_override = RoomBuilder.color_material(Color(0.05, 0.06, 0.05))
	hole.position.y = 0.015
	grate.add_child(hole)
	var iron: Material = RoomBuilder.color_material(Color(0.32, 0.3, 0.28))
	for i in 5:
		var bar := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.08, 0.05, GRATE_SIZE)
		bar.mesh = mesh
		bar.material_override = iron
		bar.position = Vector3(-GRATE_SIZE / 2.0 + GRATE_SIZE * (i + 0.5) / 5.0, 0.03, 0)
		grate.add_child(bar)
	for side: float in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(GRATE_SIZE, 0.06, 0.1)
		rim.mesh = mesh
		rim.material_override = iron
		rim.position = Vector3(0, 0.03, side * GRATE_SIZE / 2.0)
		grate.add_child(rim)


## Where the grates lie.
func spots() -> Array[Vector3]:
	return _spots


## Seconds a whole dive takes at most.
func dive_time() -> float:
	return float(_rules.get("run", 1.2)) + float(_rules.get("under", 1.6)) + 0.4


## The dive starts: he goes for the nearest grate.
func start_dive() -> void:
	_step = 0
	_time = 0.0
	_in = _nearest(boss.global_position)
	boss.cry("attack")


func _nearest(at: Vector3) -> int:
	var best: int = 0
	for i in _spots.size():
		if Vector2(_spots[i].x - at.x, _spots[i].z - at.z).length() < Vector2(_spots[best].x - at.x, _spots[best].z - at.z).length():
			best = i
	return best


## One frame of the dive; returns how he walks. done() tells when it is over.
func dive(delta: float) -> Vector3:
	_time += delta
	match _step:
		0:
			var to_grate: Vector3 = (_spots[_in] - boss.global_position) * Vector3(1, 0, 1)
			if to_grate.length() > 0.3 and _time < float(_rules.get("run", 1.2)):
				return to_grate.normalized() * boss.speed() * 2.5
			boss.move_to(_spots[_in])
			boss.hidden_phase = true
			_splash(_spots[_in])
			_out = (_in + 1 + boss.rng.randi_range(0, _spots.size() - 2)) % _spots.size()
			_step = 1
			_time = 0.0
		1:
			if _time >= float(_rules.get("under", 1.6)) - float(_rules.get("squeak", 0.9)):
				_step = 2
				var at: Vector3 = _spots[_out] + Vector3(0, 0.3, 0)
				AudioManager.play_stream_at(SoundSynth.make(SQUEAK, "sewer_squeak"), at, dungeon.effects, randf_range(0.95, 1.05), 2.0)
				AudioManager.play_stream_at(SoundSynth.make(RATTLE, "sewer_rattle"), at, dungeon.effects, 1.0, -2.0)
				Fx.puff(dungeon.effects, at, "dust", 0.8)
				boss.mark(_spots[_out], GRATE_SIZE * 0.8, float(_rules.get("squeak", 0.9)))
		2:
			if _time >= float(_rules.get("under", 1.6)):
				_step = 3
				boss.move_to(_spots[_out])
				boss.hidden_phase = false
				_splash(_spots[_out])
				boss.shake(0.4)
				var count: int = int(_rules.get("shots", 10)) + (4 if boss.boss_phase() >= 2 else 0)
				for i in count:
					boss.shoot(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count), {"speed": 0.9})
				boss.hurt_player_near(1.3)
	return Vector3.ZERO


## true once he is up again.
func done() -> bool:
	return _step == 3


func _splash(at: Vector3) -> void:
	AudioManager.play_stream_at(SoundSynth.make(SPLASH, "sewer_splash"), at + Vector3(0, 0.3, 0), dungeon.effects, randf_range(0.9, 1.1), 0.0)
	for i in 3:
		Fx.puff(dungeon.effects, at + Vector3(randf_range(-0.4, 0.4), 0.3 + i * 0.25, randf_range(-0.4, 0.4)), "ghost_puff", 0.8)


## The grate he will come out of (tests).
func exit_spot() -> Vector3:
	return _spots[_out]


## The grate he went into (tests).
func entry_spot() -> Vector3:
	return _spots[_in]

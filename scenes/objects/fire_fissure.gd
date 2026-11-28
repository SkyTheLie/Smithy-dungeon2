class_name FireFissure
extends Node3D
## A glowing crack that races over the floor (hoard dragon, BossBrain "lava_fissure"): it starts
## at `from` and runs towards `to`, one piece after another (crackling); a moment after it reached
## the end, fire shoots up along the whole line, one column after another, and hurts the player
## standing on it (once per fissure). Then the crack cools down and is gone. Flying players are safe.
## Lives in Dungeon.effects (world positions). Built in code, no scene.

const STEP: float = 0.9
const RUN_TIME: float = 0.05
## Seconds between the end of the crack and the first flame (the moment to step off).
const WARN: float = 0.75
const ERUPT_GAP: float = 0.035
const FLAME_TIME: float = 0.9
const COOL_TIME: float = 0.8
const REACH: float = 0.75
const FLAME_HEIGHT: float = 2.6
const CRACKLE := {"wave": "noise", "freq": 900, "slide": 0.4, "length": 0.12, "noise": 1.0, "rough": 2, "rise": 0.02, "fade": 3.0}
const ROAR := {"wave": "noise", "freq": 220, "slide": 0.7, "length": 1.0, "noise": 1.0, "rough": 5, "rise": 0.05, "fade": 1.2}

var player: Player
var damage: int = 2
## For Player.take_hit (who made it, for the death summary).
var cause: String = ""
var color: Color = Color(1.0, 0.45, 0.08)

var _points: Array[Vector3] = []
var _pieces: Array[MeshInstance3D] = []
var _flames: Array[Node3D] = []
var _material: StandardMaterial3D
var _time: float = 0.0
var _hit: bool = false
var _roared: bool = false


## A line from `from` to `to` (world, on the floor), at most `length` metres long.
func setup(from: Vector3, to: Vector3, length: float) -> void:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length() < 0.1:
		flat = Vector3.FORWARD
	var dir: Vector3 = flat.normalized()
	var count: int = maxi(2, int(length / STEP))
	_points.clear()
	for i in count:
		_points.append(Vector3(from.x, 0.0, from.z) + dir * STEP * (i + 1))


## Drops the pieces outside `rect` (world x/z) and everything after the first one outside.
func clip(rect: Rect2) -> void:
	var kept: Array[Vector3] = []
	for point: Vector3 in _points:
		if not rect.has_point(Vector2(point.x, point.z)):
			break
		kept.append(point)
	_points = kept


## The pieces of the line (world, on the floor).
func points() -> Array[Vector3]:
	return _points


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = color
	_material.emission_enabled = true
	_material.emission = color
	for i in _points.size():
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.16, 0.02, STEP * 1.05)
		piece.mesh = box
		piece.material_override = _material
		piece.visible = false
		add_child(piece)
		var back: Vector3 = _points[i - 1] if i > 0 else _points[i] - (_points[1] - _points[0])
		piece.global_position = (_points[i] + back) / 2.0 + Vector3(0, 0.03, 0)
		piece.look_at(piece.global_position + (_points[i] - back), Vector3.UP)
		# A little zigzag, like a real crack.
		piece.rotate_y(randf_range(-0.25, 0.25))
		_pieces.append(piece)


func _process(delta: float) -> void:
	_time += delta
	var run_end: float = _points.size() * RUN_TIME
	# 1. The crack runs over the floor.
	for i in _pieces.size():
		if not _pieces[i].visible and _time >= i * RUN_TIME:
			_pieces[i].visible = true
			if i % 3 == 0:
				AudioManager.play_stream_at(SoundSynth.make(CRACKLE, "fissure"), _points[i], self, randf_range(0.8, 1.2), -6.0)
	# Glows brighter the closer the eruption comes.
	var erupt_at: float = run_end + WARN
	if _time < erupt_at:
		var heat: float = clampf(_time / erupt_at, 0.0, 1.0)
		_material.albedo_color = color * (0.5 + heat * 0.8 + 0.2 * sin(_time * 40.0))
		return
	# 2. Fire shoots up along the line.
	if not _roared:
		_roared = true
		AudioManager.play_stream_at(SoundSynth.make(ROAR, "fissure_roar"), _points[_points.size() / 2], self, randf_range(0.9, 1.1), -2.0)
	for i in _points.size():
		if _flames.size() <= i and _time >= erupt_at + i * ERUPT_GAP:
			_flames.append(_flame(_points[i]))
	_burn_player(erupt_at)
	var done_at: float = erupt_at + _points.size() * ERUPT_GAP + FLAME_TIME
	if _time >= done_at:
		var cool: float = clampf((_time - done_at) / COOL_TIME, 0.0, 1.0)
		_material.albedo_color = color.darkened(cool * 0.9)
		for flame: Node3D in _flames:
			flame.scale.y = maxf(0.01, 1.0 - cool * 3.0)
		if cool >= 1.0:
			queue_free()
	else:
		for flame: Node3D in _flames:
			flame.scale = Vector3(1.0 + 0.1 * sin(_time * 30.0 + flame.position.x), 1.0 + 0.12 * sin(_time * 21.0 + flame.position.z), 1.0)


## A column of fire at `at`, with a little light.
func _flame(at: Vector3) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = at
	for i in 3:
		var sprite := Fx.billboard(Fx.ball_texture("fire"), (0.9 - i * 0.2) * 1.4)
		sprite.position.y = 0.4 + i * FLAME_HEIGHT * 0.3
		holder.add_child(sprite)
	if _flames.size() % 3 == 0:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.6
		light.omni_range = 3.5
		light.position.y = 1.0
		holder.add_child(light)
	holder.scale = Vector3(1.0, 0.1, 1.0)
	create_tween().tween_property(holder, "scale:y", 1.0, 0.12)
	return holder


## The flames hurt the player standing on a burning piece (once per fissure).
func _burn_player(erupt_at: float) -> void:
	if _hit or player == null or not is_instance_valid(player) or player.flying():
		return
	for i in _flames.size():
		if _time > erupt_at + i * ERUPT_GAP + FLAME_TIME:
			continue
		var offset := Vector2(player.global_position.x - _points[i].x, player.global_position.z - _points[i].z)
		if offset.length() < REACH:
			_hit = true
			player.take_hit(damage, cause)
			return

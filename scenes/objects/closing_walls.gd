class_name ClosingWalls
extends Node3D
## The Torwächter's closing walls (enemies.json, the boss's "closing_walls"). From phase
## `from_phase` on (the phase of its shield, "orb_guard") four walls of stone stand at the edges
## of the room and slowly move in, `speed` metres per second (a grinding rumble, now and then the
## view shakes), until the room is only `min` metres from the middle to a wall. They block walking
## and shots (Dungeon.squeeze makes room_rect smaller; everyone is kept inside).
## Once the walls stand at their end, touching one hurts (`damage`) and pushes back (`push`).
## When the player bats the boss's orb back at him (ReturnOrb, BossBrain.orb_struck), the walls
## slide back to the edges in `back` seconds (a loud rumble) and wait `pause` seconds before
## they move in again. When the boss dies they sink into the floor.

const RUMBLE := {"wave": "noise", "freq": 120, "slide": 0.9, "length": 0.6, "noise": 1.0, "rough": 6, "rise": 0.2, "fade": 1.2}
const THICK: float = 0.6

var boss: Enemy
var player: Player
var dungeon: Dungeon
var _rules: Dictionary = {}
## The room at the start (world x/z, inner rect without squeeze).
var _base: Rect2
var _cell: Vector2i
var _walls: Array[Node3D] = []
var _squeeze: float = 0.0
var _max: float = 0.0
## Seconds left of sliding back / of waiting before moving in again.
var _back_left: float = 0.0
var _back_from: float = 0.0
var _pause_left: float = 0.0
var _rumble_wait: float = 0.0
var _hurt_wait: float = 0.0
var _gone: bool = false


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules


func _ready() -> void:
	_cell = dungeon.current_cell
	_base = dungeon.rect_of(_cell, 0.0)
	_max = maxf(0.0, minf(_base.size.x, _base.size.y) * 0.5 - float(_rules.get("min", 2.4)))
	var material: Material = RoomBuilder.color_material(Color(0.32, 0.28, 0.3))
	var wall_texture: String = String(dungeon.floor_data.get("wall_texture", ""))
	if ResourceLoader.exists(wall_texture):
		material = RoomBuilder.tiled_material(wall_texture, Vector3(2, 3, 2), Color(0.85, 0.75, 0.75))
	var height: float = RoomBuilder.WALL_H
	# x walls (left/right) span the depth, z walls (front/back) the width; long enough to overlap.
	var sizes: Array[Vector3] = [
		Vector3(THICK, height, _base.size.y + THICK * 2.0), Vector3(THICK, height, _base.size.y + THICK * 2.0),
		Vector3(_base.size.x + THICK * 2.0, height, THICK), Vector3(_base.size.x + THICK * 2.0, height, THICK)]
	for i in 4:
		var holder := Node3D.new()
		add_child(holder)
		Fx.smooth(holder)
		RoomBuilder.box(holder, sizes[i], Vector3(0, height / 2.0, 0), material, RoomBuilder.LAYER_WORLD)
		# A row of iron spikes on its inner face.
		var spikes: Material = RoomBuilder.color_material(Color(0.55, 0.5, 0.48))
		var along: float = sizes[i].z if i < 2 else sizes[i].x
		for k in int(along / 1.2):
			var spike := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.1
			cone.height = 0.35
			spike.mesh = cone
			spike.material_override = spikes
			var t: float = -along / 2.0 + 0.6 + k * 1.2
			var inward: Vector3 = _inward(i)
			spike.position = Vector3(t if i >= 2 else 0.0, 1.2, t if i < 2 else 0.0) + inward * (THICK / 2.0 + 0.15)
			spike.rotation = Vector3(0, 0, -PI / 2.0) if i < 2 else Vector3(PI / 2.0, 0, 0)
			if inward.x < 0.0 or inward.z < 0.0:
				spike.rotation = -spike.rotation
			holder.add_child(spike)
		_walls.append(holder)
	_place()
	AudioManager.play_stream_at(SoundSynth.make(RUMBLE, "walls_rumble"), boss.aim_point(), dungeon.effects, 0.7, 2.0)
	boss.shake(0.5)
	dungeon.message.emit("Die Wände rücken näher! Schlag die Kugel zurück!")


## Direction from wall `i` into the room (0 left, 1 right, 2 front, 3 back).
func _inward(i: int) -> Vector3:
	match i:
		0:
			return Vector3.RIGHT
		1:
			return Vector3.LEFT
		2:
			return Vector3.BACK
	return Vector3.FORWARD


func _place() -> void:
	var center := Vector3(_base.get_center().x, 0.0, _base.get_center().y)
	var half_x: float = _base.size.x / 2.0 - _squeeze + THICK / 2.0
	var half_z: float = _base.size.y / 2.0 - _squeeze + THICK / 2.0
	var spots: Array[Vector3] = [center + Vector3(-half_x, 0, 0), center + Vector3(half_x, 0, 0), center + Vector3(0, 0, -half_z), center + Vector3(0, 0, half_z)]
	for i in _walls.size():
		_walls[i].global_position = spots[i]
	dungeon.squeeze = _squeeze


func _physics_process(delta: float) -> void:
	if _gone:
		return
	if boss == null or not is_instance_valid(boss) or not boss.alive or dungeon.current_cell != _cell:
		_sink()
		return
	if _back_left > 0.0:
		_back_left -= delta
		_squeeze = _back_from * maxf(0.0, _back_left) / maxf(0.01, float(_rules.get("back", 1.2)))
	elif _pause_left > 0.0:
		_pause_left -= delta
	elif _squeeze < _max:
		_squeeze = minf(_max, _squeeze + float(_rules.get("speed", 0.18)) * delta)
		_rumble_wait -= delta
		if _rumble_wait <= 0.0:
			_rumble_wait = 1.4
			AudioManager.play_stream_at(SoundSynth.make(RUMBLE, "walls_rumble"), _nearest_wall(), dungeon.effects, randf_range(0.6, 0.75), -4.0)
			player.shake(0.1)
	_place()
	_keep_inside(delta)


## Everyone stays between the walls; at their end the walls hurt on touch.
func _keep_inside(delta: float) -> void:
	_hurt_wait = maxf(0.0, _hurt_wait - delta)
	var inner: Rect2 = dungeon.rect_of(_cell, _squeeze + Player.RADIUS)
	var at: Vector3 = player.global_position
	var kept := Vector3(clampf(at.x, inner.position.x, inner.end.x), at.y, clampf(at.z, inner.position.y, inner.end.y))
	if kept != at:
		player.global_position = kept
	# How close the player stands to the nearest wall.
	var edge: float = minf(minf(kept.x - inner.position.x, inner.end.x - kept.x), minf(kept.z - inner.position.y, inner.end.y - kept.z))
	var touching: bool = edge < 0.1
	if touching and _squeeze >= _max - 0.01 and _hurt_wait <= 0.0:
		_hurt_wait = 1.0
		player.take_hit(boss.hit_damage(int(_rules.get("damage", 1))), "enemy:" + boss.id)
		var middle := Vector3(_base.get_center().x, 0.0, _base.get_center().y)
		player.knock((middle - player.global_position).normalized() * float(_rules.get("push", 6.0)))
	for enemy: Enemy in dungeon.get_enemies():
		var room: Rect2 = dungeon.rect_of(_cell, _squeeze + enemy.radius)
		var spot: Vector3 = enemy.global_position
		var inside := Vector3(clampf(spot.x, room.position.x, room.end.x), spot.y, clampf(spot.z, room.position.y, room.end.y))
		if inside != spot:
			enemy.global_position = inside


func _nearest_wall() -> Vector3:
	var best: Vector3 = _walls[0].global_position
	for wall: Node3D in _walls:
		if wall.global_position.distance_to(player.global_position) < best.distance_to(player.global_position):
			best = wall.global_position
	return best + Vector3(0, 1.5, 0)


## The orb hit the boss: the walls slide back out and wait.
func push_back() -> void:
	if _gone or _squeeze <= 0.01:
		_pause_left = float(_rules.get("pause", 4.0))
		return
	_back_from = _squeeze
	_back_left = float(_rules.get("back", 1.2))
	_pause_left = float(_rules.get("pause", 4.0))
	AudioManager.play_stream_at(SoundSynth.make(RUMBLE, "walls_rumble"), boss.aim_point(), dungeon.effects, 0.9, 4.0)
	player.shake(0.4)


## The boss is gone: the walls sink into the floor, the room is whole again.
func _sink() -> void:
	_gone = true
	dungeon.squeeze = 0.0
	for wall: Node3D in _walls:
		var tween := wall.create_tween()
		tween.tween_property(wall, "position:y", -RoomBuilder.WALL_H - 0.2, 1.2)
	AudioManager.play_stream_at(SoundSynth.make(RUMBLE, "walls_rumble"), player.global_position + Vector3(0, 1.0, 0), dungeon.effects, 0.6, 0.0)
	get_tree().create_timer(1.3, false).timeout.connect(queue_free)


## Metres the walls moved in (tests).
func squeeze() -> float:
	return _squeeze


## How far they go at most (tests).
func max_squeeze() -> float:
	return _max

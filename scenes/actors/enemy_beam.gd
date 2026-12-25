class_name EnemyBeam
extends Node3D
## A laser of an enemy (Enemy.fire_beam): first a thin see-through line for `aim_time` seconds
## (the warning: this is where it will fire), then a thick bright beam for `fire_time` seconds that
## hurts the player (`damage` half hearts, the usual invulnerable time after a hit counts) while
## they stand in it. It starts at the enemy (and follows it) and ends at the first wall or rock.
## `sweep` (radians per second, + = turning left): the beam turns while it fires.
## fire_time 0 = only the warning line (a boss drawing its bow shows where it aims).
## Ends by itself; also when the enemy dies. Built in code, no scene.

const HEIGHT: float = 0.9
const MAX_LENGTH: float = 30.0
const AIM_WIDTH: float = 0.05

var source: Enemy
var player: Player
var direction: Vector3 = Vector3.FORWARD
var aim_time: float = 0.8
var fire_time: float = 0.6
var sweep: float = 0.0
var width: float = 0.5
var damage: int = 1
var color: Color = Color(1.0, 0.25, 0.2)
## true while the aim line follows the player (a drawn bow); it stops when the beam fires.
var track: bool = false
## A stream of fire instead of a bright bar (the hoard dragon): flames pour out of the mouth
## (Enemy.mouth_point) down along the beam, wider the farther they fly; a light runs along.
var flames: bool = false
var _flame_wait: float = 0.0
var _flame_light: OmniLight3D

var _time: float = 0.0
var _mesh: MeshInstance3D
var _box: BoxMesh
var _material: StandardMaterial3D
var _from: Vector3 = Vector3.ZERO
var _length: float = 1.0
var _fired: bool = false
## While firing: a wide see-through mantle around the white-hot core, sparks where it ends.
var _mantle: MeshInstance3D
var _mantle_box: BoxMesh
var _mantle_material: StandardMaterial3D
var _end_light: OmniLight3D
var _impact_wait: float = 0.0


func _ready() -> void:
	_box = BoxMesh.new()
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _box
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = Color(color.r, color.g, color.b, 0.35)
	_mesh.material_override = _material
	add_child(_mesh)
	direction = Vector3(direction.x, 0.0, direction.z).normalized()
	if direction.length() < 0.01:
		direction = Vector3.FORWARD
	_update_shape()


func firing() -> bool:
	return _time >= aim_time


func _physics_process(delta: float) -> void:
	_time += delta
	if source == null or not is_instance_valid(source) or not source.alive or _time >= aim_time + fire_time:
		queue_free()
		return
	if track and not firing() and player:
		var to_player: Vector3 = (player.global_position - source.global_position) * Vector3(1, 0, 1)
		if to_player.length() > 0.1:
			direction = to_player.normalized()
	if firing():
		if not _fired:
			_fired = true
			if is_instance_valid(source):
				source.sound("enemy_shoot", 0.55)
			else:
				AudioManager.play_sound("enemy_shoot", 0.55)
		if sweep != 0.0:
			direction = direction.rotated(Vector3.UP, sweep * delta)
	_update_shape()
	if firing():
		if flames:
			_pour_flames(delta)
		else:
			_burn_end(delta)
	if firing() and player and _touches(player.global_position, player.hit_radius()):
		player.take_hit(damage, "enemy:" + source.id)


## Lays the box from the enemy to the first wall / rock: thin and faint while aiming, thick and
## bright (flickering a little) while firing.
func _update_shape() -> void:
	_from = Vector3(source.global_position.x, HEIGHT, source.global_position.z)
	var start: Vector3 = _from + direction * source.radius
	var query := PhysicsRayQueryParameters3D.create(start, start + direction * MAX_LENGTH, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	_length = maxf(0.2, (Vector3(hit["position"]).distance_to(_from) if not hit.is_empty() else MAX_LENGTH))
	var thickness: float = AIM_WIDTH
	if firing():
		# It opens in a tenth of a second and gets thin again at the end; it hurts as wide as `width`.
		var open: float = clampf((_time - aim_time) / 0.1, 0.2, 1.0) * clampf((aim_time + fire_time - _time) / 0.12, 0.2, 1.0)
		thickness = width * (0.85 + 0.15 * sin(_time * 60.0))
		if flames:
			# Only a faint hot core: the flames are the picture.
			_material.albedo_color = Color(1.0, 0.75, 0.3, 0.12)
		else:
			_show_mantle(width * open * (0.95 + 0.12 * sin(_time * 47.0)))
			thickness *= 0.42 * open
			_material.albedo_color = Color(color.lerp(Color.WHITE, 0.8), 0.95)
	else:
		# The warning line blinks faster just before it fires.
		var speed: float = 10.0 if aim_time - _time > 0.3 else 30.0
		_material.albedo_color = Color(color.r, color.g, color.b, 0.25 + 0.2 * absf(sin(_time * speed)))
	_box.size = Vector3(thickness, thickness, _length)
	global_position = _from + direction * _length / 2.0
	global_basis = Basis.looking_at(direction, Vector3.UP)


func _show_mantle(thickness: float) -> void:
	if _mantle == null:
		_mantle_box = BoxMesh.new()
		_mantle_material = StandardMaterial3D.new()
		_mantle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mantle_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mantle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mantle_material.albedo_color = Color(color, 0.55)
		_mantle = MeshInstance3D.new()
		_mantle.mesh = _mantle_box
		_mantle.material_override = _mantle_material
		_mantle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mantle)
		_end_light = OmniLight3D.new()
		_end_light.light_color = color
		_end_light.omni_range = 5.0
		add_child(_end_light)
	_mantle_box.size = Vector3(thickness, thickness, _length)
	_end_light.light_energy = 2.0 + 0.7 * sin(_time * 53.0)


## Where the beam meets the wall it burns: the hit of the enemy's element, again and again.
func _burn_end(delta: float) -> void:
	if _end_light:
		_end_light.position = Vector3(0, 0, -maxf(0.0, _length / 2.0 - 0.4))
	_impact_wait -= delta
	var parent := get_parent() as Node3D
	if _impact_wait > 0.0 or parent == null:
		return
	_impact_wait = 0.09
	var at: Vector3 = _from + direction * maxf(0.2, _length - 0.15) + Vector3(randf_range(-0.1, 0.1), randf_range(-0.15, 0.15), randf_range(-0.1, 0.1))
	Vfx.play(parent, String(Vfx.element(source.look.element).get("hit", "impact")), at, width * randf_range(1.5, 2.2))


## Flames pour out of the mouth and along the beam: from the mouth down to beam height in the
## first metres, wider and more spread out the farther they get; a light runs over the floor.
func _pour_flames(delta: float) -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	if _flame_light == null:
		_flame_light = OmniLight3D.new()
		_flame_light.light_color = Color(1.0, 0.5, 0.15)
		_flame_light.light_energy = 2.5
		_flame_light.omni_range = 6.0
		parent.add_child(_flame_light)
	var mouth: Vector3 = source.mouth_point() if source.has_method("mouth_point") else _from
	_flame_light.global_position = _from + direction * minf(_length, 4.0) + Vector3(0, 0.6, 0)
	_flame_light.light_energy = 2.5 + 0.8 * sin(_time * 40.0)
	_flame_wait -= delta
	if _flame_wait > 0.0:
		return
	_flame_wait = 0.025
	var side: Vector3 = direction.cross(Vector3.UP).normalized()
	for i in 4:
		var along: float = randf() * _length
		var drop: float = clampf(along / 3.5, 0.0, 1.0)
		var at: Vector3 = (mouth + direction * along).lerp(_from + direction * along, drop)
		at += side * randf_range(-1.0, 1.0) * width * 0.35 * drop
		at.y += randf_range(-0.15, 0.25)
		Fx.puff(parent, at, "fire", lerpf(0.3, 0.8, clampf(along / 6.0, 0.0, 1.0)) * randf_range(0.8, 1.2))


func _exit_tree() -> void:
	if _flame_light and is_instance_valid(_flame_light):
		_flame_light.queue_free()


## true if a body at `at` (radius `body`) stands in the beam.
func _touches(at: Vector3, body: float) -> bool:
	var flat_from := Vector3(_from.x, 0.0, _from.z)
	var flat_to: Vector3 = flat_from + direction * _length
	var point := Vector3(at.x, 0.0, at.z)
	var closest: Vector3 = Geometry3D.get_closest_point_to_segment(point, flat_from, flat_to)
	return closest.distance_to(point) < width / 2.0 + body

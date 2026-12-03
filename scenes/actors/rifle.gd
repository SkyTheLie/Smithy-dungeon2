class_name Rifle
extends Node3D
## The AK-47 (admin only, ShotStats.MODE_RIFLE): shoots like in Counter-Strike 2. Weapon hands
## every frame over to update() while the item is there; all numbers come from
## data/items.json ak47.rifle, no other shooting value counts.
##   - hold the left mouse button: `rpm` shots per minute, `magazine` bullets, then empty
##   - R (or firing when empty): reload in `reload_time` seconds (the HUD's charge bar shows it)
##   - every bullet is a straight line (hitscan): the first enemy, wall or rock on it is hit;
##     the top part of an enemy is its head (Enemy.ray_hit): head_mult times the damage
##   - where the bullet goes: the crosshair + the recoil pattern (`recoil`, bullet by bullet;
##     the camera kicks up by view_punch of it, pull the mouse down against it) + a random
##     inaccuracy: small when standing still or slower than accurate_part of the top speed,
##     big while running or in the air, a bit more after every shot (fades in recovery_time)
## Every action has its own sound (SoundSynth voices in `sounds`).

signal ammo_changed(ammo: int, magazine: int)
signal reload_changed(amount: float)

## Where the gun sits in front of the camera (lower right, the barrel pointing in).
const GUN_POSITION := Vector3(0.24, -0.2, -0.42)
const GUN_TURN: float = -1.05
const GUN_WIDTH: float = 0.55
const TRACER_TIME: float = 0.05
const TRACER_COUNT: int = 4
const PUNCH_SPEED: float = 18.0

var player: Player
var run: RunState
var dungeon: Dungeon
## Bullets in the magazine (-1 = not set up yet: full at the start).
var ammo: int = -1
## Random numbers for the spread (tests give it a seed).
var rng := RandomNumberGenerator.new()

var _rules: Dictionary = {}
var _cooldown: float = 0.0
var _reload_left: float = 0.0
## Inaccuracy from shooting (thousandths of a radian), fades out.
var _fire_penalty: float = 0.0
## How far into the recoil pattern the next bullet is (counts back down after a pause).
var _recoil_index: float = 0.0
var _since_shot: float = 99.0
## Reload sounds still to come: [part of the reload time, sound id].
var _cues: Array = []
var _sounds: Dictionary[String, AudioStreamWAV] = {}
var _gun: Sprite3D
var _kick: float = 0.0
var _tracers: Array[MeshInstance3D] = []
var _tracer_left: Array[float] = []
var _next_tracer: int = 0
var _punch: Vector2 = Vector2.ZERO
var _was_holding: bool = false


func setup(the_player: Player, run_state: RunState, the_dungeon: Dungeon) -> void:
	player = the_player
	run = run_state
	dungeon = the_dungeon
	rng.randomize()
	_gun = Sprite3D.new()
	_gun.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_gun.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_gun.shaded = false
	_gun.no_depth_test = true
	_gun.render_priority = 10
	_gun.flip_h = true
	_gun.visible = false
	player.camera.add_child(_gun)
	for i in TRACER_COUNT:
		var tracer := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		tracer.mesh = box
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.85, 0.45)
		tracer.material_override = material
		tracer.top_level = true
		tracer.visible = false
		tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tracer)
		_tracers.append(tracer)
		_tracer_left.append(0.0)


## Rifle mode is on (the stats have the rules) or off: shows / hides the gun, fills the magazine
## the first time. Called by Weapon when the mode changes.
func set_active(on: bool) -> void:
	if not on:
		_gun.visible = false
		_reload_left = 0.0
		_cues.clear()
		_punch = Vector2.ZERO
		player.set_view_punch(Vector2.ZERO)
		reload_changed.emit(0.0)
		ammo_changed.emit(-1, 0)
		return
	_rules = run.stats.rifle
	_build_sounds()
	var picture: String = String(_item_data().get("hand", _item_data().get("icon", "")))
	if ResourceLoader.exists(picture):
		_gun.texture = load(picture) as Texture2D
		_gun.pixel_size = GUN_WIDTH / float(maxi(1, _gun.texture.get_width()))
	_gun.position = GUN_POSITION
	_gun.rotation = Vector3(0.0, GUN_TURN, 0.0)
	_gun.visible = true
	if ammo < 0:
		ammo = magazine()
	ammo_changed.emit(ammo, magazine())


func magazine() -> int:
	return maxi(1, int(_rules.get("magazine", 30)))


func is_reloading() -> bool:
	return _reload_left > 0.0


## Seconds between two shots (60 / rpm).
func cycle_time() -> float:
	return 60.0 / maxf(1.0, float(_rules.get("rpm", 650.0)))


## One frame of the rifle: `holding` = left mouse button held.
func update(delta: float, holding: bool) -> void:
	var aim: Dictionary = _rules.get("aim", {})
	var recovery: float = float(aim.get("recovery_time_crouch" if player.is_crouching() else "recovery_time", 0.43))
	# Shooting inaccuracy fades to a tenth in recovery_time seconds (as in CS).
	_fire_penalty *= exp(-delta * log(10.0) / maxf(0.05, recovery))
	_since_shot += delta
	if _since_shot > float(_rules.get("recoil_reset", 0.12)):
		_recoil_index = maxf(0.0, _recoil_index - float(_rules.get("recoil_recover", 40.0)) * delta)
	_update_reload(delta)
	if player.controls_enabled and Input.is_action_just_pressed(Controls.RELOAD):
		start_reload()
	_cooldown -= delta
	if holding and _cooldown <= 0.0 and not is_reloading():
		if ammo > 0:
			shoot()
			# Kept in step with the rpm also when frames come unevenly.
			_cooldown = maxf(_cooldown, -delta) + cycle_time()
		elif not _was_holding:
			_play("empty")
			start_reload()
	if not holding:
		_cooldown = maxf(_cooldown, 0.0)
	_was_holding = holding
	_update_punch(delta)
	_update_effects(delta)


## R: reloads unless full or already reloading. true if it started.
func start_reload() -> bool:
	if is_reloading() or ammo >= magazine():
		return false
	_reload_left = float(_rules.get("reload_time", 1.8))
	_cues = (_rules.get("reload_sounds", []) as Array).duplicate()
	_update_reload(0.0)
	return true


func _update_reload(delta: float) -> void:
	if _reload_left <= 0.0:
		return
	_reload_left = maxf(0.0, _reload_left - delta)
	var total: float = maxf(0.01, float(_rules.get("reload_time", 1.8)))
	var done: float = 1.0 - _reload_left / total
	while not _cues.is_empty() and done >= float((_cues[0] as Array)[0]):
		_play(String((_cues.pop_front() as Array)[1]))
	reload_changed.emit(done if _reload_left > 0.0 else 0.0)
	# The gun drops down while the magazine is changed.
	_gun.position = GUN_POSITION + Vector3(0, -0.12 * sin(done * PI), 0)
	if _reload_left <= 0.0:
		ammo = magazine()
		ammo_changed.emit(ammo, magazine())


## The inaccuracy now in thousandths of a radian (without the fixed spread): standing (or
## crouching), plus running (from accurate_part of the top speed on, full at full_part), plus
## being in the air, plus what the last shots left.
func inaccuracy() -> float:
	var aim: Dictionary = _rules.get("aim", {})
	var move: Dictionary = _rules.get("move", {})
	var result: float = float(aim.get("crouch" if player.is_crouching() else "stand", 4.81))
	if player.is_airborne():
		result += float(aim.get("jump", 140.0))
	else:
		var top: float = float(move.get("max_speed", 215.0)) * float(move.get("unit", 0.0254))
		var low: float = top * float(aim.get("accurate_part", 0.34))
		var high: float = top * float(aim.get("full_part", 0.95))
		var part: float = clampf((player.flat_speed() - low) / maxf(0.01, high - low), 0.0, 1.0)
		result += part * float(aim.get("move", 175.0))
	return result + _fire_penalty


## The recoil pattern at `index` (may be between two bullets), degrees [right, up].
func recoil_at(index: float) -> Vector2:
	var pattern: Array = _rules.get("recoil", [])
	if pattern.is_empty():
		return Vector2.ZERO
	var i: int = clampi(floori(index), 0, pattern.size() - 1)
	var j: int = mini(i + 1, pattern.size() - 1)
	var a := Vector2(float(pattern[i][0]), float(pattern[i][1]))
	var b := Vector2(float(pattern[j][0]), float(pattern[j][1]))
	return a.lerp(b, clampf(index - floorf(index), 0.0, 1.0))


## Fires one bullet now (no checks for cooldown; tests call it too). Returns what it hit:
## {"enemy", "head", "damage", "point"} or {"point"} for a wall / nothing.
func shoot() -> Dictionary:
	if ammo <= 0:
		return {}
	ammo -= 1
	var aim: Dictionary = _rules.get("aim", {})
	var direction: Vector3 = _bullet_direction(player.aim_direction(), recoil_at(_recoil_index), inaccuracy(), float(aim.get("spread", 0.6)))
	_fire_penalty += float(aim.get("fire", 7.8))
	_recoil_index = minf(_recoil_index + 1.0, float((_rules.get("recoil", [[0, 0]]) as Array).size() - 1))
	_since_shot = 0.0
	_kick = 1.0
	var result: Dictionary = _trace(player.camera.global_position, direction)
	_play("shot")
	_play("shot_body")
	var muzzle: Vector3 = _gun.global_position + player.aim_direction() * 0.25
	Fx.flash(dungeon.effects, muzzle, Color(1.0, 0.75, 0.35), 2.5, 4.0, 0.06)
	_show_tracer(muzzle, Vector3(result["point"]))
	ammo_changed.emit(ammo, magazine())
	return result


## The crosshair direction turned by the recoil (degrees right/up), then pushed off by a random
## amount up to `inaccuracy` + `spread` (thousandths of a radian) in a random direction.
func _bullet_direction(aim_dir: Vector3, recoil: Vector2, inaccurate: float, spread: float) -> Vector3:
	var right: Vector3 = aim_dir.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.5:
		right = player.global_basis.x
	var direction: Vector3 = aim_dir.rotated(Vector3.UP, -deg_to_rad(recoil.x))
	direction = direction.rotated(right, deg_to_rad(recoil.y))
	for amount: float in [inaccurate, spread]:
		var angle: float = rng.randf() * TAU
		var size: float = rng.randf() * amount * 0.001
		var side: Vector3 = direction.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.5:
			side = right
		var up: Vector3 = side.cross(direction).normalized()
		direction = (direction + (side * cos(angle) + up * sin(angle)) * tan(size)).normalized()
	return direction


## The bullet's straight line: the nearest enemy before the first wall / rock / crate.
func _trace(from: Vector3, direction: Vector3) -> Dictionary:
	var reach: float = float(_rules.get("range", 60.0))
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var wall: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	var wall_distance: float = from.distance_to(Vector3(wall["position"])) if not wall.is_empty() else reach
	var best: Enemy = null
	var best_hit: Dictionary = {}
	for enemy: Enemy in dungeon.get_enemies():
		var hit: Dictionary = enemy.ray_hit(from, direction, wall_distance, float(_rules.get("head_part", 0.3)), float(_rules.get("head_width", 0.75)))
		if not hit.is_empty() and (best == null or float(hit["distance"]) < float(best_hit["distance"])):
			best = enemy
			best_hit = hit
	# A boss chain holding the player (BossChain), nearer than any enemy: the bullet hits it.
	var chain_distance: float = BossChain.ray_distance(player.get_tree(), from, direction, wall_distance)
	if chain_distance >= 0.0 and (best == null or chain_distance < float(best_hit["distance"])):
		BossChain.hit_segment(player.get_tree(), from, from + direction * (chain_distance + 0.3), 0.05, float(_rules.get("damage", 1.0)))
		return {"point": from + direction * chain_distance}
	if best != null:
		return _hit_enemy(best, best_hit, direction)
	var end: Vector3 = from + direction * wall_distance
	if not wall.is_empty():
		var collider: Object = wall.get("collider")
		if collider is BreakableProp:
			dungeon.break_prop(collider as BreakableProp)
		Fx.puff(dungeon.effects, end - direction * 0.05, "spark", 0.18)
	return {"point": end}


func _hit_enemy(enemy: Enemy, hit: Dictionary, direction: Vector3) -> Dictionary:
	var point: Vector3 = hit["point"]
	var head: bool = bool(hit["head"])
	if enemy.reflecting:
		Fx.puff(dungeon.effects, point, "spark", 0.3)
		return {"enemy": enemy, "head": head, "damage": 0.0, "point": point}
	# A little less damage far away (falloff per 10 m), times head_mult for the head.
	var amount: float = float(_rules.get("damage", 1.0)) * pow(float(_rules.get("falloff", 0.98)), float(hit["distance"]) / 10.0)
	if head:
		amount *= float(_rules.get("head_mult", 3.0))
		_play("headshot")
		Fx.puff(dungeon.effects, point, "fire", 0.35)
	else:
		Fx.puff(dungeon.effects, point, "spark", 0.22)
	enemy.take_damage(amount, direction * float(_rules.get("knockback", 0.6)), false)
	return {"enemy": enemy, "head": head, "damage": amount, "point": point}


## The camera kicks up with the recoil pattern (view_punch of it) and comes back down.
func _update_punch(delta: float) -> void:
	var target: Vector2 = recoil_at(maxf(0.0, _recoil_index - 1.0)) * float(_rules.get("view_punch", 0.5))
	if _since_shot > float(_rules.get("recoil_reset", 0.12)) and _recoil_index <= 0.0:
		target = Vector2.ZERO
	_punch = _punch.lerp(target, clampf(PUNCH_SPEED * delta, 0.0, 1.0))
	player.set_view_punch(Vector2(deg_to_rad(_punch.x), deg_to_rad(_punch.y)))


func _update_effects(delta: float) -> void:
	_kick = maxf(0.0, _kick - delta * 12.0)
	if not is_reloading():
		_gun.position = GUN_POSITION + Vector3(0, 0, 0.05 * _kick)
	for i in _tracers.size():
		if _tracer_left[i] > 0.0:
			_tracer_left[i] -= delta
			_tracers[i].visible = _tracer_left[i] > 0.0


## A thin bright line along the bullet for a moment (the tracers are kept and reused).
func _show_tracer(from: Vector3, to: Vector3) -> void:
	var length: float = from.distance_to(to)
	if length < 0.3:
		return
	var tracer: MeshInstance3D = _tracers[_next_tracer]
	_tracer_left[_next_tracer] = TRACER_TIME
	_next_tracer = (_next_tracer + 1) % _tracers.size()
	var z_axis: Vector3 = (to - from) / length
	var up: Vector3 = Vector3.FORWARD if absf(z_axis.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var x_axis: Vector3 = up.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	tracer.global_transform = Transform3D(Basis(x_axis * 0.015, y_axis * 0.015, z_axis * length), (from + to) / 2.0)
	tracer.visible = true


func _item_data() -> Dictionary:
	for id: String in run.items:
		var data: Dictionary = Content.item(id)
		if String(data.get("mode", "")) == ShotStats.MODE_RIFLE:
			return data
	return {}


## Builds every sound of the rifle once (SoundSynth keeps them).
func _build_sounds() -> void:
	_sounds.clear()
	var voices: Dictionary = _rules.get("sounds", {})
	for id: String in voices:
		_sounds[id] = SoundSynth.make(voices[id], id)


## Plays sound `id` of the rifle (2D: it is the player's own gun), at its "volume".
func _play(id: String) -> void:
	if not _sounds.has(id):
		return
	var voice: Dictionary = (_rules.get("sounds", {}) as Dictionary).get(id, {})
	AudioManager.play_stream(_sounds[id], randf_range(0.96, 1.04), float(voice.get("volume", 0.0)))


## Jump and landing sounds (the player calls them).
func play_move_sound(id: String) -> void:
	_play(id)

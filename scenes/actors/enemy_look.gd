class_name EnemyLook
extends RefCounted
## How an enemy moves its picture (Enemy.look), only for the eye, no rules:
##   strike()       the attack picture: leans back and glows at the edge while it winds up, snaps
##                  forward at the blow, swings back. Effects by its "element" (data/effects.json).
##   materialise()  grows out of the floor when it arrives
##   squash()       lands heavily: flat for a moment, dust and the slam of its element
##   hurt()         jerks back at a hit
## Besides: a small bob at every step, dust behind a rush, the picture of a burn, poison … on it,
## and a puff when it vanishes or comes back.

const SNAP: float = 0.1
const RETURN: float = 0.32
const BACK_LEAN: float = 0.17
const FORWARD_LEAN: float = 0.24
const RECOIL_TIME: float = 0.14
const SQUASH_TIME: float = 0.28
const STEP_BOB: float = 0.035
const DUST_EVERY: float = 0.08
## From this many times its walking speed on it kicks up dust.
const RUSH_FACTOR: float = 2.4
## Attacks under the floor or out of the room: it is gone completely, dirt flies.
const DIRT_ATTACKS: Array[String] = ["burrow", "worm_dive", "acid_spit", "sewer_dive"]
const GONE_ATTACKS: Array[String] = ["bat_swarm"]

var enemy: Enemy
var element: String = "physical"
var color: Color = Color.WHITE

var _sprite: Sprite3D
var _material: ShaderMaterial
var _attack_sheet: Texture2D
var _posing: bool = false
var _time: float = 0.0
var _windup: float = 0.0
var _hold: float = 0.0
var _attack: String = ""
## A big picture with its own attack sheet (dragons) loops it and hardly bends.
var _big: bool = false
var _released: bool = false
var _charge: Sprite3D
var _aura: Sprite3D
var _aura_id: String = ""
var _recoil: float = 0.0
var _squash: float = 0.0
var _dust: float = 0.0
var _appear_left: float = 0.0
var _appear_time: float = 1.0
var _was_gone: bool = false
var _outline: Color = Color(0, 0, 0, 0)


func _init(the_enemy: Enemy) -> void:
	enemy = the_enemy
	element = String(enemy.data.get("element", "physical"))
	color = Vfx.element_color(element)


func set_up(sprite: Sprite3D, material: ShaderMaterial, attack_sheet: Texture2D) -> void:
	_sprite = sprite
	_material = material
	_attack_sheet = attack_sheet
	_big = enemy.data.has("frame")
	_material.set_shader_parameter("appear_color", Vector3(color.r, color.g, color.b))


# --- attacks ----------------------------------------------------------------------------

## The attack picture: `windup` seconds until the blow, then `hold` seconds in it. `attack`: the
## boss attack it belongs to (its own sheet, its effect).
func strike(windup: float, hold: float = 0.0, attack: String = "", sheet: Texture2D = null) -> void:
	if _sprite == null or not enemy.alive:
		return
	_posing = true
	_time = 0.0
	_windup = maxf(0.0, windup)
	_hold = maxf(0.0, hold)
	_attack = attack
	_released = false
	var picture: Texture2D = sheet if sheet != null else _attack_sheet
	if picture != null and not _big:
		enemy.set_sheet(picture)
	_drop_charge()
	if _windup > 0.25:
		_charge = _loop("charge", Vector3(0, enemy.height * 0.3, 0), _pixel_height(String(Vfx.element(element).get("charge", ""))))
	if _windup <= 0.0:
		_release()


func posing() -> bool:
	return _posing


## Leaning back for a blow right now (the bright edge shows it).
func winding_up() -> bool:
	return _posing and not _released and _windup > 0.15


## Which boss attack the picture shows right now ("" = none).
func attack() -> String:
	return _attack if _posing else ""


## Back to walking at once (the attack was broken off).
func stop() -> void:
	if not _posing:
		return
	_posing = false
	_attack = ""
	_drop_charge()
	enemy.back_to_walk()


## The blow itself: the charge goes out, the effect of the attack shows.
func _release() -> void:
	_released = true
	_drop_charge()
	var look: Dictionary = Vfx.attack(_attack)
	var id: String = String(look.get("effect", ""))
	if id.is_empty() or enemy.hidden_phase or enemy.dungeon == null:
		return
	if id == "shriek":
		Vfx.shockwave(enemy.dungeon.effects, enemy.global_position, enemy.height * 1.6, color)
		return
	var size: float = enemy.height * (0.9 if bool(look.get("front", false)) else 1.25)
	var at: Vector3 = enemy.global_position
	if bool(look.get("front", false)):
		at = enemy.mouth_point() + enemy.look_direction() * (enemy.radius + 0.25)
		size *= 0.6
	elif id == "charge":
		at += Vector3(0, enemy.height * 0.45, 0)
	else:
		at += enemy.look_direction() * 0.05
	# Small pictures stay small: their pixels must not get much bigger than those of the enemy.
	show_effect(id, at, minf(size, _pixel_height(_sheet_of(id)) * 1.4))


## An effect of its element ("hit", "charge", "slam", "cast") or a sheet by its name.
func show_effect(id: String, at: Vector3, height: float) -> void:
	if enemy.dungeon == null:
		return
	var sheet_id: String = _sheet_of(id)
	Vfx.play(enemy.dungeon.effects, sheet_id, at, height, _tint_for(sheet_id))


func _sheet_of(id: String) -> String:
	return String(Vfx.element(element).get(id, "area_storm" if id == "storm" else id))


## White pictures take the colour of the element, painted ones stay as they are.
func _tint_for(sheet_id: String) -> Color:
	return color.lerp(Color.WHITE, 0.25) if bool(Vfx.sheet(sheet_id).get("tint", false)) else Color.WHITE


## Metres an effect must be high so its pixels are as big as those of the enemy (a bit bigger).
func _pixel_height(sheet_id: String) -> float:
	var frame: Array = Vfx.sheet(sheet_id).get("frame", [16, 16])
	var tall: float = float((enemy.data.get("frame", [Enemy.FRAME_SIZE, Enemy.FRAME_SIZE]) as Array)[-1])
	return clampf(enemy.height * float(frame[-1]) / tall * 1.35, 0.35, 2.6)


func _loop(id: String, at: Vector3, height: float) -> Sprite3D:
	var sheet_id: String = String(Vfx.element(element).get(id, id))
	return Vfx.loop(enemy, sheet_id, at, height, _tint_for(sheet_id))


func _drop_charge() -> void:
	if _charge != null and is_instance_valid(_charge):
		_charge.queue_free()
	_charge = null


# --- other moments ----------------------------------------------------------------------

func materialise(time: float) -> void:
	_appear_time = maxf(0.05, time)
	_appear_left = _appear_time
	if _material:
		_material.set_shader_parameter("appear", 0.0)


## A heavy landing or a stomp: flat for a moment, dust, the slam of its element.
func squash() -> void:
	_squash = SQUASH_TIME
	if enemy.dungeon == null:
		return
	var size: float = clampf(enemy.height * 0.75, 0.8, 3.2)
	Vfx.play(enemy.dungeon.effects, "area_quake", enemy.global_position + Vector3(0, 0.05, 0), size)
	Vfx.shockwave(enemy.dungeon.effects, enemy.global_position, size * 1.3, color)
	var slam: String = String(Vfx.element(element).get("slam", ""))
	if slam != "area_quake":
		show_effect("slam", enemy.global_position + Vector3(0, 0.05, 0), size * 1.15)


func appearing() -> float:
	return _appear_left


## A slime or frog pushes off: a short stretch.
func hop() -> void:
	_squash = SQUASH_TIME * 0.7


func hurt() -> void:
	_recoil = RECOIL_TIME


## It dies: a burst of its element, a small ghost of smoke; a boss goes in a row of explosions.
func die() -> void:
	_drop_charge()
	if _aura != null and is_instance_valid(_aura):
		_aura.queue_free()
	_aura = null
	if _material:
		_material.set_shader_parameter("outline", Color(0, 0, 0, 0))
		_material.set_shader_parameter("lean", 0.0)
		_material.set_shader_parameter("appear", 1.0)
	if _sprite:
		_sprite.scale = Vector3.ONE
	if enemy.dungeon == null:
		return
	var parent: Node3D = enemy.dungeon.effects
	Vfx.play(parent, "death", enemy.aim_point() + Vector3(0, enemy.height * 0.2, 0), enemy.height * 0.7)
	if not enemy.is_boss:
		show_effect("hit", enemy.aim_point(), enemy.height * 0.8)
		return
	var rules: Dictionary = Vfx.data().get("boss_death", {})
	var middle: Vector3 = enemy.aim_point()
	var spread: float = enemy.height * 0.5 * float(rules.get("spread", 0.8))
	var ids: Array[String] = [String(Vfx.element(element).get("hit", "impact")), "fire_hit"]
	var size: float = enemy.height
	Fx.flash(parent, middle, color, 6.0, 8.0, 0.8)
	# The enemy may be gone before the row is over: everything it needs is copied above.
	var tween := parent.create_tween()
	for i in int(rules.get("bursts", 7)):
		var at: Vector3 = middle + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
		var id: String = ids[i % ids.size()]
		tween.tween_callback(func() -> void: Vfx.play(parent, id, at, size * randf_range(0.45, 0.8)))
		tween.tween_interval(float(rules.get("gap", 0.13)))
	var floor_at := Vector3(middle.x, 0.05, middle.z)
	tween.tween_callback(func() -> void: Vfx.play(parent, "area_quake", floor_at, size * 0.9))


# --- every step ---------------------------------------------------------------------------

## After Enemy._animate has set frame, scale and colour: the pose on top of it.
func update(delta: float, move: Vector3) -> void:
	if _sprite == null:
		return
	if _appear_left > 0.0:
		_appear_left = maxf(0.0, _appear_left - delta)
		_material.set_shader_parameter("appear", 1.0 - _appear_left / _appear_time)
	_recoil = maxf(0.0, _recoil - delta)
	_squash = maxf(0.0, _squash - delta)
	var side: float = -1.0 if _sprite.flip_h else 1.0
	var lean: float = 0.0
	var stretch := Vector2.ONE
	if _posing:
		_time += delta
		var pose: Vector3 = _pose()
		lean = pose.x
		stretch = Vector2(pose.y, pose.z)
	elif move.length() > 0.2 and enemy.on_floor():
		var step: float = enemy.age() * Enemy.WALK_FPS * PI / 3.0
		_sprite.position.y += absf(sin(step)) * STEP_BOB * enemy.height
		lean = sin(step) * 0.035
	if _recoil > 0.0:
		lean -= 0.16 * _recoil / RECOIL_TIME
	if _squash > 0.0:
		var flat: float = sin(PI * _squash / SQUASH_TIME)
		stretch *= Vector2(1.0 + 0.22 * flat, 1.0 - 0.24 * flat)
	var soft: float = 0.0 if _big else 1.0
	stretch = Vector2.ONE.lerp(stretch, soft)
	_sprite.scale = Vector3(_sprite.scale.x * stretch.x, _sprite.scale.y * stretch.y, _sprite.scale.z)
	# Flatter or taller: the feet stay where they are.
	_sprite.position.y += enemy.height * 0.5 * (stretch.y - 1.0)
	_material.set_shader_parameter("lean", lean * side * soft)
	_update_outline()
	_update_aura()
	_update_gone()
	_update_dust(delta, move)


## Lean, width and height of the moment, and the frame of the attack picture.
func _pose() -> Vector3:
	var frames: int = _sprite.hframes
	var after: float = _time - _windup
	if after < 0.0:
		var p: float = _time / _windup
		p = 1.0 - (1.0 - p) * (1.0 - p)
		if not _big:
			_sprite.frame = mini(int(p * 2.0), mini(1, frames - 1))
		return Vector3(-BACK_LEAN * p, 1.0 + 0.08 * p, 1.0 - 0.1 * p)
	if not _released:
		_release()
	if after < _hold + SNAP:
		if not _big:
			_sprite.frame = mini(2 + int(after * 9.0) % 2, frames - 1)
		var snap: float = clampf(after / SNAP, 0.0, 1.0)
		return Vector3(lerpf(-BACK_LEAN if _windup > 0.0 else 0.0, FORWARD_LEAN, snap), lerpf(1.08, 0.95, snap), lerpf(0.9, 1.08, snap))
	var back: float = clampf((after - _hold - SNAP) / RETURN, 0.0, 1.0)
	if not _big:
		_sprite.frame = mini(3 + int(back * 3.0), frames - 1)
	if back >= 1.0:
		stop()
	return Vector3(FORWARD_LEAN * (1.0 - back), lerpf(0.95, 1.0, back), lerpf(1.08, 1.0, back))


## The bright edge: grows while it winds up (blinks right before the blow), red in a rage, white
## behind a mirror, golden round a leader.
func _update_outline() -> void:
	var wanted := Color(color, 0.0)
	if enemy.is_unseen() or enemy.hidden_phase or _appear_left > 0.0:
		pass
	elif winding_up():
		var p: float = _time / _windup
		wanted.a = 0.35 + 0.65 * p
		if _windup - _time < 0.2 and int(_time * 24.0) % 2 == 0:
			wanted = Color(1, 1, 1, 1)
	elif enemy.reflecting:
		wanted = Color(1, 1, 1, 0.75 + 0.25 * sin(enemy.age() * 20.0))
	elif enemy.raging or enemy.boss_phase() >= 3:
		wanted = Color(1.0, 0.2, 0.1, 0.55 + 0.25 * sin(enemy.age() * 8.0))
	elif enemy.is_leader:
		wanted = Color(1.0, 0.8, 0.25, 0.7)
	if not wanted.is_equal_approx(_outline):
		_outline = wanted
		_material.set_shader_parameter("outline", wanted)


## The picture of the strongest state on it: dazed, frozen, burning, poisoned, bleeding, slow.
func _update_aura() -> void:
	var id: String = ""
	if not enemy.is_unseen() and not enemy.hidden_phase and not enemy.is_downed():
		var state: EnemyStatus = enemy.status
		if enemy.stun_left > 0.0 or state.daze_left > 0.0:
			id = "stun"
		elif state.freeze_left > 0.0:
			id = "freeze"
		elif state.burn_left > 0.0:
			id = "burn"
		elif state.poison_left > 0.0:
			id = "poison"
		elif state.bleed_stacks > 0:
			id = "bleed"
		elif state.slow_left > 0.0:
			id = "slow"
		elif enemy.raging:
			id = "rage"
	if id == _aura_id:
		if _aura != null and is_instance_valid(_aura):
			_aura.position.y = _aura_height(id) + _sprite.position.y - enemy.height * 0.5
		return
	_aura_id = id
	if _aura != null and is_instance_valid(_aura):
		_aura.queue_free()
	_aura = null
	if id.is_empty():
		return
	var sheet_id: String = String((Vfx.data().get("statuses", {}) as Dictionary).get(id, ""))
	var size: float = _pixel_height(sheet_id)
	_aura = Vfx.loop(enemy, sheet_id, Vector3(0, _aura_height(id), 0), size)
	if _aura:
		# In front of the body, not inside it.
		_aura.render_priority = 1
		_aura.no_depth_test = false
		_aura.sorting_offset = 0.5


func _aura_height(id: String) -> float:
	if id == "stun":
		return enemy.height * 1.02
	return enemy.height * 0.45


## It vanishes or comes back: dirt when it digs, else the magic of its element.
func _update_gone() -> void:
	var gone: bool = enemy.hidden_phase
	if gone == _was_gone:
		return
	_was_gone = gone
	if enemy.dungeon == null or (enemy.places_itself() and not gone):
		return
	var at: Vector3 = enemy.global_position + Vector3(0, 0.05, 0)
	if in_dirt():
		Vfx.play(enemy.dungeon.effects, "area_quake", at, clampf(enemy.height * 0.7, 0.7, 2.6))
	elif not GONE_ATTACKS.has(enemy.current_attack()):
		show_effect("cast", at, enemy.height * 1.3)


## true while it is gone completely (under the floor, a swarm of bats), not just see-through.
func in_dirt() -> bool:
	if not enemy.is_boss:
		return enemy.data.has("burrow")
	return DIRT_ATTACKS.has(enemy.current_attack()) or (enemy.data.get("traits", []) as Array).has("underground")


func fully_gone() -> bool:
	return in_dirt() or not enemy.is_boss or GONE_ATTACKS.has(enemy.current_attack())


## Dust behind a rush over the floor.
func _update_dust(delta: float, move: Vector3) -> void:
	_dust -= delta
	if _dust > 0.0 or enemy.hidden_phase or not enemy.on_floor() or enemy.dungeon == null:
		return
	if move.length() < enemy.speed() * RUSH_FACTOR or move.length() < 4.0:
		return
	_dust = DUST_EVERY
	Fx.puff(enemy.dungeon.effects, enemy.global_position - move.normalized() * enemy.radius + Vector3(randf_range(-0.2, 0.2), 0.15, randf_range(-0.2, 0.2)), "dust", 0.35 + enemy.radius * 0.6)

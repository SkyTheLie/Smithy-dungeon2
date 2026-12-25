class_name Player
extends CharacterBody3D
## The player in first person: W A S D walk (relative to where the camera looks), the mouse turns
## the camera (Run passes the mouse movement to look()), E (Controls.BOMB) drops a bomb,
## Shift dodges (Dodge: a quick step, nothing hits you meanwhile),
## Q drinks the potion from the potion place (RunState.drink_potion).
## Shooting is done by the child Weapon. After a hit the player cannot be hurt for a moment
## (longer with "guard_time"). Item flags here: dodge (chance to dodge a hit), still_guard
## (standing still without shooting = safe), small (smaller body), fly (flying(): the view floats
## higher; Dungeon/GearChasm let traps and the chasm alone), ghost (flies and walks through rocks).
## With the AK-47 (ShotStats.MODE_RIFLE) the player walks like in Counter-Strike 2 instead
## (_rifle_move, CsMovement): speeding up and slowing down, counter-strafing, Space jumps,
## Ctrl crouches, Shift walks; the item's own numbers, no other walking value.

signal hurt
## Q was pressed: `drunk` = a potion was drunk (false: none taken along, or full life already).
signal potion_tried(drunk: bool)
## A hit came while dodging (Shift): dodged at the last moment.
signal narrowly_dodged

const RADIUS: float = 0.35
const EYE_HEIGHT: float = 1.5
const BODY_HEIGHT: float = 1.8
const ACCELERATION: float = 40.0
const INVULNERABLE_TIME: float = 1.0
const PITCH_LIMIT: float = 1.35
const BOB_SPEED: float = 9.0
const BOB_AMOUNT: float = 0.045
const BOMB_DISTANCE: float = 1.6
## Thin white ring on the floor under the player: how big the body is (hit radius).
const RING_COLOR := Color(1.0, 1.0, 1.0, 0.7)

var run: RunState
var dungeon: Dungeon
## Time left in which hits do nothing.
var invulnerable: float = 0.0
## false during pause, death screen, floor change.
var controls_enabled: bool = true

var _bob_time: float = 0.0
## Seconds standing still without shooting (still_guard).
var _still_time: float = 0.0
## Sticky web of a boss: slower for a while. Screen shake left.
var _slow_left: float = 0.0
var _shake_left: float = 0.0
## Smoke (BossSmoke): blind for this long; the last _blind_clear seconds it thins out (HUD smoke).
var _blind_left: float = 0.0
var _blind_clear: float = 1.0
## A snare holds the player: no walking and no dash while > 0 (looking and shooting still work).
var _hold_left: float = 0.0
## Wall ghost: pull of this frame (pull_towards).
var _pull: Vector3 = Vector3.ZERO
## A boss chain (BossChain) holds the player: never farther than _tether_length from _tether
## (pulled in when farther, TETHER_PULL m/s at least).
var _tether: Node3D = null
var _tether_length: float = 0.0
const TETHER_PULL: float = 9.0
## The dodge (Shift): which steps are ready; direction and time left of the step going on; time left
## in which a hit counts as dodged at the last moment (once per step); time left of the counter
## (more damage after such a dodge, ShotStats.counter).
var dodge := Dodge.new()
var _dash_left: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _narrow_left: float = 0.0
var _counter_left: float = 0.0
## The view widens and leans a little while dodging (0..1, and the side -1..1).
var _dash_view: float = 0.0
var _dash_lean: float = 0.0
var _ring: MeshInstance3D
## How high the view floats now (grows to player.json fly_height while flying).
var _lift: float = 0.0
var _float_time: float = 0.0
## Rifle mode: in the air, how far crouched (0..1), stamina (slower after jumps), the recoil
## kick that is added to the camera now (radians: x right, y up), Space pressed a moment ago.
var _airborne: bool = false
var _crouch: float = 0.0
var _stamina: float = 0.0
var _punch_applied: Vector2 = Vector2.ZERO
var _jump_buffer: float = 0.0
## Smooth view on monitors faster than 60 Hz (_smooth_view): how far the last physics step moved the
## body, where it ended, the eye height before and after it, and which step it was.
var _step: Vector3 = Vector3.ZERO
var _step_end: Vector3 = Vector3.INF
var _eye_before: float = EYE_HEIGHT
var _eye: float = EYE_HEIGHT
var _step_frame: int = -10
## A longer step than this (metres) is a teleport: nothing to smooth.
const MAX_STEP: float = 1.0

@onready var camera: Camera3D = $Camera
@onready var weapon: Weapon = $Weapon


func setup(run_state: RunState, the_dungeon: Dungeon) -> void:
	run = run_state
	dungeon = the_dungeon
	weapon.setup(self, run_state, the_dungeon)
	dodge = Dodge.new(run.stats)


func _ready() -> void:
	_ring = Fx.ring(self, RADIUS, RING_COLOR)
	# Field of view from the settings, also when it is changed in the pause menu.
	camera.fov = DisplaySettings.get_fov()
	Game.fov_changed.connect(_on_fov_changed)


func _on_fov_changed(degrees: float) -> void:
	camera.fov = degrees


## Turns the view by a mouse movement (pixels).
func look(relative: Vector2) -> void:
	if not controls_enabled:
		return
	# As in CS2: sensitivity × 0.022 degrees per count, the same for left/right and up/down.
	var speed: float = Game.look_radians_per_count()
	rotation.y -= relative.x * speed
	camera.rotation.x = clampf(camera.rotation.x - relative.y * speed, -PITCH_LIMIT, PITCH_LIMIT)


## Direction the crosshair points to (without the recoil kick of the camera: the kick only
## shows, the aim stays where the mouse put it).
func aim_direction() -> Vector3:
	if _punch_applied == Vector2.ZERO:
		return -camera.global_basis.z
	var pitch: float = camera.rotation.x - _punch_applied.y
	return -(global_basis * Basis.from_euler(Vector3(pitch, 0.0, 0.0))).z


## Rifle recoil: the camera is turned by `punch` (radians, x right, y up) on top of the aim.
func set_view_punch(punch: Vector2) -> void:
	camera.rotation.x += punch.y - _punch_applied.y
	camera.rotation.y = -punch.x
	_punch_applied = punch


func is_rifle_mode() -> bool:
	return run != null and run.stats.mode == ShotStats.MODE_RIFLE


func is_airborne() -> bool:
	return _airborne


func is_crouching() -> bool:
	return _crouch > 0.5


## Where in the walking step the player is (radians), for the weapon in the hand.
func walk_cycle() -> float:
	return _bob_time


## Speed along the floor in m/s.
func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	# The rules (aiming, shots) use the true place of the camera, not the smoothed one.
	camera.position = Vector3(0.0, _eye, 0.0)
	_ring.position = Vector3(0.0, _ring.position.y, 0.0)
	var before: Vector3 = _step_end
	_eye_before = _eye
	_move(delta)
	_eye = camera.position.y
	_step_end = global_position
	_step = _step_end - before if before.is_finite() else Vector3.ZERO
	if _step.length() > MAX_STEP:
		_step = Vector3.ZERO
	_step_frame = Engine.get_physics_frames()


func _process(_delta: float) -> void:
	_smooth_view()


## Between two physics steps the camera glides from the last place to the new one. Only the place:
## turning follows the mouse at once, so aiming has no delay.
func _smooth_view() -> void:
	# Somebody else moved the player (teleport, scene, climbing): show it where it is.
	if Engine.get_physics_frames() - _step_frame > 1 or not global_position.is_equal_approx(_step_end):
		camera.position = Vector3(0.0, camera.position.y, 0.0)
		return
	var part: float = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var behind: Vector3 = global_basis.inverse() * (_step * (part - 1.0))
	camera.position = Vector3(behind.x, lerpf(_eye_before, _eye, part) + behind.y, behind.z)
	_ring.position = Vector3(behind.x, _ring.position.y, behind.z)


func _move(delta: float) -> void:
	invulnerable = maxf(0.0, invulnerable - delta)
	_blind_left = maxf(0.0, _blind_left - delta)
	if is_rifle_mode():
		_rifle_move(delta)
		return
	_airborne = false
	_crouch = 0.0
	if _punch_applied != Vector2.ZERO:
		set_view_punch(Vector2.ZERO)
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector(Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.MOVE_FORWARD, Controls.MOVE_BACK)
	var speed: float = run.stats.move_speed if run else 5.0
	_slow_left = maxf(0.0, _slow_left - delta)
	if _slow_left > 0.0:
		speed *= 0.5
	_shake_left = maxf(0.0, _shake_left - delta)
	camera.h_offset = randf_range(-0.06, 0.06) * minf(1.0, _shake_left * 3.0)
	camera.v_offset = randf_range(-0.06, 0.06) * minf(1.0, _shake_left * 3.0)
	var wanted: Vector3 = (global_basis * Vector3(input.x, 0, input.y)) * speed
	# Glatteis (Dungeon.floor_grip): slow to speed up and to stop.
	var grip: float = dungeon.floor_grip(global_position) if dungeon else 1.0
	velocity = velocity.move_toward(wanted, ACCELERATION * grip * delta)
	_update_dash(delta, wanted)
	_hold_left = maxf(0.0, _hold_left - delta)
	if _hold_left > 0.0:
		velocity = Vector3.ZERO
		_dash_left = 0.0
	if input.length() > 0.1 or Input.is_action_pressed(Controls.SHOOT):
		_still_time = 0.0
	else:
		_still_time += delta
	velocity.y = 0.0
	var pulled: Vector3 = _pull if _hold_left <= 0.0 else Vector3.ZERO
	_pull = Vector3.ZERO
	velocity += pulled
	move_and_slide()
	velocity -= pulled
	_apply_tether(delta)
	global_position.y = 0.0
	# Head bob while walking.
	if input.length() > 0.1:
		_bob_time += delta * BOB_SPEED
	else:
		_bob_time = lerpf(_bob_time, roundf(_bob_time / PI) * PI, 10.0 * delta)
	var body: float = run.stats.body if run else 1.0
	_update_flight(delta)
	camera.position.y = EYE_HEIGHT * body + absf(sin(_bob_time)) * BOB_AMOUNT + _lift
	# The ring grows and shrinks with the body (size items).
	var ring_scale: float = hit_radius() / RADIUS
	_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
	if controls_enabled and Input.is_action_just_pressed(Controls.BOMB):
		_drop_bomb()
	if controls_enabled and Input.is_action_just_pressed(Controls.POTION):
		_drink_potion()


func _drink_potion() -> void:
	if run == null:
		return
	var drunk: bool = run.drink_potion()
	if drunk:
		AudioManager.play_sound("pickup", 0.8)
		if dungeon:
			Fx.puff(dungeon.effects, global_position + Vector3(0, 1.0, 0), "heal", 1.2)
	potion_tried.emit(drunk)


func _drop_bomb() -> void:
	if run == null or dungeon == null or not run.use_bomb():
		return
	var bomb := PlacedBomb.new()
	bomb.dungeon = dungeon
	dungeon.effects.add_child(bomb)
	# 1.6 m ahead: close enough to drop it at an enemy, far enough to be in view (not below the
	# bottom edge of the screen); kept inside the room.
	var forward: Vector3 = -global_basis.z
	var at: Vector3 = global_position + forward * BOMB_DISTANCE
	var rect: Rect2 = dungeon.room_rect(0.4)
	bomb.global_position = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0.0, clampf(at.z, rect.position.y, rect.end.y))


## Flying (item flag fly, or ghost): traps on the floor do nothing and the chasm of the
## Räderkluft does not make the player fall.
func flying() -> bool:
	return run != null and (run.stats.has("fly") or run.stats.has("ghost"))


## The view floats up while flying (slowly up and down); a ghost walks through rocks.
func _update_flight(delta: float) -> void:
	var effects: Dictionary = Content.player().get("effects", {})
	var target: float = 0.0
	if flying():
		_float_time += delta
		target = float(effects.get("fly_height", 0.5)) + sin(_float_time * 2.0) * float(effects.get("fly_bob", 0.06))
	_lift = move_toward(_lift, target, delta * 1.5)
	set_collision_mask_value(2, not (run != null and run.stats.has("ghost")))


## Radius of the body that can be hit: times the body size ("body"), smaller with "small".
func hit_radius() -> float:
	var result: float = RADIUS * (run.stats.body if run else 1.0)
	if run and run.stats.has("small"):
		result *= float((Content.player().get("effects", {}) as Dictionary).get("small_radius", 0.65))
	return result


## true while standing still long enough with "still_guard".
func is_guarded() -> bool:
	return run != null and run.stats.has("still_guard") and _still_time >= float((Content.player().get("effects", {}) as Dictionary).get("still_time", 1.0))


## true if a ball at `point` touches the player's body.
func is_hit_by(point: Vector3, ball_radius: float) -> bool:
	var offset := Vector2(point.x - global_position.x, point.z - global_position.z)
	var top: float = BODY_HEIGHT * (run.stats.body if run else 1.0)
	# Measured from the feet (with the AK-47 the player can jump over things).
	var y: float = point.y - global_position.y
	return offset.length() < hit_radius() + ball_radius and y < top + ball_radius and y > -ball_radius


## Takes `halves` half hearts unless just hit. `cause`: "trap", "bomb" … ("" = an enemy), for
## unlocks that count deaths by it (RunState.last_hit_cause).
func take_hit(halves: int, cause: String = "") -> void:
	if _narrow_left > 0.0 and cause != "trap" and run != null and not run.is_dead():
		_dodged_narrowly()
	if invulnerable > 0.0 or run == null or run.is_dead() or is_guarded():
		return
	if run.stats.roll("dodge"):
		invulnerable = 0.4
		if dungeon:
			Fx.puff(dungeon.effects, global_position + Vector3(0, 1.0, 0), "spark", 0.8)
		return
	if run.block_with_mantle():
		invulnerable = INVULNERABLE_TIME + run.stats.guard_time
		AudioManager.play_sound("unlock", 0.7)
		if dungeon:
			Fx.puff(dungeon.effects, global_position + Vector3(0, 1.0, 0), "fire", 1.6)
		return
	run.last_hit_cause = cause
	if run.take_damage(halves):
		invulnerable = INVULNERABLE_TIME + run.stats.guard_time
		AudioManager.play_sound("player_hurt")
		AudioManager.play_stream(SoundSynth.make(Content.player().get("voice", {}), "hit"), randf_range(0.95, 1.05))
		shake(float(HitFeel.rules().get("hurt_shake", 0.2)))
		hurt.emit()


## Pulled this frame (a wall ghost sucks the player in): added to the walk, the player can walk
## against it but comes on slower. Reset after every frame.
func pull_towards(velocity_add: Vector3) -> void:
	_pull += Vector3(velocity_add.x, 0.0, velocity_add.z)


## Pushed away (spiked stones, blasts): the push fades out through the normal braking.
func knock(push: Vector3) -> void:
	velocity = Vector3(push.x, 0.0, push.z)


## A snare: cannot walk or dash for `time` seconds.
func hold(time: float) -> void:
	_hold_left = maxf(_hold_left, time)
	shake(0.15)


func is_held() -> bool:
	return _hold_left > 0.0


## A boss chain (BossChain): from now on never farther than `length` metres from `anchor`.
func tether_to(anchor: Node3D, length: float) -> void:
	_tether = anchor
	_tether_length = maxf(0.5, length)


func untether() -> void:
	_tether = null


func is_tethered() -> bool:
	return _tether != null and is_instance_valid(_tether)


func is_tethered_to(anchor: Node3D) -> bool:
	return is_tethered() and _tether == anchor


## Chained: farther than the chain's length = pulled back towards the anchor (against walls and
## rocks like walking), and no speed away from it is kept.
func _apply_tether(delta: float) -> void:
	if _tether == null:
		return
	if not is_instance_valid(_tether):
		_tether = null
		return
	var offset: Vector3 = (global_position - _tether.global_position) * Vector3(1, 0, 1)
	var too_far: float = offset.length() - _tether_length
	if too_far <= 0.0:
		return
	var back: Vector3 = -offset.normalized()
	move_and_collide(back * minf(too_far, maxf(TETHER_PULL, too_far * 8.0) * delta))
	var outward: float = velocity.dot(-back)
	if outward > 0.0:
		velocity += back * outward


## Smoke in the eyes (BossSmoke): blind for `time` seconds, the last `clear` of them it thins out.
func blind(time: float, clear: float) -> void:
	_blind_left = maxf(_blind_left, time)
	_blind_clear = maxf(0.05, clear)


## How blind the player is now: 1 = full smoke, 0 = clear (the HUD's smoke screen).
func blindness() -> float:
	return clampf(_blind_left / _blind_clear, 0.0, 1.0)


## A boss web: slower for `time` seconds.
func slow_down(time: float) -> void:
	_slow_left = maxf(_slow_left, time)


## Shakes the camera for `time` seconds (a boss lands).
func shake(time: float) -> void:
	# Settings "Treffer-Gefühl" off: the view stays still.
	if not HitFeel.enabled():
		return
	_shake_left = maxf(_shake_left, time)


# --- Dash and blink (Shift) ------------------------------------------------------------

## Everybody can: a quick step the way you walk (forwards when standing), nothing hits you
## meanwhile. With "blink" you jump to the crosshair instead.
func _update_dash(delta: float, wanted: Vector3) -> void:
	var effects: Dictionary = Content.player().get("effects", {})
	_update_dash_view(delta, effects)
	_narrow_left = maxf(0.0, _narrow_left - delta)
	if _counter_left > 0.0:
		_counter_left -= delta
		if _counter_left <= 0.0:
			run.set_counter(false)
	if run == null:
		return
	dodge.tick(delta, run.stats)
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity = _dash_dir * float(effects.get("dash_speed", 16.0))
		# The step stops where it ends (no sliding on): at most walking speed afterwards.
		if _dash_left <= 0.0:
			velocity = velocity.limit_length(wanted.length())
		return
	if not controls_enabled or _hold_left > 0.0 or not dodge.can_dodge() or not Input.is_action_just_pressed(Controls.DASH):
		return
	dodge.spend(run.stats)
	if run.stats.has("blink"):
		_blink()
		return
	_dash_dir = wanted.normalized() if wanted.length() > 0.1 else -global_basis.z
	_dash_left = run.stats.dodge_range / float(effects.get("dash_speed", 16.0))
	var safe: float = _dash_left + float(effects.get("dodge_safe", 0.1))
	invulnerable = maxf(invulnerable, safe)
	_narrow_left = safe
	_dash_lean = _dash_dir.dot(global_basis.x)
	_dash_view = 1.0
	if dungeon:
		Fx.puff(dungeon.effects, global_position + Vector3(0, 0.2, 0), "dust", 0.7)
	AudioManager.play_stream(SoundSynth.make(Content.player().get("dodge_voice", {}), "dodge"), randf_range(0.95, 1.08))


## Setting "Treffer-Gefühl" on: the view widens and leans into the step for a moment.
func _update_dash_view(delta: float, effects: Dictionary) -> void:
	if _dash_view <= 0.0:
		return
	_dash_view = maxf(0.0, _dash_view - delta / maxf(0.05, float(effects.get("dodge_view_time", 0.25))))
	var amount: float = _dash_view * _dash_view if HitFeel.enabled() else 0.0
	camera.fov = DisplaySettings.get_fov() + float(effects.get("dodge_view_wide", 7.0)) * amount
	camera.rotation.z = -_dash_lean * float(effects.get("dodge_view_lean", 0.05)) * amount


## A hit came while the step went on: dodged at the last moment. A bright chime, sparks, and with
## the skill Konter more damage for a while.
func _dodged_narrowly() -> void:
	_narrow_left = 0.0
	narrowly_dodged.emit()
	AudioManager.play_sound("blocked", 1.7)
	if dungeon:
		Fx.puff(dungeon.effects, global_position + Vector3(0, 1.0, 0) - global_basis.z, "spark", 0.6)
	if run.stats.counter > 0.0:
		_counter_left = float((Content.player().get("effects", {}) as Dictionary).get("counter_time", 2.5))
		run.set_counter(true)
	run.note("narrow")


## true during the step itself.
func is_dodging() -> bool:
	return _dash_left > 0.0


## Teleport to the point under the crosshair (inside the room, not into a rock).
func _blink() -> void:
	var from: Vector3 = camera.global_position
	var direction: Vector3 = aim_direction()
	var reach: float = float((Content.player().get("effects", {}) as Dictionary).get("blink_range", 9.0))
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var target: Vector3 = (Vector3(hit["position"]) - direction * 0.7) if not hit.is_empty() else from + direction * reach
	var rect: Rect2 = dungeon.room_rect(RADIUS + 0.1)
	target = Vector3(clampf(target.x, rect.position.x, rect.end.x), 0.0, clampf(target.z, rect.position.y, rect.end.y))
	Fx.puff(dungeon.effects, global_position + Vector3(0, 1.0, 0), "spark", 1.2)
	global_position = target
	Fx.puff(dungeon.effects, global_position + Vector3(0, 1.0, 0), "spark", 1.2)
	invulnerable = maxf(invulnerable, 0.3)
	AudioManager.play_sound("boss_teleport", 1.4)


# --- AK-47: walking like in CS2 -----------------------------------------------------------

## One physics frame in rifle mode (data/items.json ak47.rifle.move, CsMovement): on the floor
## friction then speeding up, in the air gravity and air strafing. Space jumps (only from the
## floor), Ctrl crouches (slower, lower view), Shift walks. Snares, webs, ice, pulls and pushes
## work as always; bombs and potions too.
func _rifle_move(delta: float) -> void:
	var rules: Dictionary = (run.stats.rifle.get("move", {}) as Dictionary)
	var input := Vector2.ZERO
	var crouching: bool = false
	var walking: bool = false
	if controls_enabled:
		input = Input.get_vector(Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.MOVE_FORWARD, Controls.MOVE_BACK)
		crouching = Input.is_action_pressed(Controls.CROUCH)
		walking = Input.is_action_pressed(Controls.DASH)
		if Input.is_action_just_pressed(Controls.JUMP):
			_jump_buffer = 0.1
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_stamina = maxf(0.0, _stamina - float(rules.get("stamina_recover", 0.6)) * delta)
	_shake_left = maxf(0.0, _shake_left - delta)
	camera.h_offset = randf_range(-0.06, 0.06) * minf(1.0, _shake_left * 3.0)
	camera.v_offset = randf_range(-0.06, 0.06) * minf(1.0, _shake_left * 3.0)
	_slow_left = maxf(0.0, _slow_left - delta)
	_hold_left = maxf(0.0, _hold_left - delta)
	_dash_left = 0.0
	var top: float = CsMovement.max_speed(rules, walking, crouching, _stamina)
	if _slow_left > 0.0:
		top *= 0.5
	var wish: Vector3 = global_basis * Vector3(input.x, 0.0, input.y)
	wish.y = 0.0
	if wish.length_squared() > 0.0001:
		wish = wish.normalized()
	var wish_speed: float = top if input.length() > 0.1 else 0.0
	# Ice (Dungeon.floor_grip) makes both the friction and the push weaker.
	var grip: float = dungeon.floor_grip(global_position) if dungeon else 1.0
	if not _airborne and _jump_buffer > 0.0 and _hold_left <= 0.0:
		# Jumping skips this frame's friction (as in CS, so a well-timed jump keeps the speed).
		_jump_buffer = 0.0
		velocity.y = CsMovement.jump_speed(rules, _stamina)
		_stamina = minf(float(rules.get("stamina_max", 0.6)), _stamina + float(rules.get("stamina_jump", 0.2)))
		_airborne = true
		weapon.rifle.play_move_sound("jump")
	if _airborne:
		velocity.y -= CsMovement.gravity(rules) * delta
		velocity = CsMovement.air_accelerate(velocity, wish, wish_speed, rules, delta)
	else:
		velocity.y = 0.0
		velocity = CsMovement.friction(velocity, rules, delta * grip)
		velocity = CsMovement.accelerate(velocity, wish, wish_speed, rules, delta * grip)
	if _hold_left > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
	if input.length() > 0.1 or Input.is_action_pressed(Controls.SHOOT):
		_still_time = 0.0
	else:
		_still_time += delta
	var pulled: Vector3 = _pull if _hold_left <= 0.0 else Vector3.ZERO
	_pull = Vector3.ZERO
	velocity += pulled
	var falling: float = velocity.y
	move_and_slide()
	velocity -= pulled
	_apply_tether(delta)
	# The floor of every room is at height 0; rocks and crates can be stood on.
	var was_airborne: bool = _airborne
	if global_position.y <= 0.0:
		global_position.y = 0.0
		_airborne = false
	else:
		_airborne = not is_on_floor()
	if not _airborne:
		velocity.y = 0.0
		if was_airborne and falling < 0.0:
			_stamina = minf(float(rules.get("stamina_max", 0.6)), _stamina + float(rules.get("stamina_land", 0.12)))
			weapon.rifle.play_move_sound("land")
	elif is_on_ceiling() and velocity.y > 0.0:
		velocity.y = 0.0
	_crouch = move_toward(_crouch, 1.0 if crouching else 0.0, delta * 6.0)
	camera.position.y = EYE_HEIGHT * lerpf(1.0, float(rules.get("crouch_eye", 0.72)), _crouch)
	_bob_time = 0.0
	_lift = 0.0
	_ring.scale = Vector3.ONE
	if controls_enabled and Input.is_action_just_pressed(Controls.BOMB):
		_drop_bomb()
	if controls_enabled and Input.is_action_just_pressed(Controls.POTION):
		_drink_potion()

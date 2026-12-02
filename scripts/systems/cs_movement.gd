class_name CsMovement
extends RefCounted
## Walking like in Counter-Strike 2 (the Source engine way), used while the AK-47 is on
## (ShotStats.MODE_RIFLE, Player._rifle_move). All numbers come from data/items.json
## ak47.rifle.move, in CS units (inches); `unit` turns them into metres.
##
## On the ground every frame:
##   1. friction: the speed drops by max(speed, stop_speed) × friction × delta (a hard stop at the end),
##   2. accelerate: towards the wanted direction, by accelerate × max_speed × delta, but never
##      faster than max_speed in that direction.
## Because step 2 only looks at the speed IN the wanted direction, pressing the opposite key
## (S while running forward) pushes back with full force on top of the friction: the
## counter-strafe stops much faster than just letting go.
## In the air there is no friction, and the speed in the wanted direction may only grow up to
## air_max_wishspeed (30 units): turning the mouse while holding A or D gains speed (air strafing).
## Stamina: every jump and landing makes the next steps and jumps a little slower (CS2 landing
## penalty), it wears off by stamina_recover per second.
## All functions work on velocities in metres per second; only the horizontal part (x, z) moves.


## The friction step on the ground (returns the new horizontal velocity).
static func friction(velocity: Vector3, rules: Dictionary, delta: float) -> Vector3:
	var unit: float = float(rules.get("unit", 0.0254))
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = flat.length()
	if speed < 0.1 * unit:
		return Vector3(0.0, velocity.y, 0.0)
	var control: float = maxf(speed, float(rules.get("stop_speed", 80.0)) * unit)
	var drop: float = control * float(rules.get("friction", 5.2)) * delta
	var new_speed: float = maxf(0.0, speed - drop)
	flat *= new_speed / speed
	return Vector3(flat.x, velocity.y, flat.z)


## The accelerate step on the ground: `wish_dir` (flat, length 0 or 1), `wish_speed` in m/s.
static func accelerate(velocity: Vector3, wish_dir: Vector3, wish_speed: float, rules: Dictionary, delta: float) -> Vector3:
	return _push(velocity, wish_dir, wish_speed, wish_speed, float(rules.get("accelerate", 5.5)), delta)


## The accelerate step in the air: the speed along `wish_dir` only grows up to air_max_wishspeed,
## but the push itself is as strong as on the ground (air strafing).
static func air_accelerate(velocity: Vector3, wish_dir: Vector3, wish_speed: float, rules: Dictionary, delta: float) -> Vector3:
	var unit: float = float(rules.get("unit", 0.0254))
	var cap: float = minf(wish_speed, float(rules.get("air_max_wishspeed", 30.0)) * unit)
	return _push(velocity, wish_dir, cap, wish_speed, float(rules.get("air_accelerate", 12.0)), delta)


static func _push(velocity: Vector3, wish_dir: Vector3, cap: float, wish_speed: float, accel: float, delta: float) -> Vector3:
	if wish_dir.length_squared() < 0.0001 or wish_speed <= 0.0:
		return velocity
	var current: float = Vector3(velocity.x, 0.0, velocity.z).dot(wish_dir)
	var add: float = cap - current
	if add <= 0.0:
		return velocity
	var step: float = minf(accel * wish_speed * delta, add)
	return velocity + wish_dir * step


## The fastest speed in m/s for the keys held: running, walking (Shift) or crouching (Ctrl).
## Stamina (0..stamina_max) makes it slower.
static func max_speed(rules: Dictionary, walking: bool, crouching: bool, stamina: float) -> float:
	var speed: float = float(rules.get("max_speed", 215.0)) * float(rules.get("unit", 0.0254))
	if crouching:
		speed *= float(rules.get("crouch_part", 0.34))
	elif walking:
		speed *= float(rules.get("walk_part", 0.52))
	return speed * (1.0 - clampf(stamina, 0.0, 0.95))


## Jump speed upwards in m/s (lower while stamina is up).
static func jump_speed(rules: Dictionary, stamina: float) -> float:
	return float(rules.get("jump_speed", 301.993)) * float(rules.get("unit", 0.0254)) * (1.0 - clampf(stamina, 0.0, 0.95))


## Gravity in m/s².
static func gravity(rules: Dictionary) -> float:
	return float(rules.get("gravity", 800.0)) * float(rules.get("unit", 0.0254))

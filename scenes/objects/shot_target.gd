class_name ShotTarget
extends Node3D
## Something in a boss room that the player's shots can hit besides enemies: a soul candle of the
## Totenbeschwörer (SoulCandles), a bat of the Vampir (BatSwarm), the cheese of the Rattenkönig
## (BossCheese). Every one is in GROUP; Projectile asks hit_any() on each step of a shot.
## Subclasses override touches() and take_shot().

const GROUP: StringName = &"shot_targets"


func _enter_tree() -> void:
	add_to_group(GROUP)


## true if a shot at `at` with `ball_radius` touches it right now (override).
func touches(_at: Vector3, _ball_radius: float) -> bool:
	return false


## A shot of `damage` flying along `velocity` hit it (override).
func take_shot(_damage: float, _velocity: Vector3) -> void:
	pass


## Where a sword or a beam aims at it (override if it is not the node's own place).
func center() -> Vector3:
	return global_position


## A sword swing (Weapon._swing): every target within `reach` metres of `from` (flat) and inside
## `arc` radians around `forward` takes it.
static func hit_arc(tree: SceneTree, from: Vector3, forward: Vector3, reach: float, arc: float, damage: float) -> void:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var target := node as ShotTarget
		if target == null or target.is_queued_for_deletion():
			continue
		var at: Vector3 = target.center()
		var offset: Vector3 = (at - from) * Vector3(1, 0, 1)
		if offset.length() > reach or offset.length() < 0.01 or forward.angle_to(offset.normalized()) > arc / 2.0:
			continue
		if target.touches(at, 0.5):
			target.take_shot(damage, forward * 10.0)


## A beam (Weapon) from `from` to `to`, `width` wide: every target it touches takes it.
static func hit_segment(tree: SceneTree, from: Vector3, to: Vector3, width: float, damage: float) -> void:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var target := node as ShotTarget
		if target == null or target.is_queued_for_deletion():
			continue
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(target.center(), from, to)
		if target.touches(closest, width):
			target.take_shot(damage, (to - from).normalized() * 10.0)


## The first target that a shot at `at` touches takes it; true if one did (the shot ends).
static func hit_any(tree: SceneTree, at: Vector3, ball_radius: float, damage: float, velocity: Vector3) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var target := node as ShotTarget
		if target and not target.is_queued_for_deletion() and target.touches(at, ball_radius):
			target.take_shot(damage, velocity)
			return true
	return false

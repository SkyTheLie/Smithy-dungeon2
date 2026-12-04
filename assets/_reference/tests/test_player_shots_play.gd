extends "res://assets/_reference/_lib/base_test.gd"
## The player's shots in the real run scene (player.json "shot_look"): the fireball and the
## sparks are partly see-through (enemies behind them stay visible), the throwing star is its own
## spinning picture (effects/shuriken.png) and see-through too, the bow shoots a real 3D arrow that
## points where it flies (not an item icon).

var dungeon: Node


func run() -> void:
	var look: Dictionary = (script("res://scripts/core/content.gd").call("get_file", "player") as Dictionary).get("shot_look", {})
	check(float(look.get("alpha", 1.0)) < 1.0 and float(look.get("alpha", 0.0)) >= 0.4, "fireballs are a bit see-through")
	check(float(look.get("shuriken_alpha", 1.0)) < 1.0, "throwing stars are a bit see-through")
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	game.set("run", script("res://scripts/systems/run_state.gd").new(5))
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	var player: Node3D = scene.get_node("%Player") as Node3D
	var at: Vector3 = player.global_position + Vector3(0, 0.8, 0)

	var fire: Node3D = _shoot(at, [])
	var ball: Sprite3D = _sprite_of(fire)
	check(ball != null, "a fireball is a picture")
	if ball:
		check(is_equal_approx(ball.modulate.a, float(look.get("alpha"))), "the fireball is see-through (%.2f)" % ball.modulate.a)
		check(ball.alpha_cut == SpriteBase3D.ALPHA_CUT_DISABLED, "and blended, not cut out (cut-out ignores alpha)")

	var spark: Node3D = _shoot(at, [], true)
	var spark_sprite: Sprite3D = _sprite_of(spark)
	check(spark_sprite != null and spark_sprite.modulate.a < 1.0, "sparks are see-through too")

	var star: Node3D = _shoot(at, ["shuriken"])
	var star_sprite: Sprite3D = _sprite_of(star)
	check(star_sprite != null and star_sprite.texture.resource_path.ends_with("effects/shuriken.png"), "a throwing star shows its own picture")
	if star_sprite:
		check(star_sprite.hframes == 2 and star_sprite.modulate.a < 1.0, "spinning (2 pictures) and see-through")
		var first: int = star_sprite.frame
		await wait_until(func() -> bool: return star_sprite.frame != first, 1.0)
		check(star_sprite.frame != first, "the star spins")

	var arrow: Node3D = _shoot(at, ["arrow"])
	check(_sprite_of(arrow) == null, "an arrow is no flat picture any more")
	var model: Node3D = null
	for child: Node in arrow.get_children():
		if child is Node3D and child.get_child_count() >= 3:
			model = child
	check(model != null, "the arrow is a 3D model (shaft, tip, feathers)")
	if model:
		var forward: Vector3 = -model.global_basis.z.normalized()
		check(forward.dot(Vector3.FORWARD) > 0.95, "the arrow points where it flies (%s)" % forward)
	for shot: Node3D in [fire, spark, star, arrow]:
		if is_instance_valid(shot):
			shot.queue_free()
	await physics_frame


## Shoots one player shot forwards (-Z) with these flags and returns it.
func _shoot(at: Vector3, flags: Array, small: bool = false) -> Node3D:
	var stats: RefCounted = script("res://scripts/systems/shot_stats.gd").call("from_base", (script("res://scripts/core/content.gd").call("get_file", "player") as Dictionary).get("stats", {}))
	var wanted: Dictionary[String, bool] = {}
	for flag: String in flags:
		wanted[flag] = true
	stats.set("flags", wanted)
	var before: Array[Node] = root.get_tree().get_nodes_in_group(&"player_shots")
	dungeon.call("spawn_projectile", at, Vector3.FORWARD, stats, 0.0, small, [])
	for shot: Node in root.get_tree().get_nodes_in_group(&"player_shots"):
		if not before.has(shot):
			return shot as Node3D
	return null


func _sprite_of(shot: Node3D) -> Sprite3D:
	if shot == null:
		return null
	for child: Node in shot.get_children():
		if child is Sprite3D:
			return child
	return null

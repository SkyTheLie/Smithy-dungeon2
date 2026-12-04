extends "res://assets/_reference/_lib/base_test.gd"
## Greifenhorst (data/griffin_nest.json, GriffinNest, enemies.json "griffin"): the end hall of the
## Frostgipfel. The scene: a feather falls into the nest, the nest lights up, lightning strikes,
## the Greif wakes, flies up and lands; then the fight. Its attacks: claw_slash (one sickle of
## light on the floor, three in a row in the air), talon_dive (up, red circle, down onto the
## player, a lot of damage). From phase 2 it stays up in the air.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	var game: Node = root.get_node("Game")
	var content: Script = script("res://scripts/core/content.gd")
	content.set("active_dungeon", "frost")
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	player.set("invulnerable", 999.0)
	check_eq(String((content.call("dungeon") as Dictionary).get("end_room", "")), "griffin_nest", "the Frostgipfel ends in the Greifenhorst")

	dungeon.call("enter_griffin_nest")
	var nest: Node3D = dungeon.get("nest")
	check(nest != null and dungeon.call("in_griffin_nest"), "into the Greifenhorst")
	check(dungeon.call("in_end_hall"), "it is an end hall")
	check(not player.get("controls_enabled"), "the scene runs: no control")
	check((nest.get("_orbs") as Array).size() >= 10, "glowing orbs float in the hall")
	check(await wait_until(func() -> bool: return (nest.get("_feather") as Sprite3D).visible, 4.0), "a feather falls from the sky")
	var material: StandardMaterial3D = nest.get("_nest_material")
	check(await wait_until(func() -> bool: return material.emission_energy_multiplier > 0.5, 6.0), "the nest lights up")
	check(await wait_until(func() -> bool: return float((nest.get("_bolt_light") as OmniLight3D).light_energy) > 1.0, 3.0), "lightning strikes")
	check(await wait_until(func() -> bool: return (nest.get("_scene_griffin") as Sprite3D).visible, 3.0), "the Greif wakes in the nest")
	check(await wait_until(func() -> bool: return nest.get("griffin") != null, 8.0), "after its screech the fight begins")
	var griffin: Node3D = nest.get("griffin")
	check_eq(String(griffin.get("id")), "griffin", "the Greif fights")
	check(await wait_until(func() -> bool: return bool(player.get("controls_enabled")), 3.0), "then the player may move")
	player.set("invulnerable", 999.0)
	var brain: Object = griffin.get("_brain")
	brain.set("_wait", 99.0)

	# Claw cut on the floor: one sickle.
	griffin.call("move_to", nest.global_position + Vector3(0, 0, -6.0))
	player.global_position = nest.global_position + Vector3(0, 0, 5.0)
	brain.set("_attack", "claw_slash")
	brain.call("_start", Vector3.BACK)
	check_eq(_count_slashes(), 1, "on the floor: one cut")
	await wait_until(func() -> bool: return String(brain.get("_attack")).is_empty(), 3.0)

	# Dive from above: up, red circle, down onto the player, hurts a lot.
	player.set("invulnerable", 0.0)
	run_state.set("health", 40)
	var health: int = int(run_state.get("health"))
	player.global_position = nest.global_position + Vector3(3.0, 0, 3.0)
	var spot: Vector3 = player.global_position
	brain.set("_attack", "talon_dive")
	brain.call("_start", Vector3.BACK)
	check(await wait_until(func() -> bool: return float(griffin.get("_jump_y")) > 3.0, 1.5), "it flies up")
	check(await wait_until(func() -> bool: return float(brain.get("_step")) >= 2.0, 3.0), "it swoops down")
	check(Vector2(griffin.global_position.x - spot.x, griffin.global_position.z - spot.z).length() < 1.0, "onto the player")
	check(health - int(run_state.get("health")) >= 3, "claws first: a lot of damage (%d halves)" % (health - int(run_state.get("health"))))
	player.set("invulnerable", 999.0)
	await wait_until(func() -> bool: return String(brain.get("_attack")).is_empty(), 3.0)

	# Phase 2: up in the air, three cuts quickly one after the other.
	griffin.set("hp", float(griffin.get("max_hp")) * 0.45)
	check(await wait_until(func() -> bool: return int(brain.get("phase")) == 2, 3.0), "below half: phase 2")
	brain.set("_wait", 99.0)
	check(await wait_until(func() -> bool: return float(griffin.get("_jump_y")) > 3.0, 4.0), "it flies up and stays there")
	brain.set("_attack", "claw_slash")
	brain.call("_start", Vector3.BACK)
	check_eq(_count_slashes(), 3, "in the air: three cuts")
	await create_timer(1.0).timeout
	check(float(griffin.get("_jump_y")) > 3.0, "still up in the air after its cuts")


func _count_slashes() -> int:
	var wanted: Script = script("res://scenes/actors/boss_slash.gd")
	var count: int = 0
	for child: Node in (dungeon.get("effects") as Node).get_children():
		if child.get_script() == wanted and not child.is_queued_for_deletion():
			count += 1
	return count

extends "res://assets/_reference/_lib/base_test.gd"
## Drachenhort (data/dragon_hoard.json, DragonHoard, enemies.json "hoard_dragon"): the end hall of
## the Glutschlund. The waking scene plays (eye, rise, the gold flies through the hall, a few real
## coin piles), then the fight's dragon with its glow stands there. Its attacks: fire_breath (the
## glow climbs, then the fire), dragon_flight (up, down on the marked spot, dazed), lava_fissure
## (a crack runs at the player, fire shoots up). Phase 2: cracks in the floor. Phase 3: the marked
## plates break away; standing over a hole is death, a good plate carries the player.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "vulkan")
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
	check_eq(String((script("res://scripts/core/content.gd").call("dungeon") as Dictionary).get("end_room", "")), "dragon_hoard", "the Glutschlund ends in the Drachenhort")

	dungeon.call("enter_dragon_hoard")
	var hoard: Node3D = dungeon.get("hoard")
	check(hoard != null and dungeon.call("in_dragon_hoard"), "into the Drachenhort")
	check(dungeon.call("in_end_hall"), "it is an end hall")
	check(not player.get("controls_enabled"), "the scene runs: no control")
	check(await wait_until(func() -> bool: return float((hoard.get("_eye") as Sprite3D).modulate.a) > 0.5, 8.0), "an eye opens in the gold")
	check(await wait_until(func() -> bool: return (hoard.get("_scene_dragon") as Sprite3D).visible, 4.0), "the dragon rises")
	check(await wait_until(func() -> bool: return hoard.get("dragon") != null, 10.0), "after the roar the fight begins")
	check((hoard.get("_gold") as Node3D).get_child_count() >= 20, "the gold lies all over the hall")
	var coin_piles: int = 0
	for pickup: Variant in (hoard.get("loot") as Array):
		if is_instance_valid(pickup):
			coin_piles += 1
	check(coin_piles >= 3, "a few piles are real coins (%d)" % coin_piles)
	var dragon: Node3D = hoard.get("dragon")
	check(dragon.get_node_or_null("DragonGlow") != null, "the dragon glows")
	check(await wait_until(func() -> bool: return bool(player.get("controls_enabled")), 3.0), "then the player may move")
	# The scene gives the usual short protection at its end; the test wants the player unharmed.
	player.set("invulnerable", 999.0)
	var brain: Object = dragon.get("_brain")
	brain.set("_wait", 99.0)

	# Fire breath: the glow climbs, then the fire.
	var glow: Node = dragon.get_node("DragonGlow")
	brain.set("_attack", "fire_breath")
	brain.call("_start", Vector3.BACK)
	await create_timer(0.1).timeout
	check(float(glow.get("reveal")) < 0.5, "the glow starts at the belly")
	check(await wait_until(func() -> bool: return float(glow.get("reveal")) > 0.95, 2.0), "and climbs to the mouth")
	check(_count("EnemyBeam") > 0, "fire comes out")
	await wait_until(func() -> bool: return String(brain.get("_attack")).is_empty(), 4.0)

	# Flight: up, down onto the marked spot, dazed.
	player.global_position = hoard.global_position + Vector3(-4.0, 0, 3.0)
	brain.set("_attack", "dragon_flight")
	brain.call("_start", Vector3.BACK)
	check(await wait_until(func() -> bool: return float(dragon.get("_jump_y")) > 5.0, 2.0), "it flies up")
	# High up its picture leans down towards the player (enemies.json "air_tilt").
	check(float(dragon.get("_tilt_now")) > 0.3, "up in the air it leans towards the player (%.2f)" % float(dragon.get("_tilt_now")))
	check(await wait_until(func() -> bool: return float(brain.get("_turn")) >= 3.0, 3.0), "it drops burning rocks from up there")
	var marked: Vector3 = player.global_position
	check(await wait_until(func() -> bool: return float(brain.get("_step")) >= 2.0, 5.0), "it crashes down")
	await physics_frame
	check(float(dragon.get("_tilt_now")) < 0.01, "on the floor it stands upright again")
	check(Vector2(dragon.global_position.x - marked.x, dragon.global_position.z - marked.z).length() < 1.5, "onto the marked spot")
	check(float(dragon.get("stun_left")) > 0.0, "and lies dazed")
	await wait_until(func() -> bool: return String(brain.get("_attack")).is_empty(), 3.0)

	# Spray: two fans one after the other ("spray_volleys").
	dragon.call("move_to", hoard.global_position + Vector3(0, 0, -5.0))
	player.global_position = hoard.global_position + Vector3(0, 0, 4.0)
	await physics_frame
	var shots_before: int = _count("EnemyShot")
	brain.set("_attack", "spray")
	brain.call("_start", Vector3.BACK)
	var fan: int = int(dragon.get("data").get("spray", 1))
	check_eq(_count("EnemyShot") - shots_before, fan, "the first fan")
	# (Counted by the brain: shots of the first fan may already be gone at the wall.)
	check(await wait_until(func() -> bool: return float(brain.get("_turn")) >= 2.0, 1.0), "then a second fan")
	await wait_until(func() -> bool: return String(brain.get("_attack")).is_empty(), 2.0)

	# Fissure: a crack runs at the player, fire shoots up and hurts.
	dragon.call("move_to", hoard.global_position + Vector3(0, 0, -5.0))
	player.global_position = hoard.global_position + Vector3(0, 0, 3.0)
	player.set("invulnerable", 0.0)
	# The Glutschlund hurts a lot: enough life to survive one burn.
	run_state.set("health", 40)
	var health: int = int(run_state.get("health"))
	brain.set("_attack", "lava_fissure")
	brain.call("_start", Vector3.BACK)
	check(await wait_until(func() -> bool: return _count("FireFissure") > 0, 1.5), "a crack races over the floor")
	check(await wait_until(func() -> bool: return int(run_state.get("health")) < health, 3.0), "fire shoots up along it and hurts")
	player.set("invulnerable", 999.0)
	await wait_until(func() -> bool: return String(brain.get("_attack")).is_empty(), 3.0)

	# Phase 2: cracks in the floor.
	var max_hp: float = float(dragon.get("max_hp"))
	dragon.set("hp", max_hp * 0.45)
	check(await wait_until(func() -> bool: return int(brain.get("phase")) == 2, 3.0), "below half: rage")
	brain.set("_wait", 99.0)
	check(await wait_until(func() -> bool: return (hoard.get("_cracks") as Node3D).get_child_count() > 10, 3.0), "cracks open in the floor")

	# Phase 3: the floor breaks.
	dragon.set("hp", max_hp * 0.2)
	check(await wait_until(func() -> bool: return int(brain.get("phase")) == 3, 3.0), "below a quarter: phase 3")
	brain.set("_wait", 99.0)
	check(await wait_until(func() -> bool: return not (hoard.get("collapsed") as Dictionary).is_empty(), 5.0), "the floor breaks away")
	check(dragon.get("pinned"), "the dragon stays on its perch")
	# On a good plate: safe.
	player.global_position = hoard.global_position + (hoard.call("reward_spot") as Vector3)
	for i in 20:
		await physics_frame
	check(not run_state.call("is_dead"), "a good plate carries the player")
	# Over a hole: into the lava, dead.
	var hole: Vector2i = (hoard.get("collapsed") as Dictionary).keys()[0]
	player.global_position = hoard.global_position + (hoard.call("plate_center", hole) as Vector3)
	check(await wait_until(func() -> bool: return bool(run_state.call("is_dead")), 3.0), "falling into the lava is death")


func _count(class_label: String) -> int:
	var count: int = 0
	var effects: Node = dungeon.get("effects")
	var scripts := {"EnemyBeam": "res://scenes/actors/enemy_beam.gd", "FireFissure": "res://scenes/objects/fire_fissure.gd", "EnemyShot": "res://scenes/actors/enemy_shot.gd"}
	var wanted: Script = script(String(scripts[class_label]))
	for child: Node in effects.get_children():
		if child.get_script() == wanted:
			count += 1
	return count

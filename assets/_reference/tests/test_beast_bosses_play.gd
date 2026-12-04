extends "res://assets/_reference/_lib/base_test.gd"
## Rattenkönig: grates in the floor (RatSewers), he dives into one and comes out of another;
## his cheese (BossCheese) lures the rats, a shot knocks it away. Riesenkeiler: the rage
## (BoarRage) - hits bounce off, three rushes, the last into a wall: dazed; furrows stay.
## Sumpfhydra: the body cannot be hurt, the heads can (HydraBody); a head grows back with less
## life; all heads down at once = the hydra dies.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var room: Node3D


func run() -> void:
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	player.set("invulnerable", 999.0)
	await _sewers()
	await _cheese()
	await _rage()
	await _hydra()


func _find_effect(path: String) -> Node:
	var wanted: Script = script(path)
	for child: Node in (dungeon.get("effects") as Node).get_children():
		if child.get_script() == wanted and not child.is_queued_for_deletion():
			return child
	return null


func _sewers() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 3.5)
	var boss: Node3D = dungeon.call("spawn_enemy", "rat_king", room.global_position + Vector3(0, 0, -2.0))
	await physics_frame
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	var sewers: Node = brain.get("sewers")
	check(sewers != null, "grates lie in his room")
	check_eq((sewers.call("spots") as Array).size(), 3, "three grates")
	brain.set("_attack", "sewer_dive")
	brain.call("_start", Vector3.BACK)
	check(await wait_until(func() -> bool: return bool(boss.get("hidden_phase")), 2.0), "he dives into a grate")
	var entry: Vector3 = sewers.call("entry_spot")
	check(await wait_until(func() -> bool: return not bool(boss.get("hidden_phase")), 4.0), "and comes up again")
	var exit: Vector3 = sewers.call("exit_spot")
	check(entry.distance_to(exit) > 1.0, "out of another grate")
	check(Vector2(boss.global_position.x - exit.x, boss.global_position.z - exit.z).length() < 0.6, "right at that grate")
	boss.call("die_now")
	await create_timer(0.5).timeout


func _cheese() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 3.5)
	var boss: Node3D = dungeon.call("spawn_enemy", "rat_king", room.global_position + Vector3(-4.0, 0, -3.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	var rats: Array = []
	for i in 2:
		rats.append(dungeon.call("spawn_enemy", "rat", room.global_position + Vector3(4.0, 0, -3.0 + i)))
	brain.set("_attack", "cheese")
	brain.call("_start", Vector3.BACK)
	var cheese: Node3D = _find_effect("res://scenes/objects/boss_cheese.gd") as Node3D
	check(cheese != null, "he throws a cheese")
	check(await wait_until(func() -> bool: return bool(cheese.call("landed")), 2.0), "it lands")
	await physics_frame
	await physics_frame
	var lured: int = 0
	for rat: Variant in rats:
		if is_instance_valid(rat) and int((rat as Object).get("lure_id")) == cheese.get_instance_id():
			lured += 1
	check_eq(lured, 2, "the rats run to the cheese")
	var before: Vector3 = cheese.global_position
	var hit: bool = bool(script("res://scenes/objects/shot_target.gd").call("hit_any", self, before + Vector3(0, 0.2, 0), 0.2, 3.0, Vector3(-8.0, 0, 0)))
	check(hit, "a shot hits the cheese")
	await create_timer(0.5).timeout
	check(cheese.global_position.distance_to(before) > 1.5, "it is knocked away")
	boss.call("die_now")
	await create_timer(0.5).timeout


func _rage() -> void:
	player.global_position = room.global_position + Vector3(3.0, 0, 2.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "giant_wild_boar", room.global_position + Vector3(-3.0, 0, -1.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	brain.set("_attack", "rage_charge")
	brain.call("_start", Vector3.RIGHT)
	check(bool(boss.get("raging")), "he rages")
	var hp: float = float(boss.get("hp"))
	boss.call("take_damage", 10.0, Vector3.ZERO, false)
	check_eq(float(boss.get("hp")), hp, "raging, hits bounce off")
	var rage: Object = brain.get("rage")
	check(await wait_until(func() -> bool: return int(rage.call("charge_index")) >= 2, 8.0), "he rushes again and again")
	check(await wait_until(func() -> bool: return not bool(boss.get("raging")), 8.0), "the last rush ends at a wall")
	check(float(boss.get("stun_left")) > 0.5, "dazed after it")
	var furrows: int = 0
	for hazard: Variant in (room.get("hazards") as Array):
		if is_instance_valid(hazard) and String(((hazard as Object).get("data") as Dictionary).get("name", "")) == "Furche":
			furrows += 1
	check(furrows >= 2, "his rushes tore up furrows (%d)" % furrows)
	boss.call("take_damage", 10.0, Vector3.ZERO, false)
	check(float(boss.get("hp")) < hp, "now he can be hurt")
	boss.call("die_now")
	await create_timer(0.5).timeout


func _hydra() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 4.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "swamp_hydra", room.global_position + Vector3(0, 0, -1.5))
	await physics_frame
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	var hydra: Object = brain.get("hydra")
	check(hydra != null, "the hydra has heads")
	var heads: Array = hydra.call("heads")
	check_eq(heads.size(), 3, "three heads")
	var jobs: Array = []
	for head: Variant in heads:
		jobs.append(String(((head as Object).get("data") as Dictionary).get("head", "")))
	check(jobs.has("spit") and jobs.has("bite") and jobs.has("call"), "each head has its own job")
	var hp: float = float(boss.get("hp"))
	boss.call("take_damage", 50.0, Vector3.ZERO, false)
	await physics_frame
	check_eq(float(boss.get("hp")), hp, "the body cannot be hurt")
	# One head off: the bar goes down, it grows back with less life.
	var first: Object = heads[0]
	var full: float = float(first.get("max_hp"))
	var id: String = String(first.get("id"))
	first.call("take_damage", 9999.0, Vector3.ZERO, false)
	await physics_frame
	await physics_frame
	check_eq((hydra.call("heads") as Array).size(), 2, "a head is off")
	check(float(boss.get("hp")) < hp, "the life bar went down")
	check(float(hydra.call("regrow_left")) > 5.0, "it grows back after a while")
	for slot: Dictionary in (hydra.get("_slots") as Array):
		if float(slot["left"]) >= 0.0:
			slot["left"] = 0.2
	check(await wait_until(func() -> bool: return (hydra.call("heads") as Array).size() == 3, 1.0), "the head grew back")
	for head: Variant in hydra.call("heads"):
		if String((head as Object).get("id")) == id:
			check(float((head as Object).get("max_hp")) < full, "with less life than before")
	# All at once: the hydra dies.
	for head: Variant in hydra.call("heads"):
		(head as Object).call("take_damage", 9999.0, Vector3.ZERO, false)
	await physics_frame
	await physics_frame
	check(not bool(boss.get("alive")), "all heads down at once: the hydra dies")
	await create_timer(0.5).timeout

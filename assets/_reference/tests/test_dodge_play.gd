extends "res://assets/_reference/_lib/base_test.gd"
## Dodging (Shift, Dodge, Player): everybody has it from the start, it moves about dodge_range
## metres, nothing hits meanwhile, then it takes dodge_wait seconds; items, skills and gear change
## it; a hit dodged at the last moment starts the counter (skill Konter); a snare stops it.

var dungeon: Node
var player: Node3D
var run_state: Object
var narrow: int = 0


func run() -> void:
	_rules()
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	player.connect("narrowly_dodged", func() -> void: narrow += 1)
	var stats: Object = run_state.get("stats")
	var dodge: Object = player.get("dodge")
	var health: int = int(run_state.get("health"))

	# The step: about dodge_range metres, safe meanwhile.
	var before: Vector3 = player.global_position
	await _press()
	check(player.call("is_dodging"), "Shift: a step, without any item")
	player.call("take_hit", 2, "enemy:rat")
	check_eq(int(run_state.get("health")), health, "nothing hits while dodging")
	check_eq(narrow, 1, "and it counts as dodged at the last moment")
	player.call("take_hit", 2, "enemy:rat")
	check_eq(narrow, 1, "once per step")
	check(await wait_until(func() -> bool: return not player.call("is_dodging"), 1.0), "the step ends")
	for i in 20:
		await physics_frame
	var moved: float = before.distance_to(player.global_position)
	var wanted: float = float(stats.get("dodge_range"))
	check(moved > wanted * 0.8 and moved < wanted + 1.0, "it goes about %.1f m (%.2f)" % [wanted, moved])

	# Not ready: no second step at once.
	check(not dodge.call("can_dodge"), "then it has to come back")
	await _press()
	check(not player.call("is_dodging"), "no second step at once")
	check(await wait_until(func() -> bool: return dodge.call("can_dodge"), float(stats.get("dodge_wait")) + 0.5), "ready again after dodge_wait")

	# A snare holds: no step, and none is used up.
	player.call("hold", 0.4)
	await _press()
	check(not player.call("is_dodging") and dodge.call("can_dodge"), "no step out of a snare, none is lost")
	await wait_until(func() -> bool: return not player.call("is_held"), 1.0)

	# Windläufer-Stiefel: two in a row.
	run_state.call("add_item", "windlaeufer")
	check_eq(int((run_state.get("stats") as Object).get("dodge_charges")), 2, "the boots give a second step")
	check(await wait_until(func() -> bool: return int(dodge.get("ready")) == 2, 3.0), "both are ready")
	await _press()
	check(await wait_until(func() -> bool: return not player.call("is_dodging"), 1.0), "first step over")
	await _press()
	check(player.call("is_dodging"), "the second one right after it")

	# Counter: more damage for a while after a narrow dodge.
	(run_state.get("gear_sources") as Array).append({"stats": {"counter": 0.5}})
	run_state.call("compute_stats")
	var damage: float = float((run_state.get("stats") as Object).get("damage"))
	player.call("take_hit", 1, "enemy:rat")
	check_near(float((run_state.get("stats") as Object).get("damage")), damage * 1.5, "Konter: +50 % damage")
	check(await wait_until(func() -> bool: return absf(float((run_state.get("stats") as Object).get("damage")) - damage) < 0.01, 4.0), "and it ends again")
	var row: Control = scene.get_node("HUD").get("_dodge_icon")
	check(row != null and row.visible, "the HUD shows the dodge")


## The rules alone: values from the data, skill and gear types make it better.
func _rules() -> void:
	var stats_script: Script = script("res://scripts/systems/shot_stats.gd")
	var base: Dictionary = (script("res://scripts/core/content.gd").call("player") as Dictionary).get("stats", {})
	for key: String in ["dodge_wait", "dodge_range", "dodge_charges"]:
		check(base.has(key), "player.json has %s" % key)
	var stats: Object = stats_script.call("from_base", base)
	stats.call("apply_mults", {"dodge_wait_mult": 0.5})
	check_near(float(stats.get("dodge_wait")), float(base["dodge_wait"]) * 0.5, "a mult makes the pause shorter")
	stats.call("apply_adds", {"dodge_charges": 9})
	stats.call("clamp_to", {"dodge_charges_max": 3})
	check_eq(int(stats.get("dodge_charges")), 3, "at most dodge_charges_max steps")


func _press() -> void:
	Input.action_press(&"dash")
	await physics_frame
	await physics_frame
	Input.action_release(&"dash")

extends "res://assets/_reference/_lib/base_test.gd"
## Death summary: every hit remembers what it came from (RunState.last_hit_cause, "enemy:<id>",
## "trap", "lava" …). The end screen names the killer, what was lost outside the safe place, the
## time and a new record; Egon comments the death once at the next visit (story.json death_lines).

var scene: Node


func run() -> void:
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(5)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var player: Node3D = scene.get_node("%Player") as Node3D

	# Texts for the causes.
	run_state.set("last_hit_cause", "trap")
	check_eq(run_state.call("death_cause_text"), "eine Falle", "a trap")
	run_state.set("last_hit_cause", "lava")
	check_eq(run_state.call("death_cause_text"), "der Lavasee", "the lava")

	# Some loot outside the safe place, then a rat kills the player.
	var bag: Object = run_state.get("bag")
	bag.call("add", "rat_fur", 1)
	bag.call("add", "gold", 7)
	run_state.set("health", 1)
	player.set("invulnerable", 0.0)
	player.call("take_hit", 2, "enemy:rat")
	check(run_state.call("is_dead"), "the rat killed the player")
	var end_screen: Node = scene.get_node("EndScreen")
	check(await wait_until(func() -> bool: return bool(end_screen.visible), 4.0), "the end screen opens")
	var text: String = String((end_screen.get("_summary") as Label).text) + "\n" + String((end_screen.get("_summary_right") as Label).text)
	check(text.contains("Getötet von: Ratte"), "it names the killer")
	check(text.contains("Verloren: 7 Gold, 1 Beute"), "and what was lost (%s)" % text.replace("\n", " | "))
	check(text.contains("Zeit:"), "and the time")
	check_eq(meta.call("last_death_cause"), "enemy:rat", "Egon will know what killed you")
	get_root_tree_paused_off()
	scene.queue_free()
	await process_frame

	# Egon comments it at the next visit, once.
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	check(String(shop.call("death_line", "enemy:rat")).contains("Ratte"), "Egon names the rat")
	check(String(shop.call("death_line", "trap")).contains("Falle"), "and the trap")
	check(String(shop.call("death_line", "enemy:hoard_dragon")).contains("Boss"), "a boss has its own line")
	check(String(meta.call("last_death_cause")).is_empty(), "only once")
	shop.queue_free()
	await process_frame


func get_root_tree_paused_off() -> void:
	paused = false

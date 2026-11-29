extends "res://assets/_reference/_lib/base_test.gd"
## Effects on enemies (player.json effects.status_flags: burn, poison, freeze …) are never sure:
## every item with one gives status_chance (10 %) per shot; the same effect from two items
## stacks (19 %); every point of luck adds luck_chance (4 %). Other chances (dodge) stay as given.


func run() -> void:
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(5)
	run_state.set("record_progress", false)
	var stats: Object = run_state.get("stats")
	check(is_equal_approx(float(stats.call("chance", "burn")), 0.0), "no burning at first")
	run_state.call("add_item", "brandoel")
	stats = run_state.get("stats")
	check(not stats.call("has", "burn"), "Brandöl: burning is no longer sure")
	check(is_equal_approx(float(stats.call("chance", "burn")), 0.1), "Brandöl: 10 % per shot")
	run_state.call("add_item", "feuerstab")
	stats = run_state.get("stats")
	check(is_equal_approx(float(stats.call("chance", "burn")), 0.19), "a second burning item: 19 %")
	run_state.call("add_item", "hexenkessel")
	stats = run_state.get("stats")
	check(is_equal_approx(float(stats.call("chance", "poison")), 0.1), "Hexenkessel: poison 10 % too (not 20)")
	run_state.call("add_item", "schattenmantel")
	stats = run_state.get("stats")
	var dodge: float = float((script("res://scripts/core/content.gd").call("item", "schattenmantel") as Dictionary).get("chance", {}).get("dodge", 0.0))
	check(is_equal_approx(float(stats.call("chance", "dodge")), dodge + float(stats.get("luck")) * 0.04), "dodging keeps its own chance")
	var before: float = float(stats.call("chance", "burn"))
	stats.set("luck", float(stats.get("luck")) + 2.0)
	check(is_equal_approx(float(stats.call("chance", "burn")), before + 0.08), "two points of luck: +8 %")
	var hits: int = 0
	seed(7)
	stats.set("luck", 0.0)
	for i in 2000:
		if (stats.call("roll_flags") as Dictionary).has("burn"):
			hits += 1
	check(hits > 280 and hits < 480, "about 19 %% of the shots burn (%d of 2000)" % hits)
	check(not String(script("res://scripts/systems/shot_stats.gd").call("status_text", "brandoel")).is_empty(), "the item text tells the chance")
	check(String(script("res://scripts/systems/shot_stats.gd").call("status_text", "schattenmantel")).is_empty(), "not for other items")

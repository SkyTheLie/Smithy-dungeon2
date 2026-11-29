extends "res://assets/_reference/_lib/base_test.gd"
## DPS meter, top middle of the HUD: damage to enemies (Dungeon.enemy_damaged) of the last
## window seconds per second (data/player.json dps_meter); more DPS = a higher tier (Kupfer ...
## Kristall) with its colour; after the window without hits it falls back to 0 and dims.


func run() -> void:
	var rules: Dictionary = (script("res://scripts/core/content.gd").call("player") as Dictionary).get("dps_meter", {})
	var tiers: Array = rules.get("tiers", [])
	check(tiers.size() >= 5, "at least Kupfer to Gold")
	for i in range(1, tiers.size()):
		check(float(tiers[i][0]) > float(tiers[i - 1][0]), "tiers ascend (%s)" % tiers[i][1])

	var game: Node = root.get_node("Game")
	game.set("run", script("res://scripts/systems/run_state.gd").new(5))
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var dungeon: Node = scene.get_node("%Dungeon")
	var meter: Label = scene.get_node("HUD").call("get_dps_meter")
	check(meter != null and meter.visible, "the meter is in the HUD")
	check_eq(float(meter.call("get_dps")), 0.0, "no hits: 0 DPS")
	check(meter.modulate.a < 1.0, "dim while nothing is hit")
	check(meter.text.contains("Kupfer"), "starts at Kupfer (%s)" % meter.text)
	var copper: Color = meter.get_theme_color("font_color")

	# A few small hits: Kupfer, bright.
	dungeon.emit_signal("enemy_damaged", null, 1.0, false)
	check(float(meter.call("get_dps")) > 0.0, "a hit counts")
	check_eq(meter.modulate.a, 1.0, "bright while hitting")
	# Many strong hits: the highest tier, another colour.
	for i in 20:
		dungeon.emit_signal("enemy_damaged", null, 10.0, false)
	check_eq(int(meter.call("get_tier")), tiers.size() - 1, "lots of damage: the highest tier")
	check(meter.text.contains("DPS"), "shows DPS (%s)" % meter.text)
	check(meter.get_theme_color("font_color") != copper, "a higher tier has another colour")

	# The window passes without hits: back to 0.
	check(await wait_until(func() -> bool: return float(meter.call("get_dps")) == 0.0, float(rules.get("window", 3.0)) + 1.0), "after the window: 0 again")
	check_eq(int(meter.call("get_tier")), 0, "and Kupfer again")

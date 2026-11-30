extends "res://assets/_reference/_lib/base_test.gd"
## DPS meter, top middle of the HUD: damage to enemies (Dungeon.enemy_damaged) per second over the
## last window seconds; it shows the highest value of the fight (data/player.json dps_meter), a
## higher tier (Kupfer ... Kristall) has its colour, sound and stronger look; reset_after seconds
## without damage: back to 0 and dim.


func run() -> void:
	var rules: Dictionary = (script("res://scripts/core/content.gd").call("player") as Dictionary).get("dps_meter", {})
	var tiers: Array = rules.get("tiers", [])
	var sounds: Dictionary = (script("res://scripts/core/content.gd").call("get_file", "audio") as Dictionary).get("sounds", {})
	check(tiers.size() >= 5, "at least Kupfer to Gold")
	for i in tiers.size():
		var tier: Dictionary = tiers[i]
		if i > 0:
			check(float(tier["from"]) > float(tiers[i - 1]["from"]), "tiers ascend (%s)" % tier["name"])
			check(not (tier.get("sounds", []) as Array).is_empty(), "%s has a sound" % tier["name"])
			check(int(tier.get("size", 0)) >= int(tiers[i - 1].get("size", 0)), "%s is not smaller" % tier["name"])
		for entry: Variant in tier.get("sounds", []):
			check(sounds.has(String((entry as Array)[0])), "sound %s is in audio.json" % (entry as Array)[0])

	var game: Node = root.get_node("Game")
	game.set("run", script("res://scripts/systems/run_state.gd").new(5))
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var dungeon: Node = scene.get_node("%Dungeon")
	var meter: Control = scene.get_node("HUD").call("get_dps_meter")
	check(meter != null and meter.visible, "the meter is in the HUD")
	check_eq(float(meter.call("get_dps")), 0.0, "no hits: 0 DPS")
	check(float(meter.call("get_alpha")) < 1.0, "dim while nothing is hit")
	check(String(meter.call("get_text")).contains("Kupfer"), "starts at Kupfer (%s)" % meter.call("get_text"))
	var copper: Color = meter.call("get_colour")

	# A small hit: Kupfer, bright.
	dungeon.emit_signal("enemy_damaged", null, 1.0, false)
	check(float(meter.call("get_dps")) > 0.0, "a hit counts")
	check_eq(float(meter.call("get_alpha")), 1.0, "bright while hitting")
	# Many strong hits: the highest tier, another colour.
	for i in 20:
		dungeon.emit_signal("enemy_damaged", null, 10.0, false)
	var peak: float = float(meter.call("get_dps"))
	check_eq(int(meter.call("get_tier")), tiers.size() - 1, "lots of damage: the highest tier")
	check(String(meter.call("get_text")).contains("DPS"), "shows DPS (%s)" % meter.call("get_text"))
	check(meter.call("get_colour") != copper, "a higher tier has another colour")
	# A weak hit after the burst does not lower what is shown: the highest value stays.
	dungeon.emit_signal("enemy_damaged", null, 0.5, false)
	check(float(meter.call("get_dps")) >= peak, "the highest DPS stays")
	check(await wait_until(func() -> bool: return String(meter.call("get_text")).contains(str(roundi(peak))), 2.0), "the number counts up to the peak (%s)" % meter.call("get_text"))

	# reset_after seconds without hits: back to 0 (well before the window would run out).
	var reset_after: float = float(rules.get("reset_after", 1.5))
	check(reset_after < float(rules.get("window", 3.0)), "resets before the window")
	check(await wait_until(func() -> bool: return float(meter.call("get_dps")) == 0.0, reset_after + 0.5), "after reset_after: 0 again")
	check_eq(int(meter.call("get_tier")), 0, "and Kupfer again")
	check(float(meter.call("get_alpha")) < 1.0, "and dim")

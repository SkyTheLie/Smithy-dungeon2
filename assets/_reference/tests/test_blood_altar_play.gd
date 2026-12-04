extends "res://assets/_reference/_lib/base_test.gd"
## The Blutaltar in the sacrifice room of the first floor (floors.json "sacrifice"): talking to it
## works only near it; blood costs a whole heart and never kills; loot is taken by its gold value,
## gold and gear are not; blood fills only the bowl, loot only the basket; at the secret threshold
## both are empty, the altar starts at 0 again and a tier (small / medium / large, 60/30/10)
## gives its reward; the bag opens as the altar's window.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var extra: Object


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
	extra = dungeon.get("extra_rooms")
	var cell: Vector2i = (dungeon.get("layout") as Object).call("cell_of", "sacrifice")
	check(cell != Vector2i(-1, -1), "floor 1 has a sacrifice room")
	if cell == Vector2i(-1, -1):
		return
	check(not extra.call("near_altar"), "far away: the altar cannot be talked to")
	dungeon.call("teleport_to_cell", cell)
	await physics_frame
	await physics_frame
	var altar: Node3D = extra.get("altar")
	check(altar != null, "the room has a Blutaltar")
	player.global_position = altar.global_position + Vector3(0, player.global_position.y, 1.6)
	check(extra.call("near_altar"), "in front of it: F talks to it")
	await _blood()
	_loot()
	await _rewards()
	_window()


func _blood() -> void:
	run_state.set("health", 8)
	run_state.set("blue", 0)
	player.set("invulnerable", 0.0)
	var threshold: float = extra.get("threshold")
	extra.set("threshold", 10000.0)
	check(extra.call("offer_blood"), "blood is offered")
	check_eq(int(run_state.get("health")), 6, "it costs a whole heart")
	check_eq(float(extra.get("favour")), float(extra.call("heart_favour")), "a heart gives heart_favour")
	run_state.set("health", 2)
	check(not extra.call("offer_blood"), "with one heart left it does not cut")
	check_eq(int(run_state.get("health")), 2, "and it never kills")
	run_state.set("health", 8)
	extra.set("threshold", threshold)
	extra.set("favour", 0.0)
	await physics_frame


func _loot() -> void:
	var bag: Object = run_state.get("bag")
	extra.set("threshold", 10000.0)
	bag.call("add", "amber", 3)
	var index: int = _index_of(bag, "amber")
	check(index >= 0, "amber lies in the bag")
	var worth: int = int((script("res://scripts/core/content.gd").call("material", "amber") as Dictionary).get("value", 0))
	var count: int = int(bag.call("get_place", index).get("count", 1))
	var before: int = (bag.get("places") as Array).size()
	check_eq(float(extra.call("offer_loot", index)), float(worth * count), "loot gives its gold value as favour (whole stack)")
	check_eq((bag.get("places") as Array).size(), before - 1, "and that place is gone from the bag")
	bag.call("add", "gold", 20)
	var gold: int = _index_of(bag, "gold")
	check_eq(float(extra.call("loot_favour", gold)), 0.0, "gold is not taken")
	extra.set("favour", 0.0)


func _rewards() -> void:
	var altar: Node3D = extra.get("altar")
	var bag: Object = run_state.get("bag")
	# Loot fills only the basket, blood only the bowl; at the threshold both are empty again.
	extra.set("altar_rewards", 0)
	extra.set("favour", 0.0)
	extra.set("blood_favour", 0.0)
	extra.set("gift_favour", 0.0)
	extra.set("threshold", 100.0)
	extra.call("_show_fill")
	bag.call("add", "amber", 1)
	extra.call("offer_loot", _index_of(bag, "amber"))
	check(int(altar.get("basket_stage")) > 0, "loot fills the basket")
	check_eq(int(altar.get("fill_stage")), 0, "and not the bowl")
	player.set("invulnerable", 0.0)
	extra.set("favour", 0.0)
	extra.set("gift_favour", 0.0)
	extra.call("_show_fill")
	check_eq(int(altar.get("basket_stage")), 0, "(basket empty again for the next check)")
	extra.call("offer_blood")
	check(int(altar.get("fill_stage")) > 0, "blood fills the bowl")
	check_eq(int(altar.get("basket_stage")), 0, "and not the basket")
	bag.call("add", "amber", 1)
	extra.call("offer_loot", _index_of(bag, "amber"))
	extra.set("threshold", float(extra.get("favour")) + 1.0)
	player.set("invulnerable", 0.0)
	check(extra.call("offer_blood"), "blood again")
	check_eq(int(extra.get("altar_rewards")), 1, "the threshold (blood and loot together) gives a reward")
	check_eq(float(extra.get("favour")), 0.0, "the altar starts again at 0")
	check_eq(int(altar.get("basket_stage")), 0, "the basket is empty again")
	check_eq(int(altar.get("fill_stage")), 0, "the bowl is empty again")
	var span: Array = (script("res://scripts/core/content.gd").call("floors_extra", "sacrifice") as Dictionary)["threshold"]
	var low: float = float(span[0]) * float(script("res://scripts/core/content.gd").call("dungeon", "").get("altar_scale", 1.0))
	check(float(extra.get("threshold")) >= low, "a new secret threshold is rolled from the range")
	# Every tier: small gives no item, medium an item, large an item and a blue heart.
	var pedestals: int = get_nodes_in_group(&"item_pedestals").size()
	extra.call("_give_reward", "small")
	await physics_frame
	check_eq(get_nodes_in_group(&"item_pedestals").size(), pedestals, "small: no item")
	extra.call("_give_reward", "medium")
	await physics_frame
	check_eq(get_nodes_in_group(&"item_pedestals").size(), pedestals + 1, "medium: an item on a pedestal")
	var blue: int = int(run_state.get("blue"))
	extra.call("_give_reward", "large")
	await physics_frame
	check_eq(get_nodes_in_group(&"item_pedestals").size(), pedestals + 2, "large: an item on a pedestal")
	check(int(run_state.get("blue")) > blue, "large: and a blue heart")
	# The tiers come about 60 / 30 / 10.
	var counts: Dictionary = {"small": 0, "medium": 0, "large": 0}
	for i in 6000:
		var tier: String = extra.call("roll_tier")
		counts[tier] = int(counts[tier]) + 1
	check(absf(int(counts["small"]) / 6000.0 - 0.6) < 0.03, "small about 60 %% (%d)" % int(counts["small"]))
	check(absf(int(counts["medium"]) / 6000.0 - 0.3) < 0.03, "medium about 30 %% (%d)" % int(counts["medium"]))
	check(absf(int(counts["large"]) / 6000.0 - 0.1) < 0.02, "large about 10 %% (%d)" % int(counts["large"]))


func _window() -> void:
	var window: Object = scene.get("bag_window")
	run_state.set("health", 8)
	window.call("open_altar")
	check(bool(dungeon.get("offering")), "F at the altar: the bag is the altar's window")
	extra.set("threshold", 10000.0)
	player.set("invulnerable", 0.0)
	check(window.call("offer_blood"), "the knife button cuts")
	var bag: Object = run_state.get("bag")
	bag.call("add", "amber", 1)
	check(float(window.call("offer_loot", _index_of(bag, "amber"))) > 0.0, "a right click gives loot")
	window.call("close")
	check(not bool(dungeon.get("offering")), "closed: no altar window any more")


func _index_of(bag: Object, id: String) -> int:
	var places: Array = bag.get("places")
	for i in places.size():
		if String((places[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


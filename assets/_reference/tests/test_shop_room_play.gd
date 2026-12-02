extends "res://assets/_reference/_lib/base_test.gd"
## The shop room of a floor (Dungeon._build_shop, floors.json shop keeper_chance / kinds): only
## sometimes a merchant (an empty stall at most on one floor per run, max_empty_shops; the relic merchant too, max_per_run); then a Krämer (items on pedestals, not talked to), a relic merchant
## (several relics, does not buy) or a buyer (buys loot). And gold in the safe place of the bag:
## at most as much as the money box holds (Bag.safe_gold_limit = MetaState.box_limit).

var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	_gold_limit()
	await _merchants()


func _gold_limit() -> void:
	var bag: Object = script("res://scripts/systems/bag.gd").new()
	var limit: int = int(script("res://scripts/systems/meta_state.gd").call("box_limit"))
	check_eq(bag.get("safe_gold_limit"), limit, "the safe place holds as much gold as the money box")
	check(limit >= 200, "200 at first")
	var safe: Vector2i = bag.get("SAFE_ORIGIN")
	check(not bag.call("put_at", safe, "gold", limit + 1), "more than the limit does not go into the safe place")
	check(bag.call("put_at", safe, "gold", limit - 50), "less does")
	check_eq(bag.call("safe_gold_room"), 50, "room for 50 more")
	check(bag.call("put_at", Vector2i(0, 0), "gold", 120), "120 gold in the bag")
	var index: int = -1
	for i in int(bag.call("size")):
		var place: Dictionary = bag.call("get_place", i)
		if String(place["id"]) == "gold" and int(place["x"]) == 0:
			index = i
	check(bag.call("move_to", index, safe + Vector2i(1, 0), false), "dragging gold into the safe place moves what fits")
	check_eq(bag.call("safe_gold_room"), 0, "now the safe place is full of gold")
	check_eq(int(bag.call("count_of", "gold")), limit - 50 + 120, "no gold got lost")
	var outside: int = 0
	for i in int(bag.call("size")):
		if not bag.call("is_safe", i) and String((bag.call("get_place", i) as Dictionary)["id"]) == "gold":
			outside += int((bag.call("get_place", i) as Dictionary)["count"])
	check_eq(outside, 70, "the rest (70) stays in the bag")
	# Picking up: gold goes into the bag, never over the limit into the safe place.
	var full: Object = script("res://scripts/systems/bag.gd").new()
	full.set("safe_gold_limit", 10)
	var left: int = full.call("add", "gold", 999999)
	var in_safe: int = 0
	for i in int(full.call("size")):
		if full.call("is_safe", i) and String((full.call("get_place", i) as Dictionary)["id"]) == "gold":
			in_safe += int((full.call("get_place", i) as Dictionary)["count"])
	check(in_safe <= 10, "picked up gold keeps to the limit in the safe place (%d)" % in_safe)
	check(left > 0, "what does not fit stays on the floor")


func _merchants() -> void:
	var shop: Dictionary = script("res://scripts/core/content.gd").call("floors_extra", "shop")
	check_eq(float(shop.get("keeper_chance", 0.0)), 0.5, "half of the shop rooms have a merchant")
	for kind: String in ["items", "relics", "buyer"]:
		check((shop.get("kinds", {}) as Dictionary).has(kind), "merchant kind %s" % kind)
		check(ResourceLoader.exists(String(((shop.get("kinds", {}) as Dictionary).get(kind, {}) as Dictionary).get("keeper", ""))), "%s has a picture" % kind)
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	# Floor 2: the first floor is small (no shop room, floors.json).
	run_state.set("floor_index", 1)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	var layout: Object = dungeon.get("layout")
	var shop_cell: Vector2i = layout.call("cell_of", "shop")
	check(shop_cell != Vector2i(-1, -1), "the second floor has a shop room")
	if shop_cell == Vector2i(-1, -1):
		return
	# Many floors (other seeds): sometimes nobody, sometimes each kind.
	var seen: Dictionary = {}
	for seed_value in 60:
		run_state.set("seed_value", seed_value)
		dungeon.call("open_shop", "")
		seen[String(dungeon.get("merchant_kind"))] = int(seen.get(String(dungeon.get("merchant_kind")), 0)) + 1
	check(int(seen.get("", 0)) > 10, "often nobody is there (%d of 60)" % int(seen.get("", 0)))
	check(seen.has("items") and seen.has("buyer"), "the Krämer and the buyer come (%s)" % str(seen))
	check(seen.has("relics") or seen.get("buyer", 0) > seen.get("items", 0), "the relic merchant comes (or the buyer instead, when nothing was found yet)")
	# Only one floor per run has an empty stall (shop max_empty_shops).
	check_eq(int(shop.get("max_empty_shops", 0)), 1, "one empty stall per run at most")
	check_eq(int(((shop.get("kinds", {}) as Dictionary).get("relics", {}) as Dictionary).get("max_per_run", 0)), 1, "one relic merchant per run at most")
	var rules: Object = script("res://scripts/systems/run_state.gd").new(1)
	check(rules.call("shop_floor_open", "", 2, 1), "the first empty stall is allowed")
	rules.call("note_shop_floor", "", 2)
	check(rules.call("shop_floor_open", "", 2, 1), "the same floor again: still empty")
	check(not rules.call("shop_floor_open", "", 3, 1), "another floor: a merchant comes")
	check(rules.call("shop_floor_open", "items", 3, 0), "kinds without a limit come always")
	# An empty stall and the relic merchant were on another floor already: here always a Krämer or buyer.
	run_state.set("shop_floors", {"": [0], "relics": [0]})
	var kinds_seen: Dictionary = {}
	for seed_value in 30:
		run_state.set("seed_value", seed_value)
		dungeon.call("open_shop", "")
		kinds_seen[String(dungeon.get("merchant_kind"))] = true
	check(not kinds_seen.has(""), "after an empty stall on another floor there is always a merchant")
	check(not kinds_seen.has("relics"), "after the relic merchant on another floor no second one (%s)" % str(kinds_seen))
	check(kinds_seen.has("items") and kinds_seen.has("buyer"), "but Krämer and buyer")
	# The Krämer sells on pedestals and is not talked to; only the buyer buys.
	var room: Node3D = (dungeon.get("rooms") as Dictionary)[shop_cell]
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	check(await wait_until(func() -> bool: return dungeon.get("current_cell") == shop_cell, 1.0), "in the shop room")
	dungeon.call("open_shop", "items")
	var keeper: Node3D = dungeon.get("keeper")
	player.global_position = Vector3(keeper.global_position.x, 0, keeper.global_position.z + 1.5)
	await physics_frame
	check(not dungeon.call("near_merchant"), "the Krämer is not talked to (he sells on pedestals)")
	dungeon.call("open_shop", "relics")
	dungeon.set("merchant_kind", "relics")
	keeper = dungeon.get("keeper")
	player.global_position = Vector3(keeper.global_position.x, 0, keeper.global_position.z + 1.5)
	await physics_frame
	check(dungeon.call("near_merchant"), "the relic merchant is talked to")
	run_state.get("bag").call("add", "amber", 1)
	var amber: int = -1
	for i in int(run_state.get("bag").call("size")):
		if String((run_state.get("bag").call("get_place", i) as Dictionary)["id"]) == "amber":
			amber = i
	dungeon.set("trading", true)
	check_eq(dungeon.call("sell_from_bag", amber), 0, "the relic merchant does not buy loot")
	dungeon.set("merchant_kind", "buyer")
	check(dungeon.call("sell_from_bag", amber) > 0, "the buyer does")
	dungeon.set("trading", false)
	dungeon.call("open_shop", "")

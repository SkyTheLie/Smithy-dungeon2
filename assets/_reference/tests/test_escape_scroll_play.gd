extends "res://assets/_reference/_lib/base_test.gd"
## Escape scroll, golden chest keys, secret room keys, the readiness check and the quest popup:
##   - data/loot.json escape_scroll: the scroll is loot with use "escape", only in known dungeons;
##   - in the moor, once every normal room of the floor is cleared, the floor rolls once for the
##     scroll (the test picks a seed that hits); while a normal room is left nothing happens;
##   - a right click on the scroll in the bag (Dungeon.use_from_bag) uses it up and the run ends
##     like fleeing at the ladder (the bag comes home);
##   - the golden mystery chest always drops a fragile key;
##   - the shop: the readiness warning stays on the dungeon board ("Trotzdem betreten").

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var meta: Script


func run() -> void:
	_data()
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	script("res://scripts/core/content.gd").set("active_dungeon", "moor")
	var game: Node = root.get_node("Game")
	run_state = script("res://scripts/systems/run_state.gd").new(21)
	run_state.set("floor_index", 1)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	player.set("invulnerable", 999.0)
	await _golden_chest()
	await _secret_keys()
	await _scroll_drop()
	await _read_scroll()
	scene.queue_free()
	await process_frame
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	await _shop_warning()


func _data() -> void:
	var loot: Dictionary = script("res://scripts/core/content.gd").call("get_file", "loot")
	var rules: Dictionary = loot.get("escape_scroll", {})
	var item: String = String(rules.get("item", ""))
	var data: Dictionary = (loot.get("materials", {}) as Dictionary).get(item, {})
	check(not data.is_empty(), "the escape scroll is loot")
	check_eq(String(data.get("use", "")), "escape", "it is used to escape")
	check(ResourceLoader.exists(String(data.get("icon", ""))), "the scroll has a picture")
	var dungeons: Dictionary = (script("res://scripts/core/content.gd").call("get_file", "dungeons") as Dictionary).get("dungeons", {})
	for id: Variant in rules.get("dungeons", []):
		check(dungeons.has(String(id)), "escape scroll dungeon %s exists" % id)
	var mystery: Dictionary = ((script("res://scripts/core/content.gd").call("get_file", "chests") as Dictionary).get("kinds", {}) as Dictionary).get("mystery", {})
	for entry: Variant in mystery.get("keys", []) + (loot.get("secret_room", {}) as Dictionary).get("keys", []):
		check((loot.get("materials", {}) as Dictionary).has(String((entry as Array)[0])), "key %s is loot" % (entry as Array)[0])


func _loot_ids(room: Node3D) -> Array[String]:
	var ids: Array[String] = []
	for thing: Variant in room.get("loot"):
		if is_instance_valid(thing) and (thing as Object).get("material_id") != null:
			ids.append(String((thing as Object).get("material_id")))
	return ids


func _golden_chest() -> void:
	var room: Node3D = dungeon.call("get_room", dungeon.get("current_cell"))
	var chest: Node3D = dungeon.call("add_chest", room, "mystery", Vector3(3.0, 0, 3.0))
	await physics_frame
	dungeon.call("open_chest", room, chest, "touch")
	check(chest.get("opened"), "the golden chest opens")
	check("key" in _loot_ids(room), "a fragile key falls out of the golden chest")


func _secret_keys() -> void:
	# With a lot of luck the chances pass 1: the keys always lie there.
	var stats: Object = run_state.get("stats")
	var luck: float = float(stats.get("luck"))
	stats.set("luck", 100.0)
	var room: Node3D = dungeon.call("get_room", dungeon.get("current_cell"))
	var before: int = _loot_ids(room).count("key")
	dungeon.call("_build_secret_room", room)
	check(_loot_ids(room).count("key") > before, "a key lies in the secret room")
	stats.set("luck", luck)


func _scroll_drop() -> void:
	var rooms: Dictionary = dungeon.get("rooms")
	var normal: Array = []
	for cell: Variant in rooms:
		if String(rooms[cell].get("type")) == "normal":
			normal.append(rooms[cell])
	check(normal.size() >= 2, "the floor has normal rooms")
	for room: Variant in normal:
		room.set("cleared", true)
	(normal[0] as Node3D).set("cleared", false)
	var last: Node3D = normal[1]
	# A seed whose first roll hits the chance (fixed, found the same way every time).
	var chance: float = float(((script("res://scripts/core/content.gd").call("get_file", "loot") as Dictionary).get("escape_scroll", {}) as Dictionary).get("chance", 0.0))
	var seed_value: int = 0
	var probe := RandomNumberGenerator.new()
	for s in 1000:
		probe.seed = s
		if probe.randf() < chance:
			seed_value = s
			break
	(dungeon.get("_rng") as RandomNumberGenerator).seed = seed_value
	dungeon.call("_check_floor_cleared", last)
	check(not dungeon.get("_scroll_rolled"), "a normal room is left: no roll yet")
	(normal[0] as Node3D).set("cleared", true)
	(dungeon.get("_rng") as RandomNumberGenerator).seed = seed_value
	dungeon.call("_check_floor_cleared", last)
	check(dungeon.get("_scroll_rolled"), "all normal rooms cleared: the floor rolls")
	check("escape_scroll" in _loot_ids(last), "the escape scroll falls in the moor")
	var count: int = _loot_ids(last).count("escape_scroll")
	dungeon.call("_check_floor_cleared", last)
	check_eq(_loot_ids(last).count("escape_scroll"), count, "only once per floor")


func _read_scroll() -> void:
	var bag: Object = run_state.get("bag")
	bag.call("add", "escape_scroll", 1)
	bag.call("add", "amber", 1)
	var index: int = -1
	for i in int(bag.call("size")):
		if String((bag.call("get_place", i) as Dictionary).get("id", "")) == "escape_scroll":
			index = i
	check(index >= 0, "the scroll is in the bag")
	check(dungeon.call("use_from_bag", index), "a right click reads it")
	check_eq(int(bag.call("count_of", "escape_scroll")), 0, "it is used up")
	check(scene.get("_leaving"), "the run ends")
	var home: Array = meta.call("bag_places")
	check(home.any(func(place: Variant) -> bool: return String((place as Dictionary).get("id", "")) == "amber"), "the bag comes home")
	paused = false


func _shop_warning() -> void:
	meta.call("start_new")
	meta.call("unlock_potions")
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	var board: Control = shop.get("_board")
	board.call("open")
	shop.call("_on_dungeon_entered", "glut")
	check(board.visible, "after the warning the board stays open")
	check(String(board.call("get_warning")).contains("Trank"), "the warning stands on the board")
	check(shop.get("_quest_popup") != null and not (shop.get("_quest_popup") as Control).visible, "the quest place is hidden until hovered")
	shop.queue_free()
	await process_frame

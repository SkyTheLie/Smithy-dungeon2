extends "res://assets/_reference/_lib/base_test.gd"
## A container in the inventory or the safe place opens like one of the stash: in Egon's shop a
## click on the key pouch in the Inventar tab opens its window (put in from the stash and from the
## inventory, take out into the stash and the inventory, still open after moving it into the safe
## place); in the dungeon (Tab) a right or double click shows what lies in it, only to look at.

var meta: Script
var containers: Script
var safe_origin: Vector2i


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	containers = script("res://scripts/systems/stash_containers.gd")
	safe_origin = (script("res://scripts/systems/bag.gd") as GDScript).get_script_constant_map()["SAFE_ORIGIN"]
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("admin_clear_stash")

	# The key pouch with two iron keys, carried in the inventory.
	meta.call("give_piece", {"id": "schluesseltasche", "container": true})
	var uid: int = containers.call("box_uid", _stash_index("schluesseltasche"))
	meta.call("admin_give_loot", "iron_key")
	meta.call("admin_give_loot", "iron_key")
	check(containers.call("container_put", uid, _stash_index("iron_key")), "a key into the pouch")
	check(containers.call("container_put", uid, _stash_index("iron_key")), "a second key into the pouch")
	check(meta.call("stash_to_bag", _stash_index("schluesseltasche"), Vector2i.ZERO, false), "the pouch into the inventory")
	check_eq(int(containers.call("bag_index", uid)), _bag_index("schluesseltasche"), "found in the bag by its uid")
	check_eq(int(containers.call("container_index", uid)), -1, "not in the stash any more")
	check_eq((containers.call("container_items", uid) as Array).size(), 2, "its keys are read from the bag")

	await _in_shop(uid)
	await _in_dungeon(uid)


func _in_shop(uid: int) -> void:
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	(shop.find_child("InventoryTab", true, false) as Button).pressed.emit()
	var board: Control = shop.call("get_backpack_board")
	board.emit_signal("clicked", _bag_index("schluesseltasche"))
	await process_frame
	var window: Control = shop.call("get_container_window", uid)
	check(window != null and window.visible, "a click on the pouch in the inventory opens it")
	if window == null:
		shop.queue_free()
		return
	var grid: Control = window.call("get_board")
	check_eq((grid.get("pieces") as Array).size(), 2, "the window shows both keys")

	# From the stash into the pouch (dropped on its window).
	meta.call("admin_give_loot", "iron_key")
	var key_index: int = _stash_index("iron_key")
	var drag: Dictionary = {"from": "stash", "index": key_index, "piece": meta.call("stash")[key_index], "rot": false, "grab": Vector2i.ZERO, "size": Vector2i.ONE}
	check_eq(int(window.call("judge", drag, Vector2i(0, 2), false)), 1, "a key of the stash fits: green")
	window.call("drop", drag, Vector2i(0, 2), false)
	check_eq((containers.call("container_items", uid) as Array).size(), 3, "dropped in: three keys")
	check_eq(_stash_index("iron_key"), -1, "the key left the stash")

	# Out into the stash and back in from the inventory.
	check(containers.call("container_take", uid, 2), "one key back into the stash")
	check(_stash_index("iron_key") >= 0, "it lies in the stash")
	check(meta.call("stash_to_bag", _stash_index("iron_key"), Vector2i(6, 2), false), "the key into the inventory")
	var from_bag: int = _bag_index("iron_key")
	var bag_drag: Dictionary = {"from": "bag", "index": from_bag, "piece": meta.call("bag_places")[from_bag], "rot": false, "grab": Vector2i.ZERO, "size": Vector2i.ONE}
	check_eq(int(window.call("judge", bag_drag, Vector2i(0, 2), false)), 1, "a key of the inventory fits: green")
	window.call("drop", bag_drag, Vector2i(0, 2), false)
	check_eq((containers.call("container_items", uid) as Array).size(), 3, "from the inventory into the pouch")
	check_eq(_bag_index("iron_key"), -1, "the key left the inventory")
	var pouch_drag: Dictionary = {"from": "bag", "index": _bag_index("schluesseltasche"), "piece": {"id": "schluesseltasche", "container": true}, "rot": false, "grab": Vector2i.ZERO, "size": Vector2i(1, 2)}
	check_eq(int(window.call("judge", pouch_drag, Vector2i(0, 0), false)), 0, "the pouch does not go into itself")

	# Out of the pouch into the inventory: the pouch lies in the same bag.
	check(containers.call("container_to_bag", uid, 0, Vector2i(6, 2), false), "a key out into the inventory")
	check(_bag_index("iron_key") >= 0, "the key lies in the inventory")
	check_eq(int(meta.call("bag_model").call("count_of", "iron_key")), 3, "every key counted once (pouch and inventory)")

	# Into the safe place: the window stays open; a click there closes and opens it.
	check(meta.call("move_in_bag", _bag_index("schluesseltasche"), safe_origin, false), "the pouch into the safe place")
	shop.call("_refresh")
	await process_frame
	check(window.visible, "still open after moving it")
	var safe: Control = shop.get("_safe_board")
	safe.emit_signal("clicked", _bag_index("schluesseltasche"))
	await process_frame
	check(shop.call("get_container_window", uid) == null, "a click in the safe place closes it")
	safe.emit_signal("clicked", _bag_index("schluesseltasche"))
	await process_frame
	check(shop.call("get_container_window", uid) != null, "and opens it again")
	board.emit_signal("clicked", _bag_index("iron_key"))
	await process_frame
	check_eq(shop.call("container_windows").size(), 1, "a click on a key opens nothing")
	shop.queue_free()
	await process_frame


func _in_dungeon(uid: int) -> void:
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(5)
	var bag: Object = run_state.get("bag")
	bag.call("clear")
	var pouch: Dictionary = {}
	for place: Dictionary in meta.call("bag_places"):
		if String(place.get("id", "")) == "schluesseltasche":
			pouch = place.duplicate(true)
	pouch.merge({"x": 0, "y": 0, "rot": false}, true)
	check(bag.call("put_place", pouch), "the pouch lies in the bag of the run")
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var window: Node = scene.get("bag_window")
	window.call("open")
	await process_frame
	var peek: Control = window.get("container_peek")
	check(not peek.visible, "closed at first")
	window.call("_on_right_click", 0)
	check(peek.visible, "a right click on the pouch shows it")
	check_eq(int(peek.get("uid")), uid, "the right container")
	var grid: Control = peek.call("get_board")
	check_eq((grid.get("pieces") as Array).size(), 2, "with its two keys")
	check(not bool(grid.get("draggable")), "only to look at: nothing can be dragged out")
	var drag: Dictionary = {"from": "bag", "index": 0, "piece": pouch, "rot": false, "grab": Vector2i.ZERO, "size": Vector2i.ONE}
	check_eq(int(peek.call("judge", drag, Vector2i.ZERO, false)), 0, "and nothing in")
	window.call("_on_right_click", 0)
	check(not peek.visible, "a second right click closes it")
	window.call("_on_double_click", 0)
	check(peek.visible, "a double click shows it too")
	check_eq(int(bag.call("count_of", "iron_key")), 2, "looking takes nothing out")
	window.call("close")
	check(not peek.visible, "closing the bag closes it")
	scene.queue_free()
	await process_frame


func _stash_index(id: String) -> int:
	var own: Array = meta.call("stash")
	for i in own.size():
		if String((own[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _bag_index(id: String) -> int:
	var places: Array = meta.call("bag_places")
	for i in places.size():
		if String((places[i] as Dictionary).get("id", "")) == id:
			return i
	return -1

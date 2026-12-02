extends "res://assets/_reference/_lib/base_test.gd"
## Gold as an item: out of the money box into the bag at home (to take it into the dungeon), back
## onto the box, never into the stash, back into the box after the run (not counted as earned).
## Splitting stacks with Shift (StackSplit, SplitMenu): only the chosen amount moves, the rest
## stays on its cells; in the bag of the run too (Bag.split_move). No gold display top left.

var meta: Script
var split: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	split = script("res://scripts/systems/stack_split.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	_box_and_bag()
	_split_home()
	_split_run_bag()
	_end_run()
	await _menu()


func _gold_in_bag() -> int:
	var total: int = 0
	for place: Variant in meta.call("bag_places"):
		if String((place as Dictionary).get("id", "")) == "gold":
			total += int((place as Dictionary).get("count", 0))
	return total


func _box_and_bag() -> void:
	meta.call("admin_set_box", 150)
	check(not meta.call("box_to_bag", 0, Vector2i(0, 0), false), "0 gold: refused")
	check(not meta.call("box_to_bag", 151, Vector2i(0, 0), false), "more than the box: refused")
	check(meta.call("box_fits_bag", 100, Vector2i(0, 0), false), "100 gold fit on a free cell")
	check(meta.call("box_to_bag", 100, Vector2i(0, 0), false), "100 gold out of the box")
	check_eq(meta.call("box"), 50, "the box has 50 left")
	check_eq(_gold_in_bag(), 100, "the bag has 100 gold")
	check(meta.call("box_to_bag", 20, Vector2i(0, 0), false), "more gold onto the same stack")
	check_eq(_gold_in_bag(), 120, "one stack of 120")
	check_eq((meta.call("bag_places") as Array).size(), 1, "still one place")
	check(not meta.call("bag_to_stash", 0, Vector2i(-1, -1), false), "gold never goes into the stash")
	check(meta.call("bag_to_box", 0), "back onto the box")
	check_eq(meta.call("box"), 150, "all 150 in the box again")
	check_eq(_gold_in_bag(), 0, "the bag has no gold")
	# "Alles einlagern" puts gold back into the box, not into the stash.
	meta.call("box_to_bag", 40, Vector2i(2, 0), false)
	meta.call("store_all", true)
	check_eq(meta.call("box"), 150, "Alles einlagern: the gold is back in the box")
	check(not (meta.call("stash") as Array).any(func(p: Dictionary) -> bool: return p.get("id") == "gold"), "and not in the stash")
	_box_to_safe()


## More in the box than the safe place takes: only the limit goes there, the rest stays in the box.
func _box_to_safe() -> void:
	var limit: int = meta.call("box_limit")
	var safe: Vector2i = script("res://scripts/systems/bag.gd").get("SAFE_ORIGIN")
	meta.call("admin_set_box", limit + 300)
	check(meta.call("box_fits_bag", limit + 300, safe, false), "too much gold for the safe place is still allowed")
	check(meta.call("box_to_bag", limit + 300, safe, false), "the safe place takes what it may")
	check_eq(_gold_in_bag(), limit, "exactly the limit in the safe place")
	check_eq(meta.call("box"), 300, "the rest stays in the box")
	check(not meta.call("box_fits_bag", 300, safe, false), "a full safe place takes no more")
	check(not meta.call("box_to_bag", 300, safe, false), "and refuses")
	check_eq(meta.call("box"), 300, "the box is unchanged")
	meta.call("bag_to_box", 0)
	meta.call("admin_set_box", 150)


func _split_home() -> void:
	meta.call("admin_set_box", 300)
	meta.call("box_to_bag", 100, Vector2i(0, 0), false)
	# Gold in the bag: 30 onto another cell, 70 stay.
	var drag: Dictionary = {"from": "bag", "index": 0, "piece": (meta.call("bag_places") as Array)[0], "rot": false}
	check(split.call("can_split", drag["piece"]), "a gold stack can be split")
	var ok: bool = split.call("home_move", drag, 30, func(_n: int) -> bool: return meta.call("move_in_bag", 0, Vector2i(3, 0), false))
	check(ok, "30 gold moved")
	var counts: Dictionary = {}
	for place: Variant in meta.call("bag_places"):
		counts[Vector2i(int(place["x"]), int(place["y"]))] = int(place["count"])
	check_eq(counts.get(Vector2i(3, 0), 0), 30, "30 on the new cell")
	check_eq(counts.get(Vector2i(0, 0), 0), 70, "70 stay on the old one")
	check_eq(_gold_in_bag(), 100, "no gold lost")
	# Gold from the box with Shift: only the chosen amount.
	var box_drag: Dictionary = {"from": "box", "index": -1, "piece": {"id": "gold", "count": 200}, "rot": false}
	ok = split.call("home_move", box_drag, 25, func(n: int) -> bool: return meta.call("box_to_bag", n, Vector2i(5, 0), false))
	check(ok and meta.call("box") == 175, "25 out of the box (175 left)")
	# Bombs in the stash: 2 of 5 into the bag, 3 stay in the stash.
	for i in 5:
		meta.call("admin_give_loot", "bomb")
	var own: Array = meta.call("stash")
	var at: int = own.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "bomb")
	var bomb_cell := Vector2i(int(own[at]["x"]), int(own[at]["y"]))
	var bombs: Dictionary = {"from": "stash", "index": at, "piece": own[at], "rot": false}
	ok = split.call("home_move", bombs, 2, func(_n: int) -> bool: return meta.call("stash_to_bag", at, Vector2i(0, 2), false))
	check(ok, "2 bombs into the bag")
	own = meta.call("stash")
	at = own.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "bomb")
	check(at >= 0 and int(own[at]["count"]) == 3, "3 bombs stay in the stash")
	check(at >= 0 and Vector2i(int(own[at]["x"]), int(own[at]["y"])) == bomb_cell, "on their old cell")
	var bag_bombs: int = 0
	for place: Variant in meta.call("bag_places"):
		if String(place["id"]) == "bomb":
			bag_bombs += int(place["count"])
	check_eq(bag_bombs, 2, "2 bombs in the bag")
	# A move that fails changes nothing.
	var before: Array = (meta.call("stash") as Array).duplicate(true)
	ok = split.call("home_move", {"from": "stash", "index": at, "piece": own[at], "rot": false}, 1, func(_n: int) -> bool: return false)
	check(not ok, "a refused move")
	check_eq(meta.call("stash"), before, "leaves the stash as it was")
	check(not split.call("can_split", {"id": "rat_fur", "count": 1}), "one fur is no stack")


func _split_run_bag() -> void:
	var bag: Object = script("res://scripts/systems/bag.gd").new()
	check(bag.call("put_at", Vector2i(0, 0), "gold", 50, false), "50 gold in the run's bag")
	check(bag.call("split_move", 0, 20, Vector2i(2, 0), false), "20 of it to another cell")
	check_eq(bag.call("count_of", "gold"), 50, "still 50 in all")
	check_eq(int(bag.call("get_place", bag.call("place_at_cell", Vector2i(2, 0)))["count"]), 20, "20 on the new cell")
	check_eq(int(bag.call("get_place", bag.call("place_at_cell", Vector2i(0, 0)))["count"]), 30, "30 on the old cell")
	# The moved stack keeps its index; the rest is a new place.
	check(bag.call("split_move", bag.call("place_at_cell", Vector2i(0, 0)), 30, Vector2i(2, 0), false), "the whole rest onto the 20")
	check_eq(bag.call("size"), 1, "one stack of 50 again")


func _end_run() -> void:
	meta.call("admin_clear_stash")
	meta.call("bag_to_box", 0)
	while _gold_in_bag() > 0:
		for i in (meta.call("bag_places") as Array).size():
			if String((meta.call("bag_places") as Array)[i]["id"]) == "gold":
				meta.call("bag_to_box", i)
				break
	meta.call("admin_set_box", 100)
	meta.call("box_to_bag", 60, Vector2i(0, 1), false)
	meta.call("take_day_earned")
	# The run's bag comes home with the gold carried along: back into the box, not earned.
	var night := RandomNumberGenerator.new()
	night.seed = 3
	meta.call("end_run", 0, meta.call("bag_places"), night)
	check_eq(meta.call("box") + int(meta.call("last_theft")), 100, "the carried gold is back in the box")
	var earned: Dictionary = meta.call("take_day_earned")
	check_eq(int(earned.get("gold", 0)), 0, "carried gold is not earned")


func _menu() -> void:
	meta.call("admin_set_box", 80)
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	check(shop.get("_gold") == null and shop.get("_gold_row") == null, "no gold display top left")
	# Dragging the box: a gold stack from the box.
	var drag: Dictionary = shop.call("_box_drag", Vector2.ZERO)
	check_eq(String(drag.get("from", "")), "box", "the box can be dragged")
	check_eq(int((drag["piece"] as Dictionary)["count"]), 80, "with all its gold (up to a stack)")
	# Shift: the menu asks, 30 go into the bag.
	drag["split"] = true
	var board: Control = shop.call("get_backpack_board")
	var got: Array = []
	check(board.call("ask_split", shop, drag, Vector2i(6, 2), func(done: bool) -> void: got.append(done)), "Shift on a stack asks")
	var menu: Control = script("res://scenes/ui/common/split_menu.gd").call("get_open")
	check(menu != null and menu.visible, "the menu is open")
	check_eq(int(menu.get("max_count")), 80, "up to the whole stack")
	menu.call("set_amount", 30)
	menu.call("confirm")
	check_eq(got, [true], "the move was done")
	check_eq(meta.call("box"), 50, "30 left the box")
	check_eq(_gold_in_bag(), 30, "30 in the bag")
	check(script("res://scenes/ui/common/split_menu.gd").call("get_open") == null, "the menu is closed")
	# Without Shift: no menu, the caller moves as usual.
	drag["split"] = false
	check(not board.call("ask_split", shop, drag, Vector2i(7, 2), func(_d: bool) -> void: pass), "without Shift no menu")
	shop.queue_free()
	await process_frame

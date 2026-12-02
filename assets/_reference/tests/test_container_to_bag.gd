extends "res://assets/_reference/_lib/base_test.gd"
## Egon's shop: pieces go from an open container straight into the inventory and the safe place
## (StashContainers.container_to_bag), also onto a stack of the same loot lying there (bombs: the
## stack fills up to its limit, the rest stays in the container). The stash fills bag stacks too.

var meta: Script
var containers: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	containers = script("res://scripts/systems/stash_containers.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	var safe_origin: Vector2i = (script("res://scripts/systems/bag.gd") as GDScript).get_script_constant_map()["SAFE_ORIGIN"]

	# A material bag with 7 bombs on one stack, 4 bombs in the safe place.
	meta.call("give_piece", {"id": "materialbeutel", "container": true})
	var own: Array[Dictionary] = meta.call("stash")
	var uid: int = int(own[0].get("uid", 0))
	own[0]["items"] = [{"id": "bomb", "count": 7, "x": 0, "y": 0, "rot": false}]
	meta.call("write_stash", own)
	var bag: Object = meta.call("bag_model")
	check(bag.call("put_at", safe_origin, "bomb", 4), "4 bombs into the safe place")
	meta.call("save_bag", bag)

	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	(shop.find_child("InventoryTab", true, false) as Button).pressed.emit()

	# From the container onto the bomb stack in the safe place: only 1 more fits (stack 5).
	var safe: Control = shop.get("_safe_board")
	var safe_px: float = safe.get("cell_px")
	var drag: Dictionary = _drag(uid)
	check(safe.call("_can_drop_data", Vector2(0.5, 0.5) * safe_px, drag), "the safe place takes pieces of a container")
	check(containers.call("container_fits_bag", uid, 0, safe_origin, false), "onto the bomb stack: green")
	safe.call("_drop_data", Vector2(0.5, 0.5) * safe_px, drag)
	check_eq(_bag_count_at(safe_origin), 5, "the stack in the safe place is full now")
	check_eq(_box_count(uid), 6, "the rest stays in the container")
	check(not containers.call("container_fits_bag", uid, 0, safe_origin, false), "a full stack takes nothing more: red")

	# Into a free cell of the bag: one whole stack (5), 1 stays in the container.
	var board: Control = shop.call("get_backpack_board")
	var px: float = board.get("cell_px")
	var area: Rect2i = script("res://scripts/systems/bag_layout.gd").call("board_rect")
	var free := Vector2i(7, 2)
	check(board.call("_can_drop_data", (Vector2(free - area.position) + Vector2(0.5, 0.5)) * px, _drag(uid)), "the bag takes pieces of a container")
	board.call("_drop_data", (Vector2(free - area.position) + Vector2(0.5, 0.5)) * px, _drag(uid))
	check_eq(_bag_count_at(free), 5, "5 bombs in the bag")
	check_eq(_box_count(uid), 1, "1 bomb left in the container")

	# The last one onto another cell: the container is empty afterwards.
	check(containers.call("container_to_bag", uid, 0, Vector2i(6, 2), false), "the last bomb into the bag")
	check((containers.call("container_items", uid) as Array).is_empty(), "the container is empty")
	check_eq(_bag_count_at(Vector2i(6, 2)), 1, "one bomb on 6,2")

	# From the stash onto the bomb stack in the bag (fills up as well).
	meta.call("admin_give_loot", "bomb")
	meta.call("admin_give_loot", "bomb")
	var bombs: int = _stash_index("bomb")
	check(bombs >= 0, "bombs in the stash")
	check(meta.call("stash_fits_bag", bombs, Vector2i(6, 2), false), "stash bombs onto the bag stack: green")
	check(meta.call("stash_to_bag", bombs, Vector2i(6, 2), false), "stash bombs onto the bag stack")
	check_eq(_bag_count_at(Vector2i(6, 2)), 3, "1 + 2 bombs on one stack")
	check_eq(_stash_index("bomb"), -1, "no bombs left in the stash")

	# Something else on the cell: nothing changes.
	meta.call("admin_give_loot", "rat_venom_fang")
	check(not meta.call("stash_to_bag", _stash_index("rat_venom_fang"), Vector2i(6, 2), false), "a fang does not go onto the bombs")
	shop.queue_free()


func _drag(uid: int) -> Dictionary:
	var items: Array = containers.call("container_items", uid)
	return {"from": "container", "uid": uid, "index": 0, "piece": items[0], "rot": false, "grab": Vector2i.ZERO, "size": Vector2i.ONE}


func _box_count(uid: int) -> int:
	var items: Array = containers.call("container_items", uid)
	return 0 if items.is_empty() else int((items[0] as Dictionary).get("count", 0))


## How many lie on the bag place with its top left on `cell` (0 = nothing there).
func _bag_count_at(cell: Vector2i) -> int:
	for place: Dictionary in meta.call("bag_places"):
		if int(place["x"]) == cell.x and int(place["y"]) == cell.y:
			return int(place.get("count", 0))
	return 0


func _stash_index(id: String) -> int:
	var own: Array = meta.call("stash")
	for i in own.size():
		if String((own[i] as Dictionary).get("id", "")) == id:
			return i
	return -1

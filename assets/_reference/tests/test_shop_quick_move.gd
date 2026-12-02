extends "res://assets/_reference/_lib/base_test.gd"
## Egon's shop: Strg + left click moves a piece quickly between stash and inventory (both ways),
## Alt + left click locks a stash piece; "Alles einlagern" puts the whole inventory into the
## stash, the safe place only with the tick "auch sicherer Platz" (remembered in the settings).

var meta: Script
var shop: Control


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	# Loot in the stash as the game keeps it ({id, count} on a cell, no rarity).
	meta.call("write_stash", [{"id": "rat_fur", "count": 1, "x": 0, "y": 0, "rot": false}])
	shop = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	_quick_moves()
	_lock_with_alt()
	_store_all()


func _index_in(list: Array, id: String) -> int:
	for i in list.size():
		if String((list[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _click(board: Control, index: int, ctrl: bool, alt: bool) -> void:
	var rect: Rect2 = board.call("rect_of", index)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.ctrl_pressed = ctrl
	event.alt_pressed = alt
	# rect_of is global; the board's input is local.
	event.position = board.get_global_transform().affine_inverse() * rect.get_center()
	board.call("_gui_input", event)


func _quick_moves() -> void:
	var stash_board: Control = shop.call("get_stash_board")
	var fur: int = _index_in(meta.call("stash"), "rat_fur")
	check(fur >= 0, "a rat fur in the stash")
	_click(stash_board, fur, true, false)
	check_eq(_index_in(meta.call("stash"), "rat_fur"), -1, "Strg+click: out of the stash")
	var in_bag: int = _index_in(meta.call("bag_places"), "rat_fur")
	check(in_bag >= 0, "and into the inventory")
	var backpack_board: Control = shop.call("get_backpack_board")
	var heard: Array[int] = []
	backpack_board.connect("quick_clicked", func(index: int) -> void: heard.append(index))
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.ctrl_pressed = true
	var place: Dictionary = (meta.call("bag_places") as Array)[in_bag]
	event.position = (Vector2(int(place["x"]), int(place["y"])) - Vector2(backpack_board.get("_area").position)) * float(backpack_board.get("cell_px")) + Vector2.ONE * 3.0
	backpack_board.call("_gui_input", event)
	check_eq(heard, [in_bag], "Strg+click on the inventory board asks to move that piece")
	check(_index_in(meta.call("stash"), "rat_fur") >= 0 and _index_in(meta.call("bag_places"), "rat_fur") == -1, "Strg+click in the inventory: back into the stash")


func _lock_with_alt() -> void:
	var stash_board: Control = shop.call("get_stash_board")
	var fur: int = _index_in(meta.call("stash"), "rat_fur")
	_click(stash_board, fur, false, true)
	check(bool(((meta.call("stash") as Array)[fur] as Dictionary).get("locked", false)), "Alt+click locks")
	_click(stash_board, fur, false, true)
	check(not bool(((meta.call("stash") as Array)[fur] as Dictionary).get("locked", false)), "and unlocks")


func _store_all() -> void:
	# Two pieces in the bag, one of them in the safe place.
	var bag: Object = meta.call("bag_model")
	check(bag.call("put_at", Vector2i(0, 0), "bat_skin", 1), "a bat skin in the bag")
	check(bag.call("put_at", bag.get("SAFE_ORIGIN"), "ruby", 1) or bag.call("put_at", bag.get("SAFE_ORIGIN"), "amber", 1), "something in the safe place")
	meta.call("save_bag", bag)
	var tick: CheckBox = shop.find_child("StoreSafeBox", true, false)
	var button: Button = shop.find_child("StoreAllButton", true, false)
	check(tick != null and button != null, "button Alles einlagern and its tick")
	if tick == null or button == null:
		return
	tick.button_pressed = false
	button.emit_signal("pressed")
	var places: Array = meta.call("bag_places")
	check_eq(places.size(), 1, "without the tick only the safe place stays")
	check(places.size() == 1 and int((places[0] as Dictionary)["x"]) >= int((bag.get("SAFE_ORIGIN") as Vector2i).x), "the one that stays lies in the safe place")
	check(_index_in(meta.call("stash"), "bat_skin") >= 0, "the bat skin went into the stash")
	tick.button_pressed = true
	check(bool(script("res://scripts/core/window_layout.gd").call("get_setting", "shop", "store_safe", false)), "the tick is remembered")
	button.emit_signal("pressed")
	check((meta.call("bag_places") as Array).is_empty(), "with the tick the safe place goes into the stash too")

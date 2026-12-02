class_name StackSplit
extends RefCounted
## Splitting stacks (gold, bombs: data/loot.json "stack" > 1). Shift while dragging a stack opens
## the SplitMenu ("Wie viele?"); only that many move, the rest stays where it was.
## In the shop it works for every move of the stash, the bag at home, the containers and the money
## box: the source stack is cut to the amount, the normal move runs, then the rest goes back onto
## its old cells (or the stack lying there now, else anywhere in the same place). If that is not
## possible, everything is put back as it was: nothing is ever lost. The bag of the run splits
## itself (Bag.split_move).


## true if `piece` is a stack that can be split (stackable loot, more than one).
static func can_split(piece: Dictionary) -> bool:
	if Bag.is_piece(piece) or not MetaState.is_loot(piece):
		return false
	return MetaState.loot_stack(String(piece.get("id", ""))) > 1 and int(piece.get("count", 1)) > 1


## true if drag `drag` should ask how many: Shift was held when it started or is held now, and
## it is a stack that can be split.
static func wants(drag: Dictionary) -> bool:
	if not (bool(drag.get("split", false)) or Input.is_key_pressed(KEY_SHIFT)):
		return false
	return can_split(drag.get("piece", {}))


## How many the drag carries at most (the stack's count).
static func count_of(drag: Dictionary) -> int:
	return maxi(1, int((drag.get("piece", {}) as Dictionary).get("count", 1)))


## Shop drop: if the drag wants splitting (wants), asks how many over `host` and then moves only
## that many with `move` (a func(amount: int) -> bool: the normal move of the whole stack; the
## money box ("from" "box") gets the amount itself), then calls `finished` with whether it
## worked. Returns false without asking if there is nothing to split (the caller moves as usual).
static func ask_home(host: Node, drag: Dictionary, move: Callable, finished: Callable) -> bool:
	if not wants(drag):
		return false
	SplitMenu.ask(host, count_of(drag), func(amount: int) -> void:
			finished.call(home_move(drag, amount, move)))
	return true


## Moves `amount` of the stack of `drag` ("from" stash / bag / container / box) with `move` (see
## ask_home). false = nothing changed.
static func home_move(drag: Dictionary, amount: int, move: Callable) -> bool:
	var from: String = String(drag.get("from", ""))
	if amount <= 0:
		return false
	if from == "box":
		return bool(move.call(amount))
	var index: int = int(drag.get("index", -1))
	var place: Dictionary = _source_place(drag)
	if place.is_empty():
		return false
	var count: int = int(place.get("count", 1))
	if amount >= count or not can_split(place):
		return bool(move.call(count))
	var stash_before: Variant = (MetaState.read_value("stash", []) as Array).duplicate(true)
	var bag_before: Variant = (MetaState.read_value("bag", []) as Array).duplicate(true)
	if _set_count(drag, index, amount) and bool(move.call(amount)) and _put_back(drag, place, count - amount):
		MetaState.save_game()
		return true
	MetaState.write_value("stash", stash_before)
	MetaState.write_value("bag", bag_before)
	MetaState.save_game()
	return false


## The stack the drag comes from, as it lies there now ({} = gone).
static func _source_place(drag: Dictionary) -> Dictionary:
	var index: int = int(drag.get("index", -1))
	match String(drag.get("from", "")):
		"stash":
			var own: Array[Dictionary] = MetaState.stash()
			return own[index].duplicate() if index >= 0 and index < own.size() else {}
		"bag":
			return MetaState.bag_model().get_place(index).duplicate()
		"container":
			var items: Array[Dictionary] = StashContainers.container_items(int(drag.get("uid", 0)))
			return items[index].duplicate() if index >= 0 and index < items.size() else {}
	return {}


## Cuts the source stack down to `amount` (saved).
static func _set_count(drag: Dictionary, index: int, amount: int) -> bool:
	match String(drag.get("from", "")):
		"stash":
			var own: Array[Dictionary] = MetaState.stash()
			own[index]["count"] = amount
			MetaState.write_stash(own)
			return true
		"bag":
			var bag: Bag = MetaState.bag_model()
			bag.places[index]["count"] = amount
			MetaState.write_value("bag", bag.contents())
			return true
		"container":
			var uid: int = int(drag.get("uid", 0))
			var own: Array[Dictionary] = MetaState.stash()
			var items: Array[Dictionary] = StashContainers.container_items(uid)
			items[index]["count"] = amount
			own[StashContainers.container_index(uid)]["items"] = items
			MetaState.write_stash(own)
			return true
	return false


## The rest `count` of `place` back where the drag came from (its old cells, the same loot there,
## else anywhere in that place). false = no room (the caller undoes everything).
static func _put_back(drag: Dictionary, place: Dictionary, count: int) -> bool:
	var id: String = String(place.get("id", ""))
	var cell := Vector2i(int(place.get("x", -1)), int(place.get("y", -1)))
	var rot: bool = bool(place.get("rot", false))
	match String(drag.get("from", "")):
		"stash":
			var own: Array[Dictionary] = MetaState.stash()
			if not _into_list(own, MetaState.stash_grid(), id, count, cell, rot, MetaState.loot_stack(id)):
				return false
			MetaState.write_stash(own)
			return true
		"bag":
			var bag: Bag = MetaState.bag_model()
			if not bag.put_back(place, count):
				return false
			MetaState.write_value("bag", bag.contents())
			return true
		"container":
			var uid: int = int(drag.get("uid", 0))
			var at: int = StashContainers.container_index(uid)
			if at < 0:
				return false
			var own: Array[Dictionary] = MetaState.stash()
			var box_id: String = String(own[at].get("id", ""))
			var items: Array[Dictionary] = StashContainers.container_items(uid)
			if not _into_list(items, ShopGoods.container_grid(box_id), id, count, cell, rot, ShopGoods.container_stack(box_id, id)):
				return false
			own[at]["items"] = items
			MetaState.write_stash(own)
			return true
	return false


## `count` of loot `id` into the placed list `list` on grid `grid`: onto the same loot on `cell`
## (stacks up to `stack`), onto free cells there, else onto the first free spot. false = no room.
static func _into_list(list: Array[Dictionary], grid: Vector2i, id: String, count: int, cell: Vector2i, rot: bool, stack: int) -> bool:
	var piece: Dictionary = {"id": id, "count": count}
	var under: int = ItemGrid.index_at(list, cell)
	if under >= 0:
		if String(list[under].get("id", "")) == id and MetaState.is_loot(list[under]) and int(list[under].get("count", 1)) + count <= stack:
			list[under]["count"] = int(list[under].get("count", 1)) + count
			return true
	elif ItemGrid.fits(list, grid, piece, cell, rot):
		piece.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
		list.append(piece)
		return true
	var spot: Dictionary = ItemGrid.free_spot(list, grid, piece)
	if spot.is_empty():
		return false
	piece.merge({"x": int(spot["x"]), "y": int(spot["y"]), "rot": bool(spot["rot"])}, true)
	list.append(piece)
	return true

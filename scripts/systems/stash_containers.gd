class_name StashContainers
extends RefCounted
## Containers in the stash (data/containers.json, rules in ShopGoods), split off from MetaState
## so that file stays readable: a container (or a backpack lying in the stash) holds pieces of its
## kind; every container has a uid. Saved in the stash through MetaState like the rest.


# --- Containers in the stash (data/containers.json, rules in ShopGoods) -----------------

## The uid of the container or backpack on stash place `index` (0 = none there). Older saves
## have backpacks without one: it gets one now.
static func box_uid(index: int) -> int:
	var own: Array[Dictionary] = MetaState.stash()
	if index < 0 or index >= own.size() or not ShopGoods.is_box(own[index]):
		return 0
	if int(own[index].get("uid", 0)) <= 0:
		var with_uid: Dictionary = MetaState.owned_piece(own[index])
		for field: String in ["x", "y", "rot", "locked"]:
			if own[index].has(field):
				with_uid[field] = own[index][field]
		own[index] = with_uid
		MetaState.write_stash(own)
		MetaState.save_game()
	return int(own[index].get("uid", 0))


## Stash place of the container with `uid`, -1 if there is none.
static func container_index(uid: int) -> int:
	var own: Array[Dictionary] = MetaState.stash()
	for i in own.size():
		if ShopGoods.is_box(own[i]) and int(own[i].get("uid", 0)) == uid:
			return i
	return -1


## What lies in container `uid` (one piece per place; loot with its count).
static func container_items(uid: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var index: int = container_index(uid)
	if index < 0:
		return list
	for entry: Variant in (MetaState.stash()[index].get("items", []) as Array):
		if entry is Dictionary:
			list.append((entry as Dictionary).duplicate())
	return list


## true if stash piece `index` may go into container `uid` (its kind, a free place or a stack of
## the same loot with room).
static func container_fits(uid: int, index: int) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	var at: int = container_index(uid)
	if at < 0 or index < 0 or index >= own.size() or index == at:
		return false
	return _container_room(own[at], own[index]) != -2


## Where `piece` goes in `box`: the index of a stack of the same loot with room, -1 = a new
## place, -2 = no room or the wrong kind.
static func _container_room(box: Dictionary, piece: Dictionary) -> int:
	var id: String = String(box.get("id", ""))
	if not ShopGoods.container_accepts(id, piece):
		return -2
	var items: Array = box.get("items", [])
	if ShopGoods.kind_of(piece) == "loot":
		for i in items.size():
			var other: Dictionary = items[i]
			if String(other.get("id", "")) == String(piece.get("id", "")) and int(other.get("count", 1)) < ShopGoods.container_stack(id, String(piece.get("id", ""))):
				return i
	return -1 if items.size() < ShopGoods.container_slots(id) else -2


## Stash piece `index` into container `uid`. false = nothing changed.
static func container_put(uid: int, index: int) -> bool:
	if not container_fits(uid, index):
		return false
	var own: Array[Dictionary] = MetaState.stash()
	var box: Dictionary = own[container_index(uid)]
	var piece: Dictionary = own[index]
	var items: Array = (box.get("items", []) as Array).duplicate(true)
	var room: int = _container_room(box, piece)
	# Loot goes in as far as the place's stack allows (the rest stays in the stash); one piece else.
	var amount: int = 1
	if MetaState.is_loot(piece):
		var stack: int = ShopGoods.container_stack(String(box.get("id", "")), String(piece.get("id", "")))
		var already: int = int(items[room].get("count", 1)) if room >= 0 else 0
		amount = clampi(int(piece.get("count", 1)), 1, maxi(1, stack - already))
	if room >= 0:
		items[room]["count"] = int(items[room].get("count", 1)) + amount
	elif MetaState.is_loot(piece):
		items.append({"id": String(piece.get("id", "")), "count": amount})
	else:
		var stored: Dictionary = MetaState.owned_piece(piece)
		for key: String in ["x", "y", "rot"]:
			stored.erase(key)
		items.append(stored)
	box["items"] = items
	if MetaState.is_loot(piece) and int(piece.get("count", 1)) > amount:
		piece["count"] = int(piece.get("count", 1)) - amount
	else:
		own.remove_at(index)
	MetaState.write_stash(own)
	MetaState.save_game()
	return true


## One piece of place `slot` of container `uid` back into the stash, on `cell` turned `rot`
## (cell (-1, -1) = anywhere, also under "Kein Platz"). Loot comes out one at a time. false = no
## such piece, or no room on `cell`.
static func container_take(uid: int, slot: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	var at: int = container_index(uid)
	if at < 0:
		return false
	var box: Dictionary = own[at]
	var items: Array = (box.get("items", []) as Array).duplicate(true)
	if slot < 0 or slot >= items.size():
		return false
	var stored: Dictionary = items[slot]
	var piece: Dictionary = stored.duplicate()
	piece["count"] = 1
	if cell != Vector2i(-1, -1):
		if not ItemGrid.fits(own, MetaState.stash_grid(), piece, cell, rot):
			return false
		piece.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
	if int(stored.get("count", 1)) > 1:
		stored["count"] = int(stored["count"]) - 1
	else:
		items.remove_at(slot)
	box["items"] = items
	own.append(piece)
	MetaState.write_stash(own)
	MetaState.save_game()
	return true

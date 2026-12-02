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


## What lies in container `uid`: pieces with their place in its grid ({…, x, y, rot}; loot with
## its count). Older saves had a plain list: those pieces get a place now (ItemGrid.settle).
static func container_items(uid: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var index: int = container_index(uid)
	if index < 0:
		return list
	var box: Dictionary = MetaState.stash()[index]
	for entry: Variant in ItemGrid.settle((box.get("items", []) as Array).duplicate(true), ShopGoods.container_grid(String(box.get("id", "")))):
		if entry is Dictionary:
			list.append(entry)
	return list


## The grid of container `uid` (ShopGoods.container_grid), 1 × 1 if there is none.
static func container_grid(uid: int) -> Vector2i:
	var index: int = container_index(uid)
	if index < 0:
		return Vector2i.ONE
	return ShopGoods.container_grid(String(MetaState.stash()[index].get("id", "")))


## true if stash piece `index` may go into container `uid`: on `cell` (turned `rot`), or
## anywhere for cell (-1, -1) (its kind, room in the grid or a stack of the same loot with room).
static func container_fits(uid: int, index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	var at: int = container_index(uid)
	if at < 0 or index < 0 or index >= own.size() or index == at:
		return false
	return not _container_spot(uid, own[index], cell, rot).is_empty()


## Where `piece` goes in container `uid`: {"stack": i} onto item i (same loot with room), or
## {"x", "y", "rot"} a free spot; on `cell` only (cell (-1, -1) = stacks first, then the first
## free spot). {} = the wrong kind or no room.
static func _container_spot(uid: int, piece: Dictionary, cell: Vector2i, rot: bool) -> Dictionary:
	var index: int = container_index(uid)
	if index < 0:
		return {}
	var id: String = String(MetaState.stash()[index].get("id", ""))
	if not ShopGoods.container_accepts(id, piece):
		return {}
	var items: Array[Dictionary] = container_items(uid)
	var grid: Vector2i = ShopGoods.container_grid(id)
	var probe: Dictionary = _stored(piece)
	if MetaState.is_loot(piece):
		var stack: int = ShopGoods.container_stack(id, String(piece.get("id", "")))
		var under: int = ItemGrid.index_at(items, cell) if cell != Vector2i(-1, -1) else -1
		for i in items.size():
			if (cell == Vector2i(-1, -1) or i == under) and String(items[i].get("id", "")) == String(piece.get("id", "")) \
					and int(items[i].get("count", 1)) < stack:
				return {"stack": i}
	if cell == Vector2i(-1, -1):
		return ItemGrid.free_spot(items, grid, probe)
	return {"x": cell.x, "y": cell.y, "rot": rot} if ItemGrid.fits(items, grid, probe, cell, rot) else {}


## `piece` as a container holds it: loot {id, count}, gear / relic / potion / … as owned (no
## place yet).
static func _stored(piece: Dictionary) -> Dictionary:
	if MetaState.is_loot(piece):
		return {"id": String(piece.get("id", "")), "count": maxi(1, int(piece.get("count", 1)))}
	var stored: Dictionary = MetaState.owned_piece(piece)
	for key: String in ["x", "y", "rot"]:
		stored.erase(key)
	return stored


## Stash piece `index` into container `uid`: on `cell` (turned `rot`), or anywhere for cell
## (-1, -1). Loot goes in as far as its stack allows (the rest stays in the stash). false =
## nothing changed.
static func container_put(uid: int, index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	if not container_fits(uid, index, cell, rot):
		return false
	var own: Array[Dictionary] = MetaState.stash()
	var box: Dictionary = own[container_index(uid)]
	var piece: Dictionary = own[index]
	var spot: Dictionary = _container_spot(uid, piece, cell, rot)
	var items: Array[Dictionary] = container_items(uid)
	var stack: int = ShopGoods.container_stack(String(box.get("id", "")), String(piece.get("id", "")))
	var amount: int = 1
	if spot.has("stack"):
		var target: Dictionary = items[int(spot["stack"])]
		amount = clampi(int(piece.get("count", 1)), 1, maxi(1, stack - int(target.get("count", 1))))
		target["count"] = int(target.get("count", 1)) + amount
	else:
		var stored: Dictionary = _stored(piece)
		if MetaState.is_loot(piece):
			amount = clampi(int(piece.get("count", 1)), 1, stack)
			stored["count"] = amount
		stored.merge({"x": int(spot["x"]), "y": int(spot["y"]), "rot": bool(spot["rot"])}, true)
		items.append(stored)
	box["items"] = items
	if MetaState.is_loot(piece) and int(piece.get("count", 1)) > amount:
		piece["count"] = int(piece.get("count", 1)) - amount
	else:
		own.remove_at(index)
	MetaState.write_stash(own)
	MetaState.save_game()
	return true


## Moves item `slot` inside container `uid` to `cell` (turned `rot`); on the same loot with room
## it stacks. false = no room there.
static func container_move(uid: int, slot: int, cell: Vector2i, rot: bool) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	var at: int = container_index(uid)
	if at < 0:
		return false
	var box: Dictionary = own[at]
	var items: Array[Dictionary] = container_items(uid)
	if slot < 0 or slot >= items.size():
		return false
	var moving: Dictionary = items[slot]
	var under: int = ItemGrid.index_at(items, cell)
	var stack: int = ShopGoods.container_stack(String(box.get("id", "")), String(moving.get("id", "")))
	if under >= 0 and under != slot and MetaState.is_loot(moving) and String(items[under].get("id", "")) == String(moving.get("id", "")):
		var put: int = mini(int(moving.get("count", 1)), stack - int(items[under].get("count", 1)))
		if put <= 0:
			return false
		items[under]["count"] = int(items[under].get("count", 1)) + put
		moving["count"] = int(moving.get("count", 1)) - put
		if int(moving["count"]) <= 0:
			items.remove_at(slot)
	elif ItemGrid.fits(items, ShopGoods.container_grid(String(box.get("id", ""))), moving, cell, rot, [slot]):
		moving.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
	else:
		return false
	box["items"] = items
	MetaState.write_stash(own)
	MetaState.save_game()
	return true


## true if item `slot` of container `uid` may go into the bag at home on `cell` (turned `rot`;
## also the safe place, also onto a stack of the same loot with room).
static func container_fits_bag(uid: int, slot: int, cell: Vector2i, rot: bool) -> bool:
	var items: Array[Dictionary] = container_items(uid)
	if slot < 0 or slot >= items.size():
		return false
	return MetaState.put_into_bag(MetaState.bag_model(), items[slot], cell, rot) > 0


## Item `slot` of container `uid` into the bag at home on `cell` (MetaState.put_into_bag): a stack
## goes as far as there is room, the rest stays in the container. false = nothing changed.
static func container_to_bag(uid: int, slot: int, cell: Vector2i, rot: bool) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	var at: int = container_index(uid)
	if at < 0:
		return false
	var items: Array[Dictionary] = container_items(uid)
	if slot < 0 or slot >= items.size():
		return false
	var bag: Bag = MetaState.bag_model()
	var amount: int = MetaState.put_into_bag(bag, items[slot], cell, rot)
	if amount <= 0:
		return false
	if MetaState.is_loot(items[slot]) and int(items[slot].get("count", 1)) > amount:
		items[slot]["count"] = int(items[slot].get("count", 1)) - amount
	else:
		items.remove_at(slot)
	own[at]["items"] = items
	MetaState.write_stash(own)
	MetaState.save_bag(bag)
	return true


## One piece of item `slot` of container `uid` back into the stash, on `cell` turned `rot`
## (cell (-1, -1) = anywhere, also under "Kein Platz"). Loot comes out one at a time. false = no
## such piece, or no room on `cell`.
static func container_take(uid: int, slot: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	var at: int = container_index(uid)
	if at < 0:
		return false
	var box: Dictionary = own[at]
	var items: Array[Dictionary] = container_items(uid)
	if slot < 0 or slot >= items.size():
		return false
	var stored: Dictionary = items[slot]
	var piece: Dictionary = stored.duplicate()
	for key: String in ["x", "y", "rot"]:
		piece.erase(key)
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

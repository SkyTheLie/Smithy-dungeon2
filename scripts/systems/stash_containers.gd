class_name StashContainers
extends RefCounted
## Containers at home (data/containers.json, rules in ShopGoods), split off from MetaState
## so that file stays readable: a container (or a backpack lying in the stash) holds pieces of its
## kind; every container has a uid. A container lies in the stash, or (a portable one like the
## key pouch) in the bag at home (MetaState.bag_model, also the safe place): every function here
## finds it by its uid in both and saves it where it lies.


const IN_STASH: String = "stash"
const IN_BAG: String = "bag"


# --- Finding a container -----------------------------------------------------------------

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


## The uid of the container on bag place `index` at home (0 = no container there).
static func bag_box_uid(index: int) -> int:
	var place: Dictionary = MetaState.bag_model().get_place(index)
	return int(place.get("uid", 0)) if ShopGoods.is_container(place) else 0


## Stash place of the container with `uid`, -1 if it is not in the stash.
static func container_index(uid: int) -> int:
	var own: Array[Dictionary] = MetaState.stash()
	for i in own.size():
		if ShopGoods.is_box(own[i]) and int(own[i].get("uid", 0)) == uid:
			return i
	return -1


## Bag place (at home) of the container with `uid`, -1 if it is not in the bag.
static func bag_index(uid: int) -> int:
	if uid <= 0:
		return -1
	var bag: Bag = MetaState.bag_model()
	for i in bag.places.size():
		if ShopGoods.is_container(bag.places[i]) and int(bag.places[i].get("uid", 0)) == uid:
			return i
	return -1


## The container with `uid` (a copy), wherever it lies at home; {} = there is none.
static func box_of(uid: int) -> Dictionary:
	var found: Dictionary = _find(uid)
	return {} if found.is_empty() else _box(found).duplicate(true)


## Where container `uid` lies: {"in": IN_STASH / IN_BAG, "at": its index there, "own": the stash,
## "bag": the bag (only if it lies there; _bag loads it when needed)}. {} = nowhere.
static func _find(uid: int) -> Dictionary:
	if uid <= 0:
		return {}
	var own: Array[Dictionary] = MetaState.stash()
	for i in own.size():
		if ShopGoods.is_box(own[i]) and int(own[i].get("uid", 0)) == uid:
			return {"in": IN_STASH, "at": i, "own": own}
	var bag: Bag = MetaState.bag_model()
	for i in bag.places.size():
		if ShopGoods.is_container(bag.places[i]) and int(bag.places[i].get("uid", 0)) == uid:
			return {"in": IN_BAG, "at": i, "own": own, "bag": bag}
	return {}


## The container itself (not a copy: changes go into `found`).
static func _box(found: Dictionary) -> Dictionary:
	if String(found["in"]) == IN_STASH:
		var own: Array[Dictionary] = found["own"]
		return own[int(found["at"])]
	return _bag(found).places[int(found["at"])]


## The bag at home of `found` (loaded once, so every change goes into the same bag).
static func _bag(found: Dictionary) -> Bag:
	if not found.has("bag"):
		found["bag"] = MetaState.bag_model()
	return found["bag"]


## Writes what changed (the stash, the bag) and saves the game.
static func _save(found: Dictionary, stash_changed: bool, bag_changed: bool) -> void:
	if stash_changed:
		MetaState.write_stash(found["own"])
	if bag_changed:
		MetaState.write_value("bag", _bag(found).contents())
	MetaState.save_game()


# --- Its contents ------------------------------------------------------------------------

## What lies in container `uid`: pieces with their place in its grid ({…, x, y, rot}; loot with
## its count). Older saves had a plain list: those pieces get a place now (ItemGrid.settle).
static func container_items(uid: int) -> Array[Dictionary]:
	return items_of(box_of(uid))


## What lies in the container `box` (a container piece, also one in the run's bag), placed.
static func items_of(box: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if box.is_empty():
		return list
	for entry: Variant in ItemGrid.settle((box.get("items", []) as Array).duplicate(true), ShopGoods.container_grid(String(box.get("id", "")))):
		if entry is Dictionary:
			list.append(entry)
	return list


## The grid of container `uid` (ShopGoods.container_grid), 1 × 1 if there is none.
static func container_grid(uid: int) -> Vector2i:
	var box: Dictionary = box_of(uid)
	return Vector2i.ONE if box.is_empty() else ShopGoods.container_grid(String(box.get("id", "")))


## Saves `items` as the contents of container `uid` (without save_game; StackSplit saves at the
## end). false = there is no such container.
static func write_items(uid: int, items: Array[Dictionary]) -> bool:
	var found: Dictionary = _find(uid)
	if found.is_empty():
		return false
	_box(found)["items"] = items
	if String(found["in"]) == IN_STASH:
		MetaState.write_stash(found["own"])
	else:
		MetaState.write_value("bag", _bag(found).contents())
	return true


# --- Putting in --------------------------------------------------------------------------

## true if stash piece `index` may go into container `uid`: on `cell` (turned `rot`), or
## anywhere for cell (-1, -1) (its kind, room in the grid or a stack of the same loot with room).
static func container_fits(uid: int, index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var found: Dictionary = _find(uid)
	var own: Array[Dictionary] = MetaState.stash()
	if found.is_empty() or index < 0 or index >= own.size():
		return false
	if String(found["in"]) == IN_STASH and int(found["at"]) == index:
		return false
	return not _container_spot(_box(found), own[index], cell, rot).is_empty()


## true if bag place `index` at home (inventory or safe place) may go into container `uid` on
## `cell` (turned `rot`), or anywhere for cell (-1, -1).
static func container_fits_from_bag(uid: int, index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var found: Dictionary = _find(uid)
	if found.is_empty():
		return false
	if String(found["in"]) == IN_BAG and int(found["at"]) == index:
		return false
	var place: Dictionary = _bag(found).get_place(index)
	return not place.is_empty() and not _container_spot(_box(found), place, cell, rot).is_empty()


## Where `piece` goes in container `box`: {"stack": i} onto item i (same loot with room), or
## {"x", "y", "rot"} a free spot; on `cell` only (cell (-1, -1) = stacks first, then the first
## free spot). {} = the wrong kind or no room.
static func _container_spot(box: Dictionary, piece: Dictionary, cell: Vector2i, rot: bool) -> Dictionary:
	var id: String = String(box.get("id", ""))
	if not ShopGoods.container_accepts(id, piece):
		return {}
	var items: Array[Dictionary] = items_of(box)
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


## Puts `piece` into `box` on its spot (_container_spot). Returns how many went in (loot: as far
## as its stack allows; 0 = nothing).
static func _put_in(box: Dictionary, piece: Dictionary, cell: Vector2i, rot: bool) -> int:
	var spot: Dictionary = _container_spot(box, piece, cell, rot)
	if spot.is_empty():
		return 0
	var items: Array[Dictionary] = items_of(box)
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
	return amount


## Stash piece `index` into container `uid`: on `cell` (turned `rot`), or anywhere for cell
## (-1, -1). Loot goes in as far as its stack allows (the rest stays in the stash). false =
## nothing changed.
static func container_put(uid: int, index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	if not container_fits(uid, index, cell, rot):
		return false
	var found: Dictionary = _find(uid)
	var own: Array[Dictionary] = found["own"]
	var piece: Dictionary = own[index]
	var amount: int = _put_in(_box(found), piece, cell, rot)
	if MetaState.is_loot(piece) and int(piece.get("count", 1)) > amount:
		piece["count"] = int(piece.get("count", 1)) - amount
	else:
		own.remove_at(index)
	_save(found, true, String(found["in"]) == IN_BAG)
	return true


## Bag place `index` at home into container `uid` (in the stash or in the bag itself): on `cell`
## (turned `rot`), or anywhere for cell (-1, -1). Loot goes in as far as its stack allows, the
## rest stays in the bag. false = nothing changed.
static func container_put_from_bag(uid: int, index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	if not container_fits_from_bag(uid, index, cell, rot):
		return false
	var found: Dictionary = _find(uid)
	var bag: Bag = _bag(found)
	var place: Dictionary = bag.get_place(index)
	var amount: int = _put_in(_box(found), place, cell, rot)
	if MetaState.is_loot(place) and int(place.get("count", 1)) > amount:
		place["count"] = int(place.get("count", 1)) - amount
	else:
		bag.take(index)
	_save(found, String(found["in"]) == IN_STASH, true)
	return true


# --- Inside and out ----------------------------------------------------------------------

## Moves item `slot` inside container `uid` to `cell` (turned `rot`); on the same loot with room
## it stacks. false = no room there.
static func container_move(uid: int, slot: int, cell: Vector2i, rot: bool) -> bool:
	var found: Dictionary = _find(uid)
	if found.is_empty():
		return false
	var box: Dictionary = _box(found)
	var items: Array[Dictionary] = items_of(box)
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
	_save(found, String(found["in"]) == IN_STASH, String(found["in"]) == IN_BAG)
	return true


## true if item `slot` of container `uid` may go into the bag at home on `cell` (turned `rot`;
## also the safe place, also onto a stack of the same loot with room).
static func container_fits_bag(uid: int, slot: int, cell: Vector2i, rot: bool) -> bool:
	var found: Dictionary = _find(uid)
	var items: Array[Dictionary] = [] if found.is_empty() else items_of(_box(found))
	if slot < 0 or slot >= items.size():
		return false
	return MetaState.put_into_bag(_bag(found), items[slot], cell, rot) > 0


## Item `slot` of container `uid` into the bag at home on `cell` (MetaState.put_into_bag): a stack
## goes as far as there is room, the rest stays in the container. The container may lie in the
## bag itself. false = nothing changed.
static func container_to_bag(uid: int, slot: int, cell: Vector2i, rot: bool) -> bool:
	var found: Dictionary = _find(uid)
	if found.is_empty():
		return false
	var box: Dictionary = _box(found)
	var items: Array[Dictionary] = items_of(box)
	if slot < 0 or slot >= items.size():
		return false
	var amount: int = MetaState.put_into_bag(_bag(found), items[slot], cell, rot)
	if amount <= 0:
		return false
	if MetaState.is_loot(items[slot]) and int(items[slot].get("count", 1)) > amount:
		items[slot]["count"] = int(items[slot].get("count", 1)) - amount
	else:
		items.remove_at(slot)
	box["items"] = items
	_save(found, String(found["in"]) == IN_STASH, true)
	return true


## One piece of item `slot` of container `uid` back into the stash, on `cell` turned `rot`
## (cell (-1, -1) = anywhere, also under "Kein Platz"). Loot comes out one at a time. false = no
## such piece, or no room on `cell`.
static func container_take(uid: int, slot: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var found: Dictionary = _find(uid)
	if found.is_empty():
		return false
	var own: Array[Dictionary] = found["own"]
	var box: Dictionary = _box(found)
	var items: Array[Dictionary] = items_of(box)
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
	_save(found, true, String(found["in"]) == IN_BAG)
	return true

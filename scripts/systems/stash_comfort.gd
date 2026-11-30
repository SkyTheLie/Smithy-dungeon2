class_name StashComfort
extends RefCounted
## Comfort in Egon's shop, split off from MetaState so that file stays readable: equipment sets
## (save what is worn, put it on again with one click), buying back the last sales of the day,
## locking stash pieces and sorting the stash. Everything is saved in the save slot through
## MetaState (read_value / write_value / save_game), like the rest of the game.


# --- Equipment sets (save what is worn, put it on again with one click) -----------------

const GEAR_SETS: int = 3


## The gear of set `number` (1..GEAR_SETS): {slot: "id|rarity|type"}; {} = not saved yet.
static func gear_set(number: int) -> Dictionary:
	var sets: Variant = MetaState.read_value("gear_sets", {})
	if not sets is Dictionary:
		return {}
	return ((sets as Dictionary).get(str(number), {}) as Dictionary).duplicate()


## Saves the gear worn now (not relics and potions: they are used up) as set `number`.
static func save_gear_set(number: int) -> void:
	if number < 1 or number > GEAR_SETS:
		return
	var worn: Dictionary = MetaState.equipment()
	var chosen: Dictionary = {}
	for slot: String in Content.gear_slots():
		if worn.has(slot):
			chosen[slot] = _piece_key(worn[slot])
	var sets: Variant = MetaState.read_value("gear_sets", {})
	var all: Dictionary = (sets as Dictionary).duplicate() if sets is Dictionary else {}
	all[str(number)] = chosen
	MetaState.write_value("gear_sets", all)
	MetaState.save_game()


## Puts on set `number`: every saved piece that lies in the stash goes onto its place (what was
## worn there goes into the stash). Returns how many pieces were changed (0 = nothing to do).
static func wear_gear_set(number: int) -> int:
	var chosen: Dictionary = gear_set(number)
	var changed: int = 0
	for slot: String in chosen:
		var worn: Dictionary = MetaState.equipment()
		if worn.has(slot) and _piece_key(worn[slot]) == String(chosen[slot]):
			continue
		var own: Array[Dictionary] = MetaState.stash()
		for i in own.size():
			if own[i].has("rarity") and _piece_key(own[i]) == String(chosen[slot]) and MetaState.slot_of(own[i]) == slot:
				if MetaState.equip(i, slot):
					changed += 1
				break
	return changed


static func _piece_key(piece: Dictionary) -> String:
	return "%s|%d|%s" % [String(piece.get("id", "")), int(piece.get("rarity", 1)), String(piece.get("type", ""))]


# --- Buying back (Egon's last sales of the day) ------------------------------------------

## How many sales Egon keeps for buying back (the newest first).
const BUY_BACK_PLACES: int = 3


## What was sold today and can be bought back: [{piece, gold}, …], newest first.
static func sold_today() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Variant in MetaState.read_value("sold_today", []):
		if entry is Dictionary:
			list.append((entry as Dictionary).duplicate(true))
	return list


static func remember_sold(piece: Dictionary, gold: int) -> void:
	var clean: Dictionary = piece.duplicate(true)
	for key: String in ["x", "y", "rot", "locked"]:
		clean.erase(key)
	var list: Array[Dictionary] = sold_today()
	list.push_front({"piece": clean, "gold": gold})
	while list.size() > BUY_BACK_PLACES:
		list.pop_back()
	MetaState.write_value("sold_today", list)


## Buys back sale `index` of today for the same price: into the stash (beside it if no room).
## false if there is no such sale or the box has too little gold.
static func buy_back(index: int) -> bool:
	var list: Array[Dictionary] = sold_today()
	if index < 0 or index >= list.size():
		return false
	var gold: int = int(list[index].get("gold", 0))
	if gold < 0 or gold > MetaState.box():
		return false
	MetaState.write_value("box", MetaState.box() - gold)
	var own: Array[Dictionary] = MetaState.stash()
	own.append(MetaState.owned_piece(list[index]["piece"]))
	MetaState.write_stash(own)
	list.remove_at(index)
	MetaState.write_value("sold_today", list)
	MetaState.save_game()
	return true


# --- Comfort in the stash: lock, sort -----------------------------------------------------

## Strg+click: locks stash place `index` (never sold, never moved by sorting) or unlocks it.
## Returns the new state.
static func toggle_lock(index: int) -> bool:
	var own: Array[Dictionary] = MetaState.stash()
	if index < 0 or index >= own.size():
		return false
	var locked: bool = not bool(own[index].get("locked", false))
	if locked:
		own[index]["locked"] = true
	else:
		own[index].erase("locked")
	MetaState.write_stash(own)
	MetaState.save_game()
	return locked


## How the stash is sorted next ("kind", "rarity", "value"), saved with the game.
const SORT_MODES: Array[String] = ["kind", "rarity", "value"]


static func sort_mode() -> String:
	var mode: String = String(MetaState.read_value("sort_mode", "kind"))
	return mode if SORT_MODES.has(mode) else "kind"


static func next_sort_mode() -> void:
	MetaState.write_value("sort_mode", SORT_MODES[(SORT_MODES.find(sort_mode()) + 1) % SORT_MODES.size()])
	MetaState.save_game()


## Packs the stash tightly: locked pieces stay where they are, the others are laid out again
## from the top left, sorted by `mode` (kind: gear, relics, potions, containers, backpacks, loot;
## rarity: rare first; value: what Egon pays, most first). What has no room stays beside it.
static func sort_stash(mode: String = "") -> void:
	if mode.is_empty():
		mode = sort_mode()
	var own: Array[Dictionary] = MetaState.stash()
	var locked: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for piece: Dictionary in own:
		if bool(piece.get("locked", false)) and ItemGrid.is_placed(piece):
			locked.append(piece)
		else:
			piece.erase("x")
			piece.erase("y")
			piece.erase("rot")
			rest.append(piece)
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sort_before(a, b, mode))
	var list: Array = []
	list.append_array(locked)
	list.append_array(rest)
	MetaState.write_stash(list)
	MetaState.save_game()


static func _sort_before(a: Dictionary, b: Dictionary, mode: String) -> bool:
	var keys_a: Array = _sort_keys(a, mode)
	var keys_b: Array = _sort_keys(b, mode)
	for i in keys_a.size():
		if keys_a[i] != keys_b[i]:
			return keys_a[i] < keys_b[i]
	return false


## Smaller comes first. Bigger pieces first inside the same group (they pack better).
static func _sort_keys(piece: Dictionary, mode: String) -> Array:
	var kind: int = 5
	if ShopGoods.is_relic(piece):
		kind = 1
	elif ShopGoods.is_potion(piece):
		kind = 2
	elif ShopGoods.is_container(piece):
		kind = 3
	elif ShopGoods.is_backpack(piece):
		kind = 4
	elif piece.has("rarity"):
		kind = 0
	var span: Vector2i = ShopGoods.piece_size(piece)
	var rarity: int = -ShopSlot.rarity_of(piece)
	var value: int = -ShopGoods.sell_price(piece)
	var name_key: String = String(piece.get("id", ""))
	match mode:
		"rarity":
			return [rarity, kind, -span.x * span.y, name_key]
		"value":
			return [value, kind, -span.x * span.y, name_key]
	return [kind, -span.x * span.y, rarity, name_key]

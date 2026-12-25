class_name MetaState
extends RefCounted
## What the player owns between runs, in one save per slot (A, B, C: user://save_<slot>.cfg).
## There is only this one save per slot, no saving by hand: it is written at the end of every day
## (end_run, after the night the merchant may steal), and after every buy and sale in the shop.
##   box    ALL gold at home lies in the small money box (Dose). It never goes into the dungeon
##          (there gold only comes from selling loot in the dungeon shop; what is left of it comes
##          home into the box). Buying, the lever and skills pay from it, selling to Egon fills it.
##          Safe up to data/meta.json money_box.limit; above it the merchant may steal on every
##          new day (roll_theft): spend it or risk it.
##   stash  the stash at home (a grid, stash_grid): loot brought home, gear, relics, potions and
##          backpacks; every piece {id, count, x, y, rot} (ItemGrid).
##   table, pulls_today, equipment, tutorial_done  Egon's shop (see below).
##   backpacks  the backpacks attached to the bag (BagLayout placements, attach_backpack).
##   backpack_tour_done  Egon showed once how a backpack goes from the stash onto the bag
##          (backpack_tour_due: the first backpack lies in the stash, none attached yet).
##   guide_done  the guide of the first run is over (DungeonGuide).
##   bag    the bag brought home ({id, count, x, y, rot}): loot stays in it between runs
##          (bag_places, Bag.restore at the start of a run); dragged into the stash in the shop.
##   day    one run = one day.
##   deaths, potions_unlocked  deaths in the dungeon; after the second one Egon shows the
##          potions (potion_tour_due), then potions come on the table and the potion place shows.
##          A potion on the hero lies in "potion_1" of the equipment (potion_slot_names).
##   rope_done, ruby_delivered  Egon's first errand (data/meta.json ruby_quest): the first boss
##          ends with a rope out of the dungeon (rope_due), then Egon takes the ruby (deliver_ruby).
## Rules about this gold live here (deposit / withdraw check the amounts); screens only call them.
## The chosen slot is a setting (user://settings.cfg, "save" / "slot"); the slot choice after the
## language choice sets it (SlotSelect).

const SLOTS: PackedStringArray = ["a", "b", "c"]
const SECTION: String = "meta"
const SETTINGS_SECTION: String = "save"
## From this rarity on a purchase at Egon's counts as rare (unlock "rare_buys").
const RARE_BUY: int = 3

static var _config: ConfigFile
## The slot in use ("" = not read from the settings yet).
static var _slot: String = ""


static func slot() -> String:
	if _slot.is_empty():
		_slot = String(WindowLayout.get_setting(SETTINGS_SECTION, "slot", SLOTS[0]))
		if not SLOTS.has(_slot):
			_slot = SLOTS[0]
	return _slot


## Uses slot `id` from now on (unknown ids are ignored) and remembers it in the settings.
static func set_slot(id: String) -> void:
	if not SLOTS.has(id):
		return
	_slot = id
	_config = null
	WindowLayout.set_setting(SETTINGS_SECTION, "slot", id)


static func path_of(id: String) -> String:
	return "user://save_%s.cfg" % id


## true if slot `id` (default: the slot in use) holds a game ("Weiter" in the main menu).
static func has_save(id: String = "") -> bool:
	return FileAccess.file_exists(path_of(slot() if id.is_empty() else id))


## {day, gold} of slot `id` without switching to it (the slot choice shows it); {} = empty.
static func peek(id: String) -> Dictionary:
	if not has_save(id):
		return {}
	var config := ConfigFile.new()
	config.load(path_of(id))
	var gold: int = int(config.get_value(SECTION, "purse", 0)) + int(config.get_value(SECTION, "box", 0))
	for entry: Variant in config.get_value(SECTION, "stash", []):
		if entry is Dictionary and String((entry as Dictionary).get("id", "")) == Bag.GOLD:
			gold += int((entry as Dictionary).get("count", 0))
	return {"day": int(config.get_value(SECTION, "day", 1)), "gold": gold}


## Deletes the save of slot `id` for good (the slot choice asks first). false if it had none.
static func delete_slot(id: String) -> bool:
	if not SLOTS.has(id) or not has_save(id):
		return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path_of(id)))
	if id == slot():
		_config = null
	return true


## "Neues Spiel": the slot in use starts over (day 1, nothing owned) and is saved at once.
static func start_new() -> void:
	_config = ConfigFile.new()
	write_value("day", 1)
	write_value("level", 0)
	write_value("skill_points", int(Skills.levels().get("start_points", 0)))
	save_game()


# --- Player level, EXP, skills (Skills, data/levels.json, data/skills.json) ----------

## The player level: a new game starts at 0, level 1 brings the first skill point.
static func level() -> int:
	return int(read_value("level", 0))


## EXP collected towards the next level.
static func exp_points() -> int:
	return int(read_value("exp", 0))


static func skill_points() -> int:
	return int(read_value("skill_points", int(Skills.levels().get("start_points", 0))))


## Adds the EXP of a run; every level reached gives skill points. Returns the levels gained.
static func add_exp(amount: int) -> int:
	if amount <= 0:
		return 0
	var current: int = exp_points() + amount
	var lvl: int = level()
	var gained: int = 0
	while Skills.exp_to_next(lvl) > 0 and current >= Skills.exp_to_next(lvl):
		current -= Skills.exp_to_next(lvl)
		lvl += 1
		gained += 1
	if Skills.exp_to_next(lvl) == 0:
		current = 0
	write_value("level", lvl)
	write_value("exp", current)
	write_value("skill_points", skill_points() + gained * int(Skills.levels().get("points_per_level", 1)))
	save_game()
	return gained


static func skill_level(id: String) -> int:
	return int((read_value("skills", {}) as Dictionary).get(id, 0))


## Learns the next level of skill `id`: pays gold (box) and skill points. false (nothing
## changes) if Skills.problem says why not.
static func buy_skill(id: String) -> bool:
	if not Skills.problem(id).is_empty():
		return false
	var gold: int = Skills.next_gold(id)
	var points: int = Skills.next_points(id)
	write_value("box", box() - gold)
	write_value("skill_points", skill_points() - points)
	var learned: Dictionary = (read_value("skills", {}) as Dictionary).duplicate()
	learned[id] = skill_level(id) + 1
	write_value("skills", learned)
	# A new backpack comes into the stash (attached in the shop, tab Inventar).
	var backpack: String = String((Skills.data(id).get("effect", {}) as Dictionary).get("backpack", ""))
	if not backpack.is_empty():
		_give_to_stash(owned_piece({"id": backpack, "backpack": true}))
	save_game()
	return true


# --- Backpacks (data/backpacks.json, BagLayout) --------------------------------------
# A backpack is a piece in the stash ({id, backpack: true, uid, items}) until it is attached to
# the bag (Inventar tab in the shop); then it is a placement {"id", "key", "x", "y", "rot"} in
# "backpacks" and not in the stash any more. The same kind may hang there more than once (each
# its own key, BagLayout.new_key). In the stash a backpack is a container (container_put): what
# lies in it goes onto its cells when it is attached, and what lies on its cells goes back into
# it when it is taken off.

## The backpacks attached to the bag (an invalid save gives none).
static func backpacks() -> Array:
	var list: Array = []
	for entry: Variant in read_value("backpacks", []):
		if entry is Dictionary:
			list.append((entry as Dictionary).duplicate())
	return list if BagLayout.is_valid(list) else []


## How many backpacks may be attached: meta.json bag.backpack_slots, one more per level of the
## skill Rucksack-Platz (skills.json effect backpack_slots), never more than bag.backpack_max.
static func backpack_limit() -> int:
	var rules: Dictionary = Content.meta("bag")
	var limit: int = maxi(0, int(rules.get("backpack_slots", 1)) + int(Skills.bonus("backpack_slots")))
	return mini(limit, int(rules.get("backpack_max", limit)))


## true while one more backpack may be attached (backpack_limit not reached).
static func can_attach_backpack() -> bool:
	return backpacks().size() < backpack_limit()


## Attaches the backpack lying on stash place `index` with its top left on `at` (turned `rot`).
## false (nothing changes) for something else, at the backpack_limit, or if the bag would not be allowed
## (BagLayout.is_valid: touching, nothing covered, inside the board, not the same backpack twice).
static func attach_backpack(index: int, at: Vector2i, rot: bool) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size() or not ShopGoods.is_backpack(own[index]) or not can_attach_backpack():
		return false
	var id: String = String(own[index]["id"])
	var before: Array = backpacks()
	var key: String = BagLayout.new_key(before, id)
	var next: Array = before.duplicate(true)
	next.append({"id": id, "key": key, "x": at.x, "y": at.y, "rot": rot})
	if not BagLayout.is_valid(next):
		return false
	# What lies in the backpack goes onto its cells (else anywhere in the bag); if something does
	# not fit at all, everything stays as it was.
	var saved_bag: Array = read_value("bag", [])
	write_value("backpacks", next)
	var bag: Bag = bag_model()
	var own_cells: Array[Vector2i] = BagLayout.cells_of(next.back())
	for stored: Variant in own[index].get("items", []):
		if not stored is Dictionary or not _put_in_bag(bag, _bag_piece(stored), own_cells):
			write_value("backpacks", before)
			write_value("bag", saved_bag)
			return false
	own.remove_at(index)
	write_stash(own)
	save_bag(bag)
	return true


## Puts `piece` (as the bag holds it) into `bag`: first onto a cell of `prefer`, else anywhere
## in the bag. false if it fits nowhere.
static func _put_in_bag(bag: Bag, piece: Dictionary, prefer: Array[Vector2i]) -> bool:
	if piece.is_empty():
		return false
	var span: Vector2i = Bag.size_of(piece)
	var turns: Array[bool] = [false]
	if span.x != span.y:
		turns.append(true)
	for rot: bool in turns:
		for cell: Vector2i in prefer:
			if bag.fits_piece(piece, cell, rot):
				var placed: Dictionary = piece.duplicate()
				placed.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
				return bag.put_place(placed)
	var spot: Dictionary = bag.free_spot_for(piece, Bag.MAIN)
	if spot.is_empty():
		return false
	var anywhere: Dictionary = piece.duplicate()
	anywhere.merge(spot, true)
	return bag.put_place(anywhere)


## Attaches stash place `index` where it fits first (BagLayout.first_spot). false if nowhere.
static func attach_backpack_anywhere(index: int) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size() or not ShopGoods.is_backpack(own[index]):
		return false
	var spot: Dictionary = BagLayout.first_spot(backpacks(), String(own[index]["id"]))
	return not spot.is_empty() and attach_backpack(index, Vector2i(int(spot["x"]), int(spot["y"])), bool(spot["rot"]))


## Moves the attached backpack named `key` (BagLayout.key_of) to `at` (turned `rot`). false if it
## is not attached, something lies on it or the bag would not be allowed.
static func place_backpack(key: String, at: Vector2i, rot: bool) -> bool:
	if backpack_in_use(key):
		return false
	var before: Array = backpacks()
	if BagLayout.without(before, key).size() == before.size():
		return false
	var next: Array = BagLayout.with_moved(before, key, at, rot)
	if not BagLayout.is_valid(next):
		return false
	write_value("backpacks", next)
	save_game()
	return true


## Takes the attached backpack named `key` off into the stash: on `cell` (turned `rot`), or
## anywhere for cell (-1, -1). What lies on its cells goes into it (a piece lying half on it
## too). false if it is not attached, others hang only on it, there is no room, or something on
## it cannot go into a backpack (a quest stone, gold).
static func detach_backpack(key: String, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var before: Array = backpacks()
	var id: String = BagLayout.id_of_key(before, key)
	var next: Array = BagLayout.without(before, key)
	if id.is_empty() or next.size() == before.size() or not BagLayout.is_valid(next):
		return false
	var bag: Bag = bag_model()
	var items: Array = []
	var on_it: Array[int] = _places_on_backpack(bag, key)
	for i: int in on_it:
		var place: Dictionary = bag.get_place(i).duplicate()
		for field: String in ["x", "y", "rot"]:
			place.erase(field)
		if not ShopGoods.container_accepts(id, place):
			return false
		items.append(place)
	# In the backpack's own grid (like the stash); if something has no room there, it stays on.
	ItemGrid.settle(items, ShopGoods.container_grid(id))
	for stored: Variant in items:
		if not ItemGrid.is_placed(stored):
			return false
	var own: Array[Dictionary] = stash()
	var piece: Dictionary = owned_piece({"id": id, "backpack": true, "items": items})
	if cell == Vector2i(-1, -1):
		var spot: Dictionary = ItemGrid.free_spot(own, stash_grid(), piece)
		if spot.is_empty():
			return false
		piece.merge(spot, true)
	elif ItemGrid.fits(own, stash_grid(), piece, cell, rot):
		piece.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
	else:
		return false
	own.append(piece)
	write_stash(own)
	on_it.sort()
	on_it.reverse()
	for i: int in on_it:
		bag.take(i)
	write_value("bag", bag.contents())
	write_value("backpacks", next)
	save_game()
	return true


## Indices of the bag places lying (also partly) on the cells of the backpack named `key`.
static func _places_on_backpack(bag: Bag, key: String) -> Array[int]:
	var list: Array[int] = []
	for i in bag.size():
		for cell: Vector2i in Bag.cells_of_place(bag.get_place(i)):
			if bag.cells.get(cell, "") == key:
				list.append(i)
				break
	return list


## Puts `piece` into the stash (first free spot; no room: beside the grid).
static func _give_to_stash(piece: Dictionary) -> void:
	var own: Array[Dictionary] = stash()
	own.append(piece)
	write_stash(own)


## The relic places on the hero now: "relic_1" and one more per skill level (data/skills.json
## relic_slots, at most relic_slots_max).
static func relic_slot_names() -> Array[String]:
	var count: int = clampi(1 + int(Skills.bonus("relic_slots")), 1, int(Content.get_file("skills").get("relic_slots_max", 3)))
	var names: Array[String] = []
	for i in count:
		names.append("relic_%d" % (i + 1))
	return names


## All gold at home (one source). Callers check amounts before taking from it.
static func box() -> int:
	return int(read_value("box", 0))


## Older saves kept gold outside the box (a number "purse", a coin bag "gold" in the inventory):
## it goes into the box once, when the save is read.
static func _move_old_gold() -> void:
	var gold: int = int(_config.get_value(SECTION, "purse", 0))
	var own: Array = []
	for entry: Variant in _config.get_value(SECTION, "stash", []):
		if entry is Dictionary and String((entry as Dictionary).get("id", "")) == Bag.GOLD and not ShopGoods.is_relic(entry):
			gold += int((entry as Dictionary).get("count", 0))
		else:
			own.append(entry)
	if gold <= 0 and not _config.has_section_key(SECTION, "purse"):
		return
	_config.set_value(SECTION, "stash", own)
	_config.set_value(SECTION, "box", int(_config.get_value(SECTION, "box", 0)) + maxi(0, gold))
	_config.erase_section_key(SECTION, "purse")


static func day() -> int:
	return int(read_value("day", 1))


## Gold the merchant took on the last new day (0 = nothing), for his excuse in the shop.
static func last_theft() -> int:
	return int(read_value("last_theft", 0))


## Gold out of the box as a stack (Bag.GOLD) into the bag at home, to take it into the dungeon:
## `amount` on `cell` (onto a gold stack there with room, or free cells; turned `rot`). Does not
## all of it fit there (full stack, safe place only up to the box size), only as much as fits
## goes, the rest stays in the box. Only the box pays at Egon's; after the run the gold of the
## bag goes back into the box. false (nothing changes) if the box has not that much, amount <= 0
## or not one gold fits.
static func box_to_bag(amount: int, cell: Vector2i, rot: bool = false) -> bool:
	if amount <= 0 or amount > box():
		return false
	var bag: Bag = bag_model()
	var put: int = bag.fit_on(cell, Bag.GOLD, amount)
	if put <= 0 or not bag.stack_onto(cell, Bag.GOLD, put, rot):
		return false
	write_value("box", box() - put)
	save_bag(bag)
	return true


## true if at least one of `amount` gold from the box would go onto `cell` of the bag at home
## (box_to_bag puts as much as fits).
static func box_fits_bag(amount: int, cell: Vector2i, rot: bool = false) -> bool:
	if amount <= 0 or amount > box():
		return false
	var bag: Bag = bag_model()
	var put: int = bag.fit_on(cell, Bag.GOLD, amount)
	return put > 0 and bag.stack_onto(cell, Bag.GOLD, put, rot)


## The gold stack on bag place `index` back into the box. false if there is no gold.
static func bag_to_box(index: int) -> bool:
	var bag: Bag = bag_model()
	var place: Dictionary = bag.get_place(index)
	if place.is_empty() or String(place.get("id", "")) != Bag.GOLD:
		return false
	bag.take(index)
	write_value("box", box() + maxi(0, int(place.get("count", 0))))
	save_bag(bag)
	return true


## Safe in the box: data/meta.json money_box.limit, plus the skill Größere Dose (box_limit).
static func box_limit() -> int:
	return int(Content.meta("money_box").get("limit", 200)) + int(Skills.bonus("box_limit"))


# --- Dungeons (data/dungeons.json) -------------------------------------------------

## Dungeons won in this save slot (ids, each once).
static func won_dungeons() -> Array:
	return read_value("won_dungeons", [])


static func has_won(id: String) -> bool:
	return won_dungeons().has(id)


## Dungeon `id` was won: remembered (opens what needs it: dungeons, materials) and saved.
static func win_dungeon(id: String) -> void:
	if id.is_empty() or has_won(id):
		return
	var list: Array = won_dungeons().duplicate()
	list.append(id)
	write_value("won_dungeons", list)
	save_game()


## A dungeons.json / shop.json "unlock" in this save slot: {"quest": id} = Egon's quest done,
## {"dungeon": id} = that dungeon won,
## {"level": n} = player level n; both may stand together, {} is always met.
static func meets(unlock: Dictionary) -> bool:
	# "open": that dungeon can be entered (its own unlock is met).
	if unlock.has("open") and not is_dungeon_open(String(unlock["open"])):
		return false
	if unlock.has("dungeon") and not has_won(String(unlock["dungeon"])):
		return false
	if unlock.has("quest") and not quest_done(String(unlock["quest"])):
		return false
	return level() >= int(unlock.get("level", 0))


## Dungeon `id` can be entered (its dungeons.json "unlock" is met).
static func is_dungeon_open(id: String) -> bool:
	return (Content.dungeons().has(id) or id == Content.ENDLESS) and meets(Content.dungeon(id).get("unlock", {}))


## Deepest floor ever reached in the endless dungeon (0 = never there).
static func depth_record() -> int:
	return int(read_value("depth_record", 0))


## A run in the endless dungeon ended on floor `reached`; true (and Egon talks about it,
## take_depth_news) if that is a new record.
static func note_depth(reached: int) -> bool:
	if reached <= depth_record():
		return false
	write_value("depth_record", reached)
	write_value("depth_news", reached > 1)
	save_game()
	return true


## true once after a new record.
static func take_depth_news() -> bool:
	if not bool(read_value("depth_news", false)):
		return false
	write_value("depth_news", false)
	save_game()
	return true


## The stash (Egon's shop, data/meta.json "stash"): a grid of pieces (ItemGrid), every piece
## {id, count, x, y, rot, …}; a piece without "x" has no room in the grid and lies beside it.
## Loot stacks up to its loot.json "stack" (bombs 5); a bigger count (older saves) is split into
## full stacks. Always settled: every piece that can lie in the grid lies there.
static func stash() -> Array[Dictionary]:
	var list: Array = []
	for entry: Variant in read_value("stash", []):
		if not entry is Dictionary:
			continue
		var piece: Dictionary = (entry as Dictionary).duplicate()
		var count: int = int(piece.get("count", 1))
		var stack: int = loot_stack(String(piece.get("id", "")))
		if is_loot(piece) and count > stack:
			var first: bool = true
			while count > 0:
				var part: Dictionary = piece.duplicate()
				part["count"] = mini(count, stack)
				count -= int(part["count"])
				if not first:
					part.erase("x")
					part.erase("y")
				first = false
				list.append(part)
		else:
			list.append(piece)
	ItemGrid.settle(list, stash_grid())
	var typed: Array[Dictionary] = []
	for piece: Variant in list:
		typed.append(piece)
	return typed


## Width × height of the stash grid (data/meta.json stash, plus the columns and rows from trades).
static func stash_grid() -> Vector2i:
	var rules: Dictionary = Content.meta("stash")
	return Vector2i(maxi(1, int(rules.get("columns", 5))) + stash_extra_columns(), maxi(1, int(rules.get("rows", 4))) + stash_extra_rows())


## Rows the stash gained by trades (data/trades.json get.stash_rows, one per dungeon).
static func stash_extra_rows() -> int:
	return maxi(0, int(read_value("stash_extra_rows", 0)))


## Columns the stash gained by trades (data/trades.json get.stash_columns).
static func stash_extra_columns() -> int:
	return maxi(0, int(read_value("stash_extra_columns", 0)))


## Ids of the once-only trades already done in this save.
static func trades_done() -> Array:
	return (read_value("trades_done", []) as Array).duplicate()


static func trade_done(id: String) -> bool:
	return trades_done().has(id)


## true for loot (not gear, a relic, a potion, a backpack or a container).
static func is_loot(piece: Dictionary) -> bool:
	return not (piece.has("rarity") or ShopGoods.is_relic(piece) or ShopGoods.is_potion(piece) or ShopGoods.is_backpack(piece) or ShopGoods.is_container(piece))


## How many of loot `id` lie on one place (loot.json "stack", at least 1).
static func loot_stack(id: String) -> int:
	return maxi(1, int(Content.material(id).get("stack", 1)))


## Index of the stash piece on `cell` that is loot `id` with room for more (a stack), -1 = none.
static func stash_stack_at(own: Array[Dictionary], cell: Vector2i, id: String, skip: int = -1) -> int:
	var at: int = ItemGrid.index_at(own, cell)
	if at < 0 or at == skip or not is_loot(own[at]) or String(own[at].get("id", "")) != id:
		return -1
	return at if int(own[at].get("count", 1)) < loot_stack(id) else -1


## Puts `count` of loot `id` into `own`: first onto stacks of it with room, the rest as new
## stacks (without a place; _write_stash settles them).
static func _add_loot(own: Array[Dictionary], id: String, count: int) -> void:
	var stack: int = loot_stack(id)
	for piece: Dictionary in own:
		if count <= 0:
			return
		if is_loot(piece) and String(piece.get("id", "")) == id and int(piece.get("count", 1)) < stack:
			var add: int = mini(count, stack - int(piece.get("count", 1)))
			piece["count"] = int(piece.get("count", 1)) + add
			count -= add
	while count > 0:
		var part: int = mini(count, stack)
		own.append({"id": id, "count": part})
		count -= part


## true if `count` of loot `id` fit into the stash (stacks with room, then free places).
static func _stash_takes_loot(own: Array[Dictionary], id: String, count: int) -> bool:
	var test: Array[Dictionary] = []
	for piece: Dictionary in own:
		test.append(piece.duplicate())
	_add_loot(test, id, count)
	for piece: Dictionary in ItemGrid.settle(test, stash_grid()):
		if not ItemGrid.is_placed(piece):
			return false
	return true


## Saves `list` as the stash, settled on the grid (call save_game after it).
static func write_stash(list: Array) -> void:
	write_value("stash", ItemGrid.settle(list, stash_grid()))


## Drag and drop in the stash: piece `index` goes with its top left onto `cell`, turned when
## `rot` (also a piece that had no room). On exactly one other piece the two swap if the other one
## fits where the dragged one was. false = nothing changed.
static func move_in_stash(index: int, cell: Vector2i, rot: bool) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size():
		return false
	var piece: Dictionary = own[index]
	# Onto a stack of the same loot with room: as much as fits goes onto it.
	var stack_at: int = stash_stack_at(own, cell, String(piece.get("id", "")), index) if is_loot(piece) else -1
	if stack_at >= 0:
		var add: int = mini(int(piece.get("count", 1)), loot_stack(String(piece["id"])) - int(own[stack_at].get("count", 1)))
		own[stack_at]["count"] = int(own[stack_at].get("count", 1)) + add
		piece["count"] = int(piece.get("count", 1)) - add
		if int(piece["count"]) <= 0:
			own.remove_at(index)
		write_stash(own)
		save_game()
		return true
	var span: Vector2i = ShopGoods.piece_size(piece)
	if span.x == span.y:
		rot = false
	var grid: Vector2i = stash_grid()
	if ItemGrid.fits(own, grid, piece, cell, rot, [index]):
		piece["x"] = cell.x
		piece["y"] = cell.y
		piece["rot"] = rot
		write_stash(own)
		save_game()
		return true
	var under: Array[int] = []
	for c: Vector2i in ItemGrid.cells_of(piece, cell, rot):
		if not Rect2i(Vector2i.ZERO, grid).has_point(c):
			return false
		var other: int = ItemGrid.index_at(own, c)
		if other >= 0 and other != index and not under.has(other):
			under.append(other)
	if under.size() != 1 or not ItemGrid.is_placed(piece):
		return false
	var target: Dictionary = own[under[0]]
	var old := Vector2i(int(piece["x"]), int(piece["y"]))
	var old_rot: bool = bool(piece.get("rot", false))
	piece["x"] = cell.x
	piece["y"] = cell.y
	piece["rot"] = rot
	for turn: bool in [bool(target.get("rot", false)), not bool(target.get("rot", false))]:
		if ItemGrid.fits(own, grid, target, old, turn, [under[0]]):
			target["x"] = old.x
			target["y"] = old.y
			target["rot"] = turn
			write_stash(own)
			save_game()
			return true
	piece["x"] = old.x
	piece["y"] = old.y
	piece["rot"] = old_rot
	return false


# --- Egon's shop: table, inventory (stash), equipment -----------------------------
# The inventory is the stash: loot {id, count} and gear {id, count 1, rarity} in one list.
# Rules about prices and goods: ShopGoods. Every change is saved at once (gold moves).

## Egon's table: ShopGoods.empty_table() places, each {} or {id, rarity, price}. Empty before the
## first pull of the lever.
static func table() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Variant in read_value("table", []):
		list.append((entry as Dictionary).duplicate() if entry is Dictionary else {})
	return list


## Pulls of the lever today (the price grows with them, a new day starts at 0).
static func pulls_today() -> int:
	return int(read_value("pulls_today", 0))


## Lever pulls since rarer goods (R2 or more) last came on the table today: the chances get better
## with each (ShopGoods.rarity_weights); a rarer piece on the table starts them over at 0.
static func lucky_pulls() -> int:
	return int(read_value("lucky_pulls", 0))


static func lever_price() -> int:
	return ShopGoods.roll_price(pulls_today())


## The lever: pays lever_price() from the box and lays new goods on the table. false (nothing
## changes) without enough gold.
static func pull_lever(rng: RandomNumberGenerator) -> bool:
	var price: int = lever_price()
	if price > box():
		return false
	write_value("box", box() - price)
	var table: Array[Dictionary] = ShopGoods.roll(rng, lucky_pulls(), price > 0)
	write_value("table", table)
	write_value("pulls_today", pulls_today() + 1)
	# A rarer piece came: the better chances start over; otherwise they grow.
	var rare: bool = table.any(func(piece: Dictionary) -> bool: return not ShopGoods.is_potion(piece) and int(piece.get("rarity", 1)) >= 2)
	write_value("lucky_pulls", 0 if rare else lucky_pulls() + 1)
	save_game()
	Progress.add_count("rerolls")
	return true


## Buys table place `index` into the stash (first free spot, or on `cell` turned `rot` when it
## was dragged there). `free` = Egon's gift (tutorial). false for an empty place, too little gold
## or no room on `cell`.
static func buy(index: int, free: bool = false, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var list: Array[Dictionary] = table()
	if index < 0 or index >= list.size() or list[index].is_empty():
		return false
	var piece: Dictionary = list[index]
	var price: int = 0 if free else int(piece.get("price", 0))
	if price < 0 or price > box():
		return false
	var own: Array[Dictionary] = stash()
	# Loot from the table (bombs): onto a stack of it with room, or a stack of its own.
	if is_loot(piece):
		var id: String = String(piece["id"])
		var count: int = maxi(1, int(piece.get("count", 1)))
		var onto: int = stash_stack_at(own, cell, id) if cell != Vector2i(-1, -1) else -1
		var loot: Dictionary = {"id": id, "count": count}
		if onto >= 0:
			if int(own[onto].get("count", 1)) + count > loot_stack(id):
				return false
			own[onto]["count"] = int(own[onto].get("count", 1)) + count
		elif cell != Vector2i(-1, -1):
			if not ItemGrid.fits(own, stash_grid(), loot, cell, rot):
				return false
			loot.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
			own.append(loot)
		elif _stash_takes_loot(own, id, count):
			_add_loot(own, id, count)
		else:
			return false
		list[index] = {}
		write_value("table", list)
		write_stash(own)
		write_value("box", box() - price)
		save_game()
		if not free:
			Progress.add_count("egon_buys")
		return true
	var owned: Dictionary = owned_piece(piece)
	# Dragged onto the stash: it must fit where it was dropped.
	if cell != Vector2i(-1, -1):
		if not ItemGrid.fits(own, stash_grid(), owned, cell, rot):
			return false
		owned.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
	# Bought by a click: a full stash takes nothing (Egon's gift still comes, even without room).
	elif not free and ItemGrid.free_spot(own, stash_grid(), owned).is_empty():
		return false
	list[index] = {}
	write_value("table", list)
	own.append(owned)
	write_stash(own)
	write_value("box", box() - price)
	save_game()
	if not free:
		_count_buy(piece)
	return true


## Progress counters of a paid purchase (egon_buys, rare_buys).
## true if table piece `piece` has a free spot anywhere in the stash (loot: also on a stack).
static func stash_has_room_for(piece: Dictionary) -> bool:
	var own: Array[Dictionary] = stash()
	if is_loot(piece):
		return _stash_takes_loot(own, String(piece["id"]), maxi(1, int(piece.get("count", 1))))
	return not ItemGrid.free_spot(own, stash_grid(), owned_piece(piece)).is_empty()


static func _count_buy(piece: Dictionary) -> void:
	Progress.add_count("egon_buys")
	var rarity: int = ShopGoods.relic_rarity(String(piece["id"])) if ShopGoods.is_relic(piece) else int(piece.get("rarity", 1))
	if rarity >= RARE_BUY:
		Progress.add_count("rare_buys")


## A potion from table place `index` dragged straight onto potion place `slot`: paid and worn at
## once. A potion that was worn there goes to the first free spot of the stash. false for no
## potion, a wrong place, too little gold or no room for the old potion.
static func buy_and_wear(index: int, slot: String) -> bool:
	var list: Array[Dictionary] = table()
	if index < 0 or index >= list.size() or list[index].is_empty():
		return false
	var piece: Dictionary = list[index]
	if not ShopGoods.is_potion(piece) or not potions_unlocked() or not potion_slot_names().has(slot):
		return false
	var price: int = int(piece.get("price", 0))
	if price < 0 or price > box():
		return false
	var worn: Dictionary = equipment()
	var own: Array[Dictionary] = stash()
	if worn.has(slot):
		var back: Dictionary = owned_piece(worn[slot])
		var spot: Dictionary = ItemGrid.free_spot(own, stash_grid(), back)
		if spot.is_empty():
			return false
		back.merge(spot, true)
		own.append(back)
	worn[slot] = _worn(piece)
	list[index] = {}
	write_value("table", list)
	write_stash(own)
	write_value("equipment", worn)
	write_value("box", box() - price)
	save_game()
	_count_buy(piece)
	return true


## A piece as it lies in the inventory: gear {id, count 1, rarity}, relic {id, count 1, relic, left},
## potion {id, count 1, potion}, container {id, count 1, container, uid, items} (a new uid if it
## has none: the shop finds an open container by it).
static func owned_piece(piece: Dictionary) -> Dictionary:
	if ShopGoods.is_relic(piece):
		return {"id": String(piece["id"]), "count": 1, "relic": true, "left": int(piece.get("left", -1))}
	if ShopGoods.is_potion(piece):
		return {"id": String(piece["id"]), "count": 1, "potion": true}
	if ShopGoods.is_box(piece):
		# Containers and backpacks hold pieces (container_put); the shop finds one by its uid.
		var uid: int = int(piece.get("uid", 0))
		if uid <= 0:
			uid = int(read_value("next_uid", 1))
			write_value("next_uid", uid + 1)
		var flag: String = "backpack" if ShopGoods.is_backpack(piece) else "container"
		return {"id": String(piece["id"]), "count": 1, flag: true, "uid": uid, "items": (piece.get("items", []) as Array).duplicate(true)}
	var gear: Dictionary = {"id": String(piece["id"]), "count": 1, "rarity": int(piece.get("rarity", 1))}
	if not String(piece.get("type", "")).is_empty():
		gear["type"] = String(piece["type"])
	return gear


## As it is worn: the same without the count.
static func _worn(piece: Dictionary) -> Dictionary:
	var worn: Dictionary = owned_piece(piece)
	worn.erase("count")
	return worn


## The slot a piece goes into: the first free relic place for relics, the first free potion place
## for potions (all full: the first one), else gear.json "slot" ("" = cannot be worn).
static func slot_of(piece: Dictionary) -> String:
	if ShopGoods.is_relic(piece):
		return _first_free(relic_slot_names())
	if ShopGoods.is_potion(piece):
		return _first_free(potion_slot_names()) if potions_unlocked() else ""
	if ShopGoods.is_backpack(piece):
		return ""
	return String(Content.gear_item(String(piece.get("id", ""))).get("slot", ""))


static func _first_free(names: Array[String]) -> String:
	if names.is_empty():
		return ""
	var worn: Dictionary = equipment()
	for name: String in names:
		if not worn.has(name):
			return name
	return names[0]


# --- Potions (data/potions.json) -------------------------------------------------------

## The potion places on the hero: "potion_1" … (potions.json slots, more with the skill
## Trankgürtel "potion_slots", at most slots_max).
static func potion_slot_names() -> Array[String]:
	var names: Array[String] = []
	var base: int = maxi(0, int(Content.potions().get("slots", 1)))
	var count: int = clampi(base + int(Skills.bonus("potion_slots")), base, maxi(base, int(Content.potions().get("slots_max", base))))
	for i in count:
		names.append("potion_%d" % (i + 1))
	return names


## Deaths in the dungeon in this save slot (fleeing does not count).
static func deaths() -> int:
	return int(read_value("deaths", 0))


## A death in the dungeon: counted and saved.
static func add_death() -> void:
	write_value("deaths", deaths() + 1)
	save_game()


## What killed the player last (RunState.last_hit_cause: "trap", "bomb", "lava", "rock",
## "enemy:<id>"); Egon comments it once at the next visit (story.json death_lines). "" = nothing.
static func last_death_cause() -> String:
	return String(read_value("last_death", ""))


static func set_last_death_cause(cause: String) -> void:
	write_value("last_death", cause)
	save_game()


## true once Egon showed the potions (then potions come on the table and the potion place shows).
static func potions_unlocked() -> bool:
	return bool(read_value("potions_unlocked", false))


## true if Egon's potion show is due: died often enough (potions.json unlock_deaths), not shown yet.
static func potion_tour_due() -> bool:
	return tutorial_done() and not potions_unlocked() and deaths() >= int(Content.potions().get("unlock_deaths", 2))


## Egon's potion show: he turns the table once (free, not a pull of the day): only the potion
## he gives away lies on it (ShopGoods.potion_table).
static func lay_potion_table() -> void:
	write_value("table", ShopGoods.potion_table())
	save_game()


static func unlock_potions() -> void:
	write_value("potions_unlocked", true)
	save_game()


## The potions on the hero: [{slot, id}, …] in place order.
static func worn_potions() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var worn: Dictionary = equipment()
	for place: String in potion_slot_names():
		if worn.has(place) and ShopGoods.is_potion(worn[place]):
			list.append({"slot": place, "id": String((worn[place] as Dictionary).get("id", ""))})
	return list


## A potion was drunk in the dungeon: it is gone from potion place `place`. false if none was there.
static func use_potion(place: String) -> bool:
	var worn: Dictionary = equipment()
	if not potion_slot_names().has(place) or not worn.has(place) or not ShopGoods.is_potion(worn[place]):
		return false
	worn.erase(place)
	write_value("equipment", worn)
	save_game()
	return true


## Sells inventory place `index` (the whole stack) to Egon: ShopGoods.sell_price goes into the
## box. Returns the gold (0 = nothing sold).
static func sell(index: int) -> int:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size() or String(own[index].get("id", "")) == Bag.GOLD:
		return 0
	# Quest stones are not for sale (Egon wants them for his quest); locked pieces neither.
	if Quests.is_stone(String(own[index].get("id", ""))) or bool(own[index].get("locked", false)):
		return 0
	var gold: int = ShopGoods.sell_price(own[index])
	# A container or backpack with something in it is not for sale (sell_price 0).
	if gold <= 0 and ShopGoods.is_box(own[index]):
		return 0
	StashComfort.remember_sold(own[index], gold)
	own.remove_at(index)
	write_stash(own)
	write_value("box", box() + gold)
	save_game()
	return gold


# --- Egon's quests (data/quests.json, rules in Quests) ---------------------------------

static func quests_done() -> Array:
	return read_value("quests_done", [])


static func quest_done(id: String) -> bool:
	return quests_done().has(id)


## Where Egon's shop stands now (data/quests.json locations): where the last quest sent him.
static func location() -> String:
	return String(read_value("location", Quests.start()))


## Quests Egon has told about already (he tells each once).
static func quest_announced(id: String) -> bool:
	return (read_value("quests_announced", []) as Array).has(id)


static func announce_quest(id: String) -> void:
	var list: Array = (read_value("quests_announced", []) as Array).duplicate()
	if not list.has(id):
		list.append(id)
	write_value("quests_announced", list)
	save_game()


## Hands in the stone on stash place `index`: the quest is done (opens its dungeons), Egon moves
## on (moves_to) and pays its gold into the box. Returns the quest id ("" = nothing handed in:
## not a stone of an open quest).
static func deliver_quest(index: int) -> String:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size():
		return ""
	var id: String = Quests.quest_of_stone(String(own[index].get("id", "")))
	if id.is_empty():
		return ""
	own.remove_at(index)
	write_stash(own)
	var done: Array = quests_done().duplicate()
	done.append(id)
	write_value("quests_done", done)
	var target: String = String(Quests.data(id).get("moves_to", ""))
	if not target.is_empty():
		write_value("location", target)
	write_value("box", box() + maxi(0, int(Quests.data(id).get("gold", 0))))
	save_game()
	return id


## The hero's equipment: slot (data/gear.json slots) -> {id, rarity}.
static func equipment() -> Dictionary:
	var result: Dictionary = {}
	var saved: Variant = read_value("equipment", {})
	if saved is Dictionary:
		for slot: String in saved:
			if saved[slot] is Dictionary and not (saved[slot] as Dictionary).is_empty():
				# Older saves had one place "relic".
				result["relic_1" if slot == "relic" else slot] = (saved[slot] as Dictionary).duplicate()
	return result


## Puts stash place `index` on; what was in that slot goes back into the stash. `target` = a
## chosen place (dragged onto it): a relic place for relics, a potion place for potions, else
## the gear's own slot. false for loot, an empty place, unknown gear or a wrong place.
static func equip(index: int, target: String = "") -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size():
		return false
	var entry: Dictionary = own[index]
	var slot: String = slot_of(entry)
	if not target.is_empty():
		var allowed: bool = relic_slot_names().has(target) if ShopGoods.is_relic(entry) 				else (potion_slot_names().has(target) and potions_unlocked()) if ShopGoods.is_potion(entry) 				else target == slot
		if not allowed:
			return false
		slot = target
	if slot.is_empty() or not (Content.gear_slots().has(slot) or relic_slot_names().has(slot) or potion_slot_names().has(slot)):
		return false
	var worn: Dictionary = equipment()
	own.remove_at(index)
	if worn.has(slot):
		# What was worn takes the place of the new piece (if it fits there; else somewhere).
		var back: Dictionary = owned_piece(worn[slot])
		if ItemGrid.is_placed(entry):
			back["x"] = int(entry["x"])
			back["y"] = int(entry["y"])
			back["rot"] = bool(entry.get("rot", false))
		own.insert(index, back)
	worn[slot] = _worn(entry)
	write_stash(own)
	write_value("equipment", worn)
	save_game()
	return true


## Takes `slot` off into the inventory. false if nothing is worn there.
static func unequip(slot: String, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var worn: Dictionary = equipment()
	if not worn.has(slot):
		return false
	var old: Dictionary = worn[slot]
	var back: Dictionary = owned_piece(old)
	var own: Array[Dictionary] = stash()
	# Dragged onto the stash: it must fit there.
	if cell != Vector2i(-1, -1):
		if not ItemGrid.fits(own, stash_grid(), back, cell, rot):
			return false
		back.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
	worn.erase(slot)
	own.append(back)
	write_stash(own)
	write_value("equipment", worn)
	save_game()
	return true


## The character of the next run (data/characters.json id): the class of the weapon on the hero
## (gear.json "class"); without a weapon, or while that character is still locked (Progress),
## the first character (Magier).
static func run_character() -> String:
	var weapon: Dictionary = equipment().get("weapon", {})
	var id: String = String(Content.gear_item(String(weapon.get("id", ""))).get("class", ""))
	var characters: Dictionary = Content.characters()
	if characters.has(id) and Progress.meets((characters[id] as Dictionary).get("unlock", {})):
		return id
	return String(characters.keys().front()) if not characters.is_empty() else ""


## Egon's start money in his tour (shop.json tutorial.gold) into the box. Amounts <= 0: nothing.
static func gift_gold(amount: int) -> void:
	if amount <= 0:
		return
	write_value("box", box() + amount)
	save_game()


## Admin menu (debug builds): `piece` (ShopGoods.make_piece / make_relic / make_potion) straight
## into the inventory, free. Returns its place (for equip), -1 for an empty piece.
static func give_piece(piece: Dictionary) -> int:
	if String(piece.get("id", "")).is_empty():
		return -1
	var own: Array[Dictionary] = stash()
	own.append(owned_piece(piece))
	write_stash(own)
	save_game()
	return own.size() - 1


# --- Admin menus (debug builds only: AdminMenu, ShopAdminMenu) -------------------------

## A loot piece {id, count 1} straight into the stash. false for an unknown id.
static func admin_give_loot(id: String) -> bool:
	if Content.material(id).is_empty():
		return false
	var own: Array[Dictionary] = stash()
	_add_loot(own, id, 1)
	write_stash(own)
	save_game()
	return true


## The stash is emptied (the bag at home stays).
static func admin_clear_stash() -> void:
	write_value("stash", [])
	save_game()


## The box holds exactly `amount` gold (negative = 0).
static func admin_set_box(amount: int) -> void:
	write_value("box", maxi(0, amount))
	save_game()


static func admin_add_skill_points(amount: int) -> void:
	if amount <= 0:
		return
	write_value("skill_points", skill_points() + amount)
	save_game()


## New goods on the table without paying and without counting a pull.
static func admin_roll_table(rng: RandomNumberGenerator) -> void:
	write_value("table", ShopGoods.roll(rng, pulls_today()))
	save_game()


## Egon's table without goods.
static func admin_clear_table() -> void:
	write_value("table", ShopGoods.empty_table())
	save_game()


## The lever is free again (no pulls today).
static func admin_reset_lever() -> void:
	write_value("pulls_today", 0)
	write_value("lucky_pulls", 0)
	save_game()


## A new day without a run: day + 1, the lever free again (no theft, the bag stays).
static func admin_next_day() -> void:
	write_value("day", day() + 1)
	write_value("pulls_today", 0)
	write_value("lucky_pulls", 0)
	write_value("sold_today", [])
	save_game()


## Quest `id` counts as done without its stone (opens its dungeons, Egon moves on, pays).
static func admin_finish_quest(id: String) -> bool:
	if Quests.data(id).is_empty() or quest_done(id):
		return false
	var done: Array = quests_done().duplicate()
	done.append(id)
	write_value("quests_done", done)
	var target: String = String(Quests.data(id).get("moves_to", ""))
	if not target.is_empty():
		write_value("location", target)
	write_value("box", box() + maxi(0, int(Quests.data(id).get("gold", 0))))
	save_game()
	return true


## Egon's backpack show is due at the next visit: the attached backpacks go into the stash
## (with what lies on them), a Kräutertasche comes if there is no backpack, not shown yet.
static func admin_backpack_tour_due() -> void:
	write_value("tutorial_done", true)
	for entry: Variant in backpacks():
		detach_backpack(BagLayout.key_of(entry as Dictionary))
	if first_backpack_index() < 0:
		give_piece({"id": "kraeutertasche", "backpack": true})
	write_value("backpack_tour_done", false)
	save_game()


## Egon's potion show is due at the next visit (died often enough, not shown yet).
static func admin_potion_tour_due() -> void:
	write_value("potions_unlocked", false)
	write_value("deaths", maxi(deaths(), int(Content.potions().get("unlock_deaths", 2))))
	write_value("tutorial_done", true)
	save_game()


## Egon has his ruby (the errand is over).
static func admin_ruby_delivered() -> void:
	write_value("ruby_delivered", true)
	write_value("rope_done", true)
	save_game()


## true once Egon showed the shop (first visit after the intro).
static func tutorial_done() -> bool:
	return bool(read_value("tutorial_done", false))


## The first visit: Egon pulls the lever for free (the tutorial goods, data/shop.json tutorial).
static func lay_tutorial_table() -> void:
	write_value("table", ShopGoods.tutorial_table())
	write_value("pulls_today", pulls_today() + 1)
	save_game()


static func finish_tutorial() -> void:
	write_value("tutorial_done", true)
	save_game()


## Place of the first backpack in the stash (-1 = none).
static func first_backpack_index() -> int:
	var own: Array[Dictionary] = stash()
	for i in own.size():
		if ShopGoods.is_backpack(own[i]):
			return i
	return -1


## true if Egon should show how a backpack is attached: after the tour, a backpack lies in the
## stash, none is attached yet (who did it alone needs no show), one more may be attached, and
## he has not shown it before.
static func backpack_tour_due() -> bool:
	return tutorial_done() and not bool(read_value("backpack_tour_done", false)) 			and backpacks().is_empty() and can_attach_backpack() and first_backpack_index() >= 0


static func finish_backpack_tour() -> void:
	write_value("backpack_tour_done", true)
	save_game()


## true once the player went through the guide of the very first run (DungeonGuide: walking,
## aiming, shooting, the practice rat, the bag and the safe place).
static func guide_done() -> bool:
	return bool(read_value("guide_done", false))


static func finish_guide() -> void:
	write_value("guide_done", true)
	save_game()


# --- Egon's first errand: the ruby (data/meta.json ruby_quest) ----------------------

## true while the first boss still ends with the rope: not climbed out yet in this save slot,
## and floor `floor_index` of dungeon `dungeon_id` is the one of ruby_quest.
static func rope_due(dungeon_id: String, floor_index: int) -> bool:
	var quest: Dictionary = Content.meta("ruby_quest")
	if quest.is_empty() or rope_done():
		return false
	return dungeon_id == String(quest.get("dungeon", "")) and floor_index == int(quest.get("floor", 0))


## true once the player climbed out at the rope (from then on the boss room is a normal one).
static func rope_done() -> bool:
	return bool(read_value("rope_done", false))


static func finish_rope() -> void:
	write_value("rope_done", true)
	save_game()


## true once Egon has his ruby.
static func ruby_delivered() -> bool:
	return bool(read_value("ruby_delivered", false))


## Egon waits for his ruby: not given yet, and the player climbed out at the rope or brought a
## ruby home some other way (e.g. down the trapdoor and out through a ladder).
static func ruby_due() -> bool:
	return not ruby_delivered() and (rope_done() or ruby_index() >= 0)


## Index of the first ruby (ruby_quest "item") in the inventory, -1 if there is none.
static func ruby_index() -> int:
	var wanted: String = String(Content.meta("ruby_quest").get("item", ""))
	var own: Array[Dictionary] = stash()
	for i in own.size():
		if String(own[i].get("id", "")) == wanted and not own[i].has("rarity") and int(own[i].get("count", 0)) > 0:
			return i
	return -1


## Egon takes one ruby out of the inventory and gives ruby_reward() into the stash. false (nothing changes) without one or if he has it.
static func deliver_ruby() -> bool:
	if ruby_delivered():
		return false
	var index: int = ruby_index()
	if index < 0:
		return false
	var own: Array[Dictionary] = stash()
	own[index]["count"] = int(own[index]["count"]) - 1
	if int(own[index]["count"]) <= 0:
		own.remove_at(index)
	var gift: Dictionary = ruby_reward()
	if not gift.is_empty():
		own.append(owned_piece(gift))
	write_stash(own)
	write_value("ruby_delivered", true)
	save_game()
	return true


## Egon's thanks for the ruby (meta.json ruby_quest reward_relic / reward_runs): a relic that holds
## that many runs. {} without one.
static func ruby_reward() -> Dictionary:
	var rules: Dictionary = Content.meta("ruby_quest")
	var id: String = String(rules.get("reward_relic", ""))
	if id.is_empty() or Content.item(id).is_empty():
		return {}
	return {"id": id, "relic": true, "left": maxi(1, int(rules.get("reward_runs", 1)))}


## A run is over (a new day begins): `coins` go into the box, `kept` (bag places
## {id, count}) into the stash (its gold into the box), then the merchant may help himself from
## the box.
## Death: coins 0 and only the safe places. Returns the gold stolen from the box.
static func end_run(coins: int, kept: Array[Dictionary], rng: RandomNumberGenerator) -> int:
	var gold_home: int = maxi(0, coins)
	# The loot and the gold that went into the dungeon (the bag at home), for "Heute verdient".
	var loot_before: int = _loot_value(read_value("bag", [])) + _gold_in(read_value("bag", []))
	var list: Array[Dictionary] = stash()
	# What comes home stays in the bag (on its cells); only what has no room there goes into the
	# stash. Egon's errand ruby goes into the stash (he takes it from there).
	var bag: Bag = _empty_bag()
	for entry: Dictionary in kept:
		var id: String = String(entry.get("id", ""))
		var count: int = int(entry.get("count", 0))
		if id.is_empty() or count <= 0:
			continue
		# Fragile keys break when the dungeon is left (loot.json "fragile").
		if RunState.is_fragile(id):
			continue
		# Fragile keys in a key pouch break too.
		if ShopGoods.is_container(entry):
			var inside: Array = []
			for item: Variant in (entry.get("items", []) as Array):
				if item is Dictionary and not RunState.is_fragile(String((item as Dictionary).get("id", ""))):
					inside.append(item)
			entry["items"] = inside
		# Gear, relics and potions carried along: back onto their cells, else into the stash.
		if Bag.is_piece(entry):
			if not bag.put_place(entry) and not bag.add_piece(entry):
				list.append(owned_piece(entry))
			continue
		# The gold of the bag goes into the box, not into the inventory.
		if id == Bag.GOLD:
			gold_home += count
			continue
		if ruby_due_for(id):
			for i in count:
				list.append({"id": id, "count": 1})
			continue
		if entry.has("x") and bag.put_at(Vector2i(int(entry["x"]), int(entry["y"])), id, count, bool(entry.get("rot", false))):
			continue
		var over: int = bag.add(id, count)
		for i in over:
			list.append({"id": id, "count": 1})
	_add_day_earned(gold_home + _loot_value(kept) - loot_before)
	write_value("bag", bag.contents())
	write_stash(list)
	if gold_home > 0:
		write_value("box", box() + gold_home)
	_wear_relic()
	write_value("day", day() + 1)
	write_value("pulls_today", 0)
	write_value("lucky_pulls", 0)
	write_value("sold_today", [])
	var stolen: int = roll_theft(rng)
	write_value("box", box() - stolen)
	write_value("last_theft", stolen)
	save_game()
	return stolen


## The gold lying in `places` (bag places {id, count}).
static func _gold_in(places: Variant) -> int:
	var total: int = 0
	if places is Array:
		for entry: Variant in places:
			if entry is Dictionary and String((entry as Dictionary).get("id", "")) == Bag.GOLD:
				total += maxi(0, int((entry as Dictionary).get("count", 0)))
	return total


## What Egon would pay for the loot in `places` ({id, count}; gold, gear and relics not counted).
static func _loot_value(places: Variant) -> int:
	var total: int = 0
	if not places is Array:
		return total
	for entry: Variant in places:
		if entry is Dictionary and is_loot(entry) and not Bag.is_piece(entry) and String((entry as Dictionary).get("id", "")) != Bag.GOLD:
			total += ShopGoods.sell_price(entry)
	return total


## Earned since the last visit at Egon's (end_run adds every run, the shop takes it once):
## gold brought home plus the worth of the new loot (less than 0 counts as 0).
static func _add_day_earned(gold: int) -> void:
	var earned: Dictionary = (read_value("day_earned", {}) as Dictionary).duplicate()
	earned["gold"] = int(earned.get("gold", 0)) + maxi(0, gold)
	earned["days"] = int(earned.get("days", 0)) + 1
	write_value("day_earned", earned)


## Takes what was earned since the last visit: {gold, days} ({} = nothing, or already taken).
static func take_day_earned() -> Dictionary:
	var earned: Variant = read_value("day_earned", {})
	write_value("day_earned", {})
	save_game()
	return (earned as Dictionary).duplicate() if earned is Dictionary else {}


# --- The bag at home (what comes back from the dungeon stays in it) --------------------

## The places of the bag brought home ({id, count, x, y, rot}, Bag cells; the safe place at
## Bag.SAFE_ORIGIN). The next run starts with them (Bag.restore).
static func bag_places() -> Array[Dictionary]:
	return bag_model().contents()


## An empty bag as the next run gets it: the base bag, the attached backpacks, the safe place
## with Geheimtasche.
static func _empty_bag() -> Bag:
	var bag := Bag.new()
	bag.add_backpacks(backpacks())
	bag.grow_safe(int(Skills.bonus("safe_slots")))
	return bag


## The saved bag as a Bag (places that do not fit any more are left out; they stay saved).
static func bag_model() -> Bag:
	var bag: Bag = _empty_bag()
	for entry: Variant in read_value("bag", []):
		if entry is Dictionary:
			bag.put_place(entry)
	return bag


## Saves `bag` as the bag at home and writes the save.
static func save_bag(bag: Bag) -> void:
	write_value("bag", bag.contents())
	save_game()


## Moves bag place `index` (Bag.move_to: also stacks or swaps). false = nothing changed.
static func move_in_bag(index: int, cell: Vector2i, rot: bool) -> bool:
	var bag: Bag = bag_model()
	if not bag.move_to(index, cell, rot):
		return false
	save_bag(bag)
	return true


## Stash piece `piece` as the bag holds it: loot {id, count}, gear / relic / potion with its fields
## ({} for a backpack: it is attached, not carried).
static func _bag_piece(piece: Dictionary) -> Dictionary:
	if ShopGoods.is_backpack(piece):
		return {}
	if is_loot(piece):
		return {"id": String(piece.get("id", "")), "count": maxi(1, int(piece.get("count", 1)))}
	return owned_piece(piece)


## Puts `piece` (of the stash or of a container) into `bag` with its top left on `cell` (turned
## `rot`; also the safe place): loot onto the same loot lying there (as many as its stack still
## takes) or onto free cells (one stack at most), gear / a relic / a potion onto free cells.
## Returns how many went in; the rest stays where it was. 0 = nothing (the bag is unchanged).
static func put_into_bag(bag: Bag, piece: Dictionary, cell: Vector2i, rot: bool) -> int:
	var place: Dictionary = _bag_piece(piece)
	if place.is_empty() or not Bag.is_known(place):
		return 0
	var locked: bool = bool(piece.get("locked", false))
	if Bag.is_piece(place):
		place.merge({"x": cell.x, "y": cell.y, "rot": rot, "locked": locked}, true)
		if not locked:
			place.erase("locked")
		return 1 if bag.put_place(place) else 0
	var id: String = String(place["id"])
	var room: int = bag.stack_of(id)
	var under: int = bag.place_at_cell(cell)
	if under >= 0:
		room -= int(bag.get_place(under).get("count", 1))
	var amount: int = mini(int(place["count"]), room)
	if amount <= 0 or not bag.stack_onto(cell, id, amount, rot):
		return 0
	# A locked piece (shop, right click: Sperren) stays locked on its new place.
	if locked and under < 0:
		bag.places.back()["locked"] = true
	return amount


## true if stash piece `index` (loot, gear, a relic or a potion; not a backpack) may go into the
## bag on `cell` (also onto a stack of the same loot with room).
static func stash_fits_bag(index: int, cell: Vector2i, rot: bool) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size():
		return false
	return put_into_bag(bag_model(), own[index], cell, rot) > 0


## Stash piece `index` into the bag on `cell` (put_into_bag: what does not fit onto the stack
## stays in the stash). false = nothing changed.
static func stash_to_bag(index: int, cell: Vector2i, rot: bool) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size():
		return false
	var bag: Bag = bag_model()
	var amount: int = put_into_bag(bag, own[index], cell, rot)
	if amount <= 0:
		return false
	if is_loot(own[index]) and int(own[index].get("count", 1)) > amount:
		own[index]["count"] = int(own[index].get("count", 1)) - amount
	else:
		own.remove_at(index)
	write_stash(own)
	save_bag(bag)
	return true


## Shift+click in the shop: stash place `index` into the bag wherever it fits first.
static func stash_to_bag_anywhere(index: int) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size():
		return false
	var spot: Dictionary = bag_model().free_spot_for(_bag_piece(own[index]), Bag.MAIN)
	if spot.is_empty():
		return false
	return stash_to_bag(index, Vector2i(int(spot["x"]), int(spot["y"])), bool(spot["rot"]))


## Bag place `index` into the stash on `cell` (turned `rot`); cell (-1, -1) = anywhere. false if
## there is no room.
static func bag_to_stash(index: int, cell: Vector2i = Vector2i(-1, -1), rot: bool = false) -> bool:
	var bag: Bag = bag_model()
	var place: Dictionary = bag.get_place(index)
	# Gold never lies in the stash: it goes back onto the money box (bag_to_box).
	if place.is_empty() or String(place.get("id", "")) == Bag.GOLD:
		return false
	var own: Array[Dictionary] = stash()
	var pieces: Array[Dictionary] = []
	if Bag.is_piece(place):
		pieces.append(owned_piece(place))
	else:
		var id: String = String(place["id"])
		var count: int = maxi(1, int(place.get("count", 1)))
		# A stack (bombs): dropped onto a stack of it with room, or anywhere = fill stacks first.
		if loot_stack(id) > 1:
			var onto: int = stash_stack_at(own, cell, id) if cell != Vector2i(-1, -1) else -1
			if onto >= 0:
				if int(own[onto].get("count", 1)) + count > loot_stack(id):
					return false
				own[onto]["count"] = int(own[onto].get("count", 1)) + count
			elif cell != Vector2i(-1, -1):
				var loot: Dictionary = {"id": id, "count": count}
				if not ItemGrid.fits(own, stash_grid(), loot, cell, rot):
					return false
				loot.merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
				own.append(loot)
			elif _stash_takes_loot(own, id, count):
				_add_loot(own, id, count)
			else:
				return false
			bag.take(index)
			write_stash(own)
			save_bag(bag)
			return true
		for i in count:
			pieces.append({"id": id, "count": 1})
	if cell != Vector2i(-1, -1):
		if pieces.size() != 1 or not ItemGrid.fits(own, stash_grid(), pieces[0], cell, rot):
			return false
		pieces[0].merge({"x": cell.x, "y": cell.y, "rot": rot}, true)
	elif ItemGrid.free_spot(own, stash_grid(), pieces[0]).is_empty():
		return false
	own.append_array(pieces)
	bag.take(index)
	write_stash(own)
	save_bag(bag)
	return true


## Right click menu in the shop (Sperren): locks bag place `index` at home (not sold by "Alle
## Beute verkaufen") or unlocks it. Returns whether it is locked now.
static func toggle_bag_lock(index: int) -> bool:
	var bag: Bag = bag_model()
	if index < 0 or index >= bag.size():
		return false
	var locked: bool = not bool(bag.places[index].get("locked", false))
	if locked:
		bag.places[index]["locked"] = true
	else:
		bag.places[index].erase("locked")
	save_bag(bag)
	return locked


## Right click menu (Drehen): turns stash place `index` by 90 degrees where it lies. false if it
## is square, has no place in the grid or does not fit turned there.
static func turn_in_stash(index: int) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size() or not ItemGrid.is_placed(own[index]):
		return false
	var span: Vector2i = ShopGoods.piece_size(own[index])
	if span.x == span.y:
		return false
	return move_in_stash(index, Vector2i(int(own[index]["x"]), int(own[index]["y"])), not bool(own[index].get("rot", false)))


## The same for bag place `index` at home.
static func turn_in_bag(index: int) -> bool:
	var bag: Bag = bag_model()
	var place: Dictionary = bag.get_place(index)
	if place.is_empty():
		return false
	var span: Vector2i = Bag.size_of(place)
	if span.x == span.y:
		return false
	var at := Vector2i(int(place["x"]), int(place["y"]))
	if not bag.fits_piece(place, at, not bool(place.get("rot", false)), [index]):
		return false
	return move_in_bag(index, at, not bool(place.get("rot", false)))


## true if `piece` may be thrown away (Wegwerfen): not a quest stone, not Egon's ruby while he
## waits for it, not a container or backpack with something in it.
static func can_discard(piece: Dictionary) -> bool:
	var id: String = String(piece.get("id", ""))
	if Quests.is_stone(id) or ruby_due_for(id):
		return false
	return not (ShopGoods.is_box(piece) and not (piece.get("items", []) as Array).is_empty())


## Right click menu (Wegwerfen): destroys stash place `index` (no gold). false if it may not go.
static func discard(index: int) -> bool:
	var own: Array[Dictionary] = stash()
	if index < 0 or index >= own.size() or not can_discard(own[index]):
		return false
	own.remove_at(index)
	write_stash(own)
	save_game()
	return true


## The same for bag place `index` at home.
static func discard_from_bag(index: int) -> bool:
	var bag: Bag = bag_model()
	var place: Dictionary = bag.get_place(index)
	if place.is_empty() or not can_discard(place):
		return false
	bag.take(index)
	save_bag(bag)
	return true


## Button "Alles einlagern" in the shop: every place of the bag at home goes into the stash
## (bag_to_stash, anywhere), gold back into the money box; the safe place only when `with_safe`.
## Returns [moved, left]: what did not fit stays in the bag.
static func store_all(with_safe: bool) -> Array[int]:
	var moved: int = 0
	var left: int = 0
	var skip: Array[Vector2i] = []
	var gold_bag: Bag = bag_model()
	for i in range(gold_bag.size() - 1, -1, -1):
		if String(gold_bag.get_place(i).get("id", "")) == Bag.GOLD and (with_safe or not gold_bag.is_safe(i)):
			bag_to_box(i)
			moved += 1
	while true:
		var bag: Bag = bag_model()
		var next: int = -1
		for i in bag.size():
			var place: Dictionary = bag.get_place(i)
			var at := Vector2i(int(place["x"]), int(place["y"]))
			if skip.has(at) or String(place["id"]) == Bag.GOLD or (bag.is_safe(i) and not with_safe):
				continue
			next = i
			break
		if next < 0:
			break
		var place_now: Dictionary = bag.get_place(next)
		if bag_to_stash(next):
			moved += 1
		else:
			left += 1
			skip.append(Vector2i(int(place_now["x"]), int(place_now["y"])))
	return [moved, left]


## Egon buys bag place `index` (like MetaState.sell). Returns the gold (0 = nothing sold).
static func sell_from_bag(index: int) -> int:
	var bag: Bag = bag_model()
	var place: Dictionary = bag.get_place(index)
	if place.is_empty() or String(place["id"]) == Bag.GOLD or Quests.is_stone(String(place["id"])) or bool(place.get("locked", false)):
		return 0
	var gold: int = ShopGoods.sell_price(place)
	StashComfort.remember_sold(place, gold)
	bag.take(index)
	write_value("box", box() + gold)
	save_bag(bag)
	return gold


## Hands in the quest stone lying on bag place `index` (like deliver_quest). Returns the quest id.
static func deliver_quest_from_bag(index: int) -> String:
	var bag: Bag = bag_model()
	var place: Dictionary = bag.get_place(index)
	if place.is_empty() or Quests.quest_of_stone(String(place["id"])).is_empty():
		return ""
	var own: Array[Dictionary] = stash()
	own.append({"id": String(place["id"]), "count": 1})
	write_stash(own)
	bag.take(index)
	save_bag(bag)
	return deliver_quest(_last_index_of(String(place["id"])))


static func _last_index_of(id: String) -> int:
	var own: Array[Dictionary] = stash()
	for i in range(own.size() - 1, -1, -1):
		if String(own[i].get("id", "")) == id:
			return i
	return -1


## true while the cells of the attached backpack named `key` hold something of the bag at home.
static func backpack_in_use(key: String) -> bool:
	return not _places_on_backpack(bag_model(), key).is_empty()


## true if `id` is the ruby of Egon's first errand while he still waits for it (it goes into the
## stash, where he takes it from).
static func ruby_due_for(id: String) -> bool:
	return id == String(Content.meta("ruby_quest").get("item", "")) and not ruby_delivered()


## A run with the relic on: one run less; at 0 it is broken and gone (broken_relic = its id, for
## Egon's comment). Relics for ever (left -1) and those Reliktschutz protects stay.
static func _wear_relic() -> void:
	var worn: Dictionary = equipment()
	write_value("broken_relic", "")
	for slot: String in worn.keys():
		var relic: Dictionary = worn[slot]
		if not ShopGoods.is_relic(relic) or ShopGoods.relic_forever(relic):
			continue
		relic["left"] = int(relic["left"]) - 1
		if int(relic["left"]) <= 0:
			worn.erase(slot)
			write_value("broken_relic", String(relic["id"]))
		else:
			worn[slot] = relic
	write_value("equipment", worn)


## The relic that broke at the end of the last run ("" = none).
static func broken_relic() -> String:
	return String(read_value("broken_relic", ""))


## Egon said it: no more comment about it.
static func clear_broken_relic() -> void:
	if not broken_relic().is_empty():
		write_value("broken_relic", "")
		save_game()


## How much the merchant steals from the box today (does not take it; end_run does).
## Nothing up to the limit. Above it: steal_all_chance = everything, steal_part_chance = part of
## the gold above the limit (steal_part_share of it), else nothing.
static func roll_theft(rng: RandomNumberGenerator) -> int:
	var gold: int = box()
	var excess: int = gold - box_limit()
	if excess <= 0:
		return 0
	var rules: Dictionary = Content.meta("money_box")
	var roll: float = rng.randf()
	var all_chance: float = float(rules.get("steal_all_chance", 0.01))
	if roll < all_chance:
		return gold
	if roll < all_chance + float(rules.get("steal_part_chance", 0.2)):
		var share: Array = rules.get("steal_part_share", [0.3, 1.0])
		var part: float = rng.randf_range(float(share[0]), float(share[1]))
		return clampi(ceili(excess * part), 1, excess)
	return 0


## Low-level access to the save slot (section "meta"): for MetaState and its helper files
## (StashComfort, StashContainers, Trades). Everything else uses the named functions above.
static func read_value(key: String, default: Variant) -> Variant:
	return _load().get_value(SECTION, key, default)


static func write_value(key: String, value: Variant) -> void:
	_load().set_value(SECTION, key, value)


static func save_game() -> void:
	_load().save(path_of(slot()))


## Stash rows come only from trades (stash_rows). Older saves got fewer rows per trade than
## trades.json gives now: the stash grows to what the trades done give now (never shrinks).
static func _grow_old_stash_rows() -> void:
	var rows: int = 0
	for id: Variant in _config.get_value(SECTION, "trades_done", []):
		rows += Trades.stash_rows(Trades.find(String(id)))
	if rows > int(_config.get_value(SECTION, "stash_extra_rows", 0)):
		_config.set_value(SECTION, "stash_extra_rows", rows)


## Older saves: loot bought back from Egon came back as gear (a "rarity", count 1) and no longer
## counted as loot (trades, selling). Such pieces (a loot id that is no gear) become loot again.
static func _repair_bought_back_loot() -> void:
	var own: Array = _config.get_value(SECTION, "stash", [])
	var changed: bool = false
	for entry: Variant in own:
		if not entry is Dictionary:
			continue
		var piece: Dictionary = entry
		var id: String = String(piece.get("id", ""))
		if piece.has("rarity") and not Content.material(id).is_empty() and Content.gear_item(id).is_empty():
			piece.erase("rarity")
			piece.erase("type")
			changed = true
	if changed:
		_config.set_value(SECTION, "stash", own)


static func _load() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		_config.load(path_of(slot()))
		_move_old_gold()
		_grow_old_stash_rows()
		_repair_bought_back_loot()
	return _config


## Forgets the loaded file; the next call reads it again (tests).
static func reload() -> void:
	_config = null
	_slot = ""

extends "res://assets/_reference/_lib/base_test.gd"
## Bombs in the stash stack up to their loot.json stack (5 on one place): given one by one they
## fill one stack, a stack from the inventory fills stacks first, a stack dragged onto another
## fills it. After the lever bombs lie on Egon's table with shop.json loot_offers chance, priced
## per bomb; buying puts them on a stack in the stash.

var meta: Script


func _stacks(id: String) -> Array[int]:
	var counts: Array[int] = []
	for piece: Dictionary in meta.call("stash"):
		if String(piece.get("id", "")) == id:
			counts.append(int(piece.get("count", 1)))
	counts.sort()
	return counts


func _index_of(id: String, count: int) -> int:
	var own: Array = meta.call("stash")
	return own.find_custom(func(p: Dictionary) -> bool: return p.get("id") == id and int(p.get("count", 1)) == count)


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	var stack: int = int(meta.call("loot_stack", "bomb"))
	check_eq(stack, 5, "five bombs on one place")
	check_eq(int(meta.call("loot_stack", "rat_fur")), 1, "furs do not stack")

	# Seven bombs: one full stack and one of two.
	for i in 7:
		meta.call("admin_give_loot", "bomb")
	check_eq(_stacks("bomb"), [2, 5] as Array[int], "seven bombs: stacks of 5 and 2")
	# The full stack into the inventory and back (anywhere): the 2 fill up to 5, 2 more beside.
	check(meta.call("stash_to_bag_anywhere", _index_of("bomb", 5)), "the stack goes into the inventory")
	var bag: Array = meta.call("bag_places")
	var in_bag: int = bag.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "bomb")
	check(in_bag >= 0 and int(bag[in_bag].get("count", 1)) == 5, "as one stack of 5")
	check(meta.call("bag_to_stash", in_bag), "and back into the stash")
	check_eq(_stacks("bomb"), [2, 5] as Array[int], "stacks fill first (2 + 3 = 5, 2 beside)")
	# A stack dragged onto another stack of bombs: it fills it.
	meta.call("admin_give_loot", "rat_fur")
	var own: Array = meta.call("stash")
	var full: int = _index_of("bomb", 5)
	var small: int = _index_of("bomb", 2)
	meta.call("sell", full)
	check_eq(_stacks("bomb"), [2] as Array[int], "a whole stack is sold at once")
	for i in 2:
		meta.call("admin_give_loot", "bomb")
	check_eq(_stacks("bomb"), [4] as Array[int], "new bombs go onto the stack")
	own = meta.call("stash")
	small = _index_of("bomb", 4)
	var grid: Vector2i = meta.call("stash_grid")
	meta.call("admin_set_box", 1000)
	# Egon's table: bombs come with the lever (chance), priced per bomb.
	var offer: Dictionary = {}
	var offer_index: int = -1
	var rng := RandomNumberGenerator.new()
	var seen: int = 0
	for seed in 40:
		rng.seed = seed
		meta.call("admin_roll_table", rng)
		var table: Array = meta.call("table")
		var at: int = table.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "bomb")
		if at >= 0:
			seen += 1
			offer = table[at]
			offer_index = at
	var rules: Dictionary = (script("res://scripts/core/content.gd").call("shop") as Dictionary)
	var bomb_offer: Dictionary = (rules.get("loot_offers", []) as Array)[0]
	check(seen >= 8 and seen <= 32, "bombs lie on the table about half the time (%d of 40)" % seen)
	check(not offer.is_empty(), "a table with bombs")
	var count: int = int(offer.get("count", 0))
	check(count >= 1 and count <= stack, "1 to 5 bombs (%d)" % count)
	check_eq(int(offer.get("price", 0)), count * int(bomb_offer["price"]), "price per bomb")
	# Buy them onto the stack of 4 if they fit, else anywhere.
	own = meta.call("stash")
	small = _index_of("bomb", 4)
	var cell := Vector2i(int(own[small]["x"]), int(own[small]["y"]))
	var before: int = int(meta.call("box"))
	if count == 1:
		check(meta.call("buy", offer_index, false, cell, false), "one bomb dragged onto the stack of 4")
		check_eq(_stacks("bomb"), [5] as Array[int], "the stack is full")
	else:
		check(not meta.call("buy", offer_index, false, cell, false), "too many for the stack of 4: refused")
		check(meta.call("buy", offer_index), "bought (anywhere)")
		var total: int = 0
		for n: int in _stacks("bomb"):
			total += n
			check(n <= stack, "no stack above 5")
		check_eq(total, 4 + count, "all bombs in the stash")
	check_eq(int(meta.call("box")), before - int(offer["price"]), "gold paid")
	# A smaller bomb stack dragged onto another one fills it.
	meta.call("admin_clear_stash")
	for i in 3:
		meta.call("admin_give_loot", "bomb")
	check(meta.call("stash_to_bag_anywhere", _index_of("bomb", 3)), "3 bombs into the inventory")
	meta.call("admin_give_loot", "bomb")
	bag = meta.call("bag_places")
	in_bag = bag.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "bomb")
	check(meta.call("bag_to_stash", in_bag, Vector2i(grid.x - 1, grid.y - 1), false), "a stack of 3 onto a free cell")
	check_eq(_stacks("bomb"), [1, 3] as Array[int], "two stacks")
	own = meta.call("stash")
	var three: Dictionary = own[_index_of("bomb", 3)]
	check(meta.call("move_in_stash", _index_of("bomb", 1), Vector2i(int(three["x"]), int(three["y"])), false), "the single bomb dragged onto the 3")
	check_eq(_stacks("bomb"), [4] as Array[int], "one stack of 4")

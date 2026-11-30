class_name DungeonChests
extends RefCounted
## Chests of a floor and opening things with F, split off from Dungeon so that file stays
## readable. Dungeon makes one of these (Dungeon.chests):
##   - chests (data/chests.json): stone chambers (a chest walled in by rings of rocks), loose
##     chests in normal rooms, opening them (touch, key or bomb) and their loot;
##   - F (Controls.TALK): opens the chest or locked door the player stands at (RunScene calls
##     interact, the HUD shows interact_kind as a hint).

var dungeon: Dungeon


func _init(the_dungeon: Dungeon) -> void:
	dungeon = the_dungeon


# --- Opening with F (Controls.TALK): locked doors and chests ------------------------------

## The locked door of this room the player stands at (within Dungeon.DOOR_TOUCH), null if none.
func near_locked_door() -> Door:
	var player: Player = dungeon.player
	if player == null or dungeon.run.is_dead():
		return null
	for door: Door in dungeon.doors_of(dungeon.current_cell):
		if not door.locked:
			continue
		var offset: Vector3 = (door.global_position - player.global_position) * Vector3(1, 0, 1)
		if offset.length() <= Dungeon.DOOR_TOUCH:
			return door
	return null


## The nearest closed chest of this room the player stands at (within Chest.REACH), null if none.
func near_closed_chest() -> Chest:
	var room: DungeonRoom = dungeon.rooms.get(dungeon.current_cell)
	var player: Player = dungeon.player
	if room == null or player == null or dungeon.run.is_dead():
		return null
	var best: Chest = null
	var best_distance: float = Chest.REACH
	for chest: Chest in room.chests:
		if chest.opened:
			continue
		var distance: float = ((chest.global_position - player.global_position) * Vector3(1, 0, 1)).length()
		if distance <= best_distance:
			best = chest
			best_distance = distance
	return best


## What F would open here: "chest", "door" or "" (the HUD shows the hint).
func interact_kind() -> String:
	if near_closed_chest() != null:
		return "chest"
	if near_locked_door() != null:
		return "door"
	return ""


## F pressed: opens the chest or locked door the player stands at. A wooden chest opens, a lock
## or vault chest and a locked door take a key (any key); without one a message. false if nothing
## to open was near.
func interact() -> bool:
	var run: RunState = dungeon.run
	var chest: Chest = near_closed_chest()
	if chest != null:
		var room: DungeonRoom = dungeon.rooms[dungeon.current_cell]
		if not chest.needs_key():
			open_chest(room, chest, "touch")
		elif run.use_key():
			open_chest(room, chest, "key")
		else:
			AudioManager.play_sound("denied")
			dungeon.message.emit("Du brauchst einen Schlüssel")
		return true
	var door: Door = near_locked_door()
	if door != null:
		if run.use_key():
			door.unlock()
		else:
			AudioManager.play_sound("denied")
			dungeon.message.emit("Du brauchst einen Schlüssel")
		return true
	return false


# --- Chests (data/chests.json) -------------------------------------------------------

## Stone chamber (chests.json room "chamber_chance"): a chest in the middle of a normal room,
## walled in by one or two rings of rocks that a bomb has to blow open; then no other rocks.
## Own random numbers per room (the rest of the floor stays the same for a seed). Not in the
## practice room of the guide and not in the room right after the start.
func rolls_chest_chamber(room: DungeonRoom) -> bool:
	var rules: Dictionary = Content.get_file("chests").get("room", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([dungeon.run.seed_value, dungeon.floor_index, room.cell, "chamber"])
	if rng.randf() >= float(rules.get("chamber_chance", 0.0)) or dungeon.layout.distance.get(room.cell, 99) <= 1:
		return false
	var kind: String = Content.pick_weighted(rules.get("chamber_kinds", [["wood", 1]]), rng)
	var rings_table: Array = []
	for entry: Variant in rules.get("rings", [[1, 1]]):
		rings_table.append([str((entry as Array)[0]), (entry as Array)[1]])
	var rings: int = int(Content.pick_weighted(rings_table, rng))
	add_chest_chamber(room, kind, rings)
	return true


## A chest of `kind` in the middle of `room` with `rings` rings of rocks around it.
func add_chest_chamber(room: DungeonRoom, kind: String, rings: int) -> Chest:
	var rules: Dictionary = Content.get_file("chests").get("room", {})
	var radii: Array = rules.get("ring_radius", [2.2, 3.4])
	var counts: Array = rules.get("ring_rocks", [12, 18])
	var settings: Dictionary = Content.floors_extra("rocks")
	for ring in clampi(rings, 1, radii.size()):
		var radius: float = float(radii[ring])
		var count: int = int(counts[mini(ring, counts.size() - 1)])
		for i in count:
			var angle: float = TAU * (i + 0.5) / count
			dungeon.place_rock(room, Vector3(cos(angle) * radius, 0, sin(angle) * radius), settings)
		room.chamber_radius = radius + Rock.RADIUS
	return add_chest(room, kind, Vector3.ZERO)


## Sometimes a chest stands at a free place of a normal room (chests.json room "loose_chance"),
## away from rocks and traps. Own random numbers per room.
func maybe_add_loose_chest(room: DungeonRoom) -> void:
	var rules: Dictionary = Content.get_file("chests").get("room", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([dungeon.run.seed_value, dungeon.floor_index, room.cell, "loose_chest"])
	if rng.randf() >= float(rules.get("loose_chance", 0.0)) or room.cell == dungeon.guide_cell:
		return
	var kind: String = Content.pick_weighted(rules.get("loose_kinds", [["wood", 1]]), rng)
	var half := Vector2(RoomBuilder.ROOM_W / 2.0 - RoomBuilder.WALL_T - 1.5, RoomBuilder.ROOM_D / 2.0 - RoomBuilder.WALL_T - 1.5)
	for attempt in 30:
		var spot := Vector3(roundf(rng.randf_range(-half.x, half.x)), 0, roundf(rng.randf_range(-half.y, half.y)))
		if absf(spot.x) < 2.0 or absf(spot.z) < 2.0:
			continue
		var blocked: bool = false
		for rock: Rock in room.rocks:
			if rock.position.distance_to(spot) < 1.5:
				blocked = true
		for hazard: Hazard in room.hazards:
			if absf(hazard.position.x - spot.x) < hazard.size / 2.0 + 1.0 and absf(hazard.position.z - spot.z) < hazard.size / 2.0 + 1.0:
				blocked = true
		if not blocked:
			add_chest(room, kind, spot)
			return


## A chest of chests.json `kind` at `at` (local to `room`). Shown on the map while closed.
func add_chest(room: DungeonRoom, kind: String, at: Vector3) -> Chest:
	var chest := Chest.new()
	chest.setup(kind)
	room.add_child(chest)
	chest.position = at
	room.chests.append(chest)
	room.loot.append(chest)
	return chest


## Opens `chest` and lets its loot fall out around it (chests.json kinds: drops, table, coins,
## item_chance, keys). `how`: "touch", "key" or "bomb" (a bomb breaks it: bomb_loss things fewer).
## Chest loot does not count against the room's budget: it costs a key or a bomb.
func open_chest(room: DungeonRoom, chest: Chest, how: String) -> void:
	if chest.opened:
		return
	var rng: RandomNumberGenerator = dungeon.random()
	var data: Dictionary = chest.data
	var loss: int = 0
	if how == "bomb":
		chest.show_blasted()
		loss = int(data.get("bomb_loss", 0))
	else:
		chest.show_open(how == "key")
	dungeon.run.count("chests")
	var range_of: Array = data.get("drops", [1, 1])
	var count: int = maxi(0, rng.randi_range(int(range_of[0]), int(range_of[-1])) - loss)
	var base: Vector3 = chest.global_position
	for i in count:
		var angle: float = TAU * (float(i) / maxf(1.0, count) + rng.randf_range(-0.08, 0.08))
		var spot: Vector3 = base + Vector3(cos(angle), 0, sin(angle)) * 0.95
		var kind: String = Content.pick_weighted(data.get("table", [["coins", 1]]), rng)
		if kind == "coins":
			var coins: Array = data.get("coins", [1, 3])
			dungeon.drop_loot(room, spot, Bag.GOLD, rng.randi_range(int(coins[0]), int(coins[-1])), false)
		else:
			dungeon.drop_pickup(room, spot, kind)
	# Extra keys (chests.json "keys", e.g. the golden mystery chest), each rolled on its own; luck helps.
	var luck_bonus: float = float(Content.get_file("loot").get("luck_bonus", 0.03)) * dungeon.run.stats.luck
	var key_index: int = 0
	for entry: Array in data.get("keys", []):
		if entry.size() < 2 or rng.randf() >= float(entry[1]) + luck_bonus:
			continue
		var side: float = -0.5 + key_index * 1.0
		key_index += 1
		dungeon.drop_loot(room, base + Vector3(side, 0, 0.9), String(entry[0]), 1, false)
	if rng.randf() < float(data.get("item_chance", 0.0)):
		# Towards the middle of the room (inside a stone chamber: just in front of the chest).
		var inward: Vector3 = (room.global_position - base) * Vector3(1, 0, 1)
		var step: Vector3 = Vector3(0, 0, 1.0) if inward.length() < 0.5 else inward.normalized() * 1.3
		dungeon.add_item_pedestal(room, chest.position + step, "item", 0)

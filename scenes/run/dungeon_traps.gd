class_name DungeonTraps
extends RefCounted
## The room traps of a floor, split off from Dungeon so that file stays readable. Dungeon makes
## one of these (Dungeon.traps) and calls it while building rooms and every physics frame:
##   - arrow traps: holes in a wall shooting arrows (floors.json "arrow_traps", ArrowTrap,
##     PressurePlate);
##   - monster trap: a hidden plate, enemies fall from the ceiling (floors.json "ceiling_traps");
##   - burning rooms: the floor burns, slabs wander between the doors (floors.json "fire_floors",
##     FireFloor);
##   - spiked stones on fixed paths (floors.json "spike_stones", SpikeStone).
##   - traps on the floor (floors.json "hazards", "hazard_types", Hazard): poison, spikes, lava,
##     snares …, the ones a boss throws (add_hazard) and the player's own (place_player_trap).
## Every room rolls with its own random numbers, so the rest of the floor stays the same for a seed.

## The player stood on Raureif last frame (for the crunch when stepping on).
var _on_frost: bool = false
var dungeon: Dungeon


func _init(the_dungeon: Dungeon) -> void:
	dungeon = the_dungeon


## Every physics frame (Dungeon._physics_process): the traps of the room the player is in.
func tick(delta: float) -> void:
	_tick_arrow_traps(delta)
	_tick_spike_stones(delta)
	_tick_fire_floor(delta)


## true if `room` (not next to the start, from floor "from_floor" of `rules` on) wins the roll
## "chance" (or the floor's own `floor_key`), with random numbers made from `salt`.
func _rolls(room: DungeonRoom, rules: Dictionary, floor_key: String, salt: String) -> RandomNumberGenerator:
	if rules.is_empty() or dungeon.floor_index < int(rules.get("from_floor", 1)) or dungeon.layout.distance.get(room.cell, 99) <= 1:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([dungeon.run.seed_value, dungeon.floor_index, room.cell, salt])
	if rng.randf() >= float(dungeon.floor_data.get(floor_key, rules.get("chance", 0.0))):
		return null
	return rng


# --- Arrow traps (floors.json "arrow_traps") ------------------------------------------

## Sometimes a normal room gets arrow holes in a wall (chance "chance", a floor may set its own
## "arrow_trap_chance"; not on the first floor of a dungeon and not next to the start). Kinds:
## timed (1–2 holes shooting by themselves), row (holes along a long wall shooting one after
## another), plate (2 holes and a pressure plate in their line). Own random numbers per room.
func maybe_add_arrow_traps(room: DungeonRoom) -> void:
	var rules: Dictionary = Content.floors_extra("arrow_traps")
	var rng: RandomNumberGenerator = _rolls(room, rules, "arrow_trap_chance", "arrows")
	if rng != null:
		add_arrow_traps(room, Content.pick_weighted(rules.get("kinds", [["timed", 1]]), rng), rng)


## Arrow traps of `kind` (timed, row, plate) in `room`, placed with `rng`.
func add_arrow_traps(room: DungeonRoom, kind: String, rng: RandomNumberGenerator) -> void:
	var rules: Dictionary = Content.floors_extra("arrow_traps")
	var inner_x: float = RoomBuilder.ROOM_W / 2.0 - RoomBuilder.WALL_T - 0.02
	var inner_z: float = RoomBuilder.ROOM_D / 2.0 - RoomBuilder.WALL_T - 0.02
	match kind:
		"row":
			# Along the north or south wall, shooting across the short side.
			var settings: Dictionary = rules.get("row", {})
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var spots: Array = settings.get("spots", [-5.5, -3.5, 3.5, 5.5])
			var gap: float = float(settings.get("gap", 0.35))
			var cycle: float = float(settings.get("cycle", 4.0))
			for i in spots.size():
				_add_arrow_trap(room, Vector3(float(spots[i]), 0, side * inner_z), Vector3(0, 0, -side), "row", cycle, 1.5 + i * gap, rules)
		"plate":
			var settings: Dictionary = rules.get("plate", {})
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var lanes: Array = settings.get("lanes", [-3.5, 3.5])
			for lane: Variant in lanes:
				_add_arrow_trap(room, Vector3(side * inner_x, 0, float(lane)), Vector3(-side, 0, 0), "plate", 0.0, 0.0, rules)
			var plate := PressurePlate.new()
			plate.size = float(settings.get("size", 0.9))
			plate.cooldown = float(settings.get("cooldown", 2.0))
			plate.textures = settings.get("textures", [])
			room.add_child(plate)
			plate.position = Vector3(rng.randf_range(-3.0, 3.0), 0, float(lanes[rng.randi_range(0, lanes.size() - 1)]))
			room.plates.append(plate)
		_:
			var settings: Dictionary = rules.get("timed", {})
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var count_range: Array = settings.get("count", [1, 2])
			var lanes: Array = (settings.get("lanes", [-3.5, -2.5, 2.5, 3.5]) as Array).duplicate()
			var cycle_range: Array = settings.get("cycle", [2.5, 3.5])
			for i in rng.randi_range(int(count_range[0]), int(count_range[1])):
				var lane: float = float(lanes.pop_at(rng.randi_range(0, lanes.size() - 1)))
				_add_arrow_trap(room, Vector3(side * inner_x, 0, lane), Vector3(-side, 0, 0), "timed",
						rng.randf_range(float(cycle_range[0]), float(cycle_range[1])), rng.randf_range(1.0, 2.5), rules)


func _add_arrow_trap(room: DungeonRoom, at: Vector3, direction: Vector3, mode: String, cycle: float, delay: float, rules: Dictionary) -> ArrowTrap:
	var trap := ArrowTrap.new()
	trap.direction = direction
	trap.mode = mode
	trap.cycle = cycle
	trap.delay = delay
	trap.settings = rules
	trap.player = dungeon.player
	trap.dungeon = dungeon
	room.add_child(trap)
	trap.position = at
	room.arrow_traps.append(trap)
	return trap


## Only the room the player is in: its holes count down and shoot; a plate under the player or an
## enemy (not a flying one) makes the plate holes of the room shoot.
func _tick_arrow_traps(delta: float) -> void:
	var room: DungeonRoom = dungeon.rooms.get(dungeon.current_cell)
	if room == null or dungeon.run.is_dead() or (room.arrow_traps.is_empty() and room.plates.is_empty()):
		return
	var player: Player = dungeon.player
	for plate: PressurePlate in room.plates:
		if plate.ambush:
			if not plate.spent and plate.press(delta, plate.covers(player.global_position) and not player.flying()):
				_spring_ceiling_trap(room, plate)
			continue
		var on_it: bool = plate.covers(player.global_position) and not player.flying()
		for enemy: Enemy in dungeon.enemies:
			if not on_it and enemy.alive and String(enemy.data.get("ai", "")) != "fly" and plate.covers(enemy.global_position):
				on_it = true
		if plate.press(delta, on_it):
			for trap: ArrowTrap in room.arrow_traps:
				if trap.mode == "plate":
					trap.warn()
	for trap: ArrowTrap in room.arrow_traps:
		trap.tick(delta)


# --- Monster trap (floors.json "ceiling_traps") ---------------------------------------

## Sometimes a normal room gets a hidden plate: stepping on it lets enemies fall from the ceiling.
## Own random numbers per room; a floor may set its own "ceiling_trap_chance".
func maybe_add_ceiling_trap(room: DungeonRoom) -> void:
	var rng: RandomNumberGenerator = _rolls(room, Content.floors_extra("ceiling_traps"), "ceiling_trap_chance", "ceiling")
	if rng == null:
		return
	for attempt in 30:
		var spot := Vector3(roundf(rng.randf_range(-4.5, 4.5)), 0, roundf(rng.randf_range(-3.0, 3.0)))
		if spot.length() < 1.0:
			continue
		var blocked: bool = false
		for rock: Rock in room.rocks:
			if rock.position.distance_to(spot) < 1.3:
				blocked = true
		for hazard: Hazard in room.hazards:
			if absf(hazard.position.x - spot.x) < hazard.size / 2.0 + 0.8 and absf(hazard.position.z - spot.z) < hazard.size / 2.0 + 0.8:
				blocked = true
		for other: PressurePlate in room.plates:
			if other.position.distance_to(spot) < 1.5:
				blocked = true
		if not blocked:
			add_ceiling_trap(room, spot)
			return


## A hidden monster plate at `at` (local to `room`).
func add_ceiling_trap(room: DungeonRoom, at: Vector3) -> PressurePlate:
	var plate := PressurePlate.new()
	plate.hidden = true
	plate.ambush = true
	plate.textures = Content.floors_extra("ceiling_traps").get("textures", [])
	room.add_child(plate)
	plate.position = at
	room.plates.append(plate)
	return plate


## Stepped on: rumbling and dust from above, red shadows where enemies of this floor will land
## around the player; after "warn" seconds they drop down (thud, dust, a little shake) and the
## doors close.
func _spring_ceiling_trap(room: DungeonRoom, plate: PressurePlate) -> void:
	var rules: Dictionary = Content.floors_extra("ceiling_traps")
	var warn: float = float(rules.get("warn", 1.0))
	var count_range: Array = rules.get("count", [2, 3])
	var spread: Array = rules.get("spread", [1.8, 3.0])
	var rect: Rect2 = dungeon.rect_of(room.cell, 0.9)
	var rng: RandomNumberGenerator = dungeon.random()
	var player: Player = dungeon.player
	AudioManager.play_sound_at("ceiling_rumble", player.global_position + Vector3(0, 2.8, 0), dungeon.effects, 0.6)
	dungeon.message.emit("Eine Falle!")
	var spots: Array[Vector3] = []
	var ids: Array[String] = []
	var count: int = rng.randi_range(int(count_range[0]), int(count_range[1]))
	for i in count:
		var angle: float = TAU * (float(i) / count) + rng.randf_range(-0.4, 0.4)
		var at: Vector3 = player.global_position + Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(float(spread[0]), float(spread[1]))
		at = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0, clampf(at.z, rect.position.y, rect.end.y))
		spots.append(at)
		ids.append(Content.pick_weighted(dungeon.floor_data.get("enemies", [["giant_rat", 1]]), rng))
		Fx.marker(dungeon.effects, at, 0.7, warn)
		Fx.puff(dungeon.effects, at + Vector3(0, 2.7, 0), "dust", 0.6)
	await dungeon.get_tree().create_timer(warn * 0.7, false).timeout
	if not _still_in(room):
		return
	for i in spots.size():
		_falling_picture(ids[i], spots[i], warn * 0.3)
	await dungeon.get_tree().create_timer(warn * 0.3, false).timeout
	if not _still_in(room):
		return
	if not dungeon.is_fighting():
		room.cleared = false
		dungeon.start_fight(room)
	for i in spots.size():
		dungeon.spawn_enemy(ids[i], spots[i])
		Fx.puff(dungeon.effects, spots[i] + Vector3(0, 0.3, 0), "dust", 1.2)
		AudioManager.play_sound_at("ceiling_drop", spots[i], dungeon.effects, randf_range(0.8, 0.95))
	player.shake(0.25)


## After an await: the dungeon is still there, the player alive and still in `room`.
func _still_in(room: DungeonRoom) -> bool:
	return is_instance_valid(dungeon) and dungeon.is_inside_tree() and not dungeon.run.is_dead() and dungeon.current_cell == room.cell


## The picture of an enemy dropping from the ceiling to `at` in `time` seconds (only a picture;
## the real enemy comes when it lands).
func _falling_picture(id: String, at: Vector3, time: float) -> void:
	var icon: Texture2D = Content.enemy_icon(id)
	if icon == null:
		return
	var height: float = float(Content.enemy(id).get("height", 1.6))
	var sprite := Fx.billboard(icon, height)
	dungeon.effects.add_child(sprite)
	sprite.global_position = at + Vector3(0, RoomBuilder.WALL_H, 0)
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "global_position", at + Vector3(0, height / 2.0, 0), time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(sprite.queue_free)


# --- Burning rooms (floors.json "fire_floors") ---------------------------------------

## Sometimes a normal room (from floor "from_floor", not next to the start) is a burning room:
## the whole floor burns, only wandering slabs are safe (FireFloor). No enemies, rocks or traps
## there. "chance" (a floor may set "fire_floor_chance"); 0 = only via the admin menu for now.
## `neighbours`: the room's doors (direction -> type, "" = no door).
func rolls_fire_floor(room: DungeonRoom, neighbours: Dictionary[Vector2i, String]) -> bool:
	if room.cell == dungeon.guide_cell:
		return false
	if _rolls(room, Content.floors_extra("fire_floors"), "fire_floor_chance", "fire") == null:
		return false
	# Doors the player can walk through (not the hidden ones of secret rooms).
	var doors: Array[Vector2i] = []
	for dir: Vector2i in neighbours:
		if not String(neighbours[dir]).is_empty():
			doors.append(dir)
	add_fire_floor(room, doors)
	return true


## Turns `room` into a burning room with slabs wandering between `doors`.
func add_fire_floor(room: DungeonRoom, doors: Array[Vector2i]) -> FireFloor:
	var fire := FireFloor.new()
	fire.name = "FireFloor"
	fire.setup(Content.floors_extra("fire_floors"), doors, hash([dungeon.run.seed_value, dungeon.floor_index, room.cell, "fire"]))
	fire.player = dungeon.player
	fire.dungeon = dungeon
	room.add_child(fire)
	room.fire_floor = fire
	return fire


func _tick_fire_floor(delta: float) -> void:
	var room: DungeonRoom = dungeon.rooms.get(dungeon.current_cell)
	if room == null or room.fire_floor == null or dungeon.run.is_dead():
		return
	room.fire_floor.tick(delta)


## Admin menu: the room the player is in burns (enemies, rocks and traps of it are removed).
func admin_fire_floor() -> void:
	var cell: Vector2i = dungeon.current_cell
	var room: DungeonRoom = dungeon.rooms.get(cell)
	if room == null or room.fire_floor != null:
		return
	for rock: Rock in room.rocks.duplicate():
		room.remove_rock(rock)
		rock.queue_free()
	for hazard: Hazard in room.hazards:
		hazard.queue_free()
	room.hazards.clear()
	var doors: Array[Vector2i] = []
	for dir: Vector2i in FloorLayout.DIRECTIONS:
		if dungeon.layout.rooms.has(cell + dir) and not dungeon.layout.get_type(cell + dir) in FloorLayout.HIDDEN_TYPES:
			doors.append(dir)
	add_fire_floor(room, doors)


## Admin menu: a few flame vents (floors.json hazard_types "flame_vent") in the current room.
func admin_flame_vents() -> void:
	var room: DungeonRoom = dungeon.rooms.get(dungeon.current_cell)
	if room == null:
		return
	place_hazards(room, [["flame_vent", [4, 6]]], randi())


# --- Spiked stones (floors.json "spike_stones") --------------------------------------

## Sometimes a normal room (not a stone chamber, not next to the start, from floor "from_floor")
## gets 1–2 spiked stones on fixed paths ("paths": line_x, line_z, square, circle). Own random
## numbers per room. A floor may set its own "spike_stone_chance".
func maybe_add_spike_stones(room: DungeonRoom) -> void:
	var rules: Dictionary = Content.floors_extra("spike_stones")
	var rng: RandomNumberGenerator = _rolls(room, rules, "spike_stone_chance", "spikes")
	if rng == null:
		return
	var count_range: Array = rules.get("count", [1, 2])
	var used: Array[String] = []
	for i in rng.randi_range(int(count_range[0]), int(count_range[1])):
		var path: String = Content.pick_weighted(rules.get("paths", [["line_x", 1]]), rng)
		var key: String = path
		if path.begins_with("line"):
			key = "%s_%d" % [path, i]
		if used.has(key):
			continue
		used.append(key)
		add_spike_stone(room, path, i, rng)


## A spiked stone on path `path` (line_x, line_z, square, circle); `slot` picks its lane so two
## stones do not share one.
func add_spike_stone(room: DungeonRoom, path: String, slot: int, rng: RandomNumberGenerator) -> SpikeStone:
	var rules: Dictionary = Content.floors_extra("spike_stones")
	var stone := SpikeStone.new()
	var side: float = -1.0 if (slot + rng.randi_range(0, 1)) % 2 == 0 else 1.0
	match path:
		"line_z":
			stone.points = [Vector3(side * 4.5, 0, -3.6), Vector3(side * 4.5, 0, 3.6)]
		"square":
			stone.points = [Vector3(-4.5, 0, -3.0), Vector3(4.5, 0, -3.0), Vector3(4.5, 0, 3.0), Vector3(-4.5, 0, 3.0)]
			stone.loop = true
		"circle":
			for i in 12:
				var angle: float = TAU * i / 12.0
				stone.points.append(Vector3(cos(angle) * 3.2, 0, sin(angle) * 2.6))
			stone.loop = true
		_:
			stone.points = [Vector3(-5.8, 0, side * 2.8), Vector3(5.8, 0, side * 2.8)]
	stone.speed = float(rules.get("speed", 2.2))
	stone.damage = int(rules.get("damage", 1))
	stone.push = float(rules.get("push", 4.0))
	stone.texture_path = String(dungeon.floor_data.get("rock_texture", (Content.floors_extra("rocks") as Dictionary).get("texture", "")))
	stone.player = dungeon.player
	stone.dungeon = dungeon
	room.add_child(stone)
	room.spike_stones.append(stone)
	return stone


func _tick_spike_stones(delta: float) -> void:
	var room: DungeonRoom = dungeon.rooms.get(dungeon.current_cell)
	if room == null or dungeon.run.is_dead():
		return
	for stone: SpikeStone in room.spike_stones:
		stone.tick(delta)


# --- Traps on the floor (floors.json "hazards", "hazard_types") ------------------------------

## Traps keep this far (metres) from the lines through the doors, so a way stays free.
const HAZARD_PATH: float = 1.4
## The player's own traps at the same time in one room (more: the oldest goes).
const PLAYER_TRAPS_MAX: int = 6


## The floor's traps ("hazards": [[kind, [min, max]], …]) in a normal room; how they look and hurt
## in floors.json "hazard_types". With their own random numbers (the rest of the room stays the
## same for a seed). Paths through the doors, the middle and the rocks stay free.
func add_hazards(room: DungeonRoom) -> void:
	place_hazards(room, dungeon.floor_data.get("hazards", []), hash([dungeon.run.seed_value, dungeon.floor_index, room.cell]))


## `list` [[kind, [min, max]], …] of floors.json hazard_types into `room`, rolled with `seed`.
func place_hazards(room: DungeonRoom, list: Array, seed: int) -> void:
	if list.is_empty():
		return
	var types: Dictionary = Content.floors_extra("hazard_types")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for entry: Array in list:
		var kind: String = String(entry[0])
		if not types.has(kind):
			continue
		var data: Dictionary = types[kind]
		var count_range: Array = entry[1]
		var sizes: Array = data.get("size", [1.5, 2.0])
		for i in rng.randi_range(int(count_range[0]), int(count_range[1])):
			var side: float = rng.randf_range(float(sizes[0]), float(sizes[1]))
			var spot: Vector3 = _hazard_spot(room, side, rng)
			if spot == Vector3.INF:
				continue
			var hazard := Hazard.new()
			hazard.setup(kind, data, side, rng.randf() * 3.0)
			room.add_child(hazard)
			hazard.position = spot
			room.hazards.append(hazard)


## A place (local) for a trap `side` metres wide: inside the walls, away from the door paths and
## the middle, not on a rock or another trap. Vector3.INF if none was found.
func _hazard_spot(room: DungeonRoom, side: float, rng: RandomNumberGenerator) -> Vector3:
	var half := Vector2(RoomBuilder.ROOM_W / 2.0 - RoomBuilder.WALL_T - side / 2.0 - 0.3, RoomBuilder.ROOM_D / 2.0 - RoomBuilder.WALL_T - side / 2.0 - 0.3)
	var keep: float = side / 2.0 + HAZARD_PATH
	if half.x <= keep or half.y <= keep:
		return Vector3.INF
	for attempt in 30:
		var spot := Vector3(rng.randf_range(-half.x, half.x), 0, rng.randf_range(-half.y, half.y))
		if absf(spot.x) < keep or absf(spot.z) < keep:
			continue
		if room.chamber_radius > 0.0 and spot.length() < room.chamber_radius + side / 2.0 + 0.4:
			continue
		var blocked: bool = false
		for rock: Rock in room.rocks:
			if absf(rock.position.x - spot.x) < side / 2.0 + 0.7 and absf(rock.position.z - spot.z) < side / 2.0 + 0.7:
				blocked = true
				break
		for other: Hazard in room.hazards:
			if absf(other.position.x - spot.x) < (side + other.size) / 2.0 + 0.4 and absf(other.position.z - spot.z) < (side + other.size) / 2.0 + 0.4:
				blocked = true
				break
		if not blocked:
			return spot
	return Vector3.INF


## Every physics frame: standing on a dangerous trap of this room is a hit (the player's
## invulnerable time limits it); a snare snaps shut and holds the player; pigeons on it fly off.
## The player's own traps hurt the enemies of the room instead (Hazard.touch_enemy), never the player.
func check_hazards() -> void:
	if not dungeon.rooms.has(dungeon.current_cell):
		return
	var room: DungeonRoom = dungeon.rooms[dungeon.current_cell]
	for hazard: Hazard in room.hazards:
		if hazard.from_player:
			for enemy: Enemy in dungeon.enemies.duplicate():
				hazard.touch_enemy(enemy)
	var player: Player = dungeon.player
	# Flying over the traps (fly, ghost): they do nothing to the player.
	if player.flying():
		return
	# Raureif: slowed while standing on it (a crunch when stepping on).
	var on_frost: bool = false
	for hazard: Hazard in room.hazards:
		if hazard.slows() and hazard.is_dangerous() and hazard.covers(player.global_position, 0.0):
			on_frost = true
			player.slow_down(float(hazard.data.get("slow", 0.3)))
	if on_frost and not _on_frost:
		AudioManager.play_sound("ice_hit", randf_range(0.6, 0.75))
	_on_frost = on_frost
	for hazard: Hazard in room.hazards:
		if hazard.hurts_at(player.global_position):
			hazard.scare()
			if hazard.holds():
				hazard.spring(player)
				dungeon.message.emit("Festgehalten!")
			else:
				player.take_hit(hazard.damage, "trap")
			return


## A player shot ended at `at`: every trap of the shot (ShotStats.traps from items and relics:
## {kind, chance}) is rolled and laid there (place_player_trap).
func shot_ended(at: Vector3, stats: ShotStats) -> void:
	for trap: Dictionary in stats.traps:
		if dungeon.random().randf() < float(trap.get("chance", 0.0)):
			place_player_trap(String(trap.get("kind", "")), at, stats.damage)


## One of the player's own traps (floors.json hazard_types with "owner": "player") at `at` in the
## room the player is in, hurting enemies with `shot_damage` x its damage_mult. Gone after its
## "life" seconds; at most PLAYER_TRAPS_MAX in a room (the oldest goes). null if not possible.
func place_player_trap(kind: String, at: Vector3, shot_damage: float) -> Hazard:
	var types: Dictionary = Content.floors_extra("hazard_types")
	if not types.has(kind) or String((types[kind] as Dictionary).get("owner", "")) != "player":
		return null
	var room: DungeonRoom = dungeon.rooms.get(dungeon.current_cell)
	if room == null:
		return null
	var own: Array[Hazard] = []
	for other: Hazard in room.hazards:
		if other.from_player and other.visible:
			own.append(other)
	if own.size() >= PLAYER_TRAPS_MAX:
		room.hazards.erase(own[0])
		own[0].queue_free()
	var hazard: Hazard = add_hazard(kind, at, float((types[kind] as Dictionary).get("life", 6.0)))
	if hazard:
		hazard.shot_damage = shot_damage
	return hazard


## A trap of floors.json hazard_types `kind` at `at` (world) in the room the player is in, e.g.
## the snares a boss throws. `life` > 0: gone after that many seconds. null for an unknown kind.
func add_hazard(kind: String, at: Vector3, life: float) -> Hazard:
	var types: Dictionary = Content.floors_extra("hazard_types")
	if not types.has(kind) or not dungeon.rooms.has(dungeon.current_cell):
		return null
	var data: Dictionary = types[kind]
	var sizes: Array = data.get("size", [1.0, 1.0])
	var hazard := Hazard.new()
	hazard.setup(kind, data, float(sizes[0]), 0.0)
	hazard.life = life
	var room: DungeonRoom = dungeon.rooms[dungeon.current_cell]
	room.add_child(hazard)
	var rect: Rect2 = dungeon.room_rect(float(sizes[0]) / 2.0)
	hazard.global_position = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0.0, clampf(at.z, rect.position.y, rect.end.y))
	room.hazards.append(hazard)
	return hazard

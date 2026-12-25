class_name Dungeon
extends Node3D
## One floor of the dungeon in 3D. build() makes a FloorLayout (data/floors.json) and builds every
## room side by side, with doors between neighbours. While the player walks around it:
##   - entering a room with enemies closes its doors and lets the enemies appear;
##   - when the last one falls the doors open and sometimes a reward drops;
##   - item room: one item on a pedestal; shop room: only sometimes a merchant (floors.json shop
##     keeper_chance, else the stall is empty, at most once per run: max_empty_shops), and then one of three kinds (merchant_kind, shop
##     kinds): "items" sells an item and goods for coins on pedestals; "relics" offers a few
##     relics (merchant_relics, buy_relic: they wait at home in the inventory); "buyer" buys loot
##     (right click: sell_from_bag). Relics and buyer are talked to with F (near_merchant, the bag
##     window opens as his trade window: trading);
##   - boss room: one boss of the theme, picked at random when the floor is built; after it a
##     trapdoor down and a boss item. Beating the very first boss (MetaState.rope_due) in the boss
##     room also lets a rope fall: the way out of the dungeon (Rope, climb_rope). After the boss of the last floor a portal rises
##     instead of the trapdoor (Portal); it leads to the Boss-Altar (BossAltar), where the end
##     boss of the dungeon waits (dungeons.json end_boss); after it the golden light (victory).
## Only the room the player is in and its neighbours are visible (drawn); the rest is hidden.
## Extra rooms (FloorLayout.add_extras): a secret room behind a wall that a bomb blows open
## (secret items), sometimes a sacrifice room (Blutaltar: blood or loot for a reward) and the special
## room behind the boss: after the boss it may open as Glutpakt (items for heart containers) or
## Schrein (a free item), see RunState.roll_special_room.
## Tall grass (floors.json "grass", Meadow) in every room but the start room; traps a boss throws
## come in with traps.add_hazard; a snare holds the player instead of hurting again and again.
## Start room: the controls on the floor and the way out (DungeonExit, a ladder in a corner):
## stepping on it sends exit_entered (the run scene asks whether to flee).
## Rules about life, coins and items are in RunState; this node only calls them.
##
## Guide of the very first run (guide = true, set by RunScene before build; DungeonGuide leads):
## the start room has no writing on the floor and its doors stay shut until the guide opens the
## one to the practice room (open_guide_door): a normal room next to the start with only the
## harmless practice rat (enemies.json "tutorial_rat", it always drops a rat fur), no rocks and
## no traps. end_guide opens the other doors again.
##
## Räderkluft (GearChasm, data/gear_chasm.json): a boss hall over a chasm with turning platforms,
## far away from the floor grid like the Boss-Altar. In a dungeon with "end_room": "gear_chasm"
## (dungeons.json) the portal after the last floor leads there instead of the Boss-Altar; the
## end boss stands still on the dais in the middle.
##
## Test room (P, only in debug builds): a closed room far away from the floor with every item on a
## pedestal and a red pedestal that drops all items again, to try out items and synergies.

signal floor_started(name: String)
signal room_entered(cell: Vector2i)
signal boss_appeared(boss: Enemy)
signal boss_defeated
## The leader (mini boss) of this floor comes / is beaten (HUD shows its life bar).
signal leader_appeared(leader: Enemy)
signal leader_defeated
signal trapdoor_entered(final: bool)
## The player took hold of the rope after the first boss (RunScene then ends the day).
signal rope_grabbed
## The player read an escape scroll from the bag (use_from_bag): RunScene takes them out.
signal escape_read
## A note was picked up (SecretNotes): the run scene opens it to read.
signal note_found(id: String)
## The player took hold of an escape rope from the bag (use_from_bag "rope"): RunScene climbs out.
signal escape_rope_grabbed
## The player stepped onto the way out in the start room.
signal exit_entered
## A short text for the HUD (German key).
signal message(text: String)
## An enemy took `amount` damage (HUD: hit marker at the crosshair; red when `killed`).
signal enemy_damaged(enemy: Enemy, amount: float, killed: bool)
## The Boss-Altar scene started (true) / ended (false): the HUD hides meanwhile.
signal cutscene_changed(active: bool)

const SPAWN_MIN_DISTANCE: float = 3.5
const MAX_ENEMIES: int = 12
const DOOR_TOUCH: float = 1.7
const KEEPER_HEIGHT: float = 1.6
## Far outside the floor grid (FloorLayout uses 0..8), so no room is next to it.
const TEST_CELL: Vector2i = Vector2i(-10, -10)
## A bomb this close to a hidden wall blows it open.
const SECRET_BLAST_REACH: float = 1.2
## The Boss-Altar (BossAltar) lies far away from the floor grid, like the test room.
const ALTAR_CELL: Vector2i = Vector2i(-12, 12)
## The Räderkluft (GearChasm), also far away from the floor grid.
const CHASM_CELL: Vector2i = Vector2i(14, -14)
## The Drachenhort (DragonHoard), far away from the floor grid as well.
const HOARD_CELL: Vector2i = Vector2i(16, 16)
## The Greifenhorst (GriffinNest), far away from the floor grid as well.
const NEST_CELL: Vector2i = Vector2i(-16, -16)
## Walking this close to the portal in the boss room leads to the Boss-Altar.
const PORTAL_TOUCH: float = 1.2
## Seconds of climbing up the rope (then RunScene fades out) and how high the player gets.
const CLIMB_TIME: float = 2.6
const CLIMB_HEIGHT: float = 9.0

var run: RunState
var player: Player
var layout: FloorLayout
var floor_data: Dictionary = {}
var floor_index: int = 0
var rooms: Dictionary[Vector2i, DungeonRoom] = {}
var doors: Array[Door] = []
var current_cell: Vector2i = FloorLayout.START
## The boss of this floor (random from the theme's "bosses").
var boss_id: String = ""
## The end boss in the Boss-Altar (dungeons.json end_boss): only on the last floor, else "".
var end_boss_id: String = ""
## Admin menu, page Bosse (AdminBossPage): {"boss", "place": "room" / "end"} for the next floor
## that is built: that boss instead of the random one, and the player goes straight to it.
## Static, so it lasts over the scene change (Game.travel); used up by build().
static var admin_boss: Dictionary = {}
## Alive enemies of the room the player is in.
var enemies: Array[Enemy] = []
var boss: Enemy = null
## Shots, bombs, explosions and effects go here.
var effects: Node3D

var _rng := RandomNumberGenerator.new()
## Room traps (arrow holes, monster plates, burning rooms, spiked stones, traps on the floor): DungeonTraps.
var traps := DungeonTraps.new(self)
## Chests and opening things with F: DungeonChests.
var chests := DungeonChests.new(self)
## Secret room, Blutaltar, Glutpakt/Schrein behind the boss: DungeonExtraRooms.
var extra_rooms := DungeonExtraRooms.new(self)
## Ways around the rocks for walking enemies: RoomPaths.
var paths := RoomPaths.new(self)
var _fighting: bool = false
## Metres the walls of the room moved in (the Torwächter's ClosingWalls), 0 = none.
var squeeze: float = 0.0
## A cursed Mysterium-Raum ("double"): enemies hit this many times as hard (Enemy.hit_damage).
var curse_damage_mult: float = 1.0
## The Mysterium-Raum the player was in last (its on_leave when walking on).
var _mystery_room: DungeonRoom = null
## Test room (P): DungeonTestRoom builds it on the first P; where the player came from.
var test_room := DungeonTestRoom.new(self)
var _return_cell: Vector2i = FloorLayout.START
var _return_position: Vector3 = Vector3.ZERO
## Boss-Altar: built the first time the player walks into the portal of the boss room.
var altar: BossAltar = null
## Räderkluft: built the first time the player is taken there (enter_gear_chasm).
var chasm: GearChasm = null
## Drachenhort (DragonHoard): built the first time the player is taken there (enter_dragon_hoard).
var hoard: DragonHoard = null
## Greifenhorst (GriffinNest): built the first time the player is taken there (enter_griffin_nest).
var nest: GriffinNest = null
## After the boss of the last floor (leads to the Boss-Altar); null before.
var _portal: Portal = null
## After the very first boss: the way out (null else).
var _rope: Rope = null
## The merchant in the shop room (null on floors without a shop).
var keeper: Node3D = null
## true while the bag window is open as the merchant's trade window (only then he buys).
var trading: bool = false
## true while the bag window is open at the Blutaltar (right click gives loot, a button the blood).
var offering: bool = false
## Who keeps the shop room of this floor (floors.json shop kinds): "items", "relics", "buyer";
## "" = nobody (or no shop room).
var merchant_kind: String = ""
## The relics the relic merchant offers (ShopGoods.make_relic + "price"; bought ones go).
var merchant_relics: Array[Dictionary] = []
## The rope's place in the boss room (next to the trapdoor, which stays in the middle).
const ROPE_SPOT := Vector3(-2.6, 0, 1.6)
## The rope home in the endless dungeon: beside the holes.
const DEPTH_ROPE_SPOT := Vector3(-5.0, 0, -2.4)
## true once the boss of this floor died in its room (only then the rope may come).
var _boss_beaten: bool = false
## The escape rope the player let down from the bag (null = none yet).
var _escape_rope: Rope = null
## true once this floor rolled for the escape scroll (data/loot.json escape_scroll).
var _scroll_rolled: bool = false
## The guide of the first run is on (see above); its practice room (-1, -1 = none).
var guide: bool = false
var guide_cell := Vector2i(-1, -1)
## RunState.hits when the boss came (beaten without a new one: contract "boss_clean").
var _hits_before_boss: int = -1
const GUIDE_ENEMY: String = "tutorial_rat"


func build(run_state: RunState, the_player: Player, index: int) -> void:
	run = run_state
	player = the_player
	floor_index = index
	floor_data = Content.floor_data(index)
	if not run.depth.is_empty():
		floor_data = EndlessDepth.floor_data(index + 1, run.depth, index + 1 == run.start_floor)
	run.heal_blocked = bool(floor_data.get("no_heal", false))
	boss_appeared.connect(func(_boss: Enemy) -> void: _hits_before_boss = run.hits)
	_rng.seed = hash(run.seed_value + index * 7919)
	# floors.json "shop_room": false = no shop on this floor (and no room for it).
	var dead_ends: Array[String] = [FloorLayout.ITEM]
	if bool(floor_data.get("shop_room", true)):
		dead_ends.append(FloorLayout.SHOP)
	layout = FloorLayout.generate(_rng, int(floor_data.get("rooms", 7)), dead_ends)
	if not bool(floor_data.get("item_room", true)):
		layout.remove_item_room()
	# Extra rooms with their own random numbers: the normal rooms stay the same for a seed.
	# A floor may ask for a sure sacrifice room ("sacrifice_chance") and leave out the secret
	# room and the special room behind the boss ("secret_room", "special_room": false).
	var extra_rng := RandomNumberGenerator.new()
	extra_rng.seed = hash(run.seed_value * 31 + index * 104729)
	var sacrifice: float = float(floor_data.get("sacrifice_chance", (Content.floors_extra("sacrifice") as Dictionary).get("room_chance", 0.5)))
	layout.add_extras(extra_rng, sacrifice, bool(floor_data.get("secret_room", true)), bool(floor_data.get("special_room", true)))
	effects = Node3D.new()
	effects.name = "Effects"
	add_child(effects)
	if bool(floor_data.get("night", false)) or bool(floor_data.get("dark", false)):
		_darken_sky()
	_build_sky()
	# Quiet sounds of the place (floors.json theme "ambience").
	var sounds := RoomSounds.new()
	sounds.name = "RoomSounds"
	add_child(sounds)
	sounds.setup(self, floor_data.get("ambience", []), hash([run.seed_value, index, "ambience"]))
	# Glutschlund: the ground shakes in fights, stones fall (theme "quake": true).
	if bool(floor_data.get("quake", false)):
		var quake := Quake.new()
		quake.name = "Quake"
		add_child(quake)
		quake.setup(self, Content.floors_extra("quake"), hash([run.seed_value, index, "quake"]))
	if guide:
		for cell: Vector2i in layout.neighbours(FloorLayout.START):
			if layout.get_type(cell) == FloorLayout.NORMAL:
				guide_cell = cell
				break
	for cell: Vector2i in layout.rooms:
		_build_room(cell)
	_build_doors()
	_add_writings()
	_place_leader()
	_place_mystery()
	_place_bomb_room()
	_place_note()
	if guide:
		for door: Door in doors_of(FloorLayout.START):
			door.set_closed(true)
	# After the rooms, so the rooms come out the same for a seed whatever bosses there are.
	# A boss that did not come yet in this run (the floors of a theme share their bosses).
	var bosses: Array = floor_data.get("bosses", ["rat_king"])
	if is_last_floor():
		end_boss_id = Content.end_boss()
		# The end boss waits in the Boss-Altar, not in the boss room (if the theme has others).
		var others: Array = bosses.filter(func(id: Variant) -> bool: return String(id) != end_boss_id)
		if not others.is_empty():
			bosses = others
	var fresh: Array = bosses.filter(func(id: Variant) -> bool: return not run.fought_bosses.has(String(id)))
	if fresh.is_empty():
		fresh = bosses
	boss_id = String(fresh[_rng.randi_range(0, fresh.size() - 1)])
	var wanted: Dictionary = admin_boss
	admin_boss = {}
	if not wanted.is_empty():
		if String(wanted.get("place", "")) == "end":
			end_boss_id = String(wanted["boss"])
		else:
			boss_id = String(wanted["boss"])
		_go_to_boss.call_deferred(String(wanted.get("place", "")))
	if not run.fought_bosses.has(boss_id):
		run.fought_bosses.append(boss_id)
	# enemies.json "arena" (light, traps) of the boss in its room; the end boss's goes into the
	# Boss-Altar when it is built.
	var boss_cell: Vector2i = layout.cell_of(FloorLayout.BOSS)
	if rooms.has(boss_cell):
		_build_arena(rooms[boss_cell], boss_id)
	_warm_voices()
	player.global_position = RoomBuilder.cell_center(FloorLayout.START) + Vector3(0, 0, 1.0)
	_enter_room(FloorLayout.START)
	_arrive_in_depth()
	run.blue_heart_lost.connect(_on_blue_heart_lost)
	run.revived.connect(func(_id: String) -> void: message.emit("Ein zweites Leben!"))
	run.item_added.connect(_on_item_added)
	run.loot_overflow.connect(func(id: String, count: int) -> void: drop_loot(rooms[current_cell], player.global_position, id, count, false))
	AudioManager.play_music(String(floor_data.get("music", "")))
	floor_started.emit(String(floor_data.get("name", "")))


## The random numbers of this floor (seeded in build). DungeonTraps and DungeonChests draw from
## them too, so a seed gives the same floor and the same loot.
func random() -> RandomNumberGenerator:
	return _rng


func get_enemies() -> Array[Enemy]:
	return enemies


func get_room(cell: Vector2i) -> DungeonRoom:
	return rooms.get(cell)


## Rooms on the map: the visited ones, the rooms next to them (through doors that are not
## hidden) and always the boss room. The rest of the floor stays unknown.
func known_cells() -> Array[Vector2i]:
	var known: Array[Vector2i] = []
	for cell: Vector2i in layout.rooms:
		if rooms[cell].visited:
			if not known.has(cell):
				known.append(cell)
		if not rooms[cell].visited:
			continue
		for door: Door in doors_of(cell):
			var other: Vector2i = door.cells[0] if door.cells[1] == cell else door.cells[1]
			if not door.hidden and not known.has(other):
				known.append(other)
	return known


func is_fighting() -> bool:
	return _fighting


## Doors that touch `cell`.
func doors_of(cell: Vector2i) -> Array[Door]:
	var list: Array[Door] = []
	for door: Door in doors:
		if door.cells.has(cell):
			list.append(door)
	return list


func nearest_enemy(from: Vector3, max_distance: float, skip: Array) -> Enemy:
	var best: Enemy = null
	var best_distance: float = max_distance
	for enemy: Enemy in enemies:
		if skip.has(enemy) or enemy.untouchable() or enemy.is_unseen():
			continue
		var distance: float = from.distance_to(enemy.aim_point())
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


# --- Building ---------------------------------------------------------------------

func _build_room(cell: Vector2i) -> void:
	var room := DungeonRoom.new()
	room.cell = cell
	room.type = layout.get_type(cell)
	room.name = "Room_%d_%d" % [cell.x, cell.y]
	room.position = RoomBuilder.cell_center(cell)
	add_child(room)
	rooms[cell] = room
	var neighbours: Dictionary[Vector2i, String] = {}
	for dir: Vector2i in FloorLayout.DIRECTIONS:
		if layout.rooms.has(cell + dir):
			var other: String = layout.get_type(cell + dir)
			# Special rooms show their colour on both sides of the door; hidden doorways none.
			if other in FloorLayout.HIDDEN_TYPES or room.type in FloorLayout.HIDDEN_TYPES:
				neighbours[dir] = ""
			else:
				neighbours[dir] = other if other in ["boss", "item", "shop"] else room.type
	var style: Dictionary = (Content.floors_extra("room_styles") as Dictionary).get(room.type, {})
	var light: Array = floor_data.get("light", [1.0, 0.75, 0.5])
	RoomBuilder.build_shell(room,
			String(style.get("floor_texture", floor_data.get("floor_texture", ""))),
			String(style.get("wall_texture", floor_data.get("wall_texture", ""))),
			neighbours, Color(float(light[0]), float(light[1]), float(light[2])))
	# Decoration along the walls (floors.json theme "props"), own random numbers per room.
	var door_dirs: Array[Vector2i] = []
	for dir: Vector2i in neighbours:
		door_dirs.append(dir)
	RoomProps.add_props(room, floor_data.get("props", []), Content.floors_extra("props"),
			door_dirs, hash([floor_index, cell, "props"]))
	# Dust, embers, snow or fireflies in the air (floors.json theme "air" -> "air_types").
	var air_types: Dictionary = Content.floors_extra("air_types")
	RoomAir.add_air(room, air_types.get(String(floor_data.get("air", "")), {}), hash([floor_index, cell, "air"]))
	# Tall grass (floors.json "grass"): hides low enemies and traps.
	var grass: Dictionary = floor_data.get("grass", {})
	if not grass.is_empty() and room.type != FloorLayout.START_ROOM:
		Meadow.add_grass(room, grass, hash([floor_index, cell]))
	match room.type:
		FloorLayout.START_ROOM:
			if not guide:
				_add_controls_hint(room)
			if _rolls_exit():
				add_exit()
		FloorLayout.NORMAL when cell == guide_cell:
			room.spawn_list.append(GUIDE_ENEMY)
		FloorLayout.NORMAL when traps.rolls_fire_floor(room, neighbours):
			pass
		FloorLayout.NORMAL when _rolls_quiet_room(room):
			_build_quiet_room(room)
		FloorLayout.NORMAL:
			var chamber: bool = chests.rolls_chest_chamber(room)
			if not chamber:
				_add_rocks(room)
			_roll_enemies(room)
			traps.add_hazards(room)
			if not chamber:
				chests.maybe_add_loose_chest(room)
			traps.maybe_add_arrow_traps(room)
			if not chamber:
				traps.maybe_add_spike_stones(room)
				traps.maybe_add_ceiling_trap(room)
			_add_wisp(room)
		FloorLayout.ITEM:
			_build_item_room(room)
		FloorLayout.SHOP:
			_build_shop(room)
		FloorLayout.SECRET:
			extra_rooms.build_secret_room(room)
		FloorLayout.SACRIFICE:
			extra_rooms.build_sacrifice_room(room)


## Lines of earlier adventurers on the walls of some normal rooms (floors.json "writings",
## lines in story.json "walls" / "walls_<dungeon>"), own random numbers per floor.
func _add_writings() -> void:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in layout.rooms:
		if layout.get_type(cell) == FloorLayout.NORMAL and cell != guide_cell:
			cells.append(cell)
	var lines: Array[String] = RoomWriting.lines_for(Content.dungeon_id())
	var chosen: Dictionary[Vector2i, String] = RoomWriting.plan(cells, lines, Content.floors_extra("writings"), hash([run.seed_value, floor_index, "writings"]))
	for cell: Vector2i in chosen:
		var door_dirs: Array[Vector2i] = []
		for dir: Vector2i in FloorLayout.DIRECTIONS:
			if layout.rooms.has(cell + dir):
				door_dirs.append(dir)
		RoomWriting.add_writing(rooms[cell], chosen[cell], door_dirs, hash([floor_index, cell, "writing"]))


## The leader of this floor (floors.json "mini_boss", floor "mini_boss": false = none): one normal
## room about halfway to the boss gets a big golden enemy of the theme ("mini_bosses"), and only
## half of its normal enemies. Own random numbers, so the rooms stay the same for a seed.
func _place_leader() -> void:
	var table: Array = floor_data.get("mini_bosses", [])
	if table.is_empty() or not bool(floor_data.get("mini_boss", true)) or guide:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, "leader"])
	var middle: float = float(layout.distance.get(layout.cell_of(FloorLayout.BOSS), 2)) / 2.0
	var best: Array[Vector2i] = []
	var best_gap: float = INF
	for cell: Vector2i in layout.rooms:
		if layout.get_type(cell) != FloorLayout.NORMAL or cell == guide_cell or layout.distance.get(cell, 0) < 2:
			continue
		if rooms.has(cell) and ((rooms[cell] as DungeonRoom).fire_floor != null or not (rooms[cell] as DungeonRoom).quiet.is_empty()):
			continue
		var gap: float = absf(float(layout.distance.get(cell, 0)) - middle)
		if gap < best_gap - 0.01:
			best_gap = gap
			best = [cell]
		elif absf(gap - best_gap) < 0.01:
			best.append(cell)
	if best.is_empty():
		return
	var room: DungeonRoom = rooms[best[rng.randi() % best.size()]]
	room.leader = Content.pick_weighted(table, rng)
	room.spawn_list.resize(ceili(room.spawn_list.size() / 2.0))


## A quiet room (floors.json quiet_rooms): no enemies; "traps" = only traps, "empty" = nothing.
## Own random numbers per room; never next to the start or on the tutorial floor.
func _rolls_quiet_room(room: DungeonRoom) -> bool:
	var rules: Dictionary = Content.floors_extra("quiet_rooms")
	if rules.is_empty() or guide or floor_index < int(rules.get("from_floor", 1)) or layout.distance.get(room.cell, 99) <= 1:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, room.cell, "quiet"])
	if rng.randf() >= float(rules.get("chance", 0.0)):
		return false
	room.quiet = Content.pick_weighted(rules.get("types", [["traps", 1]]), rng)
	return true


func _build_quiet_room(room: DungeonRoom) -> void:
	room.spawn_list.clear()
	if room.quiet != "traps":
		return
	var rules: Dictionary = Content.floors_extra("quiet_rooms")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, room.cell, "quiet_traps"])
	# The floor's own traps, twice as many; floors without any get spikes.
	var list: Array = []
	for entry: Array in floor_data.get("hazards", []):
		var amount: Array = entry[1]
		list.append([entry[0], [int(amount[0]) * 2, int(amount[-1]) * 2]])
	if list.is_empty():
		list = rules.get("trap_hazards", [])
	traps.place_hazards(room, list, rng.randi())
	if rng.randf() < float(rules.get("arrow_chance", 0.0)):
		traps.add_arrow_traps(room, Content.pick_weighted(Content.floors_extra("arrow_traps").get("kinds", [["timed", 1]]), rng), rng)
	var stones: Array = rules.get("stones", [0, 0])
	var used: Array[String] = []
	for i in rng.randi_range(int(stones[0]), int(stones[-1])):
		var path: String = Content.pick_weighted(Content.floors_extra("spike_stones").get("paths", [["line_x", 1]]), rng)
		var key: String = "%s_%d" % [path, i] if path.begins_with("line") else path
		if used.has(key):
			continue
		used.append(key)
		traps.add_spike_stone(room, path, i, rng)


## On a floor with data/mystery_rooms.json chance: one normal room becomes a Mysterium-Raum (not the
## leader's, no burning room, no stone chamber, not next to the start; in the first dungeon only
## from floor first_dungeon_from_floor on, never in the tutorial). Own random numbers.
func _place_mystery() -> void:
	var rules: Dictionary = Content.get_file("mystery_rooms")
	if rules.is_empty() or guide:
		return
	var first_dungeon: String = String(Content.dungeons().keys()[0]) if not Content.dungeons().is_empty() else ""
	if Content.dungeon_id() == first_dungeon and floor_index < int(rules.get("first_dungeon_from_floor", 1)):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, "mystery"])
	if rng.randf() >= float(rules.get("chance", 0.0)):
		return
	var options: Array[Vector2i] = []
	for cell: Vector2i in layout.rooms:
		if layout.get_type(cell) != FloorLayout.NORMAL or cell == guide_cell or layout.distance.get(cell, 0) < 2:
			continue
		var room: DungeonRoom = rooms[cell]
		if not room.leader.is_empty() or room.fire_floor != null or room.chamber_radius > 0.0 or not room.quiet.is_empty():
			continue
		options.append(cell)
	if options.is_empty():
		return
	options.sort()
	var chosen: DungeonRoom = rooms[options[rng.randi() % options.size()]]
	make_mystery(chosen, Content.pick_weighted(rules.get("types", [["waves", 1]]), rng), rng.randi())


## data/loot.json bomb_room: with its chance one normal room of the floor (with enemies, not the
## tutorial's practice room) surely drops a bomb when it is cleared. Own random numbers.
func _place_bomb_room() -> void:
	var rules: Dictionary = Content.get_file("loot").get("bomb_room", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, "bomb_room"])
	if rng.randf() >= float(rules.get("chance", 0.0)):
		return
	var room: DungeonRoom = _random_fight_room(rng)
	if room:
		room.bomb_room = true


## Sometimes a note of Egon's secret lies in one normal room once it is cleared (SecretNotes: the
## next one of this dungeon the player does not have). In the endless dungeon: of the place the
## floor looks like. Own random numbers.
func _place_note() -> void:
	if guide:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, "note"])
	var note: String = SecretNotes.roll(String(run.depth.get("from", Content.dungeon_id())), run.notes_found, rng)
	if note.is_empty():
		return
	var room: DungeonRoom = _random_fight_room(rng)
	if room:
		room.note_id = note


## A normal room with enemies, not the tutorial's practice room (null = there is none).
func _random_fight_room(rng: RandomNumberGenerator) -> DungeonRoom:
	var options: Array[Vector2i] = []
	for cell: Vector2i in layout.rooms:
		if layout.get_type(cell) != FloorLayout.NORMAL or cell == guide_cell:
			continue
		var room: DungeonRoom = rooms[cell]
		if room.spawn_list.is_empty() and room.leader.is_empty():
			continue
		options.append(cell)
	if options.is_empty():
		return null
	options.sort()
	return rooms[options[rng.randi() % options.size()]]


## Makes `room` a Mysterium-Raum of `kind` (mystery_rooms.json types).
func make_mystery(room: DungeonRoom, kind: String, seed_value: int) -> MysteryRoom:
	if room.mystery != null:
		room.mystery.queue_free()
	var mystery := MysteryRoom.new()
	mystery.setup(kind, Content.get_file("mystery_rooms"), self, room, seed_value)
	room.add_child(mystery)
	room.mystery = mystery
	return mystery


## A wave of `count` enemies of the floor (floors.json "enemies") in `room` (Mysterium-Raum).
func spawn_wave(room: DungeonRoom, count: int, rng: RandomNumberGenerator) -> void:
	for i in mini(count, MAX_ENEMIES - enemies.size()):
		_announce(spawn_enemy(Content.pick_weighted(floor_data.get("enemies", []), rng), room.position + _spawn_spot(room)))


## An item (pool "item") on a pedestal at `at` in `room` (Mysterium-Raum rewards).
func mystery_item(room: DungeonRoom, at: Vector3) -> Pedestal:
	return add_item_pedestal(room, at, "item", 0)


## Admin menu: the current room becomes a fresh Mysterium-Raum of `kind` and the player walks in again.
func admin_mystery(kind: String) -> void:
	var room: DungeonRoom = rooms.get(current_cell)
	if room == null or room.type != FloorLayout.NORMAL or _fighting:
		return
	room.cleared = false
	room.spawn_list.clear()
	_roll_enemies(room)
	make_mystery(room, kind, randi())
	_enter_room(current_cell)

## Moor: sometimes an Irrlicht floats in a normal room (theme "wisps": true, floors.json "wisps"
## chance). It leads to a treasure or an ambush (treasure_chance). Own random numbers.
func _add_wisp(room: DungeonRoom) -> void:
	var rules: Dictionary = Content.floors_extra("wisps")
	if not bool(floor_data.get("wisps", false)) or room.cell == guide_cell:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, room.cell, "wisp"])
	if rng.randf() >= float(rules.get("chance", 0.0)):
		return
	var rect: Rect2 = RoomBuilder.inner_rect(room.cell, 1.2)
	var spots: Array[Vector3] = []
	for i in int(rules.get("spots", 3)):
		spots.append(Vector3(rng.randf_range(rect.position.x, rect.end.x), 0.0, rng.randf_range(rect.position.y, rect.end.y)))
	var lure := WispLure.new()
	lure.setup(self, room, spots, rng.randf() < float(rules.get("treasure_chance", 0.5)), rules)
	room.add_child(lure)
	lure.global_position = Vector3(rng.randf_range(rect.position.x, rect.end.x), 0.0, rng.randf_range(rect.position.y, rect.end.y))


## The Irrlicht reached its last spot: a treasure (coins, on top of the room's budget) or an
## ambush (doors shut, enemies of "ambush" around it).
func wisp_reached(lure: WispLure) -> void:
	var rules: Dictionary = Content.floors_extra("wisps")
	var at: Vector3 = lure.global_position
	Fx.puff(effects, at + Vector3(0, WispLure.HOVER, 0), "heal", 1.2)
	lure.queue_free()
	if run.is_dead():
		return
	if lure.treasure:
		var range_of: Array = rules.get("coins", [3, 8])
		drop_loot(lure.room, at, Bag.GOLD, _rng.randi_range(int(range_of[0]), int(range_of[-1])) + int(rules.get("per_floor", 0)) * floor_index, false)
		AudioManager.play_sound("coin")
		message.emit("Das Irrlicht zeigt dir einen Schatz!")
		return
	message.emit("Eine Falle! Die Irrlichter greifen an!")
	start_fight(lure.room)
	for id: Variant in rules.get("ambush", ["will_o_wisp"]):
		var away := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * 1.5
		var rect: Rect2 = rect_of(lure.room.cell, 0.8)
		spawn_enemy(String(id), Vector3(clampf(at.x + away.x, rect.position.x, rect.end.x), 0, clampf(at.z + away.z, rect.position.y, rect.end.y)))


## Night floor: the light of the whole view (WorldEnvironment ambient and fog) gets darker and bluer
## (floors.json "night" ambient_mult, ambient_tint). Its own copy, the scene's stays as it is.
func _darken_sky() -> void:
	var holder := get_parent().get_node_or_null("Environment") as WorldEnvironment
	if holder == null or holder.environment == null:
		return
	var night: Dictionary = Content.floors_extra("night")
	holder.environment = holder.environment.duplicate() as Environment
	var tint: Array = night.get("ambient_tint", [1.0, 1.0, 1.0])
	holder.environment.ambient_light_energy *= float(night.get("ambient_mult", 1.0))
	holder.environment.ambient_light_color *= Color(float(tint[0]), float(tint[1]), float(tint[2]))


## What is above the walls (floors.json theme "sky" -> "skies"), see DungeonSky.
func _build_sky() -> void:
	var look: Dictionary = (Content.floors_extra("skies") as Dictionary).get(String(floor_data.get("sky", "")), {})
	if look.is_empty():
		return
	var sky := DungeonSky.new()
	sky.name = "Sky"
	sky.setup(look, get_parent().get_node_or_null("Environment") as WorldEnvironment)
	add_child(sky)


## Makes the voices of this floor's enemies now, while the screen is still black: making one takes
## a few milliseconds, in a fight that would be a stutter (SoundSynth keeps them).
func _warm_voices() -> void:
	var ids: Dictionary[String, bool] = {boss_id: true, end_boss_id: true}
	for key: String in ["enemies", "mini_bosses", "first_room_enemies"]:
		for entry: Variant in floor_data.get(key, []):
			ids[String((entry as Array)[0]) if entry is Array else String(entry)] = true
	# What they call or turn into comes too.
	for id: String in ids.keys():
		var data: Dictionary = Content.enemy(id)
		if data.has("summon"):
			ids[String(data["summon"])] = true
		if not (data.get("death_spawn", []) as Array).is_empty():
			ids[String((data["death_spawn"] as Array)[0])] = true
	var elements: Array[String] = []
	for id: String in ids:
		SoundSynth.warm(Content.enemy(id))
		var element: String = String(Content.enemy(id).get("element", "physical"))
		if not elements.has(element):
			elements.append(element)
	Vfx.warm(elements)


## The wall picture of the room at `cell` (room style or floor).
func _wall_texture_of(cell: Vector2i) -> String:
	var style: Dictionary = (Content.floors_extra("room_styles") as Dictionary).get(layout.get_type(cell), {})
	return String(style.get("wall_texture", floor_data.get("wall_texture", "")))


## One door per pair of neighbouring rooms; doors to rooms in "key_doors" are locked.
func _build_doors() -> void:
	var key_doors: Array = floor_data.get("key_doors", [])
	for cell: Vector2i in layout.rooms:
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = cell + dir
			if not layout.rooms.has(other):
				continue
			var door := Door.new()
			var locked: bool = key_doors.has(layout.get_type(cell)) or key_doors.has(layout.get_type(other))
			door.hidden = layout.get_type(cell) in FloorLayout.HIDDEN_TYPES or layout.get_type(other) in FloorLayout.HIDDEN_TYPES
			door.wall_textures = [_wall_texture_of(cell), _wall_texture_of(other)]
			door.setup(cell, other, locked and not door.hidden)
			door.name = "Door_%d_%d_%d_%d" % [cell.x, cell.y, other.x, other.y]
			add_child(door)
			doors.append(door)


func _add_controls_hint(room: DungeonRoom) -> void:
	var label := Label3D.new()
	# Two hints a line: a whole sentence side by side is wider than the view.
	var hints: PackedStringArray = []
	for text: String in ["WASD: laufen · Maus: zielen · Linksklick: schießen", "E: Bombe · Tab: Inventar · M: Karte · Esc: Pause"]:
		var parts: PackedStringArray = Language.translate(text).split(" · ")
		for i: int in range(0, parts.size(), 2):
			hints.append(" · ".join(parts.slice(i, i + 2)))
	label.text = "\n".join(hints)
	var theme: Theme = ThemeDB.get_project_theme()
	if theme and theme.default_font:
		label.font = theme.default_font
	label.font_size = 48
	label.outline_size = 10
	label.pixel_size = 0.0078
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.modulate = Color(1, 0.86, 0.55)
	label.rotation.x = -PI / 2.0
	label.position = Vector3(0, 0.02, -1.5)
	room.add_child(label)


## Guide: the door from the start room to the practice room opens.
func open_guide_door() -> void:
	for door: Door in doors_of(FloorLayout.START):
		if door.cells.has(guide_cell) or guide_cell == Vector2i(-1, -1):
			door.set_closed(false)


## Guide over: every door of the start room opens (unless a fight there keeps them shut).
func end_guide() -> void:
	guide = false
	if _fighting and current_cell == FloorLayout.START:
		return
	for door: Door in doors_of(FloorLayout.START):
		if not (_fighting and door.cells.has(current_cell)):
			door.set_closed(false)


## true once the practice rat is beaten (its room is cleared).
func guide_room_cleared() -> bool:
	return rooms.has(guide_cell) and rooms[guide_cell].cleared


## Is there a ladder out on this floor? floors.json "exit" chance (a floor may set its own
## "exit_chance"); own random numbers, so the rooms stay the same for a seed.
func _rolls_exit() -> bool:
	var chance: float = float(floor_data.get("exit_chance", (Content.floors_extra("exit") as Dictionary).get("chance", 1.0)))
	var exit_rng := RandomNumberGenerator.new()
	exit_rng.seed = hash([run.seed_value, floor_index, "exit"])
	return exit_rng.randf() < chance


## The way out: a ladder in the back left corner of the start room (corners never have doors).
## Only on some floors (_rolls_exit); tests may put it there by hand. Does nothing twice.
func add_exit() -> void:
	if not rooms.has(FloorLayout.START) or (rooms[FloorLayout.START] as Node).has_node("Exit"):
		return
	var room: DungeonRoom = rooms[FloorLayout.START]
	var way_out := DungeonExit.new()
	way_out.name = "Exit"
	way_out.player = player
	way_out.entered.connect(exit_entered.emit)
	room.add_child(way_out)
	way_out.position = Vector3(-RoomBuilder.ROOM_W / 2.0 + 1.3, 0, -RoomBuilder.ROOM_D / 2.0 + 1.3)


## Rocks in a pattern of this floor ("rock_patterns" [name, weight]): scatter (random), walls,
## pillars, ring, corners, columns, checker. The paths between the doors and the middle stay free.
func _add_rocks(room: DungeonRoom) -> void:
	var settings: Dictionary = Content.floors_extra("rocks")
	var pattern: String = Content.pick_weighted(floor_data.get("rock_patterns", [["scatter", 1]]), _rng)
	var spots: Array[Vector3] = []
	if pattern == "scatter":
		var count_range: Array = settings.get("count", [0, 4])
		for i in _rng.randi_range(int(count_range[0]), int(count_range[1])):
			var spot: Vector3 = _free_spot(room, 1.8, true)
			if spot != Vector3.INF:
				spots.append(spot)
				place_rock(room, spot, settings)
		return
	for spot: Vector3 in RoomPatterns.spots(pattern, _rng):
		if absf(spot.x) < 1.5 or absf(spot.z) < 1.5:
			continue
		place_rock(room, spot, settings)


func place_rock(room: DungeonRoom, spot: Vector3, settings: Dictionary) -> void:
	var rock := Rock.new()
	rock.texture_path = String(floor_data.get("rock_texture", settings.get("texture", "")))
	rock.melt_hits = int(floor_data.get("rock_melt", 0))
	room.add_child(rock)
	rock.position = spot
	room.rocks.append(rock)


func _roll_enemies(room: DungeonRoom) -> void:
	var fixed: Array = floor_data.get("first_room_enemies", [])
	if layout.distance.get(room.cell, 99) == 1 and not fixed.is_empty():
		for id: Variant in fixed:
			room.spawn_list.append(String(id))
		return
	var count_range: Array = floor_data.get("enemy_count", [3, 5])
	var count: int = _rng.randi_range(int(count_range[0]), int(count_range[1]))
	for i in count:
		room.spawn_list.append(Content.pick_weighted(floor_data.get("enemies", []), _rng))


## The item room: one item, with the skill Zweite Wahl more of them side by side, but only one may
## be taken (RunState.item_choices). The others roll with their own random numbers, so the rest of
## the floor stays the same for a seed.
func _build_item_room(room: DungeonRoom) -> void:
	var choices: Array[Pedestal] = []
	var gap: float = float((Content.floors_extra("item_room") as Dictionary).get("gap", 2.0))
	var extra_rng := RandomNumberGenerator.new()
	extra_rng.seed = hash([run.seed_value, floor_index, "item_choice"])
	for i in run.item_choices:
		var at := Vector3((i - (run.item_choices - 1) / 2.0) * gap, 0, 0)
		if i > 0 and run.pool_left("item") <= 0:
			break
		var pedestal: Pedestal = add_item_pedestal(room, at, "item", 0, _rng if i == 0 else extra_rng)
		if pedestal:
			choices.append(pedestal)
	link_choice(choices)


## Only one of these: when one is taken the others sink into the floor.
func link_choice(choices: Array[Pedestal]) -> void:
	for pedestal: Pedestal in choices:
		pedestal.taken.connect(func(_taken: Pedestal) -> void:
			for other: Pedestal in choices:
				if is_instance_valid(other) and other != pedestal:
					_sink_pedestal(other))


## Can no longer be taken; sinks into the floor with a rumble, then it is gone.
func _sink_pedestal(pedestal: Pedestal) -> void:
	pedestal.process_mode = Node.PROCESS_MODE_DISABLED
	AudioManager.play_sound_at("rock_fall", pedestal.global_position, effects, 0.7)
	Fx.puff(effects, pedestal.global_position + Vector3(0, 0.4, 0), "enemy", 0.6)
	var tween := create_tween()
	tween.tween_property(pedestal, "position:y", -1.2, 0.8)
	tween.tween_callback(pedestal.show_item.bind(""))


## `rng`: own random numbers for the roll (null = those of the floor).
func add_item_pedestal(room: DungeonRoom, at: Vector3, pool_name: String, price: int, rng: RandomNumberGenerator = null) -> Pedestal:
	var item_id: String = run.pick_item(pool_name, rng if rng else _rng)
	if item_id.is_empty():
		drop_pickup(room, room.position + at, "heart")
		return null
	var pedestal := Pedestal.new()
	pedestal.setup(item_id, "", price, run, player)
	pedestal.message_requested.connect(message.emit)
	room.add_child(pedestal)
	pedestal.position = at
	room.loot.append(pedestal)
	return pedestal


## `force_kind` ("items", "relics", "buyer"): this merchant for sure (open_shop: tests, admin).
func _build_shop(room: DungeonRoom, force_kind: String = "") -> void:
	var shop: Dictionary = Content.floors_extra("shop")
	# Later dungeons and deeper floors are dearer (dungeons.json shop_mult, shop floor_step).
	var mult: float = float(floor_data.get("shop_mult", 1.0))
	# Who is there today: nobody (keeper_chance, at most max_empty_shops floors per run), else one
	# kind (each at most on its max_per_run floors, RunState.shop_floor_open); with its own
	# random numbers.
	var merchant_rng := RandomNumberGenerator.new()
	merchant_rng.seed = hash([run.seed_value, floor_index, "merchant"])
	merchant_kind = ""
	merchant_relics.clear()
	var kinds: Dictionary = shop.get("kinds", {})
	if force_kind.is_empty():
		var nobody: bool = merchant_rng.randf() >= float(shop.get("keeper_chance", 1.0))
		if nobody and run.shop_floor_open("", floor_index, int(shop.get("max_empty_shops", 0))):
			run.note_shop_floor("", floor_index)
			return
		var weights: Array = []
		for kind: String in kinds:
			var kind_data: Dictionary = kinds[kind]
			if run.shop_floor_open(kind, floor_index, int(kind_data.get("max_per_run", 0))):
				weights.append([kind, float(kind_data.get("weight", 1.0))])
		merchant_kind = Content.pick_weighted(weights, merchant_rng)
	else:
		merchant_kind = force_kind
	if merchant_kind == "relics":
		_stock_relics(int((kinds["relics"] as Dictionary).get("count", 3)), float(shop.get("relic_price_mult", 1.0)) * mult, merchant_rng)
		# No item found yet, so no relic to offer: a buyer comes instead.
		if merchant_relics.is_empty():
			merchant_kind = "buyer"
	# Only the rolled merchant counts for the limits (not the one the admin / a test asks for).
	if force_kind.is_empty():
		run.note_shop_floor(merchant_kind, floor_index)
	var keeper_texture := load(String((kinds.get(merchant_kind, {}) as Dictionary).get("keeper", ""))) as Texture2D
	if keeper_texture:
		var sprite := Fx.billboard(keeper_texture, KEEPER_HEIGHT)
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.position = Vector3(0, KEEPER_HEIGHT / 2.0, -RoomBuilder.ROOM_D / 2.0 + 1.6)
		room.add_child(sprite)
		keeper = sprite
	if merchant_kind != "items":
		return
	var goods: Array = shop.get("goods", [])
	var slots: int = goods.size() + 1
	var x: float = -(slots - 1) * 1.0
	add_item_pedestal(room, Vector3(x, 0, 0), "shop", roundi(float(shop.get("item_price", 15)) * mult))
	for entry: Array in goods:
		x += 2.0
		var pedestal := Pedestal.new()
		pedestal.setup("", String(entry[0]), roundi(float(entry[1]) * mult), run, player)
		pedestal.message_requested.connect(message.emit)
		room.add_child(pedestal)
		pedestal.position = Vector3(x, 0, 0)
		room.loot.append(pedestal)


## The relic merchant's goods: up to `count` different relics (items found before,
## data/relics.json), each with its price × `price_mult`.
func _stock_relics(count: int, price_mult: float, rng: RandomNumberGenerator) -> void:
	var taken: Array[String] = []
	for attempt in count * 4:
		if merchant_relics.size() >= count:
			break
		var relic_id: String = ShopGoods.pick_relic(rng)
		if relic_id.is_empty() or taken.has(relic_id):
			continue
		taken.append(relic_id)
		var relic: Dictionary = ShopGoods.make_relic(relic_id)
		relic["price"] = maxi(1, roundi(float(relic.get("price", 0)) * price_mult))
		merchant_relics.append(relic)


## Puts merchant `kind` into the shop room of this floor (the one there before goes; tests, admin).
func open_shop(kind: String) -> void:
	var cell: Vector2i = layout.cell_of(FloorLayout.SHOP)
	if not rooms.has(cell):
		return
	if keeper != null and is_instance_valid(keeper):
		keeper.queue_free()
	keeper = null
	_build_shop(rooms[cell], kind)


## true if the merchant of this floor buys loot (the buyer).
func merchant_buys() -> bool:
	return merchant_kind == "buyer"


## A boss with "arena" (enemies.json) changes its room: "light" [r, g, b] = a coloured light over
## it, "hazards" [[kind, [min, max]]] = traps like in normal rooms (door paths and the middle stay
## free, so the boss always has room). With its own random numbers.
func _build_arena(room: DungeonRoom, id: String) -> void:
	var arena: Dictionary = Content.enemy(id).get("arena", {})
	if arena.is_empty() or room == null:
		return
	if arena.has("light"):
		var tint: Array = arena["light"]
		var glow := OmniLight3D.new()
		glow.light_color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
		glow.light_energy = 1.6
		glow.omni_range = 12.0
		glow.position.y = 3.0
		room.add_child(glow)
	traps.place_hazards(room, arena.get("hazards", []), hash([run.seed_value, floor_index, "arena"]))


## A random free place in the room (local), away from doors, the middle (if `keep_middle_free`),
## rocks and other things. Vector3.INF if none was found.
func _free_spot(room: DungeonRoom, margin: float, keep_middle_free: bool) -> Vector3:
	var half := Vector2(RoomBuilder.ROOM_W / 2.0 - RoomBuilder.WALL_T - margin, RoomBuilder.ROOM_D / 2.0 - RoomBuilder.WALL_T - margin)
	for attempt in 30:
		var spot := Vector3(roundf(_rng.randf_range(-half.x, half.x)), 0, roundf(_rng.randf_range(-half.y, half.y)))
		# Paths through the doors stay free.
		if absf(spot.x) < 1.6 or absf(spot.z) < 1.6:
			continue
		if keep_middle_free and spot.length() < 2.5:
			continue
		# Never inside (or right next to) a stone chamber in the middle.
		if room.chamber_radius > 0.0 and spot.length() < room.chamber_radius + 1.0:
			continue
		var blocked: bool = false
		for rock: Rock in room.rocks:
			if rock.position.distance_to(spot) < 1.4:
				blocked = true
				break
		if not blocked:
			return spot
	return Vector3.INF


# --- Playing ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null or layout == null:
		return
	run.tick(delta)
	traps.check_hazards()
	_check_stomp()
	var pos: Vector3 = player.global_position
	if in_boss_altar():
		if altar.tick():
			leave_boss_altar()
		elif _fighting and enemies.is_empty():
			_clear_room(altar)
		return
	if in_gear_chasm():
		# It may move the player (platforms, falls): nothing more this frame.
		chasm.tick(delta)
		if _fighting and enemies.is_empty():
			_clear_room(chasm)
		return
	if in_dragon_hoard():
		hoard.tick(delta)
		if _fighting and enemies.is_empty():
			_clear_room(hoard)
		return
	if in_griffin_nest():
		nest.tick(delta)
		if _fighting and enemies.is_empty():
			_clear_room(nest)
		return
	if _check_portal(pos):
		return
	var cell: Vector2i = RoomBuilder.cell_at(pos)
	if cell != current_cell and layout.rooms.has(cell) and RoomBuilder.inner_rect(cell, 0.4).has_point(Vector2(pos.x, pos.z)):
		_enter_room(cell)
	var here: DungeonRoom = rooms.get(current_cell)
	if here and here.mystery != null:
		here.mystery.tick(delta)
	if _fighting and enemies.is_empty():
		_clear_room(rooms[current_cell])
	traps.tick(delta)


func _enter_room(cell: Vector2i) -> void:
	current_cell = cell
	_show_near(cell)
	run.refresh_mantle()
	var room: DungeonRoom = rooms[cell]
	if _mystery_room != null and _mystery_room != room and _mystery_room.mystery != null:
		_mystery_room.mystery.on_leave()
	_mystery_room = room if room.mystery != null else null
	if room.type == FloorLayout.SHOP and not room.visited:
		match merchant_kind:
			"items":
				message.emit("Ein Krämer! Er verkauft ein Item und Vorräte.")
			"relics":
				message.emit("Ein Reliktehändler! Sprich ihn an.")
			"buyer":
				message.emit("Ein Ankäufer! Er kauft deine Beute.")
			_:
				message.emit("Der Stand ist verlassen. Heute ist kein Händler da.")
	if room.type == FloorLayout.ITEM and not room.visited and run.item_choices > 1:
		message.emit("Such dir eins aus. Nur eins!")
	room.visited = true
	room_entered.emit(cell)
	if room.mystery != null:
		room.mystery.on_enter()
	if room.cleared:
		return
	match room.type:
		FloorLayout.NORMAL:
			if room.spawn_list.is_empty() and room.leader.is_empty():
				room.cleared = true
				_check_floor_cleared(room)
				return
			start_fight(room)
			for id: String in room.spawn_list:
				_announce(spawn_enemy(id, room.position + _spawn_spot(room)))
			if not room.leader.is_empty():
				var leader := spawn_enemy(room.leader, room.position + _spawn_spot(room), true)
				leader.arrive(Vfx.arrival("leader_time"))
				leader_appeared.emit(leader)
				message.emit("Ein Anführer!")
			if room.mystery != null:
				room.mystery.on_fight()
		FloorLayout.BOSS:
			start_fight(room)
			var toward_player: Vector3 = (player.global_position - room.position) * Vector3(1, 0, 1)
			boss = spawn_enemy(boss_id, room.position - toward_player.normalized() * 3.5)
			boss.look.materialise(Vfx.arrival("boss_grow"))
			boss_appeared.emit(boss)
			AudioManager.play_music(AudioManager.boss_music(boss_id, "boss"))
		_:
			room.cleared = true


## Draws only `cell` and the rooms next to it (and their doors); far rooms are hidden.
func _show_near(cell: Vector2i) -> void:
	for other: Vector2i in rooms:
		var near: bool = other == cell or (layout.rooms.has(cell) and FloorLayout.DIRECTIONS.any(func(dir: Vector2i) -> bool: return cell + dir == other))
		rooms[other].visible = near
	for door: Door in doors:
		door.visible = door.cells.has(cell) or (rooms[door.cells[0]].visible and rooms[door.cells[1]].visible)


func start_fight(room: DungeonRoom) -> void:
	_fighting = true
	for door: Door in doors_of(room.cell):
		door.set_closed(true)


## Somewhere free in the room and not too close to the player.
func _spawn_spot(room: DungeonRoom) -> Vector3:
	for attempt in 20:
		var spot: Vector3 = _free_spot(room, 1.2, false)
		if spot == Vector3.INF:
			continue
		if (room.position + spot).distance_to(player.global_position) >= SPAWN_MIN_DISTANCE:
			return spot
	return Vector3(0, 0, -2.0)


## A sign on the floor first (data/effects.json "arrival"), then the enemy; not all at once.
func _announce(enemy: Enemy) -> void:
	enemy.arrive(Vfx.arrival("time") + randf() * Vfx.arrival("stagger"))


func spawn_enemy(id: String, at: Vector3, leader: bool = false) -> Enemy:
	var enemy := Enemy.new()
	enemy.setup(id, self, player, _rng.randi())
	if leader:
		enemy.make_leader(Content.floors_extra("mini_boss"))
	enemy.name = "%s_%d" % [id, enemies.size()]
	enemy.died.connect(_on_enemy_died)
	rooms[current_cell].add_child(enemy)
	enemy.global_position = at
	enemies.append(enemy)
	Fx.puff(effects, at + Vector3(0, 0.5, 0), "enemy", 0.8)
	return enemy


## A boss calls helpers: at most data/enemies.json "summon_max" of them alive at once (and
## MAX_ENEMIES in all), inside the room.
func summon(id: String, at: Vector3) -> void:
	if enemies.size() >= MAX_ENEMIES or helper_count() >= summon_max():
		return
	var rect: Rect2 = room_rect(0.8)
	var spot := Vector3(clampf(at.x, rect.position.x, rect.end.x), 0, clampf(at.z, rect.position.y, rect.end.y))
	spawn_enemy(id, spot).arrive(Vfx.arrival("summon_time"))


## How many helpers a boss may have alive at once (data/enemies.json "summon_max").
static func summon_max() -> int:
	return maxi(0, int(Content.get_file("enemies").get("summon_max", 5)))


## Enemies alive besides the boss (in a boss fight: its helpers). Parts of the boss (enemies.json
## "part": the hydra's heads, the false Irrlichtköniginnen) do not count.
func helper_count() -> int:
	var count: int = 0
	for enemy: Enemy in enemies:
		if enemy != boss and not bool(enemy.data.get("part", false)):
			count += 1
	return count


func _on_enemy_died(enemy: Enemy) -> void:
	enemies.erase(enemy)
	# Bosses still fighting hear it (the Totenbeschwörer's ghosts).
	for other: Enemy in enemies:
		if other.is_boss and other.alive:
			other.helper_died(enemy)
	# A part of the boss (a hydra head, a false queen): no loot, no kill to count.
	if bool(enemy.data.get("part", false)):
		return
	run.kills += 1
	var leader_rules: Dictionary = Content.floors_extra("mini_boss")
	run.add_kill_exp(enemy.is_boss or enemy.is_leader, float(floor_data.get("exp_mult", 1.0)) * (float(leader_rules.get("exp_share", 0.5)) if enemy.is_leader else 1.0))
	run.on_kill()
	run.note("kill", enemy.id)
	if enemy.is_leader:
		run.note("leader")
	if enemy.is_boss and run.hits == _hits_before_boss:
		run.note("boss_clean")
	run.note_best("kills_run", run.kills)
	if run.record_progress:
		run.announce(Progress.add_enemy_kill(enemy.id))
		run.announce(Progress.meet_enemy(enemy.id))
		if enemy.is_boss:
			run.announce(Progress.beat_boss(enemy.id))
	if enemy.is_boss:
		run.count("boss_kills")
	if enemy.finished_on_ground:
		run.count("undead")
	if enemy.is_boss:
		_drop_enemy_loot(enemy)
		_drop_coins(enemy)
	elif enemy.is_leader:
		# Its own reward, on top of the room's drop budget: all its loot, sure coins, maybe a heart.
		_drop_enemy_loot(enemy)
		_drop_coins(enemy)
		if _rng.randf() < float(leader_rules.get("heart_chance", 0.0)):
			drop_pickup(rooms[current_cell], enemy.global_position + Vector3(0.5, 0, 0), "heart")
		leader_defeated.emit()
	else:
		_drop_from_normal(enemy)
	if enemy == boss:
		boss = null
		_boss_beaten = not in_end_hall()
		for other: Enemy in enemies.duplicate():
			other.take_damage(9999.0, Vector3.ZERO, false)
		AudioManager.play_sound("boss_die")
		# Egon's quest: the end boss (Boss-Altar) leaves the stone of the open quest of this dungeon.
		if in_end_hall():
			var stone: String = Quests.drop_for(Content.dungeon_id(), run.bag)
			if not stone.is_empty():
				drop_loot(rooms[current_cell], enemy.global_position, stone, 1, false)
				message.emit("Ein seltener Stein! Egon wird staunen.")
		# Egon's errand: the very first boss always leaves the ruby.
		if not in_end_hall() and MetaState.rope_due(Content.dungeon_id(), floor_index):
			drop_loot(rooms[current_cell], enemy.global_position, String(Content.meta("ruby_quest").get("item", "")), 1, false)
		boss_defeated.emit()
		return
	if _rng.randf() < key_drop_chance():
		drop_pickup(rooms[current_cell], enemy.global_position, "key")


## A normal enemy: at most one thing, and only while the room has drops left (room_drops_left):
## first its loot, else coins, else a heart or bomb (enemies.json drop_chance).
func _drop_from_normal(enemy: Enemy) -> void:
	var room: DungeonRoom = rooms[current_cell]
	if room_drops_left(room) <= 0:
		return
	var dropped: bool = _drop_enemy_loot(enemy, true) or _drop_coins(enemy)
	if not dropped and _rng.randf() < float(enemy.data.get("drop_chance", 0.0)) + run.stats.luck * _luck_drop() * 0.5:
		drop_pickup(room, enemy.global_position, roll_drop())
		dropped = true
	if dropped:
		room.drops_left -= 1


## How many drops `room` still gives (data/loot.json room_budget drops; luck adds luck_extra
## per point, rounded down). Boss kills do not count.
func room_drops_left(room: DungeonRoom) -> int:
	if room.drops_left < 0:
		var rules: Dictionary = Content.get_file("loot").get("room_budget", {})
		room.drops_left = maxi(0, int(rules.get("drops", 1)) + int(floorf(run.stats.luck * float(rules.get("luck_extra", 0.0))))) + int(floor_data.get("extra_drops", 0))
	return room.drops_left


## Enemy.take_damage: a number pops up over it (big and golden for a strong hit), the HUD hears it.
func on_enemy_damaged(enemy: Enemy, amount: float, killed: bool) -> void:
	var big: bool = amount >= run.stats.damage * 1.6
	Fx.damage_number(effects, enemy.aim_point() + Vector3(0, enemy.height * 0.4, 0), amount, big, killed)
	enemy_damaged.emit(enemy, amount, killed)
	# Hit feel: a tiny freeze on strong hits and kills, a dull thump and a little shake on strong ones.
	HitFeel.on_enemy_hit(get_tree(), big, killed, enemy.is_boss)
	if big and not killed:
		enemy.sound("melee_hit", randf_range(0.6, 0.7))
		player.shake(float(HitFeel.rules().get("big_shake", 0.06)))
	if killed and enemy.is_boss:
		player.shake(0.6)


## Chance that a normal enemy drops a key (data/loot.json "key_chance", one value for all; luck helps).
func key_drop_chance() -> float:
	return key_chance_for(run.stats.luck)


## Key chance of a normal enemy with `luck` points (loot.json key_chance + key_luck per point, 0..1).
static func key_chance_for(luck: float) -> float:
	var loot: Dictionary = Content.get_file("loot")
	return clampf(float(loot.get("key_chance", 0.0)) + float(loot.get("key_luck", 0.0)) * luck, 0.0, 1.0)


func _clear_room(room: DungeonRoom) -> void:
	# A Mysterium-Raum with waves: the next one comes, the room stays shut.
	if room.mystery != null and room.mystery.next_wave():
		return
	_fighting = false
	room.cleared = true
	for door: Door in doors_of(room.cell):
		door.set_closed(false)
	if room == altar:
		altar.on_cleared()
		# Between the altar and the gate back: the golden light.
		_boss_rewards(room, Vector3(0, 0, 4.5), true)
		AudioManager.play_music(String(floor_data.get("music", "")))
		return
	if room == hoard:
		hoard.on_cleared()
		_boss_rewards(room, hoard.reward_spot(), true)
		AudioManager.play_music(String(floor_data.get("music", "")))
		return
	if room == nest and nest != null:
		nest.on_cleared()
		_boss_rewards(room, nest.reward_spot(), true)
		AudioManager.play_music(String(floor_data.get("music", "")))
		return
	if room == chasm:
		chasm.on_cleared()
		# On the center, in front of the dais: the golden light.
		_boss_rewards(room, Vector3(0, 0, 2.6), true)
		AudioManager.play_music(String(floor_data.get("music", "")))
		return
	if room.type == FloorLayout.BOSS:
		AudioManager.play_music(String(floor_data.get("music", "")))
		_boss_rewards(room, Vector3.ZERO, end_boss_id.is_empty())
		# Egon's errand: only after a real victory over the boss, the rope next to the trapdoor.
		if _boss_beaten and MetaState.rope_due(Content.dungeon_id(), floor_index):
			_drop_rope(room)
		return
	if room.mystery != null:
		room.mystery.on_cleared()
	# The bomb room of the floor (loot.json bomb_room): a sure bomb, outside the room budget.
	if room.bomb_room:
		room.bomb_room = false
		drop_pickup(room, room.position + Vector3(0.8, 0, 0.8), "bomb")
	if not room.note_id.is_empty():
		_drop_note(room)
	var drops: Dictionary = Content.floors_extra("room_drops")
	if room_drops_left(room) > 0 and _rng.randf() < float(drops.get("chance", 0.4)) + run.stats.luck * _luck_drop():
		drop_pickup(room, room.position, roll_drop())
		room.drops_left -= 1
	if room.type == FloorLayout.NORMAL:
		_check_floor_cleared(room)


## Every normal room of the floor cleared (special rooms do not count): in the dungeons of
## data/loot.json escape_scroll, once per floor, by chance an escape scroll falls in `room`.
func _check_floor_cleared(room: DungeonRoom) -> void:
	if _scroll_rolled or run.is_dead():
		return
	for other: DungeonRoom in rooms.values():
		if other.type == FloorLayout.NORMAL and not other.cleared:
			return
	_scroll_rolled = true
	var rules: Dictionary = Content.get_file("loot").get("escape_scroll", {})
	if not Content.dungeon_id() in (rules.get("dungeons", []) as Array):
		return
	if _rng.randf() >= float(rules.get("chance", 0.0)):
		return
	var spot: Vector3 = room.position + Vector3(0, 0, 0.8)
	if drop_loot(room, spot, String(rules.get("item", "escape_scroll")), 1, false) != null:
		AudioManager.play_sound_at("crystal_chime", spot, effects, 1.2)
		message.emit("Alle Räume geräumt: eine Fluchtrolle!")


## Right click on a piece in the bag (BagWindow, not at the merchant): loot with "use" does its
## thing. "escape" (the escape scroll): it is used up and the player gets out (escape_read).
## "rope" (the escape rope): it is used up and falls down in front of the player; taking hold of
## it sends escape_rope_grabbed. true if something happened.
func use_from_bag(index: int) -> bool:
	if run.is_dead():
		return false
	var place: Dictionary = run.bag.get_place(index)
	if place.is_empty() or Bag.is_piece(place):
		return false
	var id: String = String(place.get("id", ""))
	match String(Content.material(id).get("use", "")):
		"escape":
			if not run.bag.remove(id, 1):
				return false
			escape_read.emit()
			return true
		"rope":
			if _escape_rope != null or not rooms.has(current_cell) or not run.bag.remove(id, 1):
				return false
			_let_down_escape_rope()
			return true
	return false


## The escape rope comes down this far in front of the player (nearer if a wall is there).
const ESCAPE_ROPE_AHEAD: float = 1.4


func _let_down_escape_rope() -> void:
	var forward: Vector3 = -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	# In front of the player; with a wall there, the side with the most room (it never lands on them).
	var from: Vector3 = player.global_position + Vector3(0, 0.6, 0)
	var best_dir: Vector3 = forward
	var ahead: float = -1.0
	for dir: Vector3 in [forward, forward.rotated(Vector3.UP, PI / 2.0), forward.rotated(Vector3.UP, -PI / 2.0), -forward]:
		var query := PhysicsRayQueryParameters3D.create(from, from + dir * (ESCAPE_ROPE_AHEAD + 0.5), RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		var free: float = ESCAPE_ROPE_AHEAD if hit.is_empty() else clampf(from.distance_to(hit["position"]) - 0.5, 0.0, ESCAPE_ROPE_AHEAD)
		if free > ahead + 0.01:
			ahead = free
			best_dir = dir
		if free >= ESCAPE_ROPE_AHEAD:
			break
	forward = best_dir
	_escape_rope = Rope.new()
	_escape_rope.name = "EscapeRope"
	_escape_rope.player = player
	_escape_rope.grabbed.connect(escape_rope_grabbed.emit)
	(rooms[current_cell] as DungeonRoom).add_child(_escape_rope)
	_escape_rope.global_position = Vector3(player.global_position.x, 0, player.global_position.z) + forward * ahead
	message.emit("Ein Seil fällt vom Himmel!")


## The escape rope the player let down (null = none).
func get_escape_rope() -> Rope:
	return _escape_rope


## Extra drop chance per point of luck (data/player.json effects).
func _luck_drop() -> float:
	return float((Content.player().get("effects", {}) as Dictionary).get("luck_drop", 0.08))


func roll_drop() -> String:
	var drops: Dictionary = Content.floors_extra("room_drops")
	return Content.pick_weighted(drops.get("table", [["heart", 1]]), _rng)


## The endless dungeon: the reward promised over the hole (heal, things in the start room), and on
## a deeper start the free items for the floors left out.
func _arrive_in_depth() -> void:
	if run.depth.is_empty():
		return
	run.heal(int(floor_data.get("heal", 0)))
	var room: DungeonRoom = rooms[FloorLayout.START]
	var give: Dictionary = floor_data.get("give", {})
	for kind: String in give:
		for i in int(give[kind]):
			drop_pickup(room, room.position + Vector3((i - 0.5) * 0.9, 0, -1.6 if kind == "key" else -2.5), kind)
	if floor_index + 1 != run.start_floor:
		return
	var pool: String = String((EndlessDepth.rules().get("start", {}) as Dictionary).get("pool", "boss"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, "gifts"])
	for i in EndlessDepth.gifts(run.start_floor):
		# Left and right, before and behind the ways through the doors.
		var at := Vector3((2.6 + 1.9 * (i / 4)) * (1.0 if i % 2 == 0 else -1.0), 0, -2.4 if i % 4 < 2 else 2.4)
		add_item_pedestal(room, at, pool, 0, rng)


## The endless dungeon after a boss: several holes, each with a place, dangers and a reward
## (EndlessDepth.choices), and a rope home beside them.
func _open_depth_ways(room: DungeonRoom, base: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed_value, floor_index, "ways"])
	var plans: Array[Dictionary] = EndlessDepth.choices(floor_index + 1, run.depth, rng)
	var gap: float = float(EndlessDepth.rules().get("way_gap", 4.8))
	for i in plans.size():
		var plan: Dictionary = plans[i]
		var place: Dictionary = Content.floor_data(int(plan["index"]), String(plan["from"]))
		var hole := Trapdoor.new()
		hole.name = "Way%d" % i
		hole.player = player
		hole.sign_lines = [[Language.translate(String(place.get("name", ""))), Color(1.0, 0.95, 0.85)]]
		for line: String in EndlessDepth.danger_texts(plan):
			hole.sign_lines.append([line, Color(1.0, 0.45, 0.4)])
		hole.sign_lines.append([EndlessDepth.reward_text(plan), Color(1.0, 0.86, 0.35)])
		hole.entered.connect(func() -> void:
			run.depth = plan
			trapdoor_entered.emit(false))
		room.add_child(hole)
		hole.position = base + Vector3((i - (plans.size() - 1) / 2.0) * gap, 0, 0)
		room.trapdoor = hole
	AudioManager.play_sound_at("rock_fall", room.position + base, effects, 0.6)
	player.shake(0.4)
	# The way home (RunScene climbs it like the rope from the bag), out of the ways to the doors.
	if _escape_rope == null:
		_escape_rope = Rope.new()
		_escape_rope.name = "EscapeRope"
		_escape_rope.player = player
		_escape_rope.grabbed.connect(escape_rope_grabbed.emit)
		room.add_child(_escape_rope)
		_escape_rope.position = DEPTH_ROPE_SPOT


## true on the last floor of the dungeon (the endless one has none).
func is_last_floor() -> bool:
	return run.depth.is_empty() and floor_index >= Content.floors().size() - 1


## After a boss, at `base` (local to `room`): the way on, the boss item behind it, a heart beside
## it. `way_down`: a trapdoor (the golden light on the last floor); else (the boss of the last
## floor of a dungeon with an end boss) the portal to the Boss-Altar.
func _boss_rewards(room: DungeonRoom, base: Vector3, way_down: bool) -> void:
	var endless: bool = not run.depth.is_empty()
	if endless:
		_open_depth_ways(room, base)
	elif way_down:
		var trapdoor := Trapdoor.new()
		trapdoor.final = is_last_floor()
		trapdoor.player = player
		trapdoor.entered.connect(func() -> void: trapdoor_entered.emit(trapdoor.final))
		room.add_child(trapdoor)
		trapdoor.position = base
		room.trapdoor = trapdoor
	else:
		_portal = Portal.new()
		_portal.name = "Portal"
		room.add_child(_portal)
		_portal.position = base
		player.shake(0.5)
	var first: Pedestal = add_item_pedestal(room, base + Vector3(0, 0, -2.8), "boss", 0)
	# "choice": a second boss item; taking one makes the other vanish.
	if run.stats.has("choice") and first:
		first.position.x = -1.2
		var second: Pedestal = add_item_pedestal(room, base + Vector3(1.2, 0, -2.8), "boss", 0)
		if second:
			link_choice([first, second])
	for i in int(floor_data.get("boss_items", 0)):
		add_item_pedestal(room, base + Vector3(-3.1 - 1.9 * i, 0, -2.8), "boss", 0)
	if not String(floor_data.get("boss_chest", "")).is_empty():
		chests.add_chest(room, String(floor_data["boss_chest"]), base + Vector3(3.0, 0, -2.8))
	drop_pickup(room, room.position + base + Vector3(4.6 if endless else 2.0, 0, 0), "heart")
	if room == altar or room == chasm or room == hoard or (room == nest and nest != null):
		message.emit("Du hast den Dungeon bezwungen!")
		return
	extra_rooms.open_special_room()
	if endless:
		message.emit("Such dir ein Loch aus. Oder das Seil nach Hause.")
	elif not way_down:
		message.emit("Ein Portal öffnet sich!")
	elif is_last_floor():
		message.emit("Du hast den Dungeon bezwungen!")
	else:
		message.emit("Der Weg nach unten ist frei!")


func drop_pickup(room: DungeonRoom, at: Vector3, kind: String) -> void:
	# Bombs and keys are loot for the bag (loot.json bomb / key).
	if kind == "bomb" or kind == "key":
		drop_loot(room, at, Bag.BOMB if kind == "bomb" else Bag.KEY, 1, false)
		return
	var pickup := Pickup.new()
	pickup.setup(kind, run, player)
	pickup.spread_rect = _spread_rect(room)
	room.add_child(pickup)
	pickup.global_position = Vector3(at.x, 0, at.z)
	room.loot.append(pickup)


## The note of a cleared room falls to the floor and rustles until it is picked up.
func _drop_note(room: DungeonRoom) -> void:
	var pickup := Pickup.new()
	pickup.setup_note(room.note_id, run, player)
	pickup.spread_rect = _spread_rect(room)
	pickup.note_taken.connect(note_found.emit)
	room.note_id = ""
	room.add_child(pickup)
	pickup.global_position = room.position + Vector3(-0.8, 0, 0.8)
	room.loot.append(pickup)
	message.emit("Da liegt ein Zettel.")


## Where pickups of `room` may slide apart (Pickup._spread): inside its walls; in the Räderkluft
## nowhere (an empty Rect2: they would slide into the chasm).
func _spread_rect(room: DungeonRoom) -> Rect2:
	if room == chasm:
		return Rect2()
	return rect_of(room.cell, 0.6)


## Loot for the bag (data/loot.json "enemies"): every entry is rolled on its own; luck helps.
## `one`: stop after the first piece (normal enemies). true if something dropped.
func _drop_enemy_loot(enemy: Enemy, one: bool = false) -> bool:
	var luck_bonus: float = float(Content.get_file("loot").get("luck_bonus", 0.03)) * run.stats.luck
	var dropped: bool = false
	for entry: Dictionary in Content.enemy_loot(enemy.id):
		if _rng.randf() >= float(entry.get("chance", 0.0)) + luck_bonus:
			continue
		var range_of: Array = entry.get("amount", [1, 1])
		var count: int = _rng.randi_range(int(range_of[0]), int(range_of[-1]))
		if one:
			count = 1
		var spot: Vector3 = enemy.global_position + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
		if drop_loot(rooms[current_cell], spot, String(entry.get("id", "")), count, false) != null:
			dropped = true
			if one:
				return true
	return dropped


## Coins (data/loot.json "coins"): normal enemies by chance (luck helps), bosses always; deeper
## floors give a few more. They lie as one pile of gold (Bag.GOLD, stacks to 999 in the bag).
## true if coins dropped.
func _drop_coins(enemy: Enemy) -> bool:
	var rules: Dictionary = Content.get_file("loot").get("coins", {})
	if rules.is_empty():
		return false
	var luck_bonus: float = float(Content.get_file("loot").get("luck_bonus", 0.03)) * run.stats.luck
	if not enemy.is_boss and not enemy.is_leader and _rng.randf() >= float(rules.get("chance", 0.0)) + luck_bonus:
		return false
	var range_of: Array = rules.get("boss_amount" if enemy.is_boss else "amount", [1, 1])
	var count: int = _rng.randi_range(int(range_of[0]), int(range_of[-1])) + int(rules.get("per_floor", 0)) * floor_index
	count = roundi(count * float(floor_data.get("gold_mult", 1.0)))
	var spot: Vector3 = enemy.global_position + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))
	return drop_loot(rooms[current_cell], spot, Bag.GOLD, count, false) != null


func drop_loot(room: DungeonRoom, at: Vector3, id: String, count: int, dropped: bool) -> Pickup:
	if Content.material(id).is_empty() or count <= 0:
		return null
	var pickup := Pickup.new()
	pickup.setup_loot(id, count, run, player, dropped)
	pickup.bag_full.connect(func() -> void: message.emit("Inventar voll!"))
	pickup.spread_rect = _spread_rect(room)
	room.add_child(pickup)
	var rect: Rect2 = rect_of(room.cell, 0.6)
	pickup.global_position = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0, clampf(at.z, rect.position.y, rect.end.y))
	room.loot.append(pickup)
	return pickup


## Real coins lying in `room` at `at` (the gold of the dragon's hoard).
func drop_gold(room: DungeonRoom, at: Vector3, count: int) -> Pickup:
	return drop_loot(room, at, Bag.GOLD, count, false)


## Bag window: place `index` is thrown on the floor in front of the player (to make room).
func drop_from_bag(index: int) -> Pickup:
	# Gear, relics and potions have no pickup: they stay in the bag.
	if Bag.is_piece(run.bag.get_place(index)):
		return null
	var place: Dictionary = run.bag.take(index)
	if place.is_empty():
		return null
	var forward: Vector3 = -player.global_transform.basis.z
	forward.y = 0.0
	var at: Vector3 = player.global_position + forward.normalized() * 0.9
	return drop_loot(rooms[current_cell], at, String(place["id"]), int(place["count"]), true)


## true while the player stands in the shop room.
func in_shop() -> bool:
	return rooms.has(current_cell) and (rooms[current_cell] as DungeonRoom).type == FloorLayout.SHOP


## true when the player is close enough to a merchant to talk to him (F, floors.json shop
## talk_distance): the relic merchant and the buyer (the item merchant sells on pedestals).
func near_merchant() -> bool:
	if keeper == null or player == null or run.is_dead() or not in_shop() or merchant_kind == "items":
		return false
	var offset: Vector3 = (player.global_position - keeper.global_position) * Vector3(1, 0, 1)
	return offset.length() <= float(Content.floors_extra("shop").get("talk_distance", 3.5))


## The nearest pedestal with an item within Pedestal.INFO_DISTANCE of the player (null if none):
## the HUD shows what that item would change.
func near_item_pedestal() -> Pedestal:
	if player == null or run.is_dead():
		return null
	var best: Pedestal = null
	var best_distance: float = Pedestal.INFO_DISTANCE
	for node: Node in get_tree().get_nodes_in_group(Pedestal.GROUP):
		var pedestal := node as Pedestal
		if pedestal == null or not pedestal.shows_item() or not pedestal.is_inside_tree():
			continue
		var distance: float = pedestal.player_distance()
		if distance <= best_distance:
			best = pedestal
			best_distance = distance
	return best


## Trade window, right click: the merchant buys place `index` (RunState.sell_from_bag).
## Returns the gold (0 = nothing sold: not talking to him, or nothing to sell).
func sell_from_bag(index: int) -> int:
	if not trading or not in_shop() or not merchant_buys():
		return 0
	var gold: int = run.sell_from_bag(index)
	if gold > 0:
		AudioManager.play_sound("coin")
	return gold


## Trade window: buys relic `index` of the relic merchant with the gold of the bag. It goes home
## at once (into the inventory at Egon's, MetaState.give_piece), so it stays even if the player dies.
func buy_relic(index: int = 0) -> bool:
	if not trading or index < 0 or index >= merchant_relics.size() or run.is_dead():
		return false
	var relic: Dictionary = merchant_relics[index]
	if not run.spend(int(relic.get("price", 0))):
		message.emit("Dafür reicht dein Gold nicht")
		return false
	MetaState.give_piece(relic)
	merchant_relics.remove_at(index)
	AudioManager.play_sound("coin")
	message.emit("Gekauft! Das Relikt wartet zu Hause im Inventar.")
	return true


# --- Extra rooms ---------------------------------------------------------------------

## Steine zertreten: walking into rocks breaks them.
func _check_stomp() -> void:
	if not run.stats.has("stomp"):
		return
	var room: DungeonRoom = rooms.get(current_cell)
	if room == null:
		return
	for rock: Rock in room.rocks.duplicate():
		var offset: Vector3 = rock.global_position - player.global_position
		offset.y = 0.0
		if offset.length() < Rock.RADIUS + Player.RADIUS + 0.15:
			_break_rock(room, rock)


## Items with "spawn" put pickups on the floor around the player.
func _on_item_added(id: String) -> void:
	var list: Array = Content.item(id).get("spawn", [])
	var room: DungeonRoom = rooms.get(current_cell)
	if room == null:
		return
	for i in list.size():
		var at: Vector3 = player.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / list.size()) * 1.4
		var rect: Rect2 = room_rect(0.6)
		at = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0, clampf(at.z, rect.position.y, rect.end.y))
		drop_pickup(room, at, String(list[i]))


## blue_burst: a lost blue heart hurts every enemy in the room.
func _on_blue_heart_lost() -> void:
	var amount: float = float((Content.player().get("effects", {}) as Dictionary).get("blue_burst_damage", 12.0))
	Fx.explosion(effects, player.global_position, 3.0)
	for enemy: Enemy in enemies.duplicate():
		enemy.take_damage(amount, Vector3.ZERO, false)


# --- Boss-Altar, portal, rope ---------------------------------------------------------

## Walkable area (world x/z) of the room at `cell`, `margin` metres from the walls; the Boss-Altar
## is bigger than the other rooms.
func rect_of(cell: Vector2i, margin: float) -> Rect2:
	if altar and cell == ALTAR_CELL:
		return altar.inner_rect(margin)
	if chasm and cell == CHASM_CELL:
		return chasm.inner_rect(margin)
	if hoard and cell == HOARD_CELL:
		return hoard.inner_rect(margin)
	if nest and cell == NEST_CELL:
		return nest.inner_rect(margin)
	return RoomBuilder.inner_rect(cell, margin)


## Walkable area of the room the player is in (enemies, traps and the player stay inside); the
## Torwächter's walls (ClosingWalls) make it smaller by `squeeze` metres on every side.
func room_rect(margin: float) -> Rect2:
	return rect_of(current_cell, margin + squeeze)


## Size (x, z in metres, walls included) of the room at `cell` (the map draws it).
func room_size(cell: Vector2i) -> Vector2:
	if altar and cell == ALTAR_CELL:
		return (altar.half + Vector2(RoomBuilder.WALL_T, RoomBuilder.WALL_T)) * 2.0
	if chasm and cell == CHASM_CELL:
		return (chasm.half + Vector2(RoomBuilder.WALL_T, RoomBuilder.WALL_T)) * 2.0
	if hoard and cell == HOARD_CELL:
		return (hoard.half + Vector2(RoomBuilder.WALL_T, RoomBuilder.WALL_T)) * 2.0
	if nest and cell == NEST_CELL:
		return (nest.half + Vector2(RoomBuilder.WALL_T, RoomBuilder.WALL_T)) * 2.0
	return Vector2(RoomBuilder.ROOM_W, RoomBuilder.ROOM_D)


func in_boss_altar() -> bool:
	return altar != null and current_cell == ALTAR_CELL


## The portal in the boss room (after the boss of the last floor); null before.
func get_portal() -> Portal:
	return _portal


## Walking into the open portal leads to the Boss-Altar. true if it did (the player is
## somewhere else now: nothing more this frame).
func _check_portal(pos: Vector3) -> bool:
	if _portal == null or not _portal.is_open() or current_cell != layout.cell_of(FloorLayout.BOSS):
		return false
	var offset: Vector3 = pos - _portal.global_position
	offset.y = 0.0
	if offset.length() >= PORTAL_TOUCH:
		return false
	if String(Content.dungeon().get("end_room", "")) == GearChasm.TYPE:
		enter_gear_chasm()
	elif String(Content.dungeon().get("end_room", "")) == DragonHoard.TYPE:
		enter_dragon_hoard()
	elif String(Content.dungeon().get("end_room", "")) == GriffinNest.TYPE:
		enter_griffin_nest()
	else:
		enter_boss_altar()
	return true


## Into the Boss-Altar (built the first time), in front of its gate, looking at the altar.
func enter_boss_altar() -> void:
	if end_boss_id.is_empty():
		end_boss_id = Content.end_boss()
	if end_boss_id.is_empty():
		end_boss_id = boss_id
	if altar == null:
		altar = BossAltar.new()
		altar.setup(self, player, ALTAR_CELL)
		add_child(altar)
		rooms[ALTAR_CELL] = altar
		altar.cutscene_changed.connect(cutscene_changed.emit)
		_build_arena(altar, end_boss_id)
	current_cell = ALTAR_CELL
	altar.visited = true
	_show_near(ALTAR_CELL)
	_move_player(altar.arrival_point())
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	run.refresh_mantle()
	room_entered.emit(ALTAR_CELL)
	altar.on_enter()


## Back from the Boss-Altar into the boss room, in front of the portal (only after the end boss).
func leave_boss_altar() -> void:
	var cell: Vector2i = layout.cell_of(FloorLayout.BOSS)
	altar.on_leave()
	current_cell = cell
	_show_near(cell)
	var room: DungeonRoom = rooms[cell]
	var at: Vector3 = room.global_position + Vector3(0, 0, 1.0) * (PORTAL_TOUCH + 1.2)
	if _portal:
		at = _portal.global_position + Vector3(0, 0, PORTAL_TOUCH + 1.2)
	_move_player(Vector3(at.x, 0.0, at.z))
	room_entered.emit(cell)
	AudioManager.play_music(String(floor_data.get("music", "")))


## The end boss lands in the Boss-Altar (BossAltar at the end of its scene): the fight starts.
func start_boss_fight(at: Vector3) -> Enemy:
	_fighting = true
	boss = spawn_enemy(end_boss_id, at)
	boss_appeared.emit(boss)
	return boss


## The very first boss: a rope falls from the sky in the middle of `room`, nothing else.
func _drop_rope(room: DungeonRoom) -> void:
	_rope = Rope.new()
	_rope.name = "Rope"
	_rope.player = player
	_rope.grabbed.connect(rope_grabbed.emit)
	room.add_child(_rope)
	_rope.position = ROPE_SPOT
	message.emit("Ein Seil fällt vom Himmel!")


## The rope after the first boss; null on other floors.
func get_rope() -> Rope:
	return _rope


## The player climbs the rope out of the dungeon (RunScene calls it after rope_grabbed): steps
## to it, looks up, climbs. Returns when they are up (or the scene is gone).
## `rope`: which one (null = the rope after the first boss).
func climb_rope(rope: Rope = null) -> void:
	if rope == null:
		rope = _rope
	if rope == null:
		return
	player.controls_enabled = false
	player.invulnerable = 999.0
	player.velocity = Vector3.ZERO
	# The player's own movement (gravity) stops while they hang on the rope.
	player.set_physics_process(false)
	var to_rope: Vector3 = (rope.global_position - player.global_position) * Vector3(1, 0, 1)
	if to_rope.length() < 0.05:
		to_rope = Vector3.FORWARD
	var hold: Vector3 = rope.global_position - to_rope.normalized() * 0.35
	var tween := create_tween()
	tween.tween_property(player, "global_position", Vector3(hold.x, player.global_position.y, hold.z), 0.3)
	tween.parallel().tween_property(player, "rotation:y", atan2(-to_rope.x, -to_rope.z), 0.3)
	tween.tween_property(player.camera, "rotation:x", 0.9, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(player, "global_position:y", player.global_position.y + CLIMB_HEIGHT, CLIMB_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var steps: int = 6
	for i in steps:
		get_tree().create_timer(0.8 + i * CLIMB_TIME / steps, false).timeout.connect(func() -> void:
			if is_inside_tree():
				AudioManager.play_sound("rope_climb", randf_range(0.9, 1.1)))
	await tween.finished


## Admin menu: ends a fight at once (enemies gone without their death tricks, doors open).
func end_fight_now() -> void:
	for enemy: Enemy in enemies.duplicate():
		enemy.take_damage(Enemy.FORCED_DAMAGE, Vector3.ZERO, false)
	if _fighting and rooms.has(current_cell):
		_clear_room(rooms[current_cell])


## Admin menu: to the middle of the room at `cell` of this floor (ends a fight first).
func teleport_to_cell(cell: Vector2i) -> void:
	if not layout.rooms.has(cell):
		return
	end_fight_now()
	if in_boss_altar():
		altar.on_leave()
	if in_gear_chasm():
		chasm.on_leave()
	if in_dragon_hoard():
		hoard.on_leave()
	if in_griffin_nest():
		nest.on_leave()
	_move_player(RoomBuilder.cell_center(cell) + Vector3(0, 0, 1.5))
	_enter_room(cell)


## Admin menu, page Bosse: once the floor is built, into the room of the wanted boss: the boss
## room ("room"), or the end hall of this dungeon ("end": Boss-Altar, Räderkluft, Drachenhort).
func _go_to_boss(place: String) -> void:
	if not is_inside_tree():
		return
	if place != "end":
		teleport_to_cell(layout.cell_of(FloorLayout.BOSS))
		return
	match String(Content.dungeon().get("end_room", "")):
		GearChasm.TYPE:
			enter_gear_chasm()
		DragonHoard.TYPE:
			enter_dragon_hoard()
		GriffinNest.TYPE:
			enter_griffin_nest()
		_:
			teleport_to_boss_altar()


## Admin menu: straight into the Boss-Altar (ends a fight first).
func teleport_to_boss_altar() -> void:
	end_fight_now()
	if in_griffin_nest():
		nest.on_leave()
	enter_boss_altar()


# --- Räderkluft ------------------------------------------------------------------------------

func in_gear_chasm() -> bool:
	return chasm != null and current_cell == CHASM_CELL


## In the hall of the end boss (Boss-Altar, Räderkluft or Drachenhort).
func in_end_hall() -> bool:
	return in_boss_altar() or in_gear_chasm() or in_dragon_hoard() or in_griffin_nest()


## Admin menu: the dragon's waking scene ends at once.
func skip_dragon_scene() -> void:
	if hoard:
		hoard.skip_intro()


func in_dragon_hoard() -> bool:
	return hoard != null and current_cell == HOARD_CELL


## Into the Drachenhort (built the first time), in front of its gate; the dragon wakes in its
## scene (DragonHoard). From the portal of the last floor, or the admin menu (ends a fight first).
func enter_dragon_hoard() -> void:
	end_fight_now()
	if in_boss_altar():
		altar.on_leave()
	if in_gear_chasm():
		chasm.on_leave()
	if in_griffin_nest():
		nest.on_leave()
	if end_boss_id.is_empty():
		end_boss_id = Content.end_boss()
	if end_boss_id.is_empty():
		end_boss_id = boss_id
	if hoard == null:
		hoard = DragonHoard.new()
		hoard.setup(self, player, HOARD_CELL)
		add_child(hoard)
		rooms[HOARD_CELL] = hoard
		hoard.cutscene_changed.connect(cutscene_changed.emit)
	current_cell = HOARD_CELL
	hoard.visited = true
	_show_near(HOARD_CELL)
	_move_player(hoard.arrival_point())
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	run.refresh_mantle()
	room_entered.emit(HOARD_CELL)
	message.emit(String(hoard.settings.get("name", "")))
	hoard.on_enter()


## Admin menu: the Greif's waking scene ends at once.
func skip_griffin_scene() -> void:
	if nest:
		nest.skip_intro()


func in_griffin_nest() -> bool:
	return nest != null and current_cell == NEST_CELL


## Into the Greifenhorst (built the first time), in front of its gate; the Greif wakes in its
## scene (GriffinNest). From the portal of the last floor, or the admin menu (ends a fight first).
func enter_griffin_nest() -> void:
	end_fight_now()
	if in_boss_altar():
		altar.on_leave()
	if in_gear_chasm():
		chasm.on_leave()
	if in_dragon_hoard():
		hoard.on_leave()
	if end_boss_id.is_empty():
		end_boss_id = Content.end_boss()
	if end_boss_id.is_empty():
		end_boss_id = boss_id
	if nest == null:
		nest = GriffinNest.new()
		nest.setup(self, player, NEST_CELL)
		add_child(nest)
		rooms[NEST_CELL] = nest
		nest.cutscene_changed.connect(cutscene_changed.emit)
	current_cell = NEST_CELL
	nest.visited = true
	_show_near(NEST_CELL)
	_move_player(nest.arrival_point())
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	run.refresh_mantle()
	room_entered.emit(NEST_CELL)
	message.emit(String(nest.settings.get("name", "")))
	nest.on_enter()


## Into the Räderkluft (built the first time), on its south door platform, looking at the
## center; the end boss of the dungeon appears on the dais (not again once beaten). From the
## portal of the last floor, or the admin menu (ends a fight first).
func enter_gear_chasm() -> void:
	end_fight_now()
	if in_boss_altar():
		altar.on_leave()
	if in_griffin_nest():
		nest.on_leave()
	if chasm == null:
		chasm = GearChasm.new()
		chasm.setup(self, player, CHASM_CELL)
		add_child(chasm)
		rooms[CHASM_CELL] = chasm
	current_cell = CHASM_CELL
	chasm.visited = true
	_show_near(CHASM_CELL)
	_move_player(chasm.arrival_point())
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	run.refresh_mantle()
	room_entered.emit(CHASM_CELL)
	chasm.on_enter()
	message.emit(String(chasm.settings.get("name", "")))
	if chasm.cleared or boss != null:
		return
	if end_boss_id.is_empty():
		end_boss_id = Content.end_boss()
	if end_boss_id.is_empty():
		end_boss_id = boss_id
	_fighting = true
	boss = spawn_enemy(end_boss_id, chasm.boss_spot())
	boss.pinned = true
	boss_appeared.emit(boss)


# --- Test room ----------------------------------------------------------------------------

func in_test_room() -> bool:
	return current_cell == TEST_CELL


## P: into the test room, or back to where the player was. Not during a fight.
func toggle_test_room() -> void:
	if in_test_room():
		current_cell = _return_cell
		_show_near(current_cell)
		_move_player(_return_position)
		room_entered.emit(current_cell)
		return
	if _fighting:
		message.emit("Nicht während eines Kampfes")
		return
	if test_room.room == null:
		test_room.build()
	# Free items: from now on this run does not count for the Lexikon and unlocks.
	run.record_progress = false
	if in_gear_chasm():
		chasm.on_leave()
	if in_dragon_hoard():
		hoard.on_leave()
	if in_griffin_nest():
		nest.on_leave()
	_return_cell = current_cell
	_return_position = player.global_position
	current_cell = TEST_CELL
	_show_near(current_cell)
	_move_player(test_room.room.position + Vector3(0, 0, RoomBuilder.ROOM_D / 2.0 - 2.3))
	player.rotation.y = 0.0
	room_entered.emit(current_cell)


func _move_player(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO


# --- Shots and explosions ---------------------------------------------------------------

## A player shot (Weapon, split sparks, cluster bombs). `skip`: enemies it must not hit at once.
func spawn_projectile(at: Vector3, direction: Vector3, stats: ShotStats, charge: float, small: bool, skip: Array, bonus: float = 1.0) -> void:
	var projectile := Projectile.new()
	projectile.setup(self, player, stats, direction, charge, small)
	projectile.bonus = bonus
	projectile.ignore(skip)
	effects.add_child(projectile)
	projectile.global_position = at


## Hurts enemies (and the player if `hurts_player`, not with the Schmiedeschürze) within
## `radius`, breaks rocks.
func explode(at: Vector3, radius: float, damage: float, hurts_player: bool, cause: String = "bomb") -> void:
	Fx.explosion(effects, at, radius)
	AudioManager.play_sound("explosion", randf_range(0.85, 1.05))
	for enemy: Enemy in enemies.duplicate():
		var offset: Vector3 = enemy.global_position - at
		offset.y = 0.0
		if offset.length() - enemy.radius < radius:
			enemy.take_damage(damage, offset.normalized() * 4.0, false)
	# Hidden walls of secret rooms nearby are blown open.
	for door: Door in doors:
		if door.hidden and layout.get_type(door.cells[0]) != FloorLayout.SPECIAL and layout.get_type(door.cells[1]) != FloorLayout.SPECIAL:
			if Vector2(door.global_position.x - at.x, door.global_position.z - at.z).length() < radius + SECRET_BLAST_REACH:
				door.reveal()
				run.count("secret_rooms")
				message.emit("Ein geheimer Raum!")
	var room: DungeonRoom = rooms.get(RoomBuilder.cell_at(at))
	if room:
		for rock: Rock in room.rocks.duplicate():
			if Vector2(rock.global_position.x - at.x, rock.global_position.z - at.z).length() < radius + 0.3:
				_break_rock(room, rock)
		for prop: BreakableProp in room.breakables.duplicate():
			if Vector2(prop.global_position.x - at.x, prop.global_position.z - at.z).length() < radius + 0.3:
				break_prop(prop)
		for chest: Chest in room.chests:
			if chest.opened or Vector2(chest.global_position.x - at.x, chest.global_position.z - at.z).length() >= radius + Chest.RADIUS * 0.5:
				continue
			if chest.bomb_effect() == "none":
				chest.show_bounce()
			else:
				chests.open_chest(room, chest, "bomb")
	if hurts_player and run.stats.has("blast_heal"):
		var near: Vector3 = player.global_position - at
		near.y = 0.0
		if near.length() < radius:
			run.heal(1)
	elif hurts_player and not run.stats.has("blast_proof"):
		var to_player: Vector3 = player.global_position - at
		to_player.y = 0.0
		if to_player.length() < radius * 0.8:
			player.take_hit(2, cause)


## A fireball (or the fire swing) hits an ice rock: it melts a bit, after its last hit it is gone.
func melt_rock(rock: Rock) -> void:
	if not is_instance_valid(rock) or rock.is_queued_for_deletion():
		return
	var at: Vector3 = rock.global_position
	Fx.puff(effects, at + Vector3(0, 1.0, 0), "spark", 0.6)
	var room: DungeonRoom = rooms.get(RoomBuilder.cell_at(at))
	if rock.melt() and room:
		AudioManager.play_sound_at("ice_melt", at, effects)
		_break_rock(room, rock)
	else:
		AudioManager.play_sound_at("ice_hit", at, effects, randf_range(0.9, 1.1))


## How well the player's feet grip at `at`: Glatteis in the room (hazard "slide") makes it less;
## flying players never slide. 1 = normal floor.
func floor_grip(at: Vector3) -> float:
	if not rooms.has(current_cell) or player.flying():
		return 1.0
	for hazard: Hazard in (rooms[current_cell] as DungeonRoom).hazards:
		if hazard.slides() and hazard.covers(at, 0.0):
			return hazard.grip()
	return 1.0


func _break_rock(room: DungeonRoom, rock: Rock) -> void:
	room.remove_rock(rock)
	run.count("rocks")
	Fx.puff(effects, rock.global_position + Vector3(0, 0.5, 0), "spark", 1.0)
	rock.queue_free()


## A crate, barrel … breaks (shot, sword swing or bomb): pieces fly apart, and with the chance in
## floors.json props "break" coins fall out. Coins count against the room's drop budget
## (loot.json room_budget), so crates never give more than the room allows.
func break_prop(prop: BreakableProp) -> void:
	if not is_instance_valid(prop) or prop.is_queued_for_deletion():
		return
	var at: Vector3 = prop.global_position
	var room: DungeonRoom = rooms.get(RoomBuilder.cell_at(at))
	if room:
		room.breakables.erase(prop)
	Fx.shards(effects, at, prop.sprite.texture, prop.sprite.pixel_size * float(prop.sprite.texture.get_height()))
	AudioManager.play_sound_at(prop.sound, at, effects, randf_range(0.9, 1.1))
	prop.queue_free()
	if room == null or run.is_dead() or room_drops_left(room) <= 0:
		return
	var rules: Dictionary = (Content.floors_extra("props") as Dictionary).get("break", {})
	var luck_bonus: float = float(Content.get_file("loot").get("luck_bonus", 0.03)) * run.stats.luck
	if _rng.randf() >= float(rules.get("coin_chance", 0.0)) + luck_bonus:
		return
	var range_of: Array = rules.get("coins", [1, 1])
	var spot: Vector3 = at.move_toward(room.global_position, 0.6)
	if drop_loot(room, spot, Bag.GOLD, _rng.randi_range(int(range_of[0]), int(range_of[-1])), false) != null:
		room.drops_left -= 1

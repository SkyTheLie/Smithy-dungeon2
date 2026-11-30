class_name DungeonExtraRooms
extends RefCounted
## The extra rooms of a floor (FloorLayout.add_extras), split off from Dungeon so that file stays
## readable. Dungeon makes one of these (Dungeon.extra_rooms):
##   - secret room behind a wall a bomb blows open: a secret item, pickups, maybe a key;
##   - sacrifice room: the Opferstein (a whole heart for a reward, floors.json "sacrifice");
##   - the special room behind the boss: after the boss it may open as Glutpakt (items for heart
##     containers) or Schrein (a free item), see RunState.roll_special_room.

## Standing this close (metres) to the Opferstein counts as standing on it.
const SACRIFICE_STEP: float = 0.7

var dungeon: Dungeon
## Sacrifice room: the stone, how often it was used on this floor, and "step off first".
var _sacrifice_stone: Node3D = null
var _sacrifices: int = 0
var _on_stone: bool = false


func _init(the_dungeon: Dungeon) -> void:
	dungeon = the_dungeon


## Secret room: a secret item (or, if none is left, a normal one), some pickups and maybe a key.
func build_secret_room(room: DungeonRoom) -> void:
	var run: RunState = dungeon.run
	var rng: RandomNumberGenerator = dungeon.random()
	room.cleared = true
	if run.pick_item("secret", rng).is_empty():
		dungeon.add_item_pedestal(room, Vector3.ZERO, "item", 0)
	else:
		# pick_item marked one as seen; give it back and let the pedestal pick it.
		run.seen_items.pop_back()
		dungeon.add_item_pedestal(room, Vector3.ZERO, "secret", 0)
	for i in 3:
		dungeon.drop_pickup(room, room.position + Vector3(-2.0 + i * 2.0, 0, 2.0), dungeon.roll_drop())
	# Sometimes a key lies there too (data/loot.json secret_room keys; luck helps).
	var luck_bonus: float = float(Content.get_file("loot").get("luck_bonus", 0.03)) * run.stats.luck
	var key_index: int = 0
	for entry: Array in (Content.get_file("loot").get("secret_room", {}) as Dictionary).get("keys", []):
		if entry.size() < 2 or rng.randf() >= float(entry[1]) + luck_bonus:
			continue
		dungeon.drop_loot(room, room.position + Vector3(-1.0 + key_index * 2.0, 0, -2.0), String(entry[0]), 1, false)
		key_index += 1


## Sacrifice room: the Opferstein in the middle.
func build_sacrifice_room(room: DungeonRoom) -> void:
	room.cleared = true
	var stone := Node3D.new()
	stone.name = "Opferstein"
	RoomBuilder.box(stone, Vector3(1.2, 0.15, 1.2), Vector3(0, 0.075, 0), RoomBuilder.color_material(Color(0.45, 0.08, 0.06), 0.8), 0)
	for i in 4:
		var spike := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.12
		cone.height = 0.5
		spike.mesh = cone
		spike.material_override = RoomBuilder.color_material(Color(0.75, 0.72, 0.7))
		spike.position = Vector3(-0.3 + (i % 2) * 0.6, 0.4, -0.3 + floori(i / 2.0) * 0.6)
		stone.add_child(spike)
	var label := Label3D.new()
	label.text = Language.translate("Opferstein: ein Herz für eine Gabe")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.pixel_size = 0.01
	label.font_size = 32
	label.outline_size = 8
	label.modulate = Color(1, 0.5, 0.4)
	label.position.y = 1.6
	stone.add_child(label)
	room.add_child(stone)
	_sacrifice_stone = stone


## Every physics frame: standing on the Opferstein gives a whole heart for the reward of this step
## (floors.json "sacrifice"). Step off before it works again. Never kills.
func check_sacrifice() -> void:
	if _sacrifice_stone == null or dungeon.current_cell != RoomBuilder.cell_at(_sacrifice_stone.global_position):
		return
	var run: RunState = dungeon.run
	var player: Player = dungeon.player
	var offset: Vector3 = player.global_position - _sacrifice_stone.global_position
	offset.y = 0.0
	if offset.length() > SACRIFICE_STEP:
		_on_stone = false
		return
	if _on_stone:
		return
	_on_stone = true
	if run.health + run.blue <= 2:
		dungeon.message.emit("Du hast nicht genug Leben")
		return
	run.take_damage(2)
	run.count("sacrifices")
	player.invulnerable = Player.INVULNERABLE_TIME
	AudioManager.play_sound("player_hurt")
	var rewards: Array = (Content.floors_extra("sacrifice") as Dictionary).get("rewards", [])
	if rewards.is_empty():
		return
	var entry: Array = rewards[mini(_sacrifices, rewards.size() - 1)]
	_sacrifices += 1
	if dungeon.random().randf() >= float(entry[1]):
		dungeon.message.emit("Nichts geschieht")
		return
	var room: DungeonRoom = dungeon.rooms[dungeon.current_cell]
	var at: Vector3 = _sacrifice_stone.global_position + Vector3(0, 0, 1.6)
	match String(entry[0]):
		"blue_heart":
			run.add_blue_hearts(1)
		"item":
			dungeon.add_item_pedestal(room, Vector3(0, 0, -2.5), "item", 0)
		_:
			# A loot id (loot.json) falls out as loot, else a pickup (heart, bomb, key).
			if not Content.material(String(entry[0])).is_empty():
				dungeon.drop_loot(room, at, String(entry[0]), 1, false)
			else:
				dungeon.drop_pickup(room, at, String(entry[0]))
	dungeon.message.emit("Der Stein nimmt dein Opfer an")


## After the boss: maybe the room behind it opens as Glutpakt or Schrein.
func open_special_room() -> void:
	var cell: Vector2i = dungeon.layout.cell_of(FloorLayout.SPECIAL)
	if cell == Vector2i(-1, -1):
		return
	var rng: RandomNumberGenerator = dungeon.random()
	var kind: String = dungeon.run.roll_special_room(rng)
	if kind.is_empty():
		return
	var room: DungeonRoom = dungeon.rooms[cell]
	room.cleared = true
	var settings: Dictionary = Content.floors_extra("special")
	var glow := OmniLight3D.new()
	glow.omni_range = 9.0
	glow.light_energy = 1.4
	glow.position.y = 2.4
	room.add_child(glow)
	if kind == "pact":
		glow.light_color = Color(1.0, 0.25, 0.15)
		var count: int = int(settings.get("pact_items", 2))
		var costs: Array = settings.get("pact_hearts", [1, 2])
		for i in count:
			var pedestal: Pedestal = dungeon.add_item_pedestal(room, Vector3((i - (count - 1) / 2.0) * 2.4, 0, 0), "pact", 0)
			if pedestal:
				pedestal.set_heart_price(int(costs[rng.randi_range(0, costs.size() - 1)]))
		dungeon.message.emit("Ein Glutpakt hat sich geöffnet")
	else:
		glow.light_color = Color(0.7, 0.85, 1.0)
		dungeon.add_item_pedestal(room, Vector3.ZERO, "shrine", 0)
		dungeon.run.add_blue_hearts(1)
		dungeon.message.emit("Ein Schrein hat sich geöffnet")
	for door: Door in dungeon.doors_of(cell):
		door.reveal()

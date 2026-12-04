class_name DungeonExtraRooms
extends RefCounted
## The extra rooms of a floor (FloorLayout.add_extras), split off from Dungeon so that file stays
## readable. Dungeon makes one of these (Dungeon.extra_rooms):
##   - secret room behind a wall a bomb blows open: a secret item, pickups, maybe a key;
##   - sacrifice room: the Blutaltar (BloodAltar, floors.json "sacrifice"): with F the player cuts
##     himself (a whole heart) or gives loot; both add favour, a secret threshold gives a reward;
##   - the special room behind the boss: after the boss it may open as Glutpakt (items for heart
##     containers) or Schrein (a free item), see RunState.roll_special_room.

var dungeon: Dungeon
## Sacrifice room: the Blutaltar, its favour, the secret threshold (rolled from floors.json
## "sacrifice" threshold [min, max], times the dungeon's altar_scale) and how many rewards it gave.
var altar: BloodAltar = null
var favour: float = 0.0
## The two parts of the favour: blood fills the bowl, loot fills the basket before the altar.
var blood_favour: float = 0.0
var gift_favour: float = 0.0
var threshold: float = 0.0
var altar_rewards: int = 0
## The altar's own random numbers (thresholds, rewards), so the rest of the floor stays the same.
var _altar_rng := RandomNumberGenerator.new()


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


## Sacrifice room: the Blutaltar in the middle (a little back, so there is room before it).
func build_sacrifice_room(room: DungeonRoom) -> void:
	room.cleared = true
	altar = BloodAltar.new()
	altar.name = "Blutaltar"
	altar.position = Vector3(0, 0, -1.0)
	room.add_child(altar)
	favour = 0.0
	blood_favour = 0.0
	gift_favour = 0.0
	altar_rewards = 0
	_altar_rng.seed = hash([dungeon.run.seed_value, dungeon.floor_index, "blood_altar"])
	_roll_threshold()


## The rules of the altar (floors.json "sacrifice").
func _altar_rules() -> Dictionary:
	return Content.floors_extra("sacrifice")


## How much everything is worth at this altar: the dungeon's altar_scale (dungeons.json). Hearts
## and thresholds grow with it, loot keeps its gold value, so deeper loot counts as much.
func _altar_scale() -> float:
	return float(Content.dungeon().get("altar_scale", 1.0))


## The next secret threshold: a random number in "threshold" [min, max] (times altar_scale).
func _roll_threshold() -> void:
	var span: Array = _altar_rules().get("threshold", [50, 50])
	threshold = maxf(1.0, _altar_rng.randf_range(float(span[0]), float(span[1])) * _altar_scale())
	_show_fill()


## The bowl shows the blood, the basket the loot, the light the whole favour (each as a part of
## the secret threshold).
func _show_fill() -> void:
	if altar:
		altar.set_fill(blood_favour / threshold, gift_favour / threshold, favour / threshold)


## The player stands close enough to talk to the altar (F).
func near_altar() -> bool:
	if altar == null or not is_instance_valid(altar) or dungeon.player == null or dungeon.run.is_dead():
		return false
	if dungeon.current_cell != RoomBuilder.cell_at(altar.global_position):
		return false
	var offset: Vector3 = (dungeon.player.global_position - altar.global_position) * Vector3(1, 0, 1)
	return offset.length() <= float(_altar_rules().get("talk_distance", 2.6))


## Favour a heart gives at this altar.
func heart_favour() -> float:
	return float(_altar_rules().get("heart_favour", 30.0)) * _altar_scale()


## Favour bag place `index` would give (0 = the altar does not take it: gold, quest stones, gear,
## relics, potions, worthless things).
func loot_favour(index: int) -> float:
	var place: Dictionary = dungeon.run.bag.get_place(index)
	if place.is_empty() or Bag.is_piece(place) or String(place["id"]) == Bag.GOLD or Quests.is_stone(String(place["id"])):
		return 0.0
	var value: int = maxi(0, int(Content.material(String(place["id"])).get("value", 0)))
	return value * int(place["count"]) * float(_altar_rules().get("loot_favour", 1.0))


## The knife: a whole heart of blood (red or blue; never kills). false = not enough life.
func offer_blood() -> bool:
	var run: RunState = dungeon.run
	if not near_altar():
		return false
	if run.health + run.blue <= 2:
		AudioManager.play_sound("denied")
		dungeon.message.emit("Du hast nicht genug Leben")
		return false
	run.take_damage(2)
	run.count("sacrifices")
	dungeon.player.invulnerable = Player.INVULNERABLE_TIME
	AudioManager.play_sound("swing", 1.3)
	AudioManager.play_sound("player_hurt")
	_take(heart_favour(), true)
	return true


## Gives bag place `index` (the whole stack) to the altar. Returns its favour (0 = not taken).
func offer_loot(index: int) -> float:
	if not near_altar():
		return 0.0
	var gain: float = loot_favour(index)
	if gain <= 0.0:
		AudioManager.play_sound("denied")
		return 0.0
	dungeon.run.bag.take(index)
	AudioManager.play_sound("altar_glow", 0.9)
	_take(gain, false)
	return gain


## Favour in (`blood`: from the knife, else loot). The bowl fills only with blood, the basket only
## with loot. When the whole favour reaches the secret threshold the altar takes the offering:
## bowl and basket are empty, the favour starts again at 0, a reward tier is rolled and a new
## threshold (_roll_threshold).
func _take(gain: float, blood: bool) -> void:
	favour += gain
	if blood:
		blood_favour += gain
	else:
		gift_favour += gain
	altar.flare()
	if favour < threshold:
		_show_fill()
		dungeon.message.emit("Der Altar nimmt dein Opfer an")
		return
	favour = 0.0
	blood_favour = 0.0
	gift_favour = 0.0
	altar.clear(dungeon.effects)
	_give_reward()
	altar_rewards += 1
	_roll_threshold()
	dungeon.message.emit("Der Altar ist zufrieden")


## Which reward tier the altar gives: "tiers" [[tier, weight]] (small 60, medium 30, large 10).
func roll_tier() -> String:
	return Content.pick_weighted(_altar_rules().get("tiers", [["small", 1]]), _altar_rng)


## The threshold was reached: a tier is rolled (roll_tier, or `tier` given), then one entry of its
## table "rewards"[tier] by weight. An entry may give several things joined with "+". Each thing:
## item (an item on a pedestal before the altar), item:<pool> (from that pool, e.g. secret; the
## normal pool if it is empty), blue_heart, a loot id (falls out as loot), else a pickup (heart,
## bomb, key). The bigger the tier, the bigger the show.
func _give_reward(tier: String = "") -> String:
	if tier.is_empty():
		tier = roll_tier()
	var table: Array = (_altar_rules().get("rewards", {}) as Dictionary).get(tier, [])
	if table.is_empty():
		return tier
	var room: DungeonRoom = dungeon.rooms[dungeon.current_cell]
	var at: Vector3 = altar.global_position + Vector3(0, 0, 1.4)
	altar.burst(dungeon.effects, tier)
	AudioManager.play_sound("altar_wake" if tier != "small" else "altar_glow", 1.0 if tier != "large" else 0.8)
	var drop: int = 0
	for what: String in Content.pick_weighted(table, _altar_rng).split("+"):
		if what == "blue_heart":
			dungeon.run.add_blue_hearts(1)
		elif what == "item" or what.begins_with("item:"):
			var pool_name: String = what.get_slice(":", 1) if what.contains(":") else "item"
			if pool_name != "item" and dungeon.run.pick_item(pool_name, _altar_rng).is_empty():
				pool_name = "item"
			elif pool_name != "item":
				# pick_item marked it as seen; give it back and let the pedestal pick it.
				dungeon.run.seen_items.pop_back()
			dungeon.add_item_pedestal(room, altar.position + Vector3(0, 0, 2.6), pool_name, 0)
		elif not Content.material(what).is_empty():
			dungeon.drop_loot(room, at + Vector3(drop * 0.5, 0, 0), what, 1, false)
			drop += 1
		else:
			dungeon.drop_pickup(room, at + Vector3(drop * 0.5, 0, 0), what)
			drop += 1
	return tier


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

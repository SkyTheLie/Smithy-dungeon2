class_name Pickup
extends Node3D
## Something lying on the floor: a heart or loot for the bag ("loot": bombs and keys are loot too,
## data/loot.json materials, setup_loot; also gold the player dropped from the bag). There are no
## coins in the dungeon. Walking over it picks it up (a heart only if the player is hurt, loot
## only if there is room in the bag). Pops out of the floor when it appears.
## Loot the player dropped from the bag (Tab) waits until the player walked away once, so it is
## not picked up again at once.

## Walked over loot while the bag is full (once per approach).
signal bag_full
## A note was picked up (SecretNotes): the run scene opens it to read.
signal note_taken(id: String)

const KINDS: Dictionary[String, String] = {
	"heart": "res://assets/sprites/items/arena_heart.png",
	"bomb": "res://assets/sprites/items/bomb.png",
	"key": "res://assets/sprites/items/smithy_key.png",
	"note": "res://assets/ui/kit/icon_notes.png",
}
const LOOT: String = "loot"
const NOTE: String = "note"
const PICK_DISTANCE: float = 0.8
## Dropped loot can be taken again after the player was this far away.
const LEAVE_DISTANCE: float = 1.6
const HEIGHT: float = 0.55
const LOOT_HEIGHT: float = 0.45
## Two pickups closer than this (metres) slowly slide apart, at most this fast (m/s).
const SPREAD_DISTANCE: float = 0.6
const SPREAD_SPEED: float = 1.2
## Pickups slide off the hole down (Trapdoor) until they are this far from its middle.
const HOLE_CLEAR: float = 1.4
## They do not slide into rocks, chests or crates closer than this to their middle.
const BLOCK_DISTANCE: float = 0.85

var kind: String = "heart"
## Only for "loot": which material and how many.
var material_id: String = ""
var amount: int = 1
## Only for "note": which one (data/notes.json).
var note_id: String = ""
var run: RunState
var player: Node3D

var _sprite: Sprite3D
var _time: float = 0.0
var _ready_to_take: float = 0.4
var _must_leave: bool = false
var _warned: bool = false
## Left by the bag filter (PickupFilter): faded, not pulled, not taken.
var _filtered: bool = false
## The filter is asked only this close to the player (metres), not for loot far away.
const FILTER_RANGE: float = 5.0
## Quest stones (loot.json quest_sound) and notes (notes.json sound) on the floor sound every few
## seconds; < 0 = silent.
var _hum_left: float = -1.0
var _hum_every: float = 0.0
var _hum_sound: String = ""
## Where it may slide to when it lies on another pickup or on the hole (set by Dungeon; an
## empty Rect2 = it stays where it is, e.g. over the chasm of the Räderkluft).
var spread_rect: Rect2 = Rect2()


static func icon(kind_name: String) -> Texture2D:
	return load(KINDS.get(kind_name, KINDS["heart"])) as Texture2D


## The picture it shows (for the map); null before it is in the scene.
func map_icon() -> Texture2D:
	return _sprite.texture if _sprite else null


func setup(kind_name: String, run_state: RunState, the_player: Node3D) -> void:
	kind = kind_name
	run = run_state
	player = the_player


## Loot for the bag. `dropped` = the player dropped it (wait until they walked away).
func setup_loot(id: String, count: int, run_state: RunState, the_player: Node3D, dropped: bool = false) -> void:
	setup(LOOT, run_state, the_player)
	material_id = id
	amount = maxi(1, count)
	_must_leave = dropped


## A note to read (SecretNotes).
func setup_note(id: String, run_state: RunState, the_player: Node3D) -> void:
	setup(NOTE, run_state, the_player)
	note_id = id


func _ready() -> void:
	Fx.smooth(self)
	var texture: Texture2D = icon(kind)
	var height: float = HEIGHT
	if kind == LOOT:
		texture = load(String(Content.material(material_id).get("icon", KINDS["heart"]))) as Texture2D
		height = LOOT_HEIGHT
	_sprite = Fx.billboard(texture, height)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(_sprite)
	_sprite.position.y = 1.0
	var pop := create_tween()
	pop.tween_property(_sprite, "position:y", height / 2.0 + 0.05, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	_time = randf() * TAU
	if kind == LOOT and Quests.is_stone(material_id):
		var hum: Dictionary = Content.get_file("loot").get("quest_sound", {})
		_hum_sound = String(hum.get("sound", ""))
		_hum_every = float(hum.get("every", 0.0))
		if not _hum_sound.is_empty() and _hum_every > 0.0:
			_hum_left = float(hum.get("first", _hum_every))
	elif kind == NOTE:
		_hum_sound = String(SecretNotes.rules().get("sound", ""))
		_hum_every = float(SecretNotes.rules().get("sound_every", 3.0))
		_hum_left = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	_ready_to_take -= delta
	_spread(delta)
	_hum(delta)
	if player == null or run == null or run.is_dead():
		return
	var offset: Vector3 = player.global_position - global_position
	offset.y = 0.0
	if offset.length() > LEAVE_DISTANCE:
		_must_leave = false
		_warned = false
	if _must_leave or _ready_to_take > 0.0:
		return
	# The bag filter (Tab, Filter): loot the player does not want stays where it lies.
	if kind == LOOT and offset.length() < FILTER_RANGE:
		_set_filtered(not PickupFilter.wants(run, material_id))
		if _filtered:
			return
	# Magnet: pickups fly to the player (not loot that does not fit anyway).
	if run.stats.has("magnet") and not _warned:
		var effects: Dictionary = Content.player().get("effects", {})
		if offset.length() < float(effects.get("magnet_range", 4.0)):
			global_position += offset.normalized() * minf(offset.length(), float(effects.get("magnet_speed", 7.0)) * delta)
	elif kind == LOOT and not _warned:
		# Loot close by flies the last bit to the player by itself (player.json feel loot_pull).
		var feel: Dictionary = HitFeel.rules()
		if offset.length() < float(feel.get("loot_pull", 1.6)):
			global_position += offset.normalized() * minf(offset.length(), float(feel.get("loot_pull_speed", 4.0)) * delta)
	if offset.length() < PICK_DISTANCE and _take():
		Fx.puff(get_parent() as Node3D, global_position + Vector3(0, 0.3, 0), "spark", 0.3)
		queue_free()


## Filtered loot is faded (the player sees it is left on purpose).
func _set_filtered(on: bool) -> void:
	if on == _filtered:
		return
	_filtered = on
	if _sprite:
		_sprite.modulate = Color(1, 1, 1, 0.4) if on else Color.WHITE


## A quest stone on the floor: every few seconds its sound, from where it lies (3D), so the
## player hears where it is. Picked up it is gone (queue_free), so it is silent then.
func _hum(delta: float) -> void:
	if _hum_left < 0.0:
		return
	_hum_left -= delta
	if _hum_left > 0.0:
		return
	_hum_left = _hum_every
	AudioManager.play_sound_at(_hum_sound, global_position + Vector3(0, 0.3, 0), get_parent() as Node3D)


## Lying on another pickup or on the hole down: slides a little away (if it can: not out of
## spread_rect, not into rocks, chests or crates of its room).
func _spread(delta: float) -> void:
	var room := get_parent() as DungeonRoom
	if room == null or not spread_rect.has_area():
		return
	var push := Vector3.ZERO
	for other: Variant in room.loot:
		if other == self or not is_instance_valid(other) or not other is Pickup:
			continue
		var away: Vector3 = (global_position - (other as Pickup).global_position) * Vector3(1, 0, 1)
		var distance: float = away.length()
		if distance >= SPREAD_DISTANCE:
			continue
		if distance < 0.01:
			# Exactly on top of each other: each goes its own way (by its id, so the two differ).
			var angle: float = float(get_instance_id() % 6283) / 1000.0
			away = Vector3(cos(angle), 0.0, sin(angle))
		push += away.normalized() * (SPREAD_DISTANCE - distance)
	if room.trapdoor != null and is_instance_valid(room.trapdoor):
		var off_hole: Vector3 = (global_position - room.trapdoor.global_position) * Vector3(1, 0, 1)
		if off_hole.length() < HOLE_CLEAR:
			var out: Vector3 = off_hole.normalized() if off_hole.length() > 0.01 else Vector3.RIGHT
			push += out * (HOLE_CLEAR - off_hole.length()) * 2.0
	if push.length() < 0.001:
		return
	var target: Vector3 = global_position + push.normalized() * minf(push.length(), SPREAD_SPEED * delta)
	if not spread_rect.has_point(Vector2(target.x, target.z)) or _blocked_at(room, target):
		return
	global_position = target


## true if a rock, chest or crate of `room` stands at `at` (world).
func _blocked_at(room: DungeonRoom, at: Vector3) -> bool:
	for rock: Rock in room.rocks:
		if is_instance_valid(rock) and ((rock.global_position - at) * Vector3(1, 0, 1)).length() < BLOCK_DISTANCE:
			return true
	for chest: Chest in room.chests:
		if is_instance_valid(chest) and ((chest.global_position - at) * Vector3(1, 0, 1)).length() < BLOCK_DISTANCE:
			return true
	for prop: BreakableProp in room.breakables:
		if is_instance_valid(prop) and ((prop.global_position - at) * Vector3(1, 0, 1)).length() < BLOCK_DISTANCE:
			return true
	return false


## Gives the thing to the player; false if it cannot be taken (full life, full bag).
func _take() -> bool:
	match kind:
		"heart":
			if not run.heal(run.heart_value()):
				return false
		NOTE:
			if SecretNotes.find(note_id):
				run.notes_found += 1
			AudioManager.play_sound("note_rustle")
			note_taken.emit(note_id)
			return true
		LOOT:
			var left: int = run.add_coins(amount) if material_id == Bag.GOLD else run.bag.add(material_id, amount)
			if left < amount:
				run.loot_picked.emit(material_id, amount - left)
				run.note("loot", material_id, amount - left)
				run.note_loot(material_id)
			if left > 0:
				if left < amount:
					AudioManager.play_sound("pickup")
				amount = left
				if not _warned:
					_warned = true
					bag_full.emit()
				return false
			if material_id == Bag.GOLD:
				# Coins one after another: each one a little higher.
				AudioManager.play_sound("coin", HitFeel.coin_pitch())
				return true
	AudioManager.play_sound("pickup")
	return true

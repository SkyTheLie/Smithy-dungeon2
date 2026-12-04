class_name AdminBossPage
extends VBoxContainer
## Admin menu, page "Bosse": every boss (data/enemies.json "ai": "boss") as a slot with its
## picture, like in the lexicon. A click fights it: the run travels to the dungeon and floor the
## boss belongs to (home_of) and lands right in its room: the boss room of that floor, or the end
## hall of the dungeon (Boss-Altar, Räderkluft, Drachenhort) for its end boss. Dungeon.admin_boss
## carries the wish over the scene change. On top: [Letzter] [Selber] [Nächster] go through the
## bosses in their order (and fight the one picked).
## Grouped by dungeon: first its end boss (gold frame, "ENDBOSS"), then the bosses of its boss
## rooms (floor by floor); bosses that no floor lists come last ("Ohne festen Ort").
## A tool for the developers: German only, not translated (like the rest of AdminMenu).

signal chosen

const SLOT_SIZE := Vector2(34, 34)
const END_COLOR := Color(1.0, 0.8, 0.25)
const LIST_HEIGHT: float = 170.0

## The boss fought last (kept over the travel: the admin menu is built new on every floor).
static var current: String = ""

var dungeon: Dungeon
var _label: Label


func setup(the_dungeon: Dungeon) -> void:
	dungeon = the_dungeon
	name = "Bosse"
	var row := HBoxContainer.new()
	add_child(row)
	_add_button(row, "◀ Letzter", func() -> void: fight(step(-1)))
	_add_button(row, "Selber", func() -> void: fight(step(0)))
	_add_button(row, "Nächster ▶", func() -> void: fight(step(1)))
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 10)
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.clip_text = true
	row.add_child(_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var groups := VBoxContainer.new()
	groups.name = "Slots"
	groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(groups)
	for group: Dictionary in groups_of_bosses():
		_add_group(groups, group)
	refresh()


## The bosses grouped by dungeon: [{"dungeon": id ("" = no home), "end": [ids], "rooms": [ids]}],
## dungeons in the order of data/dungeons.json, floor bosses by floor.
static func groups_of_bosses() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var by_dungeon: Dictionary = {}
	for dungeon_id: String in Content.dungeons():
		var group: Dictionary = {"dungeon": dungeon_id, "end": [], "rooms": []}
		by_dungeon[dungeon_id] = group
		groups.append(group)
	var homeless: Dictionary = {"dungeon": "", "end": [], "rooms": []}
	var floor_of: Dictionary = {}
	for id: String in boss_ids():
		var home: Dictionary = home_of(id)
		if home.is_empty() or not by_dungeon.has(String(home["dungeon"])):
			(homeless["rooms"] as Array).append(id)
			continue
		var group: Dictionary = by_dungeon[String(home["dungeon"])]
		if String(home["place"]) == "end":
			(group["end"] as Array).append(id)
		else:
			(group["rooms"] as Array).append(id)
			floor_of[id] = int(home["floor"])
	for group: Dictionary in groups:
		(group["rooms"] as Array).sort_custom(func(a: String, b: String) -> bool: return int(floor_of[a]) < int(floor_of[b]))
	if not (homeless["rooms"] as Array).is_empty():
		groups.append(homeless)
	var result: Array[Dictionary] = []
	for group: Dictionary in groups:
		if not (group["end"] as Array).is_empty() or not (group["rooms"] as Array).is_empty():
			result.append(group)
	return result


## One dungeon: its name as a heading, then "ENDBOSS" + slot, then "Boss-Räume" + slots.
func _add_group(parent: Control, group: Dictionary) -> void:
	var dungeon_id: String = String(group["dungeon"])
	var heading := Label.new()
	heading.add_theme_color_override("font_color", Color(1, 0.75, 0.4))
	heading.text = "%s (%s)" % [String(Content.dungeon(dungeon_id).get("name", dungeon_id)), dungeon_id] if not dungeon_id.is_empty() else "Ohne festen Ort"
	parent.add_child(heading)
	var row := HFlowContainer.new()
	parent.add_child(row)
	if not (group["end"] as Array).is_empty():
		row.add_child(_tag("ENDBOSS", END_COLOR))
		for id: String in group["end"]:
			row.add_child(_slot(id, true))
	if not (group["rooms"] as Array).is_empty():
		row.add_child(_tag("Boss-Räume" if not dungeon_id.is_empty() else "Boss-Raum hier", Color(0.75, 0.75, 0.8)))
		for id: String in group["rooms"]:
			row.add_child(_slot(id, false))


func _tag(text: String, color: Color) -> Label:
	var tag := Label.new()
	tag.text = text
	tag.add_theme_font_size_override("font_size", 9)
	tag.add_theme_color_override("font_color", color)
	tag.custom_minimum_size.y = SLOT_SIZE.y
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return tag


func refresh() -> void:
	var id: String = _start_id()
	_label.text = "Jetzt: %s" % _describe(id) if not id.is_empty() else ""


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _slot(id: String, end_boss: bool) -> Button:
	var slot := Button.new()
	slot.name = "Boss_" + id
	if end_boss:
		# Gold frame: the end boss of the dungeon.
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color(0.25, 0.18, 0.05)
		frame.border_color = END_COLOR
		frame.set_border_width_all(2)
		slot.add_theme_stylebox_override("normal", frame)
	slot.custom_minimum_size = SLOT_SIZE
	slot.focus_mode = Control.FOCUS_NONE
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.icon = Content.enemy_icon(id)
	slot.tooltip_text = _describe(id)
	slot.pressed.connect(fight.bind(id))
	return slot


## "Rattenkönig (rat_king) · Keller, Ebene 2 · Boss-Raum"
func _describe(id: String) -> String:
	var home: Dictionary = home_of(id)
	var where: String = "kein fester Ort (Boss-Raum hier)"
	if not home.is_empty():
		var dungeon_name: String = String(Content.dungeon(String(home["dungeon"])).get("name", home["dungeon"]))
		where = "%s, Ebene %d · %s" % [dungeon_name, int(home["floor"]) + 1, "ENDBOSS, End-Halle" if String(home["place"]) == "end" else "Boss-Raum"]
	return "%s (%s) · %s" % [String(Content.enemy(id).get("name", id)), id, where]


## All bosses in the order of data/enemies.json.
static func boss_ids() -> Array[String]:
	var ids: Array[String] = []
	var enemies: Dictionary = Content.enemies()
	for id: String in enemies:
		if String((enemies[id] as Dictionary).get("ai", "")) == "boss":
			ids.append(id)
	return ids


## Where boss `id` is met: {"dungeon", "floor" (index), "place": "end" (end hall of the dungeon)
## or "room" (boss room of the floor)}; {} if no floor lists it. The end boss of a dungeon waits
## on its last floor; otherwise the first floor (of the first dungeon) that has it.
static func home_of(id: String) -> Dictionary:
	for dungeon_id: String in Content.dungeons():
		if Content.end_boss(dungeon_id) == id:
			return {"dungeon": dungeon_id, "floor": maxi(0, Content.floors(dungeon_id).size() - 1), "place": "end"}
	for dungeon_id: String in Content.dungeons():
		var count: int = Content.floors(dungeon_id).size()
		for index in count:
			var bosses: Array = Content.floor_data(index, dungeon_id).get("bosses", [])
			# On the last floor the end boss is in the end hall, the others in the boss room.
			if bosses.has(id):
				return {"dungeon": dungeon_id, "floor": index, "place": "room"}
	return {}


## The boss `offset` places after the current one (0 = the same; wraps around).
func step(offset: int) -> String:
	var ids: Array[String] = boss_ids()
	if ids.is_empty():
		return ""
	var index: int = ids.find(_start_id())
	if index < 0:
		return ids[0] if offset >= 0 else ids[-1]
	return ids[posmod(index + offset, ids.size())]


## The boss to start from: the one fought last, else the boss of this floor.
func _start_id() -> String:
	if not current.is_empty():
		return current
	if dungeon != null:
		return dungeon.end_boss_id if dungeon.in_end_hall() and not dungeon.end_boss_id.is_empty() else dungeon.boss_id
	return ""


## Fights boss `id`: travels to its home and goes straight into its room (Dungeon.admin_boss).
## A boss without a home is fought in the boss room of this floor.
func fight(id: String) -> void:
	if id.is_empty() or Content.enemy(id).is_empty():
		return
	current = id
	var home: Dictionary = home_of(id)
	if home.is_empty():
		home = {"dungeon": Content.dungeon_id(), "floor": dungeon.floor_index if dungeon else 0, "place": "room"}
	Dungeon.admin_boss = {"boss": id, "place": String(home["place"])}
	chosen.emit()
	Game.travel(String(home["dungeon"]), int(home["floor"]))

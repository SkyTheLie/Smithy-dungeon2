class_name AdminBossPage
extends VBoxContainer
## Admin menu, page "Bosse": every boss (data/enemies.json "ai": "boss") as a slot with its
## picture, like in the lexicon. A click fights it: the run travels to the dungeon and floor the
## boss belongs to (home_of) and lands right in its room: the boss room of that floor, or the end
## hall of the dungeon (Boss-Altar, Räderkluft, Drachenhort) for its end boss. Dungeon.admin_boss
## carries the wish over the scene change. On top: [Letzter] [Selber] [Nächster] go through the
## bosses in their order (and fight the one picked).
## A tool for the developers: German only, not translated (like the rest of AdminMenu).

signal chosen

const SLOT_SIZE := Vector2(34, 34)
const COLUMNS: int = 10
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
	var grid := GridContainer.new()
	grid.name = "Slots"
	grid.columns = COLUMNS
	scroll.add_child(grid)
	for id: String in boss_ids():
		grid.add_child(_slot(id))
	refresh()


func refresh() -> void:
	var id: String = _start_id()
	_label.text = "Jetzt: %s" % _describe(id) if not id.is_empty() else ""


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _slot(id: String) -> Button:
	var slot := Button.new()
	slot.name = "Boss_" + id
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
		where = "%s, Ebene %d · %s" % [dungeon_name, int(home["floor"]) + 1, "End-Halle" if String(home["place"]) == "end" else "Boss-Raum"]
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

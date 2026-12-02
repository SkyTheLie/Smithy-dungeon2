class_name LexiconWindow
extends PanelContainer
## Lexikon (main menu), two tabs (like the lexicon of Smithy):
##   Items: every item as a small picture. Items picked up at least once in some run (Progress)
##     show their picture, name, effect and the synergies they are part of (once all partners of
##     that synergy were found too). Others are dark: "???" and, if still locked, what unlocks
##     them. Grouped by relic tier (data/relics.json): Stufe 1 … 10, then the items that are no relic.
##   Gegner: every enemy, grouped by the dungeon where it first comes (Content.dungeon_enemies).
##     Beaten at least once (Progress.meet_enemy): picture, name, life, damage, speed, boss, its
##     loot (loot.json) and where it lives; before that a black silhouette and "???".
## The achievements have their own window (AchievementsWindow).
## Egon's dungeon board opens it at one enemy (point_at_enemy) when you click its picture.
## Hover or click a picture to read it.

signal closed

const SLOT_SIZE := Vector2(30, 30)
const HIDDEN_COLOR := Color(0.05, 0.03, 0.05, 0.9)
const LOCKED_COLOR := Color(0.25, 0.05, 0.05, 0.9)
## Shake of a slot that is pointed at but not known yet (point_at_enemy): time and angle.
const SHAKE_TIME: float = 0.4
const SHAKE_ANGLE: float = 0.3
const ICON_STATES: Array[String] = ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]

@onready var _grid: GridContainer = %Grid
@onready var _count: Label = %Count
@onready var _icon: TextureRect = %DetailIcon
@onready var _name: Label = %DetailName
@onready var _desc: Label = %DetailDesc
@onready var _extra: Label = %DetailExtra

var _first_id: String = ""
## Sections (title + grid per relic tier / per dungeon), built in code in place of the scene's Grid.
var _sections: VBoxContainer
## 0 = Items, 1 = Gegner.
var _tab: int = 0
var _tab_buttons: Array[Button] = []


func _ready() -> void:
	%Close.pressed.connect(close)
	var title := get_node_or_null("VBox/Title") as Label
	if title:
		title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	var scroll: Node = _grid.get_parent()
	scroll.remove_child(_grid)
	_sections = VBoxContainer.new()
	_sections.add_theme_constant_override("separation", 4)
	scroll.add_child(_sections)
	# Tabs under the count: Items, Gegner.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	_count.get_parent().add_child(tabs)
	_count.get_parent().move_child(tabs, _count.get_index() + 1)
	var group := ButtonGroup.new()
	var tab_names: Array[String] = [Language.translate("Items"), Language.translate("Gegner")]
	for i in tab_names.size():
		var tab := Button.new()
		tab.name = "Tab%d" % i
		tab.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tab.text = tab_names[i]
		tab.toggle_mode = true
		tab.button_group = group
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(show_tab.bind(i))
		tabs.add_child(tab)
		_tab_buttons.append(tab)


## Opens on tab `tab` (0 Items, 1 Gegner; -1 = the one shown last).
func open(tab: int = -1) -> void:
	show()
	show_tab(_tab if tab < 0 else tab)


## Opens the Gegner tab at enemy `id` (like Smithy's lexicon links): its page on the right, its
## slot scrolled into view and framed; a not yet beaten one shakes ("???").
func point_at_enemy(id: String) -> void:
	open(1)
	_show_enemy(id)
	var slot := _sections.find_child("Enemy_" + id, true, false) as Button
	if slot == null:
		return
	slot.add_theme_stylebox_override("normal", UiStyle.slot_padded(true))
	if not Progress.has_met(id):
		_shake(slot)
	# The new grid has no place yet in this frame: scroll once it is laid out.
	await get_tree().process_frame
	if is_instance_valid(slot) and visible:
		(_sections.get_parent() as ScrollContainer).ensure_control_visible(slot)


## Shake of a slot: "not beaten yet". It wiggles (rotation: the grid only sets position and size)
## and the frame flashes red for a moment.
func _shake(slot: Control) -> void:
	slot.pivot_offset = SLOT_SIZE / 2.0
	slot.modulate = Color(1.0, 0.55, 0.5)
	var tween := slot.create_tween()
	var step: float = SHAKE_TIME / 6.0
	for angle: float in [SHAKE_ANGLE, -SHAKE_ANGLE, SHAKE_ANGLE * 0.66, -SHAKE_ANGLE * 0.66, SHAKE_ANGLE * 0.33, 0.0]:
		tween.tween_property(slot, "rotation", angle, step)
	slot.create_tween().tween_property(slot, "modulate", Color.WHITE, SHAKE_TIME)


## 0 = Items, 1 = Gegner.
func show_tab(index: int) -> void:
	_tab = clampi(index, 0, 1)
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == _tab)
	if _tab == 0:
		_build()
		_show_item(_first_id)
	else:
		_build_enemies()
		_show_enemy(_first_id)


func close() -> void:
	hide()
	closed.emit()


## One slot per item: grouped by relic tier (R1 … R4), then "Kein Relikt"; in each group in the
## order of data/items.json.
func _build() -> void:
	for child: Node in _sections.get_children():
		child.queue_free()
	var found: int = 0
	_first_id = ""
	var groups: Dictionary = {}
	var total: int = 0
	for id: String in Content.items():
		# Admin-only items (AK-47) are not part of the game's collection.
		if Content.is_admin_only(id):
			continue
		total += 1
		var tier: int = ShopGoods.relic_tier(id)
		if not groups.has(tier):
			groups[tier] = []
		(groups[tier] as Array).append(id)
		if Progress.is_discovered(id):
			found += 1
	var order: Array = groups.keys().filter(func(tier: int) -> bool: return tier > 0)
	order.sort()
	if groups.has(0):
		order.append(0)
	for tier: int in order:
		_sections.add_child(_section_title(tier))
		var grid := GridContainer.new()
		grid.columns = _grid.columns
		grid.add_theme_constant_override("h_separation", _grid.get_theme_constant("h_separation"))
		grid.add_theme_constant_override("v_separation", _grid.get_theme_constant("v_separation"))
		_sections.add_child(grid)
		for id: String in groups[tier]:
			if _first_id.is_empty():
				_first_id = id
			grid.add_child(_slot(id))
	_count.text = Language.translate("Entdeckt: %d / %d") % [found, total]


## "R2 · Relikt · Hält noch 3 Dungeons" in the colour of the tier ("Kein Relikt" for tier 0).
func _section_title(tier: int) -> Label:
	var title := Label.new()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_size_override("font_size", 11)
	if tier <= 0:
		title.text = Language.translate("Kein Relikt")
		title.add_theme_color_override("font_color", Color(0.7, 0.65, 0.6))
		return title
	var data: Dictionary = (Content.relics().get("tiers", {}) as Dictionary).get(str(tier), {})
	var runs: int = int(data.get("dungeons", 0))
	var hold: String = Language.translate("Hält für immer") if runs <= 0 else Language.translate("Hält noch %d Dungeons") % runs
	title.text = "%s · %s · %s" % [Language.translate("Stufe %d") % tier, Language.translate("Relikt"), hold]
	title.add_theme_color_override("font_color", Rarity.color(int(data.get("rarity", tier))))
	return title


## A picture in the grid: the slot of the UI kit (gold edge under the mouse).
static func _slot_look(slot: Button) -> void:
	slot.add_theme_stylebox_override("normal", UiStyle.slot_padded())
	slot.add_theme_stylebox_override("pressed", UiStyle.slot_padded(true))
	slot.add_theme_stylebox_override("hover", UiStyle.slot_padded(true))
	slot.add_theme_stylebox_override("hover_pressed", UiStyle.slot_padded(true))


func _slot(id: String) -> Button:
	var known: bool = Progress.is_discovered(id)
	var slot := Button.new()
	_slot_look(slot)
	slot.custom_minimum_size = SLOT_SIZE
	slot.focus_mode = Control.FOCUS_NONE
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.icon = load(String(Content.item(id).get("icon", ""))) as Texture2D
	if not known:
		var tint: Color = HIDDEN_COLOR if Progress.is_unlocked(id) else LOCKED_COLOR
		for state: String in ICON_STATES:
			slot.add_theme_color_override(state, tint)
	slot.mouse_entered.connect(_show_item.bind(id))
	slot.pressed.connect(_show_item.bind(id))
	return slot


func _show_item(id: String) -> void:
	var data: Dictionary = Content.item(id)
	if data.is_empty():
		return
	_icon.texture = load(String(data.get("icon", ""))) as Texture2D
	if Progress.is_discovered(id):
		_icon.modulate = Color.WHITE
		_name.text = Language.translate(String(data.get("name", id)))
		_desc.text = (Language.translate(String(data.get("desc", ""))) + "\n" + ShotStats.status_text(id)).strip_edges()
		var tier: int = ShopGoods.relic_tier(id)
		var relic: String = "%s %s" % [Language.translate("Stufe %d") % tier, Language.translate("Relikt")] if tier > 0 else ""
		_extra.text = (category_text(String(data.get("category", ""))) + "\n" + relic + "\n" + _synergy_text(id)).strip_edges()
		return
	var open_to_find: bool = Progress.is_unlocked(id)
	_icon.modulate = HIDDEN_COLOR if open_to_find else LOCKED_COLOR
	_name.text = "???"
	if open_to_find:
		_desc.text = Language.translate("Noch nicht entdeckt")
		_extra.text = ""
	else:
		_desc.text = Language.translate("Gesperrt")
		_extra.text = unlock_text(data.get("unlock", {}))


## Offensiv / Defensiv / Utility (data "category").
static func category_text(category: String) -> String:
	match category:
		"offensiv":
			return Language.translate("Offensiv")
		"defensiv":
			return Language.translate("Defensiv")
		"utility":
			return Language.translate("Utility")
	return ""


## "Synergien: A, B" for known synergies with this item ("" if none).
func _synergy_text(id: String) -> String:
	var names: Array[String] = []
	var all: Dictionary = Content.synergies()
	for synergy_id: String in all:
		var takes_part: bool = false
		var all_known: bool = true
		for group: Array in all[synergy_id].get("requires", []):
			takes_part = takes_part or group.has(id)
			var any_known: bool = false
			for other: Variant in group:
				any_known = any_known or Progress.is_discovered(String(other))
			all_known = all_known and any_known
		if takes_part and all_known:
			names.append(Language.translate(String(all[synergy_id].get("name", synergy_id))))
	if names.is_empty():
		return ""
	return Language.translate("Synergien: %s") % ", ".join(names)


# --- Gegner ---------------------------------------------------------------------------

## One section per dungeon (its name; "???" while it is locked and none of its enemies is known),
## with the enemies that come there first.
func _build_enemies() -> void:
	for child: Node in _sections.get_children():
		child.queue_free()
	_first_id = ""
	var shown: Array[String] = []
	for dungeon_id: String in Content.dungeons():
		var ids: Array[String] = []
		for id: String in Content.dungeon_enemies(dungeon_id):
			if not shown.has(id):
				ids.append(id)
				shown.append(id)
		if ids.is_empty():
			continue
		var title := Label.new()
		title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		title.add_theme_font_size_override("font_size", 11)
		title.add_theme_color_override("font_color", Color(1, 0.86, 0.55))
		var known_any: bool = ids.any(func(id: String) -> bool: return Progress.has_met(id))
		var named: bool = MetaState.is_dungeon_open(dungeon_id) or known_any
		title.text = Language.translate(String(Content.dungeon(dungeon_id).get("name", dungeon_id))) if named else "???"
		_sections.add_child(title)
		var grid := GridContainer.new()
		grid.columns = _grid.columns
		grid.add_theme_constant_override("h_separation", _grid.get_theme_constant("h_separation"))
		grid.add_theme_constant_override("v_separation", _grid.get_theme_constant("v_separation"))
		_sections.add_child(grid)
		for id: String in ids:
			if _first_id.is_empty():
				_first_id = id
			grid.add_child(_enemy_slot(id))
	var met: int = shown.filter(func(id: String) -> bool: return Progress.has_met(id)).size()
	_count.text = Language.translate("Besiegt: %d / %d") % [met, shown.size()]


func _enemy_slot(id: String) -> Button:
	var slot := Button.new()
	_slot_look(slot)
	slot.name = "Enemy_" + id
	slot.custom_minimum_size = SLOT_SIZE
	slot.focus_mode = Control.FOCUS_NONE
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.icon = Content.enemy_icon(id)
	if not Progress.has_met(id):
		for state: String in ICON_STATES:
			slot.add_theme_color_override(state, HIDDEN_COLOR)
	slot.mouse_entered.connect(_show_enemy.bind(id))
	slot.pressed.connect(_show_enemy.bind(id))
	return slot


func _show_enemy(id: String) -> void:
	var data: Dictionary = Content.enemy(id)
	if data.is_empty():
		return
	_icon.texture = Content.enemy_icon(id)
	if not Progress.has_met(id):
		_icon.modulate = HIDDEN_COLOR
		_name.text = "???"
		_desc.text = Language.translate("Noch nicht besiegt")
		_extra.text = ""
		return
	_icon.modulate = Color.WHITE
	_name.text = Language.translate(String(data.get("name", id)))
	var lines: Array[String] = []
	if String(data.get("ai", "")) == "boss":
		lines.append(Language.translate("Boss"))
	lines.append(Language.translate("Grund-Leben: %d · Schaden: %d") % [int(data.get("hp", 0)), int(data.get("damage", 0))])
	lines.append(Language.translate("Tempo: %s") % PauseMenu.format_number(float(data.get("speed", 0.0))))
	lines.append_array(enemy_hp_lines(id))
	_desc.text = "\n".join(lines)
	_extra.text = (enemy_loot_text(id) + "\n" + enemy_home_text(id)).strip_edges()


## The life it really has, one line per dungeon where it comes: "Leben in Wispernde Wiese:
## 5.4–8.4" (one number when it is the same on every floor; Content.enemy_hp_range).
static func enemy_hp_lines(id: String) -> Array[String]:
	var lines: Array[String] = []
	for dungeon_id: String in Content.dungeons():
		var hp: Vector2 = Content.enemy_hp_range(id, dungeon_id)
		if hp == Vector2.ZERO:
			continue
		var low: String = PauseMenu.format_number(hp.x)
		var high: String = PauseMenu.format_number(hp.y)
		var span: String = low if low == high else "%s–%s" % [low, high]
		var dungeon_name: String = Language.translate(String(Content.dungeon(dungeon_id).get("name", dungeon_id)))
		lines.append(Language.translate("Leben in %s: %s") % [dungeon_name, span])
	return lines


## "Beute: Rattenfell (100 %), Rubin (50 %)" ("" without loot).
static func enemy_loot_text(id: String) -> String:
	var parts: Array[String] = []
	for entry: Variant in Content.enemy_loot(id):
		if not entry is Dictionary:
			continue
		var loot_data: Dictionary = Content.material(String((entry as Dictionary).get("id", "")))
		if loot_data.is_empty():
			continue
		parts.append("%s (%d %%)" % [Language.translate(String(loot_data.get("name", ""))), roundi(float((entry as Dictionary).get("chance", 0.0)) * 100.0)])
	return Language.translate("Beute: %s") % ", ".join(parts) if not parts.is_empty() else ""


## "Fundort: Dungeon der Glut, Moor der Irrlichter".
static func enemy_home_text(id: String) -> String:
	var homes: Array[String] = []
	for dungeon_id: String in Content.dungeons():
		if Content.dungeon_enemies(dungeon_id).has(id):
			homes.append(Language.translate(String(Content.dungeon(dungeon_id).get("name", dungeon_id))))
	return Language.translate("Fundort: %s") % ", ".join(homes) if not homes.is_empty() else ""


## Text of a "count" unlock (Progress.COUNT_KEYS), translated: once (`many` false) or with %d.
static func count_text(key: String, many: bool) -> String:
	match key:
		"deaths":
			return Language.translate("Stirb %d-mal") if many else Language.translate("Stirb einmal")
		"deaths_trap":
			return Language.translate("Stirb %d-mal durch Fallen") if many else Language.translate("Stirb durch eine Falle")
		"deaths_bomb":
			return Language.translate("Stirb %d-mal an eigenen Bomben") if many else Language.translate("Stirb an einer eigenen Bombe")
		"secret_rooms":
			return Language.translate("Finde %d geheime Räume") if many else Language.translate("Finde einen geheimen Raum")
		"sacrifices":
			return Language.translate("Opfere %d Herzen am Opferstein") if many else Language.translate("Opfere ein Herz am Opferstein")
		"bombs_used":
			return Language.translate("Zünde %d Bomben") if many else Language.translate("Zünde eine Bombe")
		"chests":
			return Language.translate("Öffne %d Kisten") if many else Language.translate("Öffne eine Kiste")
		"potions":
			return Language.translate("Trinke %d Tränke") if many else Language.translate("Trinke einen Trank")
		"rerolls":
			return Language.translate("Ziehe %d-mal Egons Hebel") if many else Language.translate("Ziehe Egons Hebel")
		"egon_buys":
			return Language.translate("Kaufe %d Dinge bei Egon") if many else Language.translate("Kaufe etwas bei Egon")
		"rare_buys":
			return Language.translate("Kaufe %d seltene Dinge bei Egon") if many else Language.translate("Kaufe etwas Seltenes bei Egon")
		"trades":
			return Language.translate("Tausche %d-mal bei Egon") if many else Language.translate("Tausche bei Egon")
		"undead":
			return Language.translate("Erledige %d liegende Untote") if many else Language.translate("Erledige einen liegenden Untoten")
		"pacts":
			return Language.translate("Nimm %d Glutpakte") if many else Language.translate("Nimm einen Glutpakt")
		"floors":
			return Language.translate("Steige %d Ebenen hinab") if many else Language.translate("Steige eine Ebene hinab")
		"boss_kills":
			return Language.translate("Besiege %d Bosse") if many else Language.translate("Besiege einen Boss")
		"shop_buys":
			return Language.translate("Kaufe %d Dinge im Dungeon") if many else Language.translate("Kaufe etwas im Dungeon")
		"rocks":
			return Language.translate("Zerstöre %d Steine") if many else Language.translate("Zerstöre einen Stein")
	return ""


## What unlocks an item (or reaches an achievement), with the progress so far (translated).
static func unlock_text(unlock: Dictionary) -> String:
	var count: int = int(unlock.get("count", 1))
	match String(unlock.get("type", "")):
		"achievement":
			var achievement: String = String(Content.achievement(String(unlock.get("id", ""))).get("name", ""))
			return Language.translate("Erfolg: %s") % Language.translate(achievement)
		"met":
			return Language.translate("Besiege %d verschiedene Gegner") % count + "  (%d / %d)" % [mini(Progress.met_enemies().size(), count), count]
		"dungeon_enemies":
			var hunt: Array[int] = Progress.dungeon_hunt(String(unlock.get("id", "")))
			var where: String = String(Content.dungeon(String(unlock.get("id", ""))).get("name", "")) if not String(unlock.get("id", "")).is_empty() else ""
			var text: String = Language.translate("Besiege jeden Gegner aus allen Dungeons") if where.is_empty() else Language.translate("Besiege jeden Gegner: %s") % Language.translate(where)
			return text + "  (%d / %d)" % [hunt[0], hunt[1]]
		"achievements":
			return Language.translate("Erreiche %d Erfolge") % count + "  (%d / %d)" % [mini(Progress.achievements().size(), count), count]
		"all_achievements":
			return Language.translate("Erreiche alle anderen Erfolge")
		"boss":
			var boss: String = String(Content.enemy(String(unlock.get("id", ""))).get("name", ""))
			return Language.translate("Besiege: %s") % Language.translate(boss)
		"wins":
			if count == 1:
				return Language.translate("Gewinne einen Run")
			return Language.translate("Gewinne %d Runs") % count
		"kills":
			return Language.translate("Besiege %d Gegner (%d / %d)") % [count, mini(Progress.kills(), count), count]
		"discovered":
			return Language.translate("Entdecke %d Items (%d / %d)") % [count, mini(Progress.discovered().size(), count), count]
		"fast_win":
			return Language.translate("Gewinne in unter %d Minuten") % count
		"kill":
			var enemy: String = Language.translate(String(Content.enemy(String(unlock.get("id", ""))).get("name", "")))
			if count == 1:
				return Language.translate("Besiege: %s") % enemy
			var done: int = mini(Progress.enemy_kills(String(unlock.get("id", ""))), count)
			return Language.translate("Besiege %s %d-mal") % [enemy, count] + "  (%d / %d)" % [done, count]
		"count":
			var what: String = String(unlock.get("key", ""))
			if count_text(what, false).is_empty():
				return ""
			if count == 1:
				return count_text(what, false)
			return count_text(what, true) % count + "  (%d / %d)" % [mini(Progress.count(what), count), count]
		"best":
			var key: String = String(unlock.get("key", ""))
			var text: String = ""
			if key.begins_with("loot:"):
				var loot: String = Language.translate(String(Content.material(key.substr(5)).get("name", "")))
				return Language.translate("Habe %d × %s gleichzeitig dabei") % [count, loot] + "  (%d / %d)" % [mini(Progress.best(key), count), count]
			match key:
				"hearts":
					text = Language.translate("Habe %d Herz-Container gleichzeitig")
				"coins":
					text = Language.translate("Habe %d Münzen gleichzeitig")
				"blue":
					text = Language.translate("Habe %d blaue Herzen gleichzeitig")
				"clean_floors":
					text = Language.translate("Schaffe %d Ebenen nacheinander ohne Treffer")
				"pacts":
					text = Language.translate("Nimm %d Glutpakte in einem Run")
				"floor":
					text = Language.translate("Erreiche Ebene %d")
				"kills_run":
					text = Language.translate("Besiege %d Gegner in einem Run")
				_:
					return ""
			return text % count + "  (%d / %d)" % [mini(Progress.best(key), count), count]
	return ""

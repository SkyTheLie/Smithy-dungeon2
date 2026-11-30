class_name AchievementsWindow
extends Control
## The achievements page (button Erfolge in the main menu and in Egon's shop).
## Left: the groups of data/achievements.json ("Alle" first), each with "reached / all" and a thin
## bar, below a filter (Alle / Offen / Erreicht). Right: one card per achievement, in the colour
## of its tier (Kupfer … Platin): trophy, name, text, progress bar ("37 / 100") and on the right
## what it unlocks (an item, a relic or a hero; achievements_rewards). Reached ones glow in their
## tier colour, the others are grey. The header shows the total.
## Everything is built in code (no scene); the cards are rebuilt when the group or filter changes.

signal closed

const PANEL_SIZE := Vector2(612, 340)
const SIDEBAR_WIDTH: float = 124.0
const REWARD_WIDTH: float = 112.0
const TROPHY_SIZE := Vector2(30, 30)
const GOLD := Color(1.0, 0.86, 0.55)
const GREY := Color(0.55, 0.53, 0.55)
const DIM_TEXT := Color(0.72, 0.68, 0.64)
const CARD_BG := Color(0.12, 0.1, 0.12)
const CARD_BG_HOVER := Color(0.17, 0.14, 0.16)
const LOCKED_TROPHY := Color(0.32, 0.3, 0.33, 0.9)
const ALL: String = "_all"
## Filter: every achievement, only the open ones, only the reached ones.
enum Filter { ALL, OPEN, DONE }

var _group: String = ALL
var _filter: Filter = Filter.ALL
var _total_label: Label
var _total_bar: ProgressBar
var _group_buttons: Dictionary[String, Button] = {}
var _filter_buttons: Array[Button] = []
var _list: VBoxContainer
var _scroll: ScrollContainer
var _empty: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = PANEL_SIZE
	panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.065, 0.08, 0.98), GOLD, 2, 8))
	center.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	panel.add_child(page)
	page.add_child(_header())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	page.add_child(body)
	body.add_child(_sidebar())
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _box(Color(0.05, 0.04, 0.05), Color(0.3, 0.24, 0.2), 1, 3))
	body.add_child(right)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	_scroll.add_child(_list)
	_empty = _label("", 11, DIM_TEXT)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visible = false


## Opens the page (on the group shown last) with the newest state.
func open() -> void:
	Progress.check_achievements()
	visible = true
	refresh()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Every count and the cards of the chosen group and filter, new.
func refresh() -> void:
	var all: Dictionary = Content.achievements()
	var reached: int = _reached_in(all.keys())
	_total_label.text = "%d / %d" % [reached, all.size()]
	_total_bar.max_value = maxi(1, all.size())
	_total_bar.value = reached
	for group: String in _group_buttons:
		var ids: Array = all.keys() if group == ALL else _ids_of(group)
		var button: Button = _group_buttons[group]
		(button.get_node("Count") as Label).text = "%d/%d" % [_reached_in(ids), ids.size()]
		var bar := button.get_node("Bar") as ProgressBar
		bar.max_value = maxi(1, ids.size())
		bar.value = _reached_in(ids)
		button.set_pressed_no_signal(group == _group)
	for i in _filter_buttons.size():
		_filter_buttons[i].set_pressed_no_signal(i == int(_filter))
	_build_cards()


func _show_group(group: String) -> void:
	_group = group
	refresh()
	_scroll.scroll_vertical = 0


func _set_filter(filter: Filter) -> void:
	_filter = filter
	refresh()
	_scroll.scroll_vertical = 0


# --- Header and sidebar ------------------------------------------------------------------

func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var trophy := TextureRect.new()
	trophy.texture = load(Content.achievement_icon("", 5)) as Texture2D
	trophy.custom_minimum_size = Vector2(22, 22)
	trophy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trophy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trophy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(trophy)
	var title := _label(Language.translate("Erfolge"), 22, GOLD)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	row.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var total := VBoxContainer.new()
	total.add_theme_constant_override("separation", 1)
	total.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(total)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	total.add_child(line)
	line.add_child(_label(Language.translate("Erreicht"), 10, DIM_TEXT))
	_total_label = _label("", 12, GOLD)
	_total_label.name = "Total"
	line.add_child(_total_label)
	_total_bar = _bar(GOLD, 5)
	_total_bar.custom_minimum_size = Vector2(140, 5)
	total.add_child(_total_bar)
	var close_button := Button.new()
	close_button.name = "Close"
	close_button.text = "X"
	close_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(20, 20)
	close_button.pressed.connect(close)
	row.add_child(close_button)
	return row


func _sidebar() -> Control:
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	side.add_theme_constant_override("separation", 2)
	var group_buttons := ButtonGroup.new()
	side.add_child(_group_button(ALL, Language.translate("Alle Erfolge"), group_buttons))
	for group: String in Content.achievement_groups():
		if not _ids_of(group).is_empty():
			side.add_child(_group_button(group, Language.translate(String(Content.achievement_groups()[group])), group_buttons))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(spacer)
	side.add_child(_label(Language.translate("Zeigen"), 9, DIM_TEXT))
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 2)
	side.add_child(filters)
	var filter_group := ButtonGroup.new()
	var names: Array[String] = [Language.translate("Alle"), Language.translate("Offen"), Language.translate("Erreicht")]
	for i in names.size():
		var button := Button.new()
		button.name = "Filter%d" % i
		button.text = names[i]
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.button_group = filter_group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(_set_filter.bind(i))
		filters.add_child(button)
		_filter_buttons.append(button)
	return side


## A group in the sidebar: name left, "3/10" right, a thin bar at the bottom.
func _group_button(group: String, text: String, button_group: ButtonGroup) -> Button:
	var button := Button.new()
	button.name = "Group_" + group
	button.toggle_mode = true
	button.button_group = button_group
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(SIDEBAR_WIDTH, 22)
	button.add_theme_stylebox_override("normal", _box(Color(0.13, 0.1, 0.12), Color(0.28, 0.22, 0.2), 1, 0))
	button.add_theme_stylebox_override("hover", _box(Color(0.2, 0.15, 0.15), Color(0.6, 0.45, 0.3), 1, 0))
	button.add_theme_stylebox_override("pressed", _box(Color(0.3, 0.2, 0.12), GOLD, 1, 0))
	button.add_theme_stylebox_override("hover_pressed", _box(Color(0.34, 0.23, 0.14), GOLD, 1, 0))
	button.pressed.connect(_show_group.bind(group))
	var name_label := _label(text, 11, Color(0.95, 0.9, 0.82))
	name_label.position = Vector2(5, 1)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(name_label)
	var count := _label("", 10, GOLD)
	count.name = "Count"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.position = Vector2(SIDEBAR_WIDTH - 45, 2)
	count.size = Vector2(40, 12)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(count)
	var bar := _bar(GOLD, 2)
	bar.name = "Bar"
	bar.position = Vector2(5, 17)
	bar.size = Vector2(SIDEBAR_WIDTH - 10, 2)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(bar)
	_group_buttons[group] = button
	return button


# --- Cards -------------------------------------------------------------------------------

func _build_cards() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		if child != _empty:
			child.queue_free()
	var groups: Array = Content.achievement_groups().keys() if _group == ALL else [_group]
	var shown: int = 0
	for group: String in groups:
		var ids: Array[String] = _sorted(_ids_of(group))
		var cards: Array[String] = []
		for id: String in ids:
			var reached: bool = Progress.has_achievement(id)
			if (_filter == Filter.OPEN and reached) or (_filter == Filter.DONE and not reached):
				continue
			cards.append(id)
		if cards.is_empty():
			continue
		if _group == ALL:
			_list.add_child(_group_title(group, ids))
		for id: String in cards:
			_list.add_child(_card(id))
			shown += 1
	if shown == 0:
		_empty.text = Language.translate("Hier ist noch nichts erreicht.") if _filter == Filter.DONE else Language.translate("Alles erreicht!")
		_list.add_child(_empty)


func _group_title(group: String, ids: Array[String]) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name_label := _label(Language.translate(String(Content.achievement_groups().get(group, group))), 13, GOLD)
	row.add_child(name_label)
	var line := ColorRect.new()
	line.color = Color(GOLD, 0.25)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	row.add_child(_label("%d / %d" % [_reached_in(ids), ids.size()], 10, DIM_TEXT))
	return row


## One achievement: trophy | name, tier, text, progress | what it unlocks.
func _card(id: String) -> Control:
	var data: Dictionary = Content.achievement(id)
	var reached: bool = Progress.has_achievement(id)
	var tier: int = int(data.get("tier", 1))
	var color: Color = Content.achievement_color(tier)
	var card := PanelContainer.new()
	card.name = "Achievement_" + id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var bg: Color = CARD_BG.lerp(color, 0.16) if reached else CARD_BG
	var normal: StyleBoxFlat = _box(bg, color if reached else Color(0.25, 0.22, 0.24), 1, 4)
	normal.border_width_left = 3
	normal.border_color = color if reached else color.darkened(0.55)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = bg.lightened(0.08) if reached else CARD_BG_HOVER
	card.add_theme_stylebox_override("panel", normal)
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", hover))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", normal))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var trophy := TextureRect.new()
	trophy.texture = load(String(data.get("icon", ""))) as Texture2D
	trophy.custom_minimum_size = TROPHY_SIZE
	trophy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trophy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trophy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trophy.modulate = Color.WHITE if reached else LOCKED_TROPHY
	row.add_child(trophy)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 0)
	row.add_child(middle)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	middle.add_child(top)
	top.add_child(_label(Language.translate(String(data.get("name", id))), 12, color.lightened(0.2) if reached else Color(0.88, 0.85, 0.82)))
	var tag := _label(Language.translate(String(Content.achievement_tier(tier).get("name", ""))), 9, color if reached else color.darkened(0.3))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tag)
	var desc := _label(_card_text(id), 10, DIM_TEXT if reached else Color(0.66, 0.63, 0.6))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(150, 0)
	middle.add_child(desc)
	if reached:
		middle.add_child(_label(Language.translate("Erreicht!"), 9, Color(0.55, 0.9, 0.5)))
	else:
		var steps: Array[int] = Progress.achievement_progress(id)
		if steps.size() == 2:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 4)
			var bar := _bar(color, 4)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.max_value = steps[1]
			bar.value = steps[0]
			line.add_child(bar)
			line.add_child(_label("%d / %d" % [steps[0], steps[1]], 9, DIM_TEXT))
			middle.add_child(line)
	row.add_child(_reward(id, reached, color))
	return card


## The text under the name: a normal achievement says what to do; an item/hero achievement says
## what unlocks it (Lexikon unlock_text, without the counter, the bar shows it).
func _card_text(id: String) -> String:
	var data: Dictionary = Content.achievement(id)
	if data.has("item") or data.has("hero"):
		return LexiconWindow.unlock_text(data.get("unlock", {})).split("  (")[0]
	return Language.translate(String(data.get("desc", "")))


## Right side of a card: "Schaltet frei" and the item (frame in its relic colour), relic or hero.
func _reward(id: String, reached: bool, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(REWARD_WIDTH, 0)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 1)
	var rewards: Array[String] = Content.achievement_rewards(id)
	if rewards.is_empty():
		return box
	box.add_child(_label(Language.translate("Freigeschaltet") if reached else Language.translate("Schaltet frei"), 9, color if reached else DIM_TEXT))
	for reward: String in rewards:
		var is_hero: bool = Content.item(reward).is_empty()
		var data: Dictionary = Content.character(reward) if is_hero else Content.item(reward)
		var tier: int = ShopGoods.relic_tier(reward) if not is_hero else 10
		var frame_color: Color = Rarity.color(tier) if tier > 0 else Color(0.6, 0.55, 0.5)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.tooltip_text = "%s\n%s" % [Language.translate(String(data.get("name", reward))), Language.translate(String(data.get("desc", "")))]
		box.add_child(line)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", _box(Color(0.04, 0.03, 0.04), frame_color, 1, 1))
		frame.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(frame)
		var icon := TextureRect.new()
		icon.texture = load(String(data.get("icon", ""))) as Texture2D
		icon.custom_minimum_size = Vector2(18, 18)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.modulate = Color.WHITE if reached else Color(0.75, 0.75, 0.75)
		frame.add_child(icon)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(text)
		var name_label := _label(Language.translate(String(data.get("name", reward))), 10, Color(0.95, 0.92, 0.86) if reached else Color(0.8, 0.77, 0.73))
		name_label.custom_minimum_size = Vector2(REWARD_WIDTH - 26, 0)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(name_label)
		var kind: String = Language.translate("Held")
		if not is_hero:
			kind = Language.translate("Relikt Stufe %d") % tier if tier > 0 else Language.translate("Item")
		text.add_child(_label(kind, 8, frame_color))
	return box


# --- Helpers -----------------------------------------------------------------------------

## Ids of group `group` (Content.achievements, in data order).
func _ids_of(group: String) -> Array[String]:
	var ids: Array[String] = []
	var all: Dictionary = Content.achievements()
	for id: String in all:
		if String((all[id] as Dictionary).get("group", "")) == group:
			ids.append(id)
	return ids


## By tier (Kupfer first), the same tier in data order.
func _sorted(ids: Array[String]) -> Array[String]:
	var order: Dictionary = {}
	for i in ids.size():
		order[ids[i]] = i
	var list: Array[String] = ids.duplicate()
	list.sort_custom(func(a: String, b: String) -> bool:
		var tier_a: int = int(Content.achievement(a).get("tier", 1))
		var tier_b: int = int(Content.achievement(b).get("tier", 1))
		return tier_a < tier_b if tier_a != tier_b else int(order[a]) < int(order[b]))
	return list


func _reached_in(ids: Array) -> int:
	var count: int = 0
	for id: Variant in ids:
		if Progress.has_achievement(String(id)):
			count += 1
	return count


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _bar(color: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.02, 0.02, 0.03)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


static func _box(bg: Color, border: Color, width: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(2)
	box.set_content_margin_all(margin)
	return box

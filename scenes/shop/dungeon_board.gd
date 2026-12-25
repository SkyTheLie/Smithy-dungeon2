class_name DungeonBoard
extends PanelContainer
## Egon's dungeon board (the button at the bottom right of the shop), like the dungeon board of the
## adventurers' guild in Smithy: left one tab per region (data/dungeons.json "region"), a click
## opens or closes its dungeon list; right the chosen dungeon (name, level, floors, areas from
## floors.json, description, its enemies as small pictures: the ones beaten already with their
## name, the others as black silhouettes, like the lexicon) and "Betreten". Only dungeons that
## are open (MetaState.is_dungeon_open) are on the board; a line says that winning opens the next.
## A click on an enemy opens the lexicon over the board at that enemy (open_lexicon).
## The board always has the same size (SIZE): the dungeon list and the details scroll when they
## are longer, long names are cut with "…". Built in code.

## "Betreten" for dungeon `id` (the shop then asks for the character).
signal entered(id: String)

const FONT_SIZE: int = 12
const COLOR_TITLE := Color(1, 0.86, 0.55)
const COLOR_HINT := Color(0.62, 0.6, 0.56)
const LIST_WIDTH: float = 140.0
## The fixed size of the board, whatever dungeon is chosen.
const SIZE := Vector2(460, 270)
const LEXICON_SCENE: String = "res://scenes/ui/menus/lexicon_window.tscn"

var _selected: String = ""
## true = Egon sends you off (end of his tour): no "Schließen", Escape does nothing.
var forced: bool = false
var _close_button: Button
var _regions: VBoxContainer
var _name_label: Label
var _facts_label: Label
var _desc_label: Label
## The enemies of the chosen dungeon (Content.dungeon_enemies).
var _enemies: HFlowContainer
var _enemies_title: Label
## Endless dungeon: where to start (1, 6, 11 …).
var _starts: HFlowContainer
var _enter_button: Button
## Egon's readiness warning (show_warning), red above "Betreten"; empty = hidden.
var _warning_label: Label
var _group := ButtonGroup.new()
## The lexicon window, opened by a click on an enemy (open_lexicon); null until then.
var _lexicon: LexiconWindow


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	custom_minimum_size = SIZE
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := _label(Language.translate("Dungeon-Brett"), COLOR_TITLE, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	title.add_theme_constant_override("outline_size", 4)
	header.add_child(title)
	_close_button = _button(Language.translate("Schließen"))
	_close_button.pressed.connect(hide)
	header.add_child(_close_button)
	box.add_child(UiStyle.divider_line())
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 10)
	box.add_child(columns)
	# Left the dungeon list, right the details: both scroll, so the board keeps its size.
	var list_scroll := _scroll()
	list_scroll.custom_minimum_size = Vector2(LIST_WIDTH + 10, 0)
	columns.add_child(list_scroll)
	_regions = VBoxContainer.new()
	_regions.custom_minimum_size = Vector2(LIST_WIDTH, 0)
	_regions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regions.add_theme_constant_override("separation", 2)
	list_scroll.add_child(_regions)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	columns.add_child(right)
	var details_scroll := _scroll()
	details_scroll.name = "DetailsScroll"
	details_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(details_scroll)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 4)
	details_scroll.add_child(details)
	_name_label = _label("", COLOR_TITLE, 16)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(_name_label)
	_facts_label = _label("", COLOR_HINT, FONT_SIZE)
	_facts_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(_facts_label)
	_desc_label = _label("", Color.WHITE, FONT_SIZE)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(_desc_label)
	_starts = HFlowContainer.new()
	_starts.name = "Starts"
	_starts.add_theme_constant_override("h_separation", 4)
	details.add_child(_starts)
	_enemies_title = _label(Language.translate("Gegner:"), COLOR_HINT, 10)
	details.add_child(_enemies_title)
	_enemies = HFlowContainer.new()
	_enemies.name = "Enemies"
	_enemies.add_theme_constant_override("h_separation", 2)
	_enemies.add_theme_constant_override("v_separation", 2)
	details.add_child(_enemies)
	_warning_label = _label("", Color(1, 0.5, 0.4), FONT_SIZE)
	_warning_label.name = "Warning"
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning_label.hide()
	details.add_child(_warning_label)
	_enter_button = _button(Language.translate("Betreten"))
	_enter_button.add_theme_font_size_override("font_size", 16)
	_enter_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_enter_button.pressed.connect(func() -> void:
			if not _selected.is_empty():
				entered.emit(_selected))
	# Under the scrolling details, always at the same place.
	right.add_child(_enter_button)


## Shows the board with every region open and the first dungeon chosen. `must_go` = it cannot
## be closed (Egon sends you off).
func open(must_go: bool = false) -> void:
	forced = must_go
	_close_button.visible = not forced
	show_warning("")
	_build_regions()
	if _selected.is_empty() or not MetaState.is_dungeon_open(_selected):
		var open_ones: Array[String] = open_dungeons()
		_selected = open_ones.back() if not open_ones.is_empty() else ""
	_show_dungeon()
	show()


## Egon's warning before the run (Shop.readiness_warning) stays on the board; "Betreten" becomes
## "Trotzdem betreten", the next click starts. "" = no warning.
func show_warning(text: String) -> void:
	_warning_label.text = text
	_warning_label.visible = not text.is_empty()
	_enter_button.text = Language.translate("Betreten") if text.is_empty() else Language.translate("Trotzdem betreten")


func get_warning() -> String:
	return _warning_label.text


func get_selected() -> String:
	return _selected


## The dungeons on the board: the open ones, in dungeons.json order.
static func open_dungeons() -> Array[String]:
	var list: Array[String] = []
	for id: String in Content.dungeons():
		if MetaState.is_dungeon_open(id):
			list.append(id)
	return list


func _build_regions() -> void:
	for child: Node in _regions.get_children():
		_regions.remove_child(child)
		child.queue_free()
	var lists: Dictionary = {}
	var ids: Array[String] = open_dungeons()
	if MetaState.is_dungeon_open(Content.ENDLESS):
		ids.append(Content.ENDLESS)
	for id: String in ids:
		var data: Dictionary = Content.dungeon(id)
		var region: String = String(data.get("region", ""))
		if not lists.has(region):
			var tab := _button(Language.translate(region))
			tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_fit(tab)
			_regions.add_child(tab)
			var list := VBoxContainer.new()
			list.add_theme_constant_override("separation", 1)
			_regions.add_child(list)
			tab.pressed.connect(func() -> void: list.visible = not list.visible)
			lists[region] = list
		var button := _button(Language.translate(String(data.get("name", id))))
		button.name = "Dungeon_" + id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_fit(button)
		button.toggle_mode = true
		button.button_group = _group
		button.button_pressed = id == _selected
		button.pressed.connect(func() -> void:
				_selected = id
				_show_dungeon())
		# Indented under its tab.
		var row := MarginContainer.new()
		row.add_theme_constant_override("margin_left", 8)
		row.add_child(button)
		(lists[region] as VBoxContainer).add_child(row)
	# More to come: winning the last open dungeon opens the next one.
	if open_dungeons().size() < Content.dungeons().size():
		var more := _label(Language.translate("Bring Egon den Stein vom Endboss (Quests), dann öffnet sich der nächste Dungeon."), COLOR_HINT, 9)
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		more.custom_minimum_size = Vector2(LIST_WIDTH, 0)
		_regions.add_child(more)


func _show_dungeon() -> void:
	var data: Dictionary = Content.dungeon(_selected) if not _selected.is_empty() else {}
	_enter_button.disabled = data.is_empty() or not MetaState.is_dungeon_open(_selected)
	if data.is_empty():
		_name_label.text = ""
		_facts_label.text = ""
		_desc_label.text = Language.translate("Wähle links einen Dungeon.")
		return
	_name_label.text = Language.translate(String(data.get("name", _selected)))
	_facts_label.text = Language.translate("Stufe %d · %d Ebenen") % [int(data.get("level", 1)), Content.floors(_selected).size()] \
			+ "\n" + Language.translate("Gebiete: %s") % ", ".join(_areas())
	var endless: bool = _selected == Content.ENDLESS
	if endless:
		_facts_label.text = (Language.translate("Dein Rekord: Ebene %d") % MetaState.depth_record() if MetaState.depth_record() > 0 else Language.translate("Noch kein Rekord")) \
				+ "\n" + Language.translate("Gebiete: %s") % ", ".join(EndlessDepth.area_names())
	_starts.visible = endless
	_enemies_title.visible = not endless
	_enemies.visible = not endless
	_desc_label.text = Language.translate(String(data.get("desc", "")))
	if not MetaState.is_dungeon_open(_selected):
		_desc_label.text += "\n\n" + lock_text(_selected)
	elif MetaState.has_won(_selected):
		_desc_label.text += "\n\n" + Language.translate("Schon einmal geschafft!")
	# Egon's contract taken for this dungeon.
	var contract: Dictionary = Contracts.active()
	if String(contract.get("dungeon", "")) == _selected:
		_desc_label.text += "\n\n" + Language.translate("Dein Auftrag: %s") % Contracts.text(contract)
	if endless:
		_show_starts()
	else:
		_show_enemies()


## The endless dungeon: the floors a run can start on (EndlessDepth.starts), the chosen one pressed.
func _show_starts() -> void:
	for child: Node in _starts.get_children():
		_starts.remove_child(child)
		child.queue_free()
	_starts.add_child(_label(Language.translate("Einstieg:"), COLOR_HINT, FONT_SIZE))
	var group := ButtonGroup.new()
	for start: int in EndlessDepth.starts():
		var button := _button(str(start))
		button.name = "Start%d" % start
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = start == EndlessDepth.chosen_start()
		button.tooltip_text = Language.translate("Ebene %d") % start
		if EndlessDepth.gifts(start) > 0:
			button.tooltip_text += "\n" + Language.translate("Dazu %d Items geschenkt.") % EndlessDepth.gifts(start)
		button.pressed.connect(func() -> void:
				MetaState.write_value("depth_start", start)
				MetaState.save_game())
		_starts.add_child(button)


## The enemies of the chosen dungeon: known ones with picture and name (tooltip), others black.
## A click opens the lexicon at that enemy (open_lexicon).
func _show_enemies() -> void:
	for child: Node in _enemies.get_children():
		_enemies.remove_child(child)
		child.queue_free()
	for id: String in Content.dungeon_enemies(_selected):
		var icon := TextureButton.new()
		icon.name = "Enemy_" + id
		icon.texture_normal = Content.enemy_icon(id)
		icon.custom_minimum_size = Vector2(20, 20)
		icon.ignore_texture_size = true
		icon.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		icon.focus_mode = Control.FOCUS_NONE
		icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if Progress.has_met(id):
			icon.tooltip_text = Language.translate(String(Content.enemy(id).get("name", id)))
		else:
			icon.modulate = Color(0, 0, 0, 0.85)
			icon.tooltip_text = "???"
		icon.pressed.connect(open_lexicon.bind(id))
		_enemies.add_child(icon)


## The lexicon over the board, at enemy `id` (Gegner tab, its page; "???" while not beaten).
## Made on the first click, next to the board (same CanvasLayer), so it is drawn on top.
func open_lexicon(id: String) -> void:
	if _lexicon == null:
		_lexicon = (load(LEXICON_SCENE) as PackedScene).instantiate() as LexiconWindow
		_lexicon.hide()
		get_parent().add_child(_lexicon)
		# The board closes (Schließen, Betreten): the lexicon over it too.
		visibility_changed.connect(func() -> void:
				if not visible and is_instance_valid(_lexicon):
					_lexicon.hide())
	AudioManager.play_sound("ui_click")
	_lexicon.point_at_enemy(id)


func get_lexicon() -> LexiconWindow:
	return _lexicon


## What opens dungeon `id`: "Gesperrt: erst Egons Quest … erledigen." ("" = open).
static func lock_text(id: String) -> String:
	var unlock: Dictionary = Content.dungeons().get(id, {}).get("unlock", {})
	if MetaState.meets(unlock):
		return ""
	if unlock.has("quest") and not MetaState.quest_done(String(unlock["quest"])):
		var quest: String = Language.translate(String(Quests.data(String(unlock["quest"])).get("name", unlock["quest"])))
		return Language.translate("Gesperrt: erst Egons Quest „%s“ erledigen.") % quest
	if unlock.has("dungeon") and not MetaState.has_won(String(unlock["dungeon"])):
		var before: String = Language.translate(String(Content.dungeon(String(unlock["dungeon"])).get("name", unlock["dungeon"])))
		return Language.translate("Gesperrt: erst %s schaffen.") % before
	return Language.translate("Gesperrt: ab Stufe %d.") % int(unlock.get("level", 0))


## The names of the floors' themes, each once, in order (Rattenkeller, Goblinstollen …).
func _areas() -> Array[String]:
	var names: Array[String] = []
	for i in Content.floors(_selected).size():
		var area: String = Language.translate(String(Content.floor_data(i, _selected).get("name", "")))
		if not area.is_empty() and not names.has(area):
			names.append(area)
	return names


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	# Escape first closes the lexicon over the board, then the board.
	if _lexicon != null and _lexicon.visible:
		get_viewport().set_input_as_handled()
		_lexicon.close()
	elif not forced:
		get_viewport().set_input_as_handled()
		hide()


## A list that scrolls up and down, never sideways, and does not grow the board.
func _scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return scroll


## A button in the list: a long name is cut with "…" (the whole name as tooltip), so the list
## keeps its width.
func _fit(button: Button) -> void:
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size = Vector2(40, 0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = button.text


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	return button


func _label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

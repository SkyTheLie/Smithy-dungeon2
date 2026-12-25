class_name NotesWindow
extends PanelContainer
## The notes found in the dungeons (SecretNotes) to read again, in the shop (icon button "Zettel"):
## one button per dungeon with how many of its notes are found, below them its papers side by side;
## a missing one is a faded sheet with "?". Esc / "Schließen".

const PAPER_SIZE := Vector2(236, 112)

var _tabs: HBoxContainer
var _papers: HBoxContainer
var _dungeon: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme_type_variation = &"HudPanel"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var title := Label.new()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = Language.translate("Zettel")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UiStyle.GOLD)
	title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	title.add_theme_constant_override("outline_size", 4)
	column.add_child(title)
	column.add_child(UiStyle.divider_line())
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 4)
	column.add_child(_tabs)
	_papers = HBoxContainer.new()
	_papers.name = "Papers"
	_papers.alignment = BoxContainer.ALIGNMENT_CENTER
	_papers.add_theme_constant_override("separation", 8)
	column.add_child(_papers)
	var close_button := _button(Language.translate("Schließen"))
	close_button.pressed.connect(hide)
	column.add_child(close_button)


## Opens at the dungeon of the note found last.
func open() -> void:
	var found: Array = MetaState.read_value("notes_found", [])
	if not found.is_empty():
		_dungeon = String(SecretNotes.data(String(found[-1])).get("dungeon", ""))
	SecretNotes.mark_seen()
	refresh()
	show()


func refresh() -> void:
	_clear(_tabs)
	_clear(_papers)
	var group := ButtonGroup.new()
	for dungeon: String in SecretNotes.dungeons():
		var notes: Array[Dictionary] = SecretNotes.of_dungeon(dungeon)
		var count: int = 0
		for note: Dictionary in notes:
			if SecretNotes.is_found(String(note["id"])):
				count += 1
		# A dungeon without any found note stays a secret.
		var tab := _button("%s %d/%d" % [Language.translate(String(Content.dungeon(dungeon).get("name", ""))), count, notes.size()] if count > 0 else "???")
		tab.name = "Tab_" + dungeon
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = dungeon == _dungeon
		tab.disabled = count == 0
		tab.pressed.connect(_show_dungeon.bind(dungeon))
		_tabs.add_child(tab)
	for note: Dictionary in SecretNotes.of_dungeon(_dungeon):
		var id: String = String(note["id"])
		_papers.add_child(NotePaper.create(id if SecretNotes.is_found(id) else "", PAPER_SIZE))


func _show_dungeon(dungeon: String) -> void:
	if dungeon == _dungeon:
		return
	_dungeon = dungeon
	AudioManager.play_sound("note_rustle")
	refresh()


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _button(text: String) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()

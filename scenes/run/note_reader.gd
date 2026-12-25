class_name NoteReader
extends CanvasLayer
## Reading a note just picked up in the dungeon (SecretNotes): the game stops, the paper lies in the
## middle of the dark screen. A click or any key closes it, but only after a short moment, so a
## player who is still shooting does not click it away unread.

signal closed

## Clicks before this many seconds do not count.
const MIN_TIME: float = 0.7
const PAPER_SIZE := Vector2(250, 120)

var _open_time: float = 0.0
var _place: CenterContainer
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.6)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	_place = CenterContainer.new()
	_place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place)
	_hint = Label.new()
	_hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hint.text = Language.translate("Klick: weiter · Im Laden kannst du ihn jederzeit nachlesen.")
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", UiStyle.TEXT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Right under the paper: further down the messages of the HUD shine through.
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = PAPER_SIZE.y / 2.0 + 10.0
	add_child(_hint)


func open(id: String) -> void:
	for child: Node in _place.get_children():
		child.queue_free()
	_place.add_child(NotePaper.create(id, PAPER_SIZE))
	_open_time = 0.0
	_hint.modulate.a = 0.0
	get_tree().paused = true
	show()


func close() -> void:
	if not visible:
		return
	hide()
	get_tree().paused = false
	AudioManager.play_sound("note_rustle", 1.2)
	closed.emit()


func _process(delta: float) -> void:
	if visible:
		_open_time += delta
		_hint.modulate.a = 1.0 if _open_time >= MIN_TIME else 0.0


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
	if pressed and _open_time >= MIN_TIME:
		close()

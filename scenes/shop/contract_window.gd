class_name ContractWindow
extends PanelContainer
## Egon's contracts in the shop (icon button "Aufträge"): today's notes side by side on parchment
## (what to do, in which dungeon, the pay), under each the stake to bet on yourself and what Egon
## pays then. One may be taken; it stands in the line on top and can be given back before the run.
## Esc / "Schließen". The rules are in Contracts.

signal taken(stake: int)
signal given_back

const COLOR_PAPER := Color(0.83, 0.73, 0.54)
const COLOR_PAPER_EDGE := Color(0.45, 0.32, 0.18)
const COLOR_INK := Color(0.2, 0.12, 0.06)
const COLOR_INK_SOFT := Color(0.42, 0.28, 0.14)
const COLOR_WIN := Color(0.12, 0.38, 0.1)
const COLOR_ACTIVE := Color(1.0, 0.86, 0.35)
const NOTE_SIZE := Vector2(178, 172)

var _notes: HBoxContainer
var _running: Label
var _back_button: Button
## The stake chosen on each note (gold).
var _stake: Dictionary[int, int] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme_type_variation = &"HudPanel"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var title := _label(Language.translate("Aufträge"), 18, UiStyle.GOLD)
	title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	title.add_theme_constant_override("outline_size", 4)
	column.add_child(title)
	column.add_child(UiStyle.divider_line())
	# The line of the contract taken, or how it works.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	_running = _label("", 11, UiStyle.TEXT)
	_running.name = "Running"
	_running.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_running.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_running.custom_minimum_size = Vector2(300, 24)
	_running.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_running)
	_back_button = _button(Language.translate("Zurückgeben"))
	_back_button.name = "GiveBack"
	_back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back_button.pressed.connect(_on_give_back)
	top.add_child(_back_button)
	_notes = HBoxContainer.new()
	_notes.name = "Notes"
	_notes.add_theme_constant_override("separation", 8)
	column.add_child(_notes)
	var close_button := _button(Language.translate("Schließen"))
	close_button.pressed.connect(hide)
	column.add_child(close_button)


func open() -> void:
	_stake.clear()
	refresh()
	show()


func refresh() -> void:
	var running: Dictionary = Contracts.active()
	_back_button.visible = not running.is_empty()
	if running.is_empty():
		_running.text = Language.translate("Einen Zettel darfst du annehmen. Er gilt für den nächsten Run in diesem Dungeon.")
		_running.add_theme_color_override("font_color", UiStyle.DIM)
	else:
		var stake: int = int(running.get("stake", 0))
		_running.text = "%s: %s (%s) %s" % [Contracts.title(running), Contracts.text(running), Contracts.dungeon_name(running),
				Language.translate("Lohn: %d Gold") % Contracts.payout(running, stake)]
		_running.add_theme_color_override("font_color", COLOR_ACTIVE)
	for child: Node in _notes.get_children():
		_notes.remove_child(child)
		child.queue_free()
	var today: Array[Dictionary] = Contracts.today()
	for i in today.size():
		_notes.add_child(_note(i, today[i], not running.is_empty()))


## One note of paper: name, dungeon, task, stake, pay, "Annehmen".
func _note(index: int, note: Dictionary, busy: bool) -> Control:
	var gone: bool = bool(note.get("gone", false))
	var paper := PanelContainer.new()
	paper.name = "Note_%d" % index
	paper.custom_minimum_size = NOTE_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_PAPER
	style.border_color = COLOR_PAPER_EDGE
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_content_margin_all(7)
	paper.add_theme_stylebox_override("panel", style)
	# While one runs the others fade; that one stays bright.
	paper.modulate = Color(1, 1, 1, 0.45) if busy and not gone else Color.WHITE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	paper.add_child(column)
	var title := _ink(Contracts.title(note), COLOR_INK, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var place := _ink(Contracts.dungeon_name(note), COLOR_INK_SOFT)
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(place)
	var task := _ink(Contracts.text(note), COLOR_INK)
	task.name = "Task"
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task.custom_minimum_size = Vector2(NOTE_SIZE.x - 16, 0)
	task.size_flags_vertical = Control.SIZE_EXPAND_FILL
	task.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	task.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(task)
	# The stake: nothing, or gold from the box.
	var row := HBoxContainer.new()
	row.name = "Stakes"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	column.add_child(row)
	row.add_child(_ink(Language.translate("Einsatz:"), COLOR_INK_SOFT))
	var pay := _ink("", COLOR_WIN)
	pay.name = "Pay"
	pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	var chosen: int = int(Contracts.active().get("stake", 0)) if gone else _stake.get(index, 0)
	for amount: int in Contracts.stakes(note):
		var choice := _button(str(amount))
		choice.name = "Stake_%d" % amount
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = amount == chosen
		choice.disabled = gone or busy or amount > MetaState.box()
		choice.tooltip_text = Language.translate("So viel Gold aus der Dose wettest du auf dich. Verpatzt du den Auftrag, ist es weg.")
		choice.pressed.connect(func() -> void:
			_stake[index] = amount
			_show_pay(pay, note, amount))
		row.add_child(choice)
	_show_pay(pay, note, chosen)
	column.add_child(pay)
	var take := _button(Language.translate("Angenommen") if gone else Language.translate("Annehmen"))
	take.name = "Take"
	take.disabled = gone or busy
	take.pressed.connect(_on_take.bind(index))
	column.add_child(take)
	return paper


func _show_pay(label: Label, note: Dictionary, stake: int) -> void:
	label.text = Language.translate("Lohn: %d Gold") % Contracts.payout(note, stake)


func _on_take(index: int) -> void:
	var stake: int = _stake.get(index, 0)
	if not Contracts.take(index, stake):
		AudioManager.play_sound("denied")
		return
	AudioManager.play_sound("coins" if stake > 0 else "unlock")
	refresh()
	taken.emit(stake)


func _on_give_back() -> void:
	if Contracts.give_back():
		AudioManager.play_sound("ui_click")
		_stake.clear()
		refresh()
		given_back.emit()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Dark writing on the paper (no outline).
func _ink(text: String, color: Color, font_size: int = 11) -> Label:
	var label := _label(text, font_size, color)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	return label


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

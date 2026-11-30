class_name PickupFilterPanel
extends PanelContainer
## The small window of the bag filter (BagWindow, button Filter): three rows with − and +:
##   Bomben höchstens   [−] 5 [+]      (Alle = no limit)
##   Schlüssel höchstens [−] Alle [+]
##   Liegen lassen unter [−] 5 Gold [+] (Aus = pick up everything)
## Only shows and forwards; the rules and the saving are in PickupFilter.

## A value was changed (the bag window colours its button).
signal changed

const ROWS: Array[String] = ["bombs", "keys", "min_value"]
const ON_COLOR := Color(1.0, 0.85, 0.4)
const OFF_COLOR := Color(0.7, 0.66, 0.6)

var _values: Dictionary[String, Label] = {}


func _ready() -> void:
	name = "PickupFilter"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.06, 0.98)
	style.border_color = ON_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var title := _label(Language.translate("Aufheben-Filter"), 10, ON_COLOR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close_button := _button("X")
	close_button.name = "Close"
	close_button.pressed.connect(hide)
	top.add_child(close_button)
	var names: Array[String] = [Language.translate("Bomben höchstens"), Language.translate("Schlüssel höchstens"), Language.translate("Liegen lassen unter")]
	for i in ROWS.size():
		column.add_child(_row(ROWS[i], names[i]))
	var hint := _label(Language.translate("Was der Filter liegen lässt, ist blass."), 8, OFF_COLOR)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(150, 0)
	column.add_child(hint)
	refresh()


func refresh() -> void:
	for which: String in _values:
		var label: Label = _values[which]
		label.text = value_text(which)
		var on: bool = (PickupFilter.min_value() > 0) if which == "min_value" else (_limit(which) != PickupFilter.NO_LIMIT)
		label.add_theme_color_override("font_color", ON_COLOR if on else OFF_COLOR)


## "5", "Alle" (no limit), "5 Gold" or "Aus" (translated).
static func value_text(which: String) -> String:
	if which == "min_value":
		var value: int = PickupFilter.min_value()
		return Language.translate("Aus") if value <= 0 else Language.translate("%d Gold") % value
	var limit: int = _limit(which)
	return Language.translate("Alle") if limit == PickupFilter.NO_LIMIT else str(limit)


static func _limit(which: String) -> int:
	return PickupFilter.max_bombs() if which == "bombs" else PickupFilter.max_keys()


func _row(which: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Row_" + which
	row.add_theme_constant_override("separation", 3)
	var name_label := _label(text, 9, Color(0.92, 0.88, 0.8))
	name_label.custom_minimum_size = Vector2(84, 0)
	row.add_child(name_label)
	var minus := _button("-")
	minus.name = "Minus"
	minus.pressed.connect(_step.bind(which, -1))
	row.add_child(minus)
	var value := _label("", 10, ON_COLOR)
	value.name = "Value"
	value.custom_minimum_size = Vector2(38, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	_values[which] = value
	var plus := _button("+")
	plus.name = "Plus"
	plus.pressed.connect(_step.bind(which, 1))
	row.add_child(plus)
	return row


func _step(which: String, direction: int) -> void:
	PickupFilter.step(which, direction)
	AudioManager.play_sound("ui_click")
	refresh()
	changed.emit()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(14, 14)
	button.add_theme_font_size_override("font_size", 10)
	return button

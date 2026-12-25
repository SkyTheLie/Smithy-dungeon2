class_name StatList
extends VBoxContainer
## HUD, left under the counters: the values of the run (Schaden, Angriffstempo, Tempo,
## Reichweite, Glück). Standing at a pedestal with an item (Dungeon.near_item_pedestal), every
## value the item would change gets a green (+) or red (−) difference behind it; hearts, blue
## hearts, shots, bombs and keys the item would give show as extra rows (RunState.preview_item).
## In the way only when it says something: it comes up when a value changes and at a pedestal, and
## fades out after SHOW_TIME (Tab shows the values at any time).
## Only shows; the rules stay in RunState.

const FONT_SIZE: int = 12
## Seconds it stays after a change, and seconds the fading takes.
const SHOW_TIME: float = 5.0
const FADE_TIME: float = 0.6
const NAME_COLOR := Color(0.78, 0.74, 0.66)
const VALUE_COLOR := Color(1, 0.95, 0.82)
const UP_COLOR := Color(0.45, 1.0, 0.45)
const DOWN_COLOR := Color(1.0, 0.4, 0.35)
## Always shown: key -> German name (translated when built).
const ROWS: Array[Array] = [
	["damage", "Schaden"],
	["attack_speed", "Angriffstempo"],
	["move_speed", "Tempo"],
	["reach", "Reichweite"],
	["luck", "Glück"],
]
## Only while previewing an item that changes them.
const EXTRA_ROWS: Array[Array] = [
	["hearts", "Herzen"],
	["blue_hearts", "Blaue Herzen"],
	["shots", "Schüsse"],
	["bombs", "Bomben"],
	["keys", "Schlüssel"],
]

## key -> [row, value label, difference label]
var _rows: Dictionary[String, Array] = {}
## The item the differences are shown for ("" = none).
var _preview_id: String = ""
## Seconds until it is gone again.
var _show_left: float = SHOW_TIME


func _ready() -> void:
	name = "StatList"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", -2)
	for entry: Array in ROWS + EXTRA_ROWS:
		_add_row(String(entry[0]), String(entry[1]))
	for entry: Array in EXTRA_ROWS:
		(_rows[String(entry[0])][0] as Control).visible = false


func _process(delta: float) -> void:
	if _preview_id.is_empty():
		_show_left = maxf(0.0, _show_left - delta)
	modulate.a = clampf(_show_left / FADE_TIME, 0.0, 1.0)


func _add_row(key: String, german: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	var title := _label(Language.translate(german), NAME_COLOR)
	title.custom_minimum_size.x = 74.0
	row.add_child(title)
	var value := _label("", VALUE_COLOR)
	row.add_child(value)
	var diff := _label("", UP_COLOR)
	row.add_child(diff)
	add_child(row)
	_rows[key] = [row, value, diff]


func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_color", color)
	return label


## The values of `run` now; `preview_id` = item at a pedestal ("" = none).
func refresh(run: RunState, preview_id: String) -> void:
	var s: ShotStats = run.stats
	if s == null:
		return
	_set_value("damage", PauseMenu.format_number(s.damage))
	_set_value("attack_speed", "%s/s" % PauseMenu.format_number(1.0 / s.fire_delay))
	_set_value("move_speed", PauseMenu.format_number(s.move_speed))
	_set_value("reach", "%s m" % PauseMenu.format_number(s.reach))
	_set_value("luck", PauseMenu.format_number(s.luck))
	_set_value("hearts", PauseMenu.format_number(run.max_hearts))
	_set_value("blue_hearts", PauseMenu.format_number(run.blue / 2.0))
	_set_value("shots", str(s.shots))
	_set_value("bombs", str(run.bombs))
	_set_value("keys", str(run.keys))
	if not preview_id.is_empty() or preview_id != _preview_id:
		_show_left = SHOW_TIME
	_preview_id = preview_id
	var changes: Dictionary[String, float] = {}
	if not preview_id.is_empty():
		changes = run.preview_item(preview_id)
	for key: String in _rows:
		var diff := _rows[key][2] as Label
		var change: float = changes.get(key, 0.0)
		diff.visible = change != 0.0
		if change != 0.0:
			diff.text = ("+" if change > 0.0 else "-") + _number(absf(change))
			diff.add_theme_color_override("font_color", UP_COLOR if change > 0.0 else DOWN_COLOR)
	for entry: Array in EXTRA_ROWS:
		var key: String = String(entry[0])
		(_rows[key][0] as Control).visible = changes.has(key)


## Like PauseMenu.format_number, but small differences (under 0,1) keep two places.
static func _number(value: float) -> String:
	return String.num(value, 2) if value < 0.095 else PauseMenu.format_number(value)


func _set_value(key: String, text: String) -> void:
	var label := _rows[key][1] as Label
	if label.text == text:
		return
	label.text = text
	# Bombs and keys have their own counters; their rows only show at a pedestal.
	if key != "bombs" and key != "keys":
		_show_left = SHOW_TIME


## The item whose differences are shown ("" = none; tests).
func get_preview_id() -> String:
	return _preview_id


## The difference text of `key` ("" if hidden; tests).
func difference(key: String) -> String:
	var diff := _rows[key][2] as Label
	return diff.text if diff.visible else ""

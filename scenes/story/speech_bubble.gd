class_name SpeechBubble
extends DialogBox
## Egon's speech in the shop as a bubble next to him (instead of a fixed speech window): no
## portrait (he stands right there), a tail that points at `tail_target`, a small X. A click on
## the bubble or the X closes it; a single line (bark) goes away by itself after a while
## (data/shop.json bubble: seconds + per_letter); speak() waits for the click like before.
## The shop sets `anchor` (where the bubble's right edge meets the tail, frame coordinates).

const WIDTH: float = 290.0
const TAIL := Vector2(14, 10)
const FILL := Color(0.13, 0.09, 0.075)
const EDGE := Color(0.84, 0.66, 0.29)

## The point the bubble's tail touches (Egon's mouth), in the parent's coordinates.
var tail_target := Vector2.ZERO
## The bubble's bottom right corner (parent's coordinates); it grows up and left with the text.
var anchor := Vector2.ZERO
var _close: Button
var _hide_timer: SceneTreeTimer


func _ready() -> void:
	super._ready()
	name = "SpeechBubble"
	add_theme_stylebox_override("panel", UiStyle.panel_light())
	custom_minimum_size = Vector2(WIDTH, 0)
	_face.hide()
	_text.custom_minimum_size = Vector2(WIDTH - 20, 0)
	_text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_text.add_theme_constant_override("line_spacing", -3)
	_text.add_theme_font_size_override("font_size", 11)
	# The X next to the name.
	var header := HBoxContainer.new()
	_name.get_parent().add_child(header)
	_name.get_parent().move_child(header, 0)
	_name.reparent(header)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = Button.new()
	_close.name = "Close"
	_close.text = "X"
	_close.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_close.focus_mode = Control.FOCUS_NONE
	_close.add_theme_font_size_override("font_size", 8)
	_close.custom_minimum_size = Vector2(12, 12)
	_close.tooltip_text = Language.translate("Schließen")
	_close.pressed.connect(dismiss)
	header.add_child(_close)
	resized.connect(_place)


## One line that goes away by itself (or with a click).
func bark(line: String) -> void:
	super.bark(line)
	_place()
	var rules: Dictionary = Content.get_file("shop").get("bubble", {})
	var seconds: float = float(rules.get("seconds", 4.0)) + float(rules.get("per_letter", 0.04)) * _text.text.length()
	_hide_timer = get_tree().create_timer(seconds, false)
	var timer: SceneTreeTimer = _hide_timer
	timer.timeout.connect(func() -> void:
		# Only if no newer line came meanwhile and nobody waits for a click.
		if is_instance_valid(self) and _hide_timer == timer and not is_waiting():
			hide())


## Lines that wait for the player (Egon's tour): the bubble stays until each is confirmed.
func speak(lines: Array, insert: String = "") -> void:
	_hide_timer = null
	show()
	_place()
	await super.speak(lines, insert)


## X or a click on the bubble: away (while speak() waits, the click goes on instead).
func dismiss() -> void:
	_hide_timer = null
	hide()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and not is_waiting():
		accept_event()
		dismiss()


## Bottom right corner at `anchor`; grows up and left with the text.
func _place() -> void:
	reset_size()
	position = anchor - size
	queue_redraw()


func _draw() -> void:
	# The tail: a wedge towards tail_target (local), out of the top edge near the right corner
	# when the target is above the bubble, else out of the right edge.
	var tip: Vector2 = tail_target - position
	var a := Vector2(size.x - 18.0 - TAIL.x, 3.0)
	var b := Vector2(size.x - 18.0, 3.0)
	if tip.y > -6.0:
		var y: float = clampf(tip.y + 8.0, 10.0, size.y - 10.0 - TAIL.y)
		a = Vector2(size.x - 3.0, y)
		b = Vector2(size.x - 3.0, y + TAIL.y)
	draw_colored_polygon(PackedVector2Array([a, b, tip]), FILL)
	draw_polyline(PackedVector2Array([a, tip, b]), EDGE, 1.0)

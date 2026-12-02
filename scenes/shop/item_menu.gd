class_name ItemMenu
extends Control
## The small menu of a right click on a piece in Egon's shop (stash, inventory, safe place): a
## list of options at the mouse, "Wegwerfen" always at the bottom in red. A dangerous option asks
## once more ("Wirklich?") before it counts. A click beside the menu or Escape closes it.
## open(options, at): options = [[action, text, dangerous?, enabled?], …]; `chosen` says which.

signal chosen(action: String)

const WIDTH: float = 112.0
const DANGER := Color(1.0, 0.42, 0.36)

var _panel: PanelContainer
var _list: VBoxContainer
## The dangerous option clicked once, waiting for the second click.
var _asking: String = ""


func _ready() -> void:
	name = "ItemMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.add_theme_stylebox_override("panel", UiStyle.panel_light())
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	_panel.add_child(_list)
	hide()


## Shows `options` with the top left of the menu at `at` (kept on the screen).
func open(options: Array, at: Vector2) -> void:
	_asking = ""
	# Out of the list at once (not only at the end of the frame), so only the new options count.
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for option: Variant in options:
		var entry: Array = option
		var button := Button.new()
		button.name = "Option_" + String(entry[0])
		button.text = String(entry[1])
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 10)
		button.disabled = entry.size() > 3 and not bool(entry[3])
		if entry.size() > 2 and bool(entry[2]):
			button.add_theme_color_override("font_color", DANGER)
			button.add_theme_color_override("font_hover_color", DANGER.lightened(0.2))
			# The dangerous one stands apart at the bottom.
			_list.add_child(UiStyle.divider_line())
		button.pressed.connect(_pick.bind(String(entry[0]), button, entry.size() > 2 and bool(entry[2])))
		_list.add_child(button)
	show()
	_panel.reset_size()
	var screen: Vector2 = get_viewport_rect().size
	_panel.position = Vector2(clampf(at.x, 2.0, screen.x - _panel.size.x - 2.0), clampf(at.y, 2.0, screen.y - _panel.size.y - 2.0))


func close() -> void:
	_asking = ""
	hide()


## Presses option `action` (used by the buttons and by tests).
func pick(action: String) -> void:
	var button := _list.find_child("Option_" + action, false, false) as Button
	if button != null and not button.disabled:
		button.emit_signal("pressed")


func _pick(action: String, button: Button, dangerous: bool) -> void:
	if dangerous and _asking != action:
		_asking = action
		button.text = Language.translate("Wirklich wegwerfen?")
		AudioManager.play_sound("denied", 1.3)
		return
	close()
	chosen.emit(action)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed:
		accept_event()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

class_name SplitMenu
extends PanelContainer
## "Wie viele?": a small window at the mouse to split a stack (StackSplit). A slider and a number
## field from 1 to the stack's count (at first half of it), "Nehmen" (or Enter) moves that many,
## "Abbrechen" (Escape, or a click beside it) does nothing. Only one is open at a time; it lies on
## its own CanvasLayer over everything and also works while the game is paused. Built in code.

## The player chose `amount`.
signal chosen(amount: int)

const LAYER: int = 120

var max_count: int = 1
var _slider: HSlider
var _field: SpinBox
## The one open menu (a new ask closes it).
static var _open: SplitMenu


## Opens the menu over `host`'s scene for a stack of `count`; `on_chosen` gets the amount.
static func ask(host: Node, count: int, on_chosen: Callable) -> SplitMenu:
	close_open()
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var scene: Node = host.get_tree().current_scene if host.get_tree().current_scene != null else host
	scene.add_child(layer)
	var menu := SplitMenu.new()
	menu.max_count = maxi(1, count)
	menu.chosen.connect(on_chosen)
	layer.add_child(menu)
	_open = menu
	return menu


## Closes the open menu without choosing (nothing happens).
static func close_open() -> void:
	if _open != null and is_instance_valid(_open):
		_open._close()
	_open = null


static func get_open() -> SplitMenu:
	return _open if _open != null and is_instance_valid(_open) else null


func _ready() -> void:
	name = "SplitMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiStyle.panel())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var title := Label.new()
	title.text = Language.translate("Wie viele?")
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", UiStyle.GOLD)
	column.add_child(title)
	var start: int = maxi(1, ceili(max_count / 2.0))
	_slider = HSlider.new()
	_slider.name = "Slider"
	_slider.min_value = 1
	_slider.max_value = max_count
	_slider.step = 1
	_slider.value = start
	_slider.custom_minimum_size = Vector2(110, 12)
	_slider.focus_mode = Control.FOCUS_NONE
	column.add_child(_slider)
	_field = SpinBox.new()
	_field.name = "Amount"
	_field.min_value = 1
	_field.max_value = max_count
	_field.step = 1
	_field.value = start
	_field.suffix = "/ %d" % max_count
	_field.add_theme_font_size_override("font_size", 10)
	_field.get_line_edit().add_theme_font_size_override("font_size", 10)
	column.add_child(_field)
	_slider.value_changed.connect(func(value: float) -> void: _field.set_value_no_signal(value))
	_field.value_changed.connect(func(value: float) -> void: _slider.set_value_no_signal(value))
	_field.get_line_edit().text_submitted.connect(func(_text: String) -> void:
			_field.apply()
			confirm())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	var take := _button(Language.translate("Nehmen"), "Take")
	take.pressed.connect(confirm)
	row.add_child(take)
	var cancel := _button(Language.translate("Abbrechen"), "Cancel")
	cancel.pressed.connect(_close)
	row.add_child(cancel)
	# At the mouse, whole on the screen.
	reset_size()
	var screen: Vector2 = get_viewport_rect().size
	var at: Vector2 = get_global_mouse_position() + Vector2(6, 6)
	position = Vector2(clampf(at.x, 0.0, maxf(0.0, screen.x - size.x)), clampf(at.y, 0.0, maxf(0.0, screen.y - size.y)))
	_field.get_line_edit().grab_focus()
	_field.get_line_edit().select_all()


## The amount now in the field.
func amount() -> int:
	return clampi(int(_field.value), 1, max_count)


## Sets the amount (also used by tests).
func set_amount(value: int) -> void:
	_field.value = clampi(value, 1, max_count)


## "Nehmen": closes and hands on the amount.
func confirm() -> void:
	var value: int = amount()
	_close()
	chosen.emit(value)


func _close() -> void:
	if _open == self:
		_open = null
	var layer: Node = get_parent()
	hide()
	if layer is CanvasLayer:
		layer.queue_free()
	else:
		queue_free()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
		return
	# A click beside the menu cancels it.
	var click := event as InputEventMouseButton
	if click != null and click.pressed and not get_global_rect().has_point(get_global_mouse_position()):
		get_viewport().set_input_as_handled()
		_close()


func _button(text: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 10)
	return button

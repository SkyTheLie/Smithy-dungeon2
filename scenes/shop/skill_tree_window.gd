class_name SkillTreeWindow
extends PanelContainer
## The skill tree window in Egon's shop (button "Skills"): at the top the player level, the EXP to
## the next level, the skill points and the gold; below the tree (SkillTree in a PanZoomView: pull
## in every direction with the mouse, wheel zooms). A click on a gold frame learns the next level
## (MetaState.buy_skill); `learned` lets the shop update gold and the hero. Esc / "Schließen".
## The mouse on an icon shows its text at once in an info box beside it (not Godot's tooltip, which
## sometimes stayed away inside the zoomed view); the box follows the icon while the tree moves.

signal learned(id: String)

const VIEW_SIZE := Vector2(560, 250)
const COLOR_TITLE := Color(1, 0.86, 0.55)
## Space between an icon and its info box.
const INFO_GAP: float = 6.0

var _header: Label
var _view: PanZoomView
var _tree: SkillTree
var _info: PanelContainer
var _info_label: Label
## The icon the info box belongs to (null = none).
var _info_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var title := Label.new()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = Language.translate("Skillbaum")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", COLOR_TITLE)
	title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	title.add_theme_constant_override("outline_size", 4)
	top.add_child(title)
	_header = Label.new()
	_header.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_header.add_theme_font_size_override("font_size", 11)
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_header)
	_view = PanZoomView.new()
	_view.custom_minimum_size = VIEW_SIZE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07, 0.05, 0.06, 0.9)
	_view.backdrop = back
	column.add_child(_view)
	_tree = SkillTree.new()
	_tree.learn_requested.connect(_on_learn)
	_view.add_child(_tree)
	var hint := Label.new()
	hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	hint.text = Language.translate("Ziehen: verschieben · Mausrad: zoomen · Goldener Rahmen: lernen")
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(0.7, 0.65, 0.6)
	column.add_child(hint)
	var close_button := Button.new()
	close_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	close_button.text = Language.translate("Schließen")
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(hide)
	column.add_child(close_button)
	_build_info()
	_tree.info_shown.connect(_show_info)
	_tree.info_hidden.connect(_hide_info)
	visibility_changed.connect(_hide_info)


func open() -> void:
	_refresh()
	show()
	# The whole tree in view once it has its size (after this frame).
	_view.fit_view.call_deferred()


func get_tree_view() -> SkillTree:
	return _tree


func get_info_box() -> PanelContainer:
	return _info


## The info box: looks like a tooltip, lies over everything, never takes the mouse.
func _build_info() -> void:
	_info = PanelContainer.new()
	_info.name = "SkillInfo"
	_info.theme_type_variation = &"TooltipPanel"
	_info.top_level = true
	_info.z_index = 10
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.hide()
	add_child(_info)
	_info_label = Label.new()
	_info_label.theme_type_variation = &"TooltipLabel"
	# The text is translated already (SkillTree.describe).
	_info_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_child(_info_label)


func _show_info(button: Button) -> void:
	var text: String = SkillTree.info_of(button)
	if text.is_empty():
		return
	_info_button = button
	_info_label.text = text
	_info.reset_size()
	_info.show()
	_place_info()


## Hides the box (only if it belongs to `button`; without one: always).
func _hide_info(button: Button = null) -> void:
	if button != null and button != _info_button:
		return
	_info_button = null
	_info.hide()


## Right of the icon, or left of it if there is no room; always inside the screen.
func _place_info() -> void:
	if not is_instance_valid(_info_button) or not _info_button.is_visible_in_tree():
		_hide_info()
		return
	var xform: Transform2D = _info_button.get_global_transform()
	var icon := Rect2(xform.origin, _info_button.size * xform.get_scale())
	var box: Vector2 = _info.get_combined_minimum_size()
	var screen: Vector2 = get_viewport_rect().size
	var x: float = icon.end.x + INFO_GAP
	if x + box.x > screen.x:
		x = icon.position.x - INFO_GAP - box.x
	var y: float = icon.get_center().y - box.y / 2.0
	_info.position = Vector2(clampf(x, 2.0, maxf(2.0, screen.x - box.x - 2.0)), clampf(y, 2.0, maxf(2.0, screen.y - box.y - 2.0)))


func _process(_delta: float) -> void:
	# Pulled or zoomed: the box stays beside its icon.
	if _info.visible:
		_place_info()


func _refresh() -> void:
	_hide_info()
	_tree.build()
	var to_next: int = Skills.exp_to_next(MetaState.level())
	var exp_text: String = Language.translate("max.") if to_next == 0 else "%d/%d" % [MetaState.exp_points(), to_next]
	_header.text = Language.translate("Stufe %d · EXP %s · Skillpunkte: %d · Gold: %d") % [MetaState.level(), exp_text, MetaState.skill_points(), MetaState.box()]


func _on_learn(id: String) -> void:
	if not MetaState.buy_skill(id):
		AudioManager.play_sound("denied")
		return
	AudioManager.play_sound("unlock")
	_refresh()
	learned.emit(id)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()

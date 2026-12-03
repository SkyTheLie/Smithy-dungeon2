class_name MainMenu
extends Control
## First scene, in front of the moving cave (TitleBackdrop):
## 1. Title page: a cave entrance at night, "Hier klicken / oder Leertaste" on the cave mouth. A
##    click, a key or a gamepad button walks us into the cave; another one cuts it short.
## 2. Main menu in the cave hall, Egon grinning behind his stall: six archery targets, each with its
##    word below it: Weiter (only if the save slot holds a game: Egon's shop), Neues Spiel (the slot
##    starts over, after a question if it held a game; then the intro), Lexikon (all items found so
##    far), Erfolge (AchievementsWindow), Einstellungen, Beenden. A click on a target (or its word)
##    shoots an arrow into it (TitleBackdrop.shoot), then the choice happens.
## 0. Before the title page on the first start: the language choice (LanguageSelect, flags); also
##    from the settings ("Sprache"). The menu then starts again in the chosen language.
##    After it, once per program start: the save slot choice A, B, C (SlotSelect).
## The title page comes only once per program start: back from a run, from Egon's shop or the
## pause menu ("Hauptmenü") the menu starts in the cave hall, without the walk into the cave.

## How fast the cave hint blinks (seconds per half cycle).
const BLINK_TIME: float = 0.6
## Colour of the words below the targets, normal and under the mouse.
const WORD_COLOR := Color(1.0, 0.86, 0.55)
const WORD_HOVER := Color(1.0, 1.0, 0.92)
const WORD_SIZE: int = 13
## The small wooden plaque under each target: wood, its brass rim (brighter under the mouse) and the
## gap to the target's feet.
const SIGN_WOOD := Color(0.2, 0.13, 0.08, 0.92)
const SIGN_RIM := Color(0.62, 0.45, 0.22)
const SIGN_RIM_HOVER := Color(1.0, 0.82, 0.45)
const SIGN_GAP: float = 1.0

## true = start in the cave hall (back from a run or after a language change). A menu flag of this
## program start, not game state.
static var skip_title_page: bool = false
## true once the player got past the title page in this program start (then it never comes again).
static var title_seen: bool = false
## true once a save slot was chosen in this program start (a menu flag, not game state).
static var slot_chosen: bool = false
## Seconds the screen needs to go black before the intro or the shop.
const BLACK_TIME: float = 0.5

var _busy: bool = false
var _slot_select: SlotSelect
var _black: ColorRect

@onready var _backdrop: TitleBackdrop = $Backdrop
@onready var _background: TextureRect = $Background
@onready var _title_page: Control = %TitlePage
@onready var _menu_page: Control = %MenuPage
@onready var _door_hint: Control = %DoorHint
@onready var _settings_window: SettingsWindow = %SettingsWindow
@onready var _lexicon_window: LexiconWindow = %LexiconWindow
@onready var _language_select: LanguageSelect = %LanguageSelect
## The achievements page (button Erfolge), built in code next to the Lexikon.
var _achievements_window: AchievementsWindow
## The menu buttons in the order of the targets (TitleBackdrop.TARGET_FEET), and their signs.
var _buttons: Array[Button] = []
var _signs: Array[PanelContainer] = []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_background.texture = _backdrop.get_texture()
	# Placed by hand (_layout_background): it covers the window, cut around the targets.
	_background.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_background.stretch_mode = TextureRect.STRETCH_SCALE
	_layout_background()
	AudioManager.play_music("title")
	_menu_page.hide()
	_settings_window.hide()
	_lexicon_window.hide()
	_achievements_window = AchievementsWindow.new()
	_lexicon_window.get_parent().add_child(_achievements_window)
	_build_black()
	_backdrop.entered.connect(_on_entered)
	if skip_title_page or title_seen or Game.run != null:
		_title_page.hide()
		_door_hint.hide()
		_backdrop.skip()
	skip_title_page = false
	_language_select.visible = LanguageSelect.should_ask()
	if _language_select.visible:
		_title_page.hide()
		_door_hint.hide()
	elif not slot_chosen:
		_show_slot_select()
	_language_select.chosen.connect(_on_language_chosen)
	_settings_window.language_requested.connect(_show_language_select)
	%ContinueButton.pressed.connect(_choose.bind(%ContinueButton, _begin.bind(Game.to_shop)))
	%NewGameButton.pressed.connect(_choose.bind(%NewGameButton, _new_game))
	_refresh_continue()
	%LexiconButton.pressed.connect(_choose.bind(%LexiconButton, _toggle_lexicon))
	%AchievementsButton.pressed.connect(_choose.bind(%AchievementsButton, _toggle_achievements))
	%SettingsButton.pressed.connect(_choose.bind(%SettingsButton, _toggle_settings))
	%ExitButton.pressed.connect(_choose.bind(%ExitButton, get_tree().quit))
	_buttons = [%ContinueButton, %NewGameButton, %LexiconButton, %AchievementsButton, %SettingsButton, %ExitButton]
	for i in _buttons.size():
		_build_word(_buttons[i], i)
	var blink := create_tween().set_loops()
	blink.tween_property(_door_hint, "modulate:a", 0.35, BLINK_TIME)
	blink.tween_property(_door_hint, "modulate:a", 1.0, BLINK_TIME)


func _process(_delta: float) -> void:
	_layout_background()
	if _door_hint.visible:
		# On the cave mouth, whatever size the window has.
		_door_hint.reset_size()
		var at: Vector2 = _to_screen(_backdrop.to_view(TitleBackdrop.CAVE_CENTER))
		_door_hint.position = at - _door_hint.size / 2.0
	if _menu_page.visible:
		_place_buttons()


## Each button covers its target and the plaque below it (wherever the camera shows the target).
func _place_buttons() -> void:
	for i in _buttons.size():
		var button: Button = _buttons[i]
		_backdrop.set_target_visible(i, button.visible)
		var rect: Rect2 = _backdrop.target_rect(i)
		var top_left: Vector2 = _to_screen(_backdrop.to_view(rect.position))
		var bottom_right: Vector2 = _to_screen(_backdrop.to_view(rect.end))
		var plaque: PanelContainer = _signs[i]
		plaque.reset_size()
		var width: float = maxf(bottom_right.x - top_left.x, plaque.size.x)
		var middle: float = (top_left.x + bottom_right.x) / 2.0
		button.position = Vector2(middle - width / 2.0, top_left.y)
		button.size = Vector2(width, bottom_right.y - top_left.y + SIGN_GAP + plaque.size.y)
		plaque.position = Vector2(roundf((width - plaque.size.x) / 2.0), bottom_right.y - top_left.y + SIGN_GAP)


## The word of a menu button goes on a small wooden plaque below its target (the button itself shows
## nothing, it is only the place to click); the word lights up while the mouse is over it.
func _build_word(button: Button, index: int) -> void:
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wood := StyleBoxFlat.new()
	wood.bg_color = SIGN_WOOD
	wood.border_color = SIGN_RIM
	wood.set_border_width_all(1)
	wood.set_corner_radius_all(2)
	wood.content_margin_left = 5
	wood.content_margin_right = 5
	wood.content_margin_top = 0
	wood.content_margin_bottom = 1
	wood.shadow_color = Color(0, 0, 0, 0.45)
	wood.shadow_size = 2
	wood.shadow_offset = Vector2(1, 1)
	plaque.add_theme_stylebox_override("panel", wood)
	var word := Label.new()
	word.name = "Word"
	word.text = button.text
	button.text = ""
	word.add_theme_font_size_override("font_size", WORD_SIZE)
	word.add_theme_constant_override("outline_size", 4)
	word.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.03))
	word.add_theme_color_override("font_color", WORD_COLOR)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(word)
	button.add_child(plaque)
	_signs.append(plaque)
	button.mouse_entered.connect(func() -> void:
			word.add_theme_color_override("font_color", WORD_HOVER)
			wood.border_color = SIGN_RIM_HOVER
			_backdrop.highlight_target(index, true))
	button.mouse_exited.connect(func() -> void:
			word.add_theme_color_override("font_color", WORD_COLOR)
			wood.border_color = SIGN_RIM
			_backdrop.highlight_target(index, false))


## Title page: any key, mouse button or gamepad button walks into the cave; while walking, another one
## goes straight into the cave hall. Main menu: Escape closes the settings.
func _input(event: InputEvent) -> void:
	if _language_select.visible or _slot_select != null or _busy:
		return
	if _title_page.visible:
		if _is_any_key(event):
			get_viewport().set_input_as_handled()
			if _backdrop.stage == TitleBackdrop.Stage.CAVE:
				_step_in()
			else:
				_backdrop.skip()
	elif event.is_action_pressed("ui_cancel") and (_settings_window.visible or _lexicon_window.visible):
		_settings_window.hide()
		_lexicon_window.hide()
		get_viewport().set_input_as_handled()


func _is_any_key(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		return event.is_pressed() and not event.is_echo()
	return false


func _show_language_select() -> void:
	_settings_window.hide()
	_language_select.show()


## A flag was clicked: save the language and start the menu again in it.
func _on_language_chosen(code: String) -> void:
	Language.set_current(code)
	skip_title_page = _menu_page.visible
	get_tree().reload_current_scene.call_deferred()


func _step_in() -> void:
	var fade := create_tween()
	fade.tween_property(_title_page, "modulate:a", 0.0, 0.3)
	fade.parallel().tween_property(_door_hint, "modulate:a", 0.0, 0.15)
	fade.tween_callback(_door_hint.hide)
	_backdrop.enter()


## In the cave hall: the targets' words fade in (at once when we started there).
func _on_entered() -> void:
	title_seen = true
	var fade_in: bool = _title_page.visible
	_title_page.hide()
	_door_hint.hide()
	_menu_page.show()
	_menu_page.modulate.a = 0.0 if fade_in else 1.0
	if fade_in:
		create_tween().tween_property(_menu_page, "modulate:a", 1.0, 0.25)


## The picture covers the whole window. A window narrower than 16:9 cuts it at the sides, but
## around the part with the targets and Egon (TitleBackdrop.KEEP_VIEW_*), not just in the middle.
func _layout_background() -> void:
	var picture := Vector2(_backdrop.size)
	var scale_by: float = maxf(size.x / picture.x, size.y / picture.y)
	var visible_width: float = size.x / scale_by
	var start: float = (picture.x - visible_width) / 2.0
	if visible_width < picture.x:
		var keep_middle: float = (TitleBackdrop.KEEP_VIEW_LEFT + TitleBackdrop.KEEP_VIEW_RIGHT) / 2.0
		start = clampf(keep_middle - visible_width / 2.0, 0.0, picture.x - visible_width)
		if TitleBackdrop.KEEP_VIEW_RIGHT - TitleBackdrop.KEEP_VIEW_LEFT > visible_width:
			start = minf(TitleBackdrop.KEEP_VIEW_LEFT, picture.x - visible_width)
	_background.size = picture * scale_by
	_background.position = Vector2(-start * scale_by, (size.y - picture.y * scale_by) / 2.0)


## A point of the 640x360 backdrop on this control (where _layout_background put the picture).
func _to_screen(point: Vector2) -> Vector2:
	return _background.position + point * (_background.size.x / float(_backdrop.size.x))


## An arrow flies into the target of `button`, then `action`.
func _choose(button: Button, action: Callable) -> void:
	if _busy:
		return
	_busy = true
	await _backdrop.shoot(_buttons.find(button))
	if not is_inside_tree():
		return
	_busy = false
	action.call()


func _toggle_settings() -> void:
	if _settings_window.visible:
		_settings_window.hide()
	else:
		_lexicon_window.hide()
		_achievements_window.close()
		_settings_window.open(true)


## `tab`: 0 Items, 1 Gegner; -1 = the tab shown last.
func _toggle_lexicon(tab: int = -1) -> void:
	if _lexicon_window.visible:
		_lexicon_window.hide()
		return
	_settings_window.hide()
	_achievements_window.close()
	_lexicon_window.open(tab)


## The achievements page (AchievementsWindow).
func _toggle_achievements() -> void:
	if _achievements_window.visible:
		_achievements_window.close()
		return
	_settings_window.hide()
	_lexicon_window.hide()
	_achievements_window.open()


# --- Save slot, Weiter, Neues Spiel -------------------------------------------------

func _show_slot_select() -> void:
	_title_page.hide()
	_door_hint.hide()
	_slot_select = SlotSelect.new()
	_slot_select.chosen.connect(_on_slot_chosen)
	add_child(_slot_select)


## A slot was chosen: it is used from now on; then the title page (door) as usual.
func _on_slot_chosen(id: String) -> void:
	MetaState.set_slot(id)
	slot_chosen = true
	_slot_select.queue_free()
	_slot_select = null
	_refresh_continue()
	if not _menu_page.visible:
		_title_page.show()
		_door_hint.show()


## "Weiter" only when the slot holds a game; it is the first button then.
func _refresh_continue() -> void:
	%ContinueButton.visible = MetaState.has_save()


## Neues Spiel: a slot with a game asks first (the old game would be gone).
func _new_game() -> void:
	_settings_window.hide()
	_lexicon_window.hide()
	if not MetaState.has_save():
		_begin(Game.start_intro)
		return
	var dialog := ConfirmationDialog.new()
	dialog.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	dialog.title = Language.translate("Neues Spiel")
	dialog.dialog_text = Language.translate("Spielstand %s überschreiben? Der alte Fortschritt ist dann weg.") % MetaState.slot().to_upper()
	dialog.ok_button_text = Language.translate("Überschreiben")
	dialog.cancel_button_text = Language.translate("Abbrechen")
	dialog.confirmed.connect(_begin.bind(Game.start_intro))
	dialog.visibility_changed.connect(func() -> void:
			if not dialog.visible:
				dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()


## The screen goes black, then `action` (the intro or the shop).
func _begin(action: Callable) -> void:
	_busy = true
	var fade := create_tween()
	fade.tween_property(_black, "modulate:a", 1.0, BLACK_TIME)
	fade.tween_callback(action)


## Black cover above everything (windows too), clear until _begin.
func _build_black() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_black)

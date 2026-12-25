extends Node
## Autoload "Game": holds the running RunState and switches between the scenes:
## main menu -> (Neues Spiel) intro -> shop (Egon's) -> dungeon board -> run -> back to the shop.
## Also sets up the language and the key bindings at the start of the program.

const MENU_SCENE: String = "res://scenes/ui/main_menu/main_menu.tscn"
const RUN_SCENE: String = "res://scenes/run/run.tscn"
const INTRO_SCENE: String = "res://scenes/story/intro.tscn"
const SHOP_SCENE: String = "res://scenes/shop/shop.tscn"
const CONTROLS_SECTION: String = "controls"
## Mouse sensitivity as in Counter-Strike 2: one count of mouse movement turns the view by
## sensitivity × CS_YAW degrees (CS2 m_yaw / m_pitch = 0.022). The same number as in CS2 gives
## the same turn per centimetre of mouse movement.
const DEFAULT_MOUSE_SENSITIVITY: float = 2.5
const MIN_MOUSE_SENSITIVITY: float = 0.01
const MAX_MOUSE_SENSITIVITY: float = 20.0
const CS_YAW: float = 0.022

## The aspect ratio of the dungeon view was changed in the settings (DisplaySettings.set_aspect).
signal aspect_changed
## The field of view of the dungeon camera was changed in the settings (DisplaySettings).
signal fov_changed(degrees: float)
## The crosshair was changed in the settings (Crosshair.set_value).
signal crosshair_changed

## The run being played (null in the main menu before the first run). Not saved on purpose.
var run: RunState = null


func _ready() -> void:
	Language.apply()
	Controls.register()
	DisplaySettings.apply()
	# The world moves in 60 steps per second; on faster monitors everything that moves is drawn in
	# between those steps. Off for the scene tree as a whole, moving things switch it on for
	# themselves (Fx.smooth); the player's camera does it by hand (Player, so aiming has no delay).
	get_tree().physics_interpolation = true
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Godot switches it on again for everything inside a SubViewport (the dungeon is in one).
	get_tree().node_added.connect(func(node: Node) -> void:
			if node is SubViewport:
				node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF)
	# Every button grows a little under the mouse and springs when pressed (UiJuice).
	get_tree().node_added.connect(func(node: Node) -> void:
			if node is BaseButton:
				UiJuice.attach(node as BaseButton))


## A new run on floor 1 with a fresh random seed, as `character` (data/characters.json), in
## `dungeon` (data/dungeons.json). Without them: those of the last run.
func start_new_run(character: String = "", dungeon: String = "") -> void:
	if character.is_empty():
		character = run.character if run else "magier"
	if dungeon.is_empty():
		dungeon = Content.active_dungeon
	Content.active_dungeon = Content.dungeon_id(dungeon)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var fresh := RunState.new(rng.randi(), character)
	# What the hero wears at home counts in the dungeon (shield hearts, weapon damage).
	fresh.use_gear(MetaState.equipment())
	# The skills learned at Egon's (bag places, hearts, damage …).
	fresh.use_skills()
	# The loot brought home last time is still in the bag (MetaState.bag_places).
	# (The start bombs leave first and are topped up after, so they never pile up.)
	fresh.bag.remove(Bag.BOMB, fresh.bombs)
	fresh.bag.restore(MetaState.bag_places())
	fresh.top_up_start()
	# The very first run: the guide shows walking, shooting, loot and the safe place.
	fresh.guided = not MetaState.guide_done()
	if Content.active_dungeon == Content.ENDLESS:
		fresh.start_depth(EndlessDepth.start_plan(rng), EndlessDepth.chosen_start(), MetaState.depth_record())
	# Egon's contract, if it is for this dungeon (after the relics worn: they are no finds).
	fresh.contract = Contracts.tracker_for(Content.dungeon_id())
	# The gold at home stays in the money box: the run starts without gold.
	# The new run counts from the moment the scene changes (the old one may still show).
	_fade_to(RUN_SCENE, func() -> void: run = fresh)


## Admin menu (debug builds): the same run goes on in `dungeon` (dungeons.json) on floor
## `floor_index` (0 = the first), the floor is built anew.
func travel(dungeon: String, floor_index: int) -> void:
	if run == null:
		return
	Content.active_dungeon = Content.dungeon_id(dungeon)
	if Content.active_dungeon == Content.ENDLESS:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		run.start_depth(EndlessDepth.start_plan(rng), floor_index + 1, MetaState.depth_record())
	else:
		run.depth = {}
		run.floor_index = clampi(floor_index, 0, Content.floors().size() - 1)
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(RUN_SCENE)


## Down the trapdoor: the next floor (same run).
func next_floor() -> void:
	if run == null:
		return
	run.next_floor()
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(RUN_SCENE)


func is_last_floor() -> bool:
	return run != null and run.depth.is_empty() and run.floor_index >= Content.floors().size() - 1


## "Neues Spiel": the save slot starts over, then the intro (cave, Egon waves) leads to the shop.
func start_intro() -> void:
	MetaState.start_new()
	_change_scene(INTRO_SCENE, _forget_run)


## "Weiter", the end of the intro and the end of a run: Egon's shop (between the days).
func to_shop() -> void:
	_change_scene(SHOP_SCENE, _forget_run)


func _forget_run() -> void:
	run = null


## End screen, R: straight into the same dungeon again without visiting Egon. Only when Egon has
## nothing to show (no tour, no errand, no new quest) and the dungeon is still open.
func can_go_straight_back() -> bool:
	if not MetaState.tutorial_done() or not MetaState.guide_done():
		return false
	# A contract settled just now: Egon wants to talk about it.
	if not (MetaState.read_value("contract_result", {}) as Dictionary).is_empty():
		return false
	if MetaState.ruby_due() or MetaState.potion_tour_due() or not MetaState.broken_relic().is_empty():
		return false
	for id: String in Quests.open_quests():
		if not MetaState.quest_announced(id):
			return false
	return MetaState.is_dungeon_open(Content.dungeon_id())


## Straight back into the dungeon (can_go_straight_back), else to Egon as usual.
func go_straight_back() -> void:
	if not can_go_straight_back():
		to_shop()
		return
	start_new_run(MetaState.run_character(), Content.active_dungeon)


func _change_scene(path: String, on_change: Callable = Callable()) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fade_to(path, on_change)


func to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fade_to(MENU_SCENE)


# --- Soft cuts: fade to black, change the scene, fade back in ------------------------------

## Seconds of each half of the fade (out, then in).
const FADE_TIME: float = 0.2
var _fade: ColorRect
var _fading: bool = false


## Fades to black (also while the game is paused, e.g. under the end screen), then changes to
## `path` and fades in again; `on_change` runs right before the change. A second change during
## the fade is ignored.
func _fade_to(path: String, on_change: Callable = Callable()) -> void:
	if _fading:
		return
	_fading = true
	var black: ColorRect = _fade_rect()
	# No clicks on the old screen while it goes dark.
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(black, "color:a", 1.0, FADE_TIME)
	await tween.finished
	if on_change.is_valid():
		on_change.call()
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	_fading = false
	var back := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	back.tween_property(black, "color:a", 0.0, FADE_TIME)
	back.tween_callback(func() -> void: black.mouse_filter = Control.MOUSE_FILTER_IGNORE)


## true while a scene change fades out (the old scene still shows; tests wait for it).
func is_changing() -> bool:
	return _fading


## The black over everything (built once, a CanvasLayer above all screens, lets the mouse through).
func _fade_rect() -> ColorRect:
	if _fade != null:
		return _fade
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	layer.layer = 128
	add_child(layer)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	return _fade


# --- Settings ---------------------------------------------------------------------

## The sensitivity as in CS2 (settings: slider and number field). Saved under its own key, so
## the old 0..1 slider value of earlier versions is not taken for a CS2 number.
func get_mouse_sensitivity() -> float:
	return clampf(float(WindowLayout.get_setting(CONTROLS_SECTION, "mouse_sensitivity_cs2", DEFAULT_MOUSE_SENSITIVITY)), MIN_MOUSE_SENSITIVITY, MAX_MOUSE_SENSITIVITY)


func set_mouse_sensitivity(value: float) -> void:
	WindowLayout.set_setting(CONTROLS_SECTION, "mouse_sensitivity_cs2", clampf(value, MIN_MOUSE_SENSITIVITY, MAX_MOUSE_SENSITIVITY))


## Radians the view turns per count (pixel of raw mouse movement), like CS2.
func look_radians_per_count() -> float:
	return deg_to_rad(get_mouse_sensitivity() * CS_YAW)

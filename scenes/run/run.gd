class_name RunScene
extends Node
## The scene of one floor: the 3D world (in a SubViewport: drawn at the low base resolution and
## scaled up with sharp pixels, so the 3D looks like pixel art), the HUD, the pause menu, the bag
## window and the end screen. Passes the mouse movement to the player, Tab to the bag, M to the
## map, Esc to the pause menu, and reacts to death, the trapdoor, the way out of the start room
## and the rope after the very first boss.
## The end of a run is settled with MetaState: a win, fleeing (the ladder in the start room,
## after a question) or climbing out at the rope brings the coins and the whole bag home, death
## only the safe places.

const DEATH_DELAY: float = 1.2

@onready var dungeon: Dungeon = %Dungeon
@onready var player: Player = %Player
@onready var hud: Hud = $HUD
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var end_screen: EndScreen = $EndScreen

var bag_window: BagWindow
## The window for new items and achievements (only while the bag is open).
var unlock_popup: UnlockPopup
## The paper to read when a note was picked up (SecretNotes).
var note_reader: NoteReader
## The guide of the very first run (null otherwise or once it is over).
var guide: DungeonGuide = null
## P (only in debug builds): the admin menu for testing (AdminMenu).
var admin_menu: AdminMenu = null
var _leaving: bool = false
## "Flüchten?" (built in code, works while the game is paused).
var _flee_question: ConfirmationDialog


func _ready() -> void:
	if Game.run == null:
		# Scene started on its own (F6 in the editor): a fresh run.
		Game.run = RunState.new(randi())
	var run: RunState = Game.run
	player.setup(run, dungeon)
	# The guide of the very first run (DungeonGuide): only on the first floor.
	dungeon.guide = run.guided and run.floor_index == 0
	dungeon.build(run, player, run.floor_index)
	hud.setup(run, dungeon, player)
	bag_window = BagWindow.new()
	bag_window.name = "BagWindow"
	add_child(bag_window)
	bag_window.setup(run, dungeon)
	bag_window.closed.connect(_capture_mouse)
	note_reader = NoteReader.new()
	note_reader.name = "NoteReader"
	note_reader.layer = bag_window.layer
	add_child(note_reader)
	note_reader.closed.connect(_capture_mouse)
	dungeon.note_found.connect(note_reader.open)
	# New items and achievements: their window comes while the bag is open (else only a melody).
	var popup_layer := CanvasLayer.new()
	popup_layer.name = "UnlockLayer"
	popup_layer.layer = bag_window.layer + 1
	add_child(popup_layer)
	unlock_popup = UnlockPopup.new()
	unlock_popup.name = "UnlockPopup"
	popup_layer.add_child(unlock_popup)
	bag_window.visibility_changed.connect(_show_unlocks_in_bag)
	run.unlocked.connect(func(_id: String) -> void: _show_unlocks_in_bag.call_deferred())
	run.achievement_reached.connect(func(_id: String) -> void: _show_unlocks_in_bag.call_deferred())
	if dungeon.guide:
		guide = DungeonGuide.new()
		guide.name = "Guide"
		add_child(guide)
		guide.setup(dungeon, player, run, hud, bag_window)
	if OS.is_debug_build():
		admin_menu = AdminMenu.new()
		admin_menu.name = "AdminMenu"
		add_child(admin_menu)
		admin_menu.setup(run, dungeon, player)
		admin_menu.closed.connect(_capture_mouse)
	run.died.connect(_on_died)
	dungeon.trapdoor_entered.connect(_on_trapdoor_entered)
	dungeon.exit_entered.connect(_ask_flee)
	dungeon.rope_grabbed.connect(_on_rope_grabbed)
	dungeon.escape_read.connect(_on_escape_read)
	dungeon.escape_rope_grabbed.connect(_on_escape_rope_grabbed)
	pause_menu.resumed.connect(_capture_mouse)
	# Aspect ratio of the world (settings, e.g. 4:3 stretched); also when the window changes.
	get_viewport().size_changed.connect(fit_view)
	Game.aspect_changed.connect(fit_view)
	fit_view()
	_capture_mouse()


## The 3D view gets the aspect ratio from the settings (DisplaySettings.view_fit): it is drawn
## that wide and stretched sideways over the whole screen, like "4:3 gestreckt" in CS2; the HUD too.
func fit_view() -> void:
	var view: SubViewportContainer = $View
	var area: Vector2 = get_viewport().get_visible_rect().size
	var fit: Array[Vector2] = DisplaySettings.view_fit(area, DisplaySettings.get_aspect())
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.position = Vector2.ZERO
	view.scale = fit[1]
	view.size = fit[0]
	# The HUD is stretched the same way (as in CS2).
	hud.fit_screen(fit[0], fit[1])


func _capture_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		player.look((event as InputEventMouseMotion).screen_relative)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or _leaving:
		return
	if event.is_action_pressed(Controls.PAUSE):
		get_viewport().set_input_as_handled()
		pause_menu.open(Game.run)
	elif event.is_action_pressed(Controls.TEST_ROOM) and admin_menu != null:
		get_viewport().set_input_as_handled()
		admin_menu.open()
	elif event.is_action_pressed(Controls.BAG):
		get_viewport().set_input_as_handled()
		bag_window.open()
	elif event.is_action_pressed(Controls.TALK) and dungeon.near_merchant():
		get_viewport().set_input_as_handled()
		bag_window.open(true)
	elif event.is_action_pressed(Controls.TALK) and dungeon.extra_rooms.near_altar():
		# F at the Blutaltar: the bag opens as the altar's window (blood or loot).
		get_viewport().set_input_as_handled()
		bag_window.open_altar()
	elif event.is_action_pressed(Controls.TALK) and dungeon.chests.interact():
		# F also opens the chest or locked door the player stands at.
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(Controls.MAP):
		get_viewport().set_input_as_handled()
		hud.toggle_map()
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Clicked back into the window after alt-tab.
		_capture_mouse()


## While the bag (Tab) is open: the windows of what was unlocked meanwhile.
func _show_unlocks_in_bag() -> void:
	if unlock_popup == null:
		return
	if bag_window.visible:
		unlock_popup.show_pending()
	else:
		unlock_popup.put_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not get_tree().paused and not _leaving and is_node_ready():
		pause_menu.open(Game.run)


func _on_died() -> void:
	_leaving = true
	player.controls_enabled = false
	if bag_window.visible:
		bag_window.close()
	# Dead: the coins and everything outside the safe places are lost.
	# Counted: after the second death Egon shows the potions (data/potions.json unlock_deaths).
	MetaState.add_death()
	# Unlocks by dying (not shown here: the shop shows them, Progress.take_fresh).
	if Game.run.record_progress:
		Progress.add_count("deaths")
		if Game.run.last_hit_cause in ["trap", "bomb"]:
			Progress.add_count("deaths_" + Game.run.last_hit_cause)
		elif Game.run.last_hit_cause == "lava":
			Progress.add_count("deaths_trap")
	# For the death summary: what is lost (everything outside the safe place) and what killed.
	_count_losses(Game.run)
	MetaState.set_last_death_cause(Game.run.last_hit_cause)
	_end_day(Game.run.bag.lose_unsafe())
	await get_tree().create_timer(DEATH_DELAY, false).timeout
	end_screen.open(Game.run, false)


## The run is over and a new day begins: EXP, Egon's contract (Contracts.settle), then `kept` (bag
## places) comes home (MetaState.end_run).
func _end_day(kept: Array[Dictionary]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	Game.run.levels_gained = MetaState.add_exp(Game.run.exp_earned)
	Game.run.contract_result = Contracts.settle(Game.run.contract, kept)
	if not Game.run.depth.is_empty():
		MetaState.note_depth(Game.run.floor_index + 1)
	MetaState.end_run(0, kept, rng)


## Counts what the player loses at death: loot pieces and gold outside the safe place.
func _count_losses(run: RunState) -> void:
	run.lost_loot = 0
	run.lost_gold = 0
	for i in run.bag.places.size():
		if run.bag.is_safe(i):
			continue
		var place: Dictionary = run.bag.places[i]
		if String(place.get("id", "")) == Bag.GOLD:
			run.lost_gold += int(place.get("count", 0))
		else:
			run.lost_loot += 1


## The ladder in the start room: the game stops and asks.
func _ask_flee() -> void:
	if _leaving or get_tree().paused:
		return
	if _flee_question == null:
		_flee_question = ConfirmationDialog.new()
		_flee_question.process_mode = Node.PROCESS_MODE_ALWAYS
		_flee_question.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_flee_question.title = Language.translate("Ausgang")
		_flee_question.dialog_text = Language.translate("Aus dem Dungeon flüchten? Du nimmst alles mit, was du trägst.")
		_flee_question.ok_button_text = Language.translate("Flüchten")
		_flee_question.cancel_button_text = Language.translate("Weiterkämpfen")
		_flee_question.confirmed.connect(_flee)
		_flee_question.canceled.connect(_on_flee_canceled)
		add_child(_flee_question)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_flee_question.popup_centered()


func _on_flee_canceled() -> void:
	get_tree().paused = false
	_capture_mouse()


## Out of the dungeon alive: like a win, the coins and the whole bag come home.
func _flee() -> void:
	_leaving = true
	player.controls_enabled = false
	_end_day(Game.run.bag.contents())
	end_screen.open(Game.run, false, true)


## An escape scroll was read (Dungeon.use_from_bag): out at once like at the ladder (no fade, so
## nothing can hit in between): the coins and the whole bag come home.
func _on_escape_read() -> void:
	if _leaving:
		return
	_leaving = true
	player.controls_enabled = false
	if bag_window.visible:
		bag_window.close()
	AudioManager.play_sound("portal", 1.3)
	AudioManager.play_sound("crystal_chime", 0.8)
	_end_day(Game.run.bag.contents())
	end_screen.open(Game.run, false, true)


## An escape rope from the bag (Dungeon.use_from_bag "rope"): the player climbs out like at the
## rope after the first boss (no errand, no achievement); the coins and the whole bag come home.
func _on_escape_rope_grabbed() -> void:
	if _leaving or Game.run.is_dead():
		return
	_leaving = true
	if bag_window.visible:
		bag_window.close()
	await dungeon.climb_rope(dungeon.get_escape_rope())
	if not is_inside_tree():
		return
	await hud.fade_out(0.6)
	_end_day(Game.run.bag.contents())
	end_screen.open(Game.run, false, false, true)


func get_flee_question() -> ConfirmationDialog:
	return _flee_question


## The rope after the very first boss (Egon's errand, data/meta.json ruby_quest): the player
## climbs out, the achievement comes, the day ends and everything carried comes home.
func _on_rope_grabbed() -> void:
	if _leaving:
		return
	_leaving = true
	if bag_window.visible:
		bag_window.close()
	MetaState.finish_rope()
	if Progress.unlock_achievement(String(Content.meta("ruby_quest").get("achievement", ""))):
		hud.show_achievement(String(Content.meta("ruby_quest").get("achievement", "")))
	await dungeon.climb_rope()
	if not is_inside_tree():
		return
	await hud.fade_out(0.6)
	_end_day(Game.run.bag.contents())
	end_screen.open(Game.run, false, false, true)


func _on_trapdoor_entered(final: bool) -> void:
	if _leaving:
		return
	_leaving = true
	player.controls_enabled = false
	if final:
		if Game.run.record_progress:
			Game.run.announce(Progress.add_win(Game.run.time))
			MetaState.win_dungeon(Content.dungeon_id())
		# Made it out: the coins and the whole bag come home.
		Game.run.note("win")
		if Game.run.hits_this_floor == 0:
			Game.run.note("floor_clean")
		_end_day(Game.run.bag.contents())
		end_screen.open(Game.run, true)
		return
	AudioManager.play_sound("door", 0.6)
	await hud.fade_out(0.6)
	Game.next_floor()

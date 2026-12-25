class_name MerchantShop
extends Control
## Egon's shop between the days (after the intro, "Weiter", after every run). Layout like the
## sketch of the developer: top Egon's table (a grid, ItemBoard: every piece covers its cells,
## price in the corner), right of it the lever with today's price below, left two tabs
## (Ausrüstung: the hero with his equipment, HeroPanel; Inventar: the bag of the next run with its
## backpacks and the safe place, BackpackBoard), bottom the stash (a grid 5 × 4, MetaState.stash;
## what has no room lies beside it under "Kein Platz"), in the middle Egon's speech window
## (DialogBox), Egon himself on the right, small icon buttons in the bottom right corner
## (name in the tooltip; from the right: Hauptmenü, Dungeons, Skills, Quests, Erfolge).
##   Lever: MetaState.pull_lever (first pull of a day free, then dearer); the table flips over.
##   Click on goods: buy (MetaState.buy). Click on gear in the stash: put it on (equip), click on
##   a backpack: attach it (attach_backpack_anywhere), click on a hero place: take it off.
##   Drag and drop in the stash: move (move_in_stash), R or the right mouse button while dragging
##   turns. A backpack from the stash onto the Inventar tab: attach it there; an attached one back
##   into the stash: take it off (detach_backpack).
##   The money box (Dose, bottom right): all gold at home is in it (also the number at the top
##   left). "120/200" above it, green up to the limit, red above it (then Egon may help himself,
##   MetaState.roll_theft). Only shown: buying pays from it, selling fills it.
##   Drag and drop: from the table into the stash = buy (on that cell), from the stash onto the
##   table = sell (MetaState.sell), from the stash onto a hero place = put on, from a hero place
##   into the stash = take off. While dragging the picture is under the mouse and the cells or
##   places below show green (it goes there) or red.
##   Top right only the word "Quest": with the mouse over it (also while dragging) the quest place
##   pops up below it; drag the stone of an open quest there or onto the word
##   (MetaState.deliver_quest); Egon talks, pays, and moves on with his shop (MetaState.location:
##   another background).
##   "Quests" (icon, bottom right; badge "!" when a quest can be handed in): the quest window.
##   "Skills" (icon, bottom right; badge = waiting skill points): the skill tree (SkillTreeWindow); the day, the player level and the
##   EXP at the top left.
##   "Dungeons" (icon, bottom right): the dungeon board; "Betreten" starts the run at once, as the
##   character of the weapon on the hero (MetaState.run_character), no choice window.
## First visit (MetaState.tutorial_done false): Egon shows everything himself: he pulls the lever,
## his gifts (data/shop.json tutorial) shine, he buys them, they land in the inventory, he puts
## them on the hero, then he sends you off: the dungeon board opens and cannot be closed.
## Egon's potion show (MetaState.potion_tour_due: after the second death in the dungeon): he is
## worried for a moment, turns the table once (only a potion on it), gives the potion away, it
## flies into the inventory and from there into the potion place under the hero. From then on
## potions can come on the table (ShopGoods.roll).
## Egon's ruby (MetaState.ruby_due: after climbing out at the rope of the first boss): the ruby
## shines in the inventory and flies over to Egon (MetaState.deliver_ruby); without one he asks
## for it again (until one comes home).
## Egon's backpack show (MetaState.backpack_tour_due: the first backpack lies in the stash, none
## attached): on opening, after learning a skill or a trade that brought it; his hand drags it
## from the stash onto the bag (EgonScenes.run_backpack_tour).
## Containers (data/containers.json) lie in the stash: a click opens one in its own window
## (ContainerWindow, several at once, moved by its title bar); drag a piece onto a container or one of its places = put it in, a place into the
## stash = take one out (StashContainers.container_put / container_take).
## P (only in debug builds, started from the editor): the admin menu of the shop (ShopAdminMenu).
## All rules live in MetaState / ShopGoods; this screen only shows them and plays the animations.

const MERCHANT: Texture2D = preload("res://assets/sprites/npcs/black_market_dealer.png")
const LEVER_UP: Texture2D = preload("res://assets/sprites/fortress/lever_up.png")
const LEVER_DOWN: Texture2D = preload("res://assets/sprites/fortress/lever_down.png")
const BOX_ICON: String = "res://assets/sprites/props/chest.png"
const BOX_SAFE := Color(0.45, 0.9, 0.45)
const BOX_DANGER := Color(1.0, 0.4, 0.35)
const CAVE_SHADE := Color(0.45, 0.4, 0.4)
const GOLD_COLOR := Color(1, 0.86, 0.35)
const SCREEN := Vector2(640, 360)
const TABLE_CELL: float = 20.0
const STASH_CELL: float = 26.0
## Rows of the stash shown at once; more rows (trades.json stash_rows) scroll.
const STASH_VISIBLE_ROWS: int = 5
## Width the stash grid may take (with its scroll bar); a wider stash gets smaller cells.
const STASH_ROOM_W: float = 236.0
## Room for the bag and its backpacks in the Inventar tab (the cells shrink to fit).
const BAG_ROOM := Vector2(212, 140)
## Where the things right of the wide left column start.
const MIDDLE_X: float = 244.0
const BUTTON_Y: float = 334.0
## The icon buttons in the bottom right corner (main menu, dungeons, skills, quests, achievements).
const BAR_BUTTON_SIZE := Vector2(24, 22)
const BAR_GAP: float = 3.0
## Where the next icon button of the bar ends (they are made from the right).
var _bar_left: float = SCREEN.x - 6.0
const MERCHANT_SCALE: float = 3.0
const LEVER_SCALE: float = 1.6
## Egon (bottom right, his feet behind the buttons) and the money box above him.
const MERCHANT_AT := Vector2(500, 190)
const MONEY_BOX_AT := Vector2(512, 100)
## Top of the stash panel (under the table; the speech window is a bubble at Egon now).
const STASH_Y: float = 122.0
const FADE_TIME: float = 0.5
const FLY_TIME: float = 0.45
const FLIP_TIME: float = 0.18

var _frame: Control
var _table_panel: PanelContainer
var _table_board: ItemBoard
var _stash_panel: PanelContainer
var _stash_board: ItemBoard
## Holds the stash board; scrolls up and down once the stash has more rows than STASH_VISIBLE_ROWS.
var _stash_scroll: ScrollContainer
## Pieces of the stash without room in the grid ("Kein Platz"), as single places.
var _overflow: HFlowContainer
## The column "Kein Platz" with _overflow (hidden while nothing lies there).
var _overflow_column: VBoxContainer
var _overflow_slots: Dictionary[int, ShopSlot] = {}
var _hero: HeroPanel
var _hero_stats: HeroStats
## The open containers of the stash (click on one; ContainerWindow): container uid -> its window.
var _container_windows: Dictionary = {}
## Left: the tabs Ausrüstung / Inventar.
var _equipment_tab: Button
var _inventory_tab_button: Button
var _inventory_tab: PanelContainer
## The Tausch tab: loot against containers, backpacks … (TradePanel, data/trades.json).
var _trade_tab_button: Button
var _trade_panel: TradePanel
var _backpack_board: BackpackBoard
## "Rucksäcke 1/2" over the bag: attached / allowed (MetaState.backpack_limit).
var _backpack_count: Label
## The safe place of the bag at home (an ItemBoard in its own coordinates, Bag.SAFE_ORIGIN).
var _safe_board: ItemBoard
## "Alles einlagern" and its tick "auch sicherer Platz" (Inventar tab).
var _store_all_button: Button
var _store_safe_box: CheckBox
var _lever: TextureButton
var _lever_price: Label
var _chance_bar: ChanceBar
## Egon's scenes (tour, potion show, ruby) and his talking: EgonScenes.
var egon: EgonScenes
var _box_panel: Control
var _quest_panel: Control
## The word "Quest" top right (hover = _quest_popup shows) and the popup with the quest place.
var _quest_title: Label
var _quest_popup: PanelContainer
var _quest_slot: ShopSlot
var _quest_label: Label
var _quest_window: QuestWindow
var _quests_button: Button
## "Aufträge": the daily contracts (ContractWindow, Contracts).
var _contract_window: ContractWindow
var _contracts_button: Button
var _notes_window: NotesWindow
var _notes_button: Button
## "Erfolge" (bottom right, left of Quests): the achievements page (AchievementsWindow).
var _achievements_button: Button
var _achievements: AchievementsWindow
## Right click menu on a piece (ItemMenu) and the window "Untersuchen" (ItemInfoWindow); the piece
## the menu is for: _menu_from ("stash" or "bag") and _menu_index.
var _item_menu: ItemMenu
var _item_info: ItemInfoWindow
var _menu_from: String = ""
var _menu_index: int = -1
var _cave: TextureRect
var _location: Label
var _day: Label
var _dialog: DialogBox
var _merchant: TextureRect
var _menu_button: Button
var _dungeons_button: Button
var _board: DungeonBoard
var _skills_button: Button
var _box_slot: ShopSlot
var _box_label: Label
var _box_warning: Label
var _skill_window: SkillTreeWindow
var _black: ColorRect
## "Freigeschaltet: …" at the top for unlocks the run did not show (Progress.take_fresh), one
## after another.
## The window for new items and achievements (UnlockPopup).
var _unlock_popup: UnlockPopup
## true while Egon does something by himself (tutorial, lever): clicks are ignored.
var _locked: bool = false
var _rng := RandomNumberGenerator.new()
## Under the stash: sorts it (T), right click changes how.
var _sort_button: Button
## "Alle Beute verkaufen" and whether Egon asked already (the next click sells).
var _sell_all_button: Button
var _sell_all_asked: bool = false
## "Heute verdient: …" over Egon after coming home (show_day_earned).
var _earned_label: Label
## Buying back: one place per remembered sale (StashComfort.sold_today).
var _buy_back_slots: Array[ShopSlot] = []
## One line of keys at the bottom (can be switched off in the settings).
var _key_help: Label
## The set buttons under the hero (shown with the hero).
var _gear_sets: HBoxContainer
## Readiness check before a run: warned once for this visit (the second click goes).
var _ready_warned: bool = false
## The lever question was asked (lever_warning); the next pull goes.
var _lever_warned: bool = false
## Egon at his place (quests.json locations "egon"): where his picture stands, his gimmick
## (shiver, sweat, mosquitoes, sneeze) and its timer and little helpers (mosquitoes, drops).
var _merchant_base: Vector2 = Vector2.ZERO
var _gimmick: String = ""
var _gimmick_wait: float = 3.0
var _gimmick_time: float = 0.0
var _gimmick_bits: Array[ColorRect] = []
## Chance that a lever pull brings a line of Egon's place instead of the usual one.
const PLACE_LINE_CHANCE: float = 0.35
const CHATTER := {"wave": "square", "freq": 900, "slide": 1.0, "length": 0.03, "noise": 0.4, "vibrato": 0, "repeat": 6, "gap": 0.04}
const SLAP := {"wave": "noise", "freq": 1200, "slide": 0.5, "length": 0.06, "noise": 1.0, "vibrato": 0}
const SNEEZE := {"wave": "noise", "freq": 2200, "slide": 0.4, "length": 0.3, "noise": 0.9, "vibrato": 0.2}
## P (only in debug builds): the admin menu for testing (ShopAdminMenu), null otherwise.
var admin_menu: ShopAdminMenu = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	_build()
	_refresh()
	# The shop opens on the Inventar tab (Egon's tours switch to the hero themselves).
	_show_tab("inventory")
	if OS.is_debug_build():
		admin_menu = ShopAdminMenu.new()
		admin_menu.name = "ShopAdminMenu"
		add_child(admin_menu)
		admin_menu.setup(self)
	AudioManager.play_music("title")
	create_tween().tween_property(_black, "modulate:a", 0.0, FADE_TIME)
	egon = EgonScenes.new()
	egon.name = "EgonScenes"
	add_child(egon)
	egon.setup(self)
	# What the runs since the last visit brought (gold and the worth of the new loot).
	var day_earned: Dictionary = MetaState.take_day_earned()
	var earned: int = int(day_earned.get("gold", 0))
	var contract_result: Dictionary = Contracts.take_result()
	if not MetaState.tutorial_done():
		egon.run_tutorial()
	elif MetaState.ruby_due():
		egon.run_ruby()
	elif MetaState.potion_tour_due():
		egon.run_potion_tour()
	elif MetaState.backpack_tour_due():
		egon.run_backpack_tour()
	elif not MetaState.broken_relic().is_empty():
		_bark("relic_broken")
		MetaState.clear_broken_relic()
	elif not _new_quest().is_empty():
		_announce_quest(_new_quest())
	elif not contract_result.is_empty():
		_bark("contract_won" if bool(contract_result["won"]) else ("contract_lost" if int(contract_result["stake"]) > 0 else "contract_failed"))
	elif _contracts_new():
		_bark("contracts_new")
		MetaState.write_value("contracts_told", true)
		MetaState.save_game()
	elif MetaState.is_dungeon_open(Content.ENDLESS) and not bool(MetaState.read_value("depth_told", false)):
		_bark("depth_new")
		MetaState.write_value("depth_told", true)
		MetaState.save_game()
	elif not SecretNotes.excuse_due().is_empty():
		_dialog.bark(SecretNotes.take_excuse(SecretNotes.excuse_due()))
	elif MetaState.take_depth_news():
		_bark("depth_record")
	elif not MetaState.last_death_cause().is_empty():
		_dialog.bark(death_line(MetaState.last_death_cause()))
	elif earned >= int(_day_earned_rules().get("greedy_from", 0)) and earned > 0:
		_bark("earned")
	# Egon comments a death only at the next visit.
	MetaState.set_last_death_cause("")
	show_day_earned(earned, int(day_earned.get("days", 1)))


# --- Building ---------------------------------------------------------------------

func _build() -> void:
	var cave := TextureRect.new()
	_cave = cave
	cave.texture = _location_background()
	cave.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cave.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cave.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cave.modulate = CAVE_SHADE
	cave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cave)
	# Everything else on a 640x360 frame in the middle (wider windows only show more cave).
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_CENTER)
	_frame.offset_left = -SCREEN.x / 2.0
	_frame.offset_top = -SCREEN.y / 2.0
	_frame.offset_right = SCREEN.x / 2.0
	_frame.offset_bottom = SCREEN.y / 2.0
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	var merchant := TextureRect.new()
	merchant.texture = MERCHANT
	merchant.size = MERCHANT.get_size()
	merchant.scale = Vector2.ONE * MERCHANT_SCALE
	merchant.position = MERCHANT_AT
	merchant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(merchant)
	_merchant = merchant
	_merchant_base = merchant.position
	_apply_place_look()

	_day = _label("", 14, Color.WHITE)
	_day.position = Vector2(10, 6)
	_frame.add_child(_day)
	# Under the day: where Egon's shop stands. The gold is shown only on the money box (Dose).
	_location = _label("", 11, Color(0.8, 0.75, 0.7))
	_location.name = "Location"
	_location.position = Vector2(10, 26)
	_frame.add_child(_location)

	_hero = HeroPanel.new()
	_hero.position = Vector2(8, 66)
	_hero.slot_clicked.connect(_on_hero_slot_clicked)
	_hero.drag_for = _hero_drag
	_hero.judge_for = _hero_judge
	_hero.drop_for = _hero_drop
	_frame.add_child(_hero)
	# The values of the next run, right of the hero (Glück with its "(?)").
	_hero_stats = HeroStats.new()
	_hero_stats.name = "HeroStats"
	_hero_stats.position = Vector2(8, 66)
	_frame.add_child(_hero_stats)
	(func() -> void: _hero_stats.position = _hero.position + Vector2(_hero.size.x + 3, 0)).call_deferred()
	_build_gear_sets()
	_build_tabs()

	_table_panel = _panel(Vector2(MIDDLE_X, 10))
	_table_board = ItemBoard.new()
	_table_board.name = "TableBoard"
	_table_board.cell_px = TABLE_CELL
	_table_board.show_price = true
	_table_board.drag_from = "table"
	_table_board.accepts = func(data: Dictionary) -> bool: return String(data.get("from", "")) in ["stash", "bag"]
	_table_board.judge = _table_judge
	_table_board.dropped.connect(_on_table_dropped)
	_table_board.clicked.connect(_on_table_clicked)
	var table_column := VBoxContainer.new()
	table_column.add_theme_constant_override("separation", 2)
	_table_panel.add_child(table_column)
	var table_title := _label(Language.translate("Egons Tisch"), 11, Color(1, 0.86, 0.55))
	table_title.add_theme_constant_override("outline_size", 0)
	table_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	table_title.tooltip_text = Language.translate("Klick: kaufen · ins Lager ziehen: kaufen · aus dem Lager hierher ziehen: verkaufen")
	table_title.mouse_filter = Control.MOUSE_FILTER_STOP
	table_column.add_child(table_title)
	table_column.add_child(_table_board)

	_lever = TextureButton.new()
	_lever.name = "Lever"
	_lever.texture_normal = LEVER_UP
	_lever.texture_pressed = LEVER_DOWN
	_lever.ignore_texture_size = true
	_lever.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_lever.size = LEVER_UP.get_size() * LEVER_SCALE
	_lever.position = Vector2(441, 30)
	_lever.focus_mode = Control.FOCUS_NONE
	_lever.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_lever.pressed.connect(_on_lever_pressed)
	_frame.add_child(_lever)
	_lever_price = _label("", 12, GOLD_COLOR)
	_lever_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lever_price.position = Vector2(410, 30 + LEVER_UP.get_size().y * LEVER_SCALE)
	_lever_price.size = Vector2(88, 16)
	_frame.add_child(_lever_price)
	_chance_bar = ChanceBar.new()
	_chance_bar.name = "ChanceBar"
	_chance_bar.position = Vector2(420, 8)
	_chance_bar.size = Vector2(82, 20)
	_frame.add_child(_chance_bar)
	_build_quest_place()
	_build_money_box()

	_build_stash()

	# Egon speaks in a bubble beside his head (click or X closes it; SpeechBubble).
	var bubble := SpeechBubble.new()
	bubble.anchor = Vector2(_merchant_base.x + 46, BUTTON_Y - 4)
	bubble.tail_target = _merchant_base + Vector2(62, 50)
	_dialog = bubble
	_frame.add_child(_dialog)
	_dialog.hide()

	# Small icon buttons in the bottom right corner (the name in the tooltip), from the right:
	# main menu, dungeons, skills, quests, achievements. A badge shows waiting skill points / "!".
	_menu_button = _bar_button("MenuButton", "res://assets/ui/kit/icon_menu.png", Language.translate("Hauptmenü"))
	_menu_button.pressed.connect(Game.to_main_menu)
	_dungeons_button = _bar_button("DungeonsButton", "res://assets/ui/kit/icon_dungeons.png", Language.translate("Dungeons"))
	_dungeons_button.pressed.connect(_open_board)
	_skills_button = _bar_button("SkillsButton", "res://assets/ui/kit/icon_skills.png", Language.translate("Skills"))
	_skills_button.pressed.connect(_open_skills)
	_quests_button = _bar_button("QuestsButton", "res://assets/ui/kit/icon_quests.png", Language.translate("Quests"))
	_quests_button.pressed.connect(_open_quests)
	# From a certain day on (Contracts.unlocked); before, the place stays free.
	_contracts_button = _bar_button("ContractsButton", "res://assets/ui/kit/icon_contracts.png", Language.translate("Aufträge"))
	_contracts_button.pressed.connect(_open_contracts)
	_achievements_button = _bar_button("AchievementsButton", "res://assets/ui/kit/icon_achievements.png", Language.translate("Erfolge"))
	_achievements_button.pressed.connect(_open_achievements)
	# Only once a note was found in a dungeon (SecretNotes).
	_notes_button = _bar_button("NotesButton", String(SecretNotes.rules().get("icon", "")), Language.translate("Zettel"))
	_notes_button.pressed.connect(_open_notes)
	# Key help along the bottom (settings: "Tastenhilfe anzeigen").
	_key_help = _label(Language.translate("Rechtsklick: Menü · Strg+Rechtsklick: verkaufen · Strg+Klick: ins Lager / ins Inventar · R: drehen · T: sortieren"), 11, Color(0.75, 0.7, 0.65))
	_key_help.name = "KeyHelp"
	_key_help.add_theme_constant_override("outline_size", 0)
	_key_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Left of the icon buttons, under the stash.
	_key_help.position = Vector2(30, BUTTON_Y + 6)
	_key_help.size = Vector2(_bar_left - 34, 10)
	# Some languages need more room than there is beside the icon buttons: smaller then.
	var help_font: Font = _key_help.get_theme_default_font()
	if help_font and help_font.get_string_size(_key_help.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > _key_help.size.x:
		_key_help.add_theme_font_size_override("font_size", 8)
	_key_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_help.visible = BagWindow.key_help_on()
	_frame.add_child(_key_help)
	# The quest popup over everything else on the frame (drawn last, gets the mouse first).
	_frame.move_child(_quest_popup, -1)

	var windows := CanvasLayer.new()
	add_child(windows)
	_board = DungeonBoard.new()
	_board.hide()
	_board.entered.connect(_on_dungeon_entered)
	windows.add_child(_board)
	_skill_window = SkillTreeWindow.new()
	_skill_window.hide()
	_skill_window.learned.connect(func(_id: String) -> void:
		_refresh()
		_check_backpack_tour())
	windows.add_child(_skill_window)
	_quest_window = QuestWindow.new()
	_quest_window.hide()
	_quest_window.deliver_requested.connect(func(index: int, from_bag: bool) -> void:
		_quest_window.hide()
		_deliver(index, from_bag))
	windows.add_child(_quest_window)
	_contract_window = ContractWindow.new()
	_contract_window.hide()
	_contract_window.taken.connect(func(stake: int) -> void:
		_refresh()
		_bark("contract_staked" if stake > 0 else "contract_taken"))
	_contract_window.given_back.connect(func() -> void:
		_refresh()
		_bark("contract_back"))
	windows.add_child(_contract_window)
	_notes_window = NotesWindow.new()
	_notes_window.hide()
	windows.add_child(_notes_window)
	_achievements = AchievementsWindow.new()
	windows.add_child(_achievements)
	# Right click on a piece: its menu, and the window of "Untersuchen".
	_item_info = ItemInfoWindow.new()
	windows.add_child(_item_info)
	_item_menu = ItemMenu.new()
	_item_menu.chosen.connect(_on_item_menu)
	windows.add_child(_item_menu)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 10
	add_child(fade_layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_black)


## Left above the hero: the tabs Inventar (open when the shop opens), Ausrüstung and Tausch; the Inventar tab shows the bag of the
## next run (BackpackBoard) and the safe place.
func _build_tabs() -> void:
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(8, 46)
	tabs.add_theme_constant_override("separation", 2)
	_frame.add_child(tabs)
	# Inventar first: it is the tab that is open when the shop opens.
	_inventory_tab_button = _tab_button(Language.translate("Inventar"), "inventory")
	_inventory_tab_button.name = "InventoryTab"
	tabs.add_child(_inventory_tab_button)
	_equipment_tab = _tab_button(Language.translate("Ausrüstung"), "equipment")
	tabs.add_child(_equipment_tab)
	_trade_tab_button = _tab_button(Language.translate("Tausch"), "trade")
	_trade_tab_button.name = "TradeTab"
	tabs.add_child(_trade_tab_button)
	_trade_panel = TradePanel.new()
	_trade_panel.position = Vector2(8, 66)
	_trade_panel.trade_requested.connect(_on_trade_requested)
	_frame.add_child(_trade_panel)
	_inventory_tab = _panel(Vector2(8, 66))
	_inventory_tab.name = "InventoryPanel"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	_inventory_tab.add_child(column)
	var title := _label(Language.translate("Inventar: das nimmst du mit in den Dungeon"), 11, Color(1, 0.86, 0.55))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	_backpack_count = _label("", 11, BOX_SAFE)
	_backpack_count.name = "BackpackCount"
	_backpack_count.add_theme_constant_override("outline_size", 0)
	_backpack_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_backpack_count.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_backpack_count)
	_backpack_board = BackpackBoard.new()
	_backpack_board.name = "BackpackBoard"
	_backpack_board.cell_px = _bag_cell()
	_backpack_board.changed.connect(_refresh)
	_backpack_board.sell_clicked.connect(quick_sell_from_bag)
	_backpack_board.menu_clicked.connect(open_item_menu.bind("bag"))
	_backpack_board.quick_clicked.connect(quick_to_stash)
	_backpack_board.clicked.connect(_on_bag_clicked)
	column.add_child(_backpack_board)
	var safe_title := _label(Language.translate("Sicherer Platz: bleibt, wenn du stirbst"), 11, Color(1.0, 0.78, 0.3))
	safe_title.add_theme_constant_override("outline_size", 0)
	column.add_child(safe_title)
	_safe_board = ItemBoard.new()
	_safe_board.name = "SafeBoard"
	_safe_board.cell_px = _bag_cell()
	_safe_board.drag_from = "bag"
	_safe_board.accepts = func(data: Dictionary) -> bool: return not BackpackBoard.dragged_loot(data).is_empty()
	_safe_board.judge = func(data: Dictionary, cell: Vector2i, _rot: bool) -> int:
		return 1 if BackpackBoard.loot_allowed(data, cell + Bag.SAFE_ORIGIN) else 0
	_safe_board.dropped.connect(func(data: Dictionary, cell: Vector2i, _rot: bool) -> void:
		if BackpackBoard.ask_split(self, data, cell + Bag.SAFE_ORIGIN, _after_split):
			return
		AudioManager.play_sound("pickup" if BackpackBoard.drop_loot(data, cell + Bag.SAFE_ORIGIN) else "denied", 1.2)
		_refresh())
	_safe_board.right_clicked.connect(open_item_menu.bind("bag"))
	_safe_board.sell_clicked.connect(quick_sell_from_bag)
	_safe_board.quick_clicked.connect(quick_to_stash)
	_safe_board.clicked.connect(_on_bag_clicked)
	# Beside the safe place: "Alles einlagern" (the whole inventory into the stash; the safe place
	# only with the tick, remembered in the settings).
	var safe_row := HBoxContainer.new()
	safe_row.add_theme_constant_override("separation", 10)
	column.add_child(safe_row)
	safe_row.add_child(_safe_board)
	var store_row := HBoxContainer.new()
	store_row.add_theme_constant_override("separation", 4)
	store_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	safe_row.add_child(store_row)
	_store_all_button = Button.new()
	_store_all_button.name = "StoreAllButton"
	_store_all_button.text = Language.translate("Alles einlagern")
	_store_all_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_store_all_button.focus_mode = Control.FOCUS_NONE
	_store_all_button.add_theme_font_size_override("font_size", 11)
	_store_all_button.tooltip_text = Language.translate("Legt alles aus dem Inventar ins Lager (den sicheren Platz nur mit Haken)")
	_store_all_button.pressed.connect(store_all)
	store_row.add_child(_store_all_button)
	_store_safe_box = CheckBox.new()
	_store_safe_box.name = "StoreSafeBox"
	_store_safe_box.text = Language.translate("auch sicherer Platz")
	_store_safe_box.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_store_safe_box.focus_mode = Control.FOCUS_NONE
	_store_safe_box.add_theme_font_size_override("font_size", 11)
	_store_safe_box.button_pressed = bool(WindowLayout.get_setting("shop", "store_safe", false))
	_store_safe_box.toggled.connect(func(on: bool) -> void: WindowLayout.set_setting("shop", "store_safe", on))
	store_row.add_child(_store_safe_box)
	# The long explanation as a tooltip on the title (keeps the tab tidy).
	title.tooltip_text = Language.translate("Beute aus dem Dungeon bleibt hier. Ins Lager ziehen, auf den Tisch ziehen (verkaufen) oder wieder mitnehmen. Rucksäcke aus dem Lager an den Rand ziehen (R dreht).")
	title.mouse_filter = Control.MOUSE_FILTER_STOP


## Cell size of the bag in the Inventar tab: the whole board fits into BAG_ROOM.
func _bag_cell() -> float:
	var area: Vector2i = BagLayout.board_rect().size
	return floorf(minf(BAG_ROOM.x / float(area.x), BAG_ROOM.y / float(area.y)))


func _tab_button(text: String, tab: String) -> Button:
	var button := Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(_show_tab.bind(tab))
	return button


## "equipment" (the hero), "inventory" (the bag of the next run) or "trade" (Egon's exchange).
func _show_tab(tab: String) -> void:
	_hero.visible = tab == "equipment"
	if _hero_stats:
		_hero_stats.visible = _hero.visible
	if _gear_sets:
		_gear_sets.visible = _hero.visible
	_inventory_tab.visible = tab == "inventory"
	_trade_panel.visible = tab == "trade"
	_equipment_tab.set_pressed_no_signal(tab == "equipment")
	_inventory_tab_button.set_pressed_no_signal(tab == "inventory")
	_trade_tab_button.set_pressed_no_signal(tab == "trade")
	if tab == "inventory":
		_refresh_bag()
	elif tab == "trade":
		_trade_panel.refresh()


func get_inventory_tab() -> PanelContainer:
	return _inventory_tab


func get_trade_panel() -> TradePanel:
	return _trade_panel


## The first backpack just came into the stash (a skill, a trade): Egon shows how it is attached.
## true if his show started.
func _check_backpack_tour() -> bool:
	if _locked or egon == null or not MetaState.backpack_tour_due():
		return false
	egon.run_backpack_tour()
	return true


## Tausch: Trades.trade; the new piece shines in the stash, Egon is pleased.
func _on_trade_requested(id: String) -> void:
	if _locked or not Trades.trade(id):
		AudioManager.play_sound("denied")
		return
	AudioManager.play_sound("unlock", 1.1)
	_bark("traded")
	_refresh()
	if _check_backpack_tour():
		return
	if Trades.piece_of(Trades.find(id)).is_empty():
		return
	var index: int = MetaState.stash().size() - 1
	_stash_board.set_glow(index, true)
	get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
		if is_instance_valid(_stash_board):
			_stash_board.set_glow(index, false))


func get_backpack_board() -> BackpackBoard:
	return _backpack_board


func _safe_size() -> Vector2i:
	var safe: Array = Content.meta("bag").get("safe", [2, 2])
	return Vector2i(int(safe[0]) + int(Skills.bonus("safe_slots")), int(safe[1]))


## The bag at home in the Inventar tab: the board with backpacks and loot, the safe place.
func _refresh_bag() -> void:
	_backpack_board.refresh()
	var attached: int = MetaState.backpacks().size()
	var limit: int = MetaState.backpack_limit()
	_backpack_count.text = Language.translate("Rucksäcke %d/%d") % [attached, limit]
	_backpack_count.add_theme_color_override("font_color", BOX_SAFE if attached < limit else GOLD_COLOR)
	_backpack_count.tooltip_text = Language.translate("So viele Rucksäcke kannst du anbauen. Mehr mit dem Skill Rucksack-Platz (höchstens 3).")
	var safe_pieces: Array = []
	for place: Dictionary in MetaState.bag_places():
		if int(place["x"]) >= Bag.SAFE_ORIGIN.x:
			var shifted: Dictionary = place.duplicate()
			shifted["x"] = int(place["x"]) - Bag.SAFE_ORIGIN.x
			shifted["y"] = int(place["y"]) - Bag.SAFE_ORIGIN.y
			safe_pieces.append(shifted)
		else:
			safe_pieces.append({})
	_safe_board.show_pieces(safe_pieces, _safe_size())


## Bottom: the stash grid and beside it what has no room ("Kein Platz").
func _build_stash() -> void:
	_stash_panel = _panel(Vector2(MIDDLE_X, STASH_Y))
	_stash_panel.name = "StashPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_stash_panel.add_child(row)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	row.add_child(column)
	# Header: "Lager" left, the small icons Sortieren and Alles verkaufen right.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	column.add_child(header)
	var title := _label(Language.translate("Lager"), 11, Color(1, 0.86, 0.55))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	_stash_board = ItemBoard.new()
	_stash_board.name = "StashBoard"
	_stash_board.cell_px = STASH_CELL
	_stash_board.drag_from = "stash"
	_stash_board.accepts = _stash_accepts
	_stash_board.judge = _stash_judge
	_stash_board.clicked.connect(_on_inventory_clicked)
	_stash_board.dropped.connect(_on_stash_dropped)
	_stash_board.lock_clicked.connect(_on_lock_clicked)
	_stash_board.quick_clicked.connect(quick_to_bag)
	_stash_board.right_clicked.connect(open_item_menu.bind("stash"))
	_stash_board.sell_clicked.connect(quick_sell_stash)
	_stash_board.show_sell_value = true
	_stash_scroll = ScrollContainer.new()
	_stash_scroll.name = "StashScroll"
	_stash_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_stash_scroll)
	_stash_scroll.add_child(_stash_board)
	_sort_button = _icon_button("SortButton", "res://assets/ui/kit/icon_sort.png")
	_sort_button.pressed.connect(sort_stash)
	_sort_button.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
			StashComfort.next_sort_mode()
			_refresh_sort_button())
	_refresh_sort_button()
	_sell_all_button = _icon_button("SellAllButton", "res://assets/ui/kit/icon_sell.png")
	_sell_all_button.pressed.connect(sell_all_loot)
	_refresh_sell_all_button()
	header.add_child(_sort_button)
	header.add_child(_sell_all_button)
	# Under the grid, only when something lies there: what has no room in the stash.
	var side := VBoxContainer.new()
	side.name = "OverflowColumn"
	side.add_theme_constant_override("separation", 2)
	column.add_child(side)
	_overflow_column = side
	var none := _label(Language.translate("Kein Platz"), 11, Color(1.0, 0.55, 0.45))
	none.add_theme_constant_override("outline_size", 0)
	none.tooltip_text = Language.translate("Hier liegt, was nicht ins Lager passt. Mach Platz oder verkauf es.")
	none.mouse_filter = Control.MOUSE_FILTER_STOP
	side.add_child(none)
	_overflow = HFlowContainer.new()
	_overflow.custom_minimum_size = Vector2(5 * STASH_CELL, 0)
	_overflow.add_theme_constant_override("h_separation", 3)
	_overflow.add_theme_constant_override("v_separation", 3)
	side.add_child(_overflow)


func get_hero_stats() -> HeroStats:
	return _hero_stats


func get_stash_board() -> ItemBoard:
	return _stash_board


func get_table_board() -> ItemBoard:
	return _table_board


## The open window of container `uid`; uid 0 = the window opened last. null = none open.
func get_container_window(uid: int = 0) -> ContainerWindow:
	if uid == 0:
		var all: Array[ContainerWindow] = container_windows()
		return all.back() if not all.is_empty() else null
	return _container_windows.get(uid, null) as ContainerWindow


## All open container windows, in the order they were opened.
func container_windows() -> Array[ContainerWindow]:
	var list: Array[ContainerWindow] = []
	for key: int in _container_windows:
		list.append(_container_windows[key] as ContainerWindow)
	return list


## Opens container `uid` in a new window (it is open already: closes it). Each new window starts
## right of the stash, a bit lower and further right than the one before, whole on the screen.
func toggle_container(uid: int) -> void:
	if _container_windows.has(uid):
		(_container_windows[uid] as ContainerWindow).close_box()
		return
	var window := ContainerWindow.new()
	window.name = "ContainerWindow_%d" % uid
	window.changed.connect(_refresh)
	window.raised.connect(_raise_container_window.bind(window))
	window.closed.connect(_forget_container_window.bind(uid, window))
	_frame.add_child(window)
	_container_windows[uid] = window
	window.show_box(uid)
	var step: float = 12.0 * float(_container_windows.size() - 1)
	window.reset_size()
	var at := Vector2(_stash_panel.position.x + _stash_panel.size.x + 4.0 + step, STASH_Y + step)
	window.position = window.keep_inside(at, Rect2(Vector2.ZERO, Vector2(SCREEN.x, BUTTON_Y)))
	_raise_container_window(window)


## Draws `window` over the other windows (the quest popup stays on top of all).
func _raise_container_window(window: ContainerWindow) -> void:
	if not is_instance_valid(window):
		return
	_frame.move_child(window, -1)
	_frame.move_child(_quest_popup, -1)


func _forget_container_window(uid: int, window: ContainerWindow) -> void:
	if _container_windows.get(uid) == window:
		_container_windows.erase(uid)
	window.queue_free()


## The stash takes pieces of the stash (also from "Kein Platz"), goods from the table (buy),
## what the hero wears (take off) and attached backpacks.
func _stash_accepts(data: Dictionary) -> bool:
	return String(data.get("from", "")) in ["stash", "table", "hero", "bag", "container"] or data.has("backpack")


## 1 = fits, 2 = swaps with one other piece, 0 = no.
func _stash_judge(data: Dictionary, cell: Vector2i, rot: bool) -> int:
	var own: Array[Dictionary] = MetaState.stash()
	var grid: Vector2i = MetaState.stash_grid()
	if data.has("backpack"):
		var piece: Dictionary = {"id": BackpackBoard.dragged_backpack(data), "backpack": true}
		return 1 if ItemGrid.fits(own, grid, piece, cell, rot) else 0
	if String(data.get("from", "")) == "table":
		var price: int = int((data["piece"] as Dictionary).get("price", 0))
		if price > MetaState.box():
			return 0
		return 1 if _fits_stack(own, data["piece"], cell) or ItemGrid.fits(own, grid, data["piece"], cell, rot) else 0
	if String(data.get("from", "")) in ["hero", "container"]:
		return 1 if ItemGrid.fits(own, grid, data["piece"], cell, rot) else 0
	if String(data.get("from", "")) == "bag":
		# Gold goes back onto the money box, never into the stash.
		if String((data["piece"] as Dictionary).get("id", "")) == Bag.GOLD:
			return 0
		var single: Dictionary = (data["piece"] as Dictionary).duplicate()
		for key: String in ["x", "y", "rot"]:
			single.erase(key)
		if MetaState.loot_stack(String(single.get("id", ""))) > 1 and _fits_stack(own, single, cell):
			return 1
		single["count"] = 1
		return 1 if ItemGrid.fits(own, grid, single, cell, rot) else 0
	var index: int = int(data.get("index", -1))
	if index < 0 or index >= own.size():
		return 0
	# Onto a container that takes it: in it goes.
	if _container_under(data, cell) >= 0:
		return 1
	# Onto a stack of the same loot with room (bombs): it fills up.
	if MetaState.stash_stack_at(own, cell, String(own[index].get("id", "")), index) >= 0:
		return 1
	if ItemGrid.fits(own, grid, own[index], cell, rot, [index]):
		return 1
	var under: Array[int] = []
	for c: Vector2i in ItemGrid.cells_of(own[index], cell, rot):
		if not Rect2i(Vector2i.ZERO, grid).has_point(c):
			return 0
		var other: int = ItemGrid.index_at(own, c)
		if other >= 0 and other != index and not under.has(other):
			under.append(other)
	return 2 if under.size() == 1 and ItemGrid.is_placed(own[index]) else 0


## true if loot `piece` (its whole count) fits onto the stack of the same loot on `cell`.
func _fits_stack(own: Array[Dictionary], piece: Dictionary, cell: Vector2i) -> bool:
	var id: String = String(piece.get("id", ""))
	if MetaState.loot_stack(id) <= 1:
		return false
	var at: int = MetaState.stash_stack_at(own, cell, id)
	return at >= 0 and int(own[at].get("count", 1)) + maxi(1, int(piece.get("count", 1))) <= MetaState.loot_stack(id)


func _on_stash_dropped(data: Dictionary, cell: Vector2i, rot: bool) -> void:
	if _locked:
		return
	# Shift on a stack (bombs): how many? Then only that many move (StackSplit).
	if String(data.get("from", "")) in ["bag", "stash"] and StackSplit.ask_home(self, data, func(_amount: int) -> bool: return _stash_move(data, cell, rot), _after_split):
		return
	var done: bool = false
	if data.has("backpack"):
		done = MetaState.detach_backpack(String(data["backpack"]), cell, rot)
	elif String(data.get("from", "")) == "table":
		# Bought by dragging it down into the stash.
		if not MetaState.buy(int(data["index"]), false, cell, rot):
			var refusal: String = _buy_refusal(data["piece"])
			_bark("no_room" if refusal == "" else refusal)
			AudioManager.play_sound("denied")
			_refresh()
			return
		AudioManager.play_sound("buy")
		_bark("bought")
		_refresh()
		return
	elif String(data.get("from", "")) == "hero":
		done = MetaState.unequip(String(data["slot"]), cell, rot)
	elif String(data.get("from", "")) == "bag":
		done = MetaState.bag_to_stash(int(data["index"]), cell, rot)
	elif String(data.get("from", "")) == "container":
		done = StashContainers.container_take(int(data["uid"]), int(data["index"]), cell, rot)
	elif _container_under(data, cell) >= 0:
		done = StashContainers.container_put(_container_under(data, cell), int(data["index"]))
	else:
		done = MetaState.move_in_stash(int(data["index"]), cell, rot)
	AudioManager.play_sound("pickup" if done else "denied", 1.2)
	_refresh()


## The move of a stack from the bag or the stash onto `cell` of the stash (for StackSplit).
func _stash_move(data: Dictionary, cell: Vector2i, rot: bool) -> bool:
	if String(data.get("from", "")) == "bag":
		return MetaState.bag_to_stash(int(data["index"]), cell, rot)
	if _container_under(data, cell) >= 0:
		return StashContainers.container_put(_container_under(data, cell), int(data["index"]))
	return MetaState.move_in_stash(int(data["index"]), cell, rot)


## After a split move (SplitMenu): the sound and everything new.
func _after_split(done: bool) -> void:
	AudioManager.play_sound("pickup" if done else "denied", 1.2)
	if is_inside_tree():
		_refresh()


## The uid of the container under the mouse when stash piece `data` is dropped with its top left
## on `cell`, if it takes the piece (StashContainers.container_fits); -1 otherwise.
func _container_under(data: Dictionary, cell: Vector2i) -> int:
	if String(data.get("from", "")) != "stash":
		return -1
	var own: Array[Dictionary] = MetaState.stash()
	var target: int = ItemGrid.index_at(own, cell + (data.get("grab", Vector2i.ZERO) as Vector2i))
	var index: int = int(data.get("index", -1))
	if target < 0 or target == index or not ShopGoods.is_box(own[target]):
		return -1
	var uid: int = StashContainers.box_uid(target)
	return uid if StashContainers.container_fits(uid, index) else -1


## R or the right mouse button while dragging turns the dragged piece or backpack.
func _input(event: InputEvent) -> void:
	if BagBoard.is_turn_event(event) and BagBoard.rotate_drag(get_viewport()):
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == SORT_KEY and not get_viewport().gui_is_dragging() and not _board.visible:
		get_viewport().set_input_as_handled()
		sort_stash()


# --- Equipment sets (under the hero: click = put on, right click = save) -----------------

func _build_gear_sets() -> void:
	var row := HBoxContainer.new()
	row.name = "GearSets"
	row.add_theme_constant_override("separation", 2)
	_frame.add_child(row)
	_gear_sets = row
	# Right under the hero, once the hero panel has its size.
	(func() -> void: row.position = _hero.position + Vector2(0, _hero.size.y + 3)).call_deferred()
	for number in range(1, StashComfort.GEAR_SETS + 1):
		var button := Button.new()
		button.name = "Set%d" % number
		button.text = Language.translate("Set %d") % number
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.tooltip_text = Language.translate("Klick: dieses Set anlegen · Rechtsklick: Getragenes als Set speichern")
		button.pressed.connect(wear_gear_set.bind(number))
		button.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
				save_gear_set(number))
		row.add_child(button)


func wear_gear_set(number: int) -> void:
	if _locked:
		return
	if StashComfort.gear_set(number).is_empty():
		AudioManager.play_sound("denied")
		_dialog.bark(Language.translate("Set %d ist leer. Rechtsklick speichert, was du trägst.") % number)
		return
	var changed: int = StashComfort.wear_gear_set(number)
	AudioManager.play_sound("item" if changed > 0 else "denied")
	_refresh()


func save_gear_set(number: int) -> void:
	if _locked:
		return
	StashComfort.save_gear_set(number)
	AudioManager.play_sound("unlock", 1.2)
	_dialog.bark(Language.translate("Set %d gespeichert.") % number)


# --- Stash comfort: sort (T), lock (Alt+Klick) ----------------------------------------

const SORT_KEY: Key = KEY_T


## Packs the stash (StashComfort.sort_stash), with a little sound.
func sort_stash() -> void:
	if _locked:
		return
	StashComfort.sort_stash()
	AudioManager.play_sound("pickup", 1.1)
	_refresh()


## "Alle Beute verkaufen": the first click asks (Egon names the gold), the second one sells
## (StashComfort.sell_all_loot). Every other change in the shop asks again (_refresh).
func sell_all_loot() -> void:
	if _locked:
		return
	var offer: Dictionary = StashComfort.all_loot_offer()
	if int(offer["pieces"]) <= 0:
		_sell_all_asked = false
		_bark("sell_all_none")
		AudioManager.play_sound("denied")
		return
	if not _sell_all_asked:
		_sell_all_asked = true
		# Asked once: the icon glows red-gold, a second click sells (the tooltip says how much).
		_sell_all_button.modulate = Color(1.6, 0.9, 0.5)
		_sell_all_button.tooltip_text = Language.translate("Sicher? %d Gold") % int(offer["gold"])
		var ask: String = Language.translate(String((Content.story("barks") as Dictionary).get("sell_all_ask", "")))
		_dialog.bark(ask % [int(offer["pieces"]), int(offer["gold"])])
		AudioManager.play_sound("denied", 1.2)
		return
	_sell_all_asked = false
	var gold: int = StashComfort.sell_all_loot()
	_after_sale(gold)
	if gold > 0:
		AudioManager.play_sound("coin", 1.2)


func _refresh_sell_all_button() -> void:
	_sell_all_asked = false
	_sell_all_button.modulate = Color.WHITE
	_sell_all_button.tooltip_text = Language.translate("Alle Beute verkaufen") + "\n" + Language.translate("Verkauft alle Beute aus Lager und Inventar. Bleibt: Gesperrtes (Alt+Klick), Bomben, Schlüssel, Rollen, Quest-Steine.")


## A small square button with a picture of the UI kit (the text is in its tooltip).
func _icon_button(button_name: String, icon_path: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.focus_mode = Control.FOCUS_NONE
	button.icon = load(icon_path) as Texture2D
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(20, 18)
	button.add_theme_constant_override("h_separation", 0)
	return button


func _refresh_sort_button() -> void:
	var mode: String = Language.translate("Art")
	match StashComfort.sort_mode():
		"rarity":
			mode = Language.translate("Seltenheit")
		"value":
			mode = Language.translate("Wert")
	_sort_button.tooltip_text = Language.translate("Sortieren: %s") % mode + "\n" + Language.translate("Klick: sortieren (T) · Rechtsklick: Sortierung wechseln · Alt+Klick auf ein Teil: sperren")


## Strg+click (or Shift+click) on a stash piece: into the inventory wherever it fits first.
func quick_to_bag(index: int) -> void:
	if _locked:
		return
	if MetaState.stash_to_bag_anywhere(index):
		AudioManager.play_sound("pickup", 1.1)
	else:
		AudioManager.play_sound("denied")
		_bark("no_room")
	_refresh()


## Strg+click on a piece of the inventory (bag or safe place): into the stash wherever it fits.
func quick_to_stash(index: int) -> void:
	if _locked:
		return
	if MetaState.bag_to_stash(index):
		AudioManager.play_sound("pickup", 0.9)
	else:
		AudioManager.play_sound("denied")
		_bark("no_room")
	_refresh()


## "Alles einlagern": the inventory into the stash (MetaState.store_all), the safe place only
## with the tick; what does not fit stays (Egon says so).
func store_all() -> void:
	if _locked:
		return
	var result: Array[int] = MetaState.store_all(_store_safe_box.button_pressed)
	if result[0] > 0:
		AudioManager.play_sound("pickup", 0.9)
	if result[1] > 0:
		if result[0] <= 0:
			AudioManager.play_sound("denied")
		_bark("no_room")
	_refresh()


func _on_lock_clicked(index: int) -> void:
	if _locked:
		return
	var locked: bool = StashComfort.toggle_lock(index)
	AudioManager.play_sound("unlock", 1.3 if locked else 0.9)
	_refresh()


## P: the admin menu (debug builds only).
func _unhandled_input(event: InputEvent) -> void:
	if admin_menu != null and not admin_menu.visible and event.is_action_pressed(Controls.TEST_ROOM):
		get_viewport().set_input_as_handled()
		admin_menu.open()


## After a change from the admin menu: background, table, stash, hero, everything new.
func refresh_all() -> void:
	_cave.texture = _location_background()
	_refresh()


func _panel(at: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"HudPanel"
	panel.position = at
	_frame.add_child(panel)
	return panel


## One icon button of the bar in the bottom right corner, left of the ones made before.
func _bar_button(button_name: String, icon_path: String, tip: String) -> Button:
	var button: Button = _icon_button(button_name, icon_path)
	button.custom_minimum_size = BAR_BUTTON_SIZE
	button.tooltip_text = tip
	var size_now: Vector2 = button.get_combined_minimum_size()
	button.size = size_now
	button.position = Vector2(_bar_left - size_now.x, SCREEN.y - 4 - size_now.y)
	_bar_left = button.position.x - BAR_GAP
	var badge := Label.new()
	badge.name = "Badge"
	badge.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	badge.add_theme_color_override("font_outline_color", Color(0.45, 0.06, 0.05))
	badge.add_theme_constant_override("outline_size", 4)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = Vector2(BAR_BUTTON_SIZE.x, 10)
	badge.position = Vector2(2, -6)
	badge.hide()
	button.add_child(badge)
	_frame.add_child(button)
	return button


## The small badge on a bar button ("" = none), e.g. waiting skill points or "!".
static func set_badge(button: Button, text: String) -> void:
	var badge: Label = button.get_node_or_null("Badge") as Label
	if badge == null:
		return
	badge.text = text
	badge.visible = not text.is_empty()


## The badge text of a bar button ("" = none).
static func badge_of(button: Button) -> String:
	var badge: Label = button.get_node_or_null("Badge") as Label
	return badge.text if badge != null and badge.visible else ""


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# --- Showing ----------------------------------------------------------------------

func _refresh() -> void:
	var to_next: int = Skills.exp_to_next(MetaState.level())
	var exp_text: String = "" if to_next == 0 else " (%d/%d EXP)" % [MetaState.exp_points(), to_next]
	_day.text = Language.translate("Tag %d") % MetaState.day() + " · " + Language.translate("Stufe %d") % MetaState.level() + exp_text
	# A badge with the waiting skill points on the Skills icon.
	var points: int = MetaState.skill_points()
	set_badge(_skills_button, str(points) if points > 0 else "")
	_skills_button.tooltip_text = Language.translate("Skills") + (" (%d)" % points if points > 0 else "")
	_refresh_quest_place()
	_refresh_buy_back()
	_refresh_sell_all_button()
	var price: int = MetaState.lever_price()
	_lever_price.text = Language.translate("Gratis") if price == 0 else Language.translate("%d Gold") % price
	var laid: Array = ShopGoods.table_layout(MetaState.table())
	_table_board.gold_limit = MetaState.box()
	_table_board.better = better_pieces(laid)
	_table_board.show_pieces(laid, ShopGoods.table_grid())
	_refresh_inventory()
	if _inventory_tab.visible:
		_refresh_bag()
	if _trade_panel.visible:
		_trade_panel.refresh()
	_hero.refresh()
	if _hero_stats:
		_hero_stats.refresh()
	_chance_bar.refresh()
	_show_unlocks()


## Shows the items (and heroes) unlocked and the achievements reached since the last look (by
## dying, Egon's lever, buying …, and what waited from the dungeon) in the UnlockPopup window.
func _show_unlocks() -> void:
	for id: String in Progress.take_fresh():
		UnlockPopup.pending.append("item:" + id)
	for id: String in Progress.take_new_achievements():
		UnlockPopup.pending.append("achievement:" + id)
	# Not during Egon's tours (the shop is locked then); the next refresh shows them.
	if _locked or UnlockPopup.pending.is_empty():
		return
	if _unlock_popup == null:
		var layer := CanvasLayer.new()
		layer.name = "UnlockLayer"
		layer.layer = 8
		add_child(layer)
		_unlock_popup = UnlockPopup.new()
		_unlock_popup.name = "UnlockPopup"
		layer.add_child(_unlock_popup)
	_unlock_popup.show_pending()


func _refresh_inventory() -> void:
	var own: Array[Dictionary] = MetaState.stash()
	var grid: Vector2i = MetaState.stash_grid()
	# A stash made wider by trades gets smaller cells, so it keeps to its room.
	var extra_width: float = 8.0 if grid.y > STASH_VISIBLE_ROWS else 0.0
	var cell: float = minf(STASH_CELL, floorf((STASH_ROOM_W - extra_width) / float(maxi(1, grid.x))))
	_stash_board.cell_px = cell
	_stash_board.show_pieces(own, grid)
	# Up to STASH_VISIBLE_ROWS rows are shown; the scroll bar appears only for more.
	_stash_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if grid.y > STASH_VISIBLE_ROWS else ScrollContainer.SCROLL_MODE_DISABLED
	_stash_scroll.custom_minimum_size = Vector2(grid.x * cell + extra_width, mini(grid.y, STASH_VISIBLE_ROWS) * cell)
	for child: Node in _overflow.get_children():
		child.queue_free()
	_overflow_slots.clear()
	for i in own.size():
		if ItemGrid.is_placed(own[i]):
			continue
		var place := ShopSlot.new()
		place.show_entry(own[i])
		place.clicked.connect(_on_inventory_clicked.bind(i))
		var piece: Dictionary = own[i]
		var index: int = i
		place.set_drag_forwarding(func(_at: Vector2) -> Variant:
			return ItemBoard.make_drag(place, "stash", index, piece, false, Vector2i.ZERO, STASH_CELL), Callable(), Callable())
		_overflow.add_child(place)
		_overflow_slots[i] = place
	# "Kein Platz" only while something lies there; the stash panel fits its contents.
	_overflow_column.visible = not _overflow_slots.is_empty()
	_stash_panel.reset_size()
	for window: ContainerWindow in container_windows():
		window.refresh()
		if window.visible:
			window.reset_size()
			window.position = window.keep_inside(window.position, Rect2(Vector2.ZERO, Vector2(SCREEN.x, BUTTON_Y)))
	_refresh_quest_place()
	_refresh_money_box()


## Where stash place `index` is on screen (in the grid, under "Kein Platz", else the stash).
func _stash_rect(index: int) -> Rect2:
	var rect: Rect2 = _stash_board.rect_of(index)
	if rect.has_area():
		return rect
	if _overflow_slots.has(index):
		return _rect(_overflow_slots[index])
	return _rect(_stash_panel)


static func _rect(control: Control) -> Rect2:
	return Rect2(control.global_position, control.size * control.get_global_transform().get_scale())


# --- Selling: drag onto the table ----------------------------------------------------

## A stash piece over the table: green when Egon buys it (not the quest stones), else red.
func _table_judge(data: Dictionary, _cell: Vector2i, _rot: bool) -> int:
	if String(data.get("from", "")) == "bag":
		var id: String = String((data["piece"] as Dictionary).get("id", ""))
		return 0 if Quests.is_stone(id) or id == Bag.GOLD else 1
	var own: Array[Dictionary] = MetaState.stash()
	var index: int = int(data.get("index", -1))
	if index < 0 or index >= own.size() or Quests.is_stone(String(own[index].get("id", ""))):
		return 0
	return 1 if ShopGoods.sell_price(own[index]) > 0 else 0


func _on_table_dropped(data: Dictionary, _cell: Vector2i, _rot: bool) -> void:
	if _locked or not String(data.get("from", "")) in ["stash", "bag"]:
		return
	var gold: int = MetaState.sell_from_bag(int(data["index"])) if String(data["from"]) == "bag" else MetaState.sell(int(data["index"]))
	_after_sale(gold)


## Strg + right click on a piece in the inventory (or the safe place): Egon buys it straight away.
func quick_sell_from_bag(index: int) -> void:
	if _locked:
		return
	_after_sale(MetaState.sell_from_bag(index))


## Strg + right click on a piece of the stash: Egon buys it straight away.
func quick_sell_stash(index: int) -> void:
	if _locked:
		return
	_after_sale(MetaState.sell(index))


## Right click on a piece: its menu at the mouse (Untersuchen, Sperren, Drehen, Wegwerfen at the
## bottom in red). `from`: "stash" or "bag" (the inventory with its safe place).
func open_item_menu(index: int, from: String) -> void:
	if _locked:
		return
	var piece: Dictionary = _menu_piece(from, index)
	if piece.is_empty():
		return
	_menu_from = from
	_menu_index = index
	var locked: bool = bool(piece.get("locked", false))
	var span: Vector2i = ShopGoods.piece_size(piece)
	var options: Array = [
		["examine", Language.translate("Untersuchen")],
		["lock", Language.translate("Entsperren") if locked else Language.translate("Sperren")],
		["turn", Language.translate("Drehen"), false, span.x != span.y],
		["discard", Language.translate("Wegwerfen"), true, MetaState.can_discard(piece)],
	]
	_item_menu.open(options, get_viewport().get_mouse_position())
	AudioManager.play_sound("ui_click")


func get_item_menu() -> ItemMenu:
	return _item_menu


func get_item_info() -> ItemInfoWindow:
	return _item_info


func _menu_piece(from: String, index: int) -> Dictionary:
	var list: Array[Dictionary] = MetaState.stash() if from == "stash" else MetaState.bag_places()
	return list[index] if index >= 0 and index < list.size() else {}


func _on_item_menu(action: String) -> void:
	var piece: Dictionary = _menu_piece(_menu_from, _menu_index)
	if piece.is_empty():
		return
	var stash: bool = _menu_from == "stash"
	match action:
		"examine":
			_item_info.show_piece(piece)
		"lock":
			var now: bool = StashComfort.toggle_lock(_menu_index) if stash else MetaState.toggle_bag_lock(_menu_index)
			AudioManager.play_sound("unlock", 1.3 if now else 0.9)
		"turn":
			var turned: bool = MetaState.turn_in_stash(_menu_index) if stash else MetaState.turn_in_bag(_menu_index)
			AudioManager.play_sound("pickup" if turned else "denied", 1.1)
			if not turned:
				_bark("no_room")
		"discard":
			var gone: bool = MetaState.discard(_menu_index) if stash else MetaState.discard_from_bag(_menu_index)
			AudioManager.play_sound("chest_break" if gone else "denied")
	_refresh()


func _after_sale(gold: int) -> void:
	if gold <= 0:
		AudioManager.play_sound("denied")
		_bark("not_for_sale")
		return
	AudioManager.play_sound("coin")
	_bark("sold")
	_refresh()


# --- The hero: drag and drop ----------------------------------------------------------

## Drag data of what is worn on `slot` (null when nothing).
func _hero_drag(place: ShopSlot, slot: String) -> Variant:
	if _locked:
		return null
	var worn: Dictionary = MetaState.equipment().get(slot, {})
	if worn.is_empty():
		return null
	var piece: Dictionary = worn.duplicate()
	piece["count"] = 1
	var data: Dictionary = ItemBoard.make_drag(place, "hero", -1, piece, false, Vector2i.ZERO, STASH_CELL)
	data["slot"] = slot
	return data


## 1 = a stash piece that goes on `slot` (or a potion from the table that can be paid and goes on
## a potion place), 2 = one that does not, 0 = neither.
func _hero_judge(slot: String, data: Variant) -> int:
	if data is Dictionary and String((data as Dictionary).get("from", "")) == "table":
		var piece: Dictionary = (data as Dictionary).get("piece", {})
		if not ShopGoods.is_potion(piece):
			return 0
		return 1 if _fits_slot(piece, slot) and int(piece.get("price", 0)) <= MetaState.box() else 2
	if not data is Dictionary or String((data as Dictionary).get("from", "")) != "stash":
		return 0
	var own: Array[Dictionary] = MetaState.stash()
	var index: int = int((data as Dictionary).get("index", -1))
	if index < 0 or index >= own.size():
		return 2
	return 1 if _fits_slot(own[index], slot) else 2


## true if `piece` can be worn on `slot` (relics on relic places, potions on potion places).
func _fits_slot(piece: Dictionary, slot: String) -> bool:
	if ShopGoods.is_relic(piece):
		return slot.begins_with("relic_")
	if ShopGoods.is_potion(piece):
		return slot.begins_with("potion_") and MetaState.potions_unlocked()
	return not MetaState.slot_of(piece).is_empty() and MetaState.slot_of(piece) == slot


func _hero_drop(slot: String, data: Variant) -> void:
	if _locked or _hero_judge(slot, data) != 1:
		if data is Dictionary and String((data as Dictionary).get("from", "")) == "table" and ShopGoods.is_potion((data as Dictionary).get("piece", {})):
			_bark("too_poor")
		AudioManager.play_sound("denied")
		return
	if String((data as Dictionary).get("from", "")) == "table":
		# A potion dragged from Egon's table onto a potion place: bought and worn at once.
		if not MetaState.buy_and_wear(int((data as Dictionary)["index"]), slot):
			_bark("no_room")
			AudioManager.play_sound("denied")
			_refresh()
			return
		AudioManager.play_sound("buy")
		_bark("bought")
		var bought_place: ShopSlot = _hero.get_slot(slot)
		_refresh()
		if bought_place:
			bought_place.pop()
		return
	if MetaState.equip(int((data as Dictionary)["index"]), slot):
		AudioManager.play_sound("item")
		var place: ShopSlot = _hero.get_slot(slot)
		_refresh()
		if place:
			place.pop()


# --- Egon's quests (quest place top right, QuestWindow) ---------------------------------

## The quest place: the stone of the first open quest shows faintly; drop the stone on it.
func _build_quest_place() -> void:
	var panel := _panel(Vector2(508, 10))
	panel.name = "QuestPanel"
	_quest_panel = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	_quest_title = _label(Language.translate("Quest"), 12, GOLD_COLOR)
	_quest_title.name = "QuestTitle"
	_quest_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_title.mouse_filter = Control.MOUSE_FILTER_STOP
	_quest_title.set_drag_forwarding(Callable(), _can_drop_on_quest, _drop_on_quest)
	_quest_title.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_open_quests())
	column.add_child(_quest_title)
	# The quest place itself only pops up while the mouse is over the word (_update_quest_popup).
	_quest_popup = _panel(Vector2.ZERO)
	_quest_popup.name = "QuestPopup"
	_quest_popup.z_index = 10
	_quest_popup.hide()
	var popup_column := VBoxContainer.new()
	popup_column.add_theme_constant_override("separation", 4)
	_quest_popup.add_child(popup_column)
	_quest_slot = ShopSlot.new()
	_quest_slot.name = "QuestSlot"
	_quest_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_quest_slot.clicked.connect(_open_quests)
	_quest_slot.set_drag_forwarding(Callable(), _can_drop_on_quest, _drop_on_quest)
	popup_column.add_child(_quest_slot)
	_quest_label = _label("", 11, Color(0.85, 0.8, 0.75))
	_quest_label.add_theme_constant_override("outline_size", 0)
	_quest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.custom_minimum_size = Vector2(110, 0)
	popup_column.add_child(_quest_label)
	# Buying back: the last sales of today, for the same price.
	var back_title := _label(Language.translate("Zurückkaufen"), 11, GOLD_COLOR)
	back_title.add_theme_constant_override("outline_size", 0)
	back_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_title.tooltip_text = Language.translate("Heute Verkauftes zum gleichen Preis zurückkaufen")
	back_title.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(back_title)
	var back_row := HBoxContainer.new()
	back_row.add_theme_constant_override("separation", 2)
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(back_row)
	for i in StashComfort.BUY_BACK_PLACES:
		var slot := ShopSlot.new()
		slot.name = "BuyBack%d" % i
		slot.show_price = true
		slot.clicked.connect(buy_back.bind(i))
		back_row.add_child(slot)
		_buy_back_slots.append(slot)


## Buys back the sale on place `index` (StashComfort.buy_back): Egon is a little sorry.
func buy_back(index: int) -> void:
	if _locked:
		return
	if StashComfort.buy_back(index):
		AudioManager.play_sound("buy")
		_dialog.bark(String((Content.story("barks") as Dictionary).get("bought_back", "")))
	else:
		AudioManager.play_sound("denied")
		if index < StashComfort.sold_today().size():
			_bark("too_poor")
	_refresh()


func _refresh_buy_back() -> void:
	var sold: Array[Dictionary] = StashComfort.sold_today()
	for i in _buy_back_slots.size():
		var slot: ShopSlot = _buy_back_slots[i]
		if i < sold.size():
			var piece: Dictionary = (sold[i]["piece"] as Dictionary).duplicate()
			piece["price"] = int(sold[i].get("gold", 0))
			slot.show_entry(piece)
			slot.tooltip_text = ShopSlot.describe(piece, true)
		else:
			slot.show_entry({})
			slot.tooltip_text = ""


func _refresh_quest_place() -> void:
	# A contract could still be taken today: "!".
	_contracts_button.visible = Contracts.unlocked()
	_notes_button.visible = SecretNotes.found_count() > 0
	set_badge(_notes_button, "!" if SecretNotes.has_unseen() else "")
	set_badge(_contracts_button, "!" if Contracts.unlocked() and Contracts.active().is_empty() else "")
	var open: Array[String] = Quests.open_quests()
	var stone: String = String(Quests.data(open[0]).get("item", "")) if not open.is_empty() else ""
	_quest_slot.show_entry({})
	_quest_slot.hint = ShopSlot.icon_of(stone) if not stone.is_empty() else null
	_quest_slot.hint_name = Language.translate("Den Quest-Stein hierher ziehen") if not stone.is_empty() else Language.translate("Egon hat gerade keinen Auftrag.")
	_quest_slot.show_entry({})
	_quest_label.text = Language.translate(String(Quests.data(open[0]).get("name", ""))) if not open.is_empty() else Language.translate("Keine Quest")
	var ready_now: bool = Quests.deliverable_index() >= 0 or Quests.stone_in_bag() >= 0
	_quest_slot.set_glow(ready_now)
	set_badge(_quests_button, "!" if ready_now else "")
	_quests_button.tooltip_text = Language.translate("Quests") + (" !" if ready_now else "")
	_quest_title.text = Language.translate("Quest") + (" !" if ready_now else "")
	_location.text = "  " + Language.translate(String(Quests.location_data(MetaState.location()).get("name", "")))


func _can_drop_on_quest(_at: Vector2, data: Variant) -> bool:
	if data is Dictionary and String((data as Dictionary).get("from", "")) == "bag":
		var stone: String = String(((data as Dictionary).get("piece", {}) as Dictionary).get("id", ""))
		_quest_slot.set_drop_hint(1 if not Quests.quest_of_stone(stone).is_empty() else 2)
		return true
	if not data is Dictionary or String((data as Dictionary).get("from", "")) != "stash":
		return false
	var own: Array[Dictionary] = MetaState.stash()
	var index: int = int((data as Dictionary).get("index", -1))
	var ok: bool = index >= 0 and index < own.size() and not Quests.quest_of_stone(String(own[index].get("id", ""))).is_empty()
	_quest_slot.set_drop_hint(1 if ok else 2)
	return true


func _drop_on_quest(_at: Vector2, data: Variant) -> void:
	_quest_slot.set_drop_hint(0)
	_deliver(int((data as Dictionary).get("index", -1)), String((data as Dictionary).get("from", "stash")) == "bag")


func get_quest_slot() -> ShopSlot:
	return _quest_slot


func get_quest_popup() -> PanelContainer:
	return _quest_popup


## The quest place shows while the mouse is over the word "Quest" or over the open popup
## (also while dragging a stone), right under the word, inside the screen.
func _update_quest_popup() -> void:
	if _quest_title == null or not _quest_title.is_visible_in_tree():
		return
	var mouse: Vector2 = _frame.get_global_mouse_position()
	var window_open: bool = _board.visible or _skill_window.visible or _quest_window.visible or _contract_window.visible or _notes_window.visible
	var show_it: bool = not window_open and (_quest_title.get_global_rect().grow(2).has_point(mouse) 			or (_quest_popup.visible and _quest_popup.get_global_rect().grow(2).has_point(mouse)))
	if show_it == _quest_popup.visible:
		return
	_quest_popup.visible = show_it
	if show_it:
		_quest_popup.reset_size()
		var title_rect: Rect2 = Rect2(_quest_title.global_position - _frame.global_position, _quest_title.size)
		var width: float = _quest_popup.get_combined_minimum_size().x
		var x: float = minf(title_rect.get_center().x - width / 2.0, _frame.size.x - width - 2.0)
		# Overlapping the word a little: moving the mouse down never leaves both.
		_quest_popup.position = Vector2(maxf(2.0, x), title_rect.end.y - 2.0)


func get_quest_window() -> QuestWindow:
	return _quest_window


func _open_quests() -> void:
	if _locked:
		return
	_board.hide()
	_skill_window.hide()
	_contract_window.hide()
	_notes_window.hide()
	_quest_window.open()


## Egon's daily contracts.
func _open_contracts() -> void:
	if _locked or not Contracts.unlocked():
		return
	_board.hide()
	_skill_window.hide()
	_quest_window.hide()
	_notes_window.hide()
	_contract_window.open()


## The notes found in the dungeons, to read again.
func _open_notes() -> void:
	if _locked:
		return
	_board.hide()
	_skill_window.hide()
	_quest_window.hide()
	_contract_window.hide()
	AudioManager.play_sound("note_rustle")
	_notes_window.open()
	set_badge(_notes_button, "")


func get_notes_window() -> NotesWindow:
	return _notes_window


func get_contract_window() -> ContractWindow:
	return _contract_window


## The first day with contracts: Egon tells about them once.
func _contracts_new() -> bool:
	return Contracts.unlocked() and not bool(MetaState.read_value("contracts_told", false))


## The first open quest Egon has not told about yet ("" = none).
func _new_quest() -> String:
	if not MetaState.tutorial_done():
		return ""
	for id: String in Quests.open_quests():
		if not MetaState.quest_announced(id):
			return id
	return ""


## Egon tells about quest `id` once (one line, the shop stays usable; the quest place shines).
func _announce_quest(id: String) -> void:
	MetaState.announce_quest(id)
	var lines: Variant = Content.story("quest_%s_intro" % id)
	_dialog.bark(String((lines as Array)[0]) if lines is Array and not (lines as Array).is_empty() else "")
	_quest_slot.set_glow(true)


## Hands in the stone on stash place `index`: it flies to Egon, he talks, pays and moves on
## (the screen goes dark, the new place shows). Nothing happens for anything else.
func _deliver(index: int, from_bag: bool = false) -> void:
	var own: Array[Dictionary] = MetaState.bag_places() if from_bag else MetaState.stash()
	if _locked or index < 0 or index >= own.size() or Quests.quest_of_stone(String(own[index].get("id", ""))).is_empty():
		AudioManager.play_sound("denied")
		return
	_locked = true
	var icon: Texture2D = ShopSlot.icon_of_piece(own[index])
	var from: Vector2 = _rect(_inventory_tab).get_center() if from_bag else _stash_rect(index).position
	var before: String = MetaState.location()
	var id: String = MetaState.deliver_quest_from_bag(index) if from_bag else MetaState.deliver_quest(index)
	_refresh()
	await egon.fly_to_egon(icon, from)
	if not is_inside_tree():
		return
	AudioManager.play_sound("unlock")
	if not await egon.say("quest_%s_done" % id):
		return
	_dialog.hide()
	if MetaState.location() != before:
		await _move_shop()
		if not is_inside_tree():
			return
	_locked = false
	_refresh()


## Egon moves on: dark, the new background, light again.
func _move_shop() -> void:
	var fade := create_tween()
	fade.tween_property(_black, "modulate:a", 1.0, FADE_TIME)
	await fade.finished
	_cave.texture = _location_background()
	_apply_place_look()
	_refresh()
	AudioManager.play_sound("door")
	fade = create_tween()
	fade.tween_property(_black, "modulate:a", 0.0, FADE_TIME)
	await fade.finished
	# Arrived: Egon says something about his new place.
	var arrive: String = _place_line("arrive")
	if not arrive.is_empty():
		_dialog.bark(arrive)


## Indices of table pieces that are better than what the hero wears (green arrow).
static func better_pieces(laid: Array) -> Array[int]:
	var worn: Dictionary = MetaState.equipment()
	var character: String = MetaState.run_character()
	var result: Array[int] = []
	for i in laid.size():
		if laid[i] is Dictionary and not (laid[i] as Dictionary).is_empty() and ShopGoods.better_than_worn(laid[i], worn, character):
			result.append(i)
	return result


## What is missing before a run ("" = all fine): an empty potion place (once potions are open),
## a relic with only one run left, an almost full inventory. One line, Egon's words.
func readiness_warning() -> String:
	var parts: PackedStringArray = []
	if MetaState.potions_unlocked() and MetaState.worn_potions().is_empty():
		parts.append(Language.translate("dein Trank-Platz ist leer"))
	var worn: Dictionary = MetaState.equipment()
	for slot: String in MetaState.relic_slot_names():
		if worn.has(slot) and int((worn[slot] as Dictionary).get("left", -1)) == 1:
			parts.append(Language.translate("dein Relikt hält nur noch einen Run"))
			break
	var bag: Bag = MetaState.bag_model()
	var cells: int = bag.section_cells(Bag.MAIN).size()
	var used: int = 0
	for place: Dictionary in MetaState.bag_places():
		var span: Vector2i = BagLayout.loot_size(String(place.get("id", ""))) if not Bag.is_piece(place) else ShopGoods.piece_size(place)
		used += span.x * span.y
	if cells > 0 and float(used) / cells >= READY_FULL:
		parts.append(Language.translate("dein Inventar ist fast voll"))
	if parts.is_empty():
		return ""
	return Language.translate("Moment, Partner: %s. Nochmal klicken, dann geht's los.") % ", ".join(parts)


## Inventory this full (share of cells) counts as almost full.
const READY_FULL: float = 0.8


## The picture behind the shop at Egon's place (data/quests.json locations).
static func _location_background() -> Texture2D:
	var path: String = String(Quests.location_data(MetaState.location()).get("background", ""))
	if not ResourceLoader.exists(path):
		path = String(Quests.location_data(Quests.start()).get("background", ""))
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


# --- The money box (Dose) ------------------------------------------------------------

func _build_money_box() -> void:
	var panel := _panel(MONEY_BOX_AT)
	_box_panel = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	_box_label = _label("", 12, BOX_SAFE)
	_box_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_box_label)
	_box_slot = ShopSlot.new()
	_box_slot.name = "MoneyBox"
	var icon: Texture2D = load(BOX_ICON) as Texture2D
	_box_slot.hint = icon
	_box_slot.hint_alpha = 1.0
	_box_slot.hint_name = Language.translate("Dose: hier liegt dein ganzes Gold")
	_box_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Drag = gold out into the inventory (to take it along), a gold stack onto it = back in.
	_box_slot.set_drag_forwarding(_box_drag, _box_can_drop, _box_drop)
	column.add_child(_box_slot)
	_box_warning = _label(Language.translate("Egon könnte klauen!"), 11, BOX_DANGER)
	_box_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box_warning.tooltip_text = Language.translate("Über dem Limit: Egon schielt auf deine Dose!")
	_box_warning.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_box_warning)


## "120/200" over the box: green up to the limit, red above it (with Egon's warning).
func _refresh_money_box() -> void:
	var gold: int = MetaState.box()
	var limit: int = MetaState.box_limit()
	_box_label.text = "%s %d/%d" % [Language.translate("Dose"), gold, limit]
	var over: bool = gold > limit
	_box_label.add_theme_color_override("font_color", BOX_DANGER if over else BOX_SAFE)
	_box_warning.visible = over
	# Always the can; how much is in it stands above.
	_box_slot.show_entry({})
	_box_slot.tooltip_text = Language.translate("Dose: %d Gold. Bis %d ist es sicher.") % [gold, limit] 			+ "
" + Language.translate("Zieh Gold ins Inventar, um es in den Dungeon mitzunehmen (Shift: Menge wählen).")


func get_money_box() -> ShopSlot:
	return _box_slot


## Dragging the money box: a gold stack (as much as one stack holds, Shift = choose on the drop)
## for the inventory. Nothing while the box is empty.
func _box_drag(_at: Vector2) -> Variant:
	if _locked or MetaState.box() <= 0:
		return null
	var piece: Dictionary = {"id": Bag.GOLD, "count": mini(MetaState.box(), MetaState.loot_stack(Bag.GOLD))}
	return ItemBoard.make_drag(_box_slot, "box", -1, piece, false, Vector2i.ZERO, _bag_cell())


## A gold stack of the inventory may go back onto the box.
func _box_can_drop(_at: Vector2, data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var drag: Dictionary = data
	return String(drag.get("from", "")) == "bag" and String((drag.get("piece", {}) as Dictionary).get("id", "")) == Bag.GOLD


func _box_drop(_at: Vector2, data: Variant) -> void:
	var drag: Dictionary = data
	if StackSplit.ask_home(self, drag, func(_amount: int) -> bool: return MetaState.bag_to_box(int(drag["index"])), _after_box_drop):
		return
	_after_box_drop(MetaState.bag_to_box(int(drag["index"])))


func _after_box_drop(done: bool) -> void:
	AudioManager.play_sound("coin" if done else "denied")
	if is_inside_tree():
		_refresh()


## What Egon says about the last death (story.json death_lines: trap, bomb, lava, rock, boss,
## enemy with the enemy's name).
func death_line(cause: String) -> String:
	var lines: Dictionary = Content.story("death_lines") if Content.story("death_lines") is Dictionary else {}
	var key: String = cause
	var enemy_name: String = ""
	if cause.begins_with("enemy:"):
		var enemy: Dictionary = Content.enemy(cause.substr(6))
		enemy_name = Language.translate(String(enemy.get("name", "")))
		key = "boss" if String(enemy.get("ai", "")) == "boss" else "enemy"
	var line: String = Language.translate(String(lines.get(key, lines.get("enemy", ""))))
	return line % enemy_name if line.contains("%s") else line


# --- Coming home: "Heute verdient" (data/shop.json day_earned) -----------------------------

static func _day_earned_rules() -> Dictionary:
	return Content.shop().get("day_earned", {})


## "Heute verdient: 340 Gold" pops up over Egon and floats away; above greedy_from Egon's eyes
## light up (he flashes gold and hops) and the coins ring. Nothing for 0. After more than one
## day without a visit (R on the end screen): "Seit deinem letzten Besuch: …".
func show_day_earned(gold: int, days: int = 1) -> void:
	if gold <= 0:
		return
	var rules: Dictionary = _day_earned_rules()
	var text: String = Language.translate("Heute verdient: %d Gold") % gold
	if days > 1:
		text = Language.translate("Seit deinem letzten Besuch: %d Gold") % gold
	_earned_label = _label(text, 14, GOLD_COLOR)
	_earned_label.name = "DayEarned"
	_earned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_earned_label.size = Vector2(200, 20)
	_earned_label.position = _merchant_base + Vector2(-60, -24)
	_earned_label.pivot_offset = _earned_label.size / 2.0
	_earned_label.scale = Vector2.ONE * 0.3
	_frame.add_child(_earned_label)
	var tween := _earned_label.create_tween()
	tween.tween_property(_earned_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(float(rules.get("show_seconds", 3.0)))
	tween.tween_property(_earned_label, "position:y", _earned_label.position.y - 16, 0.6)
	tween.parallel().tween_property(_earned_label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(_earned_label.queue_free)
	AudioManager.play_sound("coin")
	if gold < int(rules.get("greedy_from", 0)):
		return
	# Egon's greedy look: a gold flash and a little hop, the coins ring once more, higher.
	var tint: Color = _merchant.modulate
	var greedy := _merchant.create_tween()
	greedy.tween_property(_merchant, "modulate", Color(1.4, 1.25, 0.6), 0.15)
	greedy.parallel().tween_property(_merchant, "position", _merchant_base + Vector2(0, -6), 0.12)
	greedy.tween_property(_merchant, "position", _merchant_base, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	greedy.tween_property(_merchant, "modulate", tint, 0.5)
	greedy.tween_callback(AudioManager.play_sound.bind("coin", 1.4))


## The "Heute verdient" label while it shows (null otherwise; tests).
func get_day_earned_label() -> Label:
	return _earned_label if is_instance_valid(_earned_label) else null


## Why Egon refuses to sell table piece `piece`: "too_poor" (not enough gold), "stash_full" (no
## free spot anywhere in the stash) or "" (it fits somewhere, just not where it was dropped).
func _buy_refusal(piece: Dictionary) -> String:
	if int(piece.get("price", 0)) > MetaState.box():
		return "too_poor"
	if not MetaState.stash_has_room_for(piece):
		return "stash_full"
	return ""


func _bark(key: String) -> void:
	_dialog.bark(String((Content.story("barks") as Dictionary).get(key, "")))


# --- Player actions -----------------------------------------------------------------

func _on_lever_pressed() -> void:
	if _locked:
		return
	# Expensive pull that leaves little in the box: Egon says it once, pulling again goes.
	var warning: String = lever_warning()
	if not warning.is_empty() and not _lever_warned:
		_lever_warned = true
		_dialog.bark(warning)
		AudioManager.play_sound("denied", 1.2)
		return
	_lever_warned = false
	if not await _pull_lever():
		_bark("too_poor")
		AudioManager.play_sound("denied")
		return
	var line: String = _place_line("lever")
	if not line.is_empty() and _rng.randf() < PLACE_LINE_CHANCE:
		_dialog.bark(line)
	else:
		_bark("rolled")


# --- Egon at his place (quests.json locations "egon", story.json place_lines) -------------

## A line of story.json place_lines for Egon's place: "arrive" or a random "lever_N"; "" = none.
func _place_line(kind: String) -> String:
	var lines: Dictionary = Content.story("place_lines") if Content.story("place_lines") is Dictionary else {}
	var place: String = MetaState.location()
	if kind == "arrive":
		return String(lines.get("%s_arrive" % place, ""))
	var choices: Array[String] = []
	for key: String in lines:
		if key.begins_with("%s_lever_" % place):
			choices.append(String(lines[key]))
	return "" if choices.is_empty() else choices[_rng.randi_range(0, choices.size() - 1)]


## Egon's look at this place: a colour and a gimmick (shiver, sweat, mosquitoes, sneeze).
func _apply_place_look() -> void:
	var look: Dictionary = Quests.location_data(MetaState.location()).get("egon", {})
	var tint: Array = look.get("tint", [1, 1, 1])
	_merchant.modulate = Color(float(tint[0]), float(tint[1]), float(tint[2]))
	_merchant.position = _merchant_base
	_gimmick = String(look.get("gimmick", ""))
	_gimmick_wait = _rng.randf_range(2.0, 4.0)
	for bit: ColorRect in _gimmick_bits:
		bit.queue_free()
	_gimmick_bits.clear()
	if _gimmick == "mosquitoes":
		for i in 3:
			var mosquito := ColorRect.new()
			mosquito.color = Color(0.1, 0.1, 0.1)
			mosquito.size = Vector2(2, 2)
			mosquito.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_frame.add_child(mosquito)
			_gimmick_bits.append(mosquito)


## The gimmick moves every frame; now and then it does its thing (with a sound).
func _process(delta: float) -> void:
	_update_quest_popup()
	if _merchant == null or _gimmick.is_empty():
		return
	_gimmick_time += delta
	_gimmick_wait -= delta
	var head: Vector2 = _merchant_base + Vector2(_merchant.size.x * MERCHANT_SCALE * 0.5, _merchant.size.y * MERCHANT_SCALE * 0.22)
	match _gimmick:
		"shiver":
			_merchant.position = _merchant_base + Vector2(_rng.randf_range(-1.0, 1.0), 0)
			if _gimmick_wait <= 0.0:
				_gimmick_wait = _rng.randf_range(3.0, 6.0)
				AudioManager.play_stream(SoundSynth.make(CHATTER, "cry"), 1.0, -8.0)
		"mosquitoes":
			for i in _gimmick_bits.size():
				var angle: float = _gimmick_time * (3.0 + i) + i * 2.1
				_gimmick_bits[i].position = head + Vector2(cos(angle) * (14 + i * 5), sin(angle * 1.3) * 9)
			if _gimmick_wait <= 0.0:
				_gimmick_wait = _rng.randf_range(4.0, 7.0)
				AudioManager.play_stream(SoundSynth.make(SLAP, "cry"), 1.0, -6.0)
				var slap := create_tween()
				slap.tween_property(_merchant, "position", _merchant_base + Vector2(-3, 0), 0.05)
				slap.tween_property(_merchant, "position", _merchant_base, 0.1)
		"sneeze":
			if _gimmick_wait <= 0.0:
				_gimmick_wait = _rng.randf_range(5.0, 9.0)
				AudioManager.play_stream(SoundSynth.make(SNEEZE, "cry"), 1.0, -6.0)
				var pop := create_tween()
				pop.tween_property(_merchant, "position", _merchant_base + Vector2(0, -6), 0.08)
				pop.tween_property(_merchant, "position", _merchant_base, 0.15)
		"sweat":
			if _gimmick_wait <= 0.0:
				_gimmick_wait = _rng.randf_range(1.0, 1.8)
				var drop := ColorRect.new()
				drop.color = Color(0.6, 0.8, 1.0, 0.9)
				drop.size = Vector2(2, 3)
				drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
				drop.position = head + Vector2(_rng.randf_range(-10, 10), 0)
				_frame.add_child(drop)
				var fall := create_tween()
				fall.tween_property(drop, "position:y", drop.position.y + 24, 0.8)
				fall.parallel().tween_property(drop, "modulate:a", 0.0, 0.8)
				fall.tween_callback(drop.queue_free)


func _on_table_clicked(index: int) -> void:
	var table: Array[Dictionary] = MetaState.table()
	if _locked or index < 0 or index >= table.size() or table[index].is_empty():
		return
	var from: Rect2 = _table_board.rect_of(index)
	var icon: Texture2D = ShopSlot.icon_of_piece(table[index])
	if not MetaState.buy(index):
		var refusal: String = _buy_refusal(table[index])
		_bark("no_room" if refusal == "" else refusal)
		AudioManager.play_sound("denied")
		return
	AudioManager.play_sound("buy")
	_bark("bought")
	_refresh()
	await _fly(icon, from, _stash_rect(MetaState.stash().size() - 1))


## Click on a piece of the inventory or the safe place: a container (the key pouch) opens in its
## window like one of the stash (again: closes); everything else does nothing.
func _on_bag_clicked(index: int) -> void:
	if _locked:
		return
	var uid: int = StashContainers.bag_box_uid(index)
	if uid <= 0:
		return
	toggle_container(uid)
	AudioManager.play_sound("pickup", 0.9)


func _on_inventory_clicked(index: int) -> void:
	var own: Array[Dictionary] = MetaState.stash()
	if _locked or index < 0 or index >= own.size():
		return
	# Shift+click: straight into the inventory (the bag of the next run), like Strg+click.
	if Input.is_key_pressed(KEY_SHIFT):
		quick_to_bag(index)
		return
	# A container or a backpack: open it (again: close it). Backpacks are attached by dragging
	# them into the Inventar tab.
	if ShopGoods.is_box(own[index]):
		toggle_container(StashContainers.box_uid(index))
		AudioManager.play_sound("pickup", 0.9)
		return
	# A backpack: attach it to the bag (where it fits first), the Inventar tab shows it.
	if ShopGoods.is_backpack(own[index]):
		if MetaState.attach_backpack_anywhere(index):
			AudioManager.play_sound("unlock", 1.2)
			_show_tab("inventory")
		else:
			AudioManager.play_sound("denied")
		_refresh()
		return
	var slot: String = MetaState.slot_of(own[index])
	if slot.is_empty():
		_bark("no_slot")
		AudioManager.play_sound("denied")
		return
	await _equip_animated(index)


func _on_hero_slot_clicked(slot: String) -> void:
	if _locked or not MetaState.unequip(slot):
		return
	_show_tab("equipment")
	AudioManager.play_sound("pickup")
	_refresh()


# --- Animations ---------------------------------------------------------------------

## The lever goes down, the table flips over and comes back with the new goods. `kind`:
## "" = a normal pull (paid), "tutorial" = Egon's free first pull with his gifts, "potion" = his
## free potion show. false (nothing happens) without enough gold.
## The question before an expensive lever pull (shop.json lever_confirm_below), "" = none: only
## when the pull costs gold and the box would have less than that afterwards.
func lever_warning() -> String:
	var below: int = int(Content.shop().get("lever_confirm_below", 0))
	var price: int = MetaState.lever_price()
	if below <= 0 or price <= 0 or price > MetaState.box():
		return ""
	var left: int = MetaState.box() - price
	if left >= below:
		return ""
	return Language.translate("Danach sind nur noch %d Gold in der Dose. Nochmal ziehen, dann geht's los.") % left


func _pull_lever(kind: String = "") -> bool:
	if kind.is_empty() and MetaState.lever_price() > MetaState.box():
		return false
	_locked = true
	_lever.texture_normal = LEVER_DOWN
	AudioManager.play_sound("door")
	var table_panel: Control = _table_panel
	table_panel.pivot_offset = table_panel.size / 2.0
	var flip := create_tween()
	flip.tween_property(table_panel, "scale:y", 0.0, FLIP_TIME).set_ease(Tween.EASE_IN)
	await flip.finished
	if kind == "tutorial":
		MetaState.lay_tutorial_table()
	elif kind == "potion":
		MetaState.lay_potion_table()
	else:
		MetaState.pull_lever(_rng)
	_refresh()
	flip = create_tween()
	flip.tween_property(table_panel, "scale:y", 1.0, FLIP_TIME).set_ease(Tween.EASE_OUT)
	await flip.finished
	_lever.texture_normal = LEVER_UP
	_locked = false
	return true


## Puts stash place `index` on the hero, with the picture flying there.
func _equip_animated(index: int) -> void:
	_show_tab("equipment")
	var own: Array[Dictionary] = MetaState.stash()
	var slot: String = MetaState.slot_of(own[index])
	var from: Rect2 = _stash_rect(index)
	var icon: Texture2D = ShopSlot.icon_of_piece(own[index])
	if not MetaState.equip(index):
		return
	AudioManager.play_sound("item")
	_refresh()
	var target: ShopSlot = _hero.get_slot(slot)
	if target:
		await _fly(icon, from, _rect(target), target)


## A picture flies from one place to another (global rects; refresh first). `target`: a ShopSlot
## that stays hidden until the picture arrives and then jumps.
func _fly(icon: Texture2D, from: Rect2, to: Rect2, target: Control = null) -> void:
	if icon == null or not from.has_area() or not to.has_area():
		return
	if target:
		target.modulate.a = 0.0
	var picture := TextureRect.new()
	picture.texture = icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.z_index = 10
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(picture)
	picture.global_position = from.position
	picture.size = from.size
	var fly := create_tween().set_parallel(true)
	fly.tween_property(picture, "global_position", to.position, FLY_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(picture, "size", to.size, FLY_TIME)
	await fly.finished
	picture.queue_free()
	if target and is_instance_valid(target):
		target.modulate.a = 1.0
		if target is ShopSlot:
			(target as ShopSlot).pop()


# --- Dungeon board ------------------------------------------------------------------

func get_board() -> DungeonBoard:
	return _board


func get_dialog() -> DialogBox:
	return _dialog


func get_skill_window() -> SkillTreeWindow:
	return _skill_window


## The achievements page (AchievementsWindow: every achievement by group, what it unlocks).
func _open_achievements() -> void:
	if _locked:
		return
	_board.hide()
	_skill_window.hide()
	_quest_window.hide()
	_contract_window.hide()
	_notes_window.hide()
	_achievements.open()


func _open_skills() -> void:
	if _locked:
		return
	_board.hide()
	_quest_window.hide()
	_contract_window.hide()
	_notes_window.hide()
	_skill_window.open()


func _open_board() -> void:
	if _locked:
		return
	_skill_window.hide()
	_quest_window.hide()
	_contract_window.hide()
	_notes_window.hide()
	_board.open()


## "Betreten": straight into dungeon `id` (its floors, dungeons.json "floors").
func _on_dungeon_entered(id: String) -> void:
	if not MetaState.is_dungeon_open(id):
		return
	# Readiness check: Egon mentions what is missing once (on the board, which stays open);
	# the next click on "Trotzdem betreten" starts the run.
	var warning: String = readiness_warning()
	if not warning.is_empty() and not _ready_warned:
		_ready_warned = true
		_board.show_warning(warning)
		AudioManager.play_sound("denied", 1.2)
		return
	_board.hide()
	Game.start_new_run(MetaState.run_character(), id)

class_name BagWindow
extends CanvasLayer
## Tab during a run: the bag (RunState.bag). The game stops while it is open. Kept small:
##   - in the middle the bag as a grid (BagBoard, Bag.MAIN: the bag and the backpacks attached at
##     home), below it the safe place (golden, Bag.SAFE): what lies there stays when the player
##     dies. Every piece of loot covers its cells (a rat fur 2×2, a staff 4×1, a ruby 3×3);
##   - drag and drop moves it (the same thing stacks, else two pieces swap), R or the right mouse
##     button while dragging turns it; dragging it out of the window drops it on the floor in
##     front of the player (Dungeon.drop_from_bag), to make room;
##   - the gold of the run lies in the bag like everything else (Bag.GOLD);
##   - opened with F at a merchant (open(true), Dungeon.trading) it is his trade window: at the
##     buyer a right click sells a piece (Dungeon.sell_from_bag); the relic merchant offers his
##     relics above the bag (Dungeon.merchant_relics, buttons: Dungeon.buy_relic);
##   - opened with F at the Blutaltar (open_altar, Dungeon.offering) it is the altar's window: a
##     button above the bag cuts a whole heart (DungeonExtraRooms.offer_blood), a right click
##     gives a piece of loot (DungeonExtraRooms.offer_loot); how much is needed stays secret;
##   - left, small: the hero's equipment from home (HeroPanel, only shown) and the values of the
##     run; right the whole floor (Minimap.always_big); below the items of the run;
##   - the guide of the first run (DungeonGuide) can show a line at the top and let the safe place
##     pulse (set_guide);
##   - under the safe place: what the bag is worth (what Egon pays for the loot, Bag.total_value);
##   - holding X over a piece of loot for DROP_HOLD seconds throws it on the floor (no dragging);
##   - the values of the run end with the number of active synergies (their names as tooltip);
##   - top right a small button Filter opens the pickup filter (PickupFilterPanel: at most so many
##     bombs / keys, leave loot worth less than N gold); it glows golden while a filter is on;
##   - top left the button Tausch shows Egon's exchange instead of the bag (TradePanel.show_only:
##     only to look at, counted is the stash at home + this bag; trading is at Egon's), a second
##     click (Inventar) brings the bag back (show_trade);
##   - a right or double click on a container of the bag (the key pouch) shows what lies in it
##     (ContainerWindow.show_in_run, beside the bag); its pieces can be dragged out into the bag
##     or the safe place (BagBoard, Bag.take_from_box); again: it closes.
## Only shows and forwards; the rules are in Bag and Dungeon. Built in code (no .tscn).

signal closed

const MAP_SIZE := Vector2(132, 150)
const ITEM_SIZE := Vector2(18, 18)
const HERO_SCALE: float = 0.6
## Room for the bag grid (with its backpacks) in the middle; the cells shrink to fit.
const BOARD_ROOM := Vector2(250, 130)
## The middle panel always has this size (it does not grow or jump while the text changes).
const PANEL_SIZE := Vector2(300, 292)
## The description of the piece under the mouse: this wide, at most this many lines (fixed room).
const INFO_WIDTH: float = 200.0
const INFO_LINES: int = 6
## Holding X this long over loot throws it on the floor.
const DROP_HOLD: float = 0.45
const DROP_KEY: Key = KEY_X
const STATS_COLOR := Color(1, 0.9, 0.75)
const SAFE_COLOR := Color(1.0, 0.78, 0.3)
const GUIDE_COLOR := Color(0.55, 1.0, 0.6)
const PANEL_COLOR := Color(0.11, 0.08, 0.07, 0.96)
const PANEL_BORDER := Color(0.55, 0.38, 0.2)
## Width of the filter button and of the Tausch button left of the title (so it stays centred).
const FILTER_WIDTH: float = 44.0
## Room of the offer list on the Tausch page (inside PANEL_SIZE).
const TRADE_ROOM := Vector2(280, 198)

var run: RunState
var dungeon: Dungeon

var _backdrop: ColorRect
var _panel: PanelContainer
var _hero: HeroPanel
var _hero_holder: Control
var _stats: Label
var _items: HFlowContainer
## The floor map beside the bag.
var map: Minimap
## The bag with its backpacks, and the safe place.
var main_board: BagBoard
var safe_board: BagBoard
var _info_name: Label
var _info_text: Label
var _hint: Label
var _worth: Label
## Quick drop: the piece under the mouse and how long X is held.
var _hovered: int = -1
var _drop_held: float = 0.0
var _guide: Label
## The merchant's relic offer (only shown in the trade window).
var _offer: VBoxContainer
## The altar's row above the bag (only in the altar's window): the knife button.
var _altar_row: HBoxContainer
var _blood_button: Button
## The pickup filter: its button (top right of the bag) and its small window.
var filter_button: Button
var filter_panel: PickupFilterPanel
## The Tausch page (only to look at) and its button; _bag_page = everything of the bag below the title.
var trade_button: Button
var trade_panel: TradePanel
var _bag_page: VBoxContainer
var _title: Label
## The opened container of the bag (drag out only), hidden while none is open.
var container_peek: ContainerWindow


func _init() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(run_state: RunState, the_dungeon: Dungeon) -> void:
	run = run_state
	dungeon = the_dungeon
	_build()
	hide()


## `trade` = opened at the merchant (F): his trade window.
func open(trade: bool = false) -> void:
	if dungeon:
		dungeon.trading = trade and dungeon.in_shop()
		dungeon.offering = false
	_altar_row.hide()
	show_trade(false)
	_refresh_offer()
	_hint.text = _hint_text()
	_hint.visible = key_help_on()
	main_board.refresh()
	safe_board.refresh()
	_refresh_run()
	_show_info(-1)
	_refresh_worth()
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Pops open: a little smaller and see-through at first.
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.92, 0.92)
	_panel.modulate.a = 0.0
	_backdrop.color.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.12)
	tween.tween_property(_backdrop, "color:a", 0.45, 0.16)
	AudioManager.play_sound("pickup", 0.8)


## Opened with F at the Blutaltar: the bag as the altar's window (blood button, right click gives).
func open_altar() -> void:
	open(false)
	if dungeon == null:
		return
	dungeon.offering = true
	_altar_row.show()
	_refresh_altar()
	_hint.text = _hint_text()


func close() -> void:
	if dungeon:
		dungeon.trading = false
		dungeon.offering = false
	filter_panel.hide()
	container_peek.hide()
	hide()
	get_tree().paused = false
	closed.emit()


## The guide's line at the top ("" = none) and whether the safe place pulses.
func set_guide(text: String, point_at_safe: bool) -> void:
	_guide.text = text
	_guide.visible = not text.is_empty()
	safe_board.pulse = point_at_safe


func _input(event: InputEvent) -> void:
	# Turning a dragged piece (before the GUI sees the right click).
	if visible and BagBoard.is_turn_event(event) and BagBoard.rotate_drag(get_viewport()):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(Controls.BAG) or event.is_action_pressed(Controls.PAUSE)):
		get_viewport().set_input_as_handled()
		close()


# --- Building -------------------------------------------------------------------

func _build() -> void:
	# The dark backdrop is also the "floor": things dropped on it fall out of the bag.
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0, 0, 0, 0.45)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.set_drag_forwarding(Callable(), _can_drop_on_floor, _drop_on_floor)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 4)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(outer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(row)
	row.add_child(_build_hero())
	_panel = _new_panel()
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_panel)
	var map_panel: PanelContainer = _new_panel()
	map_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(map_panel)
	map = Minimap.new()
	map.always_big = true
	map.custom_minimum_size = MAP_SIZE
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(map)
	map.setup(dungeon, dungeon.player)
	outer.add_child(_build_items())

	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 4)
	_panel.add_child(frame)
	# Title in the middle, the filter button at the right edge, the Tausch button at the left.
	var title_row := HBoxContainer.new()
	frame.add_child(title_row)
	filter_button = Button.new()
	filter_button.name = "FilterButton"
	filter_button.text = Language.translate("Filter")
	filter_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	filter_button.focus_mode = Control.FOCUS_NONE
	filter_button.tooltip_text = Language.translate("Was du im Dungeon nicht mehr aufheben willst")
	filter_button.add_theme_font_size_override("font_size", 8)
	filter_button.custom_minimum_size = Vector2(FILTER_WIDTH, 0)
	filter_button.pressed.connect(toggle_filter)
	trade_button = Button.new()
	trade_button.name = "TradeButton"
	trade_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	trade_button.focus_mode = Control.FOCUS_NONE
	trade_button.add_theme_font_size_override("font_size", 8)
	trade_button.custom_minimum_size = Vector2(FILTER_WIDTH, 0)
	trade_button.pressed.connect(func() -> void:
			AudioManager.play_sound("ui_click")
			show_trade(not trade_panel.visible))
	title_row.add_child(trade_button)
	_title = _small_label(Language.translate("Inventar"), 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	title_row.add_child(_title)
	title_row.add_child(filter_button)
	_title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	_title.add_theme_constant_override("outline_size", 3)
	frame.add_child(UiStyle.divider_line())
	trade_panel = TradePanel.new()
	trade_panel.show_only(run.bag, TRADE_ROOM)
	trade_panel.hide()
	frame.add_child(trade_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	frame.add_child(column)
	_bag_page = column
	container_peek = ContainerWindow.new()
	container_peek.name = "ContainerPeek"
	add_child(container_peek)
	filter_panel = PickupFilterPanel.new()
	filter_panel.hide()
	filter_panel.changed.connect(_refresh_filter_button)
	add_child(filter_panel)
	_refresh_filter_button()
	_guide = _small_label("", 8)
	_guide.add_theme_color_override("font_color", GUIDE_COLOR)
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guide.custom_minimum_size = Vector2(180, 0)
	_guide.hide()
	column.add_child(_guide)
	column.add_child(_build_offer())
	column.add_child(_build_altar_row())

	main_board = BagBoard.new()
	main_board.name = "MainBoard"
	safe_board = BagBoard.new()
	safe_board.name = "SafeBoard"
	var cell: float = BagBoard.fit_cell(_span_of(Bag.MAIN), BOARD_ROOM)
	main_board.cell_px = cell
	safe_board.cell_px = cell
	main_board.setup(run.bag, Bag.MAIN)
	safe_board.setup(run.bag, Bag.SAFE)
	for board: BagBoard in [main_board, safe_board]:
		board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		board.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		board.hovered.connect(_show_info)
		board.dropped.connect(_refresh_worth)
		board.right_clicked.connect(_on_right_click)
		board.shift_clicked.connect(shift_move)
		board.double_clicked.connect(_on_double_click)
		board.dropped.connect(func() -> void: _show_info(-1))
		board.dropped.connect(_refresh_peek)
	column.add_child(main_board)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	column.add_child(bottom)
	bottom.add_child(safe_board)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(info)
	var safe_text := _small_label(Language.translate("Sicherer Platz: bleibt, wenn du stirbst"), 8)
	safe_board.tooltip_text = gold_limit_text()
	safe_text.add_theme_color_override("font_color", SAFE_COLOR)
	safe_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	safe_text.custom_minimum_size = Vector2(110, 0)
	info.add_child(safe_text)
	_worth = _small_label("", 8)
	_worth.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	info.add_child(_worth)
	_info_name = _small_label("", 8)
	_info_name.custom_minimum_size = Vector2(INFO_WIDTH, 0)
	_info_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(_info_name)
	_info_text = _small_label("", 8)
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Fixed room: always INFO_LINES lines high, longer texts are cut (the window keeps its size).
	_info_text.max_lines_visible = INFO_LINES
	_info_text.custom_minimum_size = Vector2(INFO_WIDTH, INFO_LINES * 10.0)
	_info_text.modulate = Color(0.85, 0.8, 0.75)
	info.add_child(_info_text)

	_hint = _small_label(_hint_text(), 8)
	_hint.modulate = Color(0.7, 0.65, 0.6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(180, 0)
	column.add_child(_hint)


## `on` = the Tausch page (Egon's offers, only to look at) instead of the bag; false = the bag.
func show_trade(on: bool) -> void:
	if on:
		trade_panel.refresh()
		filter_panel.hide()
	trade_panel.visible = on
	_bag_page.visible = not on
	# The filter button stays in its place (the title stays centred), it is only not there to see.
	filter_button.modulate.a = 0.0 if on else 1.0
	filter_button.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	_title.text = Language.translate("Tausch") if on else Language.translate("Inventar")
	trade_button.text = Language.translate("Inventar") if on else Language.translate("Tausch")
	trade_button.tooltip_text = "" if on else Language.translate("Egons Tausch-Angebote ansehen")


## Opens or closes the small filter window, just below the button at the right edge of the bag.
func toggle_filter() -> void:
	if filter_panel.visible:
		filter_panel.hide()
		return
	filter_panel.refresh()
	filter_panel.show()
	filter_panel.reset_size()
	var corner: Vector2 = filter_button.get_global_rect().end
	filter_panel.position = Vector2(corner.x - filter_panel.size.x, corner.y + 2)
	AudioManager.play_sound("ui_click")


## The button glows golden while a filter is on.
func _refresh_filter_button() -> void:
	var on: bool = PickupFilter.is_active()
	filter_button.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35) if on else Color(0.85, 0.8, 0.75))
	filter_button.text = Language.translate("Filter an") if on else Language.translate("Filter")


## Width × height in cells of a section of the bag (to pick the cell size).
func _span_of(section: String) -> Vector2i:
	var cells: Array[Vector2i] = run.bag.section_cells(section)
	if cells.is_empty():
		return Vector2i.ONE
	var low: Vector2i = cells[0]
	var high: Vector2i = cells[0]
	for c: Vector2i in cells:
		low = low.min(c)
		high = high.max(c)
	return high - low + Vector2i.ONE


func _new_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	return panel


func _small_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


## true in the altar's window (right click gives loot to the Blutaltar).
func _at_altar() -> bool:
	return dungeon != null and dungeon.offering


## The knife button above the bag (hidden outside the altar's window).
func _build_altar_row() -> Control:
	_altar_row = HBoxContainer.new()
	_altar_row.name = "AltarRow"
	_altar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_altar_row.add_theme_constant_override("separation", 6)
	_blood_button = Button.new()
	_blood_button.name = "Blood"
	_blood_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_blood_button.add_theme_font_size_override("font_size", 8)
	_blood_button.focus_mode = Control.FOCUS_NONE
	_blood_button.text = Language.translate("Blut opfern (ein Herz)")
	_blood_button.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_blood_button.pressed.connect(offer_blood)
	_altar_row.add_child(_blood_button)
	var or_loot := _small_label(Language.translate("oder Beute mit Rechtsklick geben"), 8)
	or_loot.modulate = Color(1, 1, 1, 0.75)
	or_loot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_altar_row.add_child(or_loot)
	_altar_row.hide()
	return _altar_row


## The knife button only works with more than one heart.
func _refresh_altar() -> void:
	if _blood_button:
		_blood_button.disabled = run.health + run.blue <= 2


## The knife: a whole heart for the altar (DungeonExtraRooms.offer_blood).
func offer_blood() -> bool:
	if not _at_altar() or not dungeon.extra_rooms.offer_blood():
		return false
	_refresh_run()
	_refresh_altar()
	_info_name.text = ""
	_info_text.text = Language.translate("Du schneidest dich, Blut tropft in die Schale")
	return true


## Gives bag place `index` to the altar (DungeonExtraRooms.offer_loot). Returns its favour.
func offer_loot(index: int) -> float:
	if not _at_altar():
		return 0.0
	var gain: float = dungeon.extra_rooms.offer_loot(index)
	_info_name.text = ""
	if gain <= 0.0:
		_info_text.text = Language.translate("Das will der Altar nicht")
		return 0.0
	main_board.refresh()
	safe_board.refresh()
	_refresh_worth()
	_info_text.text = Language.translate("Der Altar nimmt deine Gabe")
	return gain


## true in the buyer's trade window (only he buys loot: right click sells).
func _in_shop() -> bool:
	return dungeon != null and dungeon.trading and dungeon.merchant_buys()


## What the bag is worth: what Egon pays for all the loot in it.
func _refresh_worth() -> void:
	_worth.text = Language.translate("Wert der Tasche: %d Gold") % run.bag.total_value()


## Quick drop: X held over a piece of loot fills a bar, then it falls on the floor.
func _process(delta: float) -> void:
	if not visible:
		return
	if not Input.is_physical_key_pressed(DROP_KEY) or _hovered < 0 or not _can_drop_index(_hovered):
		if _drop_held > 0.0:
			_drop_held = 0.0
			_show_info(_hovered)
		return
	_drop_held += delta
	var filled: int = clampi(int(_drop_held / DROP_HOLD * 5.0), 0, 5)
	_info_text.text = Language.translate("Wegwerfen …") + " " + "■".repeat(filled) + "□".repeat(5 - filled)
	if _drop_held >= DROP_HOLD:
		_drop_held = 0.0
		if dungeon and dungeon.drop_from_bag(_hovered):
			AudioManager.play_sound("pickup", 0.6)
			main_board.refresh()
			safe_board.refresh()
			_refresh_worth()
		_hovered = -1
		_show_info(-1)


func _can_drop_index(index: int) -> bool:
	var place: Dictionary = run.bag.get_place(index)
	return not place.is_empty() and not Bag.is_piece(place)


func _hint_text() -> String:
	var turn: String = Language.translate("R / Rechtsklick beim Ziehen: drehen") + " · " + Language.translate("X halten: wegwerfen") + " · " + Language.translate("Shift+Klick: sicherer Platz")
	if _in_shop():
		return Language.translate("Rechtsklick: an den Händler verkaufen · Ziehen: sortieren · Tab: schließen") + "\n" + turn
	if _at_altar():
		return Language.translate("Rechtsklick: Beute dem Altar geben · Oben: Blut opfern · Tab: schließen") + "\n" + turn
	if dungeon != null and dungeon.trading:
		return Language.translate("Oben: Relikte kaufen · Tab: schließen") + "\n" + turn
	if dungeon != null and dungeon.in_shop() and dungeon.merchant_buys():
		return Language.translate("Verkaufen: zum Händler gehen und %s drücken · Tab: schließen") % Controls.binding_name(Controls.TALK) + "\n" + turn
	return Language.translate("Ziehen: sortieren · Aus dem Fenster ziehen: fallen lassen · Tab: schließen") + "\n" + turn


static func _box(fill: Color, border: Color, width: int, corner: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(corner)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


## The relic merchant's offers (Dungeon.merchant_relics): one row each with picture, name, runs
## and price and a button to buy it. Rebuilt by _refresh_offer.
func _build_offer() -> Control:
	_offer = VBoxContainer.new()
	_offer.name = "Offers"
	_offer.add_theme_constant_override("separation", 2)
	_offer.hide()
	return _offer


## Shows the relic offers in the trade window (hidden without any or outside the trade window).
func _refresh_offer() -> void:
	if _offer == null:
		return
	for child: Node in _offer.get_children():
		child.queue_free()
	var relics: Array[Dictionary] = []
	if dungeon != null and dungeon.trading:
		relics = dungeon.merchant_relics
	_offer.visible = not relics.is_empty()
	for i in relics.size():
		_offer.add_child(_offer_row(relics[i], i))


func _offer_row(relic: Dictionary, index: int) -> Control:
	var row := HBoxContainer.new()
	row.name = "Offer%d" % index
	row.add_theme_constant_override("separation", 4)
	var data: Dictionary = Content.item(String(relic["id"]))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.framed(Rarity.color(ShopGoods.relic_tier(String(relic["id"])))))
	row.add_child(frame)
	var icon := TextureRect.new()
	icon.custom_minimum_size = ITEM_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = load(String(data.get("icon", ""))) as Texture2D
	frame.add_child(icon)
	var runs: int = int(relic.get("left", -1))
	var lasts: String = Language.translate("hält für immer") if ShopGoods.relic_forever(relic) else Language.translate("hält %d Runs") % runs
	var text := _small_label("%s (%s)\n%s" % [Language.translate(String(data.get("name", ""))), lasts, Language.translate(String(data.get("desc", "")))], 8)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(150, 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.modulate = Rarity.color(ShopGoods.relic_tier(String(relic["id"]))).lightened(0.3)
	row.add_child(text)
	var button := Button.new()
	button.name = "Buy"
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.add_theme_font_size_override("font_size", 8)
	button.focus_mode = Control.FOCUS_NONE
	button.text = Language.translate("Kaufen: %d Gold") % int(relic.get("price", 0))
	button.disabled = run.coins < int(relic.get("price", 0))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(buy_relic.bind(index))
	row.add_child(button)
	return row


## Buys relic `index` of the relic merchant (Dungeon.buy_relic); it leaves the offers.
func buy_relic(index: int = 0) -> bool:
	if dungeon == null or not dungeon.buy_relic(index):
		return false
	_refresh_offer()
	_info_name.text = ""
	_info_text.text = Language.translate("Gekauft! Das Relikt wartet zu Hause im Inventar.")
	return true


## The hero's equipment (small, only shown: it is changed at home) and the values below it.
func _build_hero() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_hero_holder = Control.new()
	_hero_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_hero_holder)
	_hero = HeroPanel.new()
	_hero.scale = Vector2(HERO_SCALE, HERO_SCALE)
	_hero_holder.add_child(_hero)
	var stats_panel: PanelContainer = _new_panel()
	column.add_child(stats_panel)
	_stats = _small_label("", 8)
	_stats.add_theme_color_override("font_color", STATS_COLOR)
	stats_panel.add_child(_stats)
	return column


## The items of the run in a row, each with its name and description as tooltip.
func _build_items() -> Control:
	var panel: PanelContainer = _new_panel()
	_items = HFlowContainer.new()
	_items.add_theme_constant_override("h_separation", 3)
	_items.add_theme_constant_override("v_separation", 3)
	_items.custom_minimum_size = Vector2(ITEM_SIZE.x, ITEM_SIZE.y)
	panel.add_child(_items)
	return panel


# --- The run (left and below) ---------------------------------------------------

## Equipment, values and items as they are now.
func _refresh_run() -> void:
	_hero.refresh()
	_hero_holder.custom_minimum_size = _hero.get_combined_minimum_size() * HERO_SCALE
	var s: ShotStats = run.stats
	_stats.text = "%s: %s\n%s: %s/s\n%s: %s\n%s: %s" % [
			Language.translate("Schaden"), PauseMenu.format_number(s.damage),
			Language.translate("Angriffstempo"), PauseMenu.format_number(1.0 / s.fire_delay),
			Language.translate("Tempo"), PauseMenu.format_number(s.move_speed),
			Language.translate("Glück"), PauseMenu.format_number(s.luck)]
	# How far the shots fly (metres).
	_stats.text += "\n%s: %s m" % [Language.translate("Reichweite"), PauseMenu.format_number(s.reach)]
	for child: Node in _items.get_children():
		child.queue_free()
	var counts: Dictionary[String, int] = {}
	for id: String in run.items:
		counts[id] = counts.get(id, 0) + 1
	for id: String in counts:
		var data: Dictionary = Content.item(id)
		var icon := TextureRect.new()
		icon.texture = load(String(data.get("icon", ""))) as Texture2D
		icon.custom_minimum_size = ITEM_SIZE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var name_text: String = Language.translate(String(data.get("name", id)))
		if counts[id] > 1:
			name_text += " ×%d" % counts[id]
		icon.tooltip_text = (name_text + "\n" + Language.translate(String(data.get("desc", ""))) + "\n" + ShotStats.status_text(id)).strip_edges()
		_items.add_child(icon)
	if counts.is_empty():
		var none := _small_label(Language.translate("Noch keine Items in diesem Run."), 8)
		none.modulate = Color(0.7, 0.65, 0.6)
		_items.add_child(none)


# --- Showing --------------------------------------------------------------------

## Shift+click: the piece goes from the bag into the safe place or back (where there is room).
func shift_move(index: int) -> bool:
	var place: Dictionary = run.bag.get_place(index)
	if place.is_empty():
		return false
	var from: String = run.bag.section_of(Vector2i(int(place["x"]), int(place["y"])))
	var target: String = Bag.SAFE if from == Bag.MAIN else Bag.MAIN
	var spot: Dictionary = run.bag.free_spot_for(place, target)
	var gold_to_safe: bool = String(place["id"]) == Bag.GOLD and target == Bag.SAFE
	var count_before: int = int(place.get("count", 1))
	if spot.is_empty() or not run.bag.move_to(index, Vector2i(int(spot["x"]), int(spot["y"])), bool(spot["rot"])):
		AudioManager.play_sound("denied")
		_info_text.text = gold_limit_text() if gold_to_safe and run.bag.safe_gold_room() <= 0 else Language.translate("Kein Platz")
		return false
	AudioManager.play_sound("pickup", 1.1)
	main_board.refresh()
	safe_board.refresh()
	_show_info(-1)
	# Only a part of the gold went in: say why.
	if gold_to_safe and index < run.bag.size() and int(run.bag.get_place(index).get("count", 0)) < count_before and String(run.bag.get_place(index).get("id", "")) == Bag.GOLD:
		_info_text.text = gold_limit_text()
	return true


## "Im sicheren Platz höchstens 200 Gold (so viel, wie in deine Dose passt)".
func gold_limit_text() -> String:
	return Language.translate("Im sicheren Platz höchstens %d Gold (so viel, wie in deine Dose passt)") % run.bag.safe_gold_limit


## Key help on (settings: "Tastenhilfe anzeigen").
static func key_help_on() -> bool:
	return bool(WindowLayout.get_setting("ui", "key_help", true))


## Right click on a piece: in the trade window the merchant buys it; elsewhere loot with a use
## (the escape scroll) is used (Dungeon.use_from_bag).
func _on_right_click(index: int) -> void:
	if toggle_container(index):
		return
	if _in_shop():
		sell(index)
	elif _at_altar():
		offer_loot(index)
	elif dungeon != null:
		# RunScene closes the window when the scroll takes the player out.
		dungeon.use_from_bag(index)


## Double click on a piece: loot with a use (escape scroll, escape rope) is used; the window closes,
## so the player sees the rope come down. At the merchant nothing happens (right click sells).
func _on_double_click(index: int) -> void:
	if toggle_container(index):
		return
	if _in_shop() or _at_altar() or dungeon == null:
		return
	if dungeon.use_from_bag(index) and visible:
		close()


## Right or double click on bag place `index`: a container (the key pouch) shows what lies in it,
## beside the bag, to drag pieces out (again: closes). false = no container there.
func toggle_container(index: int) -> bool:
	var place: Dictionary = run.bag.get_place(index)
	if not ShopGoods.is_container(place):
		return false
	if container_peek.visible and container_peek.uid == int(place.get("uid", 0)):
		container_peek.hide()
	else:
		container_peek.show_in_run(place)
		container_peek.reset_size()
		var at := Vector2(_panel.global_position.x + _panel.size.x + 4.0, _panel.global_position.y)
		container_peek.position = container_peek.keep_inside(at, get_viewport().get_visible_rect())
	AudioManager.play_sound("pickup", 0.9)
	return true


## The opened container shows what lies in it now (it may have moved); gone: closed.
func _refresh_peek() -> void:
	if not container_peek.visible:
		return
	for place: Dictionary in run.bag.places:
		if ShopGoods.is_container(place) and int(place.get("uid", 0)) == container_peek.uid:
			container_peek.show_in_run(place)
			return
	container_peek.hide()


## Sells place `index` to the merchant (only in the shop room). Returns the gold.
func sell(index: int) -> int:
	if dungeon == null:
		return 0
	var gold: int = dungeon.sell_from_bag(index)
	if gold > 0:
		_refresh_offer()
		_refresh_worth()
		_info_name.text = ""
		_info_text.text = Language.translate("Verkauft für %d Gold") % gold
	return gold


func _show_info(index: int) -> void:
	_hovered = index
	var place: Dictionary = run.bag.get_place(index) if index >= 0 else {}
	if place.is_empty():
		_info_name.text = ""
		_info_text.text = ""
		return
	if Bag.is_piece(place):
		# Gear, a relic or a potion carried along: the same text as in Egon's shop.
		var text: String = ShopSlot.describe(place, false)
		if ShopGoods.is_container(place):
			# The shop's last line (click, drag in) does not hold here: right click looks inside.
			var parts: PackedStringArray = text.split("\n")
			parts[parts.size() - 1] = Language.translate("Rechtsklick: hineinschauen")
			text = "\n".join(parts)
		var lines: PackedStringArray = text.split("\n", false, 1)
		_info_name.text = lines[0]
		_info_name.modulate = Rarity.color(ShopSlot.rarity_of(place))
		_info_text.text = lines[1] if lines.size() > 1 else ""
		return
	var data: Dictionary = Content.material(String(place["id"]))
	var tier: int = int(data.get("rarity", 1))
	_info_name.text = "%s ×%d" % [Language.translate(String(data.get("name", ""))), int(place["count"])]
	_info_name.modulate = Rarity.color(tier)
	var cells: Vector2i = BagLayout.loot_size(String(place["id"]))
	var worth: String = Language.translate("Wert: %d Gold") % int(data.get("value", 0))
	if _in_shop() and run.sell_price(index) > 0:
		worth = Language.translate("Rechtsklick: verkaufen für %d Gold") % run.sell_price(index)
	elif _at_altar() and dungeon.extra_rooms.loot_favour(index) > 0.0:
		worth = Language.translate("Rechtsklick: dem Altar geben")
	elif not _in_shop() and not _at_altar() and String(data.get("use", "")) == "escape":
		worth = Language.translate("Rechtsklick: lesen")
	_info_text.text = "%s · %d×%d · %s\n%s" % [Rarity.label(tier), cells.x, cells.y, worth, Language.translate(String(data.get("desc", "")))]


# --- Dropping on the floor --------------------------------------------------------

## Loot can be thrown on the floor; gear, relics and potions cannot (there is no pickup for them).
func _can_drop_on_floor(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).has("bag_index") 			and not Bag.is_piece(run.bag.get_place(int((data as Dictionary)["bag_index"])))


func _drop_on_floor(_at: Vector2, data: Variant) -> void:
	if dungeon and dungeon.drop_from_bag(int((data as Dictionary)["bag_index"])):
		AudioManager.play_sound("pickup", 0.6)
		_show_info(-1)
		_refresh_worth()

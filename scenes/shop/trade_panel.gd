class_name TradePanel
extends PanelContainer
## The Tausch tab in Egon's shop (data/trades.json, Trades, Trades.trade): one row per offer,
## left what it costs (picture and "have/need", green when enough is at home), right what you get
## (a ShopSlot with its tooltip) and the button "Tauschen". Closed offers are grey and say why.
## Built in code; the shop calls refresh and hears `trade_requested`.
## In the dungeon (Tab, BagWindow) it only shows the offers (show_only): the counts are the stash
## at home plus the bag of the run, no "Tauschen" (that is only at Egon's).

signal trade_requested(id: String)

const ROOM := Vector2(222, 226)
const COST_ICON := Vector2(18, 18)
const ENOUGH := Color(0.45, 0.9, 0.45)
const MISSING := Color(1.0, 0.4, 0.35)
const STASH_ICON: Texture2D = preload("res://assets/sprites/props/chest.png")

var _rows: VBoxContainer
var _buttons: Dictionary[String, Button] = {}
var _hint: Label
var _scroll: ScrollContainer
## Set by show_only: the bag of the run; null = in the shop (trading possible).
var _run_bag: Bag = null


func _init() -> void:
	name = "TradePanel"
	add_theme_stylebox_override("panel", ShopSlot.box(Color(0.1, 0.08, 0.07, 0.92), Color(0.4, 0.32, 0.25), 1))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	var title := _label(Language.translate("Tausch: Beute gegen Besonderes"), 11, Color(1, 0.86, 0.55))
	column.add_child(title)
	_hint = _label(Language.translate("Gezählt wird alles zu Hause: Lager, Inventar und Behälter."), 11, Color(0.75, 0.7, 0.65))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(ROOM.x, 0)
	column.add_child(_hint)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = ROOM
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 3)
	_rows.custom_minimum_size = Vector2(ROOM.x - 10, 0)
	_scroll.add_child(_rows)


## Only to look at (dungeon, Tab): counts = stash at home + `run_bag`, no "Tauschen"; the list
## gets `room` (it has to fit into the bag window).
func show_only(run_bag: Bag, room: Vector2) -> void:
	_run_bag = run_bag
	_scroll.custom_minimum_size = room
	_rows.custom_minimum_size = Vector2(room.x - 10, 0)
	_hint.custom_minimum_size = Vector2(room.x, 0)
	_hint.text = Language.translate("Gezählt: Lager zu Hause und deine Tasche. Tauschen kannst du bei Egon.")


## How much of loot `id` counts: at home (shop) or stash at home + the run's bag (dungeon).
func _count(id: String) -> int:
	if _run_bag != null:
		return Trades.stash_count(id) + _run_bag.count_of(id)
	return Trades.home_count(id)


func get_button(id: String) -> Button:
	return _buttons.get(id, null)


## Builds every row new (counts, open or closed).
func refresh() -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	_buttons.clear()
	for offer: Dictionary in Trades.all():
		if not Trades.gives_something(offer):
			continue
		var piece: Dictionary = Trades.piece_of(offer)
		_rows.add_child(_row(offer, piece))


func _row(offer: Dictionary, piece: Dictionary) -> Control:
	var id: String = String(offer.get("id", ""))
	var open: bool = Trades.is_open(offer) and not Trades.is_used_up(offer)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ShopSlot.box(Color(0.16, 0.12, 0.1, 0.95), Color(0.32, 0.27, 0.24), 1))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	frame.add_child(line)
	var costs := VBoxContainer.new()
	costs.add_theme_constant_override("separation", 1)
	costs.custom_minimum_size = Vector2(78, 0)
	line.add_child(costs)
	for cost: Array in Trades.costs(offer):
		var loot: String = String(cost[0])
		var need: int = int(cost[1])
		var have: int = _count(loot)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 2)
		var icon := TextureRect.new()
		icon.texture = ShopSlot.icon_of(loot)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = COST_ICON
		icon.tooltip_text = ShopSlot.describe({"id": loot, "count": 1}, false)
		icon.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pair.add_child(icon)
		pair.add_child(_label("%d/%d" % [mini(have, 999), need], 11, ENOUGH if have >= need else MISSING))
		costs.add_child(pair)
	line.add_child(_label("→", 12, Color(1, 0.86, 0.55)))
	line.add_child(_reward(offer, piece))
	if open and _run_bag != null:
		# Dungeon: only a mark that everything is there.
		var enough: bool = Trades.costs(offer).all(func(cost: Array) -> bool: return _count(String(cost[0])) >= int(cost[1]))
		line.add_child(_label("✓" if enough else "", 12, ENOUGH))
	elif open:
		var button := Button.new()
		button.name = "Trade_" + id
		button.text = Language.translate("Tauschen")
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.disabled = not Trades.can_trade(id)
		button.pressed.connect(func() -> void: trade_requested.emit(id))
		line.add_child(button)
		_buttons[id] = button
	else:
		frame.modulate = Color(0.6, 0.6, 0.6)
		var reason := _label(Trades.lock_reason(offer), 11, Color(0.85, 0.8, 0.75))
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason.custom_minimum_size = Vector2(60, 0)
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(reason)
	return frame


## What you get: the piece as a ShopSlot, or for a bigger stash a chest with its tooltip.
func _reward(offer: Dictionary, piece: Dictionary) -> Control:
	if not piece.is_empty():
		var slot := ShopSlot.new()
		slot.show_entry(piece)
		slot.tooltip_text = ShopSlot.describe(piece, false)
		return slot
	var chest := TextureRect.new()
	chest.texture = STASH_ICON
	chest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chest.custom_minimum_size = ShopSlot.SIZE
	chest.mouse_filter = Control.MOUSE_FILTER_STOP
	chest.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var title: String = Language.translate("Größeres Lager")
	var text: String = ""
	if Trades.stash_columns(offer) > 0:
		text = Language.translate("Das Lager bekommt %d Spalten mehr. Für immer.") % Trades.stash_columns(offer)
	else:
		var rows: int = Trades.stash_rows(offer)
		if rows == 1:
			text = Language.translate("Das Lager bekommt %d Reihe mehr. Für immer.") % rows
		else:
			text = Language.translate("Das Lager bekommt %d Reihen mehr. Für immer.") % rows
	if Trades.is_once(offer):
		text += "\n" + Language.translate("Nur einmal.")
	chest.tooltip_text = title + "\n" + text
	return chest


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

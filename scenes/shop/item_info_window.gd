class_name ItemInfoWindow
extends Control
## "Untersuchen" (right click menu in Egon's shop): everything about one piece in its own window.
##   - its picture in its rarity frame, the name in that colour;
##   - the text of the shop (ShopSlot.describe: kind, values, description);
##   - what Egon pays for it (ShopGoods.sell_price; loot: each and all together);
##   - for loot: which enemies drop it (data/loot.json enemies, with the chance; enemies never
##     beaten show as "???");
##   - what it can be traded for at Egon's (data/trades.json "give");
##   - whether it is locked.
## X, a click beside it or Escape closes it. Only shows, changes nothing.

const SIZE := Vector2(300, 250)
const SECTION := Color(1.0, 0.86, 0.5)
const TEXT := Color(0.9, 0.85, 0.78)
const DIM := Color(0.68, 0.62, 0.56)

var _icon: TextureRect
var _frame: PanelContainer
var _name: Label
var _body: VBoxContainer


func _ready() -> void:
	name = "ItemInfoWindow"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = SIZE
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	column.add_child(head)
	_frame = PanelContainer.new()
	head.add_child(_frame)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(40, 40)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.add_child(_icon)
	_name = UiStyle.title("", 16)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(_name)
	var close_button := Button.new()
	close_button.name = "Close"
	close_button.text = "X"
	close_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	head.add_child(close_button)
	column.add_child(UiStyle.divider_line())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, SIZE.y - 76)
	column.add_child(scroll)
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", 3)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	hide()


## Shows `piece` (a stash or bag place).
func show_piece(piece: Dictionary) -> void:
	var color: Color = Rarity.color(ShopSlot.rarity_of(piece))
	_frame.add_theme_stylebox_override("panel", UiStyle.framed(color))
	_icon.texture = ShopSlot.icon_of_piece(piece)
	var lines: PackedStringArray = ShopSlot.describe(piece, false).split("\n")
	_name.text = lines[0] if not lines.is_empty() else ""
	_name.add_theme_color_override("font_color", color.lightened(0.25))
	for child: Node in _body.get_children():
		child.queue_free()
	var rest: Array[String] = []
	for i in range(1, lines.size()):
		rest.append(lines[i])
	_add_text("\n".join(rest), TEXT)
	_add_section(Language.translate("Wert"))
	var price: int = ShopGoods.sell_price(piece)
	var count: int = maxi(1, int(piece.get("count", 1)))
	if price <= 0:
		_add_text(Language.translate("Egon kauft das nicht."), DIM)
	elif count > 1 and MetaState.is_loot(piece):
		var each: int = ShopGoods.sell_price({"id": String(piece.get("id", "")), "count": 1})
		_add_text(Language.translate("Egon zahlt %d Gold (je Stück %d)") % [price, each], TEXT)
	else:
		_add_text(Language.translate("Egon zahlt %d Gold") % price, TEXT)
	if MetaState.is_loot(piece):
		_add_section(Language.translate("Wer lässt es fallen"))
		var sources: Array[String] = drop_sources(String(piece.get("id", "")))
		_add_text(", ".join(sources) if not sources.is_empty() else Language.translate("Kein Gegner lässt es fallen."), TEXT if not sources.is_empty() else DIM)
	_add_section(Language.translate("Tausch bei Egon"))
	var trades: Array[String] = trade_uses(String(piece.get("id", "")))
	_add_text("\n".join(trades) if not trades.is_empty() else Language.translate("Dafür tauscht Egon nichts."), TEXT if not trades.is_empty() else DIM)
	if bool(piece.get("locked", false)):
		_add_text(Language.translate("Gesperrt: wird nicht verkauft und beim Sortieren nicht bewegt."), Color(1.0, 0.85, 0.3))
	show()


func close() -> void:
	hide()


## "Ratte (100 %)" for every enemy that drops loot `id` ("???" for one never beaten).
static func drop_sources(id: String) -> Array[String]:
	var list: Array[String] = []
	var enemies: Dictionary = Content.get_file("loot").get("enemies", {})
	for enemy_id: String in enemies:
		for entry: Variant in (enemies[enemy_id] as Array):
			if entry is Dictionary and String((entry as Dictionary).get("id", "")) == id:
				var who: String = Language.translate(String(Content.enemy(enemy_id).get("name", enemy_id))) if Progress.has_met(enemy_id) else "???"
				list.append("%s (%d %%)" % [who, roundi(float((entry as Dictionary).get("chance", 0.0)) * 100.0)])
	return list


## "3 × → Kupfer-Rucksack" for every trade of data/trades.json that wants loot `id`.
static func trade_uses(id: String) -> Array[String]:
	var list: Array[String] = []
	for offer: Dictionary in Trades.all():
		var give: Dictionary = offer.get("give", {})
		if not give.has(id):
			continue
		var reward: String = ""
		var piece: Dictionary = Trades.piece_of(offer)
		if not piece.is_empty():
			reward = ShopSlot.describe(piece, false).split("\n")[0]
		elif Trades.stash_rows(offer) > 0:
			reward = Language.translate("Lager: %d Reihen mehr") % Trades.stash_rows(offer)
		elif Trades.stash_columns(offer) > 0:
			reward = Language.translate("Lager: %d Spalten mehr") % Trades.stash_columns(offer)
		if reward.is_empty():
			continue
		list.append("%d × → %s" % [int(give[id]), reward])
	return list


func _add_section(text: String) -> void:
	var label := _label(text, 11, SECTION)
	_body.add_child(label)


func _add_text(text: String, color: Color) -> void:
	if text.strip_edges().is_empty():
		return
	var label := _label(text, 9, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(SIZE.x - 30, 0)
	label.add_theme_constant_override("line_spacing", -3)
	_body.add_child(label)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed:
		accept_event()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

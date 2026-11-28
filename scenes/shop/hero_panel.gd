class_name HeroPanel
extends PanelContainer
## Left in Egon's shop: the hero with his equipment, like the hero view in Smithy (template
## assets/_reference/vorlagen/helden_ansicht.png): a silhouette (ui/doll.png) and one ShopSlot per
## place of data/gear.json "slots" (at = centre of the place). An empty place shows a faint hint
## picture. Below the figure a row of relic places (MetaState.relic_slot_names: 1, more with the
## skill Relikt-Platz). The potion place (MetaState.potion_slot_names) sits in the free corner
## left of the feet, with a small "Trank" above it; it shows once Egon showed the potions
## (MetaState.potions_unlocked). A click on a place sends slot_clicked (the shop takes it off).
## Built in code.

signal slot_clicked(slot: String)

## Drag and drop (set by the shop): (slot) -> Variant drag data of what is worn there;
## (slot, data) -> int 0 = not taken, 1 = goes on here, 2 = not here; (slot, data) drop.
var drag_for: Callable = Callable()
var judge_for: Callable = Callable()
var drop_for: Callable = Callable()

const DOLL: Texture2D = preload("res://assets/sprites/ui/doll.png")
const DOLL_OFFSET := Vector2(14, 8)
const AREA_SIZE := Vector2(124, 146)
const HINT_PATH: String = "res://assets/sprites/ui/slot_hints/equip_%s.png"
const RELIC_HINT: String = "necklace"
## Top left of the potion corner (label + places) inside the figure area; a second potion place
## (skill Trankgürtel) sits in the right corner, mirrored.
const POTION_AT := Vector2(3, 97)
const POTION_RIGHT_AT := Vector2(87, 97)

var _slots: Dictionary = {}
var _relic_row: HBoxContainer
var _potion_row: VBoxContainer
var _potion_area: Control


func _ready() -> void:
	theme_type_variation = &"HudPanel"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var title := Label.new()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = Language.translate("Ausrüstung")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(1, 0.86, 0.55))
	column.add_child(title)
	var area := Control.new()
	area.custom_minimum_size = AREA_SIZE
	column.add_child(area)
	var doll := TextureRect.new()
	doll.texture = DOLL
	doll.position = DOLL_OFFSET
	doll.size = DOLL.get_size()
	doll.modulate = Color(1, 1, 1, 0.55)
	doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(doll)
	for slot: String in Content.gear_slots():
		var data: Dictionary = Content.gear_slots()[slot]
		var place := ShopSlot.new()
		place.name = "Slot_" + slot
		var hint_path: String = HINT_PATH % String(data.get("hint", ""))
		place.hint = load(hint_path) as Texture2D if ResourceLoader.exists(hint_path) else null
		place.hint_name = Language.translate(String(data.get("name", slot)))
		var at: Array = data.get("at", [0, 0])
		place.position = (Vector2(float(at[0]), float(at[1])) - ShopSlot.SIZE / 2.0).round()
		place.clicked.connect(slot_clicked.emit.bind(slot))
		_wire(place, slot)
		area.add_child(place)
		_slots[slot] = place
	var relic_title := Label.new()
	relic_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	relic_title.text = Language.translate("Relikte")
	relic_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	relic_title.add_theme_font_size_override("font_size", 10)
	relic_title.add_theme_color_override("font_color", Color(1, 0.86, 0.55))
	column.add_child(relic_title)
	_relic_row = HBoxContainer.new()
	_relic_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_relic_row.add_theme_constant_override("separation", 4)
	column.add_child(_relic_row)
	_potion_row = VBoxContainer.new()
	_potion_row.name = "PotionRow"
	_potion_row.position = POTION_AT
	_potion_row.add_theme_constant_override("separation", 0)
	area.add_child(_potion_row)
	var potion_title := Label.new()
	potion_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	potion_title.text = Language.translate("Trank")
	potion_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	potion_title.add_theme_font_size_override("font_size", 9)
	potion_title.add_theme_color_override("font_color", Color(1, 0.86, 0.55))
	_potion_row.add_child(potion_title)
	_potion_area = area
	refresh()


## Shows what MetaState says the hero wears.
func refresh() -> void:
	_build_relic_places()
	_build_potion_places()
	_potion_row.visible = MetaState.potions_unlocked()
	var right: Control = _potion_area.get_node_or_null("PotionRowRight") as Control
	if right:
		right.visible = _potion_row.visible
	var worn: Dictionary = MetaState.equipment()
	for slot: String in _slots:
		(_slots[slot] as ShopSlot).show_entry(worn.get(slot, {}))


## Drag from the place and drop onto it, through the shop's callables.
func _wire(place: ShopSlot, slot: String) -> void:
	place.set_drag_forwarding(
		func(_at: Vector2) -> Variant:
			return drag_for.call(place, slot) if drag_for.is_valid() else null,
		func(_at: Vector2, data: Variant) -> bool:
			var verdict: int = int(judge_for.call(slot, data)) if judge_for.is_valid() else 0
			place.set_drop_hint(verdict)
			return verdict != 0,
		func(_at: Vector2, data: Variant) -> void:
			place.set_drop_hint(0)
			if drop_for.is_valid():
				drop_for.call(slot, data))


func get_slot(slot: String) -> ShopSlot:
	return _slots.get(slot)


## The potion corner (Egon points at it in his potion show).
func get_potion_row() -> Control:
	return _potion_row


## One place per relic place the player has (more after the skill); kept when the number is the same.
## The potion places (MetaState.potion_slot_names: 1, 2 with the skill Trankgürtel), built again
## when their number changed; the first left of the feet, the second right of them.
func _build_potion_places() -> void:
	var names: Array[String] = MetaState.potion_slot_names()
	var count: int = 0
	for slot: String in _slots.keys():
		if slot.begins_with("potion_"):
			count += 1
	if count == names.size():
		return
	for slot: String in _slots.keys():
		if slot.begins_with("potion_"):
			(_slots[slot] as Node).queue_free()
			_slots.erase(slot)
	var old_right: Node = _potion_area.get_node_or_null("PotionRowRight")
	if old_right:
		_potion_area.remove_child(old_right)
		old_right.queue_free()
	var potion_hint: String = String(Content.potions().get("hint", ""))
	for i in names.size():
		var slot: String = names[i]
		var line: VBoxContainer = _potion_row
		if i > 0:
			# The second place: in the right corner beside the feet, with its own small title.
			line = VBoxContainer.new()
			line.name = "PotionRowRight"
			line.position = POTION_RIGHT_AT
			line.add_theme_constant_override("separation", 0)
			_potion_area.add_child(line)
			var title := Label.new()
			title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			title.text = Language.translate("Trank")
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			title.add_theme_font_size_override("font_size", 9)
			title.add_theme_color_override("font_color", Color(1, 0.86, 0.55))
			line.add_child(title)
		var place := ShopSlot.new()
		place.name = "Slot_" + slot
		place.hint = load(potion_hint) as Texture2D if ResourceLoader.exists(potion_hint) else null
		place.hint_name = Language.translate("Trank-Platz: im Dungeon mit %s trinken") % Controls.key_name(Controls.get_key(Controls.POTION))
		place.clicked.connect(slot_clicked.emit.bind(slot))
		_wire(place, slot)
		line.add_child(place)
		_slots[slot] = place


func _build_relic_places() -> void:
	var names: Array[String] = MetaState.relic_slot_names()
	var count: int = 0
	for slot: String in _slots.keys():
		if slot.begins_with("relic_"):
			count += 1
	if count == names.size():
		return
	for slot: String in _slots.keys():
		if slot.begins_with("relic_"):
			(_slots[slot] as Node).queue_free()
			_slots.erase(slot)
	var hint_path: String = HINT_PATH % RELIC_HINT
	for slot: String in names:
		var place := ShopSlot.new()
		place.name = "Slot_" + slot
		place.hint = load(hint_path) as Texture2D if ResourceLoader.exists(hint_path) else null
		place.hint_name = Language.translate("Relikt")
		place.clicked.connect(slot_clicked.emit.bind(slot))
		_wire(place, slot)
		_relic_row.add_child(place)
		_slots[slot] = place

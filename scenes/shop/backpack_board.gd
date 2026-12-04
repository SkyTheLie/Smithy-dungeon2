class_name BackpackBoard
extends Control
## The bag of the next run in Egon's shop (tab Inventar): the area where backpacks may lie
## (BagLayout.board_rect, faint), the bag itself (brown, fixed) and the attached backpacks (their
## colour and picture). Drag a backpack from the stash onto it to attach it
## (MetaState.attach_backpack), drag an attached one to move it (place_backpack) or back into
## the stash (the shop: detach_backpack). R or the right mouse button while dragging turns it;
## the cells it would cover show green (allowed) or red.
## The loot brought home lies on it too (MetaState.bag_places, not the safe place: that is its own
## board in the shop): drag it to move it (move_in_bag), into the stash (the shop) or from the
## stash into the bag (stash_to_bag), also gear, relics and potions (carried along, lost on death
## unless in the safe place). A backpack with loot on it does not move; taken off into the
## stash, the loot on it goes into it (MetaState.detach_backpack). The same kind of backpack may
## hang there twice: attached ones are known by their own name (BagLayout.key_of).
## A right click on a piece of loot sends sell_clicked (the shop: Egon buys it).

signal changed
## Strg + right click on a piece of the bag: quick sell.
signal sell_clicked(index: int)
## Right click on a piece of the bag (the shop opens its menu).
signal menu_clicked(index: int)
## Strg + left click on a piece of the bag (index in MetaState.bag_places): quick into the stash.
signal quick_clicked(index: int)
## Left click (no drag) on a piece of the bag (the shop opens a container, e.g. the key pouch).
signal clicked(index: int)

const AREA_DOT := Color(1.0, 0.9, 0.7, 0.12)
const OK_COLOR := Color(0.3, 0.9, 0.35, 0.45)
const BAD_COLOR := Color(1.0, 0.25, 0.2, 0.45)
## The picture of an attached backpack is faint: its cells and the loot on them stay clear.
const ICON_ALPHA: float = 0.3

var cell_px: float = 16.0
var _area: Rect2i
var _drop_hint: Dictionary = {}
var _icons: Dictionary = {}
## The bag at home (MetaState.bag_places) and the pictures of its loot, read in refresh.
var _places: Array[Dictionary] = []
var _loot_icons: Array[Texture2D] = []
## The piece the left mouse button went down on (-1 = none) and whether a drag started since.
var _press: int = -1
var _dragging: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void:
		_drop_hint = {}
		queue_redraw())
	refresh()


func refresh() -> void:
	_area = BagLayout.board_rect()
	custom_minimum_size = Vector2(_area.size) * cell_px
	# Load every picture now: a texture loaded while drawing shows white.
	for id: String in BagLayout.backpacks():
		icon_of(id)
	_places = MetaState.bag_places()
	_loot_icons.clear()
	for place: Dictionary in _places:
		_loot_icons.append(ShopSlot.icon_of_piece(place))
	queue_redraw()


## Index of the bag place on `cell` (-1 = none; the safe place is not on this board).
func place_at(cell: Vector2i) -> int:
	for i in _places.size():
		if Bag.cells_of_place(_places[i]).has(cell):
			return i
	return -1


## A drag of something the bag can hold, from the bag, the stash, an open container or the money
## box (gold): loot, gear, a relic, a potion (its id; "" = something else, e.g. a backpack).
static func dragged_loot(data: Variant) -> String:
	if not data is Dictionary:
		return ""
	var drag: Dictionary = data
	var piece: Dictionary = drag.get("piece", {})
	if String(drag.get("from", "")) in ["bag", "box"]:
		return String(piece.get("id", ""))
	if String(drag.get("from", "")) in ["stash", "container"] and not ShopGoods.is_backpack(piece):
		return String(piece.get("id", ""))
	return ""


## true if the loot drag would go onto `cell` (bag coordinates).
static func loot_allowed(drag: Dictionary, cell: Vector2i) -> bool:
	if String(drag.get("from", "")) == "box":
		# With Shift only part of it may come: one gold must fit.
		return MetaState.box_fits_bag(1 if StackSplit.wants(drag) else StackSplit.count_of(drag), cell, bool(drag["rot"]))
	if String(drag.get("from", "")) == "bag":
		# Tried on a copy of the bag: also green onto a stack of the same loot (Bag.move_to stacks).
		return MetaState.bag_model().move_to(int(drag["index"]), cell, bool(drag["rot"]))
	if String(drag.get("from", "")) == "container":
		return StashContainers.container_fits_bag(int(drag.get("uid", 0)), int(drag["index"]), cell, bool(drag["rot"]))
	return MetaState.stash_fits_bag(int(drag["index"]), cell, bool(drag["rot"]))


## Shift on a stack: asks how many first (StackSplit), then drop_loot with only that many and
## `finished(done)`. false = no splitting, the caller drops as usual.
static func ask_split(host: Node, drag: Dictionary, cell: Vector2i, finished: Callable) -> bool:
	return StackSplit.ask_home(host, drag, func(amount: int) -> bool: return drop_loot(drag, cell, amount), finished)


## Moves / puts the loot of the drag onto `cell`; gold from the money box: `amount` of it (-1 =
## what the drag carries). false = nothing changed.
static func drop_loot(drag: Dictionary, cell: Vector2i, amount: int = -1) -> bool:
	if String(drag.get("from", "")) == "box":
		return MetaState.box_to_bag(StackSplit.count_of(drag) if amount < 0 else amount, cell, bool(drag["rot"]))
	if String(drag.get("from", "")) == "bag":
		return MetaState.move_in_bag(int(drag["index"]), cell, bool(drag["rot"]))
	if String(drag.get("from", "")) == "container":
		return StashContainers.container_to_bag(int(drag.get("uid", 0)), int(drag["index"]), cell, bool(drag["rot"]))
	return MetaState.stash_to_bag(int(drag["index"]), cell, bool(drag["rot"]))


func cell_at(at: Vector2) -> Vector2i:
	return _area.position + Vector2i(floori(at.x / cell_px), floori(at.y / cell_px))


func _rect_of(cell: Vector2i, cells: Vector2i) -> Rect2:
	return Rect2(Vector2(cell - _area.position) * cell_px, Vector2(cells) * cell_px)


## Where `cells` cells from `cell` (bag coordinates) lie on screen (global), e.g. for a backpack
## Egon drags there.
func global_rect_of(cell: Vector2i, cells: Vector2i) -> Rect2:
	var local: Rect2 = _rect_of(cell, cells)
	var xform: Transform2D = get_global_transform()
	return Rect2(xform * local.position, local.size * xform.get_scale())


static func color_of(id: String) -> Color:
	var rgb: Array = BagLayout.backpack(id).get("color", [0.5, 0.4, 0.3])
	return Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))


func icon_of(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = String(BagLayout.backpack(id).get("icon", ""))
		_icons[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _icons[id]


func _draw() -> void:
	for y in _area.size.y:
		for x in _area.size.x:
			draw_rect(Rect2(Vector2(x, y) * cell_px + Vector2(cell_px, cell_px) / 2.0 - Vector2.ONE, Vector2(2, 2)), AREA_DOT)
	draw_rect(Rect2(Vector2.ZERO, size), Color(AREA_DOT, 0.3), false, 1.0)
	for cell: Vector2i in BagLayout.base_cells():
		UiStyle.draw_cell(self, UiStyle.slot(), _rect_of(cell, Vector2i.ONE))
	var font: Font = get_theme_default_font()
	if font:
		var bag_rect: Rect2 = _rect_of(Vector2i.ZERO, Vector2i.ONE)
		for cell: Vector2i in BagLayout.base_cells():
			bag_rect = bag_rect.merge(_rect_of(cell, Vector2i.ONE))
		var text: String = Language.translate("Inventar")
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, bag_rect.get_center() + Vector2(-width / 2.0, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 0.86, 0.55, 0.8))
	for entry: Variant in MetaState.backpacks():
		var placement: Dictionary = entry
		var id: String = String(placement["id"])
		var color: Color = color_of(id)
		for cell: Vector2i in BagLayout.cells_of(placement):
			var rect: Rect2 = _rect_of(cell, Vector2i.ONE)
			UiStyle.draw_cell(self, UiStyle.slot(), rect)
			draw_rect(rect.grow(-2.0), Color(color.darkened(0.2), 0.35))
		var span: Vector2i = BagLayout.turned(BagLayout.backpack_size(id), bool(placement["rot"]))
		var whole: Rect2 = _rect_of(Vector2i(int(placement["x"]), int(placement["y"])), span)
		draw_rect(whole.grow(-1.0), color.lightened(0.2), false, 2.0)
		var texture: Texture2D = icon_of(id)
		if texture:
			var side: float = minf(minf(whole.size.x, whole.size.y) * 0.8, 40.0)
			draw_texture_rect(texture, Rect2(whole.get_center() - Vector2(side, side) / 2.0, Vector2(side, side)), false, Color(1, 1, 1, ICON_ALPHA))
	for i in _places.size():
		var place: Dictionary = _places[i]
		var at := Vector2i(int(place["x"]), int(place["y"]))
		if at.x >= Bag.SAFE_ORIGIN.x:
			continue
		var rect: Rect2 = _rect_of(at, Bag.footprint(place)).grow(-1.0)
		var color: Color = Rarity.color(ShopSlot.rarity_of(place))
		UiStyle.draw_piece(self, rect, color, false)
		BagBoard.draw_icon(self, _loot_icons[i], rect.grow(-0.5), bool(place.get("rot", false)))
	if not _drop_hint.is_empty():
		draw_rect(_rect_of(_drop_hint["cell"], _drop_hint["span"]), _drop_hint["color"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_dragging = true
	elif what == NOTIFICATION_DRAG_END:
		_drop_hint = {}
		_press = -1
		queue_redraw()


## The own name (BagLayout.key_of) of the attached backpack lying on `cell` ("" = none).
func backpack_at(cell: Vector2i) -> String:
	for entry: Variant in MetaState.backpacks():
		if BagLayout.cells_of(entry).has(cell):
			return BagLayout.key_of(entry)
	return ""


## Drag data for the attached backpack named `key` (kind `id`): turned `rot`, grabbed at cell
## `grab` of it. Sets the preview on `source`.
func make_drag(source: Control, key: String, id: String, rot: bool, grab: Vector2i) -> Dictionary:
	var preview := BagBoard.DragPreview.new()
	preview.setup_box(icon_of(id), BagLayout.backpack_size(id), rot, grab, cell_px, color_of(id))
	var holder := Control.new()
	holder.add_child(preview)
	BagBoard.show_drag_preview(source, holder)
	AudioManager.play_sound("pickup", 1.2)
	return {"backpack": key, "backpack_id": id, "rot": rot, "grab": grab, "size": BagLayout.backpack_size(id), "preview": preview}


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	# Strg + left click on loot: quick into the stash (the shop does it).
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and button.ctrl_pressed:
		var quick: int = place_at(cell_at(button.position))
		if quick >= 0:
			accept_event()
			quick_clicked.emit(quick)
		return
	# A plain left click (pressed and let go on the same piece, no drag): clicked.
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_press = place_at(cell_at(button.position))
			_dragging = false
		elif not _dragging and _press >= 0 and _press == place_at(cell_at(button.position)):
			accept_event()
			clicked.emit(_press)
			_press = -1
		return
	if button and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT and not get_viewport().gui_is_dragging():
		var index: int = place_at(cell_at(button.position))
		if index >= 0:
			accept_event()
			if button.ctrl_pressed:
				sell_clicked.emit(index)
			else:
				menu_clicked.emit(index)


func _get_drag_data(at: Vector2) -> Variant:
	var cell: Vector2i = cell_at(at)
	# Loot first (it lies on top of the backpacks).
	var index: int = place_at(cell)
	if index >= 0:
		var place: Dictionary = _places[index]
		return ItemBoard.make_drag(self, "bag", index, place, bool(place.get("rot", false)), cell - Vector2i(int(place["x"]), int(place["y"])), cell_px)
	var key: String = backpack_at(cell)
	if key.is_empty():
		return null
	for entry: Variant in MetaState.backpacks():
		var placement: Dictionary = entry
		if BagLayout.key_of(placement) == key:
			return make_drag(self, key, String(placement["id"]), bool(placement["rot"]), cell - Vector2i(int(placement["x"]), int(placement["y"])))
	return null


## The backpack kind (backpacks.json id) of a drag: an attached one ("backpack" = its own name,
## "backpack_id" = its kind) or one from the stash ("" = neither).
static func dragged_backpack(data: Variant) -> String:
	if not data is Dictionary:
		return ""
	var drag: Dictionary = data
	if drag.has("backpack"):
		return String(drag.get("backpack_id", drag["backpack"]))
	if String(drag.get("from", "")) == "stash" and ShopGoods.is_backpack(drag.get("piece", {})):
		return String((drag["piece"] as Dictionary)["id"])
	return ""


## true if the drag would attach / move its backpack with its top left on `cell`.
static func allowed(drag: Dictionary, cell: Vector2i) -> bool:
	var id: String = dragged_backpack(drag)
	var placed: Array = MetaState.backpacks()
	if drag.has("backpack"):
		return BagLayout.is_valid(BagLayout.with_moved(placed, String(drag["backpack"]), cell, bool(drag["rot"])))
	# A new one from the stash: only below the limit (MetaState.backpack_limit).
	if not MetaState.can_attach_backpack():
		return false
	var next: Array = placed.duplicate()
	next.append({"id": id, "key": BagLayout.new_key(placed, id), "x": cell.x, "y": cell.y, "rot": bool(drag["rot"])})
	return BagLayout.is_valid(next)


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	var loot: String = dragged_loot(data)
	# What the bag takes: the dragged picture as big as the cells here (stash cells are bigger).
	if not loot.is_empty() or not dragged_backpack(data).is_empty():
		BagBoard.fit_preview(data, cell_px)
	if not loot.is_empty():
		var loot_drag: Dictionary = data
		var at_cell: Vector2i = cell_at(at) - (loot_drag["grab"] as Vector2i)
		_drop_hint = {"cell": at_cell, "span": BagLayout.turned(Bag.size_of(loot_drag.get("piece", {"id": loot})), bool(loot_drag["rot"])),
				"color": OK_COLOR if loot_allowed(loot_drag, at_cell) else BAD_COLOR}
		queue_redraw()
		return true
	var id: String = dragged_backpack(data)
	if id.is_empty():
		return false
	var drag: Dictionary = data
	var cell: Vector2i = cell_at(at) - (drag["grab"] as Vector2i)
	var ok: bool = allowed(drag, cell)
	_drop_hint = {"cell": cell, "span": BagLayout.turned(BagLayout.backpack_size(id), bool(drag["rot"])), "color": OK_COLOR if ok else BAD_COLOR}
	queue_redraw()
	return true


func _drop_data(at: Vector2, data: Variant) -> void:
	var drag: Dictionary = data
	var cell: Vector2i = cell_at(at) - (drag["grab"] as Vector2i)
	_drop_hint = {}
	var done: bool = false
	if not dragged_loot(drag).is_empty() and ask_split(self, drag, cell, func(split_done: bool) -> void:
			AudioManager.play_sound("pickup" if split_done else "denied", 1.2)
			if is_instance_valid(self):
				queue_redraw()
				changed.emit()):
		queue_redraw()
		return
	if not dragged_loot(drag).is_empty():
		done = drop_loot(drag, cell)
	elif drag.has("backpack"):
		done = MetaState.place_backpack(String(drag["backpack"]), cell, bool(drag["rot"]))
	else:
		done = MetaState.attach_backpack(int(drag["index"]), cell, bool(drag["rot"]))
	# Loot only gets the quiet put-down sound; attaching a backpack the little tune.
	if not done:
		AudioManager.play_sound("denied")
	elif dragged_loot(drag).is_empty():
		AudioManager.play_sound("unlock", 1.2)
	else:
		AudioManager.play_sound("pickup", 1.2)
	queue_redraw()
	changed.emit()

class_name ContainerWindow
extends PanelContainer
## An open container (data/containers.json, StashContainers) of the stash or of the inventory /
## safe place at home (a portable one like the key pouch): its name, how many cells are used and
## its grid, built like the stash (ItemBoard): every piece covers its cells.
## Drag a piece of the stash or of the inventory onto the grid = put it in there (R / right mouse
## button turns it);
## drag inside = move it (the same loot stacks); drag it into the stash = take one piece out (the
## stash calls StashContainers.container_take) or into the inventory / safe place (BackpackBoard:
## container_to_bag, also onto a stack); Strg+click = one piece back into the stash. X
## closes it. Each open container has its own window (several at once); drag the title bar to
## move it, a click brings it to the front. Built in code, the shop places it and calls show_box /
## refresh after every change. Rules live in StashContainers / ShopGoods; this only shows them.
## In the dungeon (BagWindow) it shows a container of the run's bag (show_in_run): its pieces can
## be dragged out into the bag (BagBoard, Bag.take_from_box), nothing goes in.

## Something was put in, moved or taken out (the shop shows everything new).
signal changed
## X or the container is gone: the shop forgets this window.
signal closed
## Clicked: the shop draws it over the other windows.
signal raised

const CELL: float = 20.0

## The container shown (its uid at home), 0 = none.
var uid: int = 0
## A container of the run's bag (the dungeon): only dragging out, refresh does not read the save.
var in_run: bool = false

var _title: Label
var _board: ItemBoard
var _head: HBoxContainer
## The title bar is held: the window follows the mouse.
var _dragging: bool = false


func _init() -> void:
	name = "ContainerWindow"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiStyle.panel())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	var head := HBoxContainer.new()
	head.name = "TitleBar"
	# Clicks on the title fall through to the window (_gui_input), which moves it.
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_head = head
	head.add_theme_constant_override("separation", 6)
	column.add_child(head)
	_title = Label.new()
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.add_theme_font_size_override("font_size", 11)
	_title.add_theme_color_override("font_color", UiStyle.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var close := Button.new()
	close.name = "Close"
	close.text = "X"
	close.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 11)
	close.pressed.connect(close_box)
	head.add_child(close)
	_board = ItemBoard.new()
	_board.name = "ContainerBoard"
	_board.cell_px = CELL
	_board.drag_from = "container"
	_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_board.accepts = func(data: Dictionary) -> bool: return not in_run and String(data.get("from", "")) in ["stash", "bag", "container"]
	_board.judge = judge
	_board.dropped.connect(drop)
	_board.quick_clicked.connect(_take_out)
	column.add_child(_board)
	hide()


## Opens container `new_uid` (its uid at home: in the stash or in the bag).
func show_box(new_uid: int) -> void:
	uid = new_uid
	in_run = false
	show()
	refresh()


## Shows container `box` (a piece of the run's bag in the dungeon): its pieces can be dragged out
## (the drag carries "uid" and "in_run"), nothing in.
func show_in_run(box: Dictionary) -> void:
	uid = int(box.get("uid", 0))
	in_run = true
	show()
	_show_contents(box)


func close_box() -> void:
	uid = 0
	_dragging = false
	hide()
	closed.emit()


## Moves the window by `delta`, always whole inside `area` (the shop's screen).
func move_by(delta: Vector2, area: Rect2) -> void:
	position = keep_inside(position + delta, area)


## `at` moved so the whole window lies inside `area`.
func keep_inside(at: Vector2, area: Rect2) -> Vector2:
	at.x = clampf(at.x, area.position.x, maxf(area.position.x, area.end.x - size.x))
	at.y = clampf(at.y, area.position.y, maxf(area.position.y, area.end.y - size.y))
	return at


## Left mouse on the window: to the front; on the title bar: hold to move it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			raised.emit()
			_dragging = button.position.y <= _head.position.y + _head.size.y + 2.0
		else:
			_dragging = false
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		var parent := get_parent() as Control
		var area := Rect2(Vector2.ZERO, parent.size if parent != null else get_viewport_rect().size)
		move_by(motion.relative, area)
		accept_event()


func get_board() -> ItemBoard:
	return _board


## Shows the container new; closes when it is gone (sold, …). In the run the caller shows it
## again (show_in_run).
func refresh() -> void:
	if in_run:
		return
	var box: Dictionary = StashContainers.box_of(uid)
	if uid <= 0 or box.is_empty():
		close_box()
		return
	_show_contents(box)


func _show_contents(box: Dictionary) -> void:
	var id: String = String(box.get("id", ""))
	var items: Array[Dictionary] = StashContainers.items_of(box)
	_title.text = "%s  %d/%d" % [Language.translate(String(ShopGoods.container_data(id).get("name", id))), ShopGoods.cells_used(items), ShopGoods.container_slots(id)]
	_board.drag_extra = {"uid": uid, "in_run": true} if in_run else {"uid": uid}
	_board.show_pieces(items, ShopGoods.container_grid(id))
	reset_size()


## A piece over the grid: 1 (green) if it goes there, 0 (red) if not.
func judge(data: Dictionary, cell: Vector2i, rot: bool) -> int:
	if in_run:
		return 0
	var index: int = int(data.get("index", -1))
	match String(data.get("from", "")):
		"stash":
			return 1 if StashContainers.container_fits(uid, index, cell, rot) else 0
		"bag":
			return 1 if StashContainers.container_fits_from_bag(uid, index, cell, rot) else 0
		"container":
			if int(data.get("uid", 0)) != uid:
				return 0
			var items: Array[Dictionary] = StashContainers.container_items(uid)
			if index < 0 or index >= items.size():
				return 0
			var under: int = ItemGrid.index_at(items, cell)
			if under >= 0 and under != index and String(items[under].get("id", "")) == String(items[index].get("id", "")):
				return 1
			return 1 if ItemGrid.fits(items, StashContainers.container_grid(uid), items[index], cell, rot, [index]) else 0
	return 0


## Dropped on the grid: from the stash or the inventory = put in there, from inside = move. With Shift on a stack
## it asks how many first (StackSplit).
func drop(data: Dictionary, cell: Vector2i, rot: bool) -> void:
	if StackSplit.ask_home(self, data, func(_amount: int) -> bool: return _move_in(data, cell, rot), _dropped):
		return
	_dropped(_move_in(data, cell, rot))


func _move_in(data: Dictionary, cell: Vector2i, rot: bool) -> bool:
	var index: int = int(data.get("index", -1))
	if String(data.get("from", "")) == "stash":
		return StashContainers.container_put(uid, index, cell, rot)
	if String(data.get("from", "")) == "bag":
		return StashContainers.container_put_from_bag(uid, index, cell, rot)
	if String(data.get("from", "")) == "container" and int(data.get("uid", 0)) == uid:
		return StashContainers.container_move(uid, index, cell, rot)
	return false


func _dropped(done: bool) -> void:
	AudioManager.play_sound("pickup" if done else "denied", 1.2)
	if is_instance_valid(self):
		changed.emit()


## Strg+click on a piece: one of it back into the stash, wherever there is room.
func _take_out(index: int) -> void:
	if in_run:
		return
	var done: bool = StashContainers.container_take(uid, index)
	AudioManager.play_sound("pickup" if done else "denied", 0.9)
	changed.emit()

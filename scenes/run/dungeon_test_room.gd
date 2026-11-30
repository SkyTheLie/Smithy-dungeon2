class_name DungeonTestRoom
extends RefCounted
## The test room (P, only in debug builds), split off from Dungeon so that file stays readable: a
## closed room far away from the floor (Dungeon.TEST_CELL) with a page of items on pedestals, a red
## pedestal that drops all items again and a blue one for the next page. Dungeon builds it on the
## first P (Dungeon.toggle_test_room) and moves the player in and out.

## 8 columns x 3 rows = one page of items; "Nächste Seite" shows the next ones.
const COLUMNS: int = 8
const ROWS: int = 3
const SPACING := Vector2(1.6, 2.0)
const FIRST_ROW: float = -4.0

var dungeon: Dungeon
## The room (null until it is built).
var room: DungeonRoom = null
## The item pedestals of a page (COLUMNS * ROWS), then the red and the blue one.
var pedestals: Array[Pedestal] = []
var _ids: Array[String] = []
var _page: int = 0


func _init(the_dungeon: Dungeon) -> void:
	dungeon = the_dungeon


func build() -> DungeonRoom:
	room = DungeonRoom.new()
	room.cell = Dungeon.TEST_CELL
	room.type = "test"
	room.name = "TestRoom"
	room.position = RoomBuilder.cell_center(Dungeon.TEST_CELL)
	room.visited = true
	room.cleared = true
	dungeon.add_child(room)
	dungeon.rooms[Dungeon.TEST_CELL] = room
	var floor_data: Dictionary = dungeon.floor_data
	var light: Array = floor_data.get("light", [1.0, 0.75, 0.5])
	var no_doors: Dictionary[Vector2i, String] = {}
	RoomBuilder.build_shell(room, String(floor_data.get("floor_texture", "")), String(floor_data.get("wall_texture", "")),
			no_doors, Color(float(light[0]), float(light[1]), float(light[2])))
	_ids.assign(Content.items().keys())
	_ids.sort()
	for i in COLUMNS * ROWS:
		var column: int = i % COLUMNS
		var row: int = floori(float(i) / COLUMNS)
		var at := Vector3((column - (COLUMNS - 1) / 2.0) * SPACING.x, 0, FIRST_ROW + row * SPACING.y)
		_add_pedestal("", at)
	_show_page(0)
	var reset: Pedestal = _add_pedestal(Pedestal.RESET, Vector3(-6.0, 0, 4.0))
	reset.taken.connect(_on_reset)
	var next_page: Pedestal = _add_pedestal(Pedestal.PAGE, Vector3(6.0, 0, 4.0))
	next_page.taken.connect(_on_next_page)
	var label := Label3D.new()
	label.text = Language.translate("Testraum · P: Admin-Menü")
	var theme: Theme = ThemeDB.get_project_theme()
	if theme and theme.default_font:
		label.font = theme.default_font
	label.font_size = 48
	label.outline_size = 10
	label.pixel_size = 0.01
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.modulate = Color(1, 0.86, 0.55)
	label.rotation.x = -PI / 2.0
	label.position = Vector3(1.5, 0.02, 4.1)
	room.add_child(label)
	return room


func _add_pedestal(goods: String, at: Vector3) -> Pedestal:
	var pedestal := Pedestal.new()
	pedestal.setup("", goods, 0, dungeon.run, dungeon.player)
	room.add_child(pedestal)
	pedestal.position = at
	room.loot.append(pedestal)
	pedestals.append(pedestal)
	return pedestal


## The item pedestals (the first COLUMNS * ROWS) show page `page` of all items.
func _show_page(page: int) -> void:
	var per_page: int = COLUMNS * ROWS
	_page = page if page * per_page < _ids.size() else 0
	for i in per_page:
		var index: int = _page * per_page + i
		pedestals[i].show_item(_ids[index] if index < _ids.size() else "")


## Blue pedestal: the next page (after the last one the first again).
func _on_next_page(pedestal: Pedestal) -> void:
	_show_page(_page + 1)
	pedestal.refill()
	var pages: int = ceili(float(_ids.size()) / (COLUMNS * ROWS))
	dungeon.message.emit(Language.translate("Seite %d von %d") % [_page + 1, pages])


## Red pedestal: drop every item, all pedestals full again.
func _on_reset(_pedestal: Pedestal) -> void:
	dungeon.run.clear_items()
	for pedestal: Pedestal in pedestals:
		if pedestal.visible:
			pedestal.refill()
	dungeon.message.emit("Alle Items abgelegt")

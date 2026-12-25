class_name RoomPaths
extends RefCounted
## Ways around the rocks for walking enemies. As long as the straight line to the player is free,
## nothing changes (they come straight at the player). Only when a rock, chest or crate stands in
## between, a grid (AStarGrid2D, CELL metres) over the room finds the way around it, so enemies no
## longer get stuck behind rocks.
## The obstacles are read from the room (DungeonRoom rocks, breakables, chests); the grids are built
## only when needed and again when an obstacle came or went (_signature). One grid per body size.

const CELL: float = 0.5
## Extra distance kept to obstacles (metres), so bodies do not scrape along them.
const SLACK: float = 0.05
## How far (cells) to look for a free cell when someone stands right at a rock.
const FREE_SEARCH: int = 4

var dungeon: Dungeon

## Obstacles of the room now: x, z (world) and radius.
var _obstacles: Array[Vector3] = []
var _signature: int = 0
var _checked_frame: int = -1
## Body size in 1/10 metres -> grid.
var _grids: Dictionary[int, AStarGrid2D] = {}


func _init(the_dungeon: Dungeon) -> void:
	dungeon = the_dungeon


## Where a body with radius `body` should walk next to get from `from` to `to`, or Vector3.INF:
## the straight line is free (or there is no way), just go straight. `stop`: this close to `to`
## counts as there (both bodies together).
func next_point(from: Vector3, to: Vector3, body: float, stop: float) -> Vector3:
	_refresh()
	if _obstacles.is_empty():
		return Vector3.INF
	var start := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	var size: int = ceili((body + SLACK) * 10.0)
	var clearance: float = size / 10.0
	if is_free(start, goal.move_toward(start, minf(stop, start.distance_to(goal))), clearance):
		return Vector3.INF
	var grid: AStarGrid2D = _grid(size)
	var a: Vector2i = _free_cell(grid, start)
	var b: Vector2i = _free_cell(grid, goal)
	if a.x < 0 or b.x < 0 or a == b:
		return Vector3.INF
	var points: PackedVector2Array = grid.get_point_path(a, b, true)
	if points.is_empty():
		return Vector3.INF
	# The farthest point of the way that can be reached in a straight line (no zigzag).
	for i in range(points.size() - 1, 0, -1):
		if is_free(start, points[i], clearance):
			return Vector3(points[i].x, 0.0, points[i].y)
	var next: Vector2 = points[mini(1, points.size() - 1)]
	return Vector3(next.x, 0.0, next.y)


## true if a body that needs `clearance` metres can walk straight from `from` to `to` (x, z).
func is_free(from: Vector2, to: Vector2, clearance: float) -> bool:
	for obstacle: Vector3 in _obstacles:
		var middle := Vector2(obstacle.x, obstacle.y)
		var needed: float = obstacle.z + clearance
		if Geometry2D.get_closest_point_to_segment(middle, from, to).distance_to(middle) >= needed:
			continue
		# Already touching it: only walking further into it is blocked, sliding along or away is not.
		if from.distance_to(middle) < needed and (to - from).normalized().dot((middle - from).normalized()) < 0.15:
			continue
		return false
	return true


## Reads the obstacles again when something changed (at most once per physics frame).
func _refresh() -> void:
	var frame: int = Engine.get_physics_frames()
	if frame == _checked_frame:
		return
	_checked_frame = frame
	var room: DungeonRoom = dungeon.get_room(dungeon.current_cell)
	var ids: Array[int] = []
	var bodies: Array[Node3D] = []
	var radii: Array[float] = []
	if room:
		for rock: Rock in room.rocks:
			bodies.append(rock)
			radii.append(Rock.RADIUS)
		for prop: BreakableProp in room.breakables:
			bodies.append(prop)
			radii.append(prop.radius)
		for chest: Chest in room.chests:
			bodies.append(chest)
			radii.append(Chest.RADIUS)
	for body: Node3D in bodies:
		ids.append(body.get_instance_id())
	var signature: int = hash([dungeon.current_cell, dungeon.squeeze, ids])
	if signature == _signature:
		return
	_signature = signature
	_grids.clear()
	_obstacles.clear()
	for i in bodies.size():
		_obstacles.append(Vector3(bodies[i].global_position.x, bodies[i].global_position.z, radii[i]))


func _grid(size: int) -> AStarGrid2D:
	if _grids.has(size):
		return _grids[size]
	var clearance: float = size / 10.0
	var rect: Rect2 = dungeon.room_rect(clearance)
	var cells := Vector2i(maxi(1, floori(rect.size.x / CELL) + 1), maxi(1, floori(rect.size.y / CELL) + 1))
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, cells)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = rect.position
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in cells.y:
		for x in cells.x:
			var at: Vector2 = grid.get_point_position(Vector2i(x, y))
			for obstacle: Vector3 in _obstacles:
				if at.distance_to(Vector2(obstacle.x, obstacle.y)) < obstacle.z + clearance:
					grid.set_point_solid(Vector2i(x, y))
					break
	_grids[size] = grid
	return grid


## The free cell nearest to `at`; (-1, -1) if there is none close by.
func _free_cell(grid: AStarGrid2D, at: Vector2) -> Vector2i:
	var last: Vector2i = grid.region.size - Vector2i.ONE
	var here: Vector2i = Vector2i(((at - grid.offset) / CELL).round()).clamp(Vector2i.ZERO, last)
	if not grid.is_point_solid(here):
		return here
	var best := Vector2i(-1, -1)
	var best_distance: float = INF
	for y in range(maxi(0, here.y - FREE_SEARCH), mini(last.y, here.y + FREE_SEARCH) + 1):
		for x in range(maxi(0, here.x - FREE_SEARCH), mini(last.x, here.x + FREE_SEARCH) + 1):
			var cell := Vector2i(x, y)
			var distance: float = grid.get_point_position(cell).distance_to(at)
			if distance < best_distance and not grid.is_point_solid(cell):
				best = cell
				best_distance = distance
	return best

class_name WispLure
extends Node3D
## An Irrlicht in the moor (floors.json "wisps", theme "wisps": true): a green light floating in a
## room. Once the room is beaten and the player comes near, it flies off to the next spot, then the
## next … At the last spot it shows what it led to: a treasure or an ambush (Dungeon.wisp_reached).
## Built in code, no scene; moves in _process, so it stops while the game is paused.

const HOVER: float = 1.4
const BOB: float = 0.12

var dungeon: Dungeon
var room: DungeonRoom
## Spots (world positions on the floor) it flies to one after the other.
var spots: Array[Vector3] = []
## true = a treasure at the end, false = an ambush (rolled when the room is built).
var treasure: bool = true
var done: bool = false
var _rules: Dictionary = {}
var _next: int = 0
var _moving: bool = false
var _time: float = 0.0


func setup(the_dungeon: Dungeon, the_room: DungeonRoom, the_spots: Array[Vector3], is_treasure: bool, rules: Dictionary) -> void:
	dungeon = the_dungeon
	room = the_room
	spots = the_spots
	treasure = is_treasure
	_rules = rules


func _ready() -> void:
	name = "WispLure"
	var ball := Fx.billboard(Fx.ball_texture("heal"), 0.3)
	ball.position.y = HOVER
	add_child(ball)
	var halo := Fx.halo(Color(0.5, 1.0, 0.6, 0.5), 1.1)
	halo.position.y = HOVER
	add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 1.0, 0.6)
	light.light_energy = 0.8
	light.omni_range = 3.0
	light.position.y = HOVER
	add_child(light)


func _process(delta: float) -> void:
	_time += delta
	for child: Node in get_children():
		if child is Node3D:
			(child as Node3D).position.y = HOVER + sin(_time * 2.4) * BOB
	if done or dungeon == null or not room.cleared or dungeon.current_cell != room.cell:
		return
	if _moving:
		_fly(delta)
		return
	var near: float = float(_rules.get("lure_distance", 3.2))
	if _flat_distance(dungeon.player.global_position) > near:
		return
	if _next >= spots.size():
		done = true
		dungeon.wisp_reached(self)
		return
	_moving = true
	# A soft rising chime when it flies off (rules "voice", a SoundSynth voice).
	var voice: Dictionary = _rules.get("voice", {})
	if not voice.is_empty():
		AudioManager.play_stream_at(SoundSynth.make(voice, "lure"), global_position + Vector3(0, HOVER, 0), dungeon.effects, randf_range(0.95, 1.1), float(voice.get("volume", -12.0)))


func _fly(delta: float) -> void:
	var target: Vector3 = spots[_next]
	var step: float = float(_rules.get("speed", 2.2)) * delta
	var offset: Vector3 = (target - global_position) * Vector3(1, 0, 1)
	if offset.length() <= step:
		global_position = Vector3(target.x, global_position.y, target.z)
		_moving = false
		_next += 1
		return
	global_position += offset.normalized() * step


func _flat_distance(at: Vector3) -> float:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length()

extends SceneTree
## A bot that fights in the real game (without a window, faster than real time) and writes down how
## long every fight took and how much life it cost. It aims with a small error, turns at a human
## speed, keeps its distance, and dodges shots, marks on the floor and beams a moment after it saw
## them. It cannot die: the damage is only counted. Not a person: compare rooms, bosses and dungeons
## with each other, do not read the numbers as "a player loses exactly this much".
## <dungeon> "tiefe_glut", "tiefe_vulkan" …: the endless dungeon with the gear of that dungeon (its
## places up to that dungeon, one random danger per floor): depth_bot.sh.
## Start it with fight_bot.sh. Arguments: <dungeon> <"rooms" or "bosses"> <seed> [floor,floor…] [boss id]
## Prints lines "BOT;dungeon;floor;kind;name;enemies;seconds;half hearts;hits;life of the gear;damage;what hit".

## What is worn when a dungeon opens (like PLAYER_MODEL and ARMOUR_MODEL in balance.py):
## material, rarity, levels of the skill Kraft.
const GEAR: Dictionary = {
	"glut": ["copper", 1, 0], "moor": ["iron", 2, 3], "wiese": ["iron", 3, 3],
	"frost": ["silver", 2, 4], "vulkan": ["gold", 3, 5],
}
const PIECES: Dictionary = {"weapon": "staff", "gloves": "gloves", "helmet": "helmet", "chest": "chest", "legs": "legs", "boots": "boots"}
const DEPTH: String = "tiefe_"
const MAX_FIGHT: float = 90.0
const MAX_BOSS_FIGHT: float = 150.0
const ROOMS_PER_FLOOR: int = 4
const REACTION: float = 0.22
const TURN_SPEED: float = 7.0
const AIM_ERROR: float = 0.055
const PURSE: int = 1000000
## This much danger on the best way (_danger) and it dodges.
const DODGE_DANGER: float = 4.0

var content: Script
var dungeon: Node
var player: Node3D
var run_state: Object
var rng := RandomNumberGenerator.new()
var target: Node3D = null
var last_dir := Vector3.ZERO
var aim_off := Vector2.ZERO
var aim_wait: float = 0.0
var stuck: float = 0.0
var wander: float = 0.0
var wander_dir := Vector3.ZERO
## Seconds the bot has known a shot / mark / beam (instance id -> seconds).
var seen: Dictionary = {}
## BOT_DODGE=0: never dodges (to see how much the dodge is worth).
var dodges: bool = OS.get_environment("BOT_DODGE") != "0"
var hits: int = 0
## What hit (RunState.last_hit_cause, and how: a shot or a touch) -> how often.
var causes: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dungeon_id: String = args[0]
	content = load("res://scripts/core/content.gd")
	content.set("active_dungeon", "tiefe" if dungeon_id.begins_with(DEPTH) else dungeon_id)
	await process_frame
	var floors: Array = range(6)
	if args.size() > 3:
		floors = Array(args[3].split(",")).map(func(t: String) -> int: return int(t))
	for index: int in floors:
		if args[1] == "rooms":
			await _rooms(dungeon_id, index, int(args[2]))
		else:
			var bosses: Array = (content.call("floor_data", index) as Dictionary).get("bosses", [])
			if dungeon_id.begins_with(DEPTH):
				var plan: Dictionary = _depth_plan(dungeon_id, index, int(args[2]) + index * 100)
				bosses = ((content.call("floor_data", plan["index"], plan["from"]) as Dictionary)["bosses"] as Array).slice(0, 1)
			if args.size() > 4:
				bosses = [args[4]]
			for id: Variant in bosses:
				await _boss(dungeon_id, index, int(args[2]), String(id))
	quit()


## A run as it is on floor `index`: gear, Kraft, and per floor before one item of the item room and
## one of the boss (only those that keep the fireballs and need no drawing like the bow: the bot only
## holds the button).
func _open(dungeon_id: String, index: int, seed_value: int) -> void:
	if current_scene:
		current_scene.free()
	seed(seed_value)
	rng.seed = seed_value
	run_state = (load("res://scripts/systems/run_state.gd") as Script).new(seed_value)
	run_state.set("floor_index", index)
	if dungeon_id.begins_with(DEPTH):
		run_state.call("start_depth", _depth_plan(dungeon_id, index, seed_value), index + 1, 0)
		run_state.set("start_floor", 1)
	var model: Array = GEAR[dungeon_id.trim_prefix(DEPTH)]
	var worn: Dictionary = {}
	for slot: String in PIECES:
		worn[slot] = {"id": "%s_%s" % [model[0], PIECES[slot]], "rarity": model[1]}
	run_state.call("use_gear", worn)
	var kraft: float = float(content.call("get_file", "skills")["skills"]["kraft"]["effect"]["stats"]["damage"]) * int(model[2])
	(run_state.get("gear_sources") as Array).append({"stats": {"damage": kraft}})
	run_state.call("compute_stats")
	for i in index:
		for pool: String in ["item", "boss"]:
			for attempt in 12:
				var id: String = run_state.call("pick_item", pool, rng)
				if id.is_empty() or _changes_weapon(id):
					continue
				run_state.call("add_item", id)
				break
	root.get_node("Game").set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player")
	player.connect("hurt", _on_hurt)


## A floor of the endless dungeon: a place of the dungeons up to the one of the gear, one danger.
func _depth_plan(dungeon_id: String, index: int, seed_value: int) -> Dictionary:
	var own := RandomNumberGenerator.new()
	own.seed = hash([seed_value, "depth"])
	var from: String = GEAR.keys()[own.randi_range(0, GEAR.keys().find(dungeon_id.trim_prefix(DEPTH)))]
	var dangers: Array = ["schnell", "zaeh", "hart", "viele", "fallen"]
	return {"from": from, "index": own.randi_range(0, 5), "dangers": [] if index == 0 else [dangers[own.randi() % dangers.size()]], "reward": ""}


func _on_hurt() -> void:
	hits += 1
	var cause: String = String(run_state.get("last_hit_cause")).trim_prefix("enemy:")
	var touched: bool = (dungeon.call("get_enemies") as Array).any(func(enemy: Node3D) -> bool:
		return not enemy.call("untouchable") and _flat(enemy.global_position).distance_to(_flat(player.global_position)) < float(enemy.get("radius")) + 0.6)
	cause += "/nah" if touched else "/fern"
	causes[cause] = int(causes.get(cause, 0)) + 1


func _changes_weapon(id: String) -> bool:
	var trial: Object = (load("res://scripts/systems/run_state.gd") as Script).new(1)
	trial.call("add_item", id)
	var stats: Object = trial.get("stats")
	return stats.get("mode") != "fire" or stats.call("has", "charge")


func _rooms(dungeon_id: String, index: int, seed_value: int) -> void:
	await _open(dungeon_id, index, seed_value + index * 100)
	var done: int = 0
	var rooms: Dictionary = dungeon.get("rooms")
	for cell: Vector2i in rooms.keys():
		var room: Node3D = rooms[cell]
		if done >= ROOMS_PER_FLOOR or room.get("type") != "normal" or (room.get("spawn_list") as Array).is_empty() or room.get("mystery") != null:
			continue
		done += 1
		var count: int = (room.get("spawn_list") as Array).size()
		await _fight(cell, dungeon_id, index, "room", "+".join(room.get("spawn_list")), count)


func _boss(dungeon_id: String, index: int, seed_value: int, id: String) -> void:
	await _open(dungeon_id, index, seed_value + index * 100)
	dungeon.set("boss_id", id)
	await _fight((dungeon.get("layout") as Object).call("cell_of", "boss"), dungeon_id, index, "boss", id, 1)


func _fight(cell: Vector2i, dungeon_id: String, index: int, kind: String, label: String, count: int) -> void:
	var room: Node3D = (dungeon.get("rooms") as Dictionary)[cell]
	var life: int = int(run_state.get("health")) + int(run_state.get("shield"))
	player.global_position = room.global_position + Vector3(0, 0, 3.9)
	run_state.set("shield", PURSE)
	hits = 0
	causes.clear()
	target = null
	var longest: float = MAX_BOSS_FIGHT if kind == "boss" else MAX_FIGHT
	# Endless dungeon: only whether it still works matters, a hopeless fight ends sooner.
	if dungeon_id.begins_with(DEPTH):
		longest *= 0.5
	seen.clear()
	for i in 30:
		await physics_frame
		if dungeon.call("is_fighting"):
			break
	var time: float = 0.0
	while time < longest and dungeon.call("is_fighting"):
		_think(1.0 / 60.0)
		await physics_frame
		time += 1.0 / 60.0
	for action: StringName in [&"shoot", &"move_left", &"move_right", &"move_forward", &"move_back"]:
		Input.action_release(action)
	var lost: int = PURSE - int(run_state.get("shield"))
	run_state.set("shield", life - int(run_state.get("health")))
	var stats: Object = run_state.get("stats")
	print("BOT;%s;%d;%s;%s;%d;%.1f;%d;%d;%d;%.2f;%s" % [dungeon_id, index + 1, kind, label, count, time if time < longest else -1.0, lost, hits, life, float(stats.get("damage")), str(causes).replace(";", ",")])
	if dungeon.call("is_fighting"):
		dungeon.call("end_fight_now")


# --- the player ---------------------------------------------------------------------------

func _think(delta: float) -> void:
	_pick_target()
	aim_wait -= delta
	if aim_wait <= 0.0:
		aim_wait = 0.35
		aim_off = Vector2(rng.randfn(0.0, AIM_ERROR), rng.randfn(0.0, AIM_ERROR))
	var ready: bool = false
	if target:
		ready = _aim(delta)
	if ready:
		Input.action_press(&"shoot")
	else:
		Input.action_release(&"shoot")
	_walk(delta)


func _pick_target() -> void:
	var best: float = INF
	var choice: Node3D = null
	for enemy: Node3D in dungeon.call("get_enemies"):
		if not enemy.get("alive"):
			continue
		var worth: float = _flat(enemy.global_position - player.global_position).length()
		if enemy.call("untouchable"):
			worth += 30.0
		if not _sees(player.global_position, enemy):
			worth += 6.0
		if enemy == target:
			worth -= 1.0
		if worth < best:
			best = worth
			choice = enemy
	target = choice


func _sees(from: Vector3, enemy: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(from.x, 1.0, from.z), enemy.call("aim_point"), 3)
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Turns towards the target (as fast as a hand does); true if a shot now could hit.
func _aim(delta: float) -> bool:
	var stats: Object = run_state.get("stats")
	var camera: Camera3D = player.get("camera")
	var to: Vector3 = target.call("aim_point") - camera.global_position
	var distance: float = to.length()
	to += (target.get("velocity") as Vector3) * Vector3(1, 0, 1) * distance / maxf(1.0, float(stats.get("shot_speed")))
	var yaw: float = atan2(-to.x, -to.z) + aim_off.x
	var pitch: float = atan2(to.y, Vector2(to.x, to.z).length()) + aim_off.y
	var turn: float = wrapf(yaw - player.rotation.y, -PI, PI)
	player.rotation.y += clampf(turn, -TURN_SPEED * delta, TURN_SPEED * delta)
	camera.rotation.x = clampf(move_toward(camera.rotation.x, pitch, TURN_SPEED * delta), -1.4, 1.4)
	return absf(turn) < 0.3 and distance < float(stats.get("reach")) + float(target.get("radius")) + 1.5


func _walk(delta: float) -> void:
	var speed: float = float((run_state.get("stats") as Object).get("move_speed"))
	_notice(delta)
	var best: float = INF
	var choice := Vector3.ZERO
	for i in 17:
		var dir := Vector3.ZERO if i == 16 else Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		var danger: float = _danger(dir, speed)
		if dir.is_equal_approx(last_dir):
			danger -= 0.15
		if danger < best:
			best = danger
			choice = dir
	# Behind a rock and nothing to see: walk somewhere else for a moment.
	stuck = stuck + delta if target and not _sees(player.global_position, target) else 0.0
	if stuck > 1.2:
		stuck = 0.0
		wander = 0.8
		wander_dir = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
	if wander > 0.0:
		wander -= delta
		if _danger(wander_dir, speed) < best + 4.0:
			choice = wander_dir
	# Nothing that way is safe in time: dodge (Shift), as a person would.
	if dodges and best > DODGE_DANGER and (player.get("dodge") as Object).call("can_dodge"):
		Input.action_press(&"dash")
	else:
		Input.action_release(&"dash")
	last_dir = choice
	var local: Vector3 = choice.rotated(Vector3.UP, -player.rotation.y)
	_press(&"move_right", local.x)
	_press(&"move_left", -local.x)
	_press(&"move_back", local.z)
	_press(&"move_forward", -local.z)


func _press(action: StringName, amount: float) -> void:
	if amount > 0.05:
		Input.action_press(action, amount)
	else:
		Input.action_release(action)


func _notice(delta: float) -> void:
	var now: Dictionary = {}
	for group: StringName in [&"enemy_shots", &"floor_marks"]:
		for node: Node in get_nodes_in_group(group):
			now[node.get_instance_id()] = float(seen.get(node.get_instance_id(), 0.0)) + delta
	for node: Node in (dungeon.get("effects") as Node).get_children():
		if node is Node3D and "aim_time" in node:
			now[node.get_instance_id()] = float(seen.get(node.get_instance_id(), 0.0)) + delta
	seen = now


func _known(node: Node) -> bool:
	return float(seen.get(node.get_instance_id(), 0.0)) >= REACTION


## How bad it is to walk that way: what would touch the player within the next 0.6 s, and how far
## it takes him from the place he wants to shoot from.
func _danger(dir: Vector3, speed: float) -> float:
	var score: float = 0.0
	var body: float = float(player.call("hit_radius"))
	var rect: Rect2 = dungeon.call("room_rect", 0.45)
	for t: float in [0.15, 0.35, 0.6]:
		var at: Vector3 = _flat(player.global_position) + dir * speed * t
		if not rect.has_point(Vector2(at.x, at.z)):
			score += 3.0
		for shot: Node3D in get_nodes_in_group(&"enemy_shots"):
			if _known(shot):
				var gap: float = _flat(shot.global_position + (shot.get("velocity") as Vector3) * t).distance_to(at) - body - 0.2
				if gap < 0.35:
					score += (0.35 - gap) * 14.0
		for enemy: Node3D in dungeon.call("get_enemies"):
			if enemy.call("untouchable") and not enemy.call("arriving"):
				continue
			var near: float = _flat(enemy.global_position + (enemy.get("velocity") as Vector3) * t).distance_to(at) - float(enemy.get("radius")) - body
			if near < 0.7:
				score += (0.7 - near) * 4.0
			# It leans back or rushes: out of its line, as a person does who saw the sign.
			var rush: Vector3 = _flat(enemy.get("velocity"))
			if rush.length() > 4.5 or (enemy.get("look") as Object).call("winding_up"):
				var from: Vector3 = _flat(enemy.global_position)
				var line: Vector3 = rush.normalized() if rush.length() > 4.5 else (_flat(player.global_position) - from).normalized()
				var beside: float = Geometry3D.get_closest_point_to_segment(at, from, from + line * 9.0).distance_to(at) - float(enemy.get("radius")) - body
				if beside < 0.5:
					score += (0.5 - beside) * 3.0
		for mark: Node3D in get_nodes_in_group(&"floor_marks"):
			if _known(mark) and _flat(mark.global_position).distance_to(at) < float(mark.get_meta(&"radius")) + body + 0.2:
				score += 4.0
	var place: Vector3 = _flat(player.global_position) + dir * speed * 0.35
	for beam: Node in (dungeon.get("effects") as Node).get_children():
		if beam is Node3D and "aim_time" in beam and _known(beam):
			var from: Vector3 = _flat(beam.get("_from"))
			var to: Vector3 = from + _flat(beam.get("direction")) * 30.0
			if Geometry3D.get_closest_point_to_segment(place, from, to).distance_to(place) < float(beam.get("width")) * 0.5 + body + 0.4:
				score += 6.0
	for hazard: Node3D in _hazards():
		if _flat(hazard.global_position).distance_to(place) < float(hazard.get("size")) * 0.5 + body + 0.1:
			score += 5.0
	if target:
		var wanted: float = float((run_state.get("stats") as Object).get("reach")) * 0.75 + float(target.get("radius"))
		score += absf(_flat(target.global_position).distance_to(place) - wanted) * 0.8
	return score


var _hazard_list: Array = []
var _hazard_frame: int = -100


func _hazards() -> Array:
	if Engine.get_physics_frames() - _hazard_frame > 20:
		_hazard_frame = Engine.get_physics_frames()
		_hazard_list = (dungeon.get("rooms") as Dictionary)[dungeon.get("current_cell")].find_children("*", "Node3D", true, false).filter(
				func(node: Node) -> bool: return node.get_script() == load("res://scenes/objects/hazard.gd"))
	return _hazard_list.filter(func(node: Variant) -> bool: return is_instance_valid(node))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

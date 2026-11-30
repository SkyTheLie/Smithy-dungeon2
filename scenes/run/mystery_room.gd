class_name MysteryRoom
extends Node3D
## A Mysterium-Raum (data/mystery_rooms.json): a normal room with a twist the player only sees on
## entering (the map shows a "?"). Kinds:
## - waves: more waves of enemies come after the first (a short pause and "Welle 2/3" between).
## - timed: the reward already floats in the room; if enemies still live after `seconds`, it fades.
## - dark: torches and the room light go out, only the player's shots give light; lit again once
##   the room is beaten.
## - cursed: a curse for this fight (faster enemies, no healing, double damage), an item on top.
## - choice: no enemies; two items on pedestals, taking one makes the other sink away.
## The Dungeon calls on_enter / on_fight / tick / next_wave / on_cleared / on_leave.

## Pause between two waves (seconds).
const WAVE_PAUSE: float = 1.2

var kind: String = ""
var dungeon: Dungeon
var room: DungeonRoom
var rules: Dictionary = {}
## cursed: fast, no_heal or double.
var curse: String = ""

var _rng := RandomNumberGenerator.new()
var _entered: bool = false
var _waves_left: int = 0
var _wave: int = 1
var _wave_wait: float = -1.0
var _time_left: float = 0.0
var _timer_on: bool = false
var _failed: bool = false
var _last_second: int = -1
var _ghost: Node3D
var _countdown: Label3D
var _dark: bool = false
var _hidden: Array[Node3D] = []
var _saved_environment: Environment
var _environment_holder: WorldEnvironment


func setup(kind_id: String, the_rules: Dictionary, the_dungeon: Dungeon, the_room: DungeonRoom, seed_value: int) -> void:
	kind = kind_id
	rules = the_rules
	dungeon = the_dungeon
	room = the_room
	_rng.seed = seed_value
	name = "Mystery"
	if kind == "cursed":
		curse = Content.pick_weighted(rules.get("curses", [["fast", 1]]), _rng)
	if kind == "choice":
		# No fight: the two items are the whole room.
		room.spawn_list.clear()
		room.leader = ""


## Every time the player walks in (before the fight starts).
func on_enter() -> void:
	if kind == "dark" and not room.cleared:
		_go_dark()
	if _entered:
		return
	_entered = true
	match kind:
		"waves":
			_waves_left = maxi(0, int(rules.get("waves", 3)) - 1)
			dungeon.message.emit("Ein Mysterium! Gegner kommen in Wellen.")
		"timed":
			dungeon.message.emit("Ein Mysterium! Schnell, bevor der Schatz verschwindet!")
		"dark":
			dungeon.message.emit("Ein Mysterium! Die Fackeln erlöschen …")
		"cursed":
			_say_curse()
			AudioManager.play_stream(SoundSynth.make(rules.get("curse_sound", {}), "mystery_curse"), 1.0, -4.0)
			_add_sign()
			_apply_curse(true)
		"choice":
			dungeon.message.emit("Ein Mysterium! Wähle weise: nur eins.")
			var left: Pedestal = dungeon.mystery_item(room, Vector3(-1.5, 0, 0))
			var right: Pedestal = dungeon.mystery_item(room, Vector3(1.5, 0, 0))
			if left and right:
				left.taken.connect(func(_p: Pedestal) -> void: _sink(right))
				right.taken.connect(func(_p: Pedestal) -> void: _sink(left))


## The fight began and the first enemies stand in the room.
func on_fight() -> void:
	if kind == "cursed" and curse == "fast":
		for enemy: Enemy in dungeon.enemies:
			enemy.hasten(float(rules.get("speed_mult", 1.5)))
	if kind == "timed":
		_time_left = float(rules.get("seconds", 20.0))
		_timer_on = true
		_add_ghost()


## Each physics frame while the player is in this room.
func tick(delta: float) -> void:
	if _wave_wait >= 0.0:
		_wave_wait -= delta
		if _wave_wait < 0.0:
			_spawn_wave()
	if _timer_on and not _failed:
		_time_left -= delta
		var second: int = ceili(_time_left)
		if second != _last_second:
			_last_second = second
			if _countdown:
				_countdown.text = str(maxi(0, second))
				_countdown.modulate = Color(1, 0.3, 0.25) if second <= 5 else Color(1, 0.9, 0.5)
			if second <= 5 and second > 0:
				AudioManager.play_stream(SoundSynth.make(rules.get("tick", {}), "mystery_tick"), 1.0 + (5 - second) * 0.06, -6.0)
		if _time_left <= 0.0:
			_fail()
	if _ghost:
		_ghost.position.y = 0.3 + sin(Time.get_ticks_msec() / 400.0) * 0.12


## The room is empty of enemies: true while more waves come (the room stays shut).
func next_wave() -> bool:
	if kind != "waves":
		return false
	if _wave_wait >= 0.0:
		return true
	if _waves_left <= 0:
		return false
	_waves_left -= 1
	_wave_wait = WAVE_PAUSE
	return true


## The fight is won: the reward (and the light, the curse lifts).
func on_cleared() -> void:
	_timer_on = false
	match kind:
		"dark":
			_light_again()
			dungeon.message.emit("Die Fackeln flammen wieder auf.")
		"cursed":
			_apply_curse(false)
			dungeon.message.emit("Der Fluch ist gebrochen!")
			dungeon.mystery_item(room, Vector3(0, 0, -1.6))
		"timed":
			_clear_ghost()
			if _failed:
				return
			dungeon.message.emit("Geschafft!")
		"choice":
			return
	dungeon.chests.add_chest(room, "mystery", Vector3.ZERO)


## The player walks out (to another room of the floor).
func on_leave() -> void:
	_restore_environment()


func _exit_tree() -> void:
	_restore_environment()
	if kind == "cursed":
		_apply_curse(false)


func _spawn_wave() -> void:
	_wave += 1
	dungeon.message.emit(Language.translate("Welle %d/%d") % [_wave, int(rules.get("waves", 3))])
	AudioManager.play_sound("ceiling_rumble", 1.2)
	var size_range: Array = rules.get("wave_size", [2, 4])
	var count: int = _rng.randi_range(int(size_range[0]), int(size_range[-1]))
	dungeon.spawn_wave(room, count, _rng)


func _say_curse() -> void:
	match curse:
		"fast":
			dungeon.message.emit("Ein Fluch: Die Gegner sind schneller!")
		"no_heal":
			dungeon.message.emit("Ein Fluch: Hier heilt nichts!")
		_:
			dungeon.message.emit("Ein Fluch: Gegner treffen doppelt!")


func _apply_curse(on: bool) -> void:
	if dungeon == null or not is_instance_valid(dungeon):
		return
	match curse:
		"no_heal":
			dungeon.run.heal_blocked = on
		"double":
			dungeon.curse_damage_mult = 2.0 if on else 1.0


## A purple glowing sign with a skull in the middle of the room.
func _add_sign() -> void:
	var sign_node := Node3D.new()
	sign_node.name = "CurseSign"
	add_child(sign_node)
	sign_node.position = Vector3(0, 0.02, 0)
	var ring := Fx.halo(Color(0.6, 0.1, 0.8, 0.55), 3.0)
	ring.rotation_degrees.x = -90.0
	sign_node.add_child(ring)
	var label := Label3D.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = "☠"
	label.font_size = 96
	label.modulate = Color(0.75, 0.3, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 1.6, 0)
	label.no_depth_test = false
	sign_node.add_child(label)
	var tween := sign_node.create_tween().set_loops()
	tween.tween_property(label, "modulate:a", 0.4, 0.8)
	tween.tween_property(label, "modulate:a", 1.0, 0.8)


## timed: the chest floats see-through in the middle with the seconds above it.
func _add_ghost() -> void:
	var data: Dictionary = (Content.get_file("chests").get("kinds", {}) as Dictionary).get("mystery", {})
	_ghost = Node3D.new()
	_ghost.name = "Ghost"
	add_child(_ghost)
	var texture := load(String(data.get("texture", ""))) as Texture2D
	if texture:
		var sprite := Fx.billboard(texture, float(data.get("height", 0.85)))
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.modulate = Color(1.0, 0.85, 0.4, 0.55)
		sprite.position.y = 0.45
		_ghost.add_child(sprite)
	var halo := Fx.halo(Color(1.0, 0.8, 0.3, 0.5), 1.8)
	halo.position.y = 0.45
	_ghost.add_child(halo)
	_countdown = Label3D.new()
	_countdown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_countdown.font_size = 72
	_countdown.outline_size = 12
	_countdown.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_countdown.position.y = 1.6
	_ghost.add_child(_countdown)


func _fail() -> void:
	_failed = true
	dungeon.message.emit("Zu spät! Der Schatz ist fort.")
	AudioManager.play_stream(SoundSynth.make(rules.get("fail", {}), "mystery_fail"), 1.0, -4.0)
	if _ghost:
		Fx.puff(dungeon.effects, _ghost.global_position + Vector3(0, 0.5, 0), "enemy", 0.8)
	_clear_ghost()


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
		_countdown = null


func _sink(pedestal: Pedestal) -> void:
	if not is_instance_valid(pedestal):
		return
	# Can no longer be taken; sinks into the floor, then it is gone.
	pedestal.process_mode = Node.PROCESS_MODE_DISABLED
	AudioManager.play_sound_at("rock_fall", pedestal.global_position, dungeon.effects, 0.7)
	Fx.puff(dungeon.effects, pedestal.global_position + Vector3(0, 0.4, 0), "enemy", 0.6)
	var tween := create_tween()
	tween.tween_property(pedestal, "position:y", -1.2, 0.8)
	tween.tween_callback(pedestal.show_item.bind(""))


## dark: the room light and its torches (RoomBuilder group "room_light") go out, the whole view
## gets darker (WorldEnvironment ambient, its own copy).
func _go_dark() -> void:
	if not _dark:
		_dark = true
		_hidden.clear()
		for child: Node in room.get_children():
			if child is Node3D and child.is_in_group(&"room_light") and (child as Node3D).visible:
				(child as Node3D).visible = false
				_hidden.append(child as Node3D)
	_environment_holder = dungeon.get_parent().get_node_or_null("Environment") as WorldEnvironment
	if _environment_holder == null or _environment_holder.environment == null or _saved_environment != null:
		return
	_saved_environment = _environment_holder.environment
	var dark_env := _saved_environment.duplicate() as Environment
	dark_env.ambient_light_energy *= float(rules.get("ambient", 0.25))
	_environment_holder.environment = dark_env


func _light_again() -> void:
	_dark = false
	for node: Node3D in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()
	_restore_environment()
	AudioManager.play_sound("pillar_lit")


func _restore_environment() -> void:
	if _saved_environment and _environment_holder and is_instance_valid(_environment_holder):
		_environment_holder.environment = _saved_environment
	_saved_environment = null

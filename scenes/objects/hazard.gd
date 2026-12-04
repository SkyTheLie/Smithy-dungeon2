class_name Hazard
extends Node3D
## A trap on the floor of a room (data/floors.json "hazard_types"): lava, a poison puddle, spikes or
## ice spikes. A square patch `size` metres wide, flat on the floor, in its colour (lava and poison
## glow and pulse a little). Spikes with a "cycle" [down, up] come out and go in again; they only
## hurt while they are up (a short warning shake before). Dungeon asks hurts_at() every physics
## frame and hits the player (Player.take_hit, so the usual invulnerable time after a hit counts).
## "hold" (seconds): a snare (Fangeisen). It snaps shut once when the player steps in, hurts and
## holds them for that long (Player.hold), then it lies open and harmless and fades away.
## "hidden": true = hard to see (faint patch, darker teeth); in tall grass it is almost invisible.
## `life` > 0 (set by a boss that throws it): after that many seconds it is gone (harmless).
## "decor" {sprite, frames, fps, height, count}: something that sits on a visible trap (pigeons
## pecking, world_props/city_7_walk); stepping into the trap scares them off (scare): they fly
## up and away and come back after "return" seconds. Never on hidden traps (they would show them).
## "owner": "player" = the player's own trap (from an item or relic: ShotStats.traps, the shot
## lays it where it ends, DungeonTraps.place_player_trap): it never hurts the player, only enemies
## (touch_enemy): "damage_mult" x the damage of the player's shot, at most every "every" seconds
## per enemy; with "hold" it snaps shut on the first enemy and stuns it that long. World traps
## (all others) never hurt enemies.
## "slow": seconds = Raureif (the Frostmähne's trail): never hurts, the player is slowed while on
## it and that long after (Player.slow_down; a crunch when stepping on, DungeonTraps).
## "slide": grip 0..1 = Glatteis: never hurts, the player slides on it (Dungeon.floor_grip, a
## smaller value = slower to speed up and to stop). Shiny like ice.
## "look": "crack" = glowing cracks in the floor instead of spikes (Glut-Risse): with a "cycle"
## they are dark and harmless while closed, flicker just before, and glow and burn while open.
## "look": "vent" = a small hole in the floor (Flammen-Loch): with a "cycle" [off, on] it smokes
## and hisses just before, then a column of fire shoots up for the "on" seconds (roar, light) and
## goes out again. Hurts only while the flame burns.
## "textures" [paths]: pictures of the trap seen from above (PixelLab, assets/sprites/traps/); each
## trap picks one at random and lies turned by 0/90/180/270 degrees, so traps of one kind differ.
## Glowing traps glow out of their picture. A vent uses it as its grate, a snare as its open
## picture and "texture_shut" once it snapped. Without "textures" the trap is a plain coloured patch.
## Built in code, no scene. Timers run with _process, so they stop while the game is paused.

const SPIKE_ROWS: int = 3
const SPIKE_HEIGHT: float = 0.45
const WARN_TIME: float = 0.35
## Snare: number of teeth around the ring, how long it fades after use / at the end of its life.
const SNARE_TEETH: int = 8
const FADE_TIME: float = 0.6

var kind: String = "lava"
var data: Dictionary = {}
var size: float = 2.0
## Half hearts per hit.
var damage: int = 1

var _time: float = 0.0
var _floor_mat: StandardMaterial3D
var _spikes: Node3D
var _cycle: Array = []
## Seconds until a thrown snare is gone (0 = stays).
var life: float = 0.0
## Snare: snapped shut (harmless from then on); the teeth.
var _sprung: bool = false
var _spent: bool = false
var _teeth: Node3D
## The picture this trap shows (one of data "textures"), null = plain colour.
var _picture: Texture2D
## How strongly data "glow" is used: a picture glows out of itself and needs much less than a
## plain colour patch (else it turns white).
var _glow_scale: float = 1.0
## Glow of a picture trap compared with a plain patch.
const PICTURE_GLOW: float = 0.18
## Snare with pictures: the flat picture on the floor (open, then shut).
var _snare_mat: StandardMaterial3D
var _snare_plane: MeshInstance3D
## The player's own trap: hurts enemies, never the player.
var from_player: bool = false
## Damage of the player's shot that laid it (touch_enemy multiplies it).
var shot_damage: float = 1.0
## Enemy instance id -> seconds until it can be hurt again.
var _enemy_wait: Dictionary[int, float] = {}
## "decor": the pigeons (one animated picture each) and the node that carries them.
var _decor: Node3D
var _decor_sprites: Array[Sprite3D] = []
var _decor_time: float = 0.0
## Seconds until scared pigeons come back (0 = they sit there).
var _decor_away: float = 0.0
## Crack picture (look "crack"), made once (read-only cache).
static var _crack_texture: Texture2D = null
## Vent (look "vent"): the flame column, its light; 0 = off, 1 = warning, 2 = burning.
var _flame: Node3D
var _flame_light: OmniLight3D
var _vent_state: int = 0
var _smoke_wait: float = 0.0
const VENT_HISS := {"wave": "noise", "freq": 1400, "slide": 1.3, "length": 0.6, "noise": 1.0, "rough": 1, "rise": 0.7, "fade": 2.0}
const VENT_ROAR := {"wave": "noise", "freq": 260, "slide": 0.7, "length": 1.2, "noise": 1.0, "rough": 4, "rise": 0.05, "fade": 1.2}
const FLAME_HEIGHT: float = 2.2


## `type_data` = floors.json hazard_types[kind]; `side` = edge length in metres; `offset` = where
## in the cycle the spikes start (so not all of a room move together).
func setup(kind_name: String, type_data: Dictionary, side: float, offset: float) -> void:
	kind = kind_name
	data = type_data
	size = side
	damage = maxi(1, int(data.get("damage", 1)))
	_cycle = data.get("cycle", [])
	_time = offset
	from_player = String(data.get("owner", "")) == "player"


func _ready() -> void:
	var color_values: Array = data.get("color", [1.0, 0.4, 0.1])
	var color := Color(float(color_values[0]), float(color_values[1]), float(color_values[2]))
	if data.has("decor") and not is_hidden():
		_build_decor(data["decor"])
	_picture = _pick_picture()
	if holds():
		_build_snare(color)
		return
	if is_vent():
		_build_vent(color)
		return
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	patch.mesh = plane
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = color.darkened(0.45) if has_cycle() else color
	if _picture:
		_floor_mat.albedo_texture = _picture
		_floor_mat.albedo_color = Color.WHITE
		_floor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		patch.rotation.y = PI / 2.0 * randi_range(0, 3)
	elif is_crack():
		_floor_mat.albedo_texture = crack_texture()
		_floor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_floor_mat.albedo_color = color
	if is_hidden():
		# Hard to see: a faint, see-through patch.
		_floor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_floor_mat.albedo_color.a = 0.25
	var glow: float = float(data.get("glow", 0.0))
	if glow > 0.0:
		_floor_mat.emission_enabled = true
		_floor_mat.emission = color
		_floor_mat.emission_energy_multiplier = glow
		if _picture:
			# The picture itself glows (its bright parts most), not a flat colour.
			_floor_mat.emission = Color.WHITE
			_floor_mat.emission_texture = _picture
			_glow_scale = PICTURE_GLOW
			_floor_mat.emission_energy_multiplier = glow * _glow_scale
	if slides():
		_floor_mat.roughness = 0.05
		_floor_mat.metallic = 0.35
		_floor_mat.metallic_specular = 1.0
	patch.material_override = _floor_mat
	patch.position.y = 0.02
	add_child(patch)
	if has_cycle() and not is_crack():
		_build_spikes(color)
	elif is_crack():
		_glow_crack()


## One of data "textures" at random (null if there are none or it cannot be loaded).
func _pick_picture() -> Texture2D:
	var paths: Array = data.get("textures", [])
	if paths.is_empty():
		return null
	return load(String(paths[randi() % paths.size()])) as Texture2D


## A flat picture lying on the floor, `side` metres wide, turned by 0/90/180/270 degrees.
func _floor_picture(texture: Texture2D, side: float) -> StandardMaterial3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(side, side)
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mesh.material_override = material
	mesh.position.y = 0.02
	mesh.rotation.y = PI / 2.0 * randi_range(0, 3)
	add_child(mesh)
	if _snare_plane == null and holds():
		_snare_plane = mesh
	return material


func has_cycle() -> bool:
	return _cycle.size() == 2


## A snare: holds the player ("hold" seconds) instead of hurting again and again.
func holds() -> bool:
	return float(data.get("hold", 0.0)) > 0.0


## A flame vent (data "look": "vent").
func is_vent() -> bool:
	return String(data.get("look", "")) == "vent"


## Glowing cracks instead of spikes (data "look": "crack").
func is_crack() -> bool:
	return String(data.get("look", "")) == "crack"


func is_hidden() -> bool:
	return bool(data.get("hidden", false))


## true while the trap hurts: always for lava and poison, spikes only while they are up, a snare
## until it snapped shut (or its life ran out).
func is_dangerous() -> bool:
	if _spent or _sprung:
		return false
	if not has_cycle():
		return true
	return fmod(_time, _period()) >= float(_cycle[0])


## true if the player standing at `at` (world position, height ignored) gets hurt: a dangerous
## world trap under them (the player's own traps never hurt the player).
func hurts_at(at: Vector3) -> bool:
	return not from_player and not slides() and not slows() and is_dangerous() and covers(at, 0.0)


## Raureif (data "slow"): the player is slowed on it instead of getting hurt.
func slows() -> bool:
	return data.has("slow")


## true once a hazard with a `life` has faded out (it can be taken away).
func gone() -> bool:
	return _spent and not visible


## Glatteis (data "slide"): the player slides on it instead of getting hurt.
func slides() -> bool:
	return data.has("slide")


## How well the feet grip on it (data "slide", 1 = normal floor).
func grip() -> float:
	return clampf(float(data.get("slide", 1.0)), 0.02, 1.0)


## true if a body at `at` with `reach` radius touches the square (height ignored).
func covers(at: Vector3, reach: float) -> bool:
	var local: Vector3 = at - global_position
	var half: float = size / 2.0 + reach
	return absf(local.x) <= half and absf(local.z) <= half


## The player's own trap meets `enemy` (Dungeon asks for every enemy of the room each physics
## frame): damage_mult x shot_damage, at most every "every" seconds per enemy; a snare snaps shut
## once and stuns it for "hold" seconds. Returns true if it hurt the enemy. Flying enemies and
## enemies under the ground are not caught.
func touch_enemy(enemy: Enemy) -> bool:
	if not from_player or not is_dangerous() or enemy == null or not enemy.alive or enemy.hidden_phase:
		return false
	if String(enemy.data.get("ai", "")) == "fly" or not covers(enemy.global_position, enemy.radius * 0.5):
		return false
	var key: int = enemy.get_instance_id()
	if _enemy_wait.get(key, 0.0) > 0.0:
		return false
	enemy.take_damage(shot_damage * float(data.get("damage_mult", 1.0)), Vector3.ZERO, false)
	if holds():
		_sprung = true
		enemy.stun_left = maxf(enemy.stun_left, float(data.get("hold", 1.0)))
		AudioManager.play_sound("blocked", 0.6)
		if _teeth:
			create_tween().tween_property(_teeth, "scale", Vector3(0.35, 1.3, 0.35), 0.08)
		_show_shut()
		var fade := create_tween()
		fade.tween_interval(float(data.get("hold", 1.0)) + 0.4)
		fade.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), FADE_TIME)
		fade.tween_callback(_vanish)
	else:
		_enemy_wait[key] = float(data.get("every", 0.5))
	return true


## Stepped in: the pigeons fly up and away and come back after decor "return" seconds.
func scare() -> void:
	if _decor == null or _decor_away > 0.0:
		return
	_decor_away = float((data.get("decor", {}) as Dictionary).get("return", 5.0))
	for sprite: Sprite3D in _decor_sprites:
		var away := Vector3(sprite.position.x, 0, sprite.position.z).normalized()
		if away.length() < 0.1:
			away = Vector3.RIGHT
		var fly := create_tween().set_parallel(true)
		fly.tween_property(sprite, "position", sprite.position + away * 3.0 + Vector3(0, 3.5, 0), 0.9).set_ease(Tween.EASE_OUT)
		fly.tween_property(sprite, "modulate:a", 0.0, 0.9)


func is_scared() -> bool:
	return _decor_away > 0.0


func _period() -> float:
	return maxf(0.1, float(_cycle[0]) + float(_cycle[1]))


## A snare snaps shut on `player`: one hit and held for "hold" seconds. Then it fades away.
func spring(player: Player) -> void:
	if not holds() or _sprung or _spent:
		return
	_sprung = true
	player.take_hit(damage, "trap")
	player.hold(float(data.get("hold", 1.0)))
	AudioManager.play_sound("blocked", 0.6)
	if _teeth:
		var snap := create_tween()
		snap.tween_property(_teeth, "scale", Vector3(0.35, 1.3, 0.35), 0.08)
	_show_shut()
	var fade := create_tween()
	fade.tween_interval(float(data.get("hold", 1.0)) + 0.4)
	fade.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), FADE_TIME)
	fade.tween_callback(_vanish)


func _process(delta: float) -> void:
	_time += delta
	for key: int in _enemy_wait.keys():
		_enemy_wait[key] -= delta
		if _enemy_wait[key] <= 0.0:
			_enemy_wait.erase(key)
	if _decor:
		_animate_decor(delta)
	if life > 0.0 and not _spent and _time >= life:
		_spent = true
		var fade := create_tween()
		fade.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), FADE_TIME)
		fade.tween_callback(_vanish)
	if holds() or _floor_mat == null:
		return
	if is_vent():
		_animate_vent(delta)
	elif is_crack():
		_glow_crack()
	elif has_cycle():
		_move_spikes()
	elif _floor_mat.emission_enabled:
		_floor_mat.emission_energy_multiplier = float(data.get("glow", 0.0)) * _glow_scale * (0.8 + 0.2 * sin(_time * 2.5))


## A dark round hole with a glowing rim, and the (hidden) flame column above it.
func _build_vent(color: Color) -> void:
	if _picture:
		# The grate picture; it glows from below (emission of its picture).
		_floor_mat = _floor_picture(_picture, size * 1.1)
		_floor_mat.emission_enabled = true
		_floor_mat.emission = color
		_floor_mat.emission_texture = _picture
		_floor_mat.emission_energy_multiplier = 0.1
		_build_flame(color)
		return
	var hole := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = size * 0.32
	disc.bottom_radius = size * 0.32
	disc.height = 0.03
	disc.radial_segments = 12
	hole.mesh = disc
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = Color(0.06, 0.04, 0.04)
	_floor_mat.emission_enabled = true
	_floor_mat.emission = color
	_floor_mat.emission_energy_multiplier = 0.1
	hole.material_override = _floor_mat
	hole.position.y = 0.02
	add_child(hole)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = size * 0.32
	ring.outer_radius = size * 0.42
	ring.rings = 12
	ring.ring_segments = 4
	rim.mesh = ring
	rim.material_override = RoomBuilder.color_material(Color(0.28, 0.24, 0.22))
	rim.scale = Vector3(1.0, 0.25, 1.0)
	rim.position.y = 0.02
	add_child(rim)
	_build_flame(color)


## The flame column above the vent (hidden until it burns).
func _build_flame(color: Color) -> void:
	_flame = Node3D.new()
	add_child(_flame)
	var parts: Array[float] = [0.55, 0.45, 0.32]
	for i in parts.size():
		var sprite := Fx.billboard(Fx.ball_texture("fire"), size * parts[i] * 2.2)
		sprite.position.y = 0.35 + i * FLAME_HEIGHT * 0.3
		_flame.add_child(sprite)
	_flame.add_child(Fx.halo(Color(color.r, color.g, color.b, 0.5), size * 2.2))
	_flame_light = OmniLight3D.new()
	_flame_light.light_color = color
	_flame_light.light_energy = 1.4
	_flame_light.omni_range = 3.5
	_flame_light.position.y = 1.0
	_flame.add_child(_flame_light)
	_flame.visible = false


## Off: dark. Warning (just before): smoke, flickering glow, a hiss. On: the flame column roars
## up, flickers, and sinks down again at the end.
func _animate_vent(delta: float) -> void:
	if not has_cycle():
		return
	var at: float = fmod(_time, _period())
	var off: float = float(_cycle[0])
	var state: int = 2 if at >= off else (1 if at >= off - WARN_TIME * 2.0 else 0)
	if state != _vent_state:
		_vent_state = state
		if state == 1:
			_vent_sound(VENT_HISS, -8.0)
		elif state == 2:
			_vent_sound(VENT_ROAR, -3.0)
	_flame.visible = state == 2
	match state:
		0:
			_floor_mat.emission_energy_multiplier = 0.1
		1:
			_floor_mat.emission_energy_multiplier = 0.6 + 0.5 * sin(_time * 45.0)
			_smoke_wait -= delta
			if _smoke_wait <= 0.0 and get_parent() is Node3D:
				_smoke_wait = 0.12
				Fx.puff(get_parent() as Node3D, global_position + Vector3(randf_range(-0.1, 0.1), 0.2, randf_range(-0.1, 0.1)), "dust", 0.35)
		2:
			_floor_mat.emission_energy_multiplier = 2.0
			var burned: float = at - off
			var left: float = float(_cycle[1]) - burned
			# Shoots up fast, sinks at the end.
			var height: float = clampf(burned / 0.15, 0.0, 1.0) * clampf(left / 0.3, 0.0, 1.0)
			_flame.scale = Vector3(1.0 + 0.1 * sin(_time * 30.0), maxf(0.05, height) * (1.0 + 0.08 * sin(_time * 23.0)), 1.0)
			_flame_light.light_energy = 1.4 * height


## A vent sound from here, only if the camera is near (far vents stay quiet).
func _vent_sound(voice: Dictionary, volume_db: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or camera.global_position.distance_to(global_position) > 14.0:
		return
	AudioManager.play_stream_at(SoundSynth.make(voice, "vent"), global_position + Vector3(0, 0.5, 0), self, randf_range(0.9, 1.1), volume_db)


## A snare with pictures snapped: its shut picture (data "texture_shut"), with a little jolt.
func _show_shut() -> void:
	if _snare_mat == null:
		return
	var shut := load(String(data.get("texture_shut", ""))) as Texture2D
	if shut:
		_snare_mat.albedo_texture = shut
		_snare_mat.albedo_color = Color.WHITE
	if _snare_plane:
		var jolt := create_tween()
		jolt.tween_property(_snare_plane, "position:y", 0.12, 0.05)
		jolt.tween_property(_snare_plane, "position:y", 0.02, 0.08)


## Used up: harmless and hidden.
func _vanish() -> void:
	_spent = true
	visible = false


## "decor": `count` animated pictures (sprite sheet with `frames` pictures side by side) standing
## on the patch, each starting at another frame.
func _build_decor(decor: Dictionary) -> void:
	var texture := load(String(decor.get("sprite", ""))) as Texture2D
	if texture == null:
		return
	_decor = Node3D.new()
	add_child(_decor)
	var frames: int = maxi(1, int(decor.get("frames", 1)))
	var height: float = float(decor.get("height", 0.6))
	var count: int = maxi(1, int(decor.get("count", 1)))
	for i in count:
		var sprite: Sprite3D = Fx.billboard(texture, height)
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.hframes = frames
		# A sheet frame is as wide as tall: pixel_size from one frame, not the whole sheet.
		sprite.pixel_size = height / float(texture.get_height())
		sprite.frame = (i * 2) % frames
		var angle: float = TAU * i / count + 0.6
		var spread: float = 0.0 if count == 1 else size * 0.22
		sprite.position = Vector3(cos(angle) * spread, height / 2.0, sin(angle) * spread)
		_decor.add_child(sprite)
		_decor_sprites.append(sprite)


func _animate_decor(delta: float) -> void:
	var decor: Dictionary = data.get("decor", {})
	if _decor_away > 0.0:
		_decor_away -= delta
		if _decor_away <= 0.0:
			_land_decor()
		return
	_decor_time += delta
	var frames: int = maxi(1, int(decor.get("frames", 1)))
	var step: int = int(_decor_time * float(decor.get("fps", 6.0)))
	for i in _decor_sprites.size():
		_decor_sprites[i].frame = (step + i * 2) % frames


## Back from flying away: the pigeons land on their places again.
func _land_decor() -> void:
	_decor_away = 0.0
	var height: float = float((data.get("decor", {}) as Dictionary).get("height", 0.6))
	var count: int = _decor_sprites.size()
	for i in count:
		var sprite: Sprite3D = _decor_sprites[i]
		var angle: float = TAU * i / count + 0.6
		var spread: float = 0.0 if count == 1 else size * 0.22
		var land := create_tween().set_parallel(true)
		land.tween_property(sprite, "position", Vector3(cos(angle) * spread, height / 2.0, sin(angle) * spread), 0.8).set_ease(Tween.EASE_IN_OUT)
		land.tween_property(sprite, "modulate:a", 1.0, 0.5)


## A snare: a flat dark ring on the floor with a circle of teeth standing up (they snap together).
func _build_snare(color: Color) -> void:
	if _picture:
		_snare_mat = _floor_picture(_picture, size * 1.15)
		if is_hidden():
			_snare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_snare_mat.albedo_color = Color(0.75, 0.75, 0.75, 0.55)
		return
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = size * 0.45
	disc.bottom_radius = size * 0.45
	disc.height = 0.03
	disc.radial_segments = 12
	plate.mesh = disc
	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = color.darkened(0.55 if is_hidden() else 0.3)
	plate_mat.metallic = 0.5
	plate.material_override = plate_mat
	plate.position.y = 0.02
	add_child(plate)
	_teeth = Node3D.new()
	add_child(_teeth)
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.0
	tooth.bottom_radius = 0.05
	tooth.height = 0.22
	tooth.radial_segments = 4
	var tooth_mat := StandardMaterial3D.new()
	tooth_mat.albedo_color = color.darkened(0.35) if is_hidden() else color.lightened(0.2)
	tooth_mat.metallic = 0.7
	tooth.material = tooth_mat
	for i in SNARE_TEETH:
		var spike := MeshInstance3D.new()
		spike.mesh = tooth
		var angle: float = TAU * i / SNARE_TEETH
		spike.position = Vector3(cos(angle), 0, sin(angle)) * size * 0.38 + Vector3(0, 0.11, 0)
		_teeth.add_child(spike)


## Cracks: closed = dark, a flicker just before they open, open = bright glow.
func _glow_crack() -> void:
	var glow: float = float(data.get("glow", 1.0)) * _glow_scale
	_floor_mat.emission_enabled = true
	if _picture == null:
		_floor_mat.emission = _floor_mat.albedo_color
	if not has_cycle() or is_dangerous():
		_floor_mat.emission_energy_multiplier = glow * (0.85 + 0.15 * sin(_time * 9.0))
		_floor_mat.albedo_color.v = 1.0
		return
	var at: float = fmod(_time, _period())
	var down: float = float(_cycle[0])
	var warn: bool = at >= down - WARN_TIME * 2.0
	_floor_mat.emission_energy_multiplier = glow * (0.5 + 0.4 * sin(_time * 50.0) if warn else 0.05)
	_floor_mat.albedo_color.v = 0.55 if warn else 0.3


## A pattern of zigzag cracks with a few branches (white on clear, tinted by the material).
static func crack_texture() -> Texture2D:
	if _crack_texture:
		return _crack_texture
	const SIDE: int = 32
	var image := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for line in 3:
		var at := Vector2(rng.randi_range(2, SIDE - 3), 0 if line % 2 == 0 else rng.randi_range(4, SIDE - 4))
		var heading: float = PI / 2.0 + rng.randf_range(-0.6, 0.6) if line % 2 == 0 else rng.randf_range(-0.5, 0.5)
		for step in 40:
			heading += rng.randf_range(-0.7, 0.7)
			at += Vector2.from_angle(heading)
			var x: int = clampi(int(at.x), 0, SIDE - 1)
			var y: int = clampi(int(at.y), 0, SIDE - 1)
			image.set_pixel(x, y, Color.WHITE)
			if step % 3 == 0:
				image.set_pixel(clampi(x + 1, 0, SIDE - 1), y, Color.WHITE)
			if at.x < 0 or at.y < 0 or at.x >= SIDE or at.y >= SIDE:
				break
	_crack_texture = ImageTexture.create_from_image(image)
	return _crack_texture


## A grid of thin cones on the patch.
func _build_spikes(color: Color) -> void:
	_spikes = Node3D.new()
	add_child(_spikes)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.09
	mesh.height = SPIKE_HEIGHT
	mesh.radial_segments = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.6
	var glow: float = float(data.get("glow", 0.0))
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	mesh.material = material
	var step: float = size / SPIKE_ROWS
	for x in SPIKE_ROWS:
		for z in SPIKE_ROWS:
			var spike := MeshInstance3D.new()
			spike.mesh = mesh
			spike.position = Vector3(-size / 2.0 + step * (x + 0.5), SPIKE_HEIGHT / 2.0, -size / 2.0 + step * (z + 0.5))
			_spikes.add_child(spike)
	_move_spikes()


## Down: hidden in the floor; a short shake just before they come out; up: out.
func _move_spikes() -> void:
	var at: float = fmod(_time, _period())
	var down: float = float(_cycle[0])
	if at >= down:
		_spikes.position.y = 0.0
	elif at >= down - WARN_TIME:
		_spikes.position.y = -SPIKE_HEIGHT * 0.75 + sin(_time * 60.0) * 0.03
	else:
		_spikes.position.y = -SPIKE_HEIGHT

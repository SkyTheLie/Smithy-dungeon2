class_name CrystalMirror
extends Node3D
## A crystal mirror of the Kristallkoloss (BossBrain attack "mirrors"; values: enemies.json, the
## boss's "mirrors"). It grows out of the floor in front of the boss (a rising crystal chime from
## where it grows, `grow` seconds; hits only count once it stands), facing the player.
## A shot of the player that flies into it bounces back at the player (Projectile asks
## reflect_shot): a bright ping, the mirror flashes, an enemy shot flies from the hit point at
## the player (`damage`, `speed` m/s). After `hits` reflections or `life` seconds it shatters
## (glass sound, sparks); when the boss dies, all of its mirrors shatter.

const GROUP: StringName = &"crystal_mirrors"
const THICKNESS: float = 0.12
const GROW := {"wave": "sine", "freq": 700, "slide": 1.8, "length": 0.5, "noise": 0.1, "vibrato": 0.3, "rise": 0.6, "fade": 2.0, "repeat": 2, "gap": 0.08, "repeat_pitch": 1.5}
const PING := {"wave": "sine", "freq": 2400, "slide": 0.9, "length": 0.25, "noise": 0.05, "vibrato": 0.2, "rise": 0.01, "fade": 3.0}

var boss: Enemy
var player: Player
var dungeon: Dungeon
## Width and height of the pane (metres); facing = flat normal towards the player.
var width: float = 1.4
var height: float = 2.2
var facing: Vector3 = Vector3.FORWARD

var _rules: Dictionary = {}
var _grow: float = 0.5
var _life: float = 7.0
var _hits_left: int = 4
var _time: float = 0.0
var _gone: bool = false
var _pane: MeshInstance3D
var _material: StandardMaterial3D
var _light: OmniLight3D
var _look_point: Vector3 = Vector3.ZERO


func setup(the_boss: Enemy, rules: Dictionary, look_at_point: Vector3) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	width = float(rules.get("width", 1.4))
	height = float(rules.get("height", 2.2))
	_grow = maxf(0.05, float(rules.get("grow", 0.5)))
	_life = float(rules.get("life", 7.0))
	_hits_left = maxi(1, int(rules.get("hits", 4)))
	_look_point = look_at_point


func _ready() -> void:
	add_to_group(GROUP)
	var flat: Vector3 = (_look_point - global_position) * Vector3(1, 0, 1)
	facing = flat.normalized() if flat.length() > 0.05 else Vector3.BACK
	global_basis = Basis.looking_at(-facing, Vector3.UP)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color(0.6, 0.9, 1.0, 0.45)
	_pane = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, height, THICKNESS)
	_pane.mesh = box
	_pane.material_override = _material
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pane.position.y = height / 2.0
	_pane.scale = Vector3(1.0, 0.02, 1.0)
	add_child(_pane)
	# Bright crystal edges.
	var edge_material := StandardMaterial3D.new()
	edge_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_material.albedo_color = Color(0.85, 1.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.06, height, THICKNESS * 1.3)
		edge.mesh = bar
		edge.material_override = edge_material
		edge.position = Vector3(side * width / 2.0, 0, 0)
		_pane.add_child(edge)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 0.9, 1.0)
	_light.light_energy = 0.6
	_light.omni_range = 3.0
	_light.position = Vector3(0, height * 0.6, 0.3)
	add_child(_light)
	AudioManager.play_stream_at(SoundSynth.make(GROW, "mirror_grow"), global_position + Vector3(0, 1.0, 0), dungeon.effects, randf_range(0.95, 1.05), -2.0)
	Fx.puff(dungeon.effects, global_position + Vector3(0, 0.3, 0), "spark", 1.0)
	create_tween().tween_property(_pane, "scale:y", 1.0, _grow).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## true once it stands (it reflects only then).
func standing() -> bool:
	return not _gone and _time >= _grow


func _physics_process(delta: float) -> void:
	_time += delta
	if _gone:
		return
	if boss == null or not is_instance_valid(boss) or not boss.alive or _time >= _life:
		shatter()
		return
	# A soft shimmer.
	_material.albedo_color.a = 0.4 + 0.08 * sin(_time * 5.0)


## The mirror (of any boss) that the way `from` → `to` of a shot with `ball_radius` runs into, or
## null. It must come from the front (the side facing the player).
static func reflect_shot(tree: SceneTree, from: Vector3, to: Vector3, ball_radius: float) -> CrystalMirror:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var mirror := node as CrystalMirror
		if mirror and mirror.standing() and mirror._crosses(from, to, ball_radius):
			return mirror
	return null


func _crosses(from: Vector3, to: Vector3, ball_radius: float) -> bool:
	var center: Vector3 = global_position
	var before: float = (from - center).dot(facing)
	var after: float = (to - center).dot(facing)
	var reach: float = ball_radius + THICKNESS * 0.5
	# Only from the front (the player's side), and only once it reaches the pane this step.
	if before < 0.0 or after > reach:
		return false
	var t: float = clampf((before - reach) / maxf(0.0001, before - after), 0.0, 1.0)
	var at: Vector3 = from.lerp(to, t)
	var right: Vector3 = facing.cross(Vector3.UP).normalized()
	var aside: float = absf((at - center).dot(right))
	var up: float = at.y - center.y
	return aside <= width / 2.0 + ball_radius and up >= -ball_radius and up <= height + ball_radius


## A shot hit it at `at`: it flies back at the player as an enemy shot.
func bounce(at: Vector3) -> void:
	var shot := EnemyShot.new()
	var aim: Vector3 = player.global_position + Vector3(0, 1.0, 0) - at
	shot.velocity = aim.normalized() * float(_rules.get("speed", 9.0))
	shot.player = player
	shot.damage = boss.hit_damage(int(_rules.get("damage", 1))) if is_instance_valid(boss) else 1
	shot.cause = "enemy:" + (boss.id if is_instance_valid(boss) else "crystal_colossus")
	dungeon.effects.add_child(shot)
	shot.global_position = at + facing * 0.3
	AudioManager.play_stream_at(SoundSynth.make(PING, "mirror_ping"), at, dungeon.effects, randf_range(0.9, 1.1), 0.0)
	Fx.puff(dungeon.effects, at, "spark", 0.8)
	_material.albedo_color = Color(1, 1, 1, 0.9)
	_light.light_energy = 2.5
	create_tween().tween_property(_light, "light_energy", 0.6, 0.3)
	_hits_left -= 1
	if _hits_left <= 0:
		shatter()


## It breaks: glass sound, sparks, gone.
func shatter() -> void:
	if _gone:
		return
	_gone = true
	remove_from_group(GROUP)
	if is_inside_tree() and dungeon:
		AudioManager.play_sound_at("ice_melt", global_position + Vector3(0, 1.0, 0), dungeon.effects, 1.2)
		for i in 3:
			Fx.puff(dungeon.effects, global_position + Vector3(0, 0.5 + i * 0.6, 0), "spark", 0.9)
	queue_free()

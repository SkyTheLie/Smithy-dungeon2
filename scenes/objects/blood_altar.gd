class_name BloodAltar
extends Node3D
## The Blutaltar in the sacrifice room (floors.json "sacrifice"), built as real 3D bodies with
## pixel textures cut from the PixelLab altar and basket (objects/altar3d/*.png): plinth, a block
## with runes, the top slab, a stone bowl on a stem, the knife lying beside it; before it the
## offering basket. The player talks to it with F (Controls.TALK): the bag opens in altar mode,
## where he cuts himself (a whole heart) or gives loot. Only the bodies, the light and the little
## shows live here; the rules (favour, secret threshold, rewards) are in DungeonExtraRooms.
## What the player gave stays visible until the threshold is reached:
##   - blood rises in the bowl (only blood); near the threshold it runs over the edge (drips);
##   - the loot heap grows in the basket (only loot; always the same heap, not the pieces given);
## Both move smoothly to their new level. When the altar takes the offering (clear) both sink
## away, so the player starts anew. Faces are unshaded (the room is dark) and tinted per side
## (top light, front middle, sides darker), so the bodies still look solid. Built in code.

const TEXTURES: String = "res://assets/sprites/objects/altar3d/"
## Sizes in metres (width x height x depth) and heights of the parts.
const PLINTH := Vector3(1.32, 0.17, 0.82)
const BODY := Vector3(1.16, 0.43, 0.66)
const SLAB := Vector3(1.30, 0.22, 0.80)
const TOP: float = 0.82
const STEM_RADIUS: float = 0.17
const STEM_HEIGHT: float = 0.11
const CUP_TOP: float = 0.32
const CUP_BOTTOM: float = 0.21
const CUP_HEIGHT: float = 0.2
## Where the bowl stands on the slab (a little left, like in the picture) and the knife.
const BOWL_X: float = -0.2
const KNIFE_AT := Vector3(0.38, TOP + 0.004, 0.12)
const KNIFE_SIZE := Vector2(0.5, 0.16)
## The offering basket: where it stands (before the altar, a little to the side), its size.
const BASKET_AT := Vector3(0.75, 0, 0.95)
const BASKET := Vector3(0.68, 0.42, 0.46)
const BASKET_BASE: float = 0.06
const RIM_HEIGHT: float = 0.08
## The loot heap: the heaped top of the PixelLab basket (altar3d/loot_heap.png), standing in the
## basket and turning to the camera; how wide it is, how far its foot stays under the rim when
## full, how far its top stays under the rim when empty.
const HEAP_WIDTH: float = 0.52
const HEAP_SUNK_FULL: float = 0.07
const HEAP_SUNK_EMPTY: float = 0.02
## Light per side of a body (unshaded faces): top, front/back, left/right.
const SHADE_TOP: float = 1.12
const SHADE_FRONT: float = 0.98
const SHADE_SIDE: float = 0.8
const TINT := Color(0.95, 0.93, 0.95)
const BLOOD_COLOR := Color(0.62, 0.03, 0.04)
const INSIDE_COLOR := Color(0.1, 0.07, 0.1)
## From this part of the threshold on the bowl runs over / the basket is heaped full.
const OVERFLOW_AT: float = 0.85
## How fast blood and heap move to their new level (per second).
const LEVEL_SPEED: float = 1.6
## Stages of bowl and basket (fill_stage / basket_stage: 0 = empty, STAGES - 1 = over / heaped).
const STAGES: int = 5
## Light in the bowl: energy with no favour and at the threshold; how far it shines.
const GLOW_MIN: float = 0.35
const GLOW_MAX: float = 2.4
const GLOW_RANGE: float = 4.5
const GLOW_COLOR := Color(0.9, 0.12, 0.08)
## Size of the red burst (metres) per reward tier.
const BURST_SIZE: Dictionary = {"small": 0.9, "medium": 1.4, "large": 2.2}
## The solid block the player cannot walk through (the altar).
const BLOCK := Vector3(1.3, 0.9, 0.8)

var fill_stage: int = 0
var basket_stage: int = 0
var _blood: MeshInstance3D
var _blood_mesh: CylinderMesh
var _drips: Node3D
var _heap: Sprite3D
var _heap_height: float = 0.0
var _light: OmniLight3D
var _blood_level: float = 0.0
var _blood_goal: float = 0.0
var _heap_level: float = 0.0
var _heap_goal: float = 0.0
var _glow: float = GLOW_MIN
var _time: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	_build_altar()
	_build_basket()
	_add_block(BLOCK, Vector3(0, BLOCK.y / 2.0, 0))
	_add_block(BASKET, BASKET_AT + Vector3(0, BASKET.y / 2.0, 0))
	_light = OmniLight3D.new()
	_light.light_color = GLOW_COLOR
	_light.omni_range = GLOW_RANGE
	_light.position = Vector3(BOWL_X, TOP + 0.5, 0.3)
	add_child(_light)
	set_fill(0.0, 0.0, 0.0)
	_apply_levels()


# --- Building --------------------------------------------------------------------

func _build_altar() -> void:
	var plinth: Texture2D = _texture("plinth")
	_box(PLINTH, Vector3(0, PLINTH.y / 2.0, 0), plinth, plinth, _texture("slab_top"))
	_box(BODY, Vector3(0, PLINTH.y + BODY.y / 2.0, 0), _texture("body_front"), _texture("body_side"), null)
	var slab: Texture2D = _texture("slab")
	_box(SLAB, Vector3(0, TOP - SLAB.y / 2.0, 0), slab, slab, _texture("slab_top"))
	# The bowl: a stem, an open cup (seen from inside too), a dark inside.
	var stem := CylinderMesh.new()
	stem.top_radius = STEM_RADIUS * 0.8
	stem.bottom_radius = STEM_RADIUS
	stem.height = STEM_HEIGHT
	stem.radial_segments = 16
	_add_mesh(stem, Vector3(BOWL_X, TOP + STEM_HEIGHT / 2.0, 0), _material(_texture("bowl_stem"), SHADE_FRONT, Vector3(3, 1, 1)))
	var cup := CylinderMesh.new()
	cup.top_radius = CUP_TOP
	cup.bottom_radius = CUP_BOTTOM
	cup.height = CUP_HEIGHT
	cup.radial_segments = 20
	cup.cap_top = false
	var cup_material := _material(_texture("bowl"), SHADE_FRONT, Vector3(3, 1, 1))
	cup_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh(cup, Vector3(BOWL_X, _cup_floor() + CUP_HEIGHT / 2.0, 0), cup_material)
	var inside := CylinderMesh.new()
	inside.top_radius = CUP_BOTTOM - 0.01
	inside.bottom_radius = CUP_BOTTOM - 0.01
	inside.height = 0.01
	inside.radial_segments = 20
	_add_mesh(inside, Vector3(BOWL_X, _cup_floor() + 0.01, 0), _flat(INSIDE_COLOR))
	# The blood: a disc that rises and grows with the cup's slope.
	_blood_mesh = CylinderMesh.new()
	_blood_mesh.height = 0.012
	_blood_mesh.radial_segments = 20
	_blood = _add_mesh(_blood_mesh, Vector3(BOWL_X, _cup_floor(), 0), _flat(BLOOD_COLOR))
	# Running over: drips down the front of the slab and a puddle on it.
	_drips = Node3D.new()
	add_child(_drips)
	var drip_material := _flat(BLOOD_COLOR.darkened(0.15))
	for drip: Array in [[-0.08, 0.34], [0.03, 0.22], [0.11, 0.42], [-0.16, 0.16]]:
		var length: float = float(drip[1])
		var strip := BoxMesh.new()
		strip.size = Vector3(0.035, length, 0.01)
		_add_mesh(strip, Vector3(BOWL_X + float(drip[0]), TOP - length / 2.0 + 0.005, SLAB.z / 2.0 + 0.006), drip_material, _drips)
	var pool := BoxMesh.new()
	pool.size = Vector3(0.3, 0.008, SLAB.z / 2.0 - 0.05)
	_add_mesh(pool, Vector3(BOWL_X, TOP + 0.004, SLAB.z / 4.0 + 0.03), drip_material, _drips)
	# The knife lying beside the bowl.
	var knife := QuadMesh.new()
	knife.size = KNIFE_SIZE
	var knife_material := _material(_texture("knife"), SHADE_TOP, Vector3.ONE)
	knife_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	knife_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var blade := _add_mesh(knife, KNIFE_AT, knife_material)
	blade.rotation = Vector3(-PI / 2.0, 0.0, 0.0)


## The offering basket: a base, four woven walls with a rim (seen from inside too), a dark floor
## and the loot heap that rises inside.
func _build_basket() -> void:
	var basket := Node3D.new()
	basket.position = BASKET_AT
	add_child(basket)
	var base: Texture2D = _texture("basket_base")
	_box(Vector3(BASKET.x, BASKET_BASE, BASKET.z), Vector3(0, BASKET_BASE / 2.0, 0), base, base, base, basket)
	var wall_height: float = BASKET.y - BASKET_BASE - RIM_HEIGHT
	_walls(basket, Vector3(BASKET.x, wall_height, BASKET.z), BASKET_BASE + wall_height / 2.0, _texture("basket_weave"))
	_walls(basket, Vector3(BASKET.x + 0.04, RIM_HEIGHT, BASKET.z + 0.04), BASKET.y - RIM_HEIGHT / 2.0, _texture("basket_rim"))
	var bottom := QuadMesh.new()
	bottom.size = Vector2(BASKET.x, BASKET.z)
	var bottom_mesh := _add_mesh(bottom, Vector3(0, BASKET_BASE + 0.01, 0), _flat(INSIDE_COLOR), basket)
	bottom_mesh.rotation.x = -PI / 2.0
	var heap_texture: Texture2D = _texture("loot_heap")
	_heap_height = HEAP_WIDTH * heap_texture.get_height() / float(heap_texture.get_width())
	_heap = Fx.billboard(heap_texture, _heap_height)
	_heap.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_heap.modulate = TINT
	basket.add_child(_heap)


## Four walls of a box (no top, no bottom), `size` outside, centred at height `y`; both sides seen.
func _walls(parent: Node3D, size: Vector3, y: float, texture: Texture2D) -> void:
	var sides: Array = [
		[Vector3(0, y, size.z / 2.0), 0.0, size.x, SHADE_FRONT],
		[Vector3(0, y, -size.z / 2.0), PI, size.x, SHADE_FRONT],
		[Vector3(size.x / 2.0, y, 0), PI / 2.0, size.z, SHADE_SIDE],
		[Vector3(-size.x / 2.0, y, 0), -PI / 2.0, size.z, SHADE_SIDE],
	]
	for side: Array in sides:
		var quad := QuadMesh.new()
		quad.size = Vector2(float(side[2]), size.y)
		var material := _material(texture, float(side[3]), Vector3.ONE)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var face := _add_mesh(quad, side[0], material, parent)
		face.rotation.y = float(side[1])


## A box of quads: `front` on front and back, `side` left and right, `top` on top (null = none).
## Each side its own light (SHADE_*); the top repeats its small stone patch.
func _box(size: Vector3, centre: Vector3, front: Texture2D, side: Texture2D, top: Texture2D, parent: Node3D = self) -> void:
	var faces: Array = [
		[front, Vector3(0, 0, size.z / 2.0), Vector3.ZERO, Vector2(size.x, size.y), SHADE_FRONT, false],
		[front, Vector3(0, 0, -size.z / 2.0), Vector3(0, PI, 0), Vector2(size.x, size.y), SHADE_FRONT, false],
		[side, Vector3(size.x / 2.0, 0, 0), Vector3(0, PI / 2.0, 0), Vector2(size.z, size.y), SHADE_SIDE, false],
		[side, Vector3(-size.x / 2.0, 0, 0), Vector3(0, -PI / 2.0, 0), Vector2(size.z, size.y), SHADE_SIDE, false],
	]
	if top:
		faces.append([top, Vector3(0, size.y / 2.0, 0), Vector3(-PI / 2.0, 0, 0), Vector2(size.x, size.z), SHADE_TOP, true])
	for face: Array in faces:
		var quad := QuadMesh.new()
		quad.size = face[3]
		var tile := Vector3.ONE
		if bool(face[5]):
			tile = Vector3(maxf(1.0, roundf(size.x / 0.45)), maxf(1.0, roundf(size.z / 0.45)), 1.0)
		var mesh := _add_mesh(quad, centre + face[1], _material(face[0], float(face[4]), tile), parent)
		mesh.rotation = face[2]


func _add_block(size: Vector3, centre: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = RoomBuilder.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)
	add_child(body)


func _add_mesh(mesh: Mesh, at: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Unshaded pixel material: the texture, darkened by `shade` (the side's light) and TINT.
func _material(texture: Texture2D, shade: float, tile: Vector3) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	material.albedo_color = Color(TINT.r * shade, TINT.g * shade, TINT.b * shade)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_scale = tile
	return material


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


static func _texture(file: String) -> Texture2D:
	return load(TEXTURES + file + ".png") as Texture2D


static func _cup_floor() -> float:
	return TOP + STEM_HEIGHT


# --- Filling ---------------------------------------------------------------------

## Each 0..1 as a part of the secret threshold: `blood` fills the bowl, `loot` the basket, `whole`
## (both) makes the light grow. No number is shown; the levels move there smoothly.
func set_fill(blood: float, loot: float, whole: float) -> void:
	_glow = lerpf(GLOW_MIN, GLOW_MAX, clampf(whole, 0.0, 1.0))
	fill_stage = _stage(blood)
	basket_stage = _stage(loot)
	_blood_goal = clampf(blood / OVERFLOW_AT, 0.0, 1.0)
	_heap_goal = clampf(loot / OVERFLOW_AT, 0.0, 1.0)


## Stage 0..STAGES-1 for a part 0..1: 0 = nothing, the last one from OVERFLOW_AT on.
static func _stage(part: float) -> int:
	if part <= 0.0:
		return 0
	if part >= OVERFLOW_AT:
		return STAGES - 1
	return mini(1 + int(part / OVERFLOW_AT * (STAGES - 2)), STAGES - 2)


## Blood disc and heap at their current levels (0..1).
func _apply_levels() -> void:
	_blood.visible = _blood_level > 0.01
	var radius: float = lerpf(CUP_BOTTOM, CUP_TOP, _blood_level) - 0.015
	_blood_mesh.top_radius = radius
	_blood_mesh.bottom_radius = radius
	_blood.position.y = _cup_floor() + 0.015 + _blood_level * (CUP_HEIGHT - 0.03)
	_drips.visible = fill_stage == STAGES - 1 and _blood_level > 0.95
	_heap.visible = _heap_level > 0.01
	# The heap rises out of the basket: empty = just under the rim, full = heaped above it.
	var low: float = BASKET.y - HEAP_SUNK_EMPTY - _heap_height / 2.0
	var high: float = BASKET.y - HEAP_SUNK_FULL + _heap_height / 2.0
	_heap.position.y = lerpf(low, high, _heap_level)


## The altar took the offering: bowl and basket empty again (a red puff over the basket).
func clear(effects: Node3D) -> void:
	if basket_stage > 0:
		Fx.colored_ball("blood", Color(1.0, 0.55, 0.5), Color(0.7, 0.05, 0.05))
		Fx.puff(effects, global_position + BASKET_AT + Vector3(0, BASKET.y, 0), "blood", 0.8)
	set_fill(0.0, 0.0, 0.0)


## Blood or loot was taken: the light flares up for a moment.
func flare() -> void:
	_pulse = 1.0


## The threshold was reached: a red burst over the bowl, bigger for a bigger reward tier
## ("small", "medium", "large").
func burst(effects: Node3D, tier: String = "small") -> void:
	var size: float = float(BURST_SIZE.get(tier, 1.2))
	_pulse = size * 1.6
	Fx.colored_ball("blood", Color(1.0, 0.55, 0.5), Color(0.7, 0.05, 0.05))
	Fx.puff(effects, global_position + Vector3(BOWL_X, TOP + CUP_HEIGHT, 0), "blood", size)


func _process(delta: float) -> void:
	_time += delta
	_pulse = maxf(0.0, _pulse - delta * 1.5)
	_light.light_energy = _glow * (0.9 + 0.1 * sin(_time * 2.2)) + _pulse
	if is_equal_approx(_blood_level, _blood_goal) and is_equal_approx(_heap_level, _heap_goal):
		return
	_blood_level = move_toward(_blood_level, _blood_goal, LEVEL_SPEED * delta)
	_heap_level = move_toward(_heap_level, _heap_goal, LEVEL_SPEED * delta)
	_apply_levels()

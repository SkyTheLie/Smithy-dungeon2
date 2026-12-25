class_name Rock
extends StaticBody3D
## A rock in a room (Smithy rock picture as a billboard). Blocks walking and fireballs; a bomb
## blows it up. Ice rocks (melt_hits > 0) melt after that many fireballs (Dungeon.melt_rock).

## Taller than the shots fly (about 1.3 m), so nobody shoots over a rock.
const HEIGHT: float = 1.9
const RADIUS: float = 0.55

var texture_path: String = ""
## Ice rock (floors.json theme "rock_melt"): so many fireballs melt it (0 = it does not melt).
var melt_hits: int = 0
var _sprite: Sprite3D


func _ready() -> void:
	collision_layer = RoomBuilder.LAYER_ROCKS
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS
	cylinder.height = HEIGHT
	shape.shape = cylinder
	shape.position.y = HEIGHT / 2.0
	add_child(shape)
	Fx.shadow(self, RADIUS * 1.6)
	var texture := load(texture_path) as Texture2D
	if texture:
		var sprite := Fx.billboard(texture, HEIGHT)
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.shaded = true
		sprite.position.y = HEIGHT / 2.0
		add_child(sprite)
		_sprite = sprite


## A fireball hits an ice rock: it melts a bit (smaller, see-through). true when it is gone.
func melt() -> bool:
	if melt_hits <= 0:
		return false
	melt_hits -= 1
	if _sprite:
		var left: float = float(melt_hits + 1) / float(melt_hits + 2)
		_sprite.scale = Vector3(1.0, left, 1.0)
		_sprite.position.y = HEIGHT * left / 2.0
		_sprite.modulate.a = 0.5 + 0.5 * left
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		_sprite.transparent = true
	return melt_hits <= 0

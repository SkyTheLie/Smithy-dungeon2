extends "res://assets/_reference/_lib/base_test.gd"
## Small leftovers (2026-11-28): Egon asks before an expensive lever pull that leaves little in the
## box (shop.json lever_confirm_below); Alt shows what everything in the stash is worth; shots can
## differ in shape too (settings, enemies.json shot_colors "shape"); the Glutschlund has the
## burning room and flame vents.

var meta: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("admin_give_loot", "rat_fur")
	meta.call("admin_give_loot", "rat_fur")
	# Alt: the total of the stash (two furs).
	var board: Object = script("res://scenes/shop/item_board.gd").new()
	board.set("pieces", meta.call("stash"))
	var goods: Script = script("res://scripts/systems/shop_goods.gd")
	var one: int = int(goods.call("sell_price", (meta.call("stash") as Array)[0]))
	check_eq(board.call("total_sell_value"), one * 2, "Alt: everything together")
	board.free()

	# Lever question: free pulls and full boxes never ask; a pull that leaves little does.
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	check(String(shop.call("lever_warning")).is_empty(), "the free pull asks nothing")
	meta.call("pull_lever", _rng())
	var price: int = int(meta.call("lever_price"))
	check(price > 0, "the second pull costs gold")
	meta.call("admin_set_box", price + 15)
	check(String(shop.call("lever_warning")).contains("Gold"), "little left afterwards: Egon asks")
	meta.call("admin_set_box", price + 1000)
	check(String(shop.call("lever_warning")).is_empty(), "plenty of gold: no question")
	shop.queue_free()
	await process_frame

	# Shot shapes for colour blindness.
	var shot: Script = script("res://scenes/actors/enemy_shot.gd")
	var layout: Script = script("res://scripts/core/window_layout.gd")
	layout.call("set_setting", "ui", "shot_shapes", false)
	check_eq(shot.call("ball_kind", 3), "shot_3", "normally: only the colour")
	layout.call("set_setting", "ui", "shot_shapes", true)
	check_eq(shot.call("ball_kind", 3), "shot_3_diamond", "with shapes: 1½ is a diamond")
	var diamond: Image = (shot.call("ball_for", 3) as Texture2D).get_image()
	var ball: Image = (shot.call("ball_for", 2) as Texture2D).get_image()
	var size: int = diamond.get_width()
	check(diamond.get_pixel(1, size / 2).a > 0.5 and diamond.get_pixel(2, 2).a < 0.5, "the diamond has corners at the sides, none at the corners")
	check(ball.get_pixel(size / 2, 1).a > 0.5, "the ball is round")
	check(shot.call("ball_kind", 1) != shot.call("ball_kind", 5), "every step its own shape")
	layout.call("set_setting", "ui", "shot_shapes", false)

	# Glutschlund: burning rooms and flame vents are in.
	var content: Script = script("res://scripts/core/content.gd")
	var floors: Array = content.call("floors", "vulkan")
	check(floors.any(func(f: Dictionary) -> bool: return float(f.get("fire_floor_chance", 0.0)) > 0.0), "burning rooms on deeper Glutschlund floors")
	var themes: Dictionary = (content.call("get_file", "floors") as Dictionary)["themes"]
	check((themes["magmakammer"]["hazards"] as Array).any(func(h: Array) -> bool: return String(h[0]) == "flame_vent"), "flame vents in the Magmakammer")


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	return rng

extends "res://assets/_reference/_lib/base_test.gd"
## Egon's backpack show (EgonScenes.run_backpack_tour): due only after his first tour, with a
## backpack in the stash and none attached yet (not if the player attached one alone, not twice).
## In the real shop his hand drags the backpack from the stash onto the bag: afterwards it is
## attached, not in the stash any more, the shop works again. Learning a backpack skill in the
## open shop starts the show at once.

var meta: Script
var game: Node


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	game = root.get_node("Game")
	_rules()
	await _show_in_shop()
	await _after_skill()


func _rules() -> void:
	meta.call("start_new")
	meta.call("give_piece", {"id": "kraeutertasche", "backpack": true})
	check(not meta.call("backpack_tour_due"), "before Egon's first tour: no backpack show")
	meta.call("finish_tutorial")
	check(meta.call("backpack_tour_due"), "a backpack in the stash, none attached: the show is due")
	check(meta.call("attach_backpack_anywhere", meta.call("first_backpack_index")), "the player attaches it alone")
	check(not meta.call("backpack_tour_due"), "already attached one: no show needed")
	meta.call("start_new")
	meta.call("finish_tutorial")
	check(not meta.call("backpack_tour_due"), "no backpack: no show")
	meta.call("give_piece", {"id": "kraeutertasche", "backpack": true})
	meta.call("finish_backpack_tour")
	check(not meta.call("backpack_tour_due"), "shown once: never again")


## The real shop: Egon talks, his hand drags the backpack onto the bag.
func _show_in_shop() -> void:
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("give_piece", {"id": "kraeutertasche", "backpack": true})
	game.call("to_shop")
	await wait_until(func() -> bool: return not game.call("is_changing"), 2.0)
	check(await wait_until(func() -> bool: return current_scene != null and current_scene.name == "Shop" and current_scene.is_node_ready(), 3.0), "the shop opens")
	var shop: Node = current_scene
	check(await wait_until(func() -> bool: return bool(shop.get("_locked")), 2.0), "Egon's show starts and locks the shop")
	check((shop.call("get_inventory_tab") as Control).visible, "the Inventar tab shows")
	check(await _click_until(func() -> bool: return not meta.call("backpack_tour_due") and not shop.get("_locked"), 40.0), "the show ends and the shop works again")
	check_eq((meta.call("backpacks") as Array).size(), 1, "the backpack is attached to the bag")
	check_eq(meta.call("first_backpack_index"), -1, "and not in the stash any more")


## Learning the backpack skill in the open shop: the show starts right away.
func _after_skill() -> void:
	meta.call("start_new")
	meta.call("finish_tutorial")
	game.call("to_shop")
	await wait_until(func() -> bool: return not game.call("is_changing"), 2.0)
	check(await wait_until(func() -> bool: return current_scene != null and current_scene.name == "Shop" and current_scene.is_node_ready() and not current_scene.get("_locked"), 3.0), "the shop opens without a show")
	var shop: Node = current_scene
	meta.call("give_piece", {"id": "kraeutertasche", "backpack": true})
	var window: Node = shop.call("get_skill_window")
	window.call("open")
	window.emit_signal("learned", "rucksack")
	check(bool(shop.get("_locked")) and not (window as Control).visible, "after the skill: the skill window closes, Egon shows the backpack")
	check(await _click_until(func() -> bool: return not meta.call("backpack_tour_due") and not shop.get("_locked"), 40.0), "the show ends")
	check_eq((meta.call("backpacks") as Array).size(), 1, "attached")


func _click_until(condition: Callable, max_seconds: float) -> bool:
	var waited: float = 0.0
	while not condition.call():
		if waited >= max_seconds:
			return false
		var press := InputEventAction.new()
		press.action = "ui_accept"
		press.pressed = true
		Input.parse_input_event(press)
		var release := InputEventAction.new()
		release.action = "ui_accept"
		Input.parse_input_event(release)
		for i in 12:
			await physics_frame
		waited += 12.0 / 60.0
	return true

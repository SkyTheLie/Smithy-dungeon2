extends "res://assets/_reference/_lib/base_test.gd"
## Egon's speech bubble in the shop (SpeechBubble): a bark shows and goes away by itself
## (shop.json bubble), a click or the X closes it at once; lines that wait (speak) stay until
## the click; the shop uses the bubble and no longer a fixed speech window.


func run() -> void:
	var bubble: Control = script("res://scenes/story/speech_bubble.gd").new()
	bubble.set("anchor", Vector2(400, 300))
	bubble.set("tail_target", Vector2(420, 250))
	root.add_child(bubble)
	await process_frame
	bubble.call("bark", "Ein Händler!")
	check(bubble.visible, "a bark shows the bubble")
	await process_frame
	check(bubble.position.x + bubble.size.x <= 400.5 and bubble.position.y + bubble.size.y <= 300.5, "it grows up and left from its anchor")
	var rules: Dictionary = script("res://scripts/core/content.gd").call("get_file", "shop").get("bubble", {})
	check(float(rules.get("seconds", 0.0)) > 0.0, "shop.json bubble: seconds")
	check(await wait_until(func() -> bool: return not bubble.visible, float(rules.get("seconds", 4.0)) + 3.0), "the bark goes away by itself")
	bubble.call("bark", "Noch einmal.")
	var close: Button = bubble.find_child("Close", true, false)
	check(close != null, "the bubble has an X")
	close.emit_signal("pressed")
	check(not bubble.visible, "the X closes it")
	bubble.call("bark", "Und noch einmal.")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	bubble.call("_gui_input", click)
	check(not bubble.visible, "a click on the bubble closes it")
	bubble.queue_free()
	await process_frame
	# The shop speaks in the bubble.
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	await process_frame
	check(shop.call("get_dialog").get_script() == script("res://scenes/story/speech_bubble.gd"), "the shop uses the speech bubble")
	shop.queue_free()
	await process_frame

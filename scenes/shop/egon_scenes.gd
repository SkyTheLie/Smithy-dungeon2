class_name EgonScenes
extends Node
## Egon's scenes in his shop, split off from MerchantShop so that file stays readable. The shop
## makes one as its child (MerchantShop.egon) and starts a scene when the shop opens:
##   - run_tutorial: his tour on the first visit (lever, goods, gifts, dressing, money, board);
##   - run_potion_tour: the potion show after the second death;
##   - run_ruby: he takes the ruby after the rope of the first boss and gives a relic;
##   - run_backpack_tour: the first backpack lies in the stash: his hand drags it onto the bag.
## Also used by the shop itself: say (Egon speaks story.json lines) and fly_to_egon (a picture
## flies into his hands, e.g. a quest stone).
## These scenes are a part of the shop: they use its own members (the ones with "_") directly.

var shop: MerchantShop
## Pulsing gold frames around what Egon explains (tour).
var _spotlights: Array[Control] = []
var _spot_tween: Tween


func setup(the_shop: MerchantShop) -> void:
	shop = the_shop


## The shop is locked while Egon talks; only his scene goes on.
func _begin() -> void:
	shop._locked = true
	shop._menu_button.hide()
	shop._dungeons_button.hide()
	shop._skills_button.hide()
	shop._quests_button.hide()


## The scene is over: the shop works again.
func _finish() -> void:
	shop._dialog.hide()
	shop._locked = false
	shop._menu_button.show()
	shop._dungeons_button.show()
	shop._skills_button.show()
	shop._quests_button.show()
	shop._refresh()


# --- Egon's tour (first visit) ---------------------------------------------------------

func run_tutorial() -> void:
	_begin()
	shop._show_tab("equipment")
	await get_tree().create_timer(MerchantShop.FADE_TIME, false).timeout
	var table_panel: Control = shop._table_panel
	var inventory_panel: Control = shop._stash_panel
	if not await _explain("tutorial_welcome", [table_panel]):
		return
	if not await _explain("tutorial_lever", [shop._lever]):
		return
	shop._dialog.hide()
	await shop._pull_lever("tutorial")
	shop._locked = true
	if not is_inside_tree() or not await _explain("tutorial_goods", [table_panel]):
		return
	if not await _explain("tutorial_chances", [shop._chance_bar]):
		return
	if not await _explain("tutorial_reroll", [shop._lever, shop._lever_price]):
		return
	var gifts: Array = (Content.shop().get("tutorial", {}) as Dictionary).get("gifts", [])
	var gift_cells: Array[int] = []
	var table: Array[Dictionary] = MetaState.table()
	for i in table.size():
		if not table[i].is_empty() and gifts.has(String(table[i]["id"])):
			gift_cells.append(i)
			shop._table_board.set_glow(i, true)
	if not await say("tutorial_gifts"):
		return
	# Egon buys them: one after the other into the inventory.
	for cell: int in gift_cells:
		shop._table_board.set_glow(cell, false)
		var from: Rect2 = shop._table_board.rect_of(cell)
		var icon: Texture2D = ShopSlot.icon_of_piece(table[cell])
		MetaState.buy(cell, true)
		AudioManager.play_sound("buy")
		shop._refresh()
		await shop._fly(icon, from, shop._stash_rect(_stash_index(String(table[cell]["id"]))))
		if not is_inside_tree():
			return
	if not await _explain("tutorial_bag", [inventory_panel]):
		return
	if not await _explain("tutorial_dress", [shop._hero]):
		return
	# … and puts them on: every gift from the inventory onto its place.
	for id: Variant in gifts:
		var index: int = _stash_index(String(id))
		if index >= 0:
			await shop._equip_animated(index)
			if not is_inside_tree():
				return
	if not await _explain("tutorial_equip", [shop._hero, inventory_panel]):
		return
	# A little start money: it goes into the box.
	MetaState.gift_gold(int((Content.shop().get("tutorial", {}) as Dictionary).get("gold", 0)))
	AudioManager.play_sound("coin")
	shop._refresh()
	if not await _explain("tutorial_money", [shop._box_panel]):
		return
	if not await _explain("tutorial_box", [shop._box_panel]):
		return
	if not await _explain("tutorial_sell", [shop._table_panel]):
		return
	shop._skills_button.show()
	shop._quests_button.show()
	if not await _explain("tutorial_skills", [shop._skills_button]):
		return
	shop._dungeons_button.show()
	if not await _explain("tutorial_dungeon", [shop._dungeons_button]):
		return
	MetaState.finish_tutorial()
	shop._dialog.hide()
	shop._locked = false
	shop._menu_button.show()
	# Off you go: the board opens and stays open.
	shop._board.open(true)


# --- Egon's potion show (after the second death) ---------------------------------------

func run_potion_tour() -> void:
	_begin()
	shop._show_tab("equipment")
	await get_tree().create_timer(MerchantShop.FADE_TIME, false).timeout
	if not is_inside_tree() or not await _explain("potion_worried", []):
		return
	if not await _explain("potion_lever", [shop._lever]):
		return
	shop._dialog.hide()
	await shop._pull_lever("potion")
	shop._locked = true
	if not is_inside_tree():
		return
	var cell: int = -1
	var table: Array[Dictionary] = MetaState.table()
	for i in table.size():
		if ShopGoods.is_potion(table[i]):
			cell = i
			shop._table_board.set_glow(i, true)
	if not await say("potion_gift"):
		return
	if cell >= 0:
		# Egon buys it for you (free) and it lands in the inventory.
		shop._table_board.set_glow(cell, false)
		var from: Rect2 = shop._table_board.rect_of(cell)
		var icon: Texture2D = ShopSlot.icon_of_piece(table[cell])
		MetaState.buy(cell, true)
		MetaState.unlock_potions()
		AudioManager.play_sound("buy")
		shop._refresh()
		var index: int = _stash_index(String(table[cell]["id"]), true)
		if index >= 0:
			await shop._fly(icon, from, shop._stash_rect(index))
	MetaState.unlock_potions()
	shop._refresh()
	if not is_inside_tree() or not await _explain("potion_slot", [shop._hero.get_potion_row()]):
		return
	# … and puts it into the potion place under the hero.
	var potion_index: int = _stash_index(String(Content.potions().get("tour_potion", "")), true)
	if potion_index >= 0:
		await shop._equip_animated(potion_index)
		if not is_inside_tree():
			return
	_spotlight([shop._hero.get_potion_row()])
	if not await say("potion_drink", Controls.binding_name(Controls.POTION)):
		return
	_spotlight([])
	_finish()


# --- Egon's ruby (after the rope of the first boss) -----------------------------------

func run_ruby() -> void:
	_begin()
	await get_tree().create_timer(MerchantShop.FADE_TIME, false).timeout
	if not is_inside_tree():
		return
	var index: int = MetaState.ruby_index()
	if index < 0:
		if not await say("ruby_missing"):
			return
	else:
		shop._stash_board.set_glow(index, true)
		if not await say("ruby_found"):
			return
		shop._stash_board.set_glow(index, false)
		var icon: Texture2D = ShopSlot.icon_of_piece(MetaState.stash()[index])
		var from: Vector2 = shop._stash_rect(index).position
		MetaState.deliver_ruby()
		shop._refresh()
		await fly_to_egon(icon, from)
		if not is_inside_tree() or not await say("ruby_taken"):
			return
		# His thanks: a relic for a few runs (meta.json ruby_quest reward_relic), it shines in the stash.
		var gift: int = _gift_index(String(MetaState.ruby_reward().get("id", "")))
		if gift >= 0:
			shop._stash_board.set_glow(gift, true)
			if not await say("ruby_reward"):
				return
			shop._stash_board.set_glow(gift, false)
	_finish()


# --- Egon's backpack show (the first backpack lies in the stash) -----------------------

## Egon's glove (icon_hand: the fingertip at HAND_TIP of the 16 px picture).
const HAND_ICON: String = "res://assets/ui/kit/icon_hand.png"
const HAND_TIP := Vector2(4, 0)
const HAND_MOVE_TIME: float = 0.6
const HAND_DRAG_TIME: float = 1.0


## The first backpack shines in the stash, Egon tells what it is for, then his hand takes it and
## drags it slowly onto the edge of the bag (tab Inventar), where it stays attached; he explains
## moving, turning and taking it off. Starts on opening the shop, after learning a skill or a
## trade that brought the first backpack (MetaState.backpack_tour_due).
func run_backpack_tour() -> void:
	_begin()
	shop._skill_window.hide()
	shop._board.hide()
	shop._quest_window.hide()
	shop._contract_window.hide()
	shop._notes_window.hide()
	shop._show_tab("inventory")
	await get_tree().create_timer(MerchantShop.FADE_TIME, false).timeout
	var index: int = MetaState.first_backpack_index()
	if not is_inside_tree() or index < 0:
		if is_inside_tree():
			_finish()
		return
	shop._stash_board.set_glow(index, true)
	if not await say("backpack_new"):
		return
	shop._stash_board.set_glow(index, false)
	if not await _explain("backpack_drag", [shop._stash_panel, shop._backpack_board]):
		return
	shop._dialog.hide()
	await _drag_backpack(MetaState.first_backpack_index())
	if not is_inside_tree():
		return
	MetaState.finish_backpack_tour()
	if not await _explain("backpack_done", [shop._backpack_board]):
		return
	_finish()


## Egon's hand comes to the backpack on stash place `index`, takes it and drags it onto the first
## free spot at the bag (BagLayout.first_spot); there it is attached (MetaState.attach_backpack).
func _drag_backpack(index: int) -> void:
	if index < 0:
		return
	var piece: Dictionary = MetaState.stash()[index]
	var id: String = String(piece.get("id", ""))
	var spot: Dictionary = BagLayout.first_spot(MetaState.backpacks(), id)
	if spot.is_empty():
		return
	var at := Vector2i(int(spot["x"]), int(spot["y"]))
	var rot: bool = bool(spot["rot"])
	var from: Rect2 = shop._stash_rect(index)
	var to: Rect2 = shop._backpack_board.global_rect_of(at, BagLayout.turned(BagLayout.backpack_size(id), rot))
	var hand := TextureRect.new()
	hand.texture = load(HAND_ICON) as Texture2D
	hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand.z_index = 31
	shop._frame.add_child(hand)
	# From Egon's side to the backpack.
	hand.global_position = from.get_center() + Vector2(60, 40) - HAND_TIP
	var come := create_tween()
	come.tween_property(hand, "global_position", from.get_center() - HAND_TIP, HAND_MOVE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await come.finished
	if not is_inside_tree():
		return
	# Grab: the backpack lifts off the stash (faint there, as in a real drag) and goes with the hand.
	AudioManager.play_sound("pickup", 0.9)
	shop._stash_board.faint_index = index
	shop._stash_board.queue_redraw()
	var picture := TextureRect.new()
	picture.texture = ShopSlot.icon_of_piece(piece)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.z_index = 30
	shop._frame.add_child(picture)
	picture.global_position = from.position
	picture.size = from.size
	var drag := create_tween().set_parallel(true)
	drag.tween_property(picture, "global_position", to.position, HAND_DRAG_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drag.tween_property(picture, "size", to.size, HAND_DRAG_TIME)
	drag.tween_property(hand, "global_position", to.get_center() - HAND_TIP, HAND_DRAG_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await drag.finished
	picture.queue_free()
	if not is_inside_tree():
		return
	shop._stash_board.faint_index = -1
	# Let go: attached.
	if MetaState.attach_backpack(index, at, rot):
		AudioManager.play_sound("unlock", 1.2)
	shop._refresh()
	var away := create_tween()
	away.tween_property(hand, "modulate:a", 0.0, 0.3)
	await away.finished
	hand.queue_free()


## Place of the last relic `id` in the stash (Egon's gift), -1 if there is none.
func _gift_index(id: String) -> int:
	var own: Array[Dictionary] = MetaState.stash()
	for i in range(own.size() - 1, -1, -1):
		if String(own[i].get("id", "")) == id and ShopGoods.is_relic(own[i]):
			return i
	return -1


# --- Helpers of the scenes -------------------------------------------------------------

## `icon` flies from `from` (global) into Egon's hands and is gone.
func fly_to_egon(icon: Texture2D, from: Vector2) -> void:
	if icon == null:
		return
	var picture := TextureRect.new()
	picture.texture = icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size = ShopSlot.ICON_SIZE
	picture.z_index = 10
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop._frame.add_child(picture)
	picture.global_position = from + (ShopSlot.SIZE - ShopSlot.ICON_SIZE) / 2.0
	var merchant: Control = shop._merchant
	var hands: Vector2 = merchant.global_position + merchant.size * merchant.scale * Vector2(0.5, 0.55)
	var fly := create_tween()
	fly.tween_property(picture, "global_position", hands - ShopSlot.ICON_SIZE / 2.0, MerchantShop.FLY_TIME * 1.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(picture, "modulate:a", 0.0, 0.2)
	await fly.finished
	picture.queue_free()
	AudioManager.play_sound("coin")


## Egon says story.json `key` while `targets` shine. false if the shop is gone meanwhile.
func _explain(key: String, targets: Array) -> bool:
	_spotlight(targets)
	var still_here: bool = await say(key)
	_spotlight([])
	return still_here


## Pulsing gold frames around `targets` (Controls of the shop); [] = none.
func _spotlight(targets: Array) -> void:
	for frame: Control in _spotlights:
		frame.queue_free()
	_spotlights.clear()
	if _spot_tween:
		_spot_tween.kill()
		_spot_tween = null
	if targets.is_empty():
		return
	var canvas: Control = shop._frame
	for target: Variant in targets:
		if not target is Control:
			continue
		var control: Control = target
		var frame := Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.z_index = 20
		frame.add_theme_stylebox_override("panel", ShopSlot.box(Color(1, 0.85, 0.35, 0.08), ShopSlot.GLOW_COLOR, 3))
		var rect := Rect2(control.global_position - canvas.global_position, control.size * control.get_global_transform().get_scale()).grow(5.0)
		frame.position = rect.position
		frame.size = rect.size
		canvas.add_child(frame)
		_spotlights.append(frame)
	_spot_tween = create_tween().set_loops()
	for frame: Control in _spotlights:
		_spot_tween.parallel().tween_property(frame, "modulate:a", 0.35, 0.45)
	_spot_tween.chain()
	for frame: Control in _spotlights:
		_spot_tween.parallel().tween_property(frame, "modulate:a", 1.0, 0.45)


func get_spotlights() -> Array[Control]:
	return _spotlights


## Egon says the lines of story.json `key` (`insert` goes into a "%s"). false if the shop is gone
## meanwhile.
func say(key: String, insert: String = "") -> bool:
	await shop._dialog.speak(Content.story(key), insert)
	return is_inside_tree()


## Where gear `id` (or potion `id` with `potion`) lies in the inventory; -1 = nowhere.
func _stash_index(id: String, potion: bool = false) -> int:
	var own: Array[Dictionary] = MetaState.stash()
	for i in own.size():
		var kind_fits: bool = ShopGoods.is_potion(own[i]) if potion else own[i].has("rarity")
		if String(own[i].get("id", "")) == id and kind_fits:
			return i
	return -1

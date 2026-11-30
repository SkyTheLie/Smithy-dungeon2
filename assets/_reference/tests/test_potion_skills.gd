extends "res://assets/_reference/_lib/base_test.gd"
## Potion skills (skills.json group "traenke"): Trankgürtel gives a second potion place (at most
## potions.json slots_max), the hero panel shows it; Brauerkunst makes healing potions heal more.
## The Schutztrank gives white shield halves and can be drunk at full life; Q takes the first
## potion that helps now (a healing one only when hurt and healing is not cursed).

var meta: Script
var run_script: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	run_script = script("res://scripts/systems/run_state.gd")
	meta.call("start_new")
	meta.call("unlock_potions")
	_slots()
	_heal_bonus()
	_drink_order()
	await _hero_panel()


func _slots() -> void:
	check_eq((meta.call("potion_slot_names") as Array).size(), 1, "one potion place at first")
	meta.call("write_value", "skills", {"trankguertel": 1})
	check_eq((meta.call("potion_slot_names") as Array), ["potion_1", "potion_2"], "Trankgürtel: two places")
	meta.call("write_value", "skills", {"trankguertel": 5})
	check_eq((meta.call("potion_slot_names") as Array).size(), 2, "never more than slots_max")
	meta.call("write_value", "skills", {"trankguertel": 1})


func _heal_bonus() -> void:
	check_eq(int(run_script.call("potion_heal", "heal_potion")), 4, "Heiltrank: two hearts")
	meta.call("write_value", "skills", {"trankguertel": 1, "brauerkunst": 2})
	check_eq(int(run_script.call("potion_heal", "heal_potion")), 6, "Brauerkunst 2: one heart more")
	check_eq(int(run_script.call("potion_heal", "shield_potion")), 0, "the Schutztrank does not heal")


func _drink_order() -> void:
	var run_state: Object = run_script.new(3)
	run_state.set("potions", [{"slot": "potion_1", "id": "heal_potion"}, {"slot": "potion_2", "id": "shield_potion"}] as Array[Dictionary])
	var shield: int = int(run_state.get("shield"))
	check(run_state.call("drink_potion"), "at full life: the Schutztrank is drunk")
	check_eq(int(run_state.get("shield")), shield + 2, "one white shield heart more")
	check_eq((run_state.get("potions") as Array).size(), 1, "the Heiltrank stays")
	check(not run_state.call("drink_potion"), "at full life the Heiltrank waits")
	run_state.set("heal_blocked", true)
	run_state.set("health", 2)
	check(not run_state.call("drink_potion"), "cursed: no healing potion")
	run_state.set("heal_blocked", false)
	check(run_state.call("drink_potion"), "hurt: the Heiltrank is drunk")
	check_eq(int(run_state.get("health")), mini(int(run_state.get("max_hearts")) * 2, 2 + 6), "it heals with the Brauerkunst bonus")


func _hero_panel() -> void:
	meta.call("write_value", "skills", {})
	var panel: Node = script("res://scenes/shop/hero_panel.gd").new()
	root.add_child(panel)
	await process_frame
	check(panel.call("get_slot", "potion_1") != null and panel.call("get_slot", "potion_2") == null, "panel: one potion place")
	meta.call("write_value", "skills", {"trankguertel": 1})
	panel.call("refresh")
	await process_frame
	check(panel.call("get_slot", "potion_2") != null, "panel: the second place after learning")
	panel.queue_free()
	await process_frame

class_name HydraBody
extends RefCounted
## The Sumpfhydra's heads (enemies.json, the boss's "heads"). The body itself cannot be hurt
## (BossBrain.blocks_hit: "Schlag ihr die Köpfe ab!"); its heads ("list", each an enemy with
## "ai": "hydra_head" and its own job, HydraHead) sit round it `distance` metres away.
## A head that falls grows back after `regrow` seconds, with `regrow_life` × the life it had
## before (so less every time); `warn` seconds before, the stump bubbles (green disc, a gurgle).
## Only when ALL heads are down at the same time does the hydra die.
## The boss's life bar shows the life of its heads: their life now / their full life at the
## start (so its phases come as the heads get weaker).

const GURGLE := {"wave": "sine", "freq": 160, "slide": 1.5, "length": 0.12, "noise": 0.3, "vibrato": 0.6, "repeat": 5, "gap": 0.07, "repeat_pitch": 1.08}

var boss: Enemy
var _rules: Dictionary = {}
## One per head: {"id", "offset", "enemy" (Variant: freed when dead), "life" (its full life the
## next time), "left" (seconds until it grows back, -1 = alive), "warned"}.
var _slots: Array[Dictionary] = []
var _total: float = 1.0


func _init(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	_rules = rules


## The heads grow out of the body (once, when the fight starts).
func spawn_heads() -> void:
	var list: Array = _rules.get("list", [])
	var distance: float = float(_rules.get("distance", 1.6))
	_total = 0.0
	for i in list.size():
		var angle: float = TAU * float(i) / float(maxi(1, list.size())) + PI * 0.5
		var slot: Dictionary = {"id": String(list[i]), "offset": Vector3(cos(angle), 0, sin(angle)) * distance, "enemy": null, "life": -1.0, "left": -1.0, "warned": false, "times": 0}
		_slots.append(slot)
		var head: Enemy = _grow(slot)
		if head:
			_total += head.max_hp
	_total = maxf(1.0, _total)


func _grow(slot: Dictionary) -> Enemy:
	var head: Enemy = boss.dungeon.spawn_enemy(String(slot["id"]), boss.global_position + (slot["offset"] as Vector3))
	if head == null:
		return null
	if float(slot["life"]) > 0.0:
		head.max_hp = float(slot["life"])
		head.hp = head.max_hp
	slot["life"] = head.max_hp
	slot["enemy"] = head
	slot["left"] = -1.0
	slot["warned"] = false
	if head.hydra_head:
		head.hydra_head.body = boss
		head.hydra_head.offset = slot["offset"]
	return head


func _alive(slot: Dictionary) -> bool:
	var head: Variant = slot["enemy"]
	return head != null and is_instance_valid(head) and (head as Enemy).alive


## Heads alive right now.
func heads_alive() -> int:
	var count: int = 0
	for slot: Dictionary in _slots:
		if _alive(slot):
			count += 1
	return count


## Each frame (BossBrain.update): heads that fell count down and grow back; the life bar; all
## down at once = the hydra dies. true if it died now.
func tick(delta: float) -> bool:
	if _slots.is_empty():
		return false
	var life: float = 0.0
	var any_alive: bool = false
	for slot: Dictionary in _slots:
		if _alive(slot):
			any_alive = true
			life += (slot["enemy"] as Enemy).hp
			continue
		if float(slot["left"]) < 0.0:
			# Just fell.
			slot["enemy"] = null
			slot["left"] = float(_rules.get("regrow", 10.0))
			slot["life"] = maxf(1.0, float(slot["life"]) * float(_rules.get("regrow_life", 0.7)))
			slot["times"] = int(slot["times"]) + 1
			boss.cry("attack")
			continue
	if not any_alive:
		boss.hp = 0.0
		boss.die_now()
		return true
	for slot: Dictionary in _slots:
		if _alive(slot):
			continue
		slot["left"] = float(slot["left"]) - delta
		var stump: Vector3 = boss.global_position + (slot["offset"] as Vector3)
		var warn: float = float(_rules.get("warn", 1.5))
		if not bool(slot["warned"]) and float(slot["left"]) <= warn:
			slot["warned"] = true
			boss.mark(stump, 0.8, warn)
			AudioManager.play_stream_at(SoundSynth.make(GURGLE, "hydra_gurgle"), stump + Vector3(0, 0.8, 0), boss.dungeon.effects, 1.0, 0.0)
			Fx.puff(boss.dungeon.effects, stump + Vector3(0, 0.6, 0), "heal", 0.8)
		if float(slot["left"]) <= 0.0:
			var head: Enemy = _grow(slot)
			if head:
				Fx.puff(boss.dungeon.effects, stump + Vector3(0, 0.8, 0), "heal", 1.4)
				head.roar(0.4)
	boss.hp = clampf(life / _total, 0.0, 1.0) * boss.max_hp
	return false


## The head enemies alive (tests).
func heads() -> Array[Enemy]:
	var list: Array[Enemy] = []
	for slot: Dictionary in _slots:
		if _alive(slot):
			list.append(slot["enemy"] as Enemy)
	return list


## Seconds until the first fallen head grows back (-1 = none fell), for tests.
func regrow_left() -> float:
	var best: float = -1.0
	for slot: Dictionary in _slots:
		if not _alive(slot) and float(slot["left"]) >= 0.0 and (best < 0.0 or float(slot["left"]) < best):
			best = float(slot["left"])
	return best

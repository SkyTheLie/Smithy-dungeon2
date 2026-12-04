class_name HydraHead
extends RefCounted
## One head of the Sumpfhydra (an Enemy with "ai": "hydra_head"; HydraBody places it). It sits
## beside the body (`body` + `offset`) and has its own life and its own job ("head" in
## enemies.json), every `every` seconds, each with a warning (it shakes, `warn` seconds, a hiss):
##   spit  spits "spit" blobs of acid in arcs at the player and around (red marks, acid puddles)
##   bite  the player within "reach": a red disc where they stand, then it lunges there (hurts in
##         "bite_radius"); further away a fan of 3 shots instead
##   call  calls a helper ("summon") and lets out a slow ring of "ring" shots

const HISS := {"wave": "noise", "freq": 2000, "slide": 0.7, "length": 0.4, "noise": 0.9, "vibrato": 0.3, "rise": 0.1, "fade": 1.5}
const SNAP := {"wave": "square", "freq": 300, "slide": 0.6, "length": 0.1, "noise": 0.6, "rise": 0.01, "fade": 3.0}

var enemy: Enemy
var body: Enemy = null
var offset: Vector3 = Vector3.ZERO
var _wait: float = 1.5
var _warned: bool = false
var _lunge_left: float = 0.0
var _lunge_at: Vector3 = Vector3.ZERO
var _bite_mark: Vector3 = Vector3.INF


func _init(the_enemy: Enemy) -> void:
	enemy = the_enemy
	_wait = float(enemy.data.get("every", 3.0)) * enemy.rng.randf_range(0.5, 1.0)


func job() -> String:
	return String(enemy.data.get("head", "spit"))


## Keeps the head on the body and does its job; it never walks by itself.
func update(delta: float, _toward: Vector3, distance: float) -> Vector3:
	if body != null and is_instance_valid(body) and body.alive:
		var spot: Vector3 = body.global_position + offset
		if _lunge_left > 0.0:
			# The bite: out to the marked spot and back.
			_lunge_left -= delta
			var t: float = sin(PI * clampf(1.0 - _lunge_left / 0.3, 0.0, 1.0))
			spot = spot.lerp(_lunge_at, t * 0.85)
		enemy.global_position = Vector3(spot.x, 0.0, spot.z)
	_wait -= delta
	var warn: float = float(enemy.data.get("warn", 0.6))
	if not _warned and _wait <= warn:
		_warned = true
		_warn(distance)
	if _wait <= 0.0:
		_warned = false
		_wait = float(enemy.data.get("every", 3.0)) * enemy.rng.randf_range(0.85, 1.15)
		_act(distance)
	return Vector3.ZERO


func _warn(distance: float) -> void:
	enemy.wobble(float(enemy.data.get("warn", 0.6)))
	enemy.cry("attack")
	AudioManager.play_stream_at(SoundSynth.make(HISS, "hydra_hiss"), enemy.aim_point(), enemy.dungeon.effects, enemy.rng.randf_range(0.9, 1.1) * float(enemy.data.get("pitch", 1.0)), -2.0)
	if job() == "bite" and distance < float(enemy.data.get("reach", 3.2)):
		_bite_mark = enemy.player.global_position
		enemy.mark(_bite_mark, float(enemy.data.get("bite_radius", 1.0)), float(enemy.data.get("warn", 0.6)))
	else:
		_bite_mark = Vector3.INF


func _act(distance: float) -> void:
	match job():
		"spit":
			var count: int = int(enemy.data.get("spit", 3))
			for i in count:
				var spot: Vector3 = enemy.player.global_position
				if i > 0:
					spot += Vector3.FORWARD.rotated(Vector3.UP, enemy.rng.randf() * TAU) * enemy.rng.randf_range(1.0, 2.4)
				BossThrows.lob_acid(enemy, spot, 0.75 + 0.08 * i)
		"bite":
			if _bite_mark != Vector3.INF:
				_lunge_at = _bite_mark
				_lunge_left = 0.3
				AudioManager.play_stream_at(SoundSynth.make(SNAP, "hydra_snap"), _bite_mark + Vector3(0, 1.0, 0), enemy.dungeon.effects, 1.0, 2.0)
				var offset_now: Vector3 = (enemy.player.global_position - _bite_mark) * Vector3(1, 0, 1)
				if offset_now.length() < float(enemy.data.get("bite_radius", 1.0)) + enemy.player.hit_radius():
					enemy.player.take_hit(enemy.hit_damage(int(enemy.data.get("damage", 2))), "enemy:" + (body.id if body and is_instance_valid(body) else enemy.id))
				Fx.puff(enemy.dungeon.effects, _bite_mark + Vector3(0, 0.6, 0), "dust", 0.9)
			elif distance > 0.1:
				enemy.shoot_spray(3, 16.0, {})
		"call":
			enemy.summon_near(Vector3(enemy.rng.randf_range(-1.2, 1.2), 0, enemy.rng.randf_range(-1.2, 1.2)))
			var count: int = int(enemy.data.get("ring", 6))
			var turn: float = enemy.rng.randf() * TAU
			for i in count:
				enemy.shoot(Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / count), {"speed": 0.7})

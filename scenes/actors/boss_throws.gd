class_name BossThrows
extends RefCounted
## Things a boss throws in an arc or lets fall (BossBrain calls them), split off from Enemy so that
## file stays readable. Each shows a red mark where it lands first (Enemy.mark), flies as a
## picture and does its work on landing:
##   lob_acid       Säurewurm: acid blob, hurts the player there (not flying), leaves a puddle;
##   toss_to_walls  Moormutter: helpers fly onto the walls and stick there;
##   drop_meteor    Sturmadler: a meteor falls from above, hurts (flying too), embers stay.
## If the boss is gone when something lands, it just vanishes.


## Säurewurm: a blob of acid flies in an arc to `at` (a mark shows where), lands after `time`
## seconds: hurts the player standing there (not flying) and leaves an acid puddle.
static func lob_acid(boss: Enemy, at: Vector3, time: float) -> void:
	var dungeon: Dungeon = boss.dungeon
	if dungeon == null:
		return
	var target := Vector3(at.x, 0.0, at.z)
	boss.mark(target, 0.8, time)
	var blob := Fx.billboard(EnemyShot.ball_for(1), 0.5)
	blob.add_child(Fx.sparks(Vfx.element_color("poison"), 0.3))
	dungeon.effects.add_child(blob)
	var from: Vector3 = boss.aim_point()
	blob.global_position = from
	boss.sound("enemy_shoot", 0.7)
	var effects: Node3D = dungeon.effects
	var fly := func(t: float) -> void:
		blob.global_position = from.lerp(target, t) + Vector3(0, sin(PI * t) * 2.2 + (1.0 - t) * 0.2, 0)
	var land := func() -> void:
		blob.queue_free()
		if not is_instance_valid(boss) or not is_instance_valid(effects) or not effects.is_inside_tree():
			return
		Vfx.play(effects, "area_poison", target, 1.6)
		Vfx.shockwave(effects, target, 1.0, Vfx.element_color("poison"), 0.35)
		AudioManager.play_sound_at("enemy_shoot", target, effects, 0.55)
		var player: Player = boss.player
		if player and not player.flying() and Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() < 0.9:
			player.take_hit(boss.hit_damage(1), "enemy:" + boss.id)
		if is_instance_valid(boss.dungeon):
			boss.dungeon.traps.add_hazard("acid", target, float(boss.data.get("acid_life", 6.0)))
	var tween := blob.create_tween()
	tween.tween_method(fly, 0.0, 1.0, time)
	tween.tween_callback(land)


## Moormutter (wall_toss): throws up to `count` helpers ("summon", an "ai": "wall" enemy) in arcs
## onto free spots of the walls (not the doors). A red mark under each spot shows where it lands,
## after `time` seconds it sticks there with a splat. Returns how many were thrown (0 = the
## helper limit is reached).
static func toss_to_walls(boss: Enemy, count: int, time: float) -> int:
	var dungeon: Dungeon = boss.dungeon
	if dungeon == null:
		return 0
	var free: int = mini(Dungeon.summon_max() - dungeon.helper_count(), Dungeon.MAX_ENEMIES - dungeon.enemies.size())
	count = mini(count, free)
	if count <= 0:
		return 0
	var helper_id: String = String(boss.data.get("summon", "rat"))
	var helper: Dictionary = Content.enemy(helper_id)
	var sheet := load(String(helper.get("sprite", "")) + "_walk.png") as Texture2D
	var frame_size: Array = helper.get("frame", [48, 48])
	var worm_picture := AtlasTexture.new()
	worm_picture.atlas = sheet
	worm_picture.region = Rect2(0, 0, float(frame_size[0]), float(frame_size[1]))
	var climb: float = float(helper.get("climb", 1.2))
	var rect: Rect2 = boss.room_rect(EnemyMoves.WALL_GAP)
	var mid: Vector2 = rect.get_center()
	var perimeter: float = 2.0 * (rect.size.x + rect.size.y)
	var effects: Node3D = dungeon.effects
	for i in count:
		# A spot along the walls, away from the middle of each wall (the doors are there).
		var spot: Vector2 = mid
		for attempt in 12:
			spot = EnemyMoves.point_along(rect, boss.rng.randf_range(0.0, perimeter))
			if absf(spot.x - mid.x) > 1.6 and absf(spot.y - mid.y) > 1.6:
				break
		var target := Vector3(spot.x, climb, spot.y)
		var floor_spot: Vector2 = spot.lerp(mid, 0.6 / maxf(0.6, spot.distance_to(mid)))
		var land_time: float = time + 0.12 * i
		boss.mark(Vector3(floor_spot.x, 0.0, floor_spot.y), 0.7, land_time)
		var worm := Fx.billboard(worm_picture, 0.7)
		effects.add_child(worm)
		var from: Vector3 = boss.aim_point()
		worm.global_position = from
		boss.sound("swing", 0.6 + 0.08 * i)
		var fly := func(t: float) -> void:
			worm.global_position = from.lerp(target, t) + Vector3(0, sin(PI * t) * 2.0, 0)
			worm.rotation.z = t * TAU * 2.0
		var land := func() -> void:
			worm.queue_free()
			if not is_instance_valid(boss) or not is_instance_valid(effects) or not effects.is_inside_tree() or not is_instance_valid(dungeon):
				return
			Vfx.play(effects, "poison_hit", target, 1.0)
			AudioManager.play_sound_at("prop_soft", target, effects, 0.7)
			dungeon.summon(helper_id, Vector3(target.x, 0.0, target.z))
		var tween := worm.create_tween()
		tween.tween_method(fly, 0.0, 1.0, land_time)
		tween.tween_callback(land)
	return count


## A meteor falls on `at` in `time` seconds (a red circle shows where first): hurts the player
## within 1.1 m (flying too: it comes from above), embers lie there a moment.
static func drop_meteor(boss: Enemy, at: Vector3, time: float) -> void:
	var dungeon: Dungeon = boss.dungeon
	if dungeon == null:
		return
	var target := Vector3(at.x, 0.0, at.z)
	var rect: Rect2 = boss.room_rect(0.6)
	target = Vector3(clampf(target.x, rect.position.x, rect.end.x), 0.0, clampf(target.z, rect.position.y, rect.end.y))
	boss.mark(target, 1.1, time)
	var rock := Fx.billboard(Fx.ball_texture("fire"), 0.8)
	rock.add_child(Fx.sparks(Vfx.element_color("fire"), 0.5))
	dungeon.effects.add_child(rock)
	var top: Vector3 = target + Vector3(0.8, 7.0, 0.4)
	rock.global_position = top
	var effects: Node3D = dungeon.effects
	var fall := func(t: float) -> void:
		rock.global_position = top.lerp(target + Vector3(0, 0.3, 0), t * t)
	var hit := func() -> void:
		rock.queue_free()
		if not is_instance_valid(boss) or not is_instance_valid(effects) or not effects.is_inside_tree():
			return
		Fx.explosion(effects, target, 1.1)
		Vfx.play(effects, "area_fire", target, 2.0)
		Vfx.shockwave(effects, target, 1.5, Vfx.element_color("fire"))
		AudioManager.play_sound_at("explosion", target, effects, randf_range(0.8, 0.95))
		var player: Player = boss.player
		if player and Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() < 1.1:
			player.take_hit(boss.hit_damage(int(boss.data.get("damage", 2))), "enemy:" + boss.id)
		if player:
			player.shake(0.15)
		if is_instance_valid(boss.dungeon):
			boss.dungeon.traps.add_hazard("embers", target, float(boss.data.get("ember_life", 1.5)))
	AudioManager.play_sound_at("boss_teleport", target, effects, 0.5)
	var tween := rock.create_tween()
	tween.tween_method(fall, 0.0, 1.0, time)
	tween.tween_callback(hit)

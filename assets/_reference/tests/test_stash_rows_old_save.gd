extends "res://assets/_reference/_lib/base_test.gd"
## Older saves got 1 stash row per Lager-Reihe trade; trades.json gives 2 now. When such a save is
## read, the stash grows to what the trades done give now (MetaState._grow_old_stash_rows).


func run() -> void:
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	var trades: Script = script("res://scripts/systems/trades.gd")
	var per_trade: int = int(trades.call("stash_rows", trades.call("find", "lager_reihe_glut")))
	check_eq(per_trade, 2, "a Lager-Reihe trade gives 2 rows")
	meta.call("start_new")
	var base: int = (meta.call("stash_grid") as Vector2i).y
	# An old save: the Glut trade done, but only 1 row got.
	meta.call("write_value", "trades_done", ["lager_reihe_glut"])
	meta.call("write_value", "stash_extra_rows", 1)
	meta.call("save_game")
	meta.call("reload")
	check_eq(int(meta.call("stash_extra_rows")), per_trade, "read again: 2 rows")
	check_eq((meta.call("stash_grid") as Vector2i).y, base + per_trade, "the stash is 2 rows taller")
	# More rows than the trades give (never shrinks).
	meta.call("write_value", "stash_extra_rows", 5)
	meta.call("save_game")
	meta.call("reload")
	check_eq(int(meta.call("stash_extra_rows")), 5, "never fewer rows")

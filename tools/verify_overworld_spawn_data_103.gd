extends Node2D

const ARENA_SCENE_PATH := "res://scenes/arena_battle.tscn"

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== VERIFY 103: OVERWORLD SPAWN_DATA -> COLLISION -> BATTLEARENA ===")

	# 1. BootValidator
	var bv_ok: bool = BootValidator.run_all_checks()
	_assert(bv_ok, "BootValidator.run_all_checks() passed with 0 errors")

	GameState.reset_for_new_game()
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 20))

	# 2. build_spawn_data uses GameState.roll_is_shiny() cleanly
	GameState.shiny_pity_counter = 119
	var rolled_sd: Dictionary = OverworldWildCreature.build_spawn_data("velorix", 14)
	_assert(
		str(rolled_sd.get("species_id", "")) == "velorix"
		and int(rolled_sd.get("level", 0)) == 14
		and bool(rolled_sd.get("is_shiny", false)) == true,
		"OverworldWildCreature.build_spawn_data() delegates to GameState.roll_is_shiny()"
	)

	# 3. Shiny OverworldWildCreature configured from spawn_data + collision signal
	var shiny_sd := {
		"species_id": "velorix",
		"level": 14,
		"is_shiny": true,
	}
	var c_shiny := OverworldWildCreature.new()
	c_shiny.auto_launch_battle = false
	c_shiny.configure_from_spawn_data(shiny_sd, Rect2(0, 0, 128, 128), Vector2(40, 40), "cycad_trail")
	add_child(c_shiny)
	await get_tree().process_frame

	var sig_state := { "called": false, "enc": {} }
	c_shiny.contact_encounter_triggered.connect(func(_c: OverworldWildCreature, enc_d: Dictionary) -> void:
		sig_state["called"] = true
		sig_state["enc"] = enc_d.duplicate(true)
	)

	_assert(
		c_shiny.species_id == "velorix"
		and c_shiny.level == 14
		and c_shiny.is_shiny == true
		and c_shiny.get_spawn_data() == shiny_sd,
		"OverworldWildCreature preserves shiny spawn_data on overworld spawn"
	)

	var mock_player := Node2D.new()
	mock_player.add_to_group("player")
	mock_player.position = Vector2(40, 40)
	add_child(mock_player)

	var enc_shiny: Dictionary = c_shiny.trigger_contact_encounter(mock_player, false)
	_assert(
		bool(sig_state["called"])
		and str(enc_shiny.get("species_id", "")) == "velorix"
		and int(enc_shiny.get("level", 0)) == 14
		and bool(enc_shiny.get("is_shiny", false)) == true
		and (enc_shiny.get("spawn_data", {}) as Dictionary) == shiny_sd,
		"Collision with shiny OverworldWildCreature preserves exact spawn_data & is_shiny=true"
	)

	# 4. Anti-double-roll proof: non-shiny spawn_data stays non-shiny even at pity=119!
	GameState.shiny_pity_counter = 119
	var non_shiny_sd := {
		"species_id": "ankylith",
		"level": 16,
		"is_shiny": false,
	}
	var c_norm := OverworldWildCreature.new()
	c_norm.auto_launch_battle = false
	c_norm.configure_from_spawn_data(non_shiny_sd, Rect2(0, 0, 128, 128), Vector2(60, 60), "cycad_trail")
	add_child(c_norm)
	await get_tree().process_frame
	var enc_norm: Dictionary = c_norm.trigger_contact_encounter(mock_player, false)
	_assert(
		str(enc_norm.get("species_id", "")) == "ankylith"
		and int(enc_norm.get("level", 0)) == 16
		and bool(enc_norm.get("is_shiny", true)) == false
		and GameState.shiny_pity_counter == 119,
		"Non-shiny spawn_data never double-rolls on spawn or collision (pity counter untouched)"
	)

	# 5. Live BattleArena handoff tests (all 3 context shapes!)
	var arena_ps: PackedScene = ResourceLoader.load(ARENA_SCENE_PATH) as PackedScene
	_assert(arena_ps != null, "Loaded res://scenes/arena_battle.tscn")

	if arena_ps != null:
		# 5a. Wrapped { "mode": "wild", "spawn_data": ... } with is_shiny=false at pity=119 (proves zero re-roll in BattleArena)
		GameState.shiny_pity_counter = 119
		GameState.pending_battle_context = {
			"mode": "wild",
			"spawn_data": non_shiny_sd.duplicate(true),
		}
		var arena_a := arena_ps.instantiate() as ArenaBattleScene
		add_child(arena_a)
		await get_tree().process_frame
		await get_tree().process_frame
		_assert(
			is_instance_valid(arena_a.enemy_battler)
			and arena_a.enemy_battler.species_id == "ankylith"
			and arena_a.enemy_battler.level == 16
			and arena_a.enemy_battler.is_shiny == false
			and GameState.shiny_pity_counter == 119,
			"BattleArena preserves non-shiny spawn_data without re-rolling (ankylith Lv.16, is_shiny=false)"
		)
		arena_a.queue_free()
		await get_tree().process_frame

		# 5b. Wrapped { "mode": "wild", "spawn_data": ... } with is_shiny=true
		GameState.shiny_pity_counter = 0
		GameState.pending_battle_context = {
			"mode": "wild",
			"spawn_data": {
				"species_id": "fulguiraptor",
				"level": 42,
				"is_shiny": true,
			},
		}
		var arena_b := arena_ps.instantiate() as ArenaBattleScene
		add_child(arena_b)
		await get_tree().process_frame
		await get_tree().process_frame
		_assert(
			is_instance_valid(arena_b.enemy_battler)
			and arena_b.enemy_battler.species_id == "fulguiraptor"
			and arena_b.enemy_battler.level == 42
			and arena_b.enemy_battler.is_shiny == true,
			"BattleArena loads shiny spawn_data cleanly (fulguiraptor Lv.42, is_shiny=true)"
		)
		arena_b.queue_free()
		await get_tree().process_frame

		# 5c. Raw spawn_data passed directly as pending_battle_context (no 'mode' key needed)
		GameState.pending_battle_context = {
			"species_id": "kindlony",
			"level": 18,
			"is_shiny": true,
		}
		var arena_c := arena_ps.instantiate() as ArenaBattleScene
		add_child(arena_c)
		await get_tree().process_frame
		await get_tree().process_frame
		_assert(
			is_instance_valid(arena_c.enemy_battler)
			and arena_c.enemy_battler.species_id == "kindlony"
			and arena_c.enemy_battler.level == 18
			and arena_c.enemy_battler.is_shiny == true,
			"BattleArena accepts raw spawn_data directly as pending_battle_context (kindlony Lv.18, is_shiny=true)"
		)
		arena_c.queue_free()
		await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("VERIFY 103 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

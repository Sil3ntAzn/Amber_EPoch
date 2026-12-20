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
	print("=== VERIFY 104: SETUP_ENEMY_BATTLER, SHINY_LOCKED, BONUS ROLLS & VFX ===")

	# 1. BootValidator
	_assert(BootValidator.run_all_checks(), "BootValidator.run_all_checks() passed with 0 errors")

	GameState.reset_for_new_game()
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 30))

	# 2. Dual-signature GameState.roll_is_shiny checks
	GameState.shiny_pity_counter = 119
	var locked_0 := GameState.roll_is_shiny(0, false)
	var locked_2 := GameState.roll_is_shiny(2, false)
	_assert(
		(not locked_0) and (not locked_2) and GameState.shiny_pity_counter == 119,
		"roll_is_shiny(bonus_rolls, false) strictly blocks shiny and does not mutate wild pity"
	)
	var legacy_pity_hit := GameState.roll_is_shiny()
	_assert(
		legacy_pity_hit and GameState.shiny_pity_counter == 0,
		"0-arg roll_is_shiny() still respects wild pity guarantee & resets pity"
	)

	# 3. ChronoRiftManager +1 bonus_shiny_rolls wiring
	var rift_ctx: Dictionary = ChronoRiftManager.build_rift_battle_context("heatran")
	var rift_enc: Dictionary = rift_ctx.get("encounter", {}) as Dictionary
	_assert(
		int(rift_ctx.get("bonus_shiny_rolls", 0)) == 1
		and not bool(rift_ctx.get("shiny_locked", true))
		and not rift_enc.has("is_shiny"),
		"ChronoRiftManager.build_rift_battle_context() sets bonus_shiny_rolls=1 and defers shiny roll"
	)
	var ub_ctx: Dictionary = ChronoRiftManager.build_ultra_beast_battle_context("nihilego", 70)
	var ub_enc: Dictionary = ub_ctx.get("encounter", {}) as Dictionary
	_assert(
		int(ub_ctx.get("bonus_shiny_rolls", 0)) == 1
		and not bool(ub_ctx.get("shiny_locked", true))
		and not ub_enc.has("is_shiny"),
		"ChronoRiftManager.build_ultra_beast_battle_context() sets bonus_shiny_rolls=1 and defers shiny roll"
	)

	# 4. Live ArenaBattleScene.setup_enemy_battler tests
	var arena_ps: PackedScene = ResourceLoader.load(ARENA_SCENE_PATH) as PackedScene
	_assert(arena_ps != null, "Loaded res://scenes/arena_battle.tscn")

	if arena_ps != null:
		GameState.pending_battle_context = {
			"mode": "wild",
			"spawn_data": { "species_id": "microrapt", "level": 10, "is_shiny": false },
		}
		var arena := arena_ps.instantiate() as ArenaBattleScene
		add_child(arena)
		await get_tree().process_frame
		await get_tree().process_frame

		# 4a. setup_enemy_battler with is_shiny=true triggers load_species + 3D flash + star rings + chime SFX
		MesozoicVFXManager.last_shiny_vfx_telemetry = {}
		MesozoicVFXManager.last_shiny_chime_telemetry = {}
		var before_cnt := arena.shiny_entrances_triggered
		arena.setup_enemy_battler({
			"species_id": "fulguiraptor",
			"level": 50,
			"is_shiny": true,
		})
		await get_tree().process_frame
		await get_tree().process_frame

		var vfx_tel: Dictionary = MesozoicVFXManager.last_shiny_vfx_telemetry
		var sfx_tel: Dictionary = MesozoicVFXManager.last_shiny_chime_telemetry
		_assert(
			arena.enemy_battler.species_id == "fulguiraptor"
			and arena.enemy_battler.level == 50
			and arena.enemy_battler.is_shiny == true
			and arena.shiny_entrances_triggered == before_cnt + 1,
			"setup_enemy_battler() loads fulguiraptor Lv.50 shiny & triggers shiny entrance"
		)
		_assert(
			int(vfx_tel.get("ring1_count", 0)) == 8
			and int(vfx_tel.get("ring2_count", 0)) == 4
			and bool(vfx_tel.get("flash_pulsed", false))
			and bool(vfx_tel.get("ambient_timer_attached", false)),
			"play_shiny_entry_vfx(enemy_battler) resolves BattleFighterNode shader flash, 8+4 stars & ambient glint",
			str(vfx_tel)
		)
		_assert(
			not sfx_tel.is_empty(),
			"play_shiny_chime_sfx() fired cleanly during setup_enemy_battler()",
			str(sfx_tel)
		)

		# 4b. shiny_locked=true strictly overrides even explicit is_shiny=true & fires NO shiny VFX
		MesozoicVFXManager.last_shiny_vfx_telemetry = {}
		var cnt_before_lock := arena.shiny_entrances_triggered
		arena.setup_enemy_battler({
			"species_id": "velorix",
			"level": 25,
			"shiny_locked": true,
			"is_shiny": true,
			"bonus_shiny_rolls": 3,
		})
		await get_tree().process_frame
		_assert(
			arena.enemy_battler.species_id == "velorix"
			and arena.enemy_battler.is_shiny == false
			and arena.shiny_entrances_triggered == cnt_before_lock
			and MesozoicVFXManager.last_shiny_vfx_telemetry.is_empty(),
			"shiny_locked=true strictly forces non-shiny and skips shiny VFX/chime"
		)

		# 4c. Explicit is_shiny=false stays non-shiny & skips shiny VFX
		arena.setup_enemy_battler({
			"species_id": "ankylith",
			"level": 22,
			"is_shiny": false,
		})
		await get_tree().process_frame
		_assert(
			arena.enemy_battler.species_id == "ankylith"
			and arena.enemy_battler.is_shiny == false
			and arena.shiny_entrances_triggered == cnt_before_lock,
			"Explicit is_shiny=false keeps enemy non-shiny with zero shiny VFX"
		)

		# 4d. Chrono-Rift encounter_data without is_shiny rolls cleanly via bonus_shiny_rolls=1
		arena.setup_enemy_battler({
			"species_id": "dialga",
			"level": 72,
			"shiny_locked": false,
			"bonus_shiny_rolls": 1,
		})
		await get_tree().process_frame
		_assert(
			arena.enemy_battler.species_id == "dialga" and arena.enemy_battler.level == 72,
			"setup_enemy_battler() rolls cleanly with bonus_shiny_rolls=1 (Chrono-Rift)"
		)

		# 4e. Legendary shrine shiny flag on ctx overrides default is_shiny=false on enemy_creature
		var leg_sh: bool = arena._resolve_encounter_shininess(
			{ "species_id": "groudon", "is_shiny": false },
			{ "is_legendary": true, "is_shiny": true }
		)
		_assert(leg_sh == true, "Legendary shrine ctx.is_shiny=true preserved over default creature is_shiny=false")

		arena.queue_free()
		await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("VERIFY 104 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

extends Node

## Verification & capture harness for 56a_battle_tutorial_b2w2.png and 56b_battle_switch_b2w2.png.

const OUT_TUT: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/56a_battle_tutorial_b2w2.png"
const OUT_SW: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/56b_battle_switch_b2w2.png"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	await _tick(4)
	var boot_res: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(boot_res.get("error_count", -1))
	var boot_checks: int = int(boot_res.get("checks_run", 0))
	print("BOOT_VALIDATOR_56 errors=%d checks=%d" % [boot_errs, boot_checks])

	# Seed 3-partner party (KINDLONY Lv.5 active + FINNYX Lv.6 + CYCYLO Lv.6) vs Rival Vex's FINNYX Lv.5
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	GameState.party.append(GameState.create_starter_instance("finnyx", 6))
	GameState.party.append(GameState.create_starter_instance("cycylo", 6))
	GameState.set_flag("battle_tutorial_completed", false, false)
	GameState.set_flag("battle_tutorial_complete", false, false)
	TrainerSettings.battle_tutorial_prompts = true

	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "rival_vex_lab_first",
		"trainer_name": "Rival Rory",
		"is_first_rival_battle": true,
		"habitat_id": "cycad_trail",
		"field_effect": "grassy_arena",
		"party_roster": [GameState.create_starter_instance("finnyx", 5)],
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(10)

	# 1. Verify Battle Tutorial Overlay (Prof. Ginkgo Field Guide)
	var tut := arena.battle_tutorial_controller
	var tut_card := tut.find_child("GinkgoFieldGuideCard", true, false) as PanelContainer
	var tut_port := tut.find_child("ProfGinkgoPortraitTex", true, false) as TextureRect
	var tut_pips := tut.find_child("TutorialProgressPips", true, false)
	var tut_skip := tut.find_child("TutorialSkipBtn", true, false) as Button
	var tut_sb := tut_card.get_theme_stylebox("panel") if tut_card != null else null
	var tut_ok := (
		is_instance_valid(tut) and tut.is_active and get_tree().paused
		and tut_sb is StyleBoxTexture
		and tut_port != null and tut_port.texture != null
		and tut_pips != null
		and tut_skip != null and tut_skip.text == "SKIP [ESC]"
	)

	await RenderingServer.frame_post_draw
	var err_a := get_viewport().get_texture().get_image().save_png(OUT_TUT)
	print("CAPTURE_56A err=%d tut_ok=%s sb_is_tex=%s port_loaded=%s" % [
		err_a, str(tut_ok), str(tut_sb is StyleBoxTexture), str(tut_port != null and tut_port.texture != null)
	])

	# Dismiss tutorial -> verify unpause
	tut.skip_tutorial()
	await _tick(4)
	var unpaused_1 := not get_tree().paused

	# 2. Verify Switch Partner Overlay (B2W2 Party Cards)
	var sw := arena.tactical_swap_wheel
	sw.open_wheel(arena._active_party_idx, arena.enemy_battler, false)
	await _tick(8)

	var sw_frame := sw.find_child("SwitchPartnerBasaltFrame", true, false) as PanelContainer
	var sw_sb := sw_frame.get_theme_stylebox("panel") if sw_frame != null else null
	var sw_hdr := sw.find_child("SwitchPartnerHeaderLabel", true, false) as Label
	var name1 := sw.find_child("PartnerNameLabel_1", true, false) as Label
	var spr1 := sw.find_child("PartnerMiniSprite_1", true, false) as TextureRect
	var spr2 := sw.find_child("PartnerMiniSprite_2", true, false) as TextureRect
	var spr3 := sw.find_child("PartnerMiniSprite_3", true, false) as TextureRect
	var empty4 := sw.find_child("EmptySocketBallSilhouette_4", true, false) as TextureRect
	var sw_ok := (
		sw.is_open and get_tree().paused
		and sw_sb is StyleBoxTexture
		and sw_hdr != null and sw_hdr.text == "SWITCH PARTNER — CLICK OR PRESS [1-6]"
		and name1 != null and name1.text == "KINDLONY"
		and spr1 != null and spr1.texture != null
		and spr2 != null and spr2.texture != null
		and spr3 != null and spr3.texture != null
		and empty4 != null and empty4.texture != null
	)

	await RenderingServer.frame_post_draw
	var err_b := get_viewport().get_texture().get_image().save_png(OUT_SW)
	print("CAPTURE_56B err=%d sw_ok=%s sb_is_tex=%s hdr='%s' name1='%s'" % [
		err_b, str(sw_ok), str(sw_sb is StyleBoxTexture),
		sw_hdr.text if sw_hdr != null else "",
		name1.text if name1 != null else "",
	])

	sw.close_wheel(true)
	await _tick(4)
	var unpaused_2 := not get_tree().paused

	arena.queue_free()
	await _tick(4)
	var all_ok := (boot_errs == 0 and err_a == OK and err_b == OK and tut_ok and sw_ok and unpaused_1 and unpaused_2)
	print("ALL_56_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)

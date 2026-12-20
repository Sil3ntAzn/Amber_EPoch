extends Node

## Verification & visual capture harness for 58a_bag_b2w2_overhaul.png:
## Verifies the overhauled Pokémon B2W2 Field Satchel (BagPopup) in a live wild battle
## (BAG — POKÉBALLS), including per-pocket accents, 9-slice framing, bronze scrollbar,
## Pedestal Spotlight Stage, Live Catch Telemetry, Item Details fallback, amber CTA + [E],
## and opaque solid basalt footer bar.

const OUT_PNG: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/58a_bag_b2w2_overhaul.png"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _tick(n: int = 5) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	await _tick(4)
	var boot_res: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(boot_res.get("error_count", -1))
	var boot_checks: int = int(boot_res.get("checks_run", 0))
	print("BOOT_VALIDATOR_58A errors=%d checks=%d" % [boot_errs, boot_checks])

	# Seed party & rich Pokéball / Medicine inventory matching live wild encounter
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 10
	GameState.party[0]["moves"] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	GameState._recalculate_member_stats(GameState.party[0])
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]
	GameState.party.append(GameState.create_starter_instance("finnyx", 9))
	GameState.party.append(GameState.create_starter_instance("cycylo", 9))

	GameState.bag["poke_ball"] = 6
	GameState.bag["great_ball"] = 4
	GameState.bag["ultra_ball"] = 2
	GameState.bag["master_ball"] = 1
	GameState.bag["premier_ball"] = 1
	GameState.bag["quick_ball"] = 3
	GameState.bag["dusk_ball"] = 2
	GameState.bag["timer_ball"] = 2
	GameState.bag["net_ball"] = 2
	GameState.bag["potion"] = 5
	GameState.bag["super_potion"] = 2
	GameState.bag["amber_nectar"] = 0
	GameState.current_overworld_weather = GameState.Weather.NONE
	GameState.active_weather = GameState.Weather.NONE
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)

	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"field_effect": "grassy_arena",
		"weather": GameState.Weather.NONE,
		"species_id": "microrapt",
		"level": 8,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(8)

	# Set Wild Microrapt to ~76% HP (~48% Poké Ball, ~73% Great Ball, ~97% Ultra Ball)
	arena.enemy_battler.types = ["Grass", "Flying"]
	arena.enemy_battler.hp = maxi(1, int(round(float(arena.enemy_battler.max_hp) * 0.76)))
	arena.enemy_battler.hp_changed.emit(arena.enemy_battler.hp, arena.enemy_battler.max_hp)
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena._refresh_ball_quick_throw_slot()
	await _tick(4)

	# Open Battle Bag directly to POKÉBALLS pocket (index 1)
	var bag := arena.open_battle_bag(1)
	await _tick(6)

	# Quick check on MEDS pocket Item Details sub-panel first
	bag.set_pocket(0)
	await _tick(3)
	var details_hdr := bag.find_child("ItemDetailsHeaderLabel", true, false) as Label
	var meds_details_ok := (details_hdr != null and details_hdr.visible and details_hdr.text == "ITEM DETAILS")
	print("CHECK_MEDS_DETAILS: ok=%s" % str(meds_details_ok))

	# Switch back to POKÉBALLS pocket (index 1), Poké Ball selected (index 0)
	bag.set_pocket(1)
	bag.select_item(0)
	await _tick(6)

	var shell := bag.find_child("BagMainShell", true, false) as PanelContainer
	var tab1 := bag.find_child("PocketTab_1", true, false) as Button
	var row0 := bag.find_child("BagItemRow_0", true, false) as Button
	var scroll := bag.find_child("BagItemScroll", true, false) as ScrollContainer
	var vbar := scroll.get_v_scroll_bar() if scroll != null else null
	var rate_lbl := bag.find_child("InspectorRateLabel", true, false) as Label
	var owned_lbl := bag.find_child("InspectorOwnedLabel", true, false) as Label
	var ped_stage := bag.find_child("ItemPedestalStage", true, false) as PanelContainer
	var odds_bar := bag.find_child("CatchOddsMeterBar", true, false) as Control
	var mod_row := bag.find_child("CatchModifierPillsRow", true, false) as HBoxContainer
	var cta_btn := bag.find_child("BagPrimaryCTAButton", true, false) as Button
	var cta_key := bag.find_child("CTAKeybindBadge", true, false) as PanelContainer
	var footer := bag.find_child("BagSolidFooterBar", true, false) as PanelContainer
	var footer_sb := footer.get_theme_stylebox("panel") as StyleBoxFlat if footer != null else null

	var nine_slice_ok := (
		shell != null and shell.get_theme_stylebox("panel") is StyleBoxTexture
		and tab1 != null and tab1.get_theme_stylebox("normal") is StyleBoxTexture
		and row0 != null and row0.get_theme_stylebox("normal") is StyleBoxTexture
	)
	var scroll_ok := (vbar != null and vbar.get_theme_stylebox("grabber") is StyleBoxTexture)
	var meta_ok := (
		rate_lbl != null and rate_lbl.text.begins_with("RATE:")
		and owned_lbl != null and owned_lbl.text == "OWNED: x6"
		and ped_stage != null
	)
	var telemetry_ok := (
		odds_bar != null and odds_bar.visible
		and mod_row != null and mod_row.get_child_count() >= 3
	)
	var cta_ok := (
		cta_btn != null and cta_btn.text.begins_with("THROW BALL (")
		and cta_key != null and cta_key.visible
	)
	var footer_ok := (
		footer != null and footer.visible
		and footer_sb != null and footer_sb.bg_color.a >= 0.99
		and footer.get_global_rect().end.y >= 239.0
	)
	print("CHECK_BAG_58A: 9slice=%s scroll=%s meta=%s ('%s' | '%s') telemetry=%s cta=%s ('%s') footer=%s" % [
		str(nine_slice_ok), str(scroll_ok), str(meta_ok),
		rate_lbl.text if rate_lbl != null else "",
		owned_lbl.text if owned_lbl != null else "",
		str(telemetry_ok), str(cta_ok),
		cta_btn.text if cta_btn != null else "",
		str(footer_ok),
	])

	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(OUT_PNG)
	print("CAPTURE_58A err=%d path=%s" % [err, OUT_PNG])

	bag.close_popup()
	await _tick(3)
	var unpaused_ok := not get_tree().paused
	arena.queue_free()
	await _tick(4)

	var all_ok := (
		boot_errs == 0 and err == OK
		and meds_details_ok and nine_slice_ok and scroll_ok
		and meta_ok and telemetry_ok and cta_ok and footer_ok and unpaused_ok
	)
	print("ALL_58A_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)

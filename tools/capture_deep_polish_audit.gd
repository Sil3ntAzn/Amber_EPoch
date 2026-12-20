extends Node

const OUT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)
		print("[DEEP_SNAP] Saved " + filename)


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.pok_dollars = 15200
	GameState.game_tokens = 2500
	GameState.battle_points = 120
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 18
	GameState.party.append(GameState.create_starter_instance("finnyx", 17))
	GameState.party.append(GameState.create_starter_instance("cycylo", 17))
	GameState.complete_apex_trial("trial_01_taro", false)
	GameState.complete_apex_trial("trial_02_mirei", false)
	GameState.complete_apex_trial("trial_03_garrick", false)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(8)

	# 1. LevelUpUI
	var lv := LevelUpUI.new()
	lv.configure(GameState.party[0], {
		"total": 420,
		"old_level": 17,
		"new_level": 18,
		"leveled_up": true,
		"stat_deltas": { "hp": 4, "atk": 3, "def": 2, "spa": 4, "spd": 2, "spe": 3 },
		"learned_moves": ["fire_fang"],
	}, true, null)
	add_child(lv)
	await _tick(6)
	await _snap("deep_01_level_up.png")
	lv.queue_free()
	await _tick(3)

	# 2. PaleodexNewEntryUI
	var dex_new := PaleodexNewEntryUI.new()
	dex_new.configure(GameState.party[0], "party", true, null)
	add_child(dex_new)
	await _tick(6)
	await _snap("deep_02_new_dex_entry.png")
	dex_new.queue_free()
	await _tick(3)

	# 3. StarterSelectionPopup
	var st := StarterSelectionPopup.new("kindlony")
	add_child(st)
	await _tick(6)
	await _snap("deep_03_starter_showcase.png")
	st.queue_free()
	await _tick(3)

	# 4. MissionLogUI
	var ml := MissionLogUI.new()
	add_child(ml)
	await _tick(6)
	await _snap("deep_04_mission_log.png")
	ml.queue_free()
	await _tick(3)

	# 5. BattleManualPopup
	var bm := BattleManualPopup.new(0)
	add_child(bm)
	await _tick(6)
	await _snap("deep_05_battle_manual.png")
	bm.queue_free()
	await _tick(3)

	# 6. QuestBoardUI
	var qb := QuestBoardUI.new()
	qb.setup_for_town("basalt_haven")
	add_child(qb)
	await _tick(6)
	await _snap("deep_06_quest_board.png")
	qb.queue_free()
	await _tick(3)

	# 7. SpriteGalleryStrip
	var sg := SpriteGalleryStrip.new()
	sg.setup(GameState.party[0], false)
	add_child(sg)
	await _tick(6)
	await _snap("deep_07_sprite_gallery.png")
	sg.queue_free()
	await _tick(3)

	# 8. HallOfEpochsPopup
	var hall := HallOfEpochsPopup.new({
		"trainer_name": "AURORA",
		"play_time_text": "14:22",
		"trials_cleared": 8,
		"party": GameState.party.duplicate(true),
	})
	add_child(hall)
	await _tick(8)
	await _snap("deep_08_hall_of_epochs.png")
	hall.queue_free()
	await _tick(3)

	# 9. CreditsRollPopup
	var cred := CreditsRollPopup.new()
	add_child(cred)
	await _tick(8)
	await _snap("deep_09_credits_roll.png")
	cred.queue_free()
	await _tick(3)

	# 10. ArcadePrizePopup
	var ap := ArcadePrizePopup.new(0)
	add_child(ap)
	await _tick(6)
	await _snap("deep_10_arcade_prize.png")
	ap.queue_free()
	await _tick(3)

	# 11. AmberFlipPopup
	var af := AmberFlipPopup.new()
	add_child(af)
	await _tick(6)
	await _snap("deep_11_amber_flip.png")
	af.queue_free()
	await _tick(3)

	# 12. ConduitSlotsPopup
	var cs := ConduitSlotsPopup.new()
	add_child(cs)
	await _tick(6)
	await _snap("deep_12_conduit_slots.png")
	cs.queue_free()
	await _tick(3)

	# 13. ExpeditionDraftPopup
	var emgr := ExpeditionManager.new()
	emgr.begin_expedition("ignition_fossil")
	var ed := ExpeditionDraftPopup.new(emgr)
	add_child(ed)
	await _tick(6)
	await _snap("deep_13_expedition_draft.png")
	ed.queue_free()
	await _tick(3)

	# 14. ExpeditionMapPopup (after drafting 3)
	emgr.select_draft_rental(0, 0)
	emgr.select_draft_rental(1, 0)
	emgr.select_draft_rental(2, 0)
	var emap := ExpeditionMapPopup.new(emgr)
	add_child(emap)
	await _tick(6)
	await _snap("deep_14_expedition_map.png")
	emap.queue_free()
	await _tick(3)

	# 15. ResearchBoardPopup
	var rb := ResearchBoardPopup.new()
	add_child(rb)
	await _tick(6)
	await _snap("deep_15_research_board.png")
	rb.queue_free()
	await _tick(3)

	# 16. SecretBaseEditor
	var sbe := SecretBaseEditor.new()
	add_child(sbe)
	await _tick(6)
	await _snap("deep_16_secret_base.png")
	sbe.queue_free()
	await _tick(3)

	# 17. TournamentBracketPopup
	var tb := TournamentBracketPopup.new()
	add_child(tb)
	await _tick(6)
	await _snap("deep_17_tournament_bracket.png")
	tb.abort_and_close()
	await _tick(4)

	# 18. AmberRushPopup
	var ar := AmberRushPopup.new()
	add_child(ar)
	await _tick(6)
	await _snap("deep_18_amber_rush.png")
	ar.queue_free()
	await _tick(3)

	# 19. AmberFabricatorPopup
	var afab := AmberFabricatorPopup.new()
	add_child(afab)
	await _tick(6)
	await _snap("deep_19_amber_fabricator.png")
	afab.queue_free()
	await _tick(3)

	# 20. ConduitSpinnerPopup
	var cspin := ConduitSpinnerPopup.new()
	add_child(cspin)
	await _tick(6)
	await _snap("deep_20_conduit_spinner.png")
	cspin.queue_free()
	await _tick(3)

	# 21. ThermalWavePopup
	var tw := ThermalWavePopup.new()
	add_child(tw)
	await _tick(6)
	await _snap("deep_21_thermal_wave.png")
	tw.queue_free()
	await _tick(3)

	# 22. OverworldPauseMenu -> Trainer Card sub-modal
	var pm := bh.find_child("OverworldPauseMenu", true, false) as OverworldPauseMenu
	if is_instance_valid(pm):
		pm.open_menu()
		await _tick(4)
		pm.open_trainer_card()
		await _tick(6)
		await _snap("deep_22_trainer_card.png")
		pm.close_menu()
		await _tick(4)

	bh.queue_free()
	await _tick(2)
	print("[DEEP_SNAP] ALL_22_COMPLETE")
	get_tree().quit(0)

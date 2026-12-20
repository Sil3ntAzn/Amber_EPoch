extends Node

## Automated visual verification capture for Step 3 Carved-Basalt Theme & Global Menu Polish:
##   31a_party_amberbox_theme.png  — Carved-Basalt AmberBox 6x5 recessed stone grid + Fusion BADASS/REF badge + Caught Balls
##   31b_paleodex_theme.png        — Carved-Basalt 2-col Paleodex + Caught-Ball icons + Era Badge + [C] PLAY CRY + Evo Chain
##   31c_bag_mart_theme.png        — Carved-Basalt Ochrebasin Trading Post Mart + icon-backed tabs + Canonical Poké Balls
##   31d_research_board_theme.png  — Carved-Basalt Research Board + Pinned Parchment-on-Basalt Bounty Cards
##   31e_trophy_room_theme.png     — Carved-Basalt Trophy Room + 8 Bronze/Gold Trial Crest Plinths + Epoch Medals

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"


func _ready() -> void:
	call_deferred("_run_captures")


func _tick(frames: int = 4) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := OUT_DIR + filename
		var err := img.save_png(path)
		print("[CAPTURE31] Saved %s (%dx%d, err=%d)" % [path, img.get_width(), img.get_height(), err])


func _make_mon(sp: String, lv: int, ball_id: String, held: String = "", shiny: bool = false) -> Dictionary:
	var mon: Dictionary = GameState._normalize_creature_dict({
		"species_id": sp,
		"display_name": sp.capitalize(),
		"level": lv,
		"caught_ball_id": ball_id,
		"held_item": held,
		"is_shiny": shiny,
	})
	return mon


func _run_captures() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	PortedDexLoader.ensure_loaded()

	# Mount live Basalt Haven overworld behind every modal so we verify modal scrim + HUD suppression!
	var world_scene := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var world := world_scene.instantiate()
	add_child(world)
	await _tick(8)

	# Seed rich party & AmberBox (with canonical balls, shinies, and Dual-Variant Fusions!)
	var fused_badass := PostgameEncounterManager.create_fused_creature("pyrodon", "tidalyx", 42, false, false, FusionSpriteBuilder.VARIANT_BADASS)
	fused_badass["caught_ball_id"] = "moon_ball"
	fused_badass["held_item"] = "primal_fang"

	var fused_ref := PostgameEncounterManager.create_fused_creature("cycylo", "finnyx", 36, true, false, FusionSpriteBuilder.VARIANT_REFERENCE)
	fused_ref["caught_ball_id"] = "dusk_ball"
	fused_ref["held_item"] = "leftovers"

	GameState.party = [
		fused_badass,
		_make_mon("kindlony", 18, "poke_ball", "amber_heart", false),
		_make_mon("finnyx", 17, "dive_ball", "sitrus_berry", false),
		_make_mon("cycylo", 17, "friend_ball", "miracle_seed", false),
		fused_ref,
		_make_mon("tyrantrum", 52, "heavy_ball", "life_orb", false),
	]
	GameState.storage_box = [
		_make_mon("velorix", 14, "quick_ball", "", false),
		_make_mon("ankylith", 21, "heavy_ball", "rocky_helmet", false),
		_make_mon("pteravolt", 25, "fast_ball", "", true),
		_make_mon("spinosurge", 48, "lure_ball", "damp_rock", false),
		_make_mon("tricerock", 32, "great_ball", "", false),
		_make_mon("cryodon", 44, "ultra_ball", "", false),
		_make_mon("verdalo", 38, "nest_ball", "", false),
		_make_mon("pyrodon", 40, "luxury_ball", "heat_rock", false),
		_make_mon("tidalyx", 39, "net_ball", "", false),
		_make_mon("trilobug", 11, "repeat_ball", "", false),
		PostgameEncounterManager.create_fused_creature("charizard", "tyranitar", 72, false, true, FusionSpriteBuilder.VARIANT_BADASS),
		PostgameEncounterManager.create_fused_creature("gengar", "scizor", 70, false, true, FusionSpriteBuilder.VARIANT_REFERENCE),
	]
	GameState.storage_box[10]["caught_ball_id"] = "beast_ball"
	GameState.storage_box[11]["caught_ball_id"] = "dream_ball"

	for sp_id in ["kindlony", "pyrodon", "finnyx", "tidalyx", "cycylo", "verdalo", "velorix", "ankylith", "pteravolt", "tricerock", "trilobug", "spinosurge", "cryodon"]:
		GameState.mark_species_seen(sp_id, false, false)
		GameState.mark_species_caught(sp_id, sp_id == "pteravolt", false)
	GameState.wallet = 24800
	GameState.battle_points = 86

	# Clear 5/8 Act 1-3 Warden Trials for Trophy Room plinth showcase (5 earned gleaming + 3 etched locked) & Mart tier scaling!
	GameState.cleared_apex_trials.clear()
	GameState.trial_emblems.clear()
	for tid in ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara"]:
		GameState.complete_apex_trial(tid, false)
	GameState.bag["poke_ball"] = 12
	GameState.bag["great_ball"] = 6
	GameState.bag["ultra_ball"] = 4
	GameState.bag["premier_ball"] = 2
	GameState.bag["quick_ball"] = 5

	# ------------------------------------------------------------------
	# 31a: Party & AmberBox Carved-Basalt Theme (6x5 Recessed Stone Grid)
	# ------------------------------------------------------------------
	var box_ui := StorageBoxPopup.new()
	add_child(box_ui)
	await _tick(6)
	box_ui.select_entry("party", 0) # Inspect Fused Pyrodon+Tidalyx (BADASS + Moon Ball)
	await _tick(4)
	await _save_shot("31a_party_amberbox_theme.png")
	box_ui.queue_free()
	await _tick(4)

	# ------------------------------------------------------------------
	# 31b: Carved-Basalt 2-Column Paleodex (Caught-Ball Icons + Era Badge + [C] PLAY CRY + Evo Chain)
	# ------------------------------------------------------------------
	var dex_ui := PaleodexPopup.new()
	add_child(dex_ui)
	await _tick(6)
	dex_ui._select_species("kindlony")
	await _tick(4)
	await _save_shot("31b_paleodex_theme.png")
	dex_ui.queue_free()
	await _tick(4)

	# ------------------------------------------------------------------
	# 31c: Carved-Basalt Ochrebasin Trading Post Mart (Icon-Backed Tabs + Canonical Poké Balls)
	# ------------------------------------------------------------------
	var mart_ui := TradingPostShopPopup.new()
	add_child(mart_ui)
	await _tick(6)
	mart_ui.set_buy_category(2) # ORBS tab showing all canonical Poké Ball sprites + x10 +PREMIER!
	await _tick(4)
	await _save_shot("31c_bag_mart_theme.png")
	mart_ui.queue_free()
	await _tick(4)

	# ------------------------------------------------------------------
	# 31d: Carved-Basalt Research Board (Pinned Parchment-on-Basalt Bounty Cards)
	# ------------------------------------------------------------------
	var board_ui := ResearchBoardPopup.new()
	add_child(board_ui)
	await _tick(6)
	await _save_shot("31d_research_board_theme.png")
	board_ui.queue_free()
	await _tick(4)

	# ------------------------------------------------------------------
	# 31e: Carved-Basalt Trophy Room & Epoch Medals (8 Bronze/Gold Trial Crest Plinths)
	# ------------------------------------------------------------------
	var trophy_ui := EpochMedalsPopup.new()
	add_child(trophy_ui)
	await _tick(6)
	await _save_shot("31e_trophy_room_theme.png")
	trophy_ui.queue_free()
	await _tick(4)

	print("[CAPTURE31] All 5 carved-basalt theme captures complete!")
	get_tree().quit(0)

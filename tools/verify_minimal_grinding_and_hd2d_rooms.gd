extends Node

## Verification & Visual Audit Runner:
##  1. Tests Minimal Grinding Mode (31 IVs, 0 EVs, non-destructive toggle, EV/vitamin/bottle-cap guards,
##     Hard Mode boss parity, OptionsMenu, NewGameMenu, CreatureSummaryPopup).
##  2. Instantiates and captures GPU screenshots of all 20 upgraded HD-2D rooms + reference Valencius Lab
##     into _visual_check/hd2d_rooms_audit/ for direct visual inspection!

const OUT_DIR := "res://_visual_check/hd2d_rooms_audit"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		printerr("  [FAIL] %s" % label)


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY MINIMAL GRINDING MODE + HD-2D ROOMS OVERHAUL ===")
	_test_minimal_grinding_logic()
	await _capture_ui_and_rooms()
	print("=== SUMMARY: %d PASS, %d FAIL ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_minimal_grinding_logic() -> void:
	var prev_mg := DifficultyManager.is_minimal_grinding_enabled()
	DifficultyManager.set_minimal_grinding_enabled(false, false)
	GameState.reset_for_new_game(false)

	var mon := GameState.create_creature("kindlony", 50, "hardy")
	mon["ivs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }
	mon["evs"] = { "hp": 252, "atk": 252, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 4 }
	GameState._recalculate_member_stats(mon)
	var normal_hp := int(mon["max_hp"])
	var normal_atk := int(mon["atk"])
	GameState.party.clear()
	GameState.party.append(mon)

	# Compute exact reference for 31 IV / 0 EV at Lv.50
	var ref_mon := GameState.create_creature("kindlony", 50, "hardy")
	ref_mon["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	ref_mon["evs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }
	GameState._recalculate_member_stats(ref_mon)
	var expected_mg_hp := int(ref_mon["max_hp"])
	var expected_mg_atk := int(ref_mon["atk"])

	# Turn ON Minimal Grinding Mode -> live recalc!
	DifficultyManager.set_minimal_grinding_enabled(true, false)
	_check(DifficultyManager.is_minimal_grinding_enabled(), "Minimal Grinding Mode toggles ON cleanly")
	_check(int(GameState.party[0]["max_hp"]) == expected_mg_hp and int(GameState.party[0]["atk"]) == expected_mg_atk,
		"Live party recalc applies 31 IVs & 0 EVs (HP=%d/%d, ATK=%d/%d)" % [int(GameState.party[0]["max_hp"]), expected_mg_hp, int(GameState.party[0]["atk"]), expected_mg_atk])

	# EV gain, Vitamin & Bottle Cap protection
	var ev_res := GameState.award_party_evs(0, { "atk": 3 }, false)
	_check(ev_res.is_empty(), "award_party_evs returns empty while Minimal Grinding is ON")
	GameState.bag["protein"] = 2
	GameState.bag["amber_bottle_cap"] = 2
	_check(not GameState.can_use_vitamin(0, "protein"), "can_use_vitamin blocks Protein during Minimal Grinding")
	var vit_res := GameState.use_vitamin(0, "protein", false)
	_check(not bool(vit_res.get("ok", true)) and int(GameState.bag.get("protein", 0)) == 2, "use_vitamin preserves Protein item")
	var cap_res := GameState.apply_amber_bottle_cap(0, "atk", false, false)
	_check(not bool(cap_res.get("ok", true)) and int(GameState.bag.get("amber_bottle_cap", 0)) == 2, "apply_amber_bottle_cap preserves Amber Bottle Cap")

	# Hard Mode boss parity (0 EVs + 31 IVs!)
	var boss := GameState.create_creature("tyrantrum", 60, "hardy")
	DifficultyManager.apply_hard_mode_ev_spread(boss, "physical")
	var boss_evs: Dictionary = boss.get("evs", {}) as Dictionary
	_check(int(boss_evs.get("atk", -1)) == 0 and int(boss_evs.get("spd", -1)) == 0, "Hard Mode bosses get 0 EVs under Minimal Grinding for fair parity")

	# Toggle OFF -> non-destructively restores original raw IVs/EVs!
	DifficultyManager.set_minimal_grinding_enabled(false, false)
	_check(int(GameState.party[0]["max_hp"]) == normal_hp and int(GameState.party[0]["atk"]) == normal_atk,
		"Turning Minimal Grinding OFF non-destructively restores original stats")

	# NewGameMenu check
	var ng := NewGameMenu.new()
	add_child(ng)
	var mg_chk := ng.find_child("MinimalGrindingCheck", true, false) as CheckButton
	_check(mg_chk != null, "NewGameMenu contains MinimalGrindingCheck")
	ng.queue_free()

	DifficultyManager.set_minimal_grinding_enabled(prev_mg, false)


func _capture_ui_and_rooms() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)

	var can_capture := DisplayServer.get_name() != "headless"

	# Capture OptionsMenu Gameplay tab + CreatureSummaryPopup with Minimal Grinding ON
	DifficultyManager.set_minimal_grinding_enabled(true, false)
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 32))
	var opt := OptionsMenu.new()
	add_child(opt)
	opt.open_on_tab(OptionsMenu.Tab.GAMEPLAY)
	await get_tree().process_frame
	await get_tree().process_frame
	var found_mg_row := false
	for e in opt._row_entries:
		if str(e.get("key", "")) == "minimal_grinding":
			found_mg_row = true
			break
	_check(found_mg_row, "OptionsMenu GAMEPLAY tab renders minimal_grinding toggle row")
	if can_capture:
		await _snap("21_options_minimal_grinding.png")
	opt.queue_free()
	await get_tree().process_frame

	var sum := CreatureSummaryPopup.new()
	add_child(sum)
	if sum.has_method("open_for_party_index"):
		sum.call("open_for_party_index", 0)
	if sum.has_method("select_tab"):
		sum.call("select_tab", 1)
	await get_tree().process_frame
	await get_tree().process_frame
	if can_capture:
		await _snap("22_summary_minimal_grinding.png")
	sum.queue_free()
	DifficultyManager.set_minimal_grinding_enabled(false, false)
	await get_tree().process_frame

	# Ensure rich state for Fossil Nursery & Basalt Haven Outpost visual inspection!
	GameState.nursery_parents = [GameState.create_creature("kindlony", 24), GameState.create_creature("finnyx", 24)]
	GameState.nursery_egg_ready = { "species_id": "kindlony" }
	for sp_i in ["kindlony", "finnyx", "cycylo", "velorix", "trilobug", "resinmaw", "sapshell", "pyrodon", "tidalyx", "verdalo", "tyrantrum", "gildodon", "ashenmaw", "monsoodon", "fulgurops", "ankylith"]:
		GameState.paleodex[sp_i] = { "seen": true, "caught": true }
	GameState.cleared_apex_trials = ["fernhollow_trial", "bogstilt_trial", "ochrebasin_trial", "sparkcrag_trial"]

	var room_specs: Array[Array] = [
		["00_ref_valencius_lab.png",          "res://overworld/valencius_lab_interior.tscn",           true],
		["01_sparkcrag_guildhall.png",        "res://scenes/interiors/SparkcragGuildhall.tscn",        true],
		["02_bogstilt_apricorn_workshop.png", "res://scenes/interiors/BogstiltApricornWorkshop.tscn",  true],
		["03_apex_battle_colosseum.png",      "res://scenes/interiors/ApexBattleColosseum.tscn",       true],
		["04_hall_of_epochs.png",             "res://scenes/interiors/HallOfEpochs.tscn",              true],
		["05_fossil_nursery.png",             "res://overworld/fossil_nursery_interior.tscn",          true],
		["06_amber_arcade.png",               "res://overworld/amber_arcade_interior.tscn",            true],
		["07_amber_preserve_lobby.png",       "res://overworld/amber_preserve_lobby.tscn",             true],
		["08_amber_preserve_dome.png",        "res://overworld/amber_preserve_dome.tscn",              true],
		["09_epoch_citadel_hub.png",          "res://overworld/epoch_citadel_hub.tscn",                true],
		["10_epoch_council_kaelen.png",       "res://overworld/chambers/council_kaelen.tscn",          true],
		["11_apex_observatory.png",           "res://overworld/apex_observatory.tscn",                 true],
		["12_hidden_grotto.png",              "res://overworld/hidden_grotto_interior.tscn",           true],
		["13_paleo_lab.png",                  "res://overworld/interiors/paleo_lab_interior.tscn",     true],
		["14_basalt_haven_outpost.png",       "res://scenes/pois/BasaltHavenOutpost.tscn",             false],
		["15_proving_pit_rental.png",         "res://scenes/pois/ProvingPitRental.tscn",               false],
		["16_fuse_crucible.png",              "res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn",  false],
		["17_amber_preserve_sanctuary.png",   "res://scenes/pois/AmberPreserveSanctuary.tscn",         false],
		["18_fernhollow_clearing.png",        "res://scenes/pois/FernhollowClearing.tscn",             false],
		["19_geyserwind_hall.png",            "res://scenes/landmarks/GeyserwindHall.tscn",            false],
		["20_ashcradle_foundry.png",          "res://scenes/landmarks/AshcradleFoundry.tscn",          false],
		["23_obsidian_syndicate_hq.png",      "res://scenes/interiors/ObsidianSyndicateHQ.tscn",       true],
	]

	for spec in room_specs:
		var fname: String = str(spec[0])
		var spath: String = str(spec[1])
		var expect_hd2d: bool = bool(spec[2])
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			_check(false, "Load scene %s" % spath)
			continue
		var inst := ps.instantiate()
		if inst.get("auto_trigger_roamer_cutscene") != null:
			inst.set("auto_trigger_roamer_cutscene", false)
		add_child(inst)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		if expect_hd2d:
			var stg := _find_hd2d_stage(inst)
			_check(stg != null, "HD2DInteriorStage mounted in %s" % spath.get_file())
		else:
			_check(inst.get("stage_root") != null, "LandmarkStageBase 3D diorama built in %s" % spath.get_file())
		if inst.has_method("build_hq_grunt_battle_context"):
			var bw: Dictionary = inst.call("build_hq_grunt_battle_context", "west") as Dictionary
			var be: Dictionary = inst.call("build_hq_grunt_battle_context", "east") as Dictionary
			var bx: Dictionary = inst.call("build_hq_executive_battle_context") as Dictionary
			var ok_parties := (bw.get("party_roster", []) as Array).size() >= 2 and (be.get("party_roster", []) as Array).size() >= 2 and (bx.get("party_roster", []) as Array).size() >= 2
			var no_starters := true
			for ctx_item in [bw, be, bx]:
				for m_v in (ctx_item.get("party_roster", []) as Array):
					if m_v is Dictionary and HabitatEncounterTables.is_starter_species(str((m_v as Dictionary).get("species_id", ""))):
						no_starters = false
			_check(ok_parties and no_starters, "ObsidianSyndicateHQ grunt & executive battles use bespoke villain squads (0 starters)")
		if can_capture:
			await _snap(fname)
		inst.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# Verify & Capture Upgraded Skyscraper Metropolises (Sparkcrag City + Syndicate HQ Exterior + Amberlink Hub) & Basalt Chasm Rift!
	await _verify_metropolis_and_rift(can_capture)


func _verify_metropolis_and_rift(can_capture: bool) -> void:
	# 1. Sparkcrag City (Grand Plaza + Obsidian Syndicate HQ Exterior)
	var spk_ps := ResourceLoader.load("res://scenes/overworld/sparkcrag_city.tscn") as PackedScene
	if spk_ps != null:
		var spk := spk_ps.instantiate() as OverworldZone2D
		add_child(spk)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		_check(spk.hd2d_stage != null, "Sparkcrag City mounts full 3D HD2DOverworldStage")
		var walker_cnt := 0
		var dino_cnt := 0
		var has_hq_bldg := false
		for ch in spk.ysort_entities.get_children():
			if ch is TownWalkerNPC:
				walker_cnt += 1
			elif ch is TownAmbientDino:
				dino_cnt += 1
			elif ch is OverworldBuilding and (ch as OverworldBuilding).building_id == "obsidian_syndicate_hq":
				has_hq_bldg = true
		_check(has_hq_bldg, "Sparkcrag City contains enterable Obsidian Syndicate HQ mega-building")
		_check(walker_cnt >= 8 and dino_cnt >= 3, "Sparkcrag City is alive with bustling city NPCs & partner dinos (walkers=%d, dinos=%d)" % [walker_cnt, dino_cnt])
		if can_capture:
			await _snap("24_sparkcrag_city_plaza.png")
		# Pan player cleanly to Obsidian Syndicate HQ forecourt (516, 200) to inspect the towering HQ facade + sentries!
		if is_instance_valid(spk.player):
			spk.player.global_position = Vector2(516.0, 212.0)
			if is_instance_valid(spk.hd2d_stage):
				spk.hd2d_stage.call("_snap_camera_to_player")
			await get_tree().process_frame
			await get_tree().process_frame
			if can_capture:
				await _snap("25_sparkcrag_syndicate_hq_exterior.png")
		spk.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# 2. Amberlink Hub (Central Jurassic Metropolis in full HD-2D!)
	var amb_ps := ResourceLoader.load("res://scenes/overworld/amberlink_hub.tscn") as PackedScene
	if amb_ps != null:
		var amb := amb_ps.instantiate() as OverworldZone2D
		add_child(amb)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		_check(amb.hd2d_stage != null, "Amberlink Hub mounts full 3D HD2DOverworldStage")
		if can_capture:
			await _snap("26_amberlink_hub_metropolis.png")
		amb.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# 3. Basalt Chasm Chrono-Rift (verify HD-2D 3D stage!)
	var rift_ps := ResourceLoader.load("res://scenes/landmarks/BasaltChasmChronoRift.tscn") as PackedScene
	if rift_ps != null:
		var rift := rift_ps.instantiate()
		add_child(rift)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		_check(rift.get("hd2d_stage") != null, "BasaltChasmChronoRift mounts 3D HD2DStage")
		if can_capture:
			await _snap("27_basalt_chasm_chrono_rift.png")
		rift.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


func _find_hd2d_stage(nd: Node) -> HD2DInteriorStage:
	if nd is HD2DInteriorStage:
		return nd as HD2DInteriorStage
	for ch in nd.get_children():
		var f := _find_hd2d_stage(ch)
		if f != null:
			return f
	return null


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var p := ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
		img.save_png(p)

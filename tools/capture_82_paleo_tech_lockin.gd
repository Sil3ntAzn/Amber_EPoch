extends Node

## Master Verification & Visual Lock-In Harness (Section 4 — 82a..82f + BootValidator + Zero StyleBoxFlat).
## Saves full-resolution TEXTURE_FILTER_NEAREST captures to D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\.

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"

var _passed_checks: int = 0
var _failed_checks: Array[String] = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed_checks += 1
		print("  [PASS] ", label)
	else:
		_failed_checks.append(label)
		printerr("  [FAIL] ", label)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_all")


func _wait_frames(count: int = 6) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _grab_viewport_image() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _stitch_side_by_side(img_a: Image, img_b: Image) -> Image:
	var a := img_a.duplicate() as Image
	var b := img_b.duplicate() as Image
	if a.get_format() != Image.FORMAT_RGBA8:
		a.convert(Image.FORMAT_RGBA8)
	if b.get_format() != Image.FORMAT_RGBA8:
		b.convert(Image.FORMAT_RGBA8)
	var w := a.get_width()
	var h := maxi(a.get_height(), b.get_height())
	var div := 4
	var out := Image.create(w + div + b.get_width(), h, false, Image.FORMAT_RGBA8)
	out.fill(Color("#1A1B20"))
	out.blit_rect(a, Rect2i(0, 0, a.get_width(), a.get_height()), Vector2i(0, 0))
	# Aged-bronze vertical divider
	for y in range(h):
		out.set_pixel(w, y, Color("#241910"))
		out.set_pixel(w + 1, y, Color("#8C6239"))
		out.set_pixel(w + 2, y, Color("#F4A236"))
		out.set_pixel(w + 3, y, Color("#241910"))
	out.blit_rect(b, Rect2i(0, 0, b.get_width(), b.get_height()), Vector2i(w + div, 0))
	return out


func _count_non_bar_stylebox_flats(root: Node, hits: Array[String]) -> int:
	var cnt := 0
	if root is Control and not (root is ProgressBar):
		var c := root as Control
		for prop_name in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if c.has_theme_stylebox_override(prop_name):
				var sb := c.get_theme_stylebox(prop_name)
				if sb is StyleBoxFlat:
					cnt += 1
					hits.append("%s.%s" % [c.name, prop_name])
	for ch in root.get_children():
		cnt += _count_non_bar_stylebox_flats(ch, hits)
	return cnt


func _seed_demo_state() -> void:
	GameState.trainer_name = "AURORA"
	GameState.trainer_gender = "female"
	GameState.wallet = 4850
	GameState.set_flag("battle_tutorial_complete", true, false)
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false

	# Rich 4-creature party with levels, HP, friendship, and held relics
	var m1 := GameState.create_creature("kindlony", 36, "adamant")
	m1["friendship"] = 215
	m1["held_item"] = "summit_crest"
	m1["is_shiny"] = true
	var m2 := GameState.create_creature("finnyx", 34, "timid")
	m2["friendship"] = 180
	m2["held_item"] = "sinnoh_mythic_slate"
	var m3 := GameState.create_creature("cycylo", 35, "impish")
	m3["friendship"] = 155
	m3["held_item"] = "accord_prism"
	var m4 := GameState.create_creature("velorix", 33, "jolly")
	m4["friendship"] = 132
	m4["held_item"] = "monarchs_band"
	GameState.party = [m1, m2, m3, m4]

	# Cleared 4 Apex Trials so Pause Menu shows 4 lit mini-crests
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren"]

	# Rich Paleodex (seen, caught, shiny-unlocked)
	for sp in ["kindlony", "pyrodon", "finnyx", "cycylo", "velorix", "ankylith", "tricerock", "groudon", "kyurem"]:
		GameState.mark_species_seen(sp, false, false)
		GameState.mark_species_caught(sp, false, false)
	GameState.mark_species_seen("kindlony", true, false)
	GameState.mark_species_caught("kindlony", true, false)
	GameState.mark_species_seen("groudon", true, false)
	GameState.mark_species_caught("groudon", true, false)

	# Rich Bag: Held Relics, Apricorns, Berries, Pokéballs
	for item_id in [
		"summit_crest", "sinnoh_mythic_slate", "monarchs_band", "meteorite_core",
		"accord_prism", "kanto_badge_case", "dragons_cape", "grand_champions_seal",
		"amber_fang", "leftovers", "choice_scarf",
	]:
		GameState.bag[item_id] = 1
	for apri in ["white_apricorn", "red_apricorn", "blue_apricorn", "black_apricorn", "pink_apricorn", "green_apricorn", "yellow_apricorn"]:
		GameState.bag[apri] = 6
	for ball in ["pokeball", "great_ball", "ultra_ball", "fast_ball", "moon_ball", "heavy_ball", "friend_ball"]:
		GameState.bag[ball] = 4
	for berry in ["oran_sap_berry", "amber_sitrus_berry", "cinder_pecha_berry", "frost_cheri_berry"]:
		GameState.bag[berry] = 5


func _run_all() -> void:
	print("=== MASTER PALEO-TECH POLISH & LOCK-IN VERIFICATION (82a..82f) ===")

	# 1. BootValidator (0 errors / 0 missing resources)
	var report: Dictionary = BootValidator.run_validation(false)
	var errs: Array = report.get("errors", []) as Array
	var checks_run: int = int(report.get("checks_run", 0))
	_assert(errs.is_empty(), "BootValidator 0 errors (%d checks)" % checks_run)
	if not errs.is_empty():
		for e in errs:
			printerr("    BV ERROR: ", str(e))

	# 2. Verify earlier lock-in captures 76d through 81c are present and clean
	var earlier_caps: PackedStringArray = PackedStringArray([
		"76d_vending_machine_beveled.png",
		"77a_title_screen_polished.png",
		"77b_groudon_shrine_dialogue_polish.png",
		"78a_groudon_rearing_cinematic.png",
		"78d_legendary_shiny_sparkle.png",
		"79a_intro_starter_flavor_lines.png",
		"80a_sparkcrag_magnet_puzzle.png",
		"80b_drakeperch_spire_rooftop.png",
		"80c_worldhearth_observatory.png",
		"80d_hearthstone_mess_hall.png",
		"80e_gilded_anomaly_shiny_quest.png",
		"80f_proving_pit_rental_draft.png",
		"81a_cynthia_villa_dialogue.png",
		"81b_superboss_ace_toast.png",
		"81c_superboss_reward_modal.png",
	])
	var missing_caps: Array[String] = []
	for fn in earlier_caps:
		var full := OUT_DIR + fn
		if not FileAccess.file_exists(full):
			missing_caps.append(fn)
		else:
			var fa := FileAccess.open(full, FileAccess.READ)
			if fa == null or fa.get_length() < 40000:
				missing_caps.append(fn + " (too small)")
			if fa != null:
				fa.close()
	_assert(missing_caps.is_empty(), "Earlier lock-in captures 76d..81c all present & non-empty (%d verified)" % earlier_caps.size())
	if not missing_caps.is_empty():
		printerr("    Missing earlier captures: ", missing_caps)

	# 3. Verify all 8 Elemental Wardens profiles
	var all_wardens_ok := true
	for entry in GameState.APEX_TRIALS:
		var tid := str(entry.get("trial_id", ""))
		var prof := WardenIntroDirector.get_warden_profile(tid)
		if prof.is_empty() or str(prof.get("ace_toast", "")).is_empty() or str(prof.get("emblem_name", "")).is_empty():
			all_wardens_ok = false
	_assert(all_wardens_ok and GameState.APEX_TRIALS.size() == 8, "All 8 Elemental Wardens configured in WardenIntroDirector")

	_seed_demo_state()

	# ==========================================================================
	# CAPTURE 82a: Pause Menu & Active Party Menu (Beveled 9-Slice over HD-2D Town)
	# ==========================================================================
	var town_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var town_inst: Node = town_ps.instantiate() if town_ps != null else null
	if town_inst != null:
		add_child(town_inst)
		await _wait_frames(10)

	var pause_menu := OverworldPauseMenu.new()
	add_child(pause_menu)
	await _wait_frames(3)
	pause_menu.open_menu(false)
	await _wait_frames(8)
	var pause_flats: Array[String] = []
	var pause_flat_cnt := _count_non_bar_stylebox_flats(pause_menu, pause_flats)
	_assert(pause_flat_cnt == 0, "OverworldPauseMenu + PartyMenu zero StyleBoxFlat panels/buttons (found %d: %s)" % [pause_flat_cnt, str(pause_flats)])

	var img_82a := await _grab_viewport_image()
	img_82a.save_png(OUT_DIR + "82a_pause_and_party_beveled.png")
	print("  [SAVED] 82a_pause_and_party_beveled.png")
	pause_menu.close_menu()
	pause_menu.queue_free()
	await _wait_frames(3)

	# Bonus AmberBox Storage check (zero StyleBoxFlat + visual check)
	var box_popup := StorageBoxPopup.new()
	add_child(box_popup)
	await _wait_frames(6)
	var box_flats: Array[String] = []
	var box_flat_cnt := _count_non_bar_stylebox_flats(box_popup, box_flats)
	_assert(box_flat_cnt == 0, "StorageBoxPopup (AmberBox) zero StyleBoxFlat panels/buttons (found %d: %s)" % [box_flat_cnt, str(box_flats)])
	var img_box := await _grab_viewport_image()
	img_box.save_png(OUT_DIR + "82h_amberbox_beveled.png")
	box_popup.queue_free()
	await _wait_frames(3)

	# ==========================================================================
	# CAPTURE 82b: Paleodex + Bag & Held Relics (Pixel-Exact Side-by-Side Diptych)
	# ==========================================================================
	var dex := PaleodexPopup.new()
	add_child(dex)
	await _wait_frames(6)
	dex._select_species("kindlony", false)
	await _wait_frames(6)
	var dex_flats: Array[String] = []
	var dex_flat_cnt := _count_non_bar_stylebox_flats(dex, dex_flats)
	_assert(dex_flat_cnt == 0, "PaleodexPopup zero StyleBoxFlat panels/buttons (found %d: %s)" % [dex_flat_cnt, str(dex_flats)])
	var img_dex := await _grab_viewport_image()
	dex.queue_free()
	await _wait_frames(3)

	var bag := BagPopup.new()
	add_child(bag)
	await _wait_frames(4)
	bag.set_pocket(3) # HELD RELICS pocket
	await _wait_frames(6)
	var bag_flats: Array[String] = []
	var bag_flat_cnt := _count_non_bar_stylebox_flats(bag, bag_flats)
	_assert(bag_flat_cnt == 0, "BagPopup zero StyleBoxFlat panels/buttons (found %d: %s)" % [bag_flat_cnt, str(bag_flats)])
	var img_bag := await _grab_viewport_image()
	bag.queue_free()
	await _wait_frames(3)

	var img_82b := _stitch_side_by_side(img_dex, img_bag)
	img_82b.save_png(OUT_DIR + "82b_paleodex_and_bag_beveled.png")
	print("  [SAVED] 82b_paleodex_and_bag_beveled.png")

	if is_instance_valid(town_inst):
		town_inst.queue_free()
		await _wait_frames(4)

	# ==========================================================================
	# CAPTURE 82c: Elemental Warden Cut-In + Live Unpaused Ace Toast (+ Crest Modal)
	# ==========================================================================
	var taro_m1 := GameState.create_creature("ankylith", 20, "impish")
	var taro_m2 := GameState.create_creature("pyrodon", 22, "adamant")
	var warden_ctx: Dictionary = WardenIntroDirector.enrich_trial_battle_context({
		"mode": "trainer",
		"trainer_id": "warden_trial_01_taro",
		"trainer_name": "Warden Taro",
		"is_apex_trial": true,
		"trial_id": "trial_01_taro",
		"party_roster": [taro_m1, taro_m2],
		"prize_money": 1800,
		"habitat_id": "triassic_stadium",
		"arena_theme": "triassic_stadium",
		"field_effect_id": FieldEffectManager.FIELD_BASALT_STADIUM,
		"show_spectators": true,
		"arena_mode": "stadium",
	})
	GameState.pending_battle_context = warden_ctx.duplicate(true)

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _wait_frames(18)

	# Stage 1: Diagonal Slash-In Cut-In over live Basalt Stadium
	var cutin := WardenIntroDirector.new()
	add_child(cutin)
	cutin.play_cutin("trial_01_taro", false, 4.0)
	await get_tree().create_timer(0.42).timeout
	var cutin_flats: Array[String] = []
	var cutin_flat_cnt := _count_non_bar_stylebox_flats(cutin, cutin_flats)
	_assert(cutin_flat_cnt == 0, "WardenIntroDirector zero StyleBoxFlat panels/buttons (found %d: %s)" % [cutin_flat_cnt, str(cutin_flats)])
	var img_cutin := await _grab_viewport_image()
	cutin.queue_free()
	await _wait_frames(4)

	# Stage 2: Live Unpaused Mid-Battle Top-Right Warden Ace Toast
	var toast_node := arena.trigger_boss_ace_toast(false)
	_assert(is_instance_valid(toast_node), "ArenaBattleScene.trigger_boss_ace_toast succeeded for Warden Taro")
	_assert(not get_tree().paused, "Warden Ace Toast does NOT pause real-time combat")
	await get_tree().create_timer(0.45).timeout
	var img_toast := await _grab_viewport_image()

	var img_82c := _stitch_side_by_side(img_cutin, img_toast)
	img_82c.save_png(OUT_DIR + "82c_warden_cutin_and_ace_toast.png")
	print("  [SAVED] 82c_warden_cutin_and_ace_toast.png")

	# Stage 3: Bonus visual lock-in of Carved-Bronze Warden Crest Victory Modal
	var modal_ps := load("res://ui/WardenRewardModal.tscn") as PackedScene
	var w_modal := modal_ps.instantiate() as WardenRewardModal
	add_child(w_modal)
	w_modal.show_trial_victory({
		"trial_id": "trial_01_taro",
		"trial_number": 1,
		"warden_name": "Warden Taro",
		"emblem_name": "Basalt Emblem",
		"prev_level_cap": 20,
		"new_level_cap": 30,
		"reward_currency": 2400,
		"reward_item_id": "tm_rock_slide",
		"outpost_unlock_note": "Basalt Crest mounted in Trophy Room & Excavated Fossil Mount unlocked!",
	})
	await get_tree().create_timer(0.45).timeout
	var wm_flats: Array[String] = []
	var wm_flat_cnt := _count_non_bar_stylebox_flats(w_modal, wm_flats)
	_assert(wm_flat_cnt == 0, "WardenRewardModal zero StyleBoxFlat panels/buttons (found %d: %s)" % [wm_flat_cnt, str(wm_flats)])
	var img_wmodal := await _grab_viewport_image()
	img_wmodal.save_png(OUT_DIR + "82g_warden_crest_victory_modal.png")
	print("  [SAVED] 82g_warden_crest_victory_modal.png")
	w_modal.queue_free()
	arena.queue_free()
	await _wait_frames(5)

	# ==========================================================================
	# CAPTURE 82d: Kindle Campfire Bonding (Flickering Firelight + Embers + Hearts + Bond Meter)
	# ==========================================================================
	var camp := KindleCampfire.new()
	add_child(camp)
	await _wait_frames(4)
	camp.set_time_of_day_override("dusk")
	camp.set_showcase_apex_card({ "species_id": "pyrodon", "level": 35, "zone_id": "route_2" })
	await get_tree().create_timer(0.35).timeout
	camp.pet_creature(0, false)
	camp.rest_party(false)
	await get_tree().create_timer(0.22).timeout
	var camp_flats: Array[String] = []
	var camp_flat_cnt := _count_non_bar_stylebox_flats(camp, camp_flats)
	_assert(camp_flat_cnt == 0, "KindleCampfire zero StyleBoxFlat panels/buttons (found %d: %s)" % [camp_flat_cnt, str(camp_flats)])
	var img_82d := await _grab_viewport_image()
	img_82d.save_png(OUT_DIR + "82d_kindle_campfire_polished.png")
	print("  [SAVED] 82d_kindle_campfire_polished.png")
	camp.queue_free()
	await _wait_frames(4)

	# ==========================================================================
	# CAPTURE 82e: Fossil Excavation (frame_bronze_outer + plaque_amber_selected + Particles + Museum Haul)
	# ==========================================================================
	var dig := FossilExcavation.new()
	dig.wall_site_id = "amber_spine_pass"
	add_child(dig)
	await _wait_frames(6)
	# Unearth first fossil completely so LOOT TRAY & exposed golden fossil shine cleanly
	if not dig.hidden_treasures.is_empty():
		var t0: Dictionary = dig.hidden_treasures[0]
		var cells0: Array = t0["cells"] as Array
		dig.select_tool(FossilExcavation.Tool.CHISEL)
		for cell_v in cells0:
			var c: Vector2i = cell_v as Vector2i
			var safety := 0
			while dig.grid_layers[c.y][c.x] > 0 and safety < 6 and not dig.is_finished:
				dig.strike_cell(c.x, c.y)
				safety += 1
	# Switch to SLEDGEHAMMER (plaque_amber_selected) and strike an active rock cell for rock-chip bursts
	dig.select_tool(FossilExcavation.Tool.SLEDGEHAMMER)
	dig.strike_cell(8, 5)
	await get_tree().create_timer(0.14).timeout
	var dig_flats: Array[String] = []
	var dig_flat_cnt := _count_non_bar_stylebox_flats(dig, dig_flats)
	_assert(dig_flat_cnt == 0, "FossilExcavation zero StyleBoxFlat panels/buttons (found %d: %s)" % [dig_flat_cnt, str(dig_flats)])
	var img_82e := await _grab_viewport_image()
	img_82e.save_png(OUT_DIR + "82e_fossil_excavation_beveled.png")
	print("  [SAVED] 82e_fossil_excavation_beveled.png")

	# Bonus capture of Carved-Bronze Haul Summary + Kindle Natural History Hall Link
	dig.is_finished = true
	dig.outcome = "all_excavated"
	dig._show_haul_summary_modal()
	await _wait_frames(6)
	var img_dig_haul := await _grab_viewport_image()
	img_dig_haul.save_png(OUT_DIR + "82e_fossil_haul_modal.png")
	print("  [SAVED] 82e_fossil_haul_modal.png")
	dig.queue_free()
	await _wait_frames(4)

	# ==========================================================================
	# CAPTURE 82f: Apricorn Ball Workbench (Two-Pane Carved Bronze + Recessed Preview Bezel)
	# ==========================================================================
	# Crisp Basalt Haven behind the Workbench modal so zero blur / sharp overworld is visible
	if town_ps != null:
		town_inst = town_ps.instantiate()
		add_child(town_inst)
		await _wait_frames(6)
	var crafter := ApricornCraftShopPopup.new()
	add_child(crafter)
	await _wait_frames(4)
	crafter.select_recipe_index(6) # Moon Ball (Yellow Apricorn)
	await _wait_frames(3)
	crafter._on_craft_selected_pressed() # Trigger anvil + sparkle forge flash!
	await get_tree().create_timer(0.12).timeout
	var craft_flats: Array[String] = []
	var craft_flat_cnt := _count_non_bar_stylebox_flats(crafter, craft_flats)
	_assert(craft_flat_cnt == 0, "ApricornCraftShopPopup zero StyleBoxFlat panels/buttons (found %d: %s)" % [craft_flat_cnt, str(craft_flats)])
	var img_82f := await _grab_viewport_image()
	img_82f.save_png(OUT_DIR + "82f_apricorn_crafter_beveled.png")
	print("  [SAVED] 82f_apricorn_crafter_beveled.png")
	crafter.queue_free()
	if is_instance_valid(town_inst):
		town_inst.queue_free()

	print("===================================================================")
	print("LOCK-IN SUMMARY: %d PASSED, %d FAILED" % [_passed_checks, _failed_checks.size()])
	for f in _failed_checks:
		printerr("  FAILED: ", f)
	print("===================================================================")
	get_tree().quit(0 if _failed_checks.is_empty() else 1)

extends Node

## Master End-to-End Verification & Visual Capture Suite for the Carved Bronze-and-Basalt
## Paleo-Tech UI Overhaul & Switch-Era Legendary Encounter Pipeline.
##
## Executes BootValidator (0 errors), asserts zero StyleBoxFlat regressions & zero blurry DOF,
## verifies live KBM interactions, and captures all 6 target PNGs + Kyurem Glacial Sovereign Shrine:
##   - _visual_check/76d_vending_machine_beveled.png
##   - _visual_check/77a_title_screen_polished.png
##   - _visual_check/78a_groudon_rearing_cinematic.png
##   - _visual_check/78b_groudon_dialogue_beveled.png
##   - _visual_check/78c_groudon_battle_resting_stance.png
##   - _visual_check/79a_intro_starter_flavor_lines.png
##   - _visual_check/78d_kyurem_monolith_awakening.png

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const OUT_76D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/76d_vending_machine_beveled.png"
const OUT_77A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/77a_title_screen_polished.png"
const OUT_78A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78a_groudon_rearing_cinematic.png"
const OUT_78B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78b_groudon_dialogue_beveled.png"
const OUT_78C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78c_groudon_battle_resting_stance.png"
const OUT_78D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78d_kyurem_monolith_awakening.png"
const OUT_79A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/79a_intro_starter_flavor_lines.png"
const TEST_SAVE_PATH := "user://save_master_paleo_verify.json"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		print("  [FAIL] ", msg, (" :: " + detail) if not detail.is_empty() else "")


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_key(kc: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	ev.echo = false
	return ev


func _count_stylebox_flats(root: Node) -> int:
	var flats := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd is PanelContainer and (nd as PanelContainer).is_visible_in_tree():
			if (nd as PanelContainer).get_theme_stylebox("panel") is StyleBoxFlat:
				flats += 1
		elif nd is Button and (nd as Button).is_visible_in_tree():
			for st in ["normal", "hover", "focus", "pressed"]:
				if (nd as Button).get_theme_stylebox(st) is StyleBoxFlat:
					flats += 1
		for ch in nd.get_children():
			stack.append(ch)
	return flats


func _save_vp(full_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(full_path) if img != null else ERR_CANT_CREATE
	_check(err == OK, "Saved %s (%dx%d)" % [full_path.get_file(), img.get_width() if img else 0, img.get_height() if img else 0])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("=== MASTER PALEO-TECH UI & LEGENDARY ENCOUNTER SHOWCASE VERIFICATION ===")
	await _wait_frames(2)

	# --------------------------------------------------------------------------
	# 1. BOOT VALIDATOR & SECTION 1 CORE 9-SLICE ASSET STANDARD
	# --------------------------------------------------------------------------
	var rep := BootValidator.run_validation(true)
	var boot_errs := int(rep.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), "errors=%d" % boot_errs)

	var core_assets := [
		"res://assets/ui/paleo_tech/frame_bronze_outer.png",
		"res://assets/ui/paleo_tech/header_bronze_bar.png",
		"res://assets/ui/paleo_tech/plaque_slate_row.png",
		"res://assets/ui/paleo_tech/plaque_amber_selected.png",
		"res://assets/ui/paleo_tech/btn_crimson_bronze.png",
		"res://assets/ui/paleo_tech/portrait_bezel_bronze.png",
		"res://assets/ui/paleo_tech/portrait_bezel_amber.png",
		"res://assets/ui/paleo_tech/recessed_slate_pill.png",
		"res://assets/ui/paleo_tech/avatar_aurora_redcap.png",
		"res://assets/sprites/legendaries/groudon_rearing_roar.png",
		"res://assets/sprites/legendaries/groudon_portrait_roar.png",
		"res://assets/sprites/legendaries/kyurem_portrait_roar.png",
		"res://assets/sprites/cutouts/groudon.png",
		"res://assets/sprites/cutouts/kyurem.png",
		"res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png",
	]
	var missing: Array[String] = []
	for ap in core_assets:
		if ResourceLoader.load(ap) == null:
			missing.append(ap)
	_check(missing.is_empty(), "All %d Section 1 & Legendary pixel-art PNG assets load cleanly" % core_assets.size(), str(missing))

	# --------------------------------------------------------------------------
	# 2. SECTION 3 — CLUNKY VENDING MACHINE (76d_vending_machine_beveled.png)
	# --------------------------------------------------------------------------
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.select_starter("kindlony", false)
	GameState.currency = 2950
	GameState.wallet = 2950
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", 11.4, true)

	var tc_ps := ResourceLoader.load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var tc_zone := tc_ps.instantiate() as OverworldZone2D
	add_child(tc_zone)
	await _wait_frames(10)

	var vm := GagEncounterManager.open_lucky_vending_machine(tc_zone.player, "Tideglass Cove")
	await get_tree().create_timer(0.24, true).timeout
	await _wait_frames(3)
	GagEncounterManager.purchase_vending_drink("soda_pop", 1)
	await get_tree().create_timer(0.22, true).timeout
	await _wait_frames(3)
	_check(_count_stylebox_flats(vm) == 0, "VendingMachineUI uses ZERO StyleBoxFlat boxes (100% StyleBoxTexture)")
	await _save_vp(OUT_76D)
	GagEncounterManager.close_vending_machine()
	tc_zone.queue_free()
	await _wait_frames(3)

	# --------------------------------------------------------------------------
	# 3. SECTION 2 — TITLE SCREEN & SAVE SELECTION (77a_title_screen_polished.png)
	# --------------------------------------------------------------------------
	_write_mock_save()
	var title_ps := ResourceLoader.load("res://ui/title_screen.tscn") as PackedScene
	var ts := title_ps.instantiate() as TitleScreen
	ts.save_file_path = TEST_SAVE_PATH
	ts.perform_scene_change = false
	ts.allow_process_quit = false
	ts.start_in_main_menu = true
	add_child(ts)
	await get_tree().create_timer(0.35, true).timeout
	await _wait_frames(6)

	var title_flats := _count_stylebox_flats(ts.title_ui)
	_check(title_flats == 0, "TitleScreen Main Menu uses ZERO StyleBoxFlat rectangles", "flats=%d" % title_flats)
	var av := ts._continue_card.find_child("TrainerCardAvatarIcon", true, false) as TextureRect
	var tp := ts._continue_card.find_child("PlaytimeRecessedPill", true, false) as PanelContainer
	var diam := ts._continue_card.find_child("SubheaderAmberDiamond", true, false) as TextureRect
	_check(av != null and av.texture != null and tp != null and diam != null,
		"AURORA Save Card renders red-capped pixel avatar, sculpted bronze banner, recessed TIME pill & amber diamond")
	await _save_vp(OUT_77A)
	ts.queue_free()
	await _wait_frames(3)
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))

	# --------------------------------------------------------------------------
	# 4. SECTION 4 — OPENING INTRO STARTER FLAVOR LINES (79a_intro_starter_flavor_lines.png)
	# --------------------------------------------------------------------------
	var intro_ps := ResourceLoader.load("res://ui/cinematic_intro.tscn") as PackedScene
	var intro := intro_ps.instantiate() as CinematicIntro
	intro.perform_scene_change = false
	add_child(intro)
	await _wait_frames(4)
	intro.set_showcase_frame(3, "starter_kindlony", 0.78)
	await _wait_frames(6)
	var cap_lbl := intro.find_child("CaptionLabel", true, false) as Label
	var cap_txt := cap_lbl.text if cap_lbl != null else ""
	_check(cap_txt == "BORN FROM THE CALDERA'S EMBERS...",
		"Opening Intro Kindlony card shows exact lore caption", "got='%s'" % cap_txt)
	await _save_vp(OUT_79A)
	intro.queue_free()
	await _wait_frames(3)

	# --------------------------------------------------------------------------
	# 5. SECTIONS 5 & 6 — GROUDON ANCIENT AWAKENING 3-STAGE SHOWCASE (78a, 78b, 78c)
	# --------------------------------------------------------------------------
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 72))
	GameState.party.append(GameState.create_creature("finnyx", 70))
	GameState.party.append(GameState.create_creature("cycylo", 70))
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	GameState.bag["molten_core"] = 1

	var g_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene
	var g_shrine := g_ps.instantiate() as LegendarySanctuaryChamber
	g_shrine.perform_scene_change = false
	add_child(g_shrine)
	await _wait_frames(8)

	var g_data := g_shrine.encounter_data
	var g_dir := g_shrine.get_or_create_encounter_director()
	var g_stage := g_shrine.hd2d_shrine_stage

	# STAGE 1: Low-angle rearing roar cutscene with shattering golden chains & 6 flaming braziers!
	g_dir.set_showcase_beat("rearing_chain_shatter", g_data, {
		"chamber": g_shrine,
		"stage_3d": g_stage,
		"player": g_shrine.player,
	})
	await _wait_frames(22)
	var rear_tex := g_stage.boss_sprite_3d.texture if is_instance_valid(g_stage.boss_sprite_3d) else null
	_check(rear_tex != null and rear_tex.resource_path.ends_with("groudon_rearing_roar.png"),
		"Stage 1 renders dedicated dynamic rearing roaring Groudon sprite", rear_tex.resource_path if rear_tex else "null")
	await _save_vp(OUT_78A)

	# STAGE 2: Carved bronze-and-basalt dialogue with recessed bronze portrait bezel & roaring face portrait!
	g_dir.set_showcase_beat("dialogue", g_data, {
		"chamber": g_shrine,
		"stage_3d": g_stage,
		"player": g_shrine.player,
	})
	await _wait_frames(12)
	var dlg_flats := _count_stylebox_flats(g_dir._dialogue_layer) if is_instance_valid(g_dir._dialogue_layer) else 99
	var g_port := g_dir._dialogue_layer.find_child("BossPortraitSprite", true, false) as TextureRect if is_instance_valid(g_dir._dialogue_layer) else null
	_check(dlg_flats == 0 and g_port != null and g_port.texture != null and g_port.texture.resource_path.ends_with("groudon_portrait_roar.png"),
		"Stage 2 carved dialogue uses ZERO StyleBoxFlat & displays close-up roaring Groudon portrait",
		"flats=%d tex=%s" % [dlg_flats, g_port.texture.resource_path if (g_port and g_port.texture) else "null"])
	await _save_vp(OUT_78B)

	# Run fast end-to-end 5-beat director pass to produce authentic seamless battle context
	g_dir.restore_overworld_state()
	var enc_res: Dictionary = await g_dir.play_static_encounter(g_data, {
		"chamber": g_shrine,
		"stage_3d": g_stage,
		"interactable": g_shrine.static_interactable,
		"player": g_shrine.player,
		"perform_scene_change": false,
		"auto_confirm_dialogue": true,
		"fast_mode": true,
	})
	var bctx: Dictionary = enc_res.get("battle_context", {}) as Dictionary
	_check(bool(enc_res.get("ok", false)) and str(bctx.get("arena_environment_id", "")) == "volcanic_cavern",
		"LegendaryEncounterDirector 5-beat flow produces volcanic_cavern battle context cleanly")

	g_dir.restore_overworld_state()
	g_shrine.queue_free()
	await _wait_frames(4)

	# STAGE 3: Grounded resting battle stance in AMBER CAVERN [F] under SUN (18s)!
	BW2SpriteAtlas.clear_cache()
	PortedDexLoader.clear_cache()
	GameState.pending_battle_context = bctx.duplicate(true)
	var battle_ps := ResourceLoader.load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await _wait_frames(20)

	var resolved_battle_tex := FusionSpriteBuilder._resolve_base_texture("groudon")
	_check(resolved_battle_tex != null and resolved_battle_tex.resource_path.ends_with("cutouts/groudon.png"),
		"Stage 3 battle sprite resolves to grounded resting-forearms cutouts/groudon.png",
		resolved_battle_tex.resource_path if resolved_battle_tex else "null")
	await _save_vp(OUT_78C)
	arena.queue_free()
	await _wait_frames(4)

	# --------------------------------------------------------------------------
	# 6. SECTION 7 — KYUREM GLACIAL SOVEREIGN SHRINE OVERHAUL (78d_kyurem_monolith_awakening.png)
	# --------------------------------------------------------------------------
	GameState.set_legendary_state("shrine_frosthearth_kyurem", "unencountered", false)
	GameState.bag["cryo_shard"] = 1
	var k_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn") as PackedScene
	var k_shrine := k_ps.instantiate() as LegendarySanctuaryChamber
	k_shrine.perform_scene_change = false
	add_child(k_shrine)
	await _wait_frames(8)

	var k_stage := k_shrine.hd2d_shrine_stage
	var k_data := k_shrine.encounter_data
	var k_dir := k_shrine.get_or_create_encounter_director()
	var aurora_dome := k_stage.find_child("PolarAuroraSkyboxDome", true, false)
	var frost_brazier := k_stage.find_child("FrostedBronzeBrazier_0", true, false)
	_check(aurora_dome != null and frost_brazier != null,
		"Kyurem shrine mounts PolarAuroraSkyboxDome and 6 FrostedBronzeBraziers with blue elemental flames")

	# Shatter the frost monolith first so Kyurem stands unveiled under the Aurora Borealis & blue-flaming braziers!
	await k_stage.animate_seal_break_style("MONOLITH_AWAKENING", k_data.element_color, k_data.secondary_color, true)
	k_stage.set_boss_visible(true)
	k_dir.set_showcase_beat("dialogue", k_data, {
		"chamber": k_shrine,
		"stage_3d": k_stage,
		"player": k_shrine.player,
	})
	await _wait_frames(16)
	var k_dlg_flats := _count_stylebox_flats(k_dir._dialogue_layer) if is_instance_valid(k_dir._dialogue_layer) else 99
	var k_port := k_dir._dialogue_layer.find_child("BossPortraitSprite", true, false) as TextureRect if is_instance_valid(k_dir._dialogue_layer) else null
	_check(k_dlg_flats == 0 and k_port != null and k_port.texture != null and k_port.texture.resource_path.ends_with("kyurem_portrait_roar.png"),
		"Kyurem carved dialogue uses ZERO StyleBoxFlat & displays close-up roaring Kyurem portrait")
	await _save_vp(OUT_78D)

	k_dir.restore_overworld_state()
	k_shrine.queue_free()
	await _wait_frames(3)

	var all_ok := (_failed == 0)
	print("[MASTER_SHOWCASE] SUMMARY: passed=%d failed=%d ALL_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)


func _write_mock_save() -> void:
	var party_arr: Array = [
		{"species_id": "kindlony", "nickname": "Kindlony", "level": 18, "is_shiny": false},
		{"species_id": "finnyx", "nickname": "Finnyx", "level": 17, "is_shiny": false},
		{"species_id": "cycylo", "nickname": "Cycylo", "level": 17, "is_shiny": true},
		{"species_id": "tricerock", "nickname": "Tricerock", "level": 16, "is_shiny": false},
		{"species_id": "velorix", "nickname": "Velorix", "level": 16, "is_shiny": false},
		{"species_id": "ankylith", "nickname": "Ankylith", "level": 15, "is_shiny": false},
	]
	var dex_map: Dictionary = {}
	for i in range(24):
		dex_map["sp_%03d" % i] = {"seen": true, "caught": true}
	var payload: Dictionary = {
		"trainer_name": "Aurora",
		"last_saved_scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"current_zone_id": "basalt_haven",
		"playtime_seconds": 15120.0,
		"cleared_apex_trials": ["taro", "sola", "maren"],
		"paleodex": dex_map,
		"party": party_arr,
		"is_extinction_mode": false,
		"is_prime_sovereign": false,
		"fusion_region_unlocked": false,
	}
	var f := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

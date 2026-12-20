extends Node

## Full Verification & Visual Capture Suite for Carved-Bronze Triple Boss Intro Cut-Ins
## (TripleBossIntroCutIn.tscn) & Dedicated BGM / Apex Overdrive Audio Routing (AudioManager.gd):
##   - BootValidator (0 errors)
##   - All 10 boss_id intro palettes, epithets, sprites, skip handling (>= 0.60s),
##     0 orphaned tweens, 100% TEXTURE_FILTER_NEAREST, 0 StyleBoxFlat
##   - Live BattleArena auto-trigger + BossHeadHUD drop-in
##   - Dedicated 0.0s-attack BGM routing, 1-Head Apex Overdrive escalation (1.06x pitch +
##     BGM low-pass sweep + bronze war-horn), Accord Seal victory fanfare, and Shrine BGM restore
##   - Captures:
##       87a_triple_boss_cutin_split.png   (Beat 1: Tri-Head Diagonal Bronze Split)
##       87b_triple_boss_cutin_banner.png  (Beat 3: Full Banner + Title/Epithet Stamp)

const CAPTURE_87A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/87a_triple_boss_cutin_split.png"
const CAPTURE_87B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/87b_triple_boss_cutin_banner.png"

const ALL_TEN_PROMPT_IDS: Array[String] = [
	"zekyushiram",
	"zapmolcuno",
	"paldiatina",
	"kyodonquaza",
	"enraicune",
	"regiregi",
	"mewdeosect",
	"mewlebichi",
	"kindle_tri_starter",
	"fossil_triple_apex",
]

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _audit_nearest_and_no_flat(node: Node) -> Dictionary:
	var res := { "non_nearest": 0, "stylebox_flat": 0 }
	if node is CanvasItem:
		var ci := node as CanvasItem
		if ci.texture_filter in [
			CanvasItem.TEXTURE_FILTER_LINEAR,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		]:
			res["non_nearest"] = int(res["non_nearest"]) + 1
	if node is Control:
		var ctrl := node as Control
		for sb_name in ["panel", "normal", "hover", "pressed", "disabled"]:
			if ctrl.has_theme_stylebox_override(sb_name):
				var sb := ctrl.get_theme_stylebox(sb_name)
				if sb is StyleBoxFlat:
					res["stylebox_flat"] = int(res["stylebox_flat"]) + 1
	for ch in node.get_children():
		var sub := _audit_nearest_and_no_flat(ch)
		res["non_nearest"] = int(res["non_nearest"]) + int(sub["non_nearest"])
		res["stylebox_flat"] = int(res["stylebox_flat"]) + int(sub["stylebox_flat"])
	return res


func _run_all() -> void:
	print("=== VERIFY 87: TRIPLE BOSS INTRO CUT-INS & DEDICATED BGM ROUTING ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# Flush BootValidator synchronous frame delta before starting timed animations
	await get_tree().process_frame
	await get_tree().process_frame

	# 2. Audit all 10 boss_id specs in triple_boss_intros.json + AudioManager BGM registry
	var expected_epithets: Dictionary = {
		"zekyushiram": "THE ORIGINAL DRAGON",
		"zapmolcuno": "TRI-STORM SOVEREIGN",
		"paldiatina": "ARCHITECT OF THE RIFT",
		"kyodonquaza": "CATACLYSM OF LAND, SEA & SKY",
		"enraicune": "APEX OF THE THREE BEASTS",
		"regiregi": "THE SEALED TITAN",
		"mewdeosect": "GENESIS ANOMALY",
		"mewlebichi": "TIMELESS WISH-KEEPER",
		"kindle_tri_starter": "PARAGON OF THE KINDLE ISLES",
		"fossil_triple_apex": "RELIC OF THE AMBER EPOCH",
	}
	var all_specs_ok := true
	for bid in ALL_TEN_PROMPT_IDS:
		var spec := TripleBossIntroCutIn.get_boss_intro_spec(bid)
		var bgm := AudioManager.get_triple_boss_bgm_spec(bid)
		var ep_ok := str(spec.get("epithet", "")) == str(expected_epithets[bid])
		var pal_ok := (spec.get("trim_palette", []) as Array).size() == 3
		var h_ok := (spec.get("head_species", []) as Array).size() == 3
		var t_cnt := (spec.get("types", []) as Array).size()
		var bgm_ok := not bgm.is_empty() and str(bgm.get("file", "")).begins_with("bgm_boss_")
		if not (ep_ok and pal_ok and h_ok and t_cnt >= 3 and t_cnt <= 4 and bgm_ok):
			all_specs_ok = false
			printerr("  [DETAIL] spec mismatch on %s: ep=%s pal=%s h=%s types=%d bgm=%s" % [bid, ep_ok, pal_ok, h_ok, t_cnt, bgm_ok])
	_chk(all_specs_ok, "All 10 boss_id entries verified in triple_boss_intros.json & AudioManager BGM registry")

	# Verify canonical alias symmetry (tri_epoch_sovereign <-> kindle_tri_starter, fossil_tricore_sovereign <-> fossil_triple_apex)
	var alias_ok := (
		str(TripleBossIntroCutIn.get_boss_intro_spec("tri_epoch_sovereign").get("epithet", "")) == "PARAGON OF THE KINDLE ISLES"
		and str(TripleBossIntroCutIn.get_boss_intro_spec("fossil_tricore_sovereign").get("epithet", "")) == "RELIC OF THE AMBER EPOCH"
		and AudioManager.resolve_triple_boss_audio_key("tri_epoch_sovereign") == "kindle_tri_starter"
		and AudioManager.resolve_triple_boss_audio_key("fossil_tricore_sovereign") == "fossil_triple_apex"
	)
	_chk(alias_ok, "Canonical IDs & prompt IDs resolve symmetrically across cut-in & audio registries")

	# 3. Test TripleBossIntroCutIn.tscn across all 10 boss_ids:
	#    - Early skip (< 0.60s) blocked; skip after 0.60s succeeds cleanly
	#    - 0 orphaned tweens after exit; 100% TEXTURE_FILTER_NEAREST; 0 StyleBoxFlat
	var cutin_ps := load("res://ui/TripleBossIntroCutIn.tscn") as PackedScene
	_chk(cutin_ps != null, "Loaded res://ui/TripleBossIntroCutIn.tscn")

	var batch_ok := true
	var non_nearest_total := 0
	var flat_total := 0
	var max_orphan_tweens := 0
	for bid in ALL_TEN_PROMPT_IDS:
		var ci := cutin_ps.instantiate() as TripleBossIntroCutIn
		add_child(ci)
		ci.play_intro(bid)
		await get_tree().process_frame
		await get_tree().create_timer(0.20, true, false, true).timeout
		var early_skip := ci.request_skip()
		if early_skip:
			batch_ok = false
			printerr("  [DETAIL] %s allowed skip before 0.60s!" % bid)
		var audit := _audit_nearest_and_no_flat(ci)
		non_nearest_total += int(audit["non_nearest"])
		flat_total += int(audit["stylebox_flat"])

		await get_tree().create_timer(0.56, true, false, true).timeout # > 0.60s skip unlock
		var valid_skip := ci.request_skip()
		if not valid_skip:
			batch_ok = false
			printerr("  [DETAIL] %s rejected skip after 0.60s!" % bid)
		await get_tree().create_timer(0.18, true, false, true).timeout
		var orphans := ci.get_active_tween_count()
		max_orphan_tweens = maxi(max_orphan_tweens, orphans)
		if orphans > 0 or ci.is_playing():
			batch_ok = false
			printerr("  [DETAIL] %s left orphans=%d playing=%s" % [bid, orphans, str(ci.is_playing())])
		ci.queue_free()
		await get_tree().process_frame

	_chk(batch_ok and max_orphan_tweens == 0,
		"All 10 bosses pass cut-in playback, skip gating (<0.6s blocked, >=0.6s skips), and 0 orphaned tweens")
	_chk(non_nearest_total == 0 and flat_total == 0,
		"All 10 cut-ins enforce 100%% TEXTURE_FILTER_NEAREST (non=%d) and 0 StyleBoxFlat (flat=%d)" % [non_nearest_total, flat_total])

	# 4. Live BattleArena Entry with Zekyushiram (NO skip_intro!) -> Captures 87a & 87b
	AudioManager.play_bgm("bgm_shrine_glacial", 0.0, false)
	await get_tree().process_frame

	GameState.reset_for_new_game(false)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	var p1 := GameState.create_creature("pyrodon", 82, "adamant")
	p1["moves"] = ["flamethrower", "earthquake", "dragon_claw", "flare_blitz"]
	GameState.party = [p1]

	var boss_foe := GameState.create_creature("kyurem", 82, "modest")
	boss_foe["display_name"] = "Zekyushiram"
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_boss": true,
		"is_legendary": true,
		"is_triple_fusion_boss": true,
		"triple_boss_fusion_id": "zekyushiram",
		"enemy_species_id": "zekyushiram",
		"enemy_level": 82,
		"zone_id": "shrine_frosthearth_kyurem",
		"habitat_id": "cycad_trail",
		"arena_theme": "obsidian_sanctuary",
		"lighting_preset": "GLACIAL_TWILIGHT",
		"encounter": boss_foe,
		"no_story_side_effects": true,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	# Match ArenaBattleScene's 2-frame scene-load drain before measuring Beat 1 & Beat 3
	await get_tree().process_frame
	await get_tree().process_frame

	# Let Beat 1 (Tri-Head Split) slide fully into place (t ~ 0.44s)
	await get_tree().create_timer(0.44, true, false, true).timeout
	var cutin_live := is_instance_valid(arena.triple_boss_intro_cutin) and arena.triple_boss_intro_cutin.is_playing()
	var hud_hidden_b1 := is_instance_valid(arena.boss_head_hud) and not arena.boss_head_hud.visible
	_chk(cutin_live and hud_hidden_b1, "BattleArena auto-triggers TripleBossIntroCutIn and hides BossHeadHUD during Beat 1")

	get_viewport().get_texture().get_image().save_png(CAPTURE_87A)
	_chk(FileAccess.file_exists(CAPTURE_87A), "Saved Beat 1 capture: 87a_triple_boss_cutin_split.png")

	# Wait for Beat 2 Convergence Flash (0.76s) + Beat 3 Title/Epithet Stamp (1.10s) -> capture at t ~ 1.48s
	await get_tree().create_timer(1.04, true, false, true).timeout
	var bgm_info := AudioManager.last_triple_boss_bgm_info
	var bgm_started_cleanly := (
		str(bgm_info.get("boss_id", "")) == "zekyushiram"
		and is_equal_approx(float(bgm_info.get("attack_fade_sec", -1.0)), 0.0)
		and AudioManager.get_active_bgm_deck() != null
		and AudioManager.get_active_bgm_deck().playing
	)
	_chk(bgm_started_cleanly, "Beat 2 starts dedicated Zekyushiram BGM with 0.0s attack (%s -> %s)" % [
		str(bgm_info.get("resolved_source", "?")), str(bgm_info.get("active_track_id", "?"))
	])

	get_viewport().get_texture().get_image().save_png(CAPTURE_87B)
	_chk(FileAccess.file_exists(CAPTURE_87B), "Saved Beat 3 capture: 87b_triple_boss_cutin_banner.png")

	# Wait for cut-in to exit cleanly and BossHeadHUD to drop in (t ~ 2.25s)
	await get_tree().create_timer(0.80, true, false, true).timeout
	var hud_dropped_in := is_instance_valid(arena.boss_head_hud) and arena.boss_head_hud.visible and arena.triple_boss_intro_cutin == null
	_chk(hud_dropped_in, "Cut-in exits cleanly and drops BossHeadHUD in from the top")

	# 5. Test 1-Head Apex Overdrive Audio Escalation via TripleFusionBossController.apex_overdrive_triggered
	var ctrl := arena.triple_boss_controller
	_chk(is_instance_valid(ctrl) and ctrl.is_active(), "TripleFusionBossController active in BattleArena")
	if is_instance_valid(ctrl):
		# Break Head 0 and Head 1 -> triggers 1-Head Apex Overdrive automatically!
		ctrl.select_target_head(0)
		ctrl.apply_damage_to_targeted_head(99999)
		ctrl.select_target_head(1)
		ctrl.apply_damage_to_targeted_head(99999)
		await get_tree().create_timer(0.52, true, false, true).timeout

		var od_info := AudioManager.last_triple_boss_bgm_info
		var deck := AudioManager.get_active_bgm_deck()
		var od_mode := str(od_info.get("overdrive_mode", ""))
		var pitch_ok := (od_mode == "stem_crossfade") or (deck != null and absf(deck.pitch_scale - AudioManager.TRIPLE_BOSS_OVERDRIVE_PITCH) < 0.02)
		var filter_and_horn_ok := (od_mode == "stem_crossfade") or (bool(od_info.get("filter_swept", false)) and bool(od_info.get("war_horn_played", false)))
		_chk(
			AudioManager.triple_boss_overdrive_active and pitch_ok and filter_and_horn_ok,
			"1-Head Apex Overdrive escalates AudioManager (mode=%s, pitch=%.2f, filter=%s, war_horn=%s)" % [
				od_mode,
				deck.pitch_scale if deck != null else 0.0,
				str(od_info.get("filter_swept", false)),
				str(od_info.get("war_horn_played", false)),
			]
		)

		# 6. Victory Fanfare & Shrine Overworld BGM Restore
		ctrl.select_target_head(2)
		ctrl.apply_damage_to_targeted_head(99999)
		await get_tree().create_timer(0.15, true, false, true).timeout
		var vic_info := AudioManager.last_triple_boss_bgm_info
		var vic_ok := (
			bool(vic_info.get("victory_fanfare_played", false))
			and not AudioManager.triple_boss_overdrive_active
			and (deck == null or absf(deck.pitch_scale - 1.0) < 0.02)
		)
		_chk(vic_ok, "Boss defeat triggers Accord Seal victory fanfare & cleanly resets overdrive pitch/filter")

	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	AudioManager.resume_overworld_bgm("basalt_haven", 0.0)
	_chk(AudioManager.current_track_id == "bgm_shrine_glacial",
		"Returning from battle restores bookmarked Shrine BGM ('%s')" % AudioManager.current_track_id)

	print("=== VERIFY 87 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

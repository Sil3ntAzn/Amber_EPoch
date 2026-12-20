extends Node

const CanonDomainAssemblerScript := preload("res://scripts/world/canon_domain_assembler.gd")
const DOMAIN_SCENE_PATH := "res://scenes/overworld/CanonLegendaryDomain.tscn"
const WORLD_MAP_SCENE_PATH := "res://ui/WorldMapUI.tscn"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: WAVE 4 COMPLETIONIST 40 STATIC ENCOUNTERS VERIFICATION ===")

	var domain_ps := load(DOMAIN_SCENE_PATH) as PackedScene
	_check(domain_ps != null, "CanonLegendaryDomain.tscn loads cleanly")
	if domain_ps == null:
		get_tree().quit(1)
		return

	var capture_ids: PackedStringArray = [
		"raikou", "articuno_galar", "mew", "jirachi", "meloetta",
		"guzzlord", "kartana", "kubfu", "urshifu", "okidogi", "pecharunt",
		"walking_wake", "iron_crown",
	]

	var targets: Array[Dictionary] = [
		# Group A — Missing Trio & Regional Bird Members (7)
		{ "id": "raikou",         "dex": 243,   "cry_file": "cry_243.ogg",       "shiny": false },
		{ "id": "entei",          "dex": 244,   "cry_file": "cry_244.ogg",       "shiny": false },
		{ "id": "tornadus",       "dex": 641,   "cry_file": "cry_641.ogg",       "shiny": false },
		{ "id": "thundurus",      "dex": 642,   "cry_file": "cry_642.ogg",       "shiny": false },
		{ "id": "articuno_galar", "dex": 10169, "cry_file": "cry_144_galar.ogg", "shiny": false },
		{ "id": "zapdos_galar",   "dex": 10170, "cry_file": "cry_145_galar.ogg", "shiny": false },
		{ "id": "moltres_galar",  "dex": 10171, "cry_file": "cry_146_galar.ogg", "shiny": false },
		# Group B — Canonical & Themed Mythicals (10)
		{ "id": "mew",            "dex": 151,   "cry_file": "cry_151.ogg",       "shiny": true  },
		{ "id": "manaphy",        "dex": 490,   "cry_file": "cry_490.ogg",       "shiny": false },
		{ "id": "keldeo",         "dex": 647,   "cry_file": "cry_647.ogg",       "shiny": false },
		{ "id": "genesect",       "dex": 649,   "cry_file": "cry_649.ogg",       "shiny": false },
		{ "id": "jirachi",        "dex": 385,   "cry_file": "cry_385.ogg",       "shiny": false },
		{ "id": "meloetta",       "dex": 648,   "cry_file": "cry_648.ogg",       "shiny": false },
		{ "id": "hoopa",          "dex": 720,   "cry_file": "cry_720.ogg",       "shiny": false },
		{ "id": "volcanion",      "dex": 721,   "cry_file": "cry_721.ogg",       "shiny": false },
		{ "id": "marshadow",      "dex": 802,   "cry_file": "cry_802.ogg",       "shiny": false },
		{ "id": "zeraora",        "dex": 807,   "cry_file": "cry_807.ogg",       "shiny": false },
		# Group C — Gen 7 Ultra Beasts — Ultra Space Wilds (11)
		{ "id": "nihilego",       "dex": 793,   "cry_file": "cry_793.ogg",       "shiny": false },
		{ "id": "buzzwole",       "dex": 794,   "cry_file": "cry_794.ogg",       "shiny": false },
		{ "id": "pheromosa",      "dex": 795,   "cry_file": "cry_795.ogg",       "shiny": false },
		{ "id": "xurkitree",      "dex": 796,   "cry_file": "cry_796.ogg",       "shiny": false },
		{ "id": "celesteela",     "dex": 797,   "cry_file": "cry_797.ogg",       "shiny": false },
		{ "id": "kartana",        "dex": 798,   "cry_file": "cry_798.ogg",       "shiny": false },
		{ "id": "guzzlord",       "dex": 799,   "cry_file": "cry_799.ogg",       "shiny": true  },
		{ "id": "stakataka",      "dex": 805,   "cry_file": "cry_805.ogg",       "shiny": false },
		{ "id": "blacephalon",    "dex": 806,   "cry_file": "cry_806.ogg",       "shiny": false },
		{ "id": "poipole",        "dex": 803,   "cry_file": "cry_803.ogg",       "shiny": false },
		{ "id": "naganadel",      "dex": 804,   "cry_file": "cry_804.ogg",       "shiny": false },
		# Group D — Gen 8-9 DLC Static Encounters (12)
		{ "id": "kubfu",          "dex": 891,   "cry_file": "cry_891.ogg",       "shiny": false },
		{ "id": "urshifu",        "dex": 892,   "cry_file": "cry_892.ogg",       "shiny": false },
		{ "id": "okidogi",        "dex": 1014,  "cry_file": "cry_1014.ogg",      "shiny": false },
		{ "id": "munkidori",      "dex": 1015,  "cry_file": "cry_1015.ogg",      "shiny": false },
		{ "id": "fezandipiti",    "dex": 1016,  "cry_file": "cry_1016.ogg",      "shiny": false },
		{ "id": "pecharunt",      "dex": 1025,  "cry_file": "cry_1025.ogg",      "shiny": false },
		{ "id": "walking_wake",   "dex": 1009,  "cry_file": "cry_1009.ogg",      "shiny": true  },
		{ "id": "iron_leaves",    "dex": 1010,  "cry_file": "cry_1010.ogg",      "shiny": false },
		{ "id": "gouging_fire",   "dex": 1020,  "cry_file": "cry_1020.ogg",      "shiny": false },
		{ "id": "raging_bolt",    "dex": 1021,  "cry_file": "cry_1021.ogg",      "shiny": false },
		{ "id": "iron_boulder",   "dex": 1022,  "cry_file": "cry_1022.ogg",      "shiny": false },
		{ "id": "iron_crown",     "dex": 1023,  "cry_file": "cry_1023.ogg",      "shiny": false },
	]

	for spec in targets:
		var sid := str(spec["id"])
		var expected_dex := int(spec["dex"])
		var expected_cry := str(spec["cry_file"])
		var force_shiny := bool(spec["shiny"])
		var do_capture := (sid in capture_ids)
		var out_path := "res://_visual_check/canon_w4_%s.png" % sid

		GameState.reset_for_new_game(false)
		GameState.party = [GameState.create_creature("kindlony", 75)]
		GameState.pending_legendary_level = 75
		await GameState.enter_canon_legendary_domain(
			sid,
			"res://scenes/overworld/sparkcrag_city.tscn",
			Vector2(180.0, 210.0),
			Vector2.DOWN,
			false
		)

		var dom := domain_ps.instantiate() as CanonDomainAssemblerScript
		dom.launch_battle_on_complete = false
		add_child(dom)
		for _f in range(4):
			await get_tree().process_frame

		var hud_vis_during := [true]
		var dlg_vis_during := [false]
		var shiny_banner_ok := [not force_shiny]
		var bctx := await dom.trigger_canon_grand_entrance({
			"fast_mode": true,
			"skip_battle_launch": true,
			"force_shiny": force_shiny,
			"on_climax_capture": func() -> void:
				hud_vis_during[0] = is_instance_valid(dom._hud_layer) and dom._hud_layer.visible
				dlg_vis_during[0] = is_instance_valid(dom._hd2d_dialogue_box) and dom._hd2d_dialogue_box.visible
				if force_shiny:
					shiny_banner_ok[0] = is_instance_valid(dom._shiny_banner_layer) and dom._shiny_banner_layer.visible
				if do_capture and DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image()
					if img != null:
						img.save_png(out_path)
		})

		var boxes := _count_box_meshes(dom)
		var b_spr := dom.boss_sprite
		var sh := b_spr.get_node_or_null("ContactShadow") as Sprite3D if is_instance_valid(b_spr) else null
		var grounded_ok := (
			is_instance_valid(b_spr)
			and b_spr.texture != null
			and b_spr.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
			and b_spr.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y
			and sh != null
			and sh.axis == Vector3.AXIS_Y
			and absf(sh.position.y - 0.02) < 0.01
		)
		var cry_path := "res://assets/audio/cries/%s" % expected_cry
		var cry_st := ResourceLoader.load(cry_path) as AudioStream if ResourceLoader.exists(cry_path) else null
		var cry_noloop := (cry_st != null and (not (cry_st is AudioStreamOggVorbis) or not (cry_st as AudioStreamOggVorbis).loop))
		var cry_ok := (dom.last_played_cry_source == expected_cry and cry_noloop)
		var bg_ok := is_instance_valid(dom._backdrop_mesh)
		var props_ok := dom.get_spawned_prop_count() >= 2
		var sp_data := GameState.get_species_data(sid)
		var stats_ok := (not sp_data.is_empty() and int((sp_data.get("base_stats", {}) as Dictionary).get("hp", 0)) > 0)

		_check(
			boxes == 0 and grounded_ok and cry_ok and bg_ok and props_ok and stats_ok and not bool(hud_vis_during[0]) and bool(dlg_vis_during[0]) and bool(shiny_banner_ok[0]) and str(bctx.get("species_id", "")) == sid,
			"%s (#%d — %s)%s: boxes=%d, props=%d, cry=%s, grounded=%s, stats=%s" % [
				sid.capitalize(), expected_dex, dom.domain_name,
				" [SHINY]" if force_shiny else "",
				boxes, dom.get_spawned_prop_count(), dom.last_played_cry_source, str(grounded_ok), str(stats_ok)
			],
			"boxes=%d grounded=%s cry=%s(exp=%s,noloop=%s) bg=%s props=%d stats=%s hud=%s dlg=%s shiny_banner=%s" % [
				boxes, str(grounded_ok), dom.last_played_cry_source, expected_cry,
				str(cry_noloop), str(bg_ok), dom.get_spawned_prop_count(), str(stats_ok),
				str(hud_vis_during[0]), str(dlg_vis_during[0]), str(shiny_banner_ok[0])
			]
		)

		dom.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# Verify Urshifu Rapid Strike extra form cry (#10191 -> cry_892_rapid.ogg, loop=false)
	var rapid_cry_path := "res://assets/audio/cries/cry_892_rapid.ogg"
	var rapid_st := ResourceLoader.load(rapid_cry_path) as AudioStream if ResourceLoader.exists(rapid_cry_path) else null
	var rapid_noloop := (rapid_st != null and (not (rapid_st is AudioStreamOggVorbis) or not (rapid_st as AudioStreamOggVorbis).loop))
	AudioManager.play_cry("urshifu_rapid_strike", 1.0)
	_check(
		rapid_noloop and bool(AudioManager.last_cry_info.get("external", false)),
		"Urshifu Rapid Strike alternate form cry (cry_892_rapid.ogg, loop=false) plays cleanly",
		"rapid_noloop=%s info=%s" % [str(rapid_noloop), str(AudioManager.last_cry_info)]
	)

	# Verify WorldMapUI registers all 40 Wave 4 canonical static encounters & respects [F] captured filter
	GameState.reset_for_new_game(false)
	GameState.main_story_act = 3
	var wm_ps := load(WORLD_MAP_SCENE_PATH) as PackedScene
	var wm := wm_ps.instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	for _f in range(5):
		await get_tree().process_frame

	var all_markers: Array[Dictionary] = wm.get_static_original_legendary_markers(false)
	var seen_w4: Dictionary = {}
	for m in all_markers:
		seen_w4[str(m.get("species_id", ""))] = true
	var missing_w4: Array[String] = []
	for spec in targets:
		var sid := str(spec["id"])
		if not seen_w4.has(sid):
			missing_w4.append(sid)
	_check(
		missing_w4.is_empty(),
		"WorldMapUI displays all 40 Wave 4 canonical static encounter markers (%d total static markers)" % all_markers.size(),
		"missing=%s" % str(missing_w4)
	)

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var wimg := get_viewport().get_texture().get_image()
		if wimg != null:
			wimg.save_png("res://_visual_check/canon_w4_worldmap.png")

	# Mark Mew, Guzzlord & Walking Wake caught and confirm [F] Filter Caught hides them while keeping others visible
	GameState.set_legendary_state("canon_mew", "caught")
	GameState.set_legendary_state("canon_guzzlord", "caught")
	GameState.set_legendary_state("canon_walking_wake", "caught")
	wm.show_caught_legendaries = false
	var filtered_markers: Array[Dictionary] = wm.get_static_original_legendary_markers(false)
	var filt_ids: Dictionary = {}
	for fm in filtered_markers:
		filt_ids[str(fm.get("species_id", ""))] = true
	_check(
		(not filt_ids.has("mew")) and (not filt_ids.has("guzzlord")) and (not filt_ids.has("walking_wake")) and filt_ids.has("articuno_galar") and filt_ids.has("pecharunt"),
		"WorldMapUI [F] Filter Caught hides captured Wave 4 encounters cleanly (%d -> %d visible)" % [all_markers.size(), filtered_markers.size()]
	)

	wm.queue_free()
	print("WAVE 4 CANON BIOMES SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _count_box_meshes(root: Node) -> int:
	var c := 0
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is BoxMesh:
		c += 1
	for ch in root.get_children():
		c += _count_box_meshes(ch)
	return c

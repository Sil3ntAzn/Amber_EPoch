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
	print("=== AMBER EPOCH: WAVE 3 CANONICAL 28 STATIC ENCOUNTERS VERIFICATION (GEN 6-9) ===")

	var domain_ps := load(DOMAIN_SCENE_PATH) as PackedScene
	_check(domain_ps != null, "CanonLegendaryDomain.tscn loads cleanly")
	if domain_ps == null:
		get_tree().quit(1)
		return

	var targets: Array[Dictionary] = [
		# Gen 6 — Kalos
		{ "id": "xerneas",   "dex": 716,  "shiny": false },
		{ "id": "yveltal",   "dex": 717,  "shiny": false },
		{ "id": "zygarde",   "dex": 718,  "shiny": false },
		{ "id": "diancie",   "dex": 719,  "shiny": false },
		# Gen 7 — Alola
		{ "id": "solgaleo",  "dex": 791,  "shiny": true  },
		{ "id": "lunala",    "dex": 792,  "shiny": false },
		{ "id": "necrozma",  "dex": 800,  "shiny": false },
		{ "id": "tapu_koko", "dex": 785,  "shiny": false },
		{ "id": "tapu_lele", "dex": 786,  "shiny": false },
		{ "id": "tapu_bulu", "dex": 787,  "shiny": false },
		{ "id": "tapu_fini", "dex": 788,  "shiny": false },
		# Gen 8 — Galar & Hisui
		{ "id": "zacian",    "dex": 888,  "shiny": false },
		{ "id": "zamazenta", "dex": 889,  "shiny": false },
		{ "id": "eternatus", "dex": 890,  "shiny": false },
		{ "id": "calyrex",   "dex": 898,  "shiny": false },
		{ "id": "glastrier", "dex": 896,  "shiny": false },
		{ "id": "spectrier", "dex": 897,  "shiny": false },
		{ "id": "regieleki", "dex": 894,  "shiny": false },
		{ "id": "regidrago", "dex": 895,  "shiny": false },
		{ "id": "enamorus",  "dex": 905,  "shiny": false },
		# Gen 9 — Paldea & Kitakami
		{ "id": "koraidon",  "dex": 1007, "shiny": false },
		{ "id": "miraidon",  "dex": 1008, "shiny": false },
		{ "id": "wo_chien",  "dex": 1001, "shiny": false },
		{ "id": "chien_pao", "dex": 1002, "shiny": false },
		{ "id": "ting_lu",   "dex": 1003, "shiny": false },
		{ "id": "chi_yu",    "dex": 1004, "shiny": false },
		{ "id": "ogerpon",   "dex": 1017, "shiny": false },
		{ "id": "terapagos", "dex": 1024, "shiny": true  },
	]

	for spec in targets:
		var sid := str(spec["id"])
		var expected_dex := int(spec["dex"])
		var force_shiny := bool(spec["shiny"])
		var out_path := "res://_visual_check/canon_w3_%s.png" % sid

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
				if DisplayServer.get_name() != "headless":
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
		var cry_path := "res://assets/audio/cries/cry_%d.ogg" % expected_dex
		var cry_st := ResourceLoader.load(cry_path) as AudioStream if ResourceLoader.exists(cry_path) else null
		var cry_noloop := (cry_st != null and (not (cry_st is AudioStreamOggVorbis) or not (cry_st as AudioStreamOggVorbis).loop))
		var cry_ok := (dom.last_played_cry_dex_id == expected_dex and dom.last_played_cry_source == ("cry_%d.ogg" % expected_dex) and cry_noloop)
		var bg_ok := is_instance_valid(dom._backdrop_mesh)
		var props_ok := dom.get_spawned_prop_count() >= 3

		_check(
			boxes == 0 and grounded_ok and cry_ok and bg_ok and props_ok and not bool(hud_vis_during[0]) and bool(dlg_vis_during[0]) and bool(shiny_banner_ok[0]) and str(bctx.get("species_id", "")) == sid,
			"%s (#%d — %s)%s: boxes=%d, props=%d, cry=%s, grounded=%s" % [
				sid.capitalize(), expected_dex, dom.domain_name,
				" [SHINY]" if force_shiny else "",
				boxes, dom.get_spawned_prop_count(), dom.last_played_cry_source, str(grounded_ok)
			],
			"boxes=%d grounded=%s cry=%s(%d,noloop=%s) bg=%s props=%d hud=%s dlg=%s shiny_banner=%s" % [
				boxes, str(grounded_ok), dom.last_played_cry_source, dom.last_played_cry_dex_id,
				str(cry_noloop), str(bg_ok), dom.get_spawned_prop_count(),
				str(hud_vis_during[0]), str(dlg_vis_during[0]), str(shiny_banner_ok[0])
			]
		)

		dom.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# Verify WorldMapUI registers all 28 Wave 3 canonical static encounters & respects [F] captured filter
	GameState.reset_for_new_game(false)
	GameState.main_story_act = 3
	var wm_ps := load(WORLD_MAP_SCENE_PATH) as PackedScene
	var wm := wm_ps.instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	for _f in range(5):
		await get_tree().process_frame

	var all_markers: Array[Dictionary] = wm.get_static_original_legendary_markers(false)
	var seen_w3: Dictionary = {}
	for m in all_markers:
		seen_w3[str(m.get("species_id", ""))] = true
	var missing_w3: Array[String] = []
	for spec in targets:
		var sid := str(spec["id"])
		if not seen_w3.has(sid):
			missing_w3.append(sid)
	_check(
		missing_w3.is_empty(),
		"WorldMapUI displays all 28 Wave 3 canonical static encounter markers (%d total static markers)" % all_markers.size(),
		"missing=%s" % str(missing_w3)
	)

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var wimg := get_viewport().get_texture().get_image()
		if wimg != null:
			wimg.save_png("res://_visual_check/canon_w3_worldmap.png")

	# Mark Ogerpon, Terapagos & Solgaleo caught and confirm [F] Filter Caught hides them while keeping others visible
	GameState.set_legendary_state("canon_ogerpon", "caught")
	GameState.set_legendary_state("canon_terapagos", "caught")
	GameState.set_legendary_state("canon_solgaleo", "caught")
	wm.show_caught_legendaries = false
	var filtered_markers: Array[Dictionary] = wm.get_static_original_legendary_markers(false)
	var filt_ids: Dictionary = {}
	for fm in filtered_markers:
		filt_ids[str(fm.get("species_id", ""))] = true
	_check(
		(not filt_ids.has("ogerpon")) and (not filt_ids.has("terapagos")) and (not filt_ids.has("solgaleo")) and filt_ids.has("zacian") and filt_ids.has("calyrex"),
		"WorldMapUI [F] Filter Caught hides captured Wave 3 encounters cleanly (%d -> %d visible)" % [all_markers.size(), filtered_markers.size()]
	)

	wm.queue_free()
	print("WAVE 3 CANON BIOMES SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _count_box_meshes(root: Node) -> int:
	var c := 0
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is BoxMesh:
		c += 1
	for ch in root.get_children():
		c += _count_box_meshes(ch)
	return c

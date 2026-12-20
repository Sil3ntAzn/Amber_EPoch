extends Node

const CanonDomainAssemblerScript := preload("res://scripts/world/canon_domain_assembler.gd")
const DOMAIN_SCENE_PATH := "res://scenes/overworld/CanonLegendaryDomain.tscn"
const SHOWCASE_SCENE_PATH := "res://scenes/debug/BattleArenaShowcase.tscn"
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
	print("=== AMBER EPOCH: WAVE 5 FINAL COMPLETIONIST WRAP-UP VERIFICATION ===")

	# ------------------------------------------------------------------
	# 1. VERIFY ALL 9 WAVE 5 CANONICAL HD-2D BIOMES, SPRITES & CRIES
	# ------------------------------------------------------------------
	var domain_ps := load(DOMAIN_SCENE_PATH) as PackedScene
	_check(domain_ps != null, "CanonLegendaryDomain.tscn loads cleanly")
	if domain_ps == null:
		get_tree().quit(1)
		return

	var w5_targets: Array[Dictionary] = [
		{ "id": "type_null", "dex": 772, "shiny": false, "cap": true },
		{ "id": "silvally",  "dex": 773, "shiny": false, "cap": false },
		{ "id": "magearna",  "dex": 801, "shiny": true,  "cap": true },
		{ "id": "meltan",    "dex": 808, "shiny": false, "cap": false },
		{ "id": "melmetal",  "dex": 809, "shiny": false, "cap": true },
		{ "id": "zarude",    "dex": 893, "shiny": false, "cap": true },
		{ "id": "phione",    "dex": 489, "shiny": false, "cap": true },
		{ "id": "cosmog",    "dex": 789, "shiny": true,  "cap": true },
		{ "id": "cosmoem",   "dex": 790, "shiny": false, "cap": false },
	]

	for spec in w5_targets:
		var sid := str(spec["id"])
		var expected_dex := int(spec["dex"])
		var force_shiny := bool(spec["shiny"])
		var do_cap := bool(spec["cap"])
		var out_path := "res://_visual_check/canon_w5_%s.png" % sid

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
				if do_cap and DisplayServer.get_name() != "headless":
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
		var cry_file := "cry_%d.ogg" % expected_dex
		var cry_path := "res://assets/audio/cries/%s" % cry_file
		var cry_st := ResourceLoader.load(cry_path) as AudioStream if ResourceLoader.exists(cry_path) else null
		var cry_noloop := (cry_st != null and (not (cry_st is AudioStreamOggVorbis) or not (cry_st as AudioStreamOggVorbis).loop))
		var cry_ok := (dom.last_played_cry_source == cry_file and cry_noloop)
		var sp_data := GameState.get_species_data(sid)
		var stats_ok := (not sp_data.is_empty() and int((sp_data.get("base_stats", {}) as Dictionary).get("hp", 0)) > 0)

		_check(
			boxes == 0 and grounded_ok and cry_ok and is_instance_valid(dom._backdrop_mesh) and dom.get_spawned_prop_count() >= 3 and stats_ok and not bool(hud_vis_during[0]) and bool(dlg_vis_during[0]) and bool(shiny_banner_ok[0]) and str(bctx.get("species_id", "")) == sid,
			"Biome %s (#%d — %s)%s" % [sid.capitalize(), expected_dex, dom.domain_name, " [SHINY]" if force_shiny else ""],
			"boxes=%d grounded=%s cry=%s(noloop=%s) props=%d stats=%s" % [boxes, str(grounded_ok), dom.last_played_cry_source, str(cry_noloop), dom.get_spawned_prop_count(), str(stats_ok)]
		)

		dom.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# ------------------------------------------------------------------
	# 2. VERIFY FORM-CHANGE ITEMS, FUSIONS, ORIGIN FORMES, PRIMAL,
	#    ZYGARDE CUBE + POWER CONSTRUCT, EVOLUTIONS & MANAPHY BREEDING
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false)
	GameState.party = [
		GameState.create_creature("dialga", 75),
		GameState.create_creature("palkia", 75),
		GameState.create_creature("giratina", 75),
		GameState.create_creature("hoopa", 75),
		GameState.create_creature("zygarde", 75),
	]
	GameState.add_item("adamant_crystal", 1)
	GameState.add_item("lustrous_globe", 1)
	GameState.add_item("griseous_core", 1)
	GameState.equip_held_item_from_bag(0, "adamant_crystal")
	GameState.equip_held_item_from_bag(1, "lustrous_globe")
	GameState.equip_held_item_from_bag(2, "griseous_core")
	_check(
		str(GameState.party[0].get("current_form_id", "")) == "dialga_origin"
		and str(GameState.party[1].get("current_form_id", "")) == "palkia_origin"
		and str(GameState.party[2].get("current_form_id", "")) == "giratina_origin",
		"Origin Formes transform immediately via Adamant Crystal / Lustrous Globe / Griseous Core",
		"forms=[%s, %s, %s]" % [str(GameState.party[0].get("current_form_id", "")), str(GameState.party[1].get("current_form_id", "")), str(GameState.party[2].get("current_form_id", ""))]
	)

	var hoopa_tog := LegendaryFormManager.toggle_party_member_with_key_item(3, "prison_bottle", false, GameState)
	var zyg_tog := LegendaryFormManager.toggle_party_member_with_key_item(4, "zygarde_cube", false, GameState)
	_check(
		bool(hoopa_tog.get("ok", false)) and str(GameState.party[3].get("current_form_id", "")) == "hoopa_unbound"
		and bool(zyg_tog.get("ok", false)) and str(GameState.party[4].get("current_form_id", "")) == "zygarde_complete",
		"Prison Bottle toggles Hoopa Unbound & Zygarde Cube toggles Zygarde Complete",
		"hoopa=%s zygarde=%s" % [str(GameState.party[3].get("current_form_id", "")), str(GameState.party[4].get("current_form_id", ""))]
	)

	# DNA Splicers (Kyurem + Zekrom -> Black Kyurem -> Unfuse -> Kyurem + Reshiram -> White Kyurem -> Unfuse)
	GameState.party = [
		GameState.create_creature("kyurem", 75),
		GameState.create_creature("zekrom", 75),
		GameState.create_creature("reshiram", 75),
	]
	var kb_res := LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState)
	var kb_ok := bool(kb_res.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "kyurem_black"
	var kb_sep := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	var kw_res := LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState)
	var kw_ok := bool(kw_res.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "kyurem_white"
	var kw_sep := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	_check(
		kb_ok and bool(kb_sep.get("ok", false)) and kw_ok and bool(kw_sep.get("ok", false)) and GameState.party.size() == 3,
		"DNA Splicers fuses & separates Black Kyurem and White Kyurem cleanly",
		"black=%s white=%s party_after=%d" % [str(kb_ok), str(kw_ok), GameState.party.size()]
	)

	# Reins of Unity (Calyrex + Glastrier -> Ice Rider -> Unfuse -> Calyrex + Spectrier -> Shadow Rider -> Unfuse)
	GameState.party = [
		GameState.create_creature("calyrex", 75),
		GameState.create_creature("glastrier", 75),
		GameState.create_creature("spectrier", 75),
	]
	var ci_res := LegendaryFormManager.fuse_legendary_pair(0, 1, "reins_of_unity", false, GameState)
	var ci_ok := bool(ci_res.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "calyrex_ice"
	var ci_sep := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	var cs_res := LegendaryFormManager.fuse_legendary_pair(0, 1, "reins_of_unity", false, GameState)
	var cs_ok := bool(cs_res.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "calyrex_shadow"
	var cs_sep := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	_check(
		ci_ok and bool(ci_sep.get("ok", false)) and cs_ok and bool(cs_sep.get("ok", false)) and GameState.party.size() == 3,
		"Reins of Unity fuses & separates Calyrex Ice Rider and Shadow Rider cleanly",
		"ice=%s shadow=%s party_after=%d" % [str(ci_ok), str(cs_ok), GameState.party.size()]
	)

	# Evolutions & Manaphy -> Phione resonance
	var cosmog_m := GameState.create_creature("cosmog", 43)
	var cosmoem_m := GameState.create_creature("cosmoem", 53)
	var tnull_m := GameState.create_creature("type_null", 35)
	tnull_m["friendship"] = 220
	var meltan_m := GameState.create_creature("meltan", 45)
	GameState.party = [GameState.create_creature("manaphy", 50)]
	var phione_res := GameState.resonate_manaphy_tide_pool(true)
	_check(
		GameState.can_member_evolve_at_level(cosmog_m)
		and GameState.can_member_evolve_at_level(cosmoem_m)
		and GameState.can_member_evolve_at_level(tnull_m)
		and GameState.can_member_evolve_at_level(meltan_m)
		and bool(phione_res.get("ok", false))
		and GameState.is_species_caught("phione"),
		"Wave 5 Evolutions (Cosmog->Cosmoem->Solgaleo/Lunala, Type:Null->Silvally, Meltan->Melmetal) & Manaphy->Phione resonance verified"
	)

	# ------------------------------------------------------------------
	# 3. VERIFY BATTLEARENASHOWCASE: ALL 11 WAVE 5 FORMS + PRIMAL/POWER
	#    CONSTRUCT LIVE TRANSFORMS + [S] SHINY PALETTES + FORM CRIES
	# ------------------------------------------------------------------
	var sc_ps := load(SHOWCASE_SCENE_PATH) as PackedScene
	_check(sc_ps != null, "BattleArenaShowcase.tscn loads cleanly")
	if sc_ps != null:
		var sc := sc_ps.instantiate() as BattleArenaShowcase
		add_child(sc)
		for _f in range(6):
			await get_tree().process_frame

		var w5_cat_idx := sc._category_keys.find("WAVE 5 FORMS (11)")
		_check(w5_cat_idx >= 0, "BattleArenaShowcase includes 'WAVE 5 FORMS (11)' category (idx=%d)" % w5_cat_idx)

		var form_cries_expected: Dictionary = {
			"groudon_primal":   "cry_383_primal",
			"kyogre_primal":    "cry_382_primal",
			"dialga_origin":    "cry_483_origin",
			"palkia_origin":    "cry_484_origin",
			"giratina_origin":  "cry_487_origin",
			"kyurem_black":     "cry_646_black",
			"kyurem_white":     "cry_646_white",
			"calyrex_ice":      "cry_898_ice",
			"calyrex_shadow":   "cry_898_shadow",
			"hoopa_unbound":    "cry_720_unbound",
			"zygarde_complete": "cry_718_complete",
		}
		var showcase_caps: Dictionary = {
			"groudon_primal": true,
			"kyogre_primal": true,
			"dialga_origin": true,
			"kyurem_black": true,
			"calyrex_shadow": true,
			"zygarde_complete": true,
		}

		for i in range(11):
			sc.set_category_and_entry(w5_cat_idx, i)
			if sc._is_shiny:
				sc.toggle_shiny()
			for _f in range(3):
				await get_tree().process_frame
			var ent := sc.get_current_entry()
			var fid := str(ent.get("id", ""))
			var exp_stem := str(form_cries_expected.get(fid, ""))
			var cry_p := "res://assets/audio/cries/%s.ogg" % exp_stem
			var cry_s := ResourceLoader.load(cry_p) as AudioStream if ResourceLoader.exists(cry_p) else null
			var noloop := (cry_s != null and (not (cry_s is AudioStreamOggVorbis) or not (cry_s as AudioStreamOggVorbis).loop))
			var cry_played_ok := (
				bool(AudioManager.last_cry_info.get("external", false))
				and not (AudioManager.last_cry_info.get("layers", []) as Array).is_empty()
				and str(((AudioManager.last_cry_info["layers"] as Array)[0] as Dictionary).get("species_id", "")) == exp_stem
			)
			var norm_spr_ok := ResourceLoader.exists("res://assets/sprites/battlers/%s.png" % fid)
			var sh_spr_ok := ResourceLoader.exists("res://assets/sprites/battlers/shiny/%s.png" % fid)

			if showcase_caps.has(fid) and DisplayServer.get_name() != "headless":
				await sc.capture_visual_check("res://_visual_check/showcase_w5_%s.png" % fid)

			# Test [S] Shiny toggle on every form & capture Shiny Primal Groudon + Shiny Calyrex Shadow Rider
			sc.toggle_shiny()
			for _f in range(2):
				await get_tree().process_frame
			if fid in ["groudon_primal", "calyrex_shadow", "zygarde_complete"] and DisplayServer.get_name() != "headless":
				await sc.capture_visual_check("res://_visual_check/showcase_w5_%s_shiny.png" % fid)
			sc.toggle_shiny()

			_check(
				noloop and cry_played_ok and norm_spr_ok and sh_spr_ok,
				"Showcase Form %s: Gen5 normal+shiny=%s/%s, form cry=%s.ogg (noloop=%s)" % [fid, str(norm_spr_ok), str(sh_spr_ok), exp_stem, str(noloop)],
				"cry_info=%s" % str(AudioManager.last_cry_info)
			)

		# Test live Primal Reversion (Red Orb -> Desolate Land, Blue Orb -> Primordial Sea) & Zygarde Power Construct (<50% HP) in BattleArena!
		var arena_n: Node = sc.arena
		var eb: ArenaBattler = arena_n.get("enemy_battler") as ArenaBattler
		eb.species_id = "groudon"
		eb.current_form_id = ""
		eb.held_item = "red_orb"
		var pr_g := LegendaryFormManager.check_battle_entry_transform(eb)
		var pr_g_res: Dictionary = arena_n.call("apply_live_legendary_form_transform", eb, false, pr_g, true)
		var pr_g_ok := bool(pr_g_res.get("ok", false)) and eb.current_form_id == "groudon_primal" and GameState.active_weather == GameState.Weather.SUN

		eb.species_id = "kyogre"
		eb.current_form_id = ""
		eb.held_item = "blue_orb"
		var pr_k := LegendaryFormManager.check_battle_entry_transform(eb)
		var pr_k_res: Dictionary = arena_n.call("apply_live_legendary_form_transform", eb, false, pr_k, true)
		var pr_k_ok := bool(pr_k_res.get("ok", false)) and eb.current_form_id == "kyogre_primal" and GameState.active_weather == GameState.Weather.RAIN

		eb.species_id = "zygarde"
		eb.current_form_id = ""
		eb.held_item = ""
		eb.ability = "power_construct"
		eb.max_hp = 400
		eb.hp = 150
		var zc_fd := LegendaryFormManager.check_in_battle_hp_transform(eb)
		var zc_res: Dictionary = arena_n.call("apply_live_legendary_form_transform", eb, false, zc_fd, true)
		var zc_ok := bool(zc_res.get("ok", false)) and eb.current_form_id == "zygarde_complete"

		_check(
			pr_g_ok and pr_k_ok and zc_ok,
			"Live BattleArena transforms: Primal Groudon (Desolate Land), Primal Kyogre (Primordial Sea) & Zygarde Power Construct (<50% HP)",
			"primal_g=%s primal_k=%s zygarde_pc=%s" % [str(pr_g_ok), str(pr_k_ok), str(zc_ok)]
		)

		sc.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# ------------------------------------------------------------------
	# 4. VERIFY WORLDMAPUI MARKERS & [F] FILTER FOR ALL 9 WAVE 5 SPECIES
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false)
	GameState.main_story_act = 3
	var wm_ps := load(WORLD_MAP_SCENE_PATH) as PackedScene
	var wm := wm_ps.instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	for _f in range(5):
		await get_tree().process_frame

	var all_markers: Array[Dictionary] = wm.get_static_original_legendary_markers(false)
	var seen_w5: Dictionary = {}
	for m in all_markers:
		seen_w5[str(m.get("species_id", ""))] = true
	var missing_w5: Array[String] = []
	for spec in w5_targets:
		var sid := str(spec["id"])
		if not seen_w5.has(sid):
			missing_w5.append(sid)
	_check(
		missing_w5.is_empty(),
		"WorldMapUI displays all 9 Wave 5 canonical static encounters (%d total static markers)" % all_markers.size(),
		"missing=%s" % str(missing_w5)
	)

	GameState.set_legendary_state("canon_magearna", "caught")
	GameState.set_legendary_state("canon_melmetal", "caught")
	GameState.set_legendary_state("canon_zarude", "caught")
	wm.show_caught_legendaries = false
	var filt := wm.get_static_original_legendary_markers(false)
	var f_ids: Dictionary = {}
	for fm in filt:
		f_ids[str(fm.get("species_id", ""))] = true
	_check(
		(not f_ids.has("magearna")) and (not f_ids.has("melmetal")) and (not f_ids.has("zarude")) and f_ids.has("cosmog") and f_ids.has("type_null"),
		"WorldMapUI [F] Filter Caught hides captured Wave 5 encounters cleanly (%d -> %d visible)" % [all_markers.size(), filt.size()]
	)
	wm.queue_free()

	print("WAVE 5 FINAL WRAP-UP SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _count_box_meshes(root: Node) -> int:
	var c := 0
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is BoxMesh:
		c += 1
	for ch in root.get_children():
		c += _count_box_meshes(ch)
	return c

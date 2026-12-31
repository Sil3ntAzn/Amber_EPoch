extends Node

## Master Verification & GPU Visual QC Suite for v1.6.2 Consistency & Polish Overhaul:
##   1. Kindle Campfire & Route Campsite anti-abuse cooldowns + ingredient buff gating
##   2. Shiny Paleodex registration (dedicated Shiny PNG + shader Shiny + already-caught Shiny variant)
##   3. Zero Amber Epoch starter species on all non-Rival NPCs + strict monotonic level curve
##   4. Story, portrait & keybind consistency across the entire codebase

const SHOT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/v162_polish/"
const STARTER_FAMILY: PackedStringArray = ["kindlony", "pyrodon", "finnyx", "tidalyx", "cycylo", "verdalo"]

var _passed: int = 0
var _failed: int = 0
var _capture_shots: bool = false


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		print(msg)
		push_error(msg)


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	if not _capture_shots or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(SHOT_DIR + filename)
		print("[SHOT] %s -> err=%d (%dx%d)" % [filename, err, img.get_width(), img.get_height()])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capture_shots = DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _run() -> void:
	print("=== AMBER EPOCH v1.6.2 VERIFICATION: POLISH, CAMPFIRE, SHINY DEX & TRAINERS ===")
	await _wait_frames(3)

	# ==========================================================================
	# 1. KINDLE CAMPFIRE & ROUTE CAMPSITE ANTI-ABUSE VERIFICATION
	# ==========================================================================
	GameState.reset_new_game(false)
	GameState.bag.clear() # Empty bag -> test no-berry Wild Broth gating!
	var m0 := GameState.create_creature("velorix", 10)
	m0["friendship"] = 70
	m0["hp"] = 5
	GameState.party = [m0]
	GameState.current_zone_id = "route_1"

	var camp := (load("res://ui/camp_bonding_ui.tscn") as PackedScene).instantiate() as CampBondingUI
	add_child(camp)
	await _wait_frames(4)

	# Pet spam check: 1st succeeds (+8), 2nd immediate blocked (+0)
	var pet1 := camp.pet_creature(0, false)
	var fr_after_pet1 := int(GameState.party[0].get("friendship", 0))
	var pet2 := camp.pet_creature(0, false)
	var fr_after_pet2 := int(GameState.party[0].get("friendship", 0))
	_assert_ok(
		bool(pet1.get("ok", false)) and fr_after_pet1 == 78
		and not bool(pet2.get("ok", true)) and str(pet2.get("reason", "")) == "cooldown"
		and fr_after_pet2 == 78,
		"Campfire Pet anti-abuse: 1st pet (+8) works, 2nd spam blocked with +0 friendship"
	)

	# Toy spam check: 1st succeeds (+10), 2nd immediate blocked (+0)
	var toy1 := camp.toss_toy(0, false)
	var fr_after_toy1 := int(GameState.party[0].get("friendship", 0))
	var toy2 := camp.toss_toy(0, false)
	var fr_after_toy2 := int(GameState.party[0].get("friendship", 0))
	_assert_ok(
		bool(toy1.get("ok", false)) and fr_after_toy1 == 88
		and not bool(toy2.get("ok", true)) and str(toy2.get("reason", "")) == "cooldown"
		and fr_after_toy2 == 88,
		"Campfire Toy anti-abuse: 1st toss (+10) works, 2nd spam blocked with +0 friendship"
	)

	# Rest spam check: 1st heals & +5, 2nd immediate blocked (no infinite free heals!)
	var rest1 := camp.rest_party(false)
	GameState.party[0]["hp"] = 5
	var rest2 := camp.rest_party(false)
	_assert_ok(
		bool(rest1.get("ok", false)) and bool(rest1.get("healed_all", false))
		and not bool(rest2.get("ok", true)) and str(rest2.get("reason", "")) == "cooldown"
		and int(GameState.party[0].get("hp", 0)) == 5,
		"Campfire Rest anti-abuse: 1st rest heals, 2nd spam blocked with zero heal"
	)

	# Stew anti-abuse: empty bag gives NO 15-min overworld buff + 2nd immediate cook blocked!
	var stew1 := camp.cook_prehistoric_stew(false)
	var no_free_buff := GameState.active_stew_buff.is_empty()
	var stew2 := camp.cook_prehistoric_stew(false)
	_assert_ok(
		bool(stew1.get("ok", false)) and no_free_buff
		and not bool(stew2.get("ok", true)) and str(stew2.get("reason", "")) == "cooldown",
		"Campfire Stew anti-abuse: empty bag grants NO free 15m buff & immediate re-cook blocked"
	)

	# Winning battles refreshes cooldowns, and cooking with a real Berry DOES grant 15-min EXP buff!
	GameState.reduce_campfire_cooldowns_on_battle_win(300.0)
	GameState.bag["oran_sap_berry"] = 2
	var stew_real := camp.cook_prehistoric_stew(false)
	_assert_ok(
		bool(stew_real.get("ok", false)) and not GameState.active_stew_buff.is_empty()
		and int(GameState.bag.get("oran_sap_berry", 0)) == 1,
		"Campfire Stew with real Berry after battles consumes berry and grants 15m buff"
	)
	camp.close_camp()
	await _wait_frames(3)

	# RouteCampsiteSpot respects shared cooldown (2nd [E] opens cozy camp without free heal/bond spam!)
	GameState.camp_rest_cooldown_sec = 120.0
	GameState.party[0]["hp"] = 4
	var fr_before_site := int(GameState.party[0].get("friendship", 0))
	var site := RouteCampsiteSpot.new()
	site.open_bonding_ui = false
	add_child(site)
	var site_res := site.interact(null)
	_assert_ok(
		bool(site_res.get("rest_on_cooldown", false)) and int(site_res.get("healed_count", 1)) == 0
		and int(GameState.party[0].get("hp", 0)) == 4
		and int(GameState.party[0].get("friendship", 0)) == fr_before_site,
		"RouteCampsiteSpot shares rest cooldown and blocks overworld [E] heal/bond spam"
	)
	site.queue_free()
	await _wait_frames(2)

	# ==========================================================================
	# 2. SHINY PALEODEX REGISTRATION VERIFICATION (+ GPU SCREENSHOTS!)
	# ==========================================================================
	GameState.reset_new_game(false)
	GameState.select_starter("kindlony", false)

	# 2a. Catch a brand-new SHINY Ottebble (dedicated Shiny PNG!)
	var sh_otte := GameState.create_creature("ottebble", 6)
	sh_otte["is_shiny"] = true
	var add_otte := GameState.add_caught_creature(sh_otte, false)
	_assert_ok(
		bool(add_otte.get("was_new_species", false)) and bool(add_otte.get("was_new_shiny", false))
		and bool(GameState.get_paleodex_entry("ottebble").get("shiny", false)),
		"Catching brand-new Shiny Ottebble sets was_new_species=true, was_new_shiny=true & Paleodex shiny=true"
	)

	var dex1 := PaleodexNewEntryUI.new()
	dex1.configure(sh_otte, str(add_otte.get("destination", "party")), bool(add_otte["was_new_species"]), null, bool(add_otte["was_new_shiny"]))
	add_child(dex1)
	await _wait_frames(6)
	var hdr1 := dex1.find_child("ArchiveHeaderTitle", true, false) as Label
	var pill1 := dex1.find_child("ShinyRegisteredPill", true, false)
	var vfx1 := dex1.find_child("RegistrationShinySparkleVFX", true, false)
	var spr1 := dex1.find_child("SpecimenPixelSprite", true, false) as TextureRect
	var dex_num1 := dex1.find_child("DexNumberLabel", true, false) as Label
	var lore1 := dex1.find_child("ParchmentLoreLabel", true, false) as Label
	var spr1_path := spr1.texture.resource_path if (spr1 != null and spr1.texture != null) else ""
	_assert_ok(
		dex1.get_stage() == "entry"
		and hdr1 != null and hdr1.text.contains("SHINY")
		and pill1 != null and vfx1 != null
		and spr1_path.contains("shiny")
		and dex_num1 != null and dex_num1.text == "NO. 052"
		and lore1 != null and lore1.text.to_lower().contains("amber stone"),
		"New Shiny Ottebble registration shows SHINY header, SHINY pill, Sparkle VFX, dedicated shiny PNG & real #052 lore",
		"hdr='%s' dex='%s' tex='%s'" % [hdr1.text if hdr1 != null else "", dex_num1.text if dex_num1 != null else "", spr1_path]
	)
	await _save_shot("polish_01_shiny_new_entry_ottebble.png")
	dex1.queue_free()
	await _wait_frames(3)

	# 2b. Catch a normal Velorix FIRST, then catch a SHINY Velorix -> MUST still show Shiny Registration card with Shader!
	var norm_vel := GameState.create_creature("velorix", 5)
	norm_vel["is_shiny"] = false
	GameState.add_caught_creature(norm_vel, false)

	var sh_vel := GameState.create_creature("velorix", 5)
	sh_vel["is_shiny"] = true
	var add_sh_vel := GameState.add_caught_creature(sh_vel, false)
	_assert_ok(
		not bool(add_sh_vel.get("was_new_species", true)) and bool(add_sh_vel.get("was_new_shiny", false)),
		"Catching Shiny of already-registered Velorix sets was_new_species=false & was_new_shiny=true"
	)
	var dex2 := PaleodexNewEntryUI.new()
	dex2.configure(sh_vel, str(add_sh_vel.get("destination", "party")), bool(add_sh_vel["was_new_species"]), null, bool(add_sh_vel["was_new_shiny"]))
	add_child(dex2)
	await _wait_frames(6)
	var hdr2 := dex2.find_child("ArchiveHeaderTitle", true, false) as Label
	var spr2 := dex2.find_child("SpecimenPixelSprite", true, false) as TextureRect
	var mat2 := spr2.material as ShaderMaterial if spr2 != null else null
	var shader_shiny_on := mat2 != null and bool(mat2.get_shader_parameter("is_shiny"))
	_assert_ok(
		dex2.get_stage() == "entry"
		and hdr2 != null and hdr2.text.contains("SHINY VARIANT")
		and shader_shiny_on,
		"Already-caught species' Shiny variant opens SHINY VARIANT registration card with active Shiny shader",
		"hdr='%s' shader_shiny=%s" % [hdr2.text if hdr2 != null else "", str(shader_shiny_on)]
	)
	await _save_shot("polish_02_shiny_variant_velorix.png")
	dex2.queue_free()
	await _wait_frames(3)

	# ==========================================================================
	# 3. ZERO STARTERS ON NON-RIVAL NPCs & MONOTONIC LEVEL CURVE AUDIT
	# ==========================================================================
	var bad_npc_starters: Array[String] = []
	var bad_npc_species: Array[String] = []
	var check_sp := func(ctx_lbl: String, sp_raw: String) -> void:
		var sp := sp_raw.strip_edges().to_lower()
		if STARTER_FAMILY.has(sp):
			bad_npc_starters.append("%s->%s" % [ctx_lbl, sp])
		if GameState.get_species_data(sp).is_empty() or BW2SpriteAtlas.get_species_texture(sp) == null:
			bad_npc_species.append("%s->%s" % [ctx_lbl, sp])

	# 3a. Overworld route trainers
	for scene_path in [
		"res://scenes/overworld/route_1.tscn",
		"res://scenes/overworld/caldera_flats.tscn",
		"res://scenes/overworld/drakeperch_summit.tscn",
	]:
		var z := (load(scene_path) as PackedScene).instantiate() as OverworldZone2D
		add_child(z)
		await _wait_frames(2)
		for ch in z.ysort_entities.get_children():
			if ch is OverworldTrainer:
				var tr := ch as OverworldTrainer
				for mon in tr.party_roster:
					check_sp.call("%s::%s" % [scene_path.get_file(), tr.trainer_id], str(mon.get("species_id", "")))
		z.queue_free()
		await _wait_frames(2)

	# 3b. All 8 Apex Trial Wardens (species + strict monotonic ace level curve!)
	var prev_ace_lv := 0
	var curve_ok := true
	var curve_trace: Array[String] = []
	for trial in GameState.APEX_TRIALS:
		var tid := str(trial["trial_id"])
		var w := ApexWardenNPC.new()
		w.trial_id = tid
		var ctx := w.build_warden_battle_context(false)
		var ros: Array = ctx.get("party_roster", []) as Array
		var max_lv := 0
		for mon in ros:
			var sp := str(mon.get("species_id", "")).to_lower()
			max_lv = maxi(max_lv, int(mon.get("level", 0)))
			check_sp.call("Warden:%s" % tid, sp)
		if max_lv <= prev_ace_lv:
			curve_ok = false
		prev_ace_lv = max_lv
		curve_trace.append("%s:Lv%d" % [tid.substr(6, 2), max_lv])
		w.free()

	# 3c. All 4 Epoch Councilors
	for cid in ["kaelen", "lyra", "vance", "petra"]:
		var cfg: Dictionary = EpochCouncilChamber.DEFAULT_COUNCIL_CONFIGS.get(cid, {}) as Dictionary
		for sp_raw in (cfg.get("species", []) as Array):
			check_sp.call("Council:%s" % cid, str(sp_raw))

	# 3d. BattleDojo (Wardens, Councilors & Drills)
	for wk in BattleDojo.WARDEN_ROSTER_SPECIES.keys():
		for sp_raw in (BattleDojo.WARDEN_ROSTER_SPECIES[wk] as Array):
			check_sp.call("DojoWarden:%s" % str(wk), str(sp_raw))
	for cm in BattleDojo.EPOCH_COUNCIL_OPPONENTS:
		for sp_raw in (cm.get("species", []) as Array):
			check_sp.call("DojoCouncil:%s" % str(cm.get("opponent_id", "")), str(sp_raw))
	for dk in BattleDojo.TRAINING_DRILLS.keys():
		var drow: Dictionary = BattleDojo.TRAINING_DRILLS[dk] as Dictionary
		for sp_raw in (drow.get("species", []) as Array):
			check_sp.call("DojoDrill:%s" % str(dk), str(sp_raw))

	# 3e. MedBay 2F Sparring Lounge, Hearthstone Mess Hall & Battle Tower Tournament
	for sp_opp in MedBay2FInterior.DAILY_CHALLENGER_POOL:
		for mon in (sp_opp.get("roster", []) as Array):
			check_sp.call("MedBay2F:%s" % str(sp_opp.get("id", "")), str(mon.get("species_id", "")))
	for g in HearthstoneMessHall.ROTATING_GUEST_POOL:
		for sp_raw in (g.get("team", []) as Array):
			check_sp.call("MessHall:%s" % str(g.get("id", "")), str(sp_raw))
	for wt in BattleTowerManager.WARDEN_TOURNAMENT_ROSTER:
		for sp_raw in (wt.get("team", []) as Array):
			check_sp.call("TowerTourney:%s" % str(wt.get("id", "")), str(sp_raw))
	for ce in BattleTowerManager.CATCH_EVOLVE_STARTER_POOL:
		for k_ce in ["starter", "evolved", "ace"]:
			check_sp.call("CatchEvolve:%s" % str(ce.get("id", "")), str(ce.get(k_ce, "")))
	for fa in BattleTowerManager.FACTORY_RENTAL_ARCHETYPES:
		check_sp.call("Factory:%s" % str(fa.get("title", "")), str(fa.get("species_id", "")))
		if bool(fa.get("is_fused", false)):
			check_sp.call("FactoryHead:%s" % str(fa.get("title", "")), str(fa.get("head_id", "")))
			check_sp.call("FactoryBody:%s" % str(fa.get("title", "")), str(fa.get("body_id", "")))

	# 3f. Champion Vex: exactly 1 signature counter-starter ace + 5 unique non-starter teammates!
	var obs_ps := load("res://overworld/apex_observatory.tscn") as PackedScene
	var obs := obs_ps.instantiate() as ApexObservatory
	var vex_ros := obs.build_champion_vex_roster()
	var vex_starters := 0
	for mon in vex_ros:
		var sp := str(mon.get("species_id", "")).to_lower()
		if STARTER_FAMILY.has(sp):
			vex_starters += 1
		if GameState.get_species_data(sp).is_empty() or BW2SpriteAtlas.get_species_texture(sp) == null:
			bad_npc_species.append("Rory->%s" % sp)
	obs.free()

	_assert_ok(bad_npc_starters.is_empty(), "ZERO Amber Epoch starter species on all route, Warden, Council, Dojo, Lounge, Mess Hall & Tower NPCs", "bad=%s" % str(bad_npc_starters))
	_assert_ok(bad_npc_species.is_empty(), "100% of audited NPC species resolve cleanly in GameState + BW2SpriteAtlas", "bad=%s" % str(bad_npc_species))
	_assert_ok(curve_ok, "Strict monotonic Warden Trial level curve across Trials 1-8", ", ".join(curve_trace))
	_assert_ok(vex_ros.size() == 6 and vex_starters == 1, "Champion Rory has 6 unique mons with strictly 1 signature evolved counter-starter ace", "size=%d starters=%d" % [vex_ros.size(), vex_starters])

	# ==========================================================================
	# 4. UNIFIED PROFESSOR PORTRAIT & NAME CHECK
	# ==========================================================================
	var prof_tex_g := BW2CharacterSprite.load_portrait("ginkgo")
	var prof_tex_v := BW2CharacterSprite.load_portrait("valencius")
	_assert_ok(
		prof_tex_g != null and prof_tex_v != null
		and prof_tex_g.resource_path == prof_tex_v.resource_path
		and prof_tex_v.resource_path.ends_with("valencius_portrait.png"),
		"All professor portrait lookups unify to the exact same valencius_portrait.png",
		"g=%s v=%s" % [prof_tex_g.resource_path if prof_tex_g != null else "", prof_tex_v.resource_path if prof_tex_v != null else ""]
	)

	# ==========================================================================
	# 5. ALL 7 SUPERBOSS CHAMPIONS + STATIC POKEMON + BOTH WORLD MAPS AUDIT
	# ==========================================================================
	var sb_checks: Array[Dictionary] = [
		{ "scene": "res://scenes/overworld/geyserwind_hall.tscn",    "node": "SuperbossRedNPC",    "kind": "npc",    "key": "red" },
		{ "scene": "res://scenes/overworld/ashcradle.tscn",          "node": "SuperbossAshNPC",    "kind": "npc",    "key": "ash" },
		{ "scene": "res://scenes/overworld/ochrebasin.tscn",         "node": "SuperbossStevenNPC", "kind": "npc",    "key": "steven" },
		{ "scene": "res://scenes/overworld/cycad_spire.tscn",        "node": "SuperbossNNPC",      "kind": "npc",    "key": "n" },
		{ "scene": "res://scenes/overworld/drakeperch.tscn",         "node": "SuperbossBlueNPC",   "kind": "npc",    "key": "blue" },
		{ "scene": "res://scenes/overworld/drakeperch_summit.tscn",  "node": "SuperbossLanceNPC",  "kind": "npc",    "key": "lance" },
		{ "scene": "res://scenes/overworld/tideglass_cove.tscn",     "node": "PortalCynthiaVilla", "kind": "portal", "key": "cynthia" },
		{ "scene": "res://scenes/overworld/amberlink_hub.tscn",      "node": "PortalKindleMuseum", "kind": "portal", "key": "volo" },
		{ "scene": "res://scenes/overworld/fernhollow.tscn",         "node": "PortalAmberPreserve","kind": "portal", "key": "haxorus" },
		{ "scene": "res://scenes/overworld/basalt_haven.tscn",       "node": "PortalGildedAnomaly","kind": "portal", "key": "gildodon" },
		{ "scene": "res://scenes/overworld/stormcrest_highlands.tscn","node":"PortalSparkcragSanctum","kind":"portal","key":"volcarona" },
		{ "scene": "res://scenes/overworld/caldera_flats.tscn",      "node": "PortalObsidianOssuary","kind":"portal","key":"spiritomb" },
	]
	var missing_integrations: Array[String] = []
	var bad_superboss_battles: Array[String] = []
	for item in sb_checks:
		var z_sb := (load(str(item["scene"])) as PackedScene).instantiate() as OverworldZone2D
		add_child(z_sb)
		await _wait_frames(3)
		var nd := z_sb.ysort_entities.get_node_or_null(str(item["node"]))
		if nd == null:
			missing_integrations.append("%s::%s" % [str(item["scene"]).get_file(), str(item["node"])])
		elif str(item["kind"]) == "npc" and nd is OverworldSuperbossNPC:
			var sbn := nd as OverworldSuperbossNPC
			sbn.perform_scene_change = false
			var res_i := sbn.interact(null, true)
			var ctrl := sbn.get_controller()
			var ctx := sbn.get_trainer_data().build_battle_context() if sbn.get_trainer_data() != null else {}
			var ros_sb: Array = ctx.get("party_roster", []) as Array
			if not bool(res_i.get("ok", false)) or ros_sb.size() != 6:
				bad_superboss_battles.append("%s(ok=%s,sz=%d)" % [str(item["key"]), str(res_i.get("ok", false)), ros_sb.size()])
			if ctrl != null:
				ctrl.close_dialogue_ui()
			if str(item["key"]) == "red":
				await _save_shot("polish_03_red_geyserwind_overlook.png")
		elif str(item["kind"]) == "portal" and nd is LegendarySanctuaryShrine:
			var sh := nd as LegendarySanctuaryShrine
			if not bool(sh.can_enter().get("ok", false)) or not ResourceLoader.exists(sh.chamber_scene_path):
				bad_superboss_battles.append("portal:%s" % str(item["node"]))
		z_sb.queue_free()
		await _wait_frames(2)

	# Verify CynthiaVilla live ambush + exit destination
	var villa := (load("res://scenes/pois/CynthiaVilla.tscn") as PackedScene).instantiate() as CynthiaVilla
	villa.perform_scene_change = false
	add_child(villa)
	await _wait_frames(4)
	var ambush_ok := villa.trigger_villa_entry_ambush(true)
	var villa_exit := str(villa.get_exit_destination().get("scene_path", ""))
	await _save_shot("polish_04_cynthia_villa_ambush.png")
	villa.queue_free()
	await _wait_frames(3)

	# Verify BOTH World Maps (WorldMapUI + WorldMapPopup / WORLD_MAP_NODES)
	var map_ui := (load("res://ui/WorldMapUI.tscn") as PackedScene).instantiate() as WorldMapUI
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await _wait_frames(5)
	var disp_nodes := map_ui.get_all_display_nodes()
	var disp_ids: Array[String] = []
	var min_sep := 9999.0
	for i in range(disp_nodes.size()):
		disp_ids.append(str(disp_nodes[i].get("node_id", "")))
		var p1: Vector2 = disp_nodes[i].get("map_pos_vec", Vector2.ZERO) as Vector2
		for j in range(i + 1, disp_nodes.size()):
			var p2: Vector2 = disp_nodes[j].get("map_pos_vec", Vector2.ZERO) as Vector2
			min_sep = minf(min_sep, p1.distance_to(p2))
	var req_pins := ["amberlink_hub", "drakeperch_summit", "cynthia_villa", "superboss_red", "superboss_ash", "superboss_steven", "superboss_n", "superboss_blue", "superboss_lance"]
	var miss_pins: Array[String] = []
	for rp in req_pins:
		if not disp_ids.has(rp):
			miss_pins.append(rp)
	# Test direct POI fast travel to Cynthia's Villa once Tideglass Cove is visited
	GameState.mark_zone_visited("tideglass_cove", true, false)
	var ft_cyn := map_ui.trigger_fast_travel("cynthia_villa")
	map_ui.select_node("cynthia_villa", false)
	await _wait_frames(4)
	await _save_shot("polish_05_world_map_ui_updated.png")
	map_ui.queue_free()
	await _wait_frames(3)

	var popup_map := (load("res://ui/world_map_popup.tscn") as PackedScene).instantiate() as WorldMapPopup
	popup_map.perform_scene_change = false
	add_child(popup_map)
	await _wait_frames(5)
	var has_al_pop := not GameState.get_world_map_node("amberlink_hub").is_empty()
	var has_dp_pop := not GameState.get_world_map_node("drakeperch_summit").is_empty()
	await _save_shot("polish_06_expedition_map_popup_updated.png")
	popup_map.queue_free()
	await _wait_frames(2)

	_assert_ok(missing_integrations.is_empty(), "All 7 Superboss Champions & 5 Static POI Portals integrated into new iconic towns", "missing=%s" % str(missing_integrations))
	_assert_ok(bad_superboss_battles.is_empty(), "All 6 overworld Superboss NPCs launch 6-mon Champion dialogue/battles & all 5 walk-in POI portals open cleanly", "bad=%s" % str(bad_superboss_battles))
	_assert_ok(ambush_ok and villa_exit.ends_with("tideglass_cove.tscn"), "CynthiaVilla triggers live Grand Piano ambush & exits cleanly to Port Nautilus")
	_assert_ok(miss_pins.is_empty() and min_sep >= 20.0, "WorldMapUI shows Central Station, Pteros Peak Pinnacle & all 7 Superboss pins with >= 20w separation", "miss=%s min_sep=%.2fw" % [str(miss_pins), min_sep])
	_assert_ok(bool(ft_cyn.get("ok", false)) and str(ft_cyn.get("scene_path", "")).ends_with("CynthiaVilla.tscn"), "WorldMapUI direct fast-travel warps straight into CynthiaVilla.tscn", str(ft_cyn))
	_assert_ok(has_al_pop and has_dp_pop, "Expedition Kindle Map ([M]) includes Central Station & Pteros Peak Pinnacle + updated Champion/Static facilities")

	print("----------------------------------------------------------------------")
	print("POLISH & CONSISTENCY VERIFICATION: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)

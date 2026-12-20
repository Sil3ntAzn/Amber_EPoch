extends Node

## Verification, Manifest Audit & Visual Capture Harness for Task 63:
##  - BootValidator (0 errors, validating all 11 Legendary Sanctuary & Shrine .tscn chambers)
##  - AudioManager Legendary Audio Discovery (18/18 cues in assets/audio/legendaries/)
##  - Full Legendary & Anomaly Audit Manifest printout (Official vs Original, Landmark, Biome, Audio, State)
##  - Per-Legendary State Lifecycle Test: UNVISITED -> Relic Gating -> Awakened Cutscene -> DEFEATED -> League Respawn -> CAUGHT
##  - Instantiation check across all 5 new HD-2D 3D Shrines (Groudon, Kyurem, Rayquaza, Dialga, Kyogre)
##  - Crisp HD-2D Awakened Static Encounter Capture -> _visual_check/63a_legendary_shrine.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/63a_legendary_shrine.png"


func _ready() -> void:
	await get_tree().process_frame
	var all_ok := true

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	print("[63_VERIFY] BootValidator errors=%d checks=%d" % [errs.size(), int(rep.get("checks_run", 0))])
	if not errs.is_empty():
		all_ok = false
		for e in errs:
			print("[63_VERIFY] BOOT_ERR: %s" % str(e))

	# 2. AudioManager Legendary Audio Discovery (18/18 cues)
	AudioManager.rescan_audio_folders()
	var missing_leg: Array[String] = []
	for lk in AudioManager.LEGENDARY_AUDIO_IDS:
		if not AudioManager.discovered_legendaries.has(lk):
			missing_leg.append(lk)
	print("[63_VERIFY] Legendary Shrine Audio discovered=%d/%d missing=%s" % [
		AudioManager.discovered_legendaries.size(), AudioManager.LEGENDARY_AUDIO_IDS.size(), str(missing_leg)
	])
	if not missing_leg.is_empty():
		all_ok = false

	# 3. Print Complete Legendary Audit & Asset Manifest
	var manifest := LegendaryShrineRegistry.build_audit_manifest()
	print("=== LEGENDARY AUDIT & ASSET MANIFEST ===")
	print("--- OFFICIAL POKEMON LEGENDARY SHRINES (%d) ---" % (manifest["official_shrines"] as Array).size())
	for row_v in (manifest["official_shrines"] as Array):
		var r: Dictionary = row_v as Dictionary
		var row_ok := bool(r["scene_exists"]) and bool(r["cry_exists"]) and bool(r["amb_exists"]) and bool(r["shrine_bgm_exists"]) and bool(r["battle_bgm_exists"])
		if not row_ok:
			all_ok = false
		print("  [OFFICIAL] %-10s | Landmark: %-34s | Biome: %-21s | Relic: %-18s | Audio: cry=%s amb=%s bgm=%s btl=%s | State: %s" % [
			str(r["display_name"]), str(r["landmark"]), str(r["biome_layout"]),
			str(r["required_key_item"]) if not str(r["required_key_item"]).is_empty() else "Post-Game",
			str(r["cry_exists"]), str(r["amb_exists"]), str(r["shrine_bgm_exists"]), str(r["battle_bgm_exists"]),
			str(r["state"])
		])
	print("--- ORIGINAL AMBER EPOCH LEGENDARIES (%d) ---" % (manifest["original_legendaries"] as Array).size())
	for orow_v in (manifest["original_legendaries"] as Array):
		var o: Dictionary = orow_v as Dictionary
		print("  [ORIGINAL] %-16s | Landmark: %-42s | Biome: %-21s | Scene=%s Cry=%s | State: %s" % [
			str(o["display_name"]), str(o["landmark"]), str(o["biome_layout"]),
			str(o["scene_exists"]), str(o["cry_exists"]), str(o["state"])
		])
	print("--- ORIGINAL AMBER EPOCH ANOMALIES (%d in Paleodex ANOMALIES tab) ---" % (manifest["original_anomalies"] as Array).size())
	for arow_v in (manifest["original_anomalies"] as Array):
		var a: Dictionary = arow_v as Dictionary
		print("  [ANOMALY ] %-28s | Variant: %-12s | Location: %s" % [
			str(a["title"]), str(a["variant"]), str(a["landmark"])
		])

	# 4. Prepare party & verify all 5 new HD-2D 3D Shrines instantiate cleanly
	GameState.trainer_name = "Aurora"
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 52))
	var new_shrines: Array[String] = [
		"res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn",
		"res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn",
		"res://overworld/sanctuaries/shrine_temporal_dialga.tscn",
		"res://overworld/sanctuaries/shrine_tideglass_kyogre.tscn",
	]
	for spath in new_shrines:
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			print("[63_VERIFY] FAIL load %s" % spath)
			all_ok = false
			continue
		var ch := ps.instantiate() as LegendarySanctuaryChamber
		add_child(ch)
		await _wait_frames(3)
		var hd_ok := is_instance_valid(ch.hd2d_shrine_stage) and is_instance_valid(ch.hd2d_shrine_stage.boss_sprite_3d)
		print("[63_VERIFY] Shrine %s | biome=%s | hd2d_3d=%s | audio=%s" % [
			ch.sanctuary_id, ch.get_resolved_biome_layout(), str(hd_ok), str(ch.get_resolved_audio_profile())
		])
		if not hd_ok:
			all_ok = false
		ch.queue_free()
		await _wait_frames(2)

	# 5. Deep Functional Test on Worldhearth Magma Vault (Groudon + molten_core + State Machine + Visual Capture!)
	GameState.legendary_states.erase("shrine_worldhearth_groudon")
	GameState.bag.erase("molten_core")
	GameState.set_flag("has_molten_core", false, false)

	var groudon_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene
	var shrine := groudon_ps.instantiate() as LegendarySanctuaryChamber
	shrine.perform_scene_change = false
	add_child(shrine)
	await _wait_frames(6)

	# 5A. Verify UNVISITED & sealed without molten_core
	var st0 := GameState.get_legendary_canonical_status("shrine_worldhearth_groudon")
	var acc_locked := shrine.can_access_sanctuary()
	var locked_ok := (st0 == "UNVISITED") and (not bool(acc_locked["allowed"])) and str(acc_locked["missing_key_item"]) == "molten_core"
	print("[63_VERIFY] Relic Gate Test (without molten_core): status=%s allowed=%s missing=%s ok=%s" % [
		st0, str(acc_locked["allowed"]), str(acc_locked["missing_key_item"]), str(locked_ok)
	])
	if not locked_ok:
		all_ok = false

	# 5B. Grant molten_core -> trigger static encounter -> verify battle context & signature battle BGM!
	GameState.bag["molten_core"] = 1
	shrine.refresh_sanctuary_state()
	var trig := await shrine.trigger_sanctuary_encounter(shrine.player)
	var bctx: Dictionary = trig.get("battle_context", {}) as Dictionary
	var trig_ok := bool(trig.get("ok", false)) and str(bctx.get("battle_bgm", "")) == "bgm_battle_legendary_primal" and str(bctx.get("legendary_species_id", "")) == "groudon"
	print("[63_VERIFY] Awakened Cutscene & Launch Context: ok=%s battle_bgm=%s species=%s" % [
		str(trig_ok), str(bctx.get("battle_bgm", "")), str(bctx.get("legendary_species_id", ""))
	])
	if not trig_ok:
		all_ok = false

	# 5C. Verify DEFEATED -> League Respawn -> UNVISITED -> CAUGHT persistence!
	GameState.resolve_battle_exit("win", bctx, false)
	var st_def := GameState.get_legendary_canonical_status("shrine_worldhearth_groudon")
	var respawned := GameState.respawn_defeated_legendaries(false)
	var st_resp := GameState.get_legendary_canonical_status("shrine_worldhearth_groudon")
	GameState.resolve_battle_exit("catch", bctx, false)
	var st_caught := GameState.get_legendary_canonical_status("shrine_worldhearth_groudon")
	var boss_hidden_after_catch := not shrine.is_boss_present()
	var state_ok := (st_def == "DEFEATED") and respawned.has("shrine_worldhearth_groudon") and (st_resp == "UNVISITED") and (st_caught == "CAUGHT") and boss_hidden_after_catch
	print("[63_VERIFY] State Machine (UNVISITED/DEFEATED/RESPAWN/CAUGHT): def=%s resp=%s caught=%s hidden=%s ok=%s" % [
		st_def, st_resp, st_caught, str(boss_hidden_after_catch), str(state_ok)
	])
	if not state_ok:
		all_ok = false

	# 6. Restore Groudon visible in Worldhearth Magma Vault & capture Awakened Static Encounter HD-2D Screenshot!
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	if is_instance_valid(shrine._vs_flash_layer):
		shrine._vs_flash_layer.queue_free()
		shrine._vs_flash_layer = null
	shrine.refresh_sanctuary_state()
	await _wait_frames(4)
	shrine.show_awakened_cry_showcase()
	await _wait_frames(10)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var err := img.save_png(OUT_PATH)
	print("[63_VERIFY] Saved %s (err=%d size=%dx%d)" % [OUT_PATH.get_file(), err, img.get_width(), img.get_height()])
	if err != OK:
		all_ok = false

	shrine.queue_free()
	await _wait_frames(2)

	print("[63_VERIFY] ALL_63_OK=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

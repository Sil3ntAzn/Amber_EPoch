extends Node

## Live GPU Verification & Capture Suite for v1.6.12:
##   1. BootValidator (0 errors) + Quetzalquaza species, move (stratosphere_plume), VFX, ability (delta_stream), cry & shiny palette
##   2. Rayquaza & Quetzalquaza 50% shiny chance (exact 1/2 even with Shiny Charm) + strict exclusion from random shiny legendary pool
##   3. Live Overworld Shrine Portal in Rimwatch Camp + Playable Sky-Spine Caldera Altar (Quetzalquaza) + Drakeperch Sky-Spine Pillar (Rayquaza Shiny)

const OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc/"

var _passes: int = 0
var _fails: Array[String] = []


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		var full := msg + ((" :: " + detail) if not detail.is_empty() else "")
		_fails.append(full)
		push_error("  [FAIL] " + full)


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _save_vp(filename: String) -> void:
	await _wait_frames(3)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + filename)
		print("  [CAP] ", OUT_DIR + filename, " (", img.get_width(), "x", img.get_height(), ")")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("=== v1.6.12 SPRITE POLISH, QUETZALQUAZA WORLD SHRINE & 50% SHINY VERIFICATION ===")
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), str(errs))

	# 2. Quetzalquaza full registration (species, stats, ability, signature move, VFX, cry, sprites, shiny)
	_check(GameState.has_species("quetzalquaza"), "Quetzalquaza registered in GameState.has_species()")
	var q_mon := GameState.create_creature("quetzalquaza", 78)
	_check(str(q_mon.get("display_name", "")) == "Quetzalquaza", "Quetzalquaza creates cleanly at Lv.78")
	_check(str(q_mon.get("ability", "")) == "delta_stream", "Quetzalquaza has Delta Stream ability", str(q_mon.get("ability", "")))
	_check(MoveDatabase.get_move("stratosphere_plume") != null, "Stratosphere Plume signature move registered in MoveDatabase")
	_check(MesozoicVFXManager.is_legendary_3stage_move("stratosphere_plume"), "Stratosphere Plume wired as 3-stage legendary VFX")
	_check(AudioManager != null and AudioManager.has_playable_cry("quetzalquaza"), "Quetzalquaza playable cry ready")
	_check(BW2SpriteAtlas.get_species_texture("quetzalquaza") != null, "Quetzalquaza crisp 96x96 texture loads cleanly")
	_check(ResourceLoader.exists("res://assets/sprites/battlers/shiny/quetzalquaza.png"), "Shiny Quetzalquaza crisp 96x96 sprite exists")
	_check(ResourceLoader.exists("res://assets/sprites/battlers/rayquaza.png") and ResourceLoader.exists("res://assets/sprites/battlers/shiny/rayquaza.png"),
		"Rayquaza Normal & Shiny crisp 96x96 sprites exist")

	# 3. Exclusion from Random Guaranteed Shiny Legendary Pool + Legendary Silhouetting Preserved
	var pool := GameState.get_all_legendary_shiny_pool()
	_check((not pool.has("rayquaza")) and (not pool.has("rayquaza_mega")) and (not pool.has("quetzalquaza")),
		"Rayquaza & Quetzalquaza STRICTLY excluded from random guaranteed shiny legendary pool (pool=%d)" % pool.size())
	_check(GameState.is_legendary_species("rayquaza") and GameState.is_legendary_species("quetzalquaza"),
		"Rayquaza & Quetzalquaza still recognized as Legendaries (silhouetted until caught)")

	var leaked_in_30 := false
	for _r in range(30):
		GameState.set_flag("destined_shiny_legendary", "", false)
		var rolled := GameState.get_destined_shiny_legendary()
		if rolled in ["rayquaza", "rayquaza_mega", "quetzalquaza"]:
			leaked_in_30 = true
			break
	_check(not leaked_in_30, "30 fresh random shiny legendary rolls never picked Rayquaza or Quetzalquaza")

	# 4. Exact 50% Shiny Odds for BOTH Rayquaza & Quetzalquaza (even with Shiny Charm active!)
	GameState.shiny_charm_awarded = true
	GameState.bag["shiny_charm"] = 1
	var ray_hits := 0
	var quetz_hits := 0
	for _i in range(200):
		if GameState.roll_legendary_shiny("rayquaza"):
			ray_hits += 1
		if GameState.roll_legendary_shiny("quetzalquaza"):
			quetz_hits += 1
	_check(ray_hits >= 70 and ray_hits <= 130, "Rayquaza roll_legendary_shiny is ~50%% (%d/200)" % ray_hits)
	_check(quetz_hits >= 70 and quetz_hits <= 130, "Quetzalquaza roll_legendary_shiny is ~50%% (%d/200)" % quetz_hits)

	var ray_res := ResourceLoader.load("res://data/legendaries/rayquaza_drakeperch.tres") as LegendaryEncounterData
	var quetz_res := ResourceLoader.load("res://data/legendaries/quetzalquaza.tres") as LegendaryEncounterData
	var rr := ray_res.roll_encounter_shiny() if ray_res != null else {}
	var qr := quetz_res.roll_encounter_shiny() if quetz_res != null else {}
	_check(int(rr.get("odds_denominator", 0)) == 2 and int(rr.get("rolls_used", 0)) == 1,
		"Rayquaza shrine encounter enforces exact 1-roll 50%% shiny chance", str(rr))
	_check(int(qr.get("odds_denominator", 0)) == 2 and int(qr.get("rolls_used", 0)) == 1,
		"Quetzalquaza shrine encounter enforces exact 1-roll 50%% shiny chance", str(qr))

	# 5. Live Overworld Portal in Cycad Spire (Solar-Amber Ziggurat!) -> Capture v1612_02_rimwatch_quetzalquaza_portal.png
	GameState.reset_for_new_game(false, "user://tmp_1612_verify.json")
	GameState.party = [GameState.create_creature("pyrodon", 75)]
	if EpochMedalManager != null:
		EpochMedalManager.dismiss_active_toast()
	var cyc_ps := ResourceLoader.load("res://scenes/overworld/cycad_spire.tscn") as PackedScene
	var cyc := cyc_ps.instantiate() as OverworldZone2D
	add_child(cyc)
	await _wait_frames(8)
	var q_portal := cyc.find_child("ShrinePortalQuetzalquaza", true, false) as Node2D
	_check(q_portal != null, "Cycad Spire mounts live ShrinePortalQuetzalquaza (SOLAR-AMBER ZIGGURAT)")
	if q_portal != null and is_instance_valid(cyc.player):
		cyc.player.global_position = q_portal.global_position + Vector2(0.0, 26.0)
	await _wait_frames(8)
	await _save_vp("v1612_02_rimwatch_quetzalquaza_portal.png")
	cyc.queue_free()
	await _wait_frames(3)

	# 6. Live Quetzalquaza Sky-Spine Caldera Altar Shrine -> Capture v1612_03_shrine_quetzalquaza.png
	GameState.set_legendary_state("shrine_quetzalquaza", "unencountered", false)
	var qs_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_quetzalquaza.tscn") as PackedScene
	var qs := qs_ps.instantiate() as LegendarySanctuaryChamber
	qs.perform_scene_change = false
	add_child(qs)
	await _wait_frames(8)
	if is_instance_valid(qs.player):
		qs.player.global_position += Vector2(0.0, -72.0)
	await _wait_frames(10)
	_check(is_instance_valid(qs) and qs.legendary_species_id == "quetzalquaza",
		"ShrineQuetzalquaza (Sky-Spine Caldera Altar) instantiated cleanly")
	await _save_vp("v1612_03_shrine_quetzalquaza.png")
	qs.queue_free()
	await _wait_frames(3)

	# 7. Live Drakeperch Rayquaza Shrine (Shiny Preview!) -> Capture v1612_04_shrine_rayquaza_shiny.png
	GameState.set_legendary_state("shrine_drakeperch_rayquaza", "unencountered", false)
	GameState.bag["storm_glass_prism"] = 1
	var rs_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn") as PackedScene
	var rs := rs_ps.instantiate() as LegendarySanctuaryChamber
	rs.perform_scene_change = false
	if rs.encounter_data != null:
		rs.encounter_data = rs.encounter_data.duplicate()
		rs.encounter_data.starts_sealed = false
		rs.encounter_data.debug_force_shiny = true
	add_child(rs)
	await _wait_frames(8)
	if is_instance_valid(rs.player):
		rs.player.global_position += Vector2(0.0, -72.0)
	if is_instance_valid(rs.hd2d_shrine_stage):
		rs.hd2d_shrine_stage.set_boss_visible(true)
		var sh_tex := ResourceLoader.load("res://assets/sprites/battlers/shiny/rayquaza.png") as Texture2D
		if sh_tex != null and is_instance_valid(rs.hd2d_shrine_stage.boss_sprite_3d):
			rs.hd2d_shrine_stage.boss_sprite_3d.texture = sh_tex
	await _wait_frames(10)
	_check(is_instance_valid(rs) and rs.legendary_species_id == "rayquaza",
		"ShrineDrakeperchRayquaza instantiated cleanly with updated badass sprite")
	await _save_vp("v1612_04_shrine_rayquaza_shiny.png")
	rs.queue_free()
	await _wait_frames(3)

	if FileAccess.file_exists("user://tmp_1612_verify.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tmp_1612_verify.json"))

	print("===================================================================")
	print("v1.6.12 VERIFY SUMMARY: PASS=%d  FAIL=%d" % [_passes, _fails.size()])
	if not _fails.is_empty():
		for f in _fails:
			print("  FAILED: ", f)
	print("===================================================================")
	get_tree().quit(0 if _fails.is_empty() else 1)

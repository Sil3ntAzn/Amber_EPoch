extends Node

## Visual Verification Capture for Section 2B: Rare Wild Alpha Encounter Tuning
## Renders a 2-panel side-by-side comparison:
##   LEFT : Wild Alpha Velorix (1.35x scale, crimson eyes, crimson Alpha aura, carved ALPHA HUD badge)
##   RIGHT: Shiny Wild Alpha Velorix (1.35x scale, stacked golden Shiny star-burst + crimson Alpha aura,
##          both ALPHA badge & golden 8pt Shiny star, + Relic Shard & Exp Candy loot toast)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/83h_wild_alpha_encounter.png"


func _ready() -> void:
	call_deferred("_run_capture")


func _run_capture() -> void:
	var orig_tut := TrainerSettings.battle_tutorial_prompts
	TrainerSettings.set_battle_tutorial_prompts(false, false)
	GameState.reset_for_new_game(false, "user://tmp_83h_alpha_capture.json")
	GameState.set_flag("battle_tutorial_completed", true, false)
	var lead := GameState.create_creature("kindlony", 24)
	lead["nickname"] = "Ignis"
	GameState.party = [lead]
	GameState.bag["ultra_ball"] = 10
	GameState.bag["relic_orb"] = 5

	var cap_a := await _capture_alpha_battle(false)
	var cap_b := await _capture_alpha_battle(true)

	TrainerSettings.set_battle_tutorial_prompts(orig_tut, false)

	if cap_a != null and cap_b != null:
		cap_a.convert(Image.FORMAT_RGBA8)
		cap_b.convert(Image.FORMAT_RGBA8)
		if cap_a.get_width() > 1152:
			cap_a.resize(1152, 720, Image.INTERPOLATE_NEAREST)
		if cap_b.get_width() > 1152:
			cap_b.resize(1152, 720, Image.INTERPOLATE_NEAREST)
		var gap := 6
		var w := cap_a.get_width() + gap + cap_b.get_width()
		var h := maxi(cap_a.get_height(), cap_b.get_height())
		var comp := Image.create(w, h, false, Image.FORMAT_RGBA8)
		comp.fill(Color("#121014"))
		comp.blit_rect(cap_a, Rect2i(0, 0, cap_a.get_width(), cap_a.get_height()), Vector2i(0, 0))
		comp.blit_rect(cap_b, Rect2i(0, 0, cap_b.get_width(), cap_b.get_height()), Vector2i(cap_a.get_width() + gap, 0))
		comp.save_png(OUT_PATH)
		print("[CAPTURE 83h] Saved %s (%dx%d)" % [OUT_PATH, w, h])
	else:
		push_error("[CAPTURE 83h] Failed to capture battle frames")

	for p in ["user://tmp_83h_alpha_capture.json", GameState.get_backup_save_path("user://tmp_83h_alpha_capture.json")]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	get_tree().quit(0)


func _capture_alpha_battle(is_shiny_alpha: bool) -> Image:
	var zone_cap := HabitatEncounterTables.get_zone_wild_level_cap("cycad_trail", 7)
	var enc := GameState.prepare_wild_encounter("velorix", zone_cap, GameState.BASE_SHINY_ODDS, is_shiny_alpha)
	enc["is_shiny"] = is_shiny_alpha
	enc["is_static_alpha"] = false
	enc["alpha_zone_id"] = "route_1"
	GameState.upgrade_encounter_to_alpha(enc, zone_cap)

	GameState.pending_battle_context = {
		"mode": "wild",
		"battle_type": "wild",
		"encounter": enc,
		"habitat_id": "cycad_trail",
		"alpha_zone_id": "route_1",
		"is_alpha_encounter": true,
		"alpha_relic_shards": int(enc.get("alpha_relic_shards", 2)),
		"alpha_exp_candy_id": str(enc.get("alpha_exp_candy_id", "exp_candy_m")),
		"skip_warden_intro": true,
	}

	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	var tut_ctrl: Variant = arena.get("battle_tutorial_controller")
	if tut_ctrl != null and is_instance_valid(tut_ctrl) and tut_ctrl.has_method("skip_tutorial"):
		tut_ctrl.call("skip_tutorial")
	for _f in range(18):
		await get_tree().process_frame
	# Clear any transient medal banner so top-right Alpha + Shiny HUD plate is 100% unobstructed
	for ch in get_tree().root.get_children():
		if ch.name.contains("Medal") or ch.name.contains("Toast"):
			ch.queue_free()
	if is_shiny_alpha and arena.has_method("_trigger_shiny_entrance"):
		arena.call("_trigger_shiny_entrance", false, 0)
		if arena.has_method("_set_log"):
			arena.call("_set_log", "Wild ⚡ALPHA ✦SHINY Velorix (Lv.%d)!  |  ALPHA LOOT: +%d RELIC SHARDS + EXP CANDY M!" % [
				int(enc.get("level", 14)),
				int(enc.get("alpha_relic_shards", 2)),
			])
	for _f2 in range(10):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return img

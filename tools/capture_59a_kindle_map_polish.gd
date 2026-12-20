extends Node

## Verification & visual capture harness for 59a_kindle_map_polish.png:
## Verifies BootValidator (0 errors), all 3 Ptero Taxi progression states (Locked Pre-Trial I,
## Unlocked Unvisited Pad, Unlocked Visited Pad), GameState.ptero_taxi_unlocked save/load
## serialization, and map pin label spacing (TIDEGLASS COVE bracket clearance + FERNHOLLOW /
## RIMWATCH CAMP separation & 1px connector ticks).

const OUT_PNG: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/59a_kindle_map_polish.png"
const SCRATCH_LOCKED: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/59a_state1_locked.png"
const SCRATCH_UNVISITED: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/59a_state2_unvisited.png"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_size(Vector2i(1152, 720))
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	await _tick(3)
	var boot_res := BootValidator.run_validation(true)
	var boot_errs := int(boot_res.get("error_count", -1))
	var boot_checks := int(boot_res.get("checks_run", 0))
	print("BOOT_VALIDATOR_59A errors=%d checks=%d" % [boot_errs, boot_checks])

	var bg_scene := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate()
	add_child(bg_scene)
	await _tick(3)

	# --- STATE 1: Pre-Milestone Locked (ptero_taxi_unlocked = false, 0 trials) ---
	GameState.active_rift_outbreaks.clear()
	GameState.cleared_apex_trials.clear()
	for i in range(1, 9):
		GameState.set_flag("apex_trial_%d_cleared" % i, false, false)
	GameState.set_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, false, false)
	GameState.bag.erase("ptero_whistle")
	GameState.ptero_taxi_unlocked = false
	GameState.visited_zones = PackedStringArray(["fernhollow", "basalt_haven"])
	GameState.current_zone_id = "basalt_haven"

	var map_ui := (load("res://ui/KindleMap.tscn") as PackedScene).instantiate() as KindleMap
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await _tick(4)
	map_ui.select_zone("fernhollow", false)
	await _tick(4)

	var s1_disabled := map_ui._warp_btn.disabled
	var s1_txt := map_ui._warp_btn_lbl.text
	var s1_can := GameState.can_fast_travel_to("fernhollow")
	var s1_ok := (
		s1_disabled and (not s1_can)
		and s1_txt == "PTERO TAXI LOCKED — EARN BASALT EMBLEM (TRIAL I)"
	)
	print("CHECK_STATE1_LOCKED: ok=%s disabled=%s txt='%s'" % [str(s1_ok), str(s1_disabled), s1_txt])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(SCRATCH_LOCKED)

	# --- Unlock via Trial I (Basalt Emblem — trial_01_taro) & verify save/load serialization! ---
	GameState.complete_apex_trial("trial_01_taro", false)
	# Dismiss any medal toast overlay spawned by completing Trial I so the Kindle Map screenshot stays 100% unobstructed
	for ch_root in get_tree().root.get_children():
		if ch_root is CanvasLayer and ch_root != map_ui and ("Medal" in ch_root.name or "Toast" in ch_root.name):
			(ch_root as CanvasLayer).visible = false
		for sub in ch_root.get_children():
			if sub is CanvasLayer and sub != map_ui and ("Medal" in sub.name or "Toast" in sub.name):
				(sub as CanvasLayer).visible = false
	var unlocked_by_t1 := GameState.ptero_taxi_unlocked and GameState.is_ptero_taxi_unlocked() and FastTravelManager.is_unlocked()
	var saved_dict := GameState.to_save_dict()
	var save_has_flag := bool(saved_dict.get("ptero_taxi_unlocked", false))
	GameState.ptero_taxi_unlocked = false
	GameState.from_save_dict(saved_dict)
	var load_restored_flag := GameState.ptero_taxi_unlocked
	print("CHECK_UNLOCK_AND_SAVE: t1_unlock=%s save_flag=%s load_flag=%s" % [
		str(unlocked_by_t1), str(save_has_flag), str(load_restored_flag)
	])

	# --- STATE 2: Unlocked, Unvisited Node (Tideglass Cove not yet visited!) ---
	map_ui.select_zone("tideglass_cove", false)
	await _tick(4)
	var s2_disabled := map_ui._warp_btn.disabled
	var s2_txt := map_ui._warp_btn_lbl.text
	var s2_can := GameState.can_fast_travel_to("tideglass_cove")
	var s2_ok := (
		s2_disabled and (not s2_can)
		and s2_txt == "LANDING PAD UNDISCOVERED — VISIT ON FOOT FIRST"
	)
	print("CHECK_STATE2_UNVISITED: ok=%s disabled=%s txt='%s'" % [str(s2_ok), str(s2_disabled), s2_txt])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(SCRATCH_UNVISITED)

	# --- STATE 3: Unlocked, Visited Node (12/12 Showcase with Tideglass Cove selected!) ---
	GameState.visited_zones.clear()
	for z_id in [
		"fernhollow", "basalt_haven", "ochrebasin", "sparkcrag", "ashcradle",
		"bogstilt", "frosthearth", "tideglass_cove", "cycad_spire", "drakeperch",
		"rimwatch_camp", "geyserwind_hall",
	]:
		GameState.mark_zone_visited(z_id, false, false)
	GameState.current_zone_id = "tideglass_cove"
	for tid in [
		"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
		"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
	]:
		if not GameState.cleared_apex_trials.has(tid):
			GameState.cleared_apex_trials.append(tid)
	for i in range(1, 9):
		GameState.set_flag("apex_trial_%d_cleared" % i, true, false)
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, true, false)
	GameState.set_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, true, false)
	GameState.set_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, true, false)
	GameState.unlock_ptero_taxi(false)

	map_ui._refresh_progress_pill()
	map_ui._refresh_sidebar()
	map_ui._atlas_canvas.queue_redraw()
	await _tick(6)

	var s3_enabled := not map_ui._warp_btn.disabled
	var s3_txt := map_ui._warp_btn_lbl.text
	var s3_can := GameState.can_fast_travel_to("tideglass_cove")
	var s3_ok := (
		s3_enabled and s3_can
		and s3_txt == "PTERO TAXI -> MED-BAY [E]"
	)
	print("CHECK_STATE3_READY: ok=%s enabled=%s txt='%s'" % [str(s3_ok), str(s3_enabled), s3_txt])

	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(OUT_PNG)
	print("CAPTURE_59A err=%d path=%s" % [err, OUT_PNG])

	var all_ok := (
		boot_errs == 0 and err == OK
		and s1_ok and unlocked_by_t1 and save_has_flag and load_restored_flag
		and s2_ok and s3_ok
	)
	print("ALL_59A_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)

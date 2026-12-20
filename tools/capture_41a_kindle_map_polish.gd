extends Node

## GPU Visual Verification Capture: Kindle Map HD-2D Polish (41a)
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/41a_kindle_map_polish.png (1152x720)
## Verifies:
##  1. BootValidator passes with 0 errors
##  2. HD-2D Mesozoic Basin map artwork (630x550, ocean grid/waves, unclipped bronze compass rose)
##  3. Clean typography & kerning (OCHRE BASIN, CLOSE [ESC], clean bottom-left legend)
##  4. Framed Warden Taro portrait inside WARDEN TARO / TRIAL #1 card + carved-basalt/bronze badges & Ptero Taxi CTA
##  5. Top Era filter tabs & Region bar beveled framing and centered icon grouping

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/41a_kindle_map_polish.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", 1))
	var bv_checks: int = int(bv.get("checks_run", 0))
	print("[CAPTURE 41A] BootValidator: %d errors (%d checks)" % [bv_errs, bv_checks])
	if bv_errs != 0:
		get_tree().quit(2)
		return

	# Configure realistic mid-early progression showcasing Ochre Basin, 5 Ptero Taxi landing pads,
	# Warden Taro Trial #1 Cleared, and Fusion Region (Post-Game) locked
	GameState.is_prime_sovereign = false
	GameState.set_flag("fusion_region_unlocked", false, false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.visited_zones.clear()
	for z in ["basalt_haven", "route_1", "sparkcrag_city", "fernhollow", "caldera_flats", "amberlink_hub", "fernwood_canopy"]:
		GameState.mark_zone_visited(z, false, false)
	GameState.current_zone_id = "basalt_haven"
	GameState.cleared_apex_trials = ["trial_01_taro"]
	FastTravelManager.unlock_ptero_whistle(false)

	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(5)

	var map_ui := (load("res://ui/TownMapUI.tscn") as PackedScene).instantiate() as WorldMapPopup
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await _wait_frames(4)
	map_ui.select_zone("ochrebasin", false)
	await _wait_frames(18)

	var ok_title := map_ui._zone_name_lbl.text == "OCHRE BASIN"
	var ok_close := map_ui._close_btn.text == "CLOSE [ESC]"
	var ok_portrait := is_instance_valid(map_ui._trial_portrait_rect) and map_ui._trial_portrait_rect.texture != null
	var ok_map := map_ui.map_backdrop_texture != null and map_ui.map_backdrop_texture.get_width() >= 600
	var stage := map_ui.find_child("CartographicMapStage", true, false) as Control
	var stage_sz := stage.size if is_instance_valid(stage) else Vector2.ZERO
	var leg_sz := map_ui._legend_panel.size if is_instance_valid(map_ui._legend_panel) else Vector2.ZERO

	print("[CAPTURE 41A] Title=%s | Close=%s | PortraitOK=%s | MapTex=%dx%d | Stage=%s | Legend=%s" % [
		map_ui._zone_name_lbl.text,
		map_ui._close_btn.text,
		str(ok_portrait),
		map_ui.map_backdrop_texture.get_width() if map_ui.map_backdrop_texture != null else 0,
		map_ui.map_backdrop_texture.get_height() if map_ui.map_backdrop_texture != null else 0,
		str(stage_sz),
		str(leg_sz),
	])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 41A] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	map_ui.queue_free()
	bh.queue_free()
	await _wait_frames(3)
	var exit_code := 0 if (ok_title and ok_close and ok_portrait and ok_map) else 3
	get_tree().quit(exit_code)

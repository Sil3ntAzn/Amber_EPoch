extends Node

const OUT_PATH := "res://_visual_check/23_qol_and_replayability_systems.png"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_for_new_game(false)
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	# Unlock mid-game Pterosaur Whistle (Trial #3–4 milestone!) & mark 5 iconic Kindle Isles towns visited!
	FastTravelManager.unlock_ptero_whistle(false)
	for zid in ["basalt_haven", "route_1", "sparkcrag_city", "caldera_flats", "amberlink_hub", "fernwood_canopy", "storm_glass_lattice"]:
		GameState.mark_zone_visited(zid, true, false)
	GameState.current_zone_id = "basalt_haven"
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_marina", "trial_03_silt"]

	# Mount Basalt Haven behind the [M] Map overlay so the living HD-2D world sits softly behind the Atlas!
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	get_tree().root.add_child(bh)
	for _i in range(14):
		await get_tree().process_frame

	# Open [M] Map (TownMapUI / WorldMapPopup) focused on Sparkcrag City with Pterosaur Taxi ready!
	var map_ps := load("res://ui/TownMapUI.tscn") as PackedScene
	var wmap := map_ps.instantiate() as WorldMapPopup
	wmap.perform_scene_change = false
	get_tree().root.add_child(wmap)
	for _i in range(8):
		await get_tree().process_frame
	wmap.select_zone("sparkcrag_city", false)
	for _j in range(12):
		await get_tree().process_frame

	var landings := FastTravelManager.get_visited_landing_zones("mesozoic_basin")
	print("[23_QOL] ptero_unlocked=%s visited_landings=%d selected=%s can_fly=%s" % [
		str(FastTravelManager.is_unlocked()),
		landings.size(),
		wmap.get_selected_zone_id(),
		str(FastTravelManager.can_fly_to(wmap.get_selected_zone_id())),
	])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var abs_out := ProjectSettings.globalize_path(OUT_PATH)
	img.save_png(abs_out)
	print("[23_QOL] Saved %s (%dx%d)" % [abs_out, img.get_width(), img.get_height()])

	wmap.queue_free()
	bh.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)

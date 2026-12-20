extends Node

## Verification & Visual Capture for Basalt Haven Visual Polish:
##   1. Ambient dinosaur on the left grass swapped to Ankylith (distinct from Kindlony starter follower)
##   2. Safeguard in AmbientTownCreature / LivingTownsPopulator prevents spawning duplicate active follower/starter
##   3. High-density 56x58 wooden crate & 40x46 oak barrel sprites matching surrounding house prop pixel density
## Saves:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/48e_basalt_haven_polish.png (1152x720)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/48e_basalt_haven_polish.png"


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

	# 1. BootValidator check (0 errors required)
	var bv: Dictionary = BootValidator.run_validation(true)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE48E] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.active_lure_steps = 0
	GameState.active_repel_steps = 0
	GameState.party = [
		GameState.create_starter_instance("kindlony", 6),
	]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(15.2, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(176.0, 422.0)
		bh.player.set_facing(Vector2.DOWN)
		bh.player.set_movement_locked(true)
		bh.player.sync_active_player_avatar()
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(194.0, 424.0)

	# 2. Verify left-grass ambient creature is Ankylith & zero ambient creatures duplicate active follower Kindlony!
	var left_crit := bh.ysort_entities.get_node_or_null("AmbientGardenArchaeoPlume") as AmbientTownCreature
	var no_dup_in_town := true
	for ch in bh.ysort_entities.get_children():
		if ch is AmbientTownCreature:
			var ac := ch as AmbientTownCreature
			if ac.species_id == "kindlony":
				no_dup_in_town = false
	var left_ankylith_ok := is_instance_valid(left_crit) and left_crit.species_id == "ankylith"

	# 3. Verify follower-duplicate safeguard live on a probe TownAmbientDino requesting "kindlony"!
	var probe_dino := TownAmbientDino.new()
	probe_dino.name = "QA_FollowerDuplicateProbe"
	probe_dino.species_id = "kindlony"
	probe_dino.display_name = "Kindlony Probe"
	probe_dino.position = Vector2(240.0, 420.0)
	bh.ysort_entities.add_child(probe_dino)
	await _wait_frames(2)
	var safeguard_ok := (
		probe_dino.was_swapped_for_follower_uniqueness
		and probe_dino.species_id != "kindlony"
		and probe_dino.species_id in AmbientTownCreature.NON_STARTER_TRIASSIC_FALLBACKS
	)
	var swapped_to := probe_dino.species_id
	probe_dino.queue_free()
	await _wait_frames(2)

	# 4. Verify high-density 56x58 crate & 40x46 oak barrel sprites & texel density!
	var crate_sp := bh.hd2d_stage.find_child("SupplyCrateSprite", true, false) as Sprite3D
	var barrel_sp := bh.hd2d_stage.find_child("OakBarrelSprite", true, false) as Sprite3D
	var crate_tex_sz := crate_sp.texture.get_size() if (is_instance_valid(crate_sp) and crate_sp.texture != null) else Vector2.ZERO
	var barrel_tex_sz := barrel_sp.texture.get_size() if (is_instance_valid(barrel_sp) and barrel_sp.texture != null) else Vector2.ZERO
	var props_density_ok := (
		is_instance_valid(crate_sp) and crate_tex_sz.x >= 52.0 and crate_tex_sz.y >= 54.0 and crate_sp.pixel_size <= 0.020
		and is_instance_valid(barrel_sp) and barrel_tex_sz.x >= 36.0 and barrel_tex_sz.y >= 42.0 and barrel_sp.pixel_size <= 0.020
	)

	await get_tree().create_timer(0.45).timeout
	await _wait_frames(4)

	# Frame Player's House & front yard identically to 40b so both fixes are immediately clear!
	if is_instance_valid(bh.hd2d_stage) and is_instance_valid(bh.hd2d_stage.camera):
		bh.hd2d_stage.set_process(false)
		var house_ctr3 := bh.hd2d_stage._map_2d(Vector2(170.0, 392.0))
		bh.hd2d_stage.camera.fov = 38.0
		bh.hd2d_stage.camera.position = house_ctr3 + Vector3(0.0, 6.2, 7.6)
		bh.hd2d_stage.camera.look_at(house_ctr3 + Vector3(0.0, 0.9, 0.2), Vector3.UP)
	await _wait_frames(5)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	print("[CAPTURE48E] Saved %s (%dx%d) err=%d" % [OUT_PATH, img.get_width(), img.get_height(), err])
	print("[CAPTURE48E] left_ankylith=%s no_dup=%s safeguard=%s(swapped->%s) crate=%s(%.4f) barrel=%s(%.4f)" % [
		str(left_ankylith_ok), str(no_dup_in_town), str(safeguard_ok), swapped_to,
		str(crate_tex_sz), crate_sp.pixel_size if is_instance_valid(crate_sp) else 0.0,
		str(barrel_tex_sz), barrel_sp.pixel_size if is_instance_valid(barrel_sp) else 0.0
	])

	var ok := bv_errs == 0 and left_ankylith_ok and no_dup_in_town and safeguard_ok and props_density_ok and err == OK
	print("[CAPTURE48E] ALL_PASSED=%s" % str(ok))
	get_tree().quit(0 if ok else 1)

extends Node

## Visual Verification Capture for Warden Taro's 3-Tier Tectonic Quarry Gym Overhaul:
##  - 32a_taro_gym_puzzle_tier.png  (Tier 2 Quarry Chasm: indoor Rock Crest header w/ ZERO sun/raindrop,
##    recessed carved-bronze & amber-gold floor inlays, 2 flanking Rock/Ground Trainers, pushable boulders,
##    recessed Amber Pressure Sockets, Bridge 1 raised behind player & follower, Dual-Slab Bridge 2 ahead!)
##  - 32b_taro_gym_warden_dais.png  (Tier 3 Warden Taro's Elevated Torchlit Summit Sanctum: dual-slab bridge
##    raised, player + Kindlony follower ascended onto +0.74m dais, columns, braziers, god-rays & Warden Taro!)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await _tick(3)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	GameState.trainer_name = "Aurora"
	GameState.party = [GameState.create_creature("kindlony", 14)]
	GameState.cleared_apex_trials.erase("trial_01_taro")
	GameState.set_flag(StoryFlags.APEX_TRIAL_1_CLEARED, false, false)
	GameState.set_flag("apex_trial_1_puzzle_solved", false, false)
	GameState.set_flag(StoryFlags.get_gym_puzzle_flag("trial_01_taro"), {}, false)
	GameState.set_flag(StoryFlags.get_gym_guide_gift_flag("trial_01_taro"), false, false)
	# Force tropical_rain outdoors to prove indoor Gym header STILL shows ZERO sun/raindrop icons!
	if WeatherManager != null:
		WeatherManager.set_weather("tropical_rain", true, false)

	var gym := (load("res://overworld/interiors/apex_trial_1.tscn") as PackedScene).instantiate() as ApexTrial1Interior
	add_child(gym)
	await _tick(8)

	# Verify indoor Gym header has GymElementalCrestIcon and ZERO Sun/Raindrop weather icons!
	var ribbon := gym.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon
	var has_crest := is_instance_valid(ribbon) and ribbon.find_child("GymElementalCrestIcon", true, false) != null
	var has_sun := is_instance_valid(ribbon) and ribbon.find_child("TimeOfDayPhaseIcon", true, false) != null
	var has_rain := is_instance_valid(ribbon) and ribbon.find_child("WeatherConditionIcon", true, false) != null

	# Verify Trial Guide gift (Amber Tonic) + Statues + Boulder push & Reset softlock prevention!
	var tonic_before := int(GameState.bag.get("amber_tonic", 0))
	gym.interact_trial_guide()
	gym._close_gym_dialogue()
	var tonic_after := int(GameState.bag.get("amber_tonic", 0))
	var b0 := gym.push_boulders[0]
	var orig_b0: Vector2 = b0.position
	b0.call("try_push", Vector2.LEFT)
	gym.reset_unsolved_boulders(false)
	var reset_ok := b0.position.distance_to(orig_b0) < 1.5

	# Solve Tier 1 tutorial plate (raises Bridge 1!) and lock West Tier 2 boulder to show half-raised Dual-Slab Bridge + active East boulder!
	gym.activate_pressure_plate("plate_center")
	gym.activate_pressure_plate("plate_west")
	await _tick(6)

	# ------------------------------------------------------------------
	# 1. Capture 32a_taro_gym_puzzle_tier.png (Tier 2 Quarry Chasm & Boulder Puzzle!)
	# ------------------------------------------------------------------
	if is_instance_valid(gym.player):
		gym.player.global_position = Vector2(18.0, 28.0)
		gym.player.set_facing(Vector2.UP)
	if is_instance_valid(gym.follower):
		gym.follower.global_position = Vector2(-2.0, 40.0)
	# Keep ZoneLocationRibbon visible right at full opacity so we visually verify the indoor Rock Crest header!
	if is_instance_valid(ribbon):
		if is_instance_valid(ribbon._anim_tween):
			ribbon._anim_tween.kill()
		ribbon.position = ribbon.target_pos
		ribbon.modulate.a = 1.0
		ribbon.visible = true
	# Snap HD-2D camera cleanly onto Tier 2 Quarry Chasm & settle bridge animations
	for _f in range(28):
		await get_tree().process_frame
	if is_instance_valid(gym._trial_hd2d_stage) and is_instance_valid(gym._trial_hd2d_stage.camera):
		gym._trial_hd2d_stage.camera.h_offset = 0.0
		gym._trial_hd2d_stage.camera.v_offset = 0.0
	await RenderingServer.frame_post_draw
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png("%s/32a_taro_gym_puzzle_tier.png" % OUT_DIR)
	print("[CAPTURE 32a] saved 32a_taro_gym_puzzle_tier.png (%dx%d) crest=%s sun=%s rain=%s tonic=%d->%d reset=%s" % [
		img_a.get_width(), img_a.get_height(),
		str(has_crest), str(has_sun), str(has_rain),
		tonic_before, tonic_after, str(reset_ok)
	])

	# ------------------------------------------------------------------
	# 2. Capture 32b_taro_gym_warden_dais.png (Tier 3 Warden Taro's Summit Sanctum!)
	# ------------------------------------------------------------------
	gym.activate_pressure_plate("plate_east")
	if is_instance_valid(gym.player):
		gym.player.global_position = Vector2(0.0, -152.0)
		gym.player.set_facing(Vector2.UP)
	if is_instance_valid(gym.follower):
		gym.follower.global_position = Vector2(-24.0, -148.0)
	if is_instance_valid(ribbon):
		ribbon.position = ribbon.target_pos
		ribbon.modulate.a = 1.0
		ribbon.visible = true
	for _f2 in range(30):
		await get_tree().process_frame
	if is_instance_valid(gym._trial_hd2d_stage) and is_instance_valid(gym._trial_hd2d_stage.camera):
		gym._trial_hd2d_stage.camera.h_offset = 0.0
		gym._trial_hd2d_stage.camera.v_offset = 0.0
	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png("%s/32b_taro_gym_warden_dais.png" % OUT_DIR)
	print("[CAPTURE 32b] saved 32b_taro_gym_warden_dais.png (%dx%d) solved=%s plates=%d bridge1=%s gate_open=%s" % [
		img_b.get_width(), img_b.get_height(),
		str(gym.is_puzzle_solved), gym.get_activated_plate_count(),
		str(gym.is_gym_bridge_raised("bridge_tier1")),
		str(is_instance_valid(gym.conduit_gate_col) and gym.conduit_gate_col.disabled)
	])

	gym.queue_free()
	await _tick(2)
	get_tree().quit(0)

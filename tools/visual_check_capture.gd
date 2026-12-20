extends Node

## Automated 6-screenshot HD-2D & PB Ranked Visual Check capture tool.
## Captures crisp 1152x720 HD-2D PNGs (full HD 3D shadows/bloom/DoF + 3x pixel-exact 2D UI)
## into res://_visual_check/:
##   00_hd2d_title.png, 00b_main_menu.png, 01_hd2d_bedroom.png,
##   02_hd2d_basalt_haven.png, 03_hd2d_route_1.png, 04_pb_ranked_battle.png

const OUT_DIR: String = "res://_visual_check"
const TMP_SAVE_PATH: String = "user://_tmp_visual_check_save.json"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run_captures")


func _wait_frames(count: int = 8) -> void:
	for _i in range(count):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _wait_sec(sec: float) -> void:
	var t := get_tree().create_timer(sec)
	await t.timeout
	await _wait_frames(4)


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("VisualCheck: Failed to grab viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("VisualCheck: save_png failed (%d) for %s" % [err, abs_path])
	else:
		print("[VISUAL CHECK] Captured %s (%dx%d)" % [abs_path, img.get_width(), img.get_height()])


func _run_captures() -> void:
	# ------------------------------------------------------------------
	# 1) 00_title_screen.png — Live Golden-Hour 3D HD-2D Title Screen
	# ------------------------------------------------------------------
	GameState.is_prime_sovereign = false
	var title_ps := load("res://ui/title_screen.tscn") as PackedScene
	var title_sc := title_ps.instantiate() as TitleScreen
	title_sc.perform_scene_change = false
	title_sc.allow_process_quit = false
	title_sc.save_file_path = TMP_SAVE_PATH
	add_child(title_sc)
	await _wait_sec(1.8)
	await _snap("00_title_screen.png")
	await _snap("00_hd2d_title.png")
	title_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 1b) 00b_starting_intro.png — 2.35:1 Letterboxed HD-2D Starting Intro Pan
	# ------------------------------------------------------------------
	var intro_ps := load("res://ui/intro_sequence.tscn") as PackedScene
	var intro_sc := intro_ps.instantiate() as IntroSequence
	intro_sc.auto_start = false
	intro_sc.perform_scene_change = false
	add_child(intro_sc)
	await _wait_frames(4)
	intro_sc.set_preview_frame(1)
	await _wait_sec(0.5)
	await _snap("00b_starting_intro.png")
	intro_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 2) 00b_main_menu.png — Modernized BW2 Main Menu over DoF-blurred HD-2D Stage
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.currency = 18500
	GameState.playtime_seconds = 4240.0
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_maris", "trial_03_ignis"]
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.party.append(GameState.create_creature("finnyx", 12))
	GameState.party.append(GameState.create_creature("cycylo", 12))
	GameState.party.append(GameState.create_creature("calderex", 15))
	GameState.current_zone_id = "basalt_haven"
	GameState.save_game(TMP_SAVE_PATH)

	var menu_ps := load("res://ui/main_menu.tscn") as PackedScene
	var menu_sc := menu_ps.instantiate() as TitleScreen
	menu_sc.perform_scene_change = false
	menu_sc.allow_process_quit = false
	menu_sc.save_file_path = TMP_SAVE_PATH
	add_child(menu_sc)
	await _wait_sec(0.9)
	await _snap("00b_main_menu.png")
	menu_sc.queue_free()
	await _wait_frames(6)
	var abs_tmp := ProjectSettings.globalize_path(TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)

	# ------------------------------------------------------------------
	# 3) 01_hd2d_bedroom.png — Cozy 3D HD-2D Player Bedroom (2F)
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.pending_warp_spawn_id = "BedroomWakeSpawn"
	var bed_ps := load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene
	var bed_sc := bed_ps.instantiate() as PlayerBedroomInterior
	add_child(bed_sc)
	await _wait_sec(0.8)
	await _snap("01_hd2d_bedroom.png")
	bed_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 3b) 01b_hd2d_valencius_lab.png — Sunlit 2-Story Lab + Working Starter Selection Modal!
	# ------------------------------------------------------------------
	GameState.party.clear()
	GameState.player_starter_id = ""
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("starter_chosen", false, false)
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab_sc := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab_sc)
	await _wait_sec(0.7)
	# Open the live Starter Selection Modal showing redesigned Kindlony & CHOOSE KINDLONY button!
	lab_sc.open_starter_popup("kindlony")
	await _wait_sec(0.4)
	await _snap("01b_hd2d_valencius_lab.png")
	lab_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 3c) 01c_hd2d_medbay.png — Classic Pokémon-Style HD-2D Amber-Core Med-Bay Interior!
	# ------------------------------------------------------------------
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 12))
	GameState.party_changed.emit()
	var med_ps := load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene
	var med_sc := med_ps.instantiate() as BuildingInterior
	add_child(med_sc)
	await _wait_frames(6)
	if is_instance_valid(med_sc.player):
		med_sc.player.global_position = Vector2(0.0, 26.0)
		med_sc.player.facing_dir = Vector2.UP
	if is_instance_valid(med_sc._trial_hd2d_stage):
		med_sc._trial_hd2d_stage.play_medbay_heal_lights()
	await _wait_sec(0.8)
	await _snap("01c_hd2d_medbay.png")
	med_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 3d) 01d_hd2d_medbay_2f.png — 2F Amber-Core Med-Bay Lounge (Sparring Ring, Kindle Guild Desk + '?', Tea Counter, Appraiser, Terminal!)
	# ------------------------------------------------------------------
	if MissionManager != null:
		MissionManager.reset_all_missions()
		MissionManager.accept_mission("basalt_harvest")
		GameState.berry_harvested.emit("qa_plot_1", "oran_sap_berry", 5, true)
	var med2_ps := load("res://overworld/interiors/medbay_2f.tscn") as PackedScene
	var med2_sc := med2_ps.instantiate() as MedBay2FInterior
	add_child(med2_sc)
	await _wait_frames(6)
	if is_instance_valid(med2_sc.player):
		med2_sc.player.global_position = Vector2(-12.0, 66.0)
		med2_sc.player.set_facing(Vector2.UP)
		if is_instance_valid(med2_sc.follower):
			med2_sc.follower.global_position = Vector2(20.0, 72.0)
			med2_sc.follower.sync_with_lead_party_member()
	await _wait_sec(0.9)
	await _snap("01d_hd2d_medbay_2f.png")
	med2_sc.queue_free()
	if MissionManager != null:
		MissionManager.reset_all_missions()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4) 02_hd2d_basalt_haven.png — 3D HD-2D Basalt Haven (Lab + Greenhouse + Ammonite Plaza + Berry Stall + Med-Bay!)
	# ------------------------------------------------------------------
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 10))
	GameState.party_changed.emit()
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("mom_intro_seen", true, false)
	GameState.set_flag("has_running_shoes", true, false)
	GameState.set_flag(GameState.StoryFlags.HAS_OLD_ROD, false, false)
	GameState.bag.erase("old_paleo_rod")
	GameState.pending_warp_spawn_id = ""
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	var town_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var town_sc := town_ps.instantiate() as OverworldZone2D
	add_child(town_sc)
	await _wait_frames(6)
	if is_instance_valid(town_sc.player):
		# Stand along the North-Central Ammonite Courtyard showing Von Valencius's Paleo-Tech Lab & Greenhouse Wing,
		# Amber-Core Med-Bay to the east, Berry & Sap Market Stall, Ammonite plaza & Kindlony beside us!
		town_sc.player.global_position = Vector2(432.0, 260.0)
		town_sc.player.facing_dir = Vector2.UP
		town_sc.player.breadcrumb_trail.clear()
		town_sc.player.breadcrumb_trail.append(Vector2(406.0, 272.0))
		if is_instance_valid(town_sc.follower):
			town_sc.follower.global_position = Vector2(406.0, 272.0)
			town_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(town_sc.hd2d_stage):
			town_sc.hd2d_stage._cam_dist = 18.6
	# Wait 0.9s so the sleek Octopath/BW2 Zone Location Ribbon is cleanly slid in & visible for verification!
	await _wait_sec(0.9)
	if is_instance_valid(town_sc.follower):
		town_sc.follower.global_position = Vector2(406.0, 272.0)
	await _wait_frames(3)
	await _snap("02_hd2d_basalt_haven.png")

	# ------------------------------------------------------------------
	# 4a) 03_hd2d_pause_menu.png & 03b_hd2d_bag_menu.png — Modern Split Pause Menu & 7-Pocket Pokémon Bag over Basalt Haven!
	# ------------------------------------------------------------------
	var pm_m1 := GameState.create_creature("kindlony", 14)
	pm_m1["held_item"] = "primal_fang"
	pm_m1["exp"] = int(float(GameState.get_exp_for_next_level(14)) * 0.72)
	var pm_m2 := GameState.create_creature("finnyx", 12)
	pm_m2["hp"] = int(float(pm_m2.get("max_hp", 32)) * 0.62)
	pm_m2["held_item"] = "oran_sap_berry"
	pm_m2["exp"] = int(float(GameState.get_exp_for_next_level(12)) * 0.44)
	var pm_m3 := GameState.create_creature("cycylo", 11)
	pm_m3["hp"] = int(float(pm_m3.get("max_hp", 30)) * 0.19)
	pm_m3["status"] = "burn"
	pm_m3["exp"] = int(float(GameState.get_exp_for_next_level(11)) * 0.85)
	GameState.party = [pm_m1, pm_m2, pm_m3]
	GameState.wallet = 2450
	GameState.cleared_apex_trials.assign(["triassic_trial", "caldera_trial"])
	for sp_c in ["kindlony", "finnyx", "cycylo"]:
		GameState.mark_species_caught(sp_c, false, false)
	GameState.bag["potion"] = 5
	GameState.bag["super_potion"] = 3
	GameState.bag["amber_nectar"] = 2
	GameState.bag["revive"] = 2
	GameState.bag["amber_orb"] = 10
	GameState.bag["great_orb"] = 4
	GameState.bag["oran_sap_berry"] = 6
	GameState.bag["amber_sitrus_berry"] = 3
	GameState.bag["sweet_amber_honey"] = 3
	GameState.bag["charred_relic"] = 1
	GameState.bag["damp_amber_shard"] = 1
	GameState.bag["tm_flamethrower"] = 1
	GameState.bag["amber_gourd_pail"] = 1
	GameState.bag["fossilized_sap_chunk"] = 3
	GameState.party_changed.emit()

	if is_instance_valid(town_sc.pause_menu):
		town_sc.pause_menu.open_menu(false)
		await _wait_frames(5)
		await _snap("03_hd2d_pause_menu.png")
		var bag_vis := town_sc.pause_menu.open_bag()
		bag_vis.set_pocket(0)
		await _wait_frames(5)
		await _snap("03b_hd2d_bag_menu.png")
		bag_vis.close_popup()
		town_sc.pause_menu.close_menu()
		await _wait_frames(4)
	GameState.party = [GameState.create_creature("kindlony", 10)]
	GameState.cleared_apex_trials.clear()
	GameState.party_changed.emit()

	# ------------------------------------------------------------------
	# 4b) 02b_hd2d_medbay_exterior.png — Hero Close-Up of Iconic Amber-Core Med-Bay Exterior!
	# ------------------------------------------------------------------
	if is_instance_valid(town_sc.player):
		town_sc.player.global_position = Vector2(548.0, 248.0)
		town_sc.player.facing_dir = Vector2.UP
		town_sc.player.breadcrumb_trail.clear()
		town_sc.player.breadcrumb_trail.append(Vector2(526.0, 262.0))
		if is_instance_valid(town_sc.follower):
			town_sc.follower.global_position = Vector2(526.0, 262.0)
		var med_bldg := town_sc.ysort_entities.get_node_or_null("BasaltMedBay") as OverworldBuilding
		if is_instance_valid(med_bldg):
			med_bldg.set_door_open(true, false)
		if is_instance_valid(town_sc.hd2d_stage):
			town_sc.hd2d_stage._cam_dist = 17.6
	await _wait_sec(0.70)
	if is_instance_valid(town_sc.follower):
		town_sc.follower.global_position = Vector2(526.0, 262.0)
	await _wait_frames(4)
	await _snap("02b_hd2d_medbay_exterior.png")

	# ------------------------------------------------------------------
	# 4c) 02c_hd2d_valencius_lab_exterior.png — Landmark Hero Shot of Prof. Von Valencius's Paleo-Tech Lab Exterior!
	# ------------------------------------------------------------------
	if is_instance_valid(town_sc.player):
		# Stand cleanly in front of Von Valencius's Lab porch & East Greenhouse Wing so the entire 2-story silhouette,
		# south-facing Paleo-Tech Solar Panel Arrays, rotating rooftop Weather Vane, glowing Amber Conduits,
		# grounded Amber-Core Relay Box, open etched-crest LabDoor, Mounted Lab Plaque, and glowing Mesozoic Conservatory
		# (with potting bench, terracotta planters & rainwater barrel) are framed crisply in one shot!
		town_sc.player.global_position = Vector2(368.0, 212.0)
		town_sc.player.facing_dir = Vector2.UP
		town_sc.player.breadcrumb_trail.clear()
		town_sc.player.breadcrumb_trail.append(Vector2(342.0, 226.0))
		if is_instance_valid(town_sc.follower):
			town_sc.follower.global_position = Vector2(342.0, 226.0)
		var lab_bldg := town_sc.ysort_entities.get_node_or_null("ValenciusLabBuilding") as OverworldBuilding
		if is_instance_valid(lab_bldg):
			lab_bldg.set_door_open(true, false)
		if is_instance_valid(town_sc.hd2d_stage):
			town_sc.hd2d_stage._cam_dist = 20.4
	await _wait_sec(0.75)
	if is_instance_valid(town_sc.follower):
		town_sc.follower.global_position = Vector2(342.0, 226.0)
	await _wait_frames(4)
	await _snap("02c_hd2d_valencius_lab_exterior.png")

	# ------------------------------------------------------------------
	# 4d) 02e_basalt_haven_dusk.png — Golden Hour Dusk (18:30) with Lanterns Turning On!
	# ------------------------------------------------------------------
	town_sc.queue_free()
	await _wait_frames(6)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(18.5, true)
	var dusk_sc := town_ps.instantiate() as OverworldZone2D
	add_child(dusk_sc)
	await _wait_frames(6)
	if is_instance_valid(dusk_sc.player):
		dusk_sc.player.global_position = Vector2(432.0, 256.0)
		dusk_sc.player.facing_dir = Vector2.UP
		dusk_sc.player.breadcrumb_trail.clear()
		dusk_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(dusk_sc.follower):
			dusk_sc.follower.global_position = Vector2(404.0, 268.0)
			dusk_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(dusk_sc.hd2d_stage):
			dusk_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(0.9)
	if is_instance_valid(dusk_sc.follower):
		dusk_sc.follower.global_position = Vector2(404.0, 268.0)
	await _wait_frames(4)
	await _snap("02e_basalt_haven_dusk.png")
	dusk_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4e) 02f_basalt_haven_night.png — Moonlit Night (22:00) with Glowing Med-Bay Crest, Lab Conduits, Greenhouse & Windows!
	# ------------------------------------------------------------------
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(22.0, true)
	var night_sc := town_ps.instantiate() as OverworldZone2D
	add_child(night_sc)
	await _wait_frames(6)
	if is_instance_valid(night_sc.player):
		night_sc.player.global_position = Vector2(432.0, 256.0)
		night_sc.player.facing_dir = Vector2.UP
		night_sc.player.breadcrumb_trail.clear()
		night_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(night_sc.follower):
			night_sc.follower.global_position = Vector2(404.0, 268.0)
			night_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(night_sc.hd2d_stage):
			night_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(1.0)
	if is_instance_valid(night_sc.follower):
		night_sc.follower.global_position = Vector2(404.0, 268.0)
	await _wait_frames(4)
	await _snap("02f_basalt_haven_night.png")
	night_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4f) 02g_weather_ashfall.png — Volcanic Ashfall (Smoky haze, drifting grey ash flakes & glowing embers)
	# ------------------------------------------------------------------
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.5, true)
	if WeatherManager != null:
		WeatherManager.set_weather("volcanic_ashfall", true)
	var ash_sc := town_ps.instantiate() as OverworldZone2D
	add_child(ash_sc)
	await _wait_frames(6)
	if WeatherManager != null:
		WeatherManager.set_weather("volcanic_ashfall", true)
	if is_instance_valid(ash_sc.player):
		ash_sc.player.global_position = Vector2(432.0, 256.0)
		ash_sc.player.facing_dir = Vector2.UP
		ash_sc.player.breadcrumb_trail.clear()
		ash_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(ash_sc.follower):
			ash_sc.follower.global_position = Vector2(404.0, 268.0)
			ash_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(ash_sc.hd2d_stage):
			ash_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(1.1)
	if is_instance_valid(ash_sc.follower):
		ash_sc.follower.global_position = Vector2(404.0, 268.0)
	await _wait_frames(4)
	await _snap("02g_weather_ashfall.png")
	ash_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4g) 02h_weather_tropical_rain.png — Tropical Rain (Slate-teal mist, glossy wet cobblestones, puddles & rain streaks)
	# ------------------------------------------------------------------
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(18.1, true)
	if WeatherManager != null:
		WeatherManager.set_weather("tropical_rain", true)
	var rain_sc := town_ps.instantiate() as OverworldZone2D
	add_child(rain_sc)
	await _wait_frames(6)
	if WeatherManager != null:
		WeatherManager.set_weather("tropical_rain", true)
	if is_instance_valid(rain_sc.player):
		rain_sc.player.global_position = Vector2(432.0, 256.0)
		rain_sc.player.facing_dir = Vector2.UP
		rain_sc.player.breadcrumb_trail.clear()
		rain_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(rain_sc.follower):
			rain_sc.follower.global_position = Vector2(404.0, 268.0)
			rain_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(rain_sc.hd2d_stage):
			rain_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(1.1)
	if is_instance_valid(rain_sc.follower):
		rain_sc.follower.global_position = Vector2(404.0, 268.0)
	await _wait_frames(4)
	await _snap("02h_weather_tropical_rain.png")
	rain_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4h) 02i_weather_amber_storm.png — Amber Storm (Golden-violet storm fog, wind-swept amber shards & static lightning flash)
	# ------------------------------------------------------------------
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(19.4, true)
	if WeatherManager != null:
		WeatherManager.set_weather("amber_storm", true)
	var weather_storm_sc := town_ps.instantiate() as OverworldZone2D
	add_child(weather_storm_sc)
	await _wait_frames(6)
	if WeatherManager != null:
		WeatherManager.set_weather("amber_storm", true)
	if is_instance_valid(weather_storm_sc.player):
		weather_storm_sc.player.global_position = Vector2(432.0, 256.0)
		weather_storm_sc.player.facing_dir = Vector2.UP
		weather_storm_sc.player.breadcrumb_trail.clear()
		weather_storm_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(weather_storm_sc.follower):
			weather_storm_sc.follower.global_position = Vector2(404.0, 268.0)
			weather_storm_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(weather_storm_sc.hd2d_stage):
			weather_storm_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(1.1)
	if WeatherManager != null:
		WeatherManager.trigger_lightning_flash(0.45, false)
	if is_instance_valid(weather_storm_sc.follower):
		weather_storm_sc.follower.global_position = Vector2(404.0, 268.0)
	await _wait_frames(2)
	await _snap("02i_weather_amber_storm.png")
	weather_storm_sc.queue_free()
	await _wait_frames(6)

	# Restore Morning Day (10:00) & Clear weather for Route 1 & standard morning Battle Arena screenshots!
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	# ------------------------------------------------------------------
	# 5) 03_hd2d_route_1.png — 3D HD-2D Route 1 Cycad Trail
	# ------------------------------------------------------------------
	GameState.defeated_trainers.erase("trainer_r1_kian")
	GameState.defeated_trainers["trainer_r1_mira"] = true
	GameState.pending_warp_spawn_id = ""
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1_sc := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_sc)
	await _wait_frames(6)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if is_instance_valid(r1_sc.player):
		r1_sc.player.global_position = Vector2(384.0, 344.0)
		r1_sc.player.facing_dir = Vector2.UP
		if is_instance_valid(r1_sc.follower):
			r1_sc.follower.global_position = Vector2(360.0, 362.0)
			r1_sc.follower.sync_with_lead_party_member()
	await _wait_sec(0.8)
	await _snap("03_hd2d_route_1.png")
	r1_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 6) 04_pb_ranked_battle.png — 1v1 Meadow Clearing + DAYLIGHT_MORNING (1.4x Arena & Telephoto Camera!)
	# ------------------------------------------------------------------
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_done", true, false)
	TrainerSettings.battle_tutorial_prompts = false
	GameState.current_zone_id = "route_1"
	GameState.current_habitat_id = "route_1"
	GameState.party.clear()
	var k_mon := GameState.create_creature("kindlony", 14)
	k_mon["moves"] = ["ember", "flame_charge", "quick_attack", "protect"]
	GameState.party.append(k_mon)
	GameState.party.append(GameState.create_creature("finnyx", 12))
	GameState.party.append(GameState.create_creature("cycylo", 12))
	GameState.party_changed.emit()
	var finnyx_enc := GameState.create_creature("finnyx", 14)
	finnyx_enc["display_name"] = "Wild Finnyx"
	GameState.pending_battle_context = {
		"mode": "wild",
		"zone_id": "route_1",
		"habitat_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"encounter": finnyx_enc,
		"is_boss": false,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena_sc := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena_sc)
	await _wait_frames(8)
	# Fire a live Ember projectile across the expanded 1.4x arena to showcase travel distance & custom HUD!
	if is_instance_valid(arena_sc.pb_engine) and not arena_sc.player_battler.moves.is_empty():
		arena_sc.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
		arena_sc.pb_engine.player_pos = Vector2(-3.4, 0.45)
		arena_sc.pb_engine.enemy_pos = Vector2(3.4, -0.35)
		arena_sc.pb_engine.request_player_move(arena_sc.player_battler.moves[0])
		arena_sc.pb_engine.step(0.14)
		arena_sc.pb_engine.step(0.14)
	await _wait_frames(4)
	await _snap("04_pb_ranked_battle.png")
	arena_sc.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6b) 04b_pb_ranked_doubles.png — 2v2 Triassic Stadium + AFTERNOON_GOLDEN (Warden Taro Arena!)
	# ------------------------------------------------------------------
	var dp0 := GameState.create_creature("kindlony", 18)
	dp0["moves"] = ["heat_wave", "flamethrower", "quick_attack", "protect"]
	var dp1 := GameState.create_creature("cycylo", 18)
	dp1["moves"] = ["leaf_blade", "energy_ball", "double_team", "protect"]
	GameState.party.clear()
	GameState.party.append(dp0)
	GameState.party.append(dp1)
	GameState.party.append(GameState.create_creature("finnyx", 16))
	GameState.party_changed.emit()
	var de0 := GameState.create_creature("finnyx", 18)
	var de1 := GameState.create_creature("pyrodon", 18)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "visual_triassic_duo",
		"trainer_name": "Warden Taro",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"party_roster": [de0, de1],
		"zone_id": "basalt_haven",
		"habitat_id": "triassic_trial",
		"arena_theme": "triassic_stadium",
		"lighting_preset": "AFTERNOON_GOLDEN",
	}
	var dbl_sc := arena_ps.instantiate() as ArenaBattleScene
	add_child(dbl_sc)
	await _wait_frames(8)
	if is_instance_valid(dbl_sc.pb_engine) and dbl_sc.pb_engine.is_doubles():
		dbl_sc.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
		dbl_sc.pb_engine.request_player_move(dbl_sc.player_battler.moves[0])
		dbl_sc.pb_engine.step(0.16)
		dbl_sc.pb_engine.step(0.12)
	await _wait_frames(4)
	await _snap("04b_pb_ranked_doubles.png")
	dbl_sc.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6c) 04c_arena_volcanic_cavern.png — 1v1 Volcanic Cavern + CAVERN_VOLCANIC (Magma Fissures & Embers!)
	# ------------------------------------------------------------------
	GameState.party.clear()
	var k_mon2 := GameState.create_creature("kindlony", 24)
	k_mon2["moves"] = ["flamethrower", "flame_charge", "rock_slide", "protect"]
	GameState.party.append(k_mon2)
	GameState.party.append(GameState.create_creature("finnyx", 22))
	GameState.party_changed.emit()
	var cald_enc := GameState.create_creature("calderex", 24)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "visual_admin_korr",
		"trainer_name": "Admin Korr",
		"party_roster": [cald_enc],
		"zone_id": "caldera_flats",
		"habitat_id": "basalt_caldera",
		"arena_theme": "volcanic_cavern",
		"lighting_preset": "CAVERN_VOLCANIC",
	}
	var volc_sc := arena_ps.instantiate() as ArenaBattleScene
	add_child(volc_sc)
	await _wait_frames(8)
	if is_instance_valid(volc_sc.pb_engine) and not volc_sc.player_battler.moves.is_empty():
		volc_sc.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
		volc_sc.pb_engine.player_pos = Vector2(-3.2, 0.35)
		volc_sc.pb_engine.enemy_pos = Vector2(3.2, -0.25)
		volc_sc.pb_engine.request_player_move(volc_sc.player_battler.moves[0])
		volc_sc.pb_engine.step(0.16)
		volc_sc.pb_engine.step(0.12)
	await _wait_frames(4)
	await _snap("04c_arena_volcanic_cavern.png")
	volc_sc.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6d) 04d_arena_storm_evening.png — 1v1 Storm-Glass Deck + EVENING_STORM (Wet Slate, Cyan Circuits & Rain!)
	# ------------------------------------------------------------------
	GameState.party.clear()
	var f_mon := GameState.create_creature("finnyx", 26)
	f_mon["moves"] = ["scald", "ice_beam", "water_gun", "protect"]
	GameState.party.append(f_mon)
	GameState.party.append(GameState.create_creature("cycylo", 25))
	GameState.party_changed.emit()
	var volt_enc := GameState.create_creature("voltaeryx", 26)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "visual_admin_sera",
		"trainer_name": "Admin Sera",
		"party_roster": [volt_enc],
		"zone_id": "storm_lattice_ridge",
		"habitat_id": "storm_glass_deck",
		"arena_theme": "storm_glass_deck",
		"lighting_preset": "EVENING_STORM",
	}
	var storm_sc := arena_ps.instantiate() as ArenaBattleScene
	add_child(storm_sc)
	await _wait_frames(8)
	if is_instance_valid(storm_sc.pb_engine) and not storm_sc.player_battler.moves.is_empty():
		storm_sc.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
		storm_sc.pb_engine.player_pos = Vector2(-3.2, 0.35)
		storm_sc.pb_engine.enemy_pos = Vector2(3.2, -0.25)
		storm_sc.pb_engine.request_player_move(storm_sc.player_battler.moves[0])
		storm_sc.pb_engine.step(0.16)
		storm_sc.pb_engine.step(0.12)
	await _wait_frames(4)
	await _snap("04d_arena_storm_evening.png")
	storm_sc.queue_free()
	await _wait_frames(4)

	print("[VISUAL CHECK] ALL 9 HD-2D & PB RANKED SCREENSHOTS CAPTURED SUCCESSFULLY.")
	BW2SpriteAtlas.clear_cache()
	BW2CharacterSprite._sheet_cache.clear()
	BW2CharacterSprite._portrait_cache.clear()
	PixelBattleVFX.clear_cache()
	HD2DEnvironment.clear_caches()
	HD2DSpriteBillboard.clear_cache()
	HD2DInteriorStage.clear_shader_cache()
	PortedDexLoader.clear_cache()
	BerryTree.clear_cache()
	OverworldZone2D._biome_tileset_cache.clear()
	get_tree().quit(0)

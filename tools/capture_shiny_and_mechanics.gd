extends Node

## GPU Visual Verification Capture: Full Living Ecosystem & Shiny-Hunting Suite on Route 1
## Saves: _visual_check/07_hd2d_overworld_shiny_and_mechanics.png
## Displays:
##  - Roaming tall-grass Pokémon (Eevee + northern wild native)
##  - Sparkling Let's Go!-style Shiny ArchaeoPlume (4-point golden stars + halo)
##  - Towering 1.35x Alpha / Apex Velorix with pulsing crimson-amber aura glow
##  - Vigorous Gen 5 BW2 Shaking Grass patch + floating obsidian-and-gold Paleodex Radar pill
##  - Active top-right Catch Combo (x24 Eevee • 3x✦) + Amber Lure (142 STEPS) HUD pills!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/07_hd2d_overworld_shiny_and_mechanics.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1280, 720)
	await _wait_frames(3)

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.8, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	GameState.trainer_name = "Aurora"
	GameState.party = [GameState.create_starter_instance("kindlony", 10)]
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	# Activate Catch Combo x24 Eevee + Amber Lure 142 steps for clean HUD display!
	GameState.catch_combo_species = "eevee"
	GameState.catch_combo_count = 24
	GameState.active_lure_steps = 142
	GameState.active_lure_item = "amber_lure"
	GameState.active_repel_steps = 0

	var ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var zone := ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(8)

	# Hide only the auto-fade location banner & bottom hint so Radar + Combo/Lure pills shine cleanly!
	if is_instance_valid(zone._banner_panel):
		zone._banner_panel.visible = false
	if is_instance_valid(zone._hint_bar):
		zone._hint_bar.visible = false

	var west_hz := zone.ysort_entities.get_node_or_null("Route1WestDetourGrass") as HabitatEncounterZone
	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(268.0, 344.0)
		zone.player.set_facing(Vector2.LEFT)
		zone.player.set_sneak_override(true)
		zone.player.set_movement_locked(true)
	if is_instance_valid(zone.follower):
		zone.follower.global_position = Vector2(290.0, 350.0)
		zone.follower.sync_with_lead_party_member()

	var spawner := zone.wild_spawner
	var sg_node: ShakingGrassNode = null
	if spawner != null and west_hz != null:
		for old_c in spawner.get_active_wild_creatures():
			if is_instance_valid(old_c) and old_c.position.x < 320.0 and old_c.position.y > 240.0:
				old_c.queue_free()
		await _wait_frames(2)

		# 1. Sparkling Let's Go! Shiny ArchaeoPlume (left tall grass)
		var sh_mon := spawner.force_spawn_wild_creature(west_hz, "archaoplume", 6, true, Vector2(188.0, 342.0), false)
		if sh_mon != null:
			sh_mon.facing_dir = Vector2.RIGHT
		# 2. Towering 1.35x Alpha / Apex Velorix with pulsing crimson-amber aura! (upper-center grass)
		var alpha_mon := spawner.force_spawn_wild_creature(west_hz, "velorix", 6, false, Vector2(228.0, 304.0), true)
		if alpha_mon != null:
			alpha_mon.facing_dir = Vector2.LEFT
		# 3. Roaming Canon Eevee nearby (lower-left grass)
		var w1 := spawner.force_spawn_wild_creature(west_hz, "eevee", 5, false, Vector2(184.0, 394.0), false)
		if w1 != null:
			w1.facing_dir = Vector2.RIGHT
		# 4. Gen 5 BW2 Shaking Grass phenomenon (lower-center grass) + floating Paleodex Radar pill!
		sg_node = spawner.force_spawn_shaking_grass(west_hz, Vector2(232.0, 400.0))
		if sg_node != null:
			sg_node.preview_encounter = HabitatEncounterTables.roll_shaking_grass_encounter("cycad_trail", false)
			sg_node.preview_encounter["species_id"] = "audino"
			sg_node.preview_encounter["has_hidden_ability"] = true
			sg_node.preview_encounter["rare_egg_move"] = "ice_beam"
			CatchComboManager.apply_guaranteed_ivs(sg_node.preview_encounter, 3)

	zone._refresh_ecosystem_hud_pills()
	if is_instance_valid(zone.hd2d_stage):
		zone.hd2d_stage._snap_camera_to_player()

	# Let real HD-2D gameplay camera settle, particles bloom, and Paleodex Radar lock directly above Shaking Grass!
	for _f in range(44):
		if is_instance_valid(sg_node):
			zone.force_radar_preview_target(sg_node)
		await _wait_frames(1)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	zone.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)

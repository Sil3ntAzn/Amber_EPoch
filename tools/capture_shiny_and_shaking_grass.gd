extends Node

## GPU Visual Verification Capture: Route 1 Visible Tall-Grass Spawns, Let's Go! Shiny Aura & Shaking Grass
## Saves: _visual_check/07_hd2d_overworld_shiny_and_shaking_grass.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/07_hd2d_overworld_shiny_and_shaking_grass.png"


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
	GameState.party = [GameState.create_starter_instance("kindlony", 6)]
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)

	var ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var zone := ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(8)

	# Place Aurora & Kindlony standing in the clear sunlit grass edge right beside Route1WestDetourGrass!
	var west_hz := zone.ysort_entities.get_node_or_null("Route1WestDetourGrass") as HabitatEncounterZone
	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(276.0, 326.0)
		zone.player.set_facing(Vector2.LEFT)
		zone.player.set_movement_locked(true)
	if is_instance_valid(zone.follower):
		zone.follower.global_position = Vector2(298.0, 330.0)
		zone.follower.sync_with_lead_party_member()

	# Stage clean foreground showcase inside the west tall-grass patch:
	var spawner := zone.wild_spawner
	if spawner != null and west_hz != null:
		for old_c in spawner.get_active_wild_creatures():
			if is_instance_valid(old_c) and old_c.position.x < 300.0 and old_c.position.y > 260.0:
				old_c.queue_free()
		await _wait_frames(2)
		# 1. Sparkling Let's Go! Shiny ArchaeoPlume (with golden 4-point star GPUParticles3D & warm halo!)
		var sh_mon := spawner.force_spawn_wild_creature(west_hz, "archaoplume", 6, true, Vector2(202.0, 350.0))
		if sh_mon != null:
			sh_mon.facing_dir = Vector2.RIGHT
		# 2. Roaming tall-grass Pokémon visible right inside the same foreground patch (Canon Eevee w/ '!' + Mesozoic Microrapt!)
		var w1 := spawner.force_spawn_wild_creature(west_hz, "eevee", 5, false, Vector2(236.0, 314.0))
		if w1 != null:
			w1.facing_dir = Vector2.RIGHT
			w1.is_alerted = true
		var w2 := spawner.force_spawn_wild_creature(west_hz, "microrapt", 5, false, Vector2(174.0, 388.0))
		if w2 != null:
			w2.facing_dir = Vector2.RIGHT
		# 3. Gen 5 BW2 Shaking Grass phenomenon tile vigorously rustling with flying pixel grass blades!
		spawner.force_spawn_shaking_grass(west_hz, Vector2(228.0, 396.0))

	# Hide HUD overlay so the HD-2D meadow shot is unobstructed
	for ch in zone.get_children():
		if ch is CanvasLayer and ch.name.contains("HUD"):
			ch.visible = false

	# Let GPUParticles3D emit golden stars & flying grass blades while holding our crisp diorama camera angle
	var focus := Vector3(212.0 / 16.0, 0.65, 360.0 / 16.0)
	for _f in range(44):
		if is_instance_valid(zone.hd2d_stage) and is_instance_valid(zone.hd2d_stage.camera):
			zone.hd2d_stage.camera.fov = 32.0
			zone.hd2d_stage.camera.global_position = focus + Vector3(0.6, 6.8, 10.4)
			zone.hd2d_stage.camera.look_at(focus, Vector3.UP)
		await _wait_frames(1)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	zone.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)

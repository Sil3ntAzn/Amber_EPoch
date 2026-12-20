extends Node

## Visual Verification Capture: 10d_day_night_weather_atmosphere.png
## Captures Basalt Haven at dramatic Warm Amber Dusk (18:50) with lit lanterns/windows,
## TimeWeatherAtmosphere active, and gentle Tropical Rain + ground splashes & atmospheric fog!

const OUT_10D: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/10d_day_night_weather_atmosphere.png"


func _ready() -> void:
	call_deferred("_run_capture")


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	if GameState != null:
		GameState.story_flags["starter_chosen"] = true
		GameState.story_flags["intro_completed"] = true
		GameState.party = [GameState.create_creature("kindlony", 14)]
		GameState.party_changed.emit()
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(19.2, true) # Golden-Amber Dusk -> Lanterns & Windows glowing!
	if WeatherManager != null:
		WeatherManager.set_weather("tropical_rain", true)

	var zone := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(zone)
	await _tick(14)

	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(368.0, 296.0)
		zone.player.set_facing(Vector2.DOWN)
	var stg: HD2DOverworldStage = zone.get_node_or_null("HD2DOverworldStage") as HD2DOverworldStage
	if is_instance_valid(stg) and is_instance_valid(stg.time_weather_atmosphere):
		stg.time_weather_atmosphere.set_time_phase("dusk")
		stg.time_weather_atmosphere.set_weather_preset("tropical_rain")
		stg._sync_all_actors(0.016)
		stg._snap_camera_to_player()

	# Let rain droplets & dusk lantern glow settle cleanly across 20 frames
	await _tick(24)

	var snap: Dictionary = stg.time_weather_atmosphere.get_atmosphere_snapshot() if (is_instance_valid(stg) and is_instance_valid(stg.time_weather_atmosphere)) else {}
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_10D)
		print("SAVED_10D: %s (%dx%d) snap=%s" % [OUT_10D, img.get_width(), img.get_height(), str(snap)])
	zone.queue_free()
	get_tree().quit(0)

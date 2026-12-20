extends Node

## GPU Visual Verification Capture: Professor's Lab & Battle Dojo Micro-Polish
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/19a_lab_polished.png  (1152x720)
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/19b_dojo_polished.png (1152x720)

const OUT_19A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/19a_lab_polished.png"
const OUT_19B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/19b_dojo_polished.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.6, true)

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("lab_intro_seen", true, false)
	GameState.party = []

	# ==========================================================================
	# 19a: Professor Von Valencius's Lab (Unobstructed left researcher + softened stone tile dais!)
	# ==========================================================================
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab)
	await _wait_frames(10)

	var lab_ribbon := lab.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(lab_ribbon):
		lab_ribbon.visible = false
	if is_instance_valid(lab.player):
		lab.player.global_position = Vector2(0.0, 54.0)
		lab.player.set_facing(Vector2.UP)
		lab.player.set_movement_locked(true)

	await _wait_frames(55)
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png(OUT_19A)
	print("[CAPTURE 19a] Saved %s (%dx%d)" % [OUT_19A, img_a.get_width(), img_a.get_height()])

	lab.queue_free()
	await _wait_frames(6)

	# ==========================================================================
	# 19b: Battle Dojo (Distinct sparring students, softened wood planks, right-wall rack/barrel/scroll!)
	# ==========================================================================
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 10),
	]
	var dojo_ps := load("res://overworld/interiors/battle_dojo_interior.tscn") as PackedScene
	var dojo := dojo_ps.instantiate() as BattleDojoInterior
	add_child(dojo)
	await _wait_frames(10)

	var dojo_ribbon := dojo.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(dojo_ribbon):
		dojo_ribbon.visible = false
	if is_instance_valid(dojo.player):
		dojo.player.global_position = Vector2(0.0, 26.0)
		dojo.player.set_facing(Vector2.UP)
		dojo.player.set_movement_locked(true)
	if is_instance_valid(dojo.follower):
		dojo.follower.sync_with_lead_party_member()
		dojo.follower.set_physics_process(false)
		dojo.follower.global_position = Vector2(-24.0, 32.0)

	await _wait_frames(55)
	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png(OUT_19B)
	print("[CAPTURE 19b] Saved %s (%dx%d)" % [OUT_19B, img_b.get_width(), img_b.get_height()])

	dojo.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)

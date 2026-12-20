extends Node

## Visual Verification Capture for Carved-Basalt & Bronze Overworld Dialogue + Combo Pill Polish:
##  - 31f_overworld_dialogue_polish.png (Route 1 Rival Vex dialogue: hidden control strip, carved-basalt
##    double-bordered DialogueBox + speaker portrait frame + corner rivets + pulsing [E] ▼ caret +
##    carved-basalt COMBO x3 TRILOBUG pill, plus verified control strip restore after dialogue closes!)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/31f_overworld_dialogue_polish.png"


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await _tick(3)
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")

	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, false, false)
	GameState.defeated_trainers.erase("rival_vex_route1_exit")
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.party = [GameState.create_creature("kindlony", 8)]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true, false)

	CatchComboManager.reset_combo()
	CatchComboManager.on_species_caught("trilobug")
	CatchComboManager.on_species_caught("trilobug")
	CatchComboManager.on_species_caught("trilobug")

	GameState.pending_warp_spawn_id = "Route1Spawn"
	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1)
	await _tick(8)

	var hint_bar := r1.find_child("ControlHintRibbon", true, false) as Control
	var bar_vis_before := is_instance_valid(hint_bar) and hint_bar.visible

	r1.player.global_position = Vector2(384.0, 166.0)
	r1.player.set_facing(Vector2.UP)
	if is_instance_valid(r1.follower):
		r1.follower.global_position = Vector2(362.0, 180.0)
	r1._refresh_ecosystem_hud_pills()
	EpochMedalManager.dismiss_active_toast()

	var vex_node := r1.ysort_entities.get_node_or_null("Route1RivalVexEncounter") as Route1RivalVexEncounter
	if vex_node != null:
		vex_node.trigger_encounter(r1.player)
		vex_node._finish_line_instantly()
	await _tick(10)
	EpochMedalManager.dismiss_active_toast()
	await _tick(2)
	await RenderingServer.frame_post_draw

	var bar_vis_during := is_instance_valid(hint_bar) and hint_bar.visible
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)

	# Close dialogue and verify bottom control strip restores cleanly!
	if vex_node != null:
		vex_node._close_dialogue_ui(true)
	await _tick(4)
	var bar_vis_after := is_instance_valid(hint_bar) and hint_bar.visible
	print("[CAPTURE 31f] saved %s (%dx%d) hint_before=%s hint_during_dialogue=%s hint_after_close=%s" % [
		OUT_PATH, img.get_width(), img.get_height(),
		str(bar_vis_before), str(bar_vis_during), str(bar_vis_after)
	])
	r1.queue_free()
	await _tick(2)
	get_tree().quit(0)

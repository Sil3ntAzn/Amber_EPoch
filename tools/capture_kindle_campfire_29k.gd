extends Node

## Visual verification capture for HD-2D Kindle Campfire Overhaul (29k).
## Captures:
##   1. 29k_kindle_campfire_overhaul.png — Dusk HD-2D campsite with real flickering PointLight2D
##      firelight & tent lantern, 3 GPUParticles2D emitters, 4 active party creatures (1 napping
##      with Zzz, 1 chasing arcing Amber Toy, 1 petted w/ hearts), foreground ferns, synced
##      Loyalty header, sleek top-right APEX RADAR pill, and active Paleo-Stew buff badge.
##   2. 29k_kindle_campfire_stew_stir.png — Interactive Paleo-Stew cauldron stirring heat-zone bar.

const OUT_MAIN := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29k_kindle_campfire_overhaul.png"
const OUT_STIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29k_kindle_campfire_stew_stir.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _run_capture() -> void:
	var k := GameState.create_creature("kindlony", 18)
	k["friendship"] = 240
	var f := GameState.create_creature("finnyx", 16)
	f["friendship"] = 148
	var c := GameState.create_creature("cycylo", 17)
	c["friendship"] = 212
	var a := GameState.create_creature("amberglow", 15)
	a["friendship"] = 122
	GameState.party = [k, f, c, a]
	GameState.bag["cinder_pecha_berry"] = 3
	GameState.bag["oran_sap_berry"] = 3
	GameState.apply_stew_buff("rare_fossil_luck", "Caldera Hearty Stew", 900.0, 1.35, "FOSSIL LUCK +35%", false)

	var camp_scene := load("res://ui/kindle_campfire.tscn") as PackedScene
	var camp := camp_scene.instantiate() as KindleCampfire
	add_child(camp)
	await _wait_frames(8)

	# Rich cozy Dusk lighting + sleek Pyrodon APEX RADAR pill (zero tree obstruction!)
	camp.set_time_of_day_override("dusk")
	camp.set_showcase_apex_card({ "species_id": "pyrodon", "level": 29 })
	camp._refresh_buff_pill()

	# Showcase autonomous creature AI states: Finnyx napping w/ Zzz, Kindlony petted w/ hearts, Cycylo chasing Amber Toy!
	if camp._party_actors.size() >= 4:
		camp._party_actors[1].force_nap()
		camp.pet_creature(0, false)
		camp.toss_toy(2, false)

	# Let particles, fireflies, Zzz, arcing Amber Toy & hearts animate into frame!
	await get_tree().create_timer(0.32).timeout
	await _wait_frames(6)

	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_MAIN)
	print("[29k Capture] Saved: ", OUT_MAIN, " size=", img1.get_size(), " header='", camp._party_info_lbl.text, "'")

	# Capture Interactive Paleo-Stew Cauldron Stirring Rhythm Bar!
	camp.open_stew_cooking_loop()
	await _wait_frames(3)
	camp.start_stew_stirring()
	camp._stir_cursor = 0.52
	camp.tap_stew_stir(true)
	await _wait_frames(6)

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_STIR)
	print("[29k Capture] Saved: ", OUT_STIR, " size=", img2.get_size())

	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

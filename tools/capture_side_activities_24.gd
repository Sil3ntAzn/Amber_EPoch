extends Node

## Visual Verification Capture Tool for the Seven Classic Pokémon Side Activities.
## Captures two crisp HD-2D screenshots in _visual_check/:
##   - 24a_fossil_dig_minigame.png (13x10 Sinnoh-style stratified wall mid-dig with exposed fossil & tools)
##   - 24b_camp_and_apex_showcase.png (Camp & Bonding twilight campfire with party + Apex wild showcase inset)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# ------------------------------------------------------------------
	# 1. Capture 24a_fossil_dig_minigame.png
	# ------------------------------------------------------------------
	var dig_ui := (load("res://ui/fossil_dig.tscn") as PackedScene).instantiate() as FossilDigMiniGame
	dig_ui.generate_wall("amber_spine_pass", 9021)
	add_child(dig_ui)
	await get_tree().process_frame

	# Carve around the first treasure cleanly to expose an Ancient Fossil + partial 2nd treasure!
	if not dig_ui.hidden_treasures.is_empty():
		var t0: Dictionary = dig_ui.hidden_treasures[0]
		var r0: Rect2i = t0["rect"] as Rect2i
		dig_ui.select_tool(FossilDigMiniGame.Tool.SLEDGEHAMMER)
		dig_ui.strike_cell(r0.position.x + 1, r0.position.y + 1)
		dig_ui.select_tool(FossilDigMiniGame.Tool.CHISEL)
		for cy in range(r0.position.y, r0.end.y):
			for cx in range(r0.position.x, r0.end.x):
				for _k in range(4):
					if int((dig_ui.grid_layers[cy] as Array)[cx]) > 0:
						dig_ui.strike_cell(cx, cy)
	if dig_ui.hidden_treasures.size() >= 2:
		var t1: Dictionary = dig_ui.hidden_treasures[1]
		var r1: Rect2i = t1["rect"] as Rect2i
		dig_ui.select_tool(FossilDigMiniGame.Tool.CHISEL)
		for _k in range(3):
			dig_ui.strike_cell(r1.position.x, r1.position.y)
		if r1.size.x > 1:
			for _k in range(2):
				dig_ui.strike_cell(r1.position.x + 1, r1.position.y)

	await get_tree().process_frame
	await get_tree().process_frame
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png("%s/24a_fossil_dig_minigame.png" % OUT_DIR)
	print("[CAPTURE] Saved 24a_fossil_dig_minigame.png (%dx%d)" % [img_a.get_width(), img_a.get_height()])
	dig_ui.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# 2. Capture 24b_camp_and_apex_showcase.png
	# ------------------------------------------------------------------
	var k_mon := GameState.create_creature("kindlony", 18)
	k_mon["friendship"] = 228
	var f_mon := GameState.create_creature("finnyx", 18)
	f_mon["friendship"] = 185
	var c_mon := GameState.create_creature("cycylo", 18)
	c_mon["friendship"] = 212
	var a_mon := GameState.create_creature("amberglow", 21)
	a_mon["friendship"] = 160
	GameState.party = [k_mon, f_mon, c_mon, a_mon]

	var camp := (load("res://ui/camp_bonding_ui.tscn") as PackedScene).instantiate() as CampBondingUI
	add_child(camp)
	await get_tree().process_frame
	var apex_card := ApexSpawnManager.create_apex_wild_encounter("caldera_flats", 24, "pyrodon")
	camp.set_showcase_apex_card(apex_card)
	camp.pet_creature(0, false)
	camp.toss_toy(2, false)
	camp._stew_steam_t = 2.0
	for _f in range(6):
		await get_tree().process_frame
	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png("%s/24b_camp_and_apex_showcase.png" % OUT_DIR)
	print("[CAPTURE] Saved 24b_camp_and_apex_showcase.png (%dx%d)" % [img_b.get_width(), img_b.get_height()])
	camp.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)

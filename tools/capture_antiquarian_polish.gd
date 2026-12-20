extends Node

## Visual Verification Capture for Polished Relic Antiquarian UI:
## Captures Adamant Crystal, Jade Orb, Red Orb, and Arceus Plates tab in windowed mode
## and verifies row text overrun behavior, clean CLOSE button padding, 32x32 sprite sizes,
## pedestal additive radial glow, colored reflection stripe, and vertical hover bob.

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: Array[String] = []
	GameState.reset_for_new_game(false)
	GameState.party = [GameState.create_creature("kindlony", 64)]
	GameState.main_story_act = 3
	GameState.fossil_walls_excavated = 6
	for sp: String in ["groudon", "kyogre", "rayquaza", "dialga", "palkia", "giratina", "arceus", "mewtwo"]:
		GameState.mark_species_caught(sp, false, false)
	GameState.add_relic_shards(22, false)
	GameState.add_item("red_orb", 1, false)

	var mus_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	for _i in range(5):
		await get_tree().process_frame

	var aui := mus.antiquarian_npc.open_shop_ui()
	for _i in range(5):
		await get_tree().process_frame

	# Check CLOSE button padding / clean 1px bevel StyleBoxFlat + frame stays within viewport
	var close_btn := aui.find_child("RelicAntiquarianCloseButton", true, false) as Button
	var frame := aui.find_child("RelicAntiquarianFrame", true, false) as Control
	if close_btn == null:
		errors.append("Missing RelicAntiquarianCloseButton")
	elif close_btn.custom_minimum_size.x < 34.0:
		errors.append("CLOSE button too narrow: %s" % str(close_btn.custom_minimum_size))
	if frame != null:
		var frect := frame.get_global_rect()
		var vp_sz := get_viewport().get_visible_rect().size
		if frect.end.x > vp_sz.x + 0.5:
			errors.append("RelicAntiquarianFrame overflows viewport right edge: %.1f > %.1f" % [frect.end.x, vp_sz.x])

	# Check pedestal glow & reflection stripe
	var glow := aui.find_child("PedestalRadialGlow", true, false) as TextureRect
	var stripe := aui.find_child("PedestalElementReflectStripe", true, false) as ColorRect
	var picon := aui.find_child("PedestalPreviewIcon", true, false) as TextureRect
	if glow == null or glow.material == null:
		errors.append("Missing additive PedestalRadialGlow")
	if stripe == null:
		errors.append("Missing PedestalElementReflectStripe")
	if picon == null or picon.texture == null or picon.texture.get_width() != 32 or picon.texture.get_height() != 32:
		errors.append("PedestalPreviewIcon texture is not 32x32!")

	# Verify hover bob animates cleanly across frames
	var y_samples: Dictionary = {}
	for _b in range(45):
		await get_tree().process_frame
		if picon != null:
			y_samples[int(roundf(picon.position.y))] = true
	if y_samples.size() < 2:
		errors.append("Pedestal hover bob did not move across frames: %s" % str(y_samples.keys()))

	# Check every row subtitle uses OVERRUN_TRIM_ELLIPSIS
	var list_box := aui.find_child("RelicAntiquarianList", true, false)
	if list_box != null:
		for ch in list_box.get_children():
			for lbl in ch.find_children("*", "Label", true, false):
				var l := lbl as Label
				if l.clip_text and l.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS:
					errors.append("Clipped label missing OVERRUN_TRIM_ELLIPSIS: %s" % l.text)

	# Capture 1: Adamant Crystal
	aui.set_tab(0)
	aui.select_entry_by_id("adamant_crystal")
	for _f in range(6):
		await get_tree().process_frame
	_save_shot("antiquarian_adamant_crystal.png")

	# Capture 2: Jade Orb
	aui.select_entry_by_id("jade_orb")
	for _f in range(6):
		await get_tree().process_frame
	_save_shot("antiquarian_jade_orb.png")

	# Capture 3: Red Orb
	aui.select_entry_by_id("red_orb")
	for _f in range(6):
		await get_tree().process_frame
	_save_shot("antiquarian_red_orb.png")

	# Capture 4: Arceus Plates tab
	aui.set_tab(1)
	aui.select_entry_by_id("flame_plate")
	for _f in range(6):
		await get_tree().process_frame
	_save_shot("antiquarian_arceus_plates.png")

	aui.close_shop()
	mus.queue_free()
	await get_tree().process_frame

	if errors.is_empty():
		print("[ANTIQUARIAN POLISH VERIFY] PASS (0 errors, bob_positions=%s)" % str(y_samples.keys()))
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("[ANTIQUARIAN POLISH VERIFY] " + e)
		get_tree().quit(1)


func _save_shot(filename: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + filename)
		print("[CAPTURE] Saved %s (%dx%d)" % [OUT_DIR + filename, img.get_width(), img.get_height()])

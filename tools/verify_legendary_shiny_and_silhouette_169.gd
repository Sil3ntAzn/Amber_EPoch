extends Node

const QC_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		printerr("[FAIL] ", label)


func _ready() -> void:
	call_deferred("_run")


func _capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for _i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png("%s/%s" % [QC_DIR, filename])
		print("CAPTURED: ", filename)


func _run() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(1152, 720)

	print("=== VERIFY RANDOM SHINY LEGENDARY & SILHOUETTE UNTIL CAUGHT (v1.6.9) ===")

	# 1. Verify full Legendary Shiny pool & per-playthrough random selection (NOT hardcoded Giratina!)
	var pool := GameState.get_all_legendary_shiny_pool()
	_check(pool.size() >= 140, "Full catchable Legendary Shiny pool loaded (%d species)" % pool.size())
	_check(GameState.is_legendary_species("giratina") and GameState.is_legendary_species("arceus") and GameState.is_legendary_species("mew") and GameState.is_legendary_species("pyrotitan"), "is_legendary_species recognizes Canon + Original Legendaries")
	_check(not GameState.is_legendary_species("kindlony") and not GameState.is_legendary_species("pikachu"), "is_legendary_species rejects regular non-legendary species")

	var picks: Dictionary = {}
	var guaranteed_ok := true
	for run_i in range(10):
		GameState.reset_for_new_game(false)
		var dest := GameState.get_destined_shiny_legendary()
		if dest.is_empty() or not GameState.roll_legendary_shiny(dest, 0):
			guaranteed_ok = false
		picks[dest] = true
	print("  10 New Game random destined shiny legendaries: ", picks.keys())
	_check(guaranteed_ok, "Every New Game guarantees Shiny roll=true for its random destined Legendary")
	_check(picks.size() >= 6, "Random destined Shiny Legendary varies across playthroughs (%d distinct / 10 runs, never hardcoded Giratina)" % picks.size())

	# 2. Verify Pokédex (PaleodexPopup) silhouettes SEEN-but-UNCAUGHT Legendaries, reveals CAUGHT Legendaries
	GameState.reset_for_new_game(false)
	GameState.set_flag("epoch_council_cleared", true, false)
	GameState.mark_species_seen("giratina", false)
	GameState.mark_species_seen("arceus", false)
	GameState.mark_species_seen("mew", false)
	GameState.mark_species_caught("mewtwo", false, false)

	var dex := PaleodexPopup.new()
	add_child(dex)
	for _i in range(4):
		await get_tree().process_frame
	dex.set_tab(PaleodexPopup.DexTab.NATIONAL)
	for _i in range(3):
		await get_tree().process_frame
	dex._select_species("giratina", false)
	for _i in range(3):
		await get_tree().process_frame
	var gir_mod: Color = dex._detail_sprite.modulate if is_instance_valid(dex._detail_sprite) else Color.WHITE
	_check(gir_mod.r < 0.08 and gir_mod.g < 0.08 and gir_mod.b < 0.08, "Paleodex silhouettes SEEN-but-UNCAUGHT Giratina (modulate=%s)" % str(gir_mod))
	await _capture("v169_01_paleodex_legendary_silhouette.png")

	dex._select_species("mewtwo", false)
	for _i in range(3):
		await get_tree().process_frame
	var m2_mod: Color = dex._detail_sprite.modulate if is_instance_valid(dex._detail_sprite) else Color.BLACK
	_check(m2_mod.r > 0.90 and m2_mod.g > 0.90 and m2_mod.b > 0.90, "Paleodex reveals CAUGHT Mewtwo in full color (modulate=%s)" % str(m2_mod))
	await _capture("v169_02_paleodex_legendary_caught.png")
	dex.queue_free()
	await get_tree().process_frame

	# 3. Verify Chrono-Rift / Canon Domains Legendary Matrix silhouettes uncaught Legendaries until caught
	GameState.set_flag("champion_defeated", true, false)
	GameState.set_flag("orin_echoes_accord_dispatched", true, false)
	var cr := ChronoRiftUI.new()
	add_child(cr)
	for _i in range(4):
		await get_tree().process_frame
	# Select CANON DOMAINS tab if present
	for ti in range(cr._tiers.size()):
		if str(cr._tiers[ti].get("tier_id", "")) == "canon_domains_rift":
			cr.set_tier(ti)
			break
	for _i in range(3):
		await get_tree().process_frame
	# Find an uncaught legendary (e.g. arceus or first uncaught) and caught mewtwo
	var uncaught_idx := -1
	var caught_idx := -1
	for i in range(cr._visible_entries.size()):
		var sp := str(cr._visible_entries[i].get("species_id", ""))
		if sp == "mewtwo":
			caught_idx = i
		elif uncaught_idx < 0 and not bool(cr._visible_entries[i].get("is_caught", false)):
			uncaught_idx = i
	if uncaught_idx >= 0:
		cr._select_index(uncaught_idx, false)
		await get_tree().process_frame
		var cr_u_mod: Color = cr._preview_sprite.modulate if is_instance_valid(cr._preview_sprite) else Color.WHITE
		_check(cr_u_mod.r < 0.08 and cr_u_mod.g < 0.08 and cr_u_mod.b < 0.08, "ChronoRift Matrix silhouettes UNCAUGHT Legendary vortex preview (modulate=%s)" % str(cr_u_mod))
		await _capture("v169_03_chronorift_matrix_silhouette.png")
	if caught_idx >= 0:
		cr._select_index(caught_idx, false)
		await get_tree().process_frame
		var cr_c_mod: Color = cr._preview_sprite.modulate if is_instance_valid(cr._preview_sprite) else Color.BLACK
		_check(cr_c_mod.r > 0.90 and cr_c_mod.g > 0.90 and cr_c_mod.b > 0.90, "ChronoRift Matrix reveals CAUGHT Mewtwo in full color (modulate=%s)" % str(cr_c_mod))
	cr.queue_free()
	await get_tree().process_frame

	# 4. Verify AmberBox Containment Matrix silhouettes any unregistered/uncaught Legendary while showing caught Legendaries in color
	GameState.party = [GameState.create_creature("kindlony", 50)]
	GameState.storage_box = [
		GameState.create_creature("giratina", 75), # uncaught in Paleodex -> silhouette!
		GameState.create_creature("mewtwo", 75),   # caught in Paleodex -> full color!
	]
	var box_ui := StorageBoxPopup.new()
	add_child(box_ui)
	for _i in range(4):
		await get_tree().process_frame
	box_ui._on_slot_clicked("box", 0)
	await get_tree().process_frame
	var box_u_mod: Color = box_ui._insp_sprite.modulate if is_instance_valid(box_ui._insp_sprite) else Color.WHITE
	_check(box_u_mod.r < 0.08 and box_u_mod.g < 0.08 and box_u_mod.b < 0.08, "AmberBox Matrix silhouettes UNCAUGHT Giratina (modulate=%s)" % str(box_u_mod))
	await _capture("v169_04_amberbox_matrix_silhouette.png")
	# Release Quick-Move held Giratina back onto slot 0 before inspecting slot 1 (Mewtwo)
	box_ui._on_slot_clicked("box", 0)
	await get_tree().process_frame
	box_ui._on_slot_clicked("box", 1)
	await get_tree().process_frame
	var box_c_mod: Color = box_ui._insp_sprite.modulate if is_instance_valid(box_ui._insp_sprite) else Color.BLACK
	_check(box_c_mod.r > 0.90 and box_c_mod.g > 0.90 and box_c_mod.b > 0.90, "AmberBox Matrix shows CAUGHT Mewtwo in full color (modulate=%s)" % str(box_c_mod))
	box_ui.queue_free()

	print("=== LEGENDARY SHINY & SILHOUETTE SUMMARY: %d passed / %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

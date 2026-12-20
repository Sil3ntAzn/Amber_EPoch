extends Node2D

## Visual capture & functional verification for 39d_paleodex_polish.png.

const OUT_MAIN: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/39d_paleodex_polish.png"
const OUT_WATER: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/39d_paleodex_water_primal.png"


func _ready() -> void:
	await _run()


func _run() -> void:
	for _i in range(4):
		await get_tree().process_frame

	# Configure rich realistic Paleodex state showing all 3 list icon tiers:
	#   - Caught (Full-color Pokeball): #001-#006, #009-#010, #012
	#   - Seen-only (Hollow Pokeball outline): #007 VELORIX, #008 ANKYLITH
	#   - Unknown (Dashed circle placeholder): #011 ??? (spinosurge)
	GameState.paleodex.clear()
	for sp in ["kindlony", "pyrodon", "finnyx", "tidalyx", "cycylo", "verdalo", "pteravolt", "tricerock", "cryodon", "microrapt", "trilobug", "ashenmaw"]:
		GameState.mark_species_seen(sp, false)
		GameState.mark_species_caught(sp, sp == "cycylo", false)
	for seen_only in ["velorix", "ankylith"]:
		GameState.mark_species_seen(seen_only, false)

	var dex := PaleodexPopup.new()
	add_child(dex)
	for _f in range(6):
		await get_tree().process_frame

	dex.set_primal_preview(false)
	dex._select_species("kindlony", false)
	for _f2 in range(6):
		await get_tree().process_frame

	var anom_btn := dex.find_child("DexEraTab_ANOMALIES", true, false) as Button
	var meta_strip := dex.find_child("DexFieldMetaStrip", true, false)
	var status_pill := dex.find_child("DexStatusBadgePill", true, false)
	var tabs_ok := (
		dex.find_child("DexEraTab_ALL", true, false) != null
		and dex.find_child("DexEraTab_TRIASSIC", true, false) != null
		and dex.find_child("DexEraTab_JURASSIC", true, false) != null
		and dex.find_child("DexEraTab_CRETACEOUS", true, false) != null
		and dex.find_child("DexEraTab_FUSIONS", true, false) != null
		and anom_btn != null
		and anom_btn.text == "ANOMALIES"
		and meta_strip != null
		and status_pill != null
		and "HABITAT:" in dex._detail_habitat_lbl.text
		and "ABILITY:" in dex._detail_ability_lbl.text
	)

	await RenderingServer.frame_post_draw
	var err_main := get_viewport().get_texture().get_image().save_png(OUT_MAIN)
	print("CAPTURE_39D_MAIN err=%d tabs_and_meta_ok=%s hab='%s' ab='%s'" % [
		err_main, str(tabs_ok), dex._detail_habitat_lbl.text, dex._detail_ability_lbl.text,
	])

	# Also inspect a Water dual-type / reef diorama + Shiny state in scratch
	dex._select_species("finnyx", false)
	for _f3 in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT_WATER)

	dex.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)

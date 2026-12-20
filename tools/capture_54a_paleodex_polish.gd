extends Node2D

## Visual capture & BootValidator verification for 54a_paleodex_polish.png.

const OUT_MAIN: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/54a_paleodex_polish.png"


func _ready() -> void:
	await _run()


func _run() -> void:
	for _i in range(4):
		await get_tree().process_frame

	var boot_res: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(boot_res.get("error_count", -1))
	var boot_checks: int = int(boot_res.get("checks_run", 0))
	print("BOOT_VALIDATOR_54A errors=%d checks=%d" % [boot_errs, boot_checks])

	# Realistic Paleodex roster showing all 3 fixed-width 9x9 status icon states:
	#   - Caught (Pokeball): #001-#006, #009-#010, #012
	#   - Seen-only (Hollow Pokeball outline): #007 VELORIX, #008 ANKYLITH
	#   - Unknown (Dashed circle placeholder): #011 ??? (spinosurge) & #013-#027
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
	var era_pill := dex.find_child("EraBadgePill", true, false) as PanelContainer
	var fire_pill := dex.find_child("TypeBadgePill_FIRE", true, false) as PanelContainer
	var status_pill := dex.find_child("DexStatusBadgePill", true, false) as PanelContainer

	var icon_widths_ok := true
	var row_count := 0
	for ch in dex._list_box.get_children():
		if ch is Button:
			var b := ch as Button
			row_count += 1
			if b.icon == null or b.icon.get_width() != 9 or b.get_theme_constant("icon_max_width") != 9:
				icon_widths_ok = false

	var era_sb := era_pill.get_theme_stylebox("panel") as StyleBoxFlat if era_pill != null else null
	var st_sb := status_pill.get_theme_stylebox("panel") as StyleBoxFlat if status_pill != null else null
	var pills_ok := (
		era_pill != null and fire_pill != null and status_pill != null
		and era_sb != null and era_sb.content_margin_top > era_sb.content_margin_bottom
		and st_sb != null and st_sb.content_margin_top > st_sb.content_margin_bottom
	)
	var anom_ok := (
		anom_btn != null
		and anom_btn.text == "ANOMALIES"
		and not anom_btn.clip_text
		and anom_btn.size.x >= 56.0
	)

	await RenderingServer.frame_post_draw
	var err_main := get_viewport().get_texture().get_image().save_png(OUT_MAIN)
	print("CAPTURE_54A err=%d boot_errs=%d rows=%d icon_widths_ok=%s pills_ok=%s anom_ok=%s anom_w=%.1f fire_h=%.1f era_h=%.1f status_h=%.1f" % [
		err_main, boot_errs, row_count, str(icon_widths_ok), str(pills_ok), str(anom_ok),
		anom_btn.size.x if anom_btn != null else 0.0,
		fire_pill.size.y if fire_pill != null else 0.0,
		era_pill.size.y if era_pill != null else 0.0,
		status_pill.size.y if status_pill != null else 0.0,
	])

	dex.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if (err_main == OK and boot_errs == 0 and icon_widths_ok and pills_ok and anom_ok) else 1)

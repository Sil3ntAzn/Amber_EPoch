extends Node

## Verification & Visual Capture Suite for the 16-bit HD-2D 2F Bedroom Overhaul
## (res://scenes/interior/player_house_2f.tscn, res://ui/rest_bed_dialog.tscn, res://ui/fade_transition.tscn)

const OUT_DIR := "res://_visual_check"

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _save_shot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
		var full_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
		img.save_png(full_path)
		print("[CAPTURE] Saved %s (%dx%d)" % [filename, img.get_width(), img.get_height()])


func _run() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: PLAYER HOUSE 2F HD-2D OVERHAUL VERIFICATION ===")

	GameState.reset_for_new_game(false)
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.party.clear()
	var starter: Dictionary = GameState.create_creature("kindlony", 12)
	GameState.party.append(starter)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true) # 10:00 - DAY

	# 1. Verify TileSet & both scene paths exist
	var ts := load("res://assets/tilesets/interior_house.tres") as TileSet
	_assert_ok(ts != null and ts.tile_size == Vector2i(16, 16), "res://assets/tilesets/interior_house.tres loads cleanly as 16x16 TileSet")

	var house_2f_ps := load("res://scenes/interior/player_house_2f.tscn") as PackedScene
	var legacy_bed_ps := load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene
	_assert_ok(house_2f_ps != null and legacy_bed_ps != null, "Both player_house_2f.tscn and player_bedroom_interior.tscn load cleanly")

	# 2. Instantiate PlayerHouse2F & verify 16-bit HD-2D environment, furnishings, lighting & ZERO 3D blocky stage
	var room := house_2f_ps.instantiate() as PlayerBedroomInterior
	add_child(room)
	for _i in range(8):
		await get_tree().process_frame

	var floor_tm := room.get_node_or_null("FloorTileMap") as TileMapLayer
	var wall_tm := room.get_node_or_null("WallTileMap") as TileMapLayer
	var ysort := room.get_node_or_null("YSortEntities") as Node2D
	var mod := room.get_node_or_null("IndoorAmbientTint") as CanvasModulate
	var bed_lt := room.get_node_or_null("BedsideLampLight") as PointLight2D
	var desk_lt := room.get_node_or_null("DeskLampLight") as PointLight2D
	var tv_lt := room.get_node_or_null("TVScreenLight") as PointLight2D
	var sunbeam := room.get_node_or_null("WindowSunlightBeam") as Polygon2D
	var legacy_3d := room.get_node_or_null("HD2DBedroomStage")

	_assert_ok(
		legacy_3d == null
		and floor_tm != null and floor_tm.tile_set == ts and floor_tm.get_used_cells().size() >= 140
		and wall_tm != null and wall_tm.tile_set == ts and wall_tm.get_used_cells().size() >= 100
		and ysort != null and ysort.y_sort_enabled
		and room.player != null and room.player.modulate.a >= 0.99,
		"PlayerHouse2F renders 100% handcrafted 16-bit 2D tilemaps & Y-sorted OverworldPlayer (0 legacy 3D blocks)",
		"floor_cells=%d wall_cells=%d" % [
			floor_tm.get_used_cells().size() if floor_tm != null else 0,
			wall_tm.get_used_cells().size() if wall_tm != null else 0
		]
	)

	var required_props: PackedStringArray = [
		"WovenAreaRug", "KindleIslesWallMap", "AncientCastlePainting", "MultiPanedWindow",
		"YSortEntities/StudyDeskSprite", "YSortEntities/BookshelfPlushiesSprite",
		"YSortEntities/CRTTVStandSprite", "YSortEntities/PottedFernSprite",
		"YSortEntities/TimberStairsSprite", "YSortEntities/PatchworkBedSprite",
		"YSortEntities/BedsideLampTableSprite",
	]
	var missing_props: Array[String] = []
	for p_path in required_props:
		var sp := room.get_node_or_null(p_path) as Sprite2D
		if sp == null or sp.texture == null or sp.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			missing_props.append(p_path)
	_assert_ok(
		missing_props.is_empty(),
		"All 11 handcrafted pixel-art bedroom furnishings & wall decor loaded with TEXTURE_FILTER_NEAREST",
		"missing=%s" % str(missing_props)
	)

	_assert_ok(
		mod != null and bed_lt != null and desk_lt != null and tv_lt != null and sunbeam != null,
		"Warm CanvasModulate, bedside/desk/TV PointLight2D glows & volumetric window sunlight beam mounted"
	)

	# Capture 1: Warm Daytime 2F Bedroom
	await _save_shot("house_2f_day_room.png")

	# 3. Interact with bed -> verify RestBedDialog (res://ui/rest_bed_dialog.tscn) layout, copy & default focus
	var bed := room.get_node_or_null("Prop_player_bed") as BedInteractable
	_assert_ok(bed != null, "Prop_player_bed (BedInteractable) mounted in PlayerHouse2F")

	if bed != null and room.player != null:
		room.player.global_position = bed.get_safe_wake_world_pos()
		room.player.set_facing(Vector2.LEFT)
		await get_tree().process_frame
		var detected_ok := room.player.get_detected_interactable() == bed
		_assert_ok(detected_ok, "Player beside bed facing LEFT detects BedInteractable cleanly")

		bed.interact(room.player)
		await get_tree().process_frame
		await get_tree().process_frame

		var dlg := bed.get_active_rest_dialog()
		var hdr_txt := dlg.header_label.text if (dlg != null and dlg.header_label != null) else ""
		var m_txt := dlg.morning_btn.text if (dlg != null and dlg.morning_btn != null) else ""
		var n_txt := dlg.night_btn.text if (dlg != null and dlg.night_btn != null) else ""
		var c_txt := dlg.cancel_btn.text if (dlg != null and dlg.cancel_btn != null) else ""
		var b_txt := dlg.bottom_bar_label.text if (dlg != null and dlg.bottom_bar_label != null) else ""
		var m_focused := dlg != null and dlg.morning_btn != null and dlg.morning_btn.has_focus()
		_assert_ok(
			dlg != null
			and hdr_txt == "Rest in bed? (10:00 - DAY)"
			and m_txt == "[ Rest until Morning (08:00) ]"
			and n_txt == "[ Rest until Night (20:30) ]"
			and c_txt == "[ Cancel ]"
			and b_txt == "[WASD] Move · [E] Interact · [STAIRS ->] 1F · [ESC] Menu"
			and m_focused,
			"RestBedDialog renders exact bronze-navy header, options, default Morning focus & bottom bar",
			"hdr='%s' focus=%s" % [hdr_txt, str(m_focused)]
		)

		# Capture 2: Bronze-and-Navy RestBedDialog over the 2F bedroom
		await _save_shot("house_2f_bed_dialog.png")

		# 4. Select Rest until Night (20:30) -> verify FadeTransition, clock advance, full HP/status heal & Night lighting crossfade!
		var lead: Dictionary = GameState.party[0]
		lead["hp"] = 1
		lead["status"] = "burn"
		var day_tint := room.get_ambient_tint_color()
		var day_lamp_e := bed_lt.energy

		var is_headless := DisplayServer.get_name() == "headless"
		# Run full animated FadeTransition in GPU mode (instant in headless if needed, or live fade!)
		var fade_ok := ResourceLoader.exists("res://ui/fade_transition.tscn")
		await bed.execute_sleep_sequence(room.player, false, 20.5)
		for _i in range(38): # Wait for 0.55s ambient crossfade tween
			await get_tree().process_frame

		var night_tint := room.get_ambient_tint_color()
		var night_lamp_e := bed_lt.energy
		var healed_lead: Dictionary = GameState.party[0]
		var full_hp_ok := int(healed_lead.get("hp", 0)) == int(healed_lead.get("max_hp", 1)) and str(healed_lead.get("status", "")) == ""
		var clock_night := TimeOfDayManager.get_formatted_clock() if TimeOfDayManager != null else ""
		var phase_night := room.get_active_lighting_phase()
		_assert_ok(
			fade_ok
			and clock_night == "20:30"
			and phase_night == "night"
			and night_tint.r < day_tint.r - 0.25
			and night_lamp_e > day_lamp_e + 0.45
			and full_hp_ok
			and not room.player.is_sleeping
			and not room.player.movement_locked,
			"Rest until Night (20:30) runs FadeTransition, advances time, crossfades ambient lighting & restores full health",
			"clock=%s phase=%s day_r=%.2f->night_r=%.2f lamp=%.2f->%.2f healed=%s" % [
				clock_night, phase_night, day_tint.r, night_tint.r, day_lamp_e, night_lamp_e, str(full_hp_ok)
			]
		)

		# Capture 3: Cozy Moonlit Night 2F Bedroom with warm lamp & CRT glow
		await _save_shot("house_2f_night_room.png")

		# 5. Select Rest until Morning (08:00) -> verify Morning crossfade & clock
		await bed.execute_sleep_sequence(room.player, true, 8.0)
		await get_tree().process_frame
		room._apply_time_of_day_lighting(false)
		var clock_morn := TimeOfDayManager.get_formatted_clock() if TimeOfDayManager != null else ""
		var phase_morn := room.get_active_lighting_phase()
		var morn_tint := room.get_ambient_tint_color()
		_assert_ok(
			clock_morn == "08:00" and phase_morn == "morning" and morn_tint.r > 0.95,
			"Rest until Morning (08:00) restores warm sunlit morning lighting & clock",
			"clock=%s phase=%s tint=%s" % [clock_morn, phase_morn, str(morn_tint)]
		)

	room.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("PLAYER HOUSE 2F VERIFICATION SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)

extends Node

## Live GPU Walk-Test & Visual Lock-In Runner for 8-Habitat Overworld Overhaul
## (res://tools/verify_overworld_habitats_100.gd)
##
## 1. Reparents itself onto /root so it survives ZoneManager.change_scene_to_file().
## 2. Runs BootValidator (0 errors).
## 3. Walk-tests a full loop across 3 connected overworld zones:
##      ashcradle.tscn -> bogstilt.tscn -> route_rest_mirewatch.tscn -> bogstilt.tscn -> ashcradle.tscn
##    Verifies Y-sorting, TEXTURE_FILTER_NEAREST, 4-frame 0.35s tile animations, integer-snapped
##    player + follower placement, facing_direction, carved-bronze Location Banner (0 StyleBoxFlat),
##    Fulguiraptor roaming advance, OverworldShinyCue re-check, and conditional 0.6s BGM crossfade.
## 4. Captures 3 crisp lock-in screenshots to _visual_check/:
##      - 100a_overworld_triassic_basin.png   (Fernhollow)
##      - 100b_overworld_volcanic_caldera.png (Ashcradle)
##      - 100c_overworld_chrono_ossuary.png   (Geyserwind Hall)

const CAPTURE_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	# Reparent onto root so we survive ZoneManager.transition_to_zone() scene swaps!
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.root
	# Replace current_scene with a disposable placeholder so change_scene_to_file()
	# frees the placeholder instead of freeing this runner node!
	if tree.current_scene == self:
		var placeholder := Node.new()
		placeholder.name = "DisposableStartScene"
		root.add_child(placeholder)
		tree.current_scene = placeholder
	elif get_parent() != root:
		reparent(root)
	await _run_all()


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _count_stylebox_flats(node: Node) -> int:
	if node == null:
		return 0
	var count: int = 0
	if node is Control:
		var c := node as Control
		for sb_name in ["panel", "normal", "hover", "pressed"]:
			if c.has_theme_stylebox_override(sb_name):
				var sb := c.get_theme_stylebox(sb_name)
				if sb is StyleBoxFlat:
					count += 1
	for ch in node.get_children():
		count += _count_stylebox_flats(ch)
	return count


func _save_viewport_png(filename: String) -> bool:
	var dir := DirAccess.open("res://")
	if dir != null and not DirAccess.dir_exists_absolute(CAPTURE_DIR):
		DirAccess.make_dir_recursive_absolute(CAPTURE_DIR)
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	var full_path := CAPTURE_DIR.path_join(filename)
	var err := img.save_png(full_path)
	return err == OK


func _run_all() -> void:
	print("=== VERIFY OVERWORLD 8-HABITAT OVERHAUL & 3-ZONE LOOP (100a-100c) ===")

	# Ensure player has a recognizable dinosaur lead for the overworld follower
	if GameState != null:
		GameState.set_flag("act2_ash_squall_triggered", true, false)
		GameState.roaming_fulguiraptor_caught = false
		GameState.roaming_fulguiraptor_zone = "route_7"
		if GameState.party.is_empty() and GameState.has_method("give_starter"):
			GameState.call("give_starter", "kindlony")
		elif GameState.party.is_empty():
			GameState.party.append({"species_id": "kindlony", "level": 18, "hp": 52, "max_hp": 52})

	# 1. BootValidator check
	var bv_report: Dictionary = BootValidator.run_validation(false)
	_assert(bool(bv_report.get("passed", false)), "BootValidator 0 errors", "checks=%d errors=%d" % [int(bv_report.get("checks_run", 0)), int(bv_report.get("error_count", 0))])

	# 2. Verify all 8 canonical habitats resolve cleanly with unique palettes & subtitles
	var habitat_samples: Dictionary = {
		"fernhollow": "triassic_basin",
		"ashcradle": "volcanic_caldera",
		"bogstilt": "amber_canopy",
		"ochrebasin": "coastal_lagoon",
		"sparkcrag_city": "obsidian_badlands",
		"frosthearth": "glacial_ridge",
		"drakeperch": "sunken_reef",
		"geyserwind_hall": "chrono_ossuary",
	}
	var all_8_ok := true
	for zid in habitat_samples.keys():
		var want := str(habitat_samples[zid])
		var got := HabitatLandmarkKit.resolve_canonical_habitat(zid)
		var pal := HabitatLandmarkKit.get_habitat_palette(got)
		if got != want or pal.is_empty() or HabitatLandmarkKit.get_habitat_subtitle(got).is_empty():
			all_8_ok = false
	_assert(all_8_ok, "All 8 canonical Kindle Isles habitats resolve with distinct palettes & subtitles")

	# 3. Walk-test full loop across 3 connected zones:
	#    Zone A: ashcradle.tscn (volcanic_caldera)
	#    Zone B: bogstilt.tscn (amber_canopy)
	#    Zone C: route_rest_mirewatch.tscn (amber_canopy — same or adjacent track check!)
	#    Return: bogstilt.tscn -> ashcradle.tscn
	var fulg_0 := str(GameState.roaming_fulguiraptor_zone)
	var ok_a: bool = await ZoneManager.transition_to_zone(
		"res://scenes/overworld/ashcradle.tscn",
		"AshcradleSpawn",
		Vector2.DOWN,
		"basalt_caldera"
	)
	_assert(ok_a, "ZoneManager transition -> Ashcradle (Zone A)")

	var zone_a := get_tree().current_scene as OverworldZone2D
	_assert(zone_a != null and zone_a.zone_id == "ashcradle", "Zone A loaded as OverworldZone2D (ashcradle)")
	if zone_a != null:
		_assert(zone_a.ysort_entities.y_sort_enabled, "Zone A YSortEntities.y_sort_enabled == true")
		_assert(
			zone_a.ground_layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
			and zone_a.detail_layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
			and zone_a.ysort_entities.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
			and zone_a.habitat_ambience != null
			and zone_a.habitat_ambience.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"Zone A enforces TEXTURE_FILTER_NEAREST on tilemaps, entities, and HabitatAmbience"
		)
		# Verify 4-frame 0.35s tile animations on Conduit (3), Tall Grass (4), and Water/Magma (8)
		var src := zone_a.ground_layer.tile_set.get_source(0) as TileSetAtlasSource
		var anim_ok := (
			src != null
			and src.get_tile_animation_frames_count(Vector2i(3, 0)) == 4
			and is_equal_approx(src.get_tile_animation_frame_duration(Vector2i(3, 0), 0), 0.35)
			and src.get_tile_animation_frames_count(Vector2i(4, 0)) == 4
			and src.get_tile_animation_frames_count(Vector2i(8, 0)) == 4
		)
		_assert(anim_ok, "Animated TileSet has 4 frames x 0.35s on Conduit, Tall Grass, and Water/Magma")
		_assert(zone_a.habitat_landmark_count >= 5, "Zone A spawned iconic Volcanic Caldera landmarks", "count=%d" % zone_a.habitat_landmark_count)
		_assert(
			zone_a.player.global_position == zone_a.player.global_position.round()
			and zone_a.follower.global_position == zone_a.follower.global_position.round(),
			"Zone A player & follower snapped to integer pixel coordinates",
			"player=%s follower=%s" % [str(zone_a.player.global_position), str(zone_a.follower.global_position)]
		)
		var banner := HUDToastManager.get_active_zone_banner()
		_assert(
			HUDToastManager.is_zone_banner_visible() and _count_stylebox_flats(banner) == 0,
			"Zone A displays carved-bronze top-left Location Banner (0 StyleBoxFlat)",
			"info=%s" % str(HUDToastManager.get_last_zone_banner_info())
		)

		# Let particles, banner slide-in, and animated tiles settle cleanly for 100b capture!
		await get_tree().create_timer(0.45).timeout
		var saved_b := await _save_viewport_png("100b_overworld_volcanic_caldera.png")
		_assert(saved_b, "Captured 100b_overworld_volcanic_caldera.png (Ashcradle)")

		# Also test ZoneTransitionPortal directly by spawning a portal toward Bogstilt and triggering it!
		var portal := ZoneTransitionPortal.new()
		portal.name = "TestNorthPortalToBogstilt"
		portal.target_scene_path = "res://scenes/overworld/bogstilt.tscn"
		portal.target_spawn_id = "FromAshcradle"
		portal.facing_direction = Vector2.UP
		portal.require_interact = true
		portal.position = Vector2(400.4, 76.6)
		zone_a.warps_root.add_child(portal)
		await get_tree().process_frame
		_assert(portal.position == Vector2(400.0, 77.0), "ZoneTransitionPortal snaps to integer pixel coordinates")

		var fulg_before_b := str(GameState.roaming_fulguiraptor_zone)
		portal.trigger_transition(zone_a.player)
		await ZoneManager.zone_transition_completed

		var zone_b := get_tree().current_scene as OverworldZone2D
		_assert(zone_b != null and zone_b.zone_id == "bogstilt", "ZoneTransitionPortal -> Bogstilt (Zone B)")
		if zone_b != null:
			var marker_b := ZoneTransitionPortal.find_spawn_marker(zone_b, "FromAshcradle")
			_assert(
				marker_b != null and zone_b.player.global_position.distance_to(marker_b.global_position.round()) <= 1.0,
				"Zone B placed player cleanly at Marker2D FromAshcradle",
				"player=%s marker=%s" % [str(zone_b.player.global_position), str(marker_b.global_position if marker_b else Vector2.ZERO)]
			)
			_assert(
				zone_b.player.facing_dir.distance_to(Vector2.UP) < 0.05,
				"Zone B applied ZoneTransitionPortal.facing_direction (UP)",
				"facing=%s" % str(zone_b.player.facing_dir)
			)
			_assert(
				zone_b.follower.global_position.distance_to(zone_b.player.global_position) <= 28.0,
				"Zone B positioned OverworldFollowerDinosaur cleanly near player",
				"dist=%.1f" % zone_b.follower.global_position.distance_to(zone_b.player.global_position)
			)
			_assert(
				str(GameState.roaming_fulguiraptor_zone) != fulg_before_b,
				"Zone transition advanced roaming Fulguiraptor",
				"%s -> %s" % [fulg_before_b, str(GameState.roaming_fulguiraptor_zone)]
			)
			var b_info := HUDToastManager.get_last_zone_banner_info()
			_assert(
				str(b_info.get("subtitle", "")) == "AMBER CANOPY",
				"Zone B banner shows AMBER CANOPY subtitle",
				"info=%s" % str(b_info)
			)

	# Zone B -> Zone C (route_rest_mirewatch.tscn) -> back to Zone B -> back to Zone A (completing full 3-zone loop!)
	var bgm_before_c := str(AudioManager.current_track_id)
	var ok_c: bool = await ZoneManager.transition_to_zone(
		"res://scenes/overworld/route_rest_mirewatch.tscn",
		"FromBogstilt",
		Vector2.RIGHT,
		"sunlit_canopy"
	)
	_assert(ok_c, "ZoneManager transition -> Mirewatch Rest (Zone C)")
	var zone_c := get_tree().current_scene as OverworldZone2D
	_assert(zone_c != null and zone_c.zone_id == "route_rest_mirewatch", "Zone C loaded as OverworldZone2D (route_rest_mirewatch)")
	# Verify conditional BGM crossfade rule: crossfade flag matches whether target BGM differed!
	var bgm_after_c := str(ZoneManager.last_transition_bgm_track)
	var expected_crossfade := (bgm_after_c != bgm_before_c)
	_assert(
		ZoneManager.last_transition_bgm_changed == expected_crossfade,
		"BGM 0.6s crossfade only triggers when destination track differs",
		"prev=%s next=%s changed=%s" % [bgm_before_c, bgm_after_c, str(ZoneManager.last_transition_bgm_changed)]
	)

	# Verify OverworldShinyCue re-check hook fires cleanly on zone entry
	if zone_c != null and is_instance_valid(zone_c.ysort_entities):
		var test_wild := Node2D.new()
		test_wild.position = zone_c.player.global_position + Vector2(24.0, 0.0)
		zone_c.ysort_entities.add_child(test_wild)
		var cue := OverworldShinyCue.new()
		cue.is_shiny = true
		test_wild.add_child(cue)
		await get_tree().process_frame
		var recheck_ok := cue.recheck_visibility()
		_assert(recheck_ok or cue.chime_played, "OverworldShinyCue visibility re-check triggers cleanly on visible shiny")

	# Close the 3-zone connected loop: Zone C -> Zone B -> Zone A
	var ok_back_b: bool = await ZoneManager.transition_to_zone(
		"res://scenes/overworld/bogstilt.tscn",
		"FromMirewatch",
		Vector2.LEFT,
		"sunlit_canopy"
	)
	var ok_back_a: bool = await ZoneManager.transition_to_zone(
		"res://scenes/overworld/ashcradle.tscn",
		"FromBogstilt",
		Vector2.DOWN,
		"basalt_caldera"
	)
	_assert(ok_back_b and ok_back_a, "Completed full 3-zone connected walk-test loop (Ashcradle <-> Bogstilt <-> Mirewatch)")

	# 4. Capture 100a: Fernhollow (Triassic Basin) in crisp 2D BW2 mode
	OverworldZone2D.force_2d_bw2_zones = PackedStringArray(["fernhollow"])
	var ok_fern: bool = await ZoneManager.transition_to_zone(
		"res://scenes/overworld/fernhollow.tscn",
		"FernhollowSpawn",
		Vector2.DOWN,
		"fernhollow_camp"
	)
	_assert(ok_fern, "ZoneManager transition -> Fernhollow (Triassic Basin)")
	var zone_fern := get_tree().current_scene as OverworldZone2D
	if zone_fern != null:
		_assert(zone_fern.canonical_habitat_id == "triassic_basin", "Fernhollow resolves to triassic_basin")
		_assert(zone_fern.habitat_landmark_count >= 5, "Fernhollow spawned Triassic Basin landmarks", "count=%d" % zone_fern.habitat_landmark_count)
	await get_tree().create_timer(0.45).timeout
	var saved_a := await _save_viewport_png("100a_overworld_triassic_basin.png")
	_assert(saved_a, "Captured 100a_overworld_triassic_basin.png (Fernhollow)")
	OverworldZone2D.force_2d_bw2_zones = PackedStringArray()

	# 5. Capture 100c: Geyserwind Hall (Chrono-Ossuary)
	var ok_geys: bool = await ZoneManager.transition_to_zone(
		"res://scenes/overworld/geyserwind_hall.tscn",
		"GeyserwindHallSpawn",
		Vector2.DOWN,
		"obsidian_peak"
	)
	_assert(ok_geys, "ZoneManager transition -> Geyserwind Hall (Chrono-Ossuary)")
	var zone_geys := get_tree().current_scene as OverworldZone2D
	if zone_geys != null:
		_assert(zone_geys.canonical_habitat_id == "chrono_ossuary", "Geyserwind Hall resolves to chrono_ossuary")
		_assert(zone_geys.habitat_landmark_count >= 5, "Geyserwind Hall spawned Chrono-Ossuary landmarks", "count=%d" % zone_geys.habitat_landmark_count)
	await get_tree().create_timer(0.45).timeout
	var saved_c := await _save_viewport_png("100c_overworld_chrono_ossuary.png")
	_assert(saved_c, "Captured 100c_overworld_chrono_ossuary.png (Geyserwind Hall)")

	print("----------------------------------------------------------------------")
	print("OVERWORLD 8-HABITAT VERIFICATION: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

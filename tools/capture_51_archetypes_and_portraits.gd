extends Node

## Verification & Visual Captures for 51a & 51b:
##  - 51a_npc_archetype_roster.png: Clean 2x4 museum-grade showcase of all 8 modernized HD-2D
##    archetypes (overworld sprite + 4 expression portraits + voice pitch readout).
##  - 51b_dialogue_portrait_sync.png: Live HD-2D Basalt Haven interaction showing Splicer Intern Kiki
##    with her modernized splicer_geek overworld sprite, dynamically swapped [mood=surprised] portrait,
##    fused Fire/Water partner Kindnyx, and stripped clean dialogue line.

const OUT_51A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/51a_npc_archetype_roster.png"
const OUT_51B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/51b_dialogue_portrait_sync.png"

const ROSTER_IDS: Array[String] = [
	"paleo_tech_guy",
	"trial_guide",
	"youngster",
	"splicer_geek",
	"ruin_maniac",
	"reef_diver",
	"campfire_lorekeeper",
	"team_talon_grunt",
]

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		_fails.append(msg)
		push_error("[FAIL] %s" % msg)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_all")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_clean_font() -> Font:
	var base := HD2DMenuIcons.get_display_font()
	if base == null:
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_embolden = 0.0
	fv.spacing_space = 2
	return fv


func _run_all() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	# 1. BootValidator (0 errors, 0 missing portraits, 100% archetype alignment)
	var bv := BootValidator.run_validation(true)
	_check(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# 2. Verify voice_blip_pitch tiers & AmberDialogueBox inline mood-tag swap
	_check(absf(CharacterArchetypeRegistry.get_voice_blip_pitch("youngster") - 1.15) < 0.01,
		"Youngster voice_blip_pitch == 1.15")
	_check(absf(CharacterArchetypeRegistry.get_voice_blip_pitch("paleo_tech_guy") - 1.0) < 0.01,
		"Paleo-Tech Guy voice_blip_pitch == 1.00")
	_check(absf(CharacterArchetypeRegistry.get_voice_blip_pitch("campfire_lorekeeper") - 0.85) < 0.01,
		"Campfire Lorekeeper voice_blip_pitch == 0.85")

	var test_adb := AmberDialogueBox.new()
	add_child(test_adb)
	test_adb.open_lines([{ "s": "splicer_geek", "t": "[mood=surprised]Whoa! [mood=happy]A live fusion!" }], false)
	await _wait_frames(2)
	_check(test_adb.get_current_mood() in ["surprised", "happy"] and not test_adb._body.text.contains("[mood="),
		"AmberDialogueBox parsed inline mood tags cleanly (mood=%s)" % test_adb.get_current_mood())
	test_adb.queue_free()
	await _wait_frames(2)

	# 3. Build & Capture 51a: Modernized HD-2D Archetype Roster Showcase (384x240 logical -> 1152x720)
	var roster_layer := _build_roster_showcase()
	add_child(roster_layer)
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png(OUT_51A)
	print("[CAPTURED] %s (%dx%d)" % [OUT_51A, img_a.get_width(), img_a.get_height()])
	roster_layer.queue_free()
	await _wait_frames(3)

	# 4. Build & Capture 51b: Live HD-2D Basalt Haven Interaction with Splicer Intern Kiki (splicer_geek + [mood=surprised] portrait!)
	GameState.trainer_name = "Aurora"
	GameState.gold = 2450
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.party.append(GameState.create_creature("finnyx", 14))
	GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	GameState.current_zone_id = "basalt_haven"
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(12.5, true)
	if TrainerSettings != null:
		TrainerSettings.text_speed = "instant"

	var basalt_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var zone := basalt_ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(8)
	GameState.current_overworld_weather = GameState.Weather.NONE

	var kiki := zone.ysort_entities.get_node_or_null("BasaltSplicerScout") as TownWalkerNPC
	_check(kiki != null and kiki.get_resolved_archetype_id() == "splicer_geek",
		"Splicer Intern Kiki resolved archetype 'splicer_geek'")
	if kiki != null and is_instance_valid(zone.player) and is_instance_valid(zone.follower):
		kiki.patrol_waypoints = PackedVector2Array([Vector2(352.0, 264.0)])
		kiki.position = Vector2(352.0, 264.0)
		kiki.facing_dir = Vector2.DOWN
		zone.player.global_position = Vector2(352.0, 290.0)
		zone.player.set_facing(Vector2.UP)
		zone.follower.global_position = Vector2(324.0, 290.0)
		zone.follower.sync_with_lead_party_member()
		await _wait_frames(10)

		kiki.interact(zone.player)
		await _wait_frames(6)
		_check(kiki.get_current_portrait_mood() == "surprised",
			"Kiki line 1 swapped dynamically to [mood=surprised] portrait (got '%s')" % kiki.get_current_portrait_mood())
		_check(is_instance_valid(kiki._portrait_frame) and kiki._portrait_frame.visible and kiki._portrait_rect.texture != null,
			"Kiki DialogueBox displays crisp visible expression portrait")
		_check(not kiki._text_lbl.text.contains("[mood="),
			"Kiki DialogueBox stripped raw [mood=...] tag from visible text")

		await RenderingServer.frame_post_draw
		var img_b := get_viewport().get_texture().get_image()
		img_b.save_png(OUT_51B)
		print("[CAPTURED] %s (%dx%d)" % [OUT_51B, img_b.get_width(), img_b.get_height()])

		# Verify advancing to line 2 swaps portrait dynamically from 'surprised' -> 'happy'!
		kiki._input_lockout = 0.0
		kiki.advance_or_close()
		await _wait_frames(2)
		_check(kiki.get_current_portrait_mood() == "happy",
			"Kiki line 2 swapped dynamically to [mood=happy] portrait (got '%s')" % kiki.get_current_portrait_mood())
		kiki._close_dialogue(false)

	print("=== 51AB SUMMARY: %d FAILS ===" % _fails.size())
	for f in _fails:
		print("  FAIL: %s" % f)
	get_tree().quit(0 if _fails.is_empty() else 1)


func _build_roster_showcase() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 90

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#111319")
	layer.add_child(bg)

	var fnt := _make_clean_font()

	var outer := PanelContainer.new()
	outer.position = Vector2(6.0, 6.0)
	outer.size = Vector2(372.0, 228.0)
	outer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var osb := StyleBoxFlat.new()
	osb.bg_color = Color("#1A1B20")
	osb.border_color = Color("#8C6239")
	osb.anti_aliasing = false
	osb.set_border_width_all(2)
	osb.set_corner_radius_all(3)
	osb.content_margin_left = 7
	osb.content_margin_right = 7
	osb.content_margin_top = 5
	osb.content_margin_bottom = 5
	outer.add_theme_stylebox_override("panel", osb)
	layer.add_child(outer)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	outer.add_child(vb)

	# Title bar
	var top_hb := HBoxContainer.new()
	vb.add_child(top_hb)

	var title := Label.new()
	title.text = "KINDLE ISLES — MODERNIZED NPC ARCHETYPE ROSTER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", fnt)
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", Color("#F4A236"))
	top_hb.add_child(title)

	var sub := Label.new()
	sub.text = "SPRITE + 4 MOODS"
	sub.add_theme_font_override("font", fnt)
	sub.add_theme_font_size_override("font_size", 8)
	sub.add_theme_color_override("font_color", Color("#8CF0B8"))
	top_hb.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	var short_titles := {
		"paleo_tech_guy": "PALEO-TECH GUY",
		"trial_guide": "TRIAL GUIDE",
		"youngster": "YOUNGSTER",
		"splicer_geek": "SPLICER GEEK",
		"ruin_maniac": "RUIN MANIAC",
		"reef_diver": "REEF DIVER",
		"campfire_lorekeeper": "LOREKEEPER",
		"team_talon_grunt": "PRESERVATION SOCIETY GRUNT",
	}

	for aid in ROSTER_IDS:
		var arch := CharacterArchetypeRegistry.get_archetype(aid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color("#13151B")
		csb.border_color = Color("#6A4B2C")
		csb.anti_aliasing = false
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(2)
		csb.content_margin_left = 5
		csb.content_margin_right = 5
		csb.content_margin_top = 3
		csb.content_margin_bottom = 3
		card.add_theme_stylebox_override("panel", csb)
		grid.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		card.add_child(cvb)

		var hdr := HBoxContainer.new()
		cvb.add_child(hdr)

		var nm := Label.new()
		nm.text = str(short_titles.get(aid, aid.to_upper()))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_override("font", fnt)
		nm.add_theme_font_size_override("font_size", 8)
		nm.add_theme_color_override("font_color", Color("#FFE28A"))
		hdr.add_child(nm)

		var pitch_lbl := Label.new()
		pitch_lbl.text = "%.2fx" % float(arch.get("voice_blip_pitch", 1.0))
		pitch_lbl.add_theme_font_override("font", fnt)
		pitch_lbl.add_theme_font_size_override("font_size", 8)
		pitch_lbl.add_theme_color_override("font_color", Color("#7CCEFF"))
		hdr.add_child(pitch_lbl)

		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 3)
		cvb.add_child(row)

		# Overworld front idle sprite (cropped from col 0, row 0 of 320x320 walk sheet)
		var sp_frame := PanelContainer.new()
		sp_frame.custom_minimum_size = Vector2(32.0, 32.0)
		sp_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var sfsb := StyleBoxFlat.new()
		sfsb.bg_color = Color("#1F242E")
		sfsb.border_color = Color("#F4A236")
		sfsb.anti_aliasing = false
		sfsb.set_border_width_all(1)
		sfsb.set_content_margin_all(1)
		sp_frame.add_theme_stylebox_override("panel", sfsb)
		row.add_child(sp_frame)

		var walk_tex := BW2CharacterSprite.load_sheet(str(arch.get("overworld_sprite_frames", "")))
		var at := AtlasTexture.new()
		if walk_tex != null:
			at.atlas = walk_tex
			at.region = Rect2(0.0, 0.0, float(walk_tex.get_width()) * 0.25, float(walk_tex.get_height()) * 0.25)
		var sp_rect := TextureRect.new()
		sp_rect.texture = at
		sp_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp_rect.custom_minimum_size = Vector2(28.0, 28.0)
		sp_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp_frame.add_child(sp_rect)

		# 4 Expression Portraits (Neutral, Happy, Surprised, Angry)
		for mood in CharacterArchetypeRegistry.VALID_MOODS:
			var pf := PanelContainer.new()
			pf.custom_minimum_size = Vector2(30.0, 32.0)
			pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var pfsb := StyleBoxFlat.new()
			pfsb.bg_color = Color("#1B1D24")
			pfsb.border_color = Color("#8C6239") if mood == "neutral" else Color("#4E3C2A")
			pfsb.anti_aliasing = false
			pfsb.set_border_width_all(1)
			pfsb.set_content_margin_all(1)
			pf.add_theme_stylebox_override("panel", pfsb)
			row.add_child(pf)

			var pr := TextureRect.new()
			pr.texture = CharacterArchetypeRegistry.load_portrait(aid, mood)
			pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pr.custom_minimum_size = Vector2(28.0, 28.0)
			pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pf.add_child(pr)

	return layer

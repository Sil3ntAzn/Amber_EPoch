extends Node

## Verification & Visual Lock-In Suite for the Universal Infinite Fusion Sprite Pipeline (Request #80)
## Captures:
##   - _visual_check/89a_fuse_crucible_if_alts.png   (FuseCrucibleUI carved-bronze < / > custom alt cycler)
##   - _visual_check/89b_summary_if_alt_cycler.png   (SummaryUI carved-bronze < / > custom alt cycler + persistence)
##   - _visual_check/89c_if_sprite_showcase_grid.png (Live SpriteRegistry sprites + 32x32 icons + Shiny + Triples)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"

var _checks_passed: int = 0
var _checks_failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_checks_passed += 1
		print("[PASS] %s" % label)
	else:
		_checks_failed += 1
		push_error("[FAIL] %s" % label)
		print("[FAIL] %s" % label)


func _lowest_opaque_y(img: Image) -> int:
	if img == null or img.is_empty():
		return -1
	var max_y := -1
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a8 > 16:
				max_y = y
	return max_y


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	print("=== VERIFY UNIVERSAL IF SPRITE PIPELINE (89) ===")

	# 1. BootValidator (0 errors, including _audit_if_sprite_pipeline across all 398 PNGs + Lossless .import)
	var bv_report: Dictionary = BootValidator.last_report
	if bv_report.is_empty():
		bv_report = BootValidator.run_validation(false)
	var bv_errs: Array = bv_report.get("errors", []) as Array
	_assert(bv_errs.is_empty(), "BootValidator 0 errors (%d checks)" % int(bv_report.get("checks_run", 0)))
	if not bv_errs.is_empty():
		for e in bv_errs.slice(0, 10):
			print("  BV_ERR: %s" % str(e))

	# 2. Manifest Counts & SpriteRegistry Resolution
	SpriteRegistry.ensure_loaded()
	var counts := SpriteRegistry.get_manifest_counts()
	_assert(int(counts.get("base", 0)) >= 100, "Manifest base count=%d (>=100)" % int(counts.get("base", 0)))
	_assert(int(counts.get("fusions", 0)) >= 30, "Manifest fusions count=%d (>=30)" % int(counts.get("fusions", 0)))
	_assert(int(counts.get("triples", 0)) == 8, "Manifest triples count=%d (==8)" % int(counts.get("triples", 0)))
	_assert(int(counts.get("custom_alts", 0)) >= 50, "Manifest custom_alts count=%d (>=50)" % int(counts.get("custom_alts", 0)))
	_assert(int(counts.get("menu_icons", 0)) >= 140, "Manifest menu_icons count=%d (>=140)" % int(counts.get("menu_icons", 0)))

	# 3. Pixel-Grid Normalization Checks (96x96 base/fusion, 128x128 triple, 4px bottom anchor, 32x32 menu icon)
	var base_tex := SpriteRegistry.get_battle_sprite("charizard", 0, false)
	_assert(base_tex != null and base_tex.get_width() == 96 and base_tex.get_height() == 96, "Base 'charizard' is 96x96")
	if base_tex != null:
		var base_low := _lowest_opaque_y(base_tex.get_image())
		_assert(base_low == 91, "Base 'charizard' lowest opaque y=%d (expected 91 = 4px bottom margin)" % base_low)

	var base_ico := SpriteRegistry.get_menu_icon("charizard", 0)
	_assert(base_ico != null and base_ico.get_width() == 32 and base_ico.get_height() == 32, "Base 'charizard' menu icon is 32x32")

	var fus_alts := SpriteRegistry.get_alt_count("charizard.pikachu")
	_assert(fus_alts == 5, "Fusion 'charizard.pikachu' has 5 variants (STD + a/b/c/d), got %d" % fus_alts)
	var seen_paths: Dictionary = {}
	for ai in range(fus_alts):
		var ft := SpriteRegistry.get_battle_sprite("charizard.pikachu", ai, false)
		var fp := SpriteRegistry.get_battle_sprite_path("charizard.pikachu", ai, false)
		_assert(ft != null and ft.get_width() == 96 and ft.get_height() == 96, "Fusion 'charizard.pikachu' alt %d is 96x96 (%s)" % [ai, fp.get_file()])
		if ft != null:
			var low_y := _lowest_opaque_y(ft.get_image())
			_assert(low_y == 91, "Fusion 'charizard.pikachu' alt %d lowest opaque y=%d (4px margin)" % [ai, low_y])
		seen_paths[fp] = true
	_assert(seen_paths.size() == 5, "All 5 'charizard.pikachu' alt sprite paths are distinct")

	var tri_tex := SpriteRegistry.get_battle_sprite("zekyushiram", 0, false)
	_assert(tri_tex != null and tri_tex.get_width() == 128 and tri_tex.get_height() == 128, "Triple 'zekyushiram' preserves 128x128 boss canvas")
	if tri_tex != null:
		var t_low := _lowest_opaque_y(tri_tex.get_image())
		_assert(t_low == 123, "Triple 'zekyushiram' lowest opaque y=%d (expected 123 = 4px bottom margin)" % t_low)
	var tri_ico := SpriteRegistry.get_menu_icon("zekyushiram", 0)
	_assert(tri_ico != null and tri_ico.get_width() == 32 and tri_ico.get_height() == 32, "Triple 'zekyushiram' menu icon is 32x32")

	# 4. CreatureInstance.sprite_alt_index & Shiny Presentation Verification
	var probe_dict := {
		"species_id": "charizard_pikachu",
		"is_fused": true,
		"head_species_id": "charizard",
		"body_species_id": "pikachu",
		"sprite_alt_index": 3,
		"is_shiny": true,
		"level": 50,
	}
	var ci := CreatureInstance.from_dict(probe_dict)
	_assert(ci.sprite_alt_index == 3, "CreatureInstance.from_dict reads sprite_alt_index=3")
	var roundtrip := ci.to_dict(probe_dict)
	_assert(int(roundtrip.get("sprite_alt_index", -1)) == 3 and int(roundtrip.get("fusion_sprite_index", -1)) == 3, "CreatureInstance.to_dict persists sprite_alt_index & fusion_sprite_index=3")

	var shiny_probe := TextureRect.new()
	add_child(shiny_probe)
	var sr_apply := SpriteRegistry.apply_battle_sprite(shiny_probe, probe_dict, -1, true)
	_assert(bool(sr_apply.get("ok", false)) and shiny_probe.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "SpriteRegistry.apply_battle_sprite enforces TEXTURE_FILTER_NEAREST")
	_assert(shiny_probe.material is ShaderMaterial, "Shiny IF fusion applies deterministic ShinyVisuals 2D shader")
	shiny_probe.queue_free()

	# 5. Live FuseCrucibleUI Verification + Capture 89a
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("charizard", 48))
	GameState.party.append(GameState.create_creature("pikachu", 46))
	GameState.party.append(GameState.create_creature("mewtwo", 65))
	GameState.party.append(GameState.create_creature("kyogre", 70))
	GameState.party.append(GameState.create_creature("groudon", 70))

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#121318")
	add_child(bg)

	var crucible := FuseCruciblePopup.new()
	add_child(crucible)
	await get_tree().process_frame
	await get_tree().process_frame

	var fwd_row := crucible.find_child("FwdAltCyclerRow", true, false) as PanelContainer
	var rev_row := crucible.find_child("RevAltCyclerRow", true, false) as PanelContainer
	_assert(fwd_row != null and fwd_row.visible, "FuseCrucibleUI shows carved-bronze FwdAltCyclerRow for charizard.pikachu")
	_assert(rev_row != null, "FuseCrucibleUI builds RevAltCyclerRow")
	var fwd_sb := fwd_row.get_theme_stylebox("panel") if fwd_row != null else null
	_assert(fwd_sb is StyleBoxTexture, "FuseCrucibleUI alt cycler uses Paleo-Tech 9-slice StyleBoxTexture (zero StyleBoxFlat)")

	var f_alt_1 := crucible.cycle_forward_alt(1)
	_assert(f_alt_1 == 1, "FuseCrucibleUI cycle_forward_alt(+1) -> index 1 (ALT A)")
	var fwd_lbl := crucible.find_child("FwdAltLabel", true, false) as Label
	_assert(fwd_lbl != null and fwd_lbl.text == "ALT A (2/5)", "FuseCrucibleUI FwdAltLabel reads 'ALT A (2/5)' (got '%s')" % (fwd_lbl.text if fwd_lbl else ""))
	await get_tree().process_frame
	await get_tree().process_frame
	await _save_capture("%s/89a_fuse_crucible_if_alts.png" % OUT_DIR)

	# Splice Forward (charizard.pikachu with alt index 1) and verify sprite_alt_index persistence!
	var splice_res := crucible.confirm_fusion(false, false)
	_assert(bool(splice_res.get("ok", false)), "FuseCrucibleUI confirm_fusion succeeded")
	# Hide any medal unlock toast layer attached to root during automated visual capture so 89b/89c stay unobstructed
	for ch in get_tree().root.get_children():
		if ch is CanvasLayer and (ch.name.contains("Medal") or (ch as CanvasLayer).layer >= 100):
			(ch as CanvasLayer).visible = false
	var fused_party_idx := int(splice_res.get("party_index", 0))
	var fused_mon: Dictionary = GameState.party[fused_party_idx]
	_assert(int(fused_mon.get("sprite_alt_index", -1)) == 1, "Spliced fusion persisted sprite_alt_index=1 onto GameState.party")
	crucible.close_popup()
	await get_tree().process_frame
	await get_tree().process_frame

	# 6. Live SummaryUI Carved-Bronze < / > Alt Cycler Verification + Capture 89b
	var summary := CreatureSummaryPopup.new()
	summary.setup(fused_party_idx, MesozoicUIStyle.get_pixel_font(), false, false)
	add_child(summary)
	await get_tree().process_frame
	await get_tree().process_frame

	var sum_cycler := summary.find_child("SummarySpriteAltCycler", true, false) as PanelContainer
	_assert(sum_cycler != null and sum_cycler.visible, "SummaryUI shows carved-bronze SummarySpriteAltCycler for multi-alt fusion")
	var sum_sb := sum_cycler.get_theme_stylebox("panel") if sum_cycler != null else null
	_assert(sum_sb is StyleBoxTexture, "SummaryUI alt cycler uses Paleo-Tech 9-slice StyleBoxTexture (zero StyleBoxFlat)")

	var sum_next_alt := summary.cycle_sprite_alt(1)
	_assert(sum_next_alt == 2, "SummaryUI cycle_sprite_alt(+1) -> index 2 (ALT B)")
	_assert(int(GameState.party[fused_party_idx].get("sprite_alt_index", -1)) == 2, "SummaryUI persisted sprite_alt_index=2 back to GameState.party")
	var sum_lbl := summary.find_child("SummaryAltLabel", true, false) as Label
	_assert(sum_lbl != null and sum_lbl.text == "ALT B (3/5)", "SummaryUI SummaryAltLabel reads 'ALT B (3/5)' (got '%s')" % (sum_lbl.text if sum_lbl else ""))
	await get_tree().process_frame
	await get_tree().process_frame
	await _save_capture("%s/89b_summary_if_alt_cycler.png" % OUT_DIR)

	summary.close_popup()
	await get_tree().process_frame
	await get_tree().process_frame

	# 7. Verify PartyMenu, AmberBoxUI, PaleodexUI icon/sprite resolution + Capture 89c Showcase Grid
	GameState.storage_box.clear()
	var box_fusion := GameState.party[fused_party_idx].duplicate(true)
	box_fusion["is_shiny"] = true
	GameState.storage_box.append(box_fusion)
	GameState.storage_box.append(GameState.create_creature("mewtwo", 70))

	# Test PartyMenu & AmberBoxUI icon helper directly via FusionSpriteBuilder.apply_creature_icon (the exact call used by both menus)
	var icon_probe := TextureRect.new()
	add_child(icon_probe)
	var party_ico_vis := FusionSpriteBuilder.apply_creature_icon(icon_probe, GameState.party[fused_party_idx])
	_assert(bool(party_ico_vis.get("from_if_manifest", false)) and icon_probe.texture != null and icon_probe.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "PartyMenu/AmberBoxUI apply_creature_icon resolves via SpriteRegistry manifest + NEAREST")
	var base_ico_vis := FusionSpriteBuilder.apply_creature_icon(icon_probe, GameState.storage_box[1])
	_assert(bool(base_ico_vis.get("from_if_manifest", false)) and icon_probe.texture != null and icon_probe.texture.get_width() == icon_probe.texture.get_height() and icon_probe.texture.get_width() >= 32, "PartyMenu/AmberBoxUI unfused IF species resolves square full-body icon via SpriteRegistry")
	icon_probe.queue_free()

	# Build Showcase Grid Capture (89c): Alts 0..3 + Shiny Fusion + 32x32 Icons + Base + 128x128 Triples
	var showcase := _build_showcase_grid()
	add_child(showcase)
	await get_tree().process_frame
	await get_tree().process_frame
	await _save_capture("%s/89c_if_sprite_showcase_grid.png" % OUT_DIR)

	print("=== SUMMARY: PASSED=%d FAILED=%d ===" % [_checks_passed, _checks_failed])
	get_tree().quit(0 if _checks_failed == 0 else 1)


func _build_showcase_grid() -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 90
	var font := MesozoicUIStyle.get_pixel_font()

	var root := CenterContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cl.add_child(root)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(368.0, 224.0)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	root.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	frame.add_child(vb)

	var hdr := Label.new()
	hdr.text = "UNIVERSAL INFINITE FUSION SPRITE PIPELINE — SPRITEREGISTRY"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", font)
	hdr.add_theme_font_size_override("font_size", 7)
	hdr.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	vb.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	var specs: Array[Dictionary] = [
		{ "id": "charizard.pikachu", "alt": 0, "shiny": false, "icon": false, "lbl": "2-WAY STD" },
		{ "id": "charizard.pikachu", "alt": 1, "shiny": false, "icon": false, "lbl": "ALT A (2/5)" },
		{ "id": "charizard.pikachu", "alt": 2, "shiny": false, "icon": false, "lbl": "ALT B (3/5)" },
		{ "id": "charizard.pikachu", "alt": 3, "shiny": false, "icon": false, "lbl": "ALT C (4/5)" },
		{ "id": "charizard.pikachu", "alt": 1, "shiny": true,  "icon": false, "lbl": "SHINY ALT A" },
		{ "id": "mewtwo.charizard",  "alt": 0, "shiny": false, "icon": false, "lbl": "MEW-ZARD" },
		{ "id": "kyogre.groudon",    "alt": 2, "shiny": false, "icon": false, "lbl": "KYO-DON B" },
		{ "id": "zekyushiram",       "alt": 0, "shiny": false, "icon": false, "lbl": "TRIPLE 128" },
		{ "id": "kyodonquaza",       "alt": 0, "shiny": true,  "icon": false, "lbl": "SHINY TRI" },
		{ "id": "charizard",         "alt": 0, "shiny": false, "icon": true,  "lbl": "32px ICONS" },
	]

	for sp in specs:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 3.0, 3.0, 3.0))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 2)
		card.add_child(cv)

		if bool(sp["icon"]):
			var ico_grid := GridContainer.new()
			ico_grid.columns = 2
			ico_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ico_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ico_grid.add_theme_constant_override("h_separation", 2)
			ico_grid.add_theme_constant_override("v_separation", 2)
			cv.add_child(ico_grid)
			for ik in ["charizard", "charizard.pikachu", "zekyushiram", "mewtwo.charizard"]:
				var ir := TextureRect.new()
				ir.custom_minimum_size = Vector2(24.0, 24.0)
				ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				SpriteRegistry.apply_menu_icon(ir, ik)
				ico_grid.add_child(ir)
		else:
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(54.0, 54.0)
			tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			SpriteRegistry.apply_battle_sprite(tr, str(sp["id"]), int(sp["alt"]), bool(sp["shiny"]))
			cv.add_child(tr)

		var lbl := Label.new()
		lbl.text = str(sp["lbl"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", 5)
		lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_GOLD if bool(sp["shiny"]) else MesozoicUIStyle.COL_CREAM_TEXT)
		cv.add_child(lbl)

	return cl


func _save_capture(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		var err := img.save_png(abs_path)
		_assert(err == OK, "Saved capture: %s" % abs_path.get_file())

extends Node

## Verification & Carved-Bronze Contact Sheet Showcase for the 8 Ported
## Pokémon Infinite Fusion Triple Fusion Sprites (res://tools/verify_triple_fusions_85e.gd).
## Captures:
##   - D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\85e_triple_fusions_if_sprites.png

const CAPTURE_85E: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/85e_triple_fusions_if_sprites.png"

const TRIPLE_ORDER: PackedStringArray = [
	"zekyushiram",
	"zapmolcuno",
	"paldiatina",
	"kyodonquaza",
	"enraicune",
	"regiregi",
	"mewdeosect",
	"mewlebichi",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		_failures.append(msg)
		push_error("  [FAIL] %s" % msg)
		print("  [FAIL] %s" % msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("======================================================================")
	print("[IF TRIPLE FUSION SPRITE PORT VERIFICATION] Starting Audit & 85e Capture...")
	print("======================================================================")

	# 1. BootValidator (0 errors, including _audit_triple_fusion_sprites!)
	var bv := get_tree().root.get_node_or_null("BootValidator")
	var bv_ok := false
	if bv != null and bv.has_method("run_validation"):
		var rep: Dictionary = bv.call("run_validation") as Dictionary
		var errs: Array = rep.get("errors", []) as Array
		bv_ok = errs.is_empty()
		_chk(bv_ok, "BootValidator passes with 0 errors (%d checks, %d errors)" % [int(rep.get("checks_run", 0)), errs.size()])
		for e in errs:
			print("    BV_ERR: %s" % str(e))
	else:
		_chk(false, "BootValidator autoload available")

	# 2. Verify all 8 entries in triple_fusions.json, TriCoreRegistry, FusionSpriteBuilder & Icons
	TriCoreRegistry.reload_if_triple_registry()
	var reg := TriCoreRegistry.get_if_triple_registry()
	_chk(reg.size() >= 8, "data/triple_fusions.json loads all 8 official Infinite Fusion Triple Fusions (found %d)" % reg.size())

	var all_sprites_ok := true
	var all_icons_ok := true
	var all_shiny_ok := true
	var all_imports_ok := true

	for tid in TRIPLE_ORDER:
		var ed: Dictionary = reg.get(tid, {}) as Dictionary
		var parents: Array = ed.get("parents", []) as Array
		var trio := TriCoreRegistry.find_trio(parents)
		var sp_path := str(ed.get("sprite_path", ""))
		var ic_path := str(ed.get("icon_path", ""))

		var vis_norm := FusionSpriteBuilder.build_triple_fusion_visual(parents, false, 0, false)
		var tex_n: Texture2D = vis_norm.get("texture") as Texture2D
		var manifest_path := SpriteRegistry.get_battle_sprite_path(tid, 0, false)
		if tex_n == null or manifest_path.is_empty() or str(vis_norm.get("source_path", "")) != manifest_path or str(trio.get("triple_species_id", "")) != tid or not ResourceLoader.exists(sp_path):
			all_sprites_ok = false
			print("    SPRITE_FAIL: %s -> got %s (trio=%s)" % [tid, str(vis_norm.get("source_path", "")), str(trio.get("triple_species_id", ""))])

		var vis_sh := FusionSpriteBuilder.build_triple_fusion_visual(parents, true, 0, false)
		var has_sh_tex_or_mat := (vis_sh.get("material") is ShaderMaterial) or bool(vis_sh.get("uses_dedicated_shiny", false))
		if not has_sh_tex_or_mat:
			all_shiny_ok = false
			print("    SHINY_FAIL: %s missing shiny PNG or nearest-neighbor shader" % tid)

		var probe_ic := TextureRect.new()
		var ic_vis := FusionSpriteBuilder.apply_creature_icon(probe_ic, { "is_triple_fused": true, "triple_species_ids": parents, "is_shiny": false })
		var ic_tex := probe_ic.texture
		# Menu thumbnails are 32px. Party slots use the padded full silhouette at native resolution.
		var thumbnail := SpriteRegistry.get_menu_icon(tid)
		var legacy_icon := load(ic_path) as Texture2D
		var bounds := ic_tex.get_image().get_used_rect() if ic_tex != null else Rect2i()
		if (thumbnail == null or thumbnail.get_size() != Vector2(32, 32)
				or legacy_icon == null or legacy_icon.get_size() != Vector2(32, 32)
				or ic_tex == null or ic_tex.get_width() != ic_tex.get_height()
				or not bounds.has_area() or bounds.position.x < 1 or bounds.position.y < 1
				or bounds.end.x >= ic_tex.get_width() or bounds.end.y >= ic_tex.get_height()
				or probe_ic.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST
				or str(ic_vis.get("source_path", "")) != tid):
			all_icons_ok = false
			print("    ICON_FAIL: %s size=%s path=%s" % [tid, str(ic_tex.get_size() if ic_tex else Vector2.ZERO), str(ic_vis.get("source_path", ""))])
		probe_ic.free()

		var check_paths: Array[String] = [sp_path, ic_path]
		for p in check_paths:
			var imp: String = p + ".import"
			if not FileAccess.file_exists(imp):
				all_imports_ok = false
			else:
				var raw_i := FileAccess.get_file_as_string(imp)
				if not raw_i.contains("compress/mode=0") or not raw_i.contains("mipmaps/generate=false") or not raw_i.contains("process/fix_alpha_border=false"):
					all_imports_ok = false

	_chk(all_sprites_ok, "All 8 IF Triple Fusions resolve to registered manifest sprites and retain fallback assets")
	_chk(all_icons_ok, "All 8 IF Triple Fusions have 32x32 thumbnails and padded nearest-filtered party/box icons")
	_chk(all_shiny_ok, "All 8 IF Triple Fusions bind shiny sprite or nearest-neighbor ShinyVisuals palette-shift shader")
	_chk(all_imports_ok, "All 16 ported PNGs enforce Lossless compress/mode=0, mipmaps/generate=false & process/fix_alpha_border=false")
	_chk(FileAccess.file_exists("res://CREDITS.md") and FileAccess.get_file_as_string("res://CREDITS.md").contains("## Triple Fusion Sprites (Pokémon Infinite Fusion)"), "CREDITS.md contains Triple Fusion Sprites artist attribution section")

	# 3. Verify FuseCruciblePopup renders ported Triple Fusion at TEXTURE_FILTER_NEAREST
	var orig_party: Array = GameState.party.duplicate(true)
	var orig_tri_flag := bool(GameState.get_flag("tricore_splicer_unlocked", false))
	GameState.set_flag("tricore_splicer_unlocked", true, false)
	GameState.party = [
		GameState.create_creature("articuno", 70),
		GameState.create_creature("zapdos", 70),
		GameState.create_creature("moltres", 70),
	]
	var crucible := FuseCruciblePopup.new()
	add_child(crucible)
	crucible.set_mode("tricore")
	crucible.auto_select_valid_trio()
	await get_tree().process_frame
	var tri_sp_node: TextureRect = crucible.get("_tri_sprite") as TextureRect
	_chk(is_instance_valid(tri_sp_node) and tri_sp_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and tri_sp_node.texture != null, "FuseCruciblePopup renders Zapmolcuno at TEXTURE_FILTER_NEAREST")
	crucible.queue_free()
	GameState.party = orig_party
	GameState.set_flag("tricore_splicer_unlocked", orig_tri_flag, false)
	await get_tree().process_frame

	# 4. Build & Capture 85e Carved-Bronze Nearest-Neighbor Showcase Contact Sheet (1152x720!)
	var ui := _build_showcase_canvas(reg)
	add_child(ui)
	for _f in range(10):
		await get_tree().process_frame

	var vp_img := get_viewport().get_texture().get_image()
	if vp_img != null:
		vp_img.save_png(CAPTURE_85E)
	_chk(FileAccess.file_exists(CAPTURE_85E), "Saved crisp nearest-neighbor contact sheet to 85e_triple_fusions_if_sprites.png")
	ui.queue_free()
	await get_tree().process_frame

	print("======================================================================")
	print("[IF TRIPLE FUSION SPRITES SUMMARY] PASSED: %d | FAILED: %d" % [_passed, _failed])
	print("======================================================================")
	if _failed > 0:
		for f in _failures:
			print("  FAILED: %s" % f)
		get_tree().quit(1)
	else:
		print("[IF TRIPLE FUSION SPRITES] ALL CHECKS PASSED (0 errors)!")
		get_tree().quit(0)


func _build_showcase_canvas(reg: Dictionary) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 50
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cl.add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#121319")
	root.add_child(bg)

	var outer := PanelContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 4.0
	outer.offset_top = 4.0
	outer.offset_right = -4.0
	outer.offset_bottom = -4.0
	outer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outer.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
	root.add_child(outer)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	outer.add_child(vb)

	# Header Bar
	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 2.0, 6.0, 2.0))
	vb.add_child(hdr)

	var hdr_hb := HBoxContainer.new()
	hdr.add_child(hdr_hb)
	var title_l := _lbl("POKÉMON INFINITE FUSION · 8 TRIPLE FUSIONS (NEAREST / LOSSLESS)", 6, Color("#FFF2B8"))
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(title_l)
	hdr_hb.add_child(_lbl("FLOOR: 4PX · 32X32 ICONS · SHINY SHADER", 5, Color("#62ECFF"), HORIZONTAL_ALIGNMENT_RIGHT))

	# 4x2 Card Grid (all 8 Triple Fusions!)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	var sb_card := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 4.0, 3.0, 4.0, 3.0)
	var sb_bezel := MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0)
	var sb_pill := MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0)

	for tid in TRIPLE_ORDER:
		var ed: Dictionary = reg.get(tid, {}) as Dictionary
		var parents: Array = ed.get("parents", []) as Array
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.add_theme_stylebox_override("panel", sb_card.duplicate())
		grid.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		card.add_child(cvb)

		# Top Name + Canvas Size Row
		var top_hb := HBoxContainer.new()
		top_hb.add_theme_constant_override("separation", 2)
		cvb.add_child(top_hb)
		var nm_l := _lbl(str(ed.get("display_name", tid)).to_upper(), 6, Color("#FFF2B8"))
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_hb.add_child(nm_l)
		var cs: Array = ed.get("canvas_size", [96, 96]) as Array
		top_hb.add_child(_lbl("%dPX" % int(cs[0]), 5, Color("#62ECFF"), HORIZONTAL_ALIGNMENT_RIGHT))

		# Middle Sprite Stage: Full Ported Sprite + Right Column (32x32 Icon + Shiny Shader Mini!)
		var mid_hb := HBoxContainer.new()
		mid_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid_hb.add_theme_constant_override("separation", 3)
		cvb.add_child(mid_hb)

		var stage_p := PanelContainer.new()
		stage_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stage_p.add_theme_stylebox_override("panel", sb_bezel.duplicate())
		mid_hb.add_child(stage_p)

		var sp_stack := Control.new()
		sp_stack.set_anchors_preset(Control.PRESET_FULL_RECT)
		sp_stack.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stage_p.add_child(sp_stack)

		var floor_line := ColorRect.new()
		floor_line.anchor_left = 0.08
		floor_line.anchor_right = 0.92
		floor_line.anchor_top = 0.92
		floor_line.anchor_bottom = 0.95
		floor_line.color = Color("#F4A236", 0.42)
		sp_stack.add_child(floor_line)

		var sp_rect := TextureRect.new()
		sp_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		sp_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_triple_fusion_visual(sp_rect, parents, false, 0, false)
		sp_stack.add_child(sp_rect)

		# Right side mini-column: 32x32 Menu Icon + Shiny Shader Preview
		var side_vb := VBoxContainer.new()
		side_vb.custom_minimum_size = Vector2(28.0, 0.0)
		side_vb.add_theme_constant_override("separation", 2)
		mid_hb.add_child(side_vb)

		var ico_box := PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(26.0, 26.0)
		ico_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico_box.add_theme_stylebox_override("panel", sb_pill.duplicate())
		side_vb.add_child(ico_box)
		var ico_r := TextureRect.new()
		ico_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		ico_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_creature_icon(ico_r, { "is_triple_fused": true, "triple_species_ids": parents, "is_shiny": false })
		ico_box.add_child(ico_r)

		var sh_box := PanelContainer.new()
		sh_box.custom_minimum_size = Vector2(26.0, 26.0)
		sh_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh_box.add_theme_stylebox_override("panel", sb_pill.duplicate())
		side_vb.add_child(sh_box)
		var sh_r := TextureRect.new()
		sh_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		sh_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sh_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_triple_fusion_visual(sh_r, parents, true, 0, false)
		sh_box.add_child(sh_r)
		var star_l := _lbl("✦", 5, ShinyVisuals.SHINY_GOLD_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
		star_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		sh_box.add_child(star_l)

		# Footer: Artist Attribution
		var art_raw := str(ed.get("artist", "IF Community"))
		if art_raw.begins_with("Pokémon Infinite Fusion"):
			art_raw = "IF Community"
		elif art_raw.length() > 16:
			art_raw = art_raw.split("&")[0].strip_edges() + " & al."
		var art_l := _lbl("BY %s" % art_raw.to_upper(), 4, Color("#D4C2A2"))
		art_l.clip_text = true
		cvb.add_child(art_l)

	return cl


func _lbl(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pf := MesozoicUIStyle.get_pixel_font()
	if pf != null:
		l.add_theme_font_override("font", pf)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l

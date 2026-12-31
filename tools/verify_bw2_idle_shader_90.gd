extends Node

## Verification & Visual Lock-In for BW2 Pixel-Stepped Idle Animation Shader (90)
## Captures: _visual_check/90a_bw2_stepped_idle_shader.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/90b_unified_bw2_shiny_sheen.png"

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		push_error("[FAIL] %s" % msg)
		print("[FAIL] %s" % msg)


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	print("=== VERIFY BW2 STEPPED IDLE SHADER (90) ===")

	var bv: Dictionary = BootValidator.last_report
	if bv.is_empty():
		bv = BootValidator.run_validation(false)
	var errs: Array = bv.get("errors", []) as Array
	_assert(errs.is_empty(), "BootValidator 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# 1. Verify shader resources & motion-mode classifications
	_assert(SpriteIdleAnimator.get_shader_2d() != null, "bw2_sprite_idle_2d.gdshader loaded")
	_assert(SpriteIdleAnimator.classify_motion_mode("charizard.pikachu") == SpriteIdleAnimator.MotionMode.GROUNDED_BREATHING, "charizard.pikachu -> GROUNDED_BREATHING (0)")
	_assert(SpriteIdleAnimator.classify_motion_mode("pikachu.charizard") == SpriteIdleAnimator.MotionMode.WING_FLAP, "pikachu.charizard -> WING_FLAP (1)")
	_assert(SpriteIdleAnimator.classify_motion_mode("zapmolcuno") == SpriteIdleAnimator.MotionMode.WING_FLAP, "zapmolcuno -> WING_FLAP (1)")
	_assert(SpriteIdleAnimator.classify_motion_mode("mewtwo") == SpriteIdleAnimator.MotionMode.LEVITATE_HOVER, "mewtwo -> LEVITATE_HOVER (2)")
	_assert(SpriteIdleAnimator.classify_motion_mode("paldiatina") == SpriteIdleAnimator.MotionMode.LEVITATE_HOVER, "paldiatina -> LEVITATE_HOVER (2)")
	_assert(SpriteIdleAnimator.classify_motion_mode("zekyushiram") == SpriteIdleAnimator.MotionMode.GROUNDED_BREATHING, "zekyushiram -> GROUNDED_BREATHING (0)")

	# 2. Verify Unified bw2_pixel_idle.gdshader Shiny + Stepped Idle + Sheen Sweep on 2D & 3D
	var sh_probe := TextureRect.new()
	add_child(sh_probe)
	SpriteRegistry.apply_battle_sprite(sh_probe, "charizard.pikachu", 1, true)
	var sh_mat := SpriteIdleAnimator.apply_to_canvas_item(sh_probe, "charizard.pikachu", 0.5)
	_assert(sh_mat != null and sh_mat.shader == SpriteIdleAnimator.get_shader_2d(), "Shiny sprite migrates cleanly onto unified bw2_pixel_idle.gdshader")
	_assert(bool(sh_mat.get_shader_parameter("is_shiny")), "Unified shader enables is_shiny=true")
	_assert(is_equal_approx(float(sh_mat.get_shader_parameter("strength_px")), 1.0), "Shiny sprite receives strength_px=1.0")
	SpriteIdleAnimator.set_hit_flash(sh_probe, 0.75)
	_assert(is_equal_approx(float(sh_mat.get_shader_parameter("hit_flash")), 0.75), "set_hit_flash drives hit_flash=0.75 cleanly")
	sh_probe.queue_free()

	var sp3d := Sprite3D.new()
	add_child(sp3d)
	var c_tex := SpriteRegistry.get_battle_sprite("pikachu.charizard", 0, false)
	sp3d.texture = c_tex
	var sh3d_ok := ShinyVisuals.apply_to_sprite_3d(sp3d, "pikachu.charizard", true, false)
	_assert(sh3d_ok and sp3d.material_override is ShaderMaterial, "3D ShinyPaletteSwap material created")
	if sp3d.material_override is ShaderMaterial:
		var m3 := sp3d.material_override as ShaderMaterial
		SpriteIdleAnimator.apply_to_3d_material(m3, "pikachu.charizard", 0.5)
		_assert(int(m3.get_shader_parameter("motion_mode")) == 1, "3D ShinyPaletteSwap receives motion_mode=1 (WING_FLAP)")
		_assert(float(m3.get_shader_parameter("strength_px")) > 0.5, "3D ShinyPaletteSwap receives active strength_px")
	sp3d.queue_free()

	# 3. Verify SummaryUI live integration attaches bw2_sprite_idle_2d.gdshader
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("charizard", 50))
	var sum_ui := CreatureSummaryPopup.new()
	sum_ui.setup(0, MesozoicUIStyle.get_pixel_font(), false, false)
	add_child(sum_ui)
	await get_tree().process_frame
	var sum_spr := sum_ui.find_child("SummarySpriteRect", true, false) as TextureRect
	_assert(sum_spr != null and sum_spr.material is ShaderMaterial, "SummaryUI attaches ShaderMaterial to SummarySpriteRect")
	if sum_spr != null and sum_spr.material is ShaderMaterial:
		var sm_s := sum_spr.material as ShaderMaterial
		_assert(sm_s.shader == SpriteIdleAnimator.get_shader_2d() and int(sm_s.get_shader_parameter("motion_mode")) == 1, "SummaryUI charizard runs bw2_sprite_idle_2d in WING_FLAP mode (1)")
	sum_ui.close_popup()
	await get_tree().process_frame

	# 3b. Verify PixelIdleAnimator node (setup_for_creature, hover shadow tween, overdrive, lunge, hit recoil)
	var p_spr := Sprite2D.new()
	p_spr.texture = SpriteRegistry.get_battle_sprite("mewtwo", 0, false)
	p_spr.position = Vector2(120, 120)
	var p_shad := Sprite2D.new()
	var p_vfx := ShinySparkleVFX.new()
	var pia := PixelIdleAnimator.new()
	pia.sprite = p_spr
	pia.shadow_sprite = p_shad
	pia.shiny_vfx = p_vfx
	add_child(p_spr)
	add_child(p_shad)
	add_child(p_vfx)
	add_child(pia)
	var psych_types: Array[String] = ["Psychic"]
	pia.setup_for_creature(psych_types, true, -1, true, "mewtwo")
	_assert(p_spr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "PixelIdleAnimator enforces TEXTURE_FILTER_NEAREST")
	var pia_mat := p_spr.material as ShaderMaterial
	_assert(pia_mat != null and pia_mat.shader == PixelIdleAnimator.IDLE_SHADER, "PixelIdleAnimator binds bw2_pixel_idle.gdshader")
	_assert(bool(pia_mat.get_shader_parameter("is_shiny")), "PixelIdleAnimator activates unified is_shiny palette-shift")
	var auto_hue := float(pia_mat.get_shader_parameter("shiny_hue_shift"))
	_assert(auto_hue >= 0.18 and auto_hue <= 0.82, "PixelIdleAnimator deterministic hue shift in [0.18, 0.82] (got %.2f)" % auto_hue)
	_assert(p_vfx._ambient_particles.emitting and p_vfx._burst_particles.emitting, "PixelIdleAnimator set_shiny(true) triggers shiny_vfx entry burst + ambient twinkles")
	pia.set_shiny(true, "mewtwo", 0.42)
	_assert(is_equal_approx(float(pia_mat.get_shader_parameter("shiny_hue_shift")), 0.42), "PixelIdleAnimator set_shiny custom_hue_shift override=0.42")
	await get_tree().create_timer(0.22).timeout
	var mid_sheen := float(pia_mat.get_shader_parameter("sheen_progress"))
	_assert(mid_sheen > -0.15 and mid_sheen < 1.35, "PixelIdleAnimator set_shiny animates sheen_progress -0.2->1.3 (mid=%.2f)" % mid_sheen)
	pia.set_shiny(false, "mewtwo")
	_assert(not bool(pia_mat.get_shader_parameter("is_shiny")) and not p_vfx._ambient_particles.emitting, "PixelIdleAnimator set_shiny(false) disables shader shift & ambient sparkles")
	_assert(int(pia_mat.get_shader_parameter("motion_mode")) == 2 and is_equal_approx(float(pia_mat.get_shader_parameter("strength_px")), 1.5), "PixelIdleAnimator Psychic boss -> mode 2, strength_px=1.5")
	pia.set_overdrive_intensity(true)
	_assert(is_equal_approx(float(pia_mat.get_shader_parameter("speed")), 4.0) and is_equal_approx(float(pia_mat.get_shader_parameter("fps_step")), 12.0), "PixelIdleAnimator set_overdrive_intensity(true) -> speed=4.0, fps_step=12.0")
	pia.set_overdrive_intensity(false)
	_assert(is_equal_approx(float(pia_mat.get_shader_parameter("fps_step")), 8.0), "PixelIdleAnimator set_overdrive_intensity(false) reverts fps_step=8.0")
	pia.play_attack_lunge(Vector2.RIGHT)
	await get_tree().create_timer(0.05).timeout
	_assert(p_spr.position.x > 120.5, "PixelIdleAnimator play_attack_lunge displaces sprite along attack vector")
	pia.play_hit_recoil(1.0)
	_assert(is_equal_approx(float(pia_mat.get_shader_parameter("hit_flash")), 1.0), "PixelIdleAnimator play_hit_recoil triggers hit_flash=1.0")
	await get_tree().create_timer(0.18).timeout
	_assert(is_equal_approx(float(pia_mat.get_shader_parameter("hit_flash")), 0.0), "PixelIdleAnimator play_hit_recoil clears hit_flash=0.0 after flash")
	pia.queue_free()
	p_vfx.queue_free()
	p_spr.queue_free()
	p_shad.queue_free()

	# 3c. Verify ShinySparkleVFX (7x7 pixel star, ambient + burst emitters, live SummaryUI Shiny capture)
	var vfx_probe := ShinySparkleVFX.new()
	add_child(vfx_probe)
	_assert(vfx_probe.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "ShinySparkleVFX enforces TEXTURE_FILTER_NEAREST")
	_assert(vfx_probe._star_tex != null and vfx_probe._star_tex.get_width() == 7 and vfx_probe._star_tex.get_height() == 7, "ShinySparkleVFX builds 7x7 4-point pixel star texture")
	vfx_probe.set_ambient_active(true)
	_assert(vfx_probe._ambient_particles != null and vfx_probe._ambient_particles.emitting, "ShinySparkleVFX set_ambient_active(true) starts ambient twinkles")
	vfx_probe.play_entry_burst()
	_assert(vfx_probe._burst_particles != null and vfx_probe._burst_particles.emitting and vfx_probe._burst_particles.amount == 10, "ShinySparkleVFX play_entry_burst() fires 10-star Gen 5 ring burst")
	vfx_probe.queue_free()

	var shiny_fused := GameState.create_creature("charizard", 50)
	shiny_fused["is_fused"] = true
	shiny_fused["head_species_id"] = "charizard"
	shiny_fused["body_species_id"] = "pikachu"
	shiny_fused["head_id"] = "charizard"
	shiny_fused["body_id"] = "pikachu"
	shiny_fused["display_name"] = "Chariachu"
	shiny_fused["types"] = ["Fire", "Electric"]
	shiny_fused["is_shiny"] = true
	shiny_fused["sprite_alt_index"] = 1
	shiny_fused["fusion_sprite_index"] = 1
	GameState.party.clear()
	GameState.party.append(shiny_fused)
	var sh_sum := CreatureSummaryPopup.new()
	sh_sum.setup(0, MesozoicUIStyle.get_pixel_font(), false, false)
	add_child(sh_sum)
	await get_tree().create_timer(0.22).timeout
	var sum_vfx := sh_sum.find_child("SummaryShinySparkleVFX", true, false) as ShinySparkleVFX
	var ring_min_r := 9999.0
	if sum_vfx != null and sum_vfx._ambient_particles != null:
		for pt in sum_vfx._ambient_particles.emission_points:
			ring_min_r = minf(ring_min_r, (pt * sum_vfx.scale).length())
	_assert(
		sum_vfx != null
		and sum_vfx._ambient_particles.emitting
		and sum_vfx._ambient_particles.emission_shape == CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
		and sum_vfx._burst_particles.emission_shape == CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
		and ring_min_r >= 20.0,
		"SummaryUI ring-frames ShinySparkleVFX outside portrait face (min_screen_r=%.1fpx)" % ring_min_r
	)
	var alt_prev := sh_sum.find_child("SummaryAltPrevBtn", true, false) as Button
	var alt_next := sh_sum.find_child("SummaryAltNextBtn", true, false) as Button
	var prev_sb := alt_prev.get_theme_stylebox("normal") if alt_prev != null else null
	var next_sb := alt_next.get_theme_stylebox("normal") if alt_next != null else null
	_assert(
		prev_sb is StyleBoxFlat and next_sb is StyleBoxFlat
		and int((prev_sb as StyleBoxFlat).border_width_left) == 1
		and is_equal_approx((prev_sb as StyleBoxFlat).content_margin_left, 4.0)
		and int((next_sb as StyleBoxFlat).border_width_left) == 1
		and is_equal_approx((next_sb as StyleBoxFlat).content_margin_left, 4.0),
		"Alt-sprite < / > buttons use clean 1px bronze-bevel StyleBoxFlat with 4px horizontal margin"
	)
	var sh_rel_name := sh_sum.find_child("SummaryHeldRelicName", true, false) as Label
	var sh_rel_foot := sh_sum.find_child("SummaryHeldRelicFooter", true, false) as Label
	_assert(
		sh_rel_name != null and sh_rel_name.text == "NONE — [F] EQUIP" and sh_rel_foot == null,
		"Held Relic box deduplicates copy when unequipped (keeps 'NONE — [F] EQUIP', omits redundant footer)"
	)
	if DisplayServer.get_name() == "headless":
		sh_sum.close_popup()
		await get_tree().process_frame
		print("[SKIP] Viewport captures and pixel comparison require a rendering backend.")
		print("=== SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
		get_tree().quit(0 if _failed == 0 else 1)
		return
	await RenderingServer.frame_post_draw
	var sh_sum_img := get_viewport().get_texture().get_image()
	if sh_sum_img != null:
		var sum_out := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/90c_summary_shiny_sparkles.png"
		_assert(sh_sum_img.save_png(sum_out) == OK, "Saved capture: 90c_summary_shiny_sparkles.png")
	sh_sum.close_popup()
	await get_tree().process_frame

	# 4. Build visual showcase of all 3 motion modes + Shiny + Hit-Flash & verify live pixel displacement
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#121318")
	add_child(bg)

	var grid_info := _build_motion_showcase()
	var mats: Array = grid_info["mats"] as Array
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_a := get_viewport().get_texture().get_image()

	# Step shader phase forward by 0.5 cycle on animated cards and verify crisp pixel motion occurred
	for m in mats:
		var sm := m as ShaderMaterial
		var cur_p := float(sm.get_shader_parameter("phase_offset"))
		sm.set_shader_parameter("phase_offset", cur_p + 0.5)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()

	var diff_px := 0
	if img_a != null and img_b != null:
		for y in range(0, img_a.get_height(), 3):
			for x in range(0, img_a.get_width(), 3):
				if img_a.get_pixel(x, y) != img_b.get_pixel(x, y):
					diff_px += 1
	_assert(diff_px > 40, "Stepped phase advance produced crisp pixel displacement (diff_samples=%d)" % diff_px)

	if img_b != null:
		DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
		var err := img_b.save_png(OUT_PATH)
		_assert(err == OK, "Saved capture: %s" % OUT_PATH.get_file())

	print("=== SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _build_motion_showcase() -> Dictionary:
	var cl := CanvasLayer.new()
	cl.layer = 90
	add_child(cl)
	var font := MesozoicUIStyle.get_pixel_font()
	var mats: Array[ShaderMaterial] = []

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cl.add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(368.0, 224.0)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	center.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	frame.add_child(vb)

	var hdr := Label.new()
	hdr.text = "UNIFIED BW2 PIXEL IDLE + SHINY PALETTE-SHIFT & GOLDEN SHEEN SWEEP"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", font)
	hdr.add_theme_font_size_override("font_size", 6)
	hdr.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	vb.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	var cards: Array[Dictionary] = [
		{ "id": "charizard.pikachu", "alt": 1, "shiny": false, "sheen": -0.5, "flash": 0.0,  "lbl": "NORMAL BREATHE" },
		{ "id": "charizard.pikachu", "alt": 1, "shiny": true,  "sheen": -0.5, "flash": 0.0,  "lbl": "SHINY SHIFT" },
		{ "id": "charizard.pikachu", "alt": 1, "shiny": true,  "sheen": 0.46, "flash": 0.0,  "lbl": "SHINY SHEEN SWEEP" },
		{ "id": "charizard.pikachu", "alt": 2, "shiny": false, "sheen": -0.5, "flash": 0.72, "lbl": "HIT FLASH 72%" },
		{ "id": "pikachu.charizard", "alt": 0, "shiny": true,  "sheen": 0.48, "flash": 0.0,  "lbl": "WING-FLAP + SHEEN" },
		{ "id": "mewtwo",            "alt": 0, "shiny": true,  "sheen": -0.5, "flash": 0.0,  "lbl": "SHINY HOVER" },
		{ "id": "zapmolcuno",        "alt": 0, "shiny": true,  "sheen": -0.5, "flash": 0.0,  "lbl": "SHINY ZAPMOLCUNO" },
		{ "id": "kyodonquaza",       "alt": 0, "shiny": true,  "sheen": 0.45, "flash": 0.0,  "lbl": "BOSS SHINY SHEEN" },
	]

	for c in cards:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 3.0, 4.0, 3.0))
		grid.add_child(p)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 2)
		p.add_child(cv)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(62.0, 62.0)
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		SpriteRegistry.apply_battle_sprite(tr, str(c["id"]), int(c["alt"]), bool(c["shiny"]))
		var sm := SpriteIdleAnimator.apply_to_canvas_item(tr, str(c["id"]), 0.0)
		if sm != null:
			sm.set_shader_parameter("strength_px", 1.5)
			if float(c.get("sheen", -0.5)) > -0.4:
				sm.set_shader_parameter("sheen_progress", float(c["sheen"]))
			mats.append(sm)
		if float(c["flash"]) > 0.01:
			SpriteIdleAnimator.set_hit_flash(tr, float(c["flash"]))
		cv.add_child(tr)

		var l := Label.new()
		l.text = str(c["lbl"])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 5)
		l.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_GOLD if bool(c["shiny"]) or float(c["flash"]) > 0.01 else MesozoicUIStyle.COL_CREAM_TEXT)
		cv.add_child(l)

	return { "layer": cl, "mats": mats }

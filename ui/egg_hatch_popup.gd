class_name EggHatchPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Egg Hatching Cutscene Popup (res://ui/egg_hatch_popup.gd).
## Pauses overworld movement, animates a procedural obsidian/amber wobbling Egg with
## glowing fracture cracks -> bright flash + CPUParticles2D shell burst -> Lv.1 hatchling
## reveal with AudioManager.play_jingle("evolution_complete"), cry, Paleodex registration,
## and Epoch Medal evaluation.

signal hatch_completed(result: Dictionary)
signal closed

const COL_BG: Color = Color(0.05, 0.07, 0.13, 0.98)
const COL_AMBER: Color = Color("#FFB020")
const COL_CYAN: Color = Color("#00E5FF")

@export var pixel_font: Font

var party_index: int = -1
var hatch_result: Dictionary = {}
var _locked_player: OverworldPlayer = null
var _accent_color: Color = COL_AMBER
var _is_revealed: bool = false
var _can_close: bool = false

var _egg_stage: _ProceduralEggStage = null
var _hatchling_sprite: Sprite2D = null
var _burst_particles: CPUParticles2D = null
var _flash_rect: ColorRect = null
var _title_lbl: Label = null
var _desc_lbl: Label = null
var _stats_lbl: Label = null
var _confirm_btn: Button = null
var _anim_tween: Tween = null


func _init(p_party_index: int = -1, player_to_lock: OverworldPlayer = null, font: Font = null) -> void:
	party_index = p_party_index
	_locked_player = player_to_lock
	pixel_font = font
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS


static func launch_hatch_sequence(p_party_index: int, parent_node: Node = null, player_to_lock: OverworldPlayer = null) -> EggHatchPopup:
	var host := parent_node
	if host == null:
		var loop := Engine.get_main_loop()
		if loop is SceneTree:
			host = (loop as SceneTree).current_scene
			if host == null:
				host = (loop as SceneTree).root
	if host == null:
		return null
	var popup := EggHatchPopup.new(p_party_index, player_to_lock)
	host.add_child(popup)
	return popup


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(true)

	if GameState != null and party_index >= 0 and party_index < GameState.party.size():
		var egg_hex := str(GameState.party[party_index].get("egg_accent_hex", "ffb020"))
		if Color.html_is_valid(egg_hex):
			_accent_color = Color.html(egg_hex)

	_build_ui()
	_play_hatch_animation()


func _exit_tree() -> void:
	if is_instance_valid(_anim_tween):
		_anim_tween.kill()
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
		_locked_player = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _is_revealed:
			complete_immediately()
		elif _can_close:
			close()
	elif event is InputEventKey or event is InputEventJoypadButton:
		# Block overworld hotkeys (e.g. M for World Map) from opening on top of hatching cutscene
		get_viewport().set_input_as_handled()


func complete_immediately() -> Dictionary:
	if is_instance_valid(_anim_tween):
		_anim_tween.kill()
	if not _is_revealed:
		_perform_hatch_reveal()
	return hatch_result


func close() -> void:
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
		_locked_player = null
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(316.0, 206.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "OH? THE FOSSIL EGG IS HATCHING!"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_lbl, 9, MesozoicUIStyle.COL_AMBER_BRIGHT)
	vbox.add_child(_title_lbl)

	# Recessed Carved-Basalt Egg & Hatchling Spotlight Stage
	var stage_frame := PanelContainer.new()
	stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(2, 2, MesozoicUIStyle.COL_BRONZE_BORDER))
	vbox.add_child(stage_frame)

	var stage_holder := Control.new()
	stage_holder.custom_minimum_size = Vector2(292.0, 98.0)
	stage_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_holder.clip_contents = true
	stage_frame.add_child(stage_holder)

	_egg_stage = _ProceduralEggStage.new()
	_egg_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_egg_stage.accent_color = _accent_color
	stage_holder.add_child(_egg_stage)

	_hatchling_sprite = Sprite2D.new()
	_hatchling_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hatchling_sprite.position = Vector2(148.0, 52.0)
	_hatchling_sprite.scale = Vector2(0.1, 0.1)
	_hatchling_sprite.visible = false
	stage_holder.add_child(_hatchling_sprite)

	_burst_particles = CPUParticles2D.new()
	_burst_particles.position = Vector2(148.0, 52.0)
	_burst_particles.emitting = false
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.92
	_burst_particles.amount = 34
	_burst_particles.lifetime = 0.72
	_burst_particles.spread = 180.0
	_burst_particles.initial_velocity_min = 42.0
	_burst_particles.initial_velocity_max = 112.0
	_burst_particles.gravity = Vector2(0.0, 95.0)
	_burst_particles.scale_amount_min = 2.0
	_burst_particles.scale_amount_max = 4.0
	_burst_particles.color = _accent_color
	stage_holder.add_child(_burst_particles)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.97, 0.88, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_holder.add_child(_flash_rect)

	_desc_lbl = Label.new()
	_desc_lbl.text = "Incubation conduits are surging with prehistoric energy..."
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_desc_lbl, 7, MesozoicUIStyle.COL_CREAM_TEXT)
	vbox.add_child(_desc_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.text = ""
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_stats_lbl, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	vbox.add_child(_stats_lbl)

	_confirm_btn = Button.new()
	_confirm_btn.text = "HATCHING..."
	_confirm_btn.disabled = true
	MesozoicUIStyle.style_bronze_button(_confirm_btn, pixel_font, 7, true)
	_confirm_btn.pressed.connect(close)
	vbox.add_child(_confirm_btn)


func _play_hatch_animation() -> void:
	if is_instance_valid(_anim_tween):
		_anim_tween.kill()
	_anim_tween = create_tween()
	_anim_tween.set_ignore_time_scale(true)

	# Beat 1: Gentle wobble
	_anim_tween.tween_property(_egg_stage, "wobble_angle", 0.14, 0.14)
	_anim_tween.tween_property(_egg_stage, "wobble_angle", -0.14, 0.18)
	_anim_tween.tween_property(_egg_stage, "wobble_angle", 0.0, 0.12)
	_anim_tween.tween_callback(func() -> void:
		_egg_stage.crack_level = 1
		if AudioManager != null:
			AudioManager.play_sfx("orb_shake", 0.02, -3.0)
	)

	# Beat 2: Faster wobble + glowing cracks
	_anim_tween.tween_property(_egg_stage, "wobble_angle", 0.22, 0.11)
	_anim_tween.tween_property(_egg_stage, "wobble_angle", -0.22, 0.14)
	_anim_tween.tween_property(_egg_stage, "wobble_angle", 0.18, 0.10)
	_anim_tween.tween_property(_egg_stage, "wobble_angle", 0.0, 0.09)
	_anim_tween.tween_callback(func() -> void:
		_egg_stage.crack_level = 2
		_desc_lbl.text = "Glowing amber cracks fracture across the obsidian shell!"
		if AudioManager != null:
			AudioManager.play_sfx("orb_click", 0.02, -2.0)
	)

	# Beat 3: Surge flash -> hatch reveal
	_anim_tween.tween_property(_flash_rect, "color:a", 0.95, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.tween_callback(_perform_hatch_reveal)
	_anim_tween.tween_property(_flash_rect, "color:a", 0.0, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _perform_hatch_reveal() -> void:
	if _is_revealed:
		return
	_is_revealed = true
	_can_close = true

	hatch_result = NurseryManager.hatch_egg_in_party(party_index, true)
	var ok := bool(hatch_result.get("ok", false))
	var mon: Dictionary = hatch_result.get("hatchling", {}) as Dictionary
	var sp_id := str(hatch_result.get("species_id", "kindlony"))
	var disp := str(hatch_result.get("display_name", sp_id.capitalize())).to_upper()
	var is_sh := bool(hatch_result.get("is_shiny", false))
	var egg_mvs: Array = hatch_result.get("egg_moves", []) as Array

	if is_instance_valid(_egg_stage):
		_egg_stage.egg_visible = false
		_egg_stage.queue_redraw()

	if is_instance_valid(_burst_particles):
		_burst_particles.restart()
		_burst_particles.emitting = true

	if is_instance_valid(_hatchling_sprite):
		_hatchling_sprite.visible = true
		if ok and not mon.is_empty():
			FusionSpriteBuilder.apply_creature_visual(_hatchling_sprite, mon)
		else:
			_hatchling_sprite.texture = BW2SpriteAtlas.get_species_texture(sp_id)
		var h_tex := _hatchling_sprite.texture
		var max_dim := maxf(float(h_tex.get_width()), float(h_tex.get_height())) if h_tex != null else 64.0
		var target_sc := clampf(76.0 / maxf(1.0, max_dim), 0.45, 1.40)
		var pop := create_tween()
		pop.set_ignore_time_scale(true)
		pop.tween_property(_hatchling_sprite, "scale", Vector2(target_sc, target_sc), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_instance_valid(_title_lbl):
		_title_lbl.text = ("★ SHINY %s HATCHED! ★" % disp) if is_sh else ("%s HATCHED FROM THE EGG!" % disp)
		_title_lbl.add_theme_color_override("font_color", COL_AMBER if is_sh else Color(0.36, 0.98, 0.68))

	if is_instance_valid(_desc_lbl):
		_desc_lbl.text = "Lv. 1 %s joined your party and was registered in the Paleodex!" % disp

	if is_instance_valid(_stats_lbl) and not mon.is_empty():
		var ivs: Dictionary = mon.get("ivs", {}) as Dictionary
		var nat := str(mon.get("nature", "hardy")).to_upper()
		var perfect_cnt := 0
		for k in NurseryManager.IV_KEYS:
			if int(ivs.get(k, 0)) >= 31:
				perfect_cnt += 1
		var em_str := ""
		if not egg_mvs.is_empty():
			var names: Array[String] = []
			for m in egg_mvs:
				names.append(str(m).replace("_", " ").to_upper())
			em_str = "  |  EGG MOVE: " + ", ".join(names)
		_stats_lbl.text = "NATURE: %s  |  IVs %d/%d/%d/%d/%d/%d%s%s" % [
			nat,
			int(ivs.get("hp", 0)), int(ivs.get("atk", 0)), int(ivs.get("def", 0)),
			int(ivs.get("sp_atk", 0)), int(ivs.get("sp_def", 0)), int(ivs.get("spd", 0)),
			(" (%d MAX)" % perfect_cnt) if perfect_cnt > 0 else "",
			em_str,
		]

	if AudioManager != null:
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(sp_id, 1.15)

	if is_instance_valid(_confirm_btn):
		_confirm_btn.disabled = false
		_confirm_btn.text = "WELCOME %s!" % disp
		UIFocusHelper.focus_first_valid([_confirm_btn], 0)

	hatch_completed.emit(hatch_result.duplicate(true))


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


class _ProceduralEggStage extends Control:
	var accent_color: Color = Color("#FFB020")
	var wobble_angle: float = 0.0:
		set(value):
			wobble_angle = value
			queue_redraw()
	var crack_level: int = 0:
		set(value):
			crack_level = value
			queue_redraw()
	var egg_visible: bool = true
	var _t: float = 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y * 0.56

		# Warm carved-basalt incubation chamber backdrop + soft golden spotlight
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111216"))
		var pulse := 0.78 + 0.22 * sin(_t * 4.2)
		for ri in range(4, 0, -1):
			var r_rad := 16.0 + float(ri) * 14.0
			draw_circle(Vector2(cx, cy - 6.0), r_rad, Color(0.96, 0.68, 0.22, 0.045 * pulse))

		# Carved stone & aged-bronze elliptical pedestal platform
		for ring_spec in [[44.0, 14.0, Color("#241F1B"), Color("#6B4B2B")], [34.0, 10.5, Color("#1A1715"), Color("#F4A236")]]:
			var rx: float = float(ring_spec[0])
			var ry: float = float(ring_spec[1])
			var fill_c: Color = ring_spec[2] as Color
			var rim_c: Color = ring_spec[3] as Color
			var epts := PackedVector2Array()
			for si in range(28):
				var sa := float(si) * TAU / 28.0
				epts.append(Vector2(cx + cos(sa) * rx, cy + 19.0 + sin(sa) * ry))
			draw_colored_polygon(epts, fill_c)
			var epts_closed := epts.duplicate()
			epts_closed.append(epts[0])
			draw_polyline(epts_closed, Color(rim_c.r, rim_c.g, rim_c.b, 0.72 * pulse), 1.5)

		# Rising warm amber incubation motes
		for mi in range(8):
			var phase := fposmod(_t * 0.42 + float(mi) * 0.137, 1.0)
			var mx := cx + sin(float(mi) * 2.1 + _t * 1.4) * (28.0 + float(mi % 3) * 14.0)
			var my := lerpf(cy + 20.0, 8.0, phase)
			var ma := sin(phase * PI) * 0.78
			draw_rect(Rect2(Vector2(mx, my).round(), Vector2(2.0, 2.0)), Color(1.0, 0.84, 0.40, ma))

		if not egg_visible:
			return

		# Ground contact shadow beneath the wobbling fossil egg
		var sh_pts := PackedVector2Array()
		for si in range(18):
			var sa := float(si) * TAU / 18.0
			sh_pts.append(Vector2(cx + cos(sa) * 16.0, cy + 20.0 + sin(sa) * 5.0))
		draw_colored_polygon(sh_pts, Color(0.02, 0.02, 0.03, 0.65))

		# Detailed multi-tone shaded pixel-art prehistoric Fossil Egg
		draw_set_transform(Vector2(cx, cy + 16.0), wobble_angle, Vector2.ONE)
		var egg_pts := PackedVector2Array([
			Vector2(0.0, -44.0), Vector2(12.0, -37.0), Vector2(19.0, -22.0), Vector2(21.0, -6.0),
			Vector2(17.0, 7.0), Vector2(8.0, 14.0), Vector2(-8.0, 14.0),
			Vector2(-17.0, 7.0), Vector2(-21.0, -6.0), Vector2(-19.0, -22.0), Vector2(-12.0, -37.0),
		])
		draw_colored_polygon(egg_pts, Color("#3A3530"))
		# Warm sunlit upper-left ivory/sandstone facet + lower-right obsidian shadow
		var hi_pts := PackedVector2Array([
			Vector2(0.0, -42.0), Vector2(9.0, -35.0), Vector2(11.0, -14.0), Vector2(-4.0, 6.0),
			Vector2(-15.0, 3.0), Vector2(-18.0, -10.0), Vector2(-16.0, -24.0), Vector2(-10.0, -35.0),
		])
		draw_colored_polygon(hi_pts, Color("#564E44"))
		var spec_pts := PackedVector2Array([
			Vector2(-2.0, -38.0), Vector2(-9.0, -31.0), Vector2(-13.0, -18.0), Vector2(-7.0, -18.0), Vector2(-4.0, -30.0),
		])
		draw_colored_polygon(spec_pts, Color("#7A6F5E"))
		var rim_pts := egg_pts.duplicate()
		rim_pts.append(egg_pts[0])
		draw_polyline(rim_pts, Color("#151210"), 2.4)
		draw_polyline(rim_pts, Color("#B8894F"), 1.0)

		# Fossilized golden-amber shell markings with crisp rim
		for spot in [
			[Vector2(-7.0, -23.0), 4.6, accent_color],
			[Vector2(8.0, -11.0), 5.6, Color("#F4A236")],
			[Vector2(-6.0, -2.0), 3.6, Color("#E89238")],
			[Vector2(5.0, -28.0), 2.8, Color("#FFE28A")],
		]:
			var sp_p: Vector2 = spot[0] as Vector2
			var sp_r: float = float(spot[1])
			var sp_c: Color = spot[2] as Color
			draw_circle(sp_p, sp_r + 1.0, Color("#241B12"))
			draw_circle(sp_p, sp_r, sp_c)
			draw_circle(sp_p + Vector2(-1.2, -1.2), sp_r * 0.42, Color("#FFF7D6"))

		# Glowing molten-amber fracture cracks
		if crack_level >= 1:
			var crack1 := PackedVector2Array([
				Vector2(-12.0, -18.0), Vector2(-4.0, -14.0), Vector2(2.0, -20.0), Vector2(10.0, -15.0)
			])
			draw_polyline(crack1, Color("#F4A236"), 3.0)
			draw_polyline(crack1, Color("#FFF8D4"), 1.4)
		if crack_level >= 2:
			var crack2 := PackedVector2Array([
				Vector2(-16.0, -6.0), Vector2(-6.0, -10.0), Vector2(4.0, -3.0), Vector2(15.0, -8.0)
			])
			draw_polyline(crack2, Color("#F4A236"), 3.2)
			draw_polyline(crack2, Color("#FFFCE6"), 1.6)
			draw_line(Vector2(-4.0, -14.0), Vector2(4.0, -3.0), Color("#FFFCE6"), 1.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class_name LevelUpUI
extends CanvasLayer

## Animated Post-Battle EXP Bar Fill & Compact Stat-Gain Card (res://ui/level_up_ui.gd).
## Smoothly fills the EXP progress bar with rising-pitch SFX ticks; on level-up, plays a
## crisp fanfare and displays exact +X deltas for HP, ATK, DEF, SP.ATK, SP.DEF, and SPD.

signal dismissed

@export var fast_mode: bool = false
@export var pixel_font: Font

var _member: Dictionary = {}
var _exp_res: Dictionary = {}
var _exp_bar: ProgressBar = null
var _level_lbl: Label = null
var _exp_num_lbl: Label = null
var _stat_card: PanelContainer = null
var _continue_btn: Button = null
var _ready_to_dismiss: bool = false


func configure(member: Dictionary, exp_res: Dictionary, p_fast_mode: bool = false, p_font: Font = null) -> void:
	_member = member.duplicate(true)
	_exp_res = exp_res.duplicate(true)
	fast_mode = p_fast_mode
	if p_font != null:
		pixel_font = p_font


func _ready() -> void:
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	call_deferred("_play_exp_animation")


func _active_font() -> Font:
	if pixel_font != null:
		return pixel_font
	return BattleHUD.get_display_font()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "LevelUpUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.035, 0.05, 0.72)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var main_card := PanelContainer.new()
	main_card.name = "LevelUpMainCard"
	main_card.custom_minimum_size = Vector2(286.0, 0.0)
	main_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 7, true))
	center.add_child(main_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	main_card.add_child(vb)

	# Header: Creature Sprite + Name + Level + +EXP
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var sp_id := str(_member.get("species_id", "kindlony")).to_lower()
	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(44.0, 44.0)
	icon_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(2, 2, Color("#8C6239")))
	top_row.add_child(icon_frame)

	var tex_rect := TextureRect.new()
	tex_rect.texture = BW2SpriteAtlas.get_species_texture(sp_id)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_frame.add_child(tex_rect)

	var hdr_col := VBoxContainer.new()
	hdr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_col.add_theme_constant_override("separation", 2)
	top_row.add_child(hdr_col)

	var name_row := HBoxContainer.new()
	hdr_col.add_child(name_row)

	var mon_lbl := Label.new()
	mon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mon_lbl.text = str(_member.get("display_name", sp_id.capitalize())).to_upper()
	_style_lbl(mon_lbl, 8, Color("#FAF4E6"))
	name_row.add_child(mon_lbl)

	var old_lv := int(_exp_res.get("old_level", int(_member.get("level", 5))))
	_level_lbl = Label.new()
	_level_lbl.text = "LV.%d" % old_lv
	_style_lbl(_level_lbl, 8, Color("#F4A236"))
	name_row.add_child(_level_lbl)

	_exp_num_lbl = Label.new()
	var total_exp := int(_exp_res.get("total", 0))
	var boost_tag := "  (LUCKY EGG!)" if bool(_exp_res.get("boosted", false)) else ""
	_exp_num_lbl.text = "+%d EXP%s" % [total_exp, boost_tag]
	_style_lbl(_exp_num_lbl, 6, Color("#FFE082"))
	hdr_col.add_child(_exp_num_lbl)

	# Smooth EXP Progress Bar
	_exp_bar = ProgressBar.new()
	_exp_bar.name = "ExpProgressBar"
	_exp_bar.min_value = 0.0
	_exp_bar.max_value = 100.0
	_exp_bar.show_percentage = false
	_exp_bar.custom_minimum_size = Vector2(0.0, 7.0)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color("#121318")
	bg_sb.border_color = Color("#8C6239")
	bg_sb.anti_aliasing = false
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(1)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#3AB4E8")
	fill_sb.anti_aliasing = false
	fill_sb.set_corner_radius_all(1)
	_exp_bar.add_theme_stylebox_override("background", bg_sb)
	_exp_bar.add_theme_stylebox_override("fill", fill_sb)
	hdr_col.add_child(_exp_bar)

	# Compact 2-Column Stat-Gain Card (shown on Level-Up!)
	_stat_card = PanelContainer.new()
	_stat_card.name = "StatGainCard"
	_stat_card.visible = false
	_stat_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(7, 5, Color("#8C6239")))
	vb.add_child(_stat_card)

	var sc_vb := VBoxContainer.new()
	sc_vb.add_theme_constant_override("separation", 4)
	_stat_card.add_child(sc_vb)

	var lv_banner := Label.new()
	var new_lv := int(_exp_res.get("new_level", old_lv))
	lv_banner.text = "★ LEVEL UP!  LV.%d  ->  LV.%d ★" % [old_lv, new_lv]
	lv_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(lv_banner, 7, Color(1.0, 0.90, 0.42))
	sc_vb.add_child(lv_banner)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	sc_vb.add_child(grid)

	var gains: Dictionary = _exp_res.get("stat_gains", {}) as Dictionary
	var stat_defs: Array[Array] = [
		["HP", "max_hp"],
		["ATK", "atk"],
		["DEF", "def"],
		["SP.ATK", "sp_atk"],
		["SP.DEF", "sp_def"],
		["SPD", "spd"],
	]
	for sd in stat_defs:
		var lbl_name := str(sd[0])
		var key := str(sd[1])
		var new_val := int(_member.get(key, 0))
		var delta_val := int(gains.get(key, 0))
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)

		var k_lbl := Label.new()
		k_lbl.text = lbl_name
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_lbl(k_lbl, 6, Color(0.76, 0.82, 0.92))
		row.add_child(k_lbl)

		var v_lbl := Label.new()
		v_lbl.text = "%d" % new_val
		_style_lbl(v_lbl, 6, Color(0.96, 0.96, 0.92))
		row.add_child(v_lbl)

		var d_lbl := Label.new()
		d_lbl.text = " ▲+%d" % delta_val if delta_val > 0 else " +0"
		_style_lbl(d_lbl, 6, Color(0.46, 0.98, 0.64) if delta_val > 0 else Color(0.56, 0.60, 0.68))
		row.add_child(d_lbl)

	# Continue Button
	_continue_btn = Button.new()
	_continue_btn.name = "LevelUpContinueBtn"
	_continue_btn.text = "CONTINUE [E / ENTER]"
	_continue_btn.visible = false
	_continue_btn.add_theme_font_override("font", _active_font())
	_continue_btn.add_theme_font_size_override("font_size", 6)
	_continue_btn.add_theme_stylebox_override("normal", _make_sb(Color("#2D2212"), Color("#C89B4B"), 1, 4))
	_continue_btn.add_theme_stylebox_override("hover", _make_sb(Color("#3C2D16"), Color("#F4A236"), 1, 4))
	_continue_btn.add_theme_stylebox_override("focus", _make_sb(Color("#3C2D16"), Color("#FFD278"), 1, 4))
	_continue_btn.add_theme_color_override("font_color", Color("#FAF4E6"))
	_continue_btn.pressed.connect(_dismiss)
	vb.add_child(_continue_btn)


func _play_exp_animation() -> void:
	var old_lv := int(_exp_res.get("old_level", int(_member.get("level", 5))))
	var new_lv := int(_exp_res.get("new_level", old_lv))
	var levels_gained := int(_exp_res.get("levels_gained", maxi(0, new_lv - old_lv)))
	var old_exp := float(int(_exp_res.get("old_exp", 0)))
	var old_thr := maxf(1.0, float(int(_exp_res.get("old_threshold", 100))))
	var new_exp := float(int(_exp_res.get("new_exp", int(_member.get("exp", 0)))))
	var new_thr := maxf(1.0, float(int(_exp_res.get("new_threshold", 100))))

	var start_pct := clampf((old_exp / old_thr) * 100.0, 0.0, 100.0)
	var end_pct := clampf((new_exp / new_thr) * 100.0, 0.0, 100.0)
	_exp_bar.value = start_pct

	if fast_mode:
		_exp_bar.value = end_pct
		_level_lbl.text = "LV.%d" % new_lv
		if levels_gained > 0 and is_instance_valid(_stat_card):
			_stat_card.visible = true
		_enable_continue()
		return

	if levels_gained > 0:
		# Fill to 100% with rising pitch ticks -> level-up fanfare -> reveal Stat-Gain Card -> fill remainder!
		await _tween_bar(start_pct, 100.0, 0.44)
		_level_lbl.text = "LV.%d" % new_lv
		if AudioManager != null:
			AudioManager.play_jingle("level_up")
		else:
			BattleSFX.play_cue("level_up", self)
		if is_instance_valid(_stat_card):
			_stat_card.visible = true
		_exp_bar.value = 0.0
		if end_pct > 1.0:
			await _tween_bar(0.0, end_pct, 0.28)
	else:
		await _tween_bar(start_pct, end_pct, 0.42)

	_enable_continue()


func _tween_bar(from_v: float, to_v: float, dur: float) -> void:
	var elapsed := 0.0
	var tick_accum := 0.0
	while elapsed < dur and is_inside_tree():
		var dt := maxf(0.008, get_process_delta_time())
		elapsed = minf(dur, elapsed + dt)
		var u := clampf(elapsed / maxf(0.01, dur), 0.0, 1.0)
		_exp_bar.value = lerpf(from_v, to_v, u)
		tick_accum += dt
		if tick_accum >= 0.065:
			tick_accum = 0.0
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.01, -9.0 + u * 5.0)
		await get_tree().process_frame


func _enable_continue() -> void:
	_ready_to_dismiss = true
	if is_instance_valid(_continue_btn):
		_continue_btn.visible = true
		_continue_btn.call_deferred("grab_focus")


func is_stat_card_visible() -> bool:
	return is_instance_valid(_stat_card) and _stat_card.visible


func _dismiss() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	dismissed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_to_dismiss:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_SPACE]):
		get_viewport().set_input_as_handled()
		_dismiss()


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	lbl.add_theme_font_override("font", _active_font())
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.84))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_sb(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(2)
	sb.anti_aliasing = false
	sb.set_content_margin_all(pad)
	return sb

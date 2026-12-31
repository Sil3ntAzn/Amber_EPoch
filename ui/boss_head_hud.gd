class_name BossHeadHUD
extends CanvasLayer

## Top-center Carved-Bronze & Dark-Basalt 3-Head Boss HUD for all 10 Triple Fusion Bosses.
## Strictly enforces TEXTURE_FILTER_NEAREST and 0 StyleBoxFlat (uses res://assets/ui/paleo_tech/
## 9-slice textures + crisp integer pixel art).
##
## Features:
## - Top-center carved-bronze outer frame with Boss Name + live phase badge
##   ([TAB] TARGET / TRI-CONVERGENCE! / TRI-BREAK 1.5× / APEX OVERDRIVE)
## - 3-column Left / Center / Right Head cards with independent basalt HP bars,
##   elemental type badges, 3 pixel cooldown pips, click-to-target selection,
##   warm amber active-target highlight, and cracked-basalt BROKEN overlay
## - Animated golden-amber pixel target-lock reticle projected onto the active head's
##   offset over the 3D Boss sprite

signal head_card_clicked(head_index: int)

const HUD_WIDTH_PX: float = 296.0
const HUD_TOP_Y: float = -9.0
const CLASSIC_TOP := -14.0
var _classic_layout := false

const TYPE_SHORT: Dictionary = {
	"Normal": "NRM",
	"Fire": "FIR",
	"Water": "WAT",
	"Grass": "GRS",
	"Electric": "ELE",
	"Ice": "ICE",
	"Fighting": "FGT",
	"Poison": "PSN",
	"Ground": "GRD",
	"Flying": "FLY",
	"Psychic": "PSY",
	"Bug": "BUG",
	"Rock": "RCK",
	"Ghost": "GHO",
	"Dragon": "DRG",
	"Dark": "DRK",
	"Steel": "STL",
	"Fairy": "FRY",
}

var _controller: TripleFusionBossController = null
var _root: Control = null
var _top_center: CenterContainer = null
var _drop_in_tween: Tween = null
var _outer_panel: PanelContainer = null
var _title_lbl: Label = null
var _status_pill: PanelContainer = null
var _status_lbl: Label = null
var _tri_bar_wrap: Control = null
var _tri_bar: _PixelBasaltHPBar = null
var _tri_bar_lbl: Label = null
var _heads_hbox: HBoxContainer = null
var _head_widgets: Array[Dictionary] = []
var _reticle_overlay: _SpriteReticleOverlay = null
var _font: Font = null
var _title_font: Font = null
var _anim_t: float = 0.0
var _boss_screen_anchor: Vector2 = Vector2(262.0, 96.0)
var _show_sprite_reticle: bool = true


func _ready() -> void:
	layer = 32
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font(_font)
	_build_ui()


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	if is_instance_valid(_controller) and _controller.is_active():
		_refresh_dynamic_state()
	if is_instance_valid(_reticle_overlay):
		_reticle_overlay.anim_time = _anim_t
		_reticle_overlay.queue_redraw()


func _build_ui() -> void:
	if is_instance_valid(_root):
		return

	_root = Control.new()
	_root.name = "BossHeadHUDRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# Full-screen nearest-neighbor pixel reticle overlay projected onto Boss 3D sprite head
	_reticle_overlay = _SpriteReticleOverlay.new()
	_reticle_overlay.name = "BossHeadSpriteReticle"
	_reticle_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_reticle_overlay)

	# Top-center carved-bronze boss frame container
	_top_center = CenterContainer.new()
	_top_center.name = "BossHeadTopCenter"
	_top_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_center.offset_top = HUD_TOP_Y
	_top_center.offset_bottom = HUD_TOP_Y + 78.0
	_top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_top_center)

	_outer_panel = PanelContainer.new()
	_outer_panel.name = "BossHeadBronzeFrame"
	_outer_panel.custom_minimum_size = Vector2(HUD_WIDTH_PX, 54.0)
	_outer_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_outer_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_outer_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 6.0, 4.0, 6.0, 5.0))
	_top_center.add_child(_outer_panel)

	var main_vb := VBoxContainer.new()
	main_vb.name = "BossHeadMainVBox"
	main_vb.add_theme_constant_override("separation", 2)
	main_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_panel.add_child(main_vb)

	# 1. Header Strip: Spark icon + Boss Name + Phase / Target Hint Pill
	var hdr := HBoxContainer.new()
	hdr.name = "BossHeaderRow"
	hdr.add_theme_constant_override("separation", 4)
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(hdr)

	var spark_ico := TextureRect.new()
	spark_ico.name = "BossSparkIcon"
	spark_ico.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark_ico.custom_minimum_size = Vector2(9.0, 9.0)
	spark_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spark_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(spark_ico)

	_title_lbl = Label.new()
	_title_lbl.name = "BossNameLabel"
	_title_lbl.text = "TRIPLE APEX BOSS"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(_title_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	hdr.add_child(_title_lbl)

	_status_pill = PanelContainer.new()
	_status_pill.name = "BossStatusPill"
	_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_status_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	hdr.add_child(_status_pill)

	_status_lbl = Label.new()
	_status_lbl.name = "BossStatusLabel"
	_status_lbl.text = "[TAB] SWITCH HEAD"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(_status_lbl, 5, Color("#FFE28A"), false)
	_status_pill.add_child(_status_lbl)

	# 2. Optional Tri-Convergence Wind-Up / Stagger Alert Bar (collapses cleanly when idle)
	_tri_bar_wrap = HBoxContainer.new()
	_tri_bar_wrap.name = "TriConvergenceAlertRow"
	_tri_bar_wrap.visible = false
	_tri_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_tri_bar_wrap as HBoxContainer).add_theme_constant_override("separation", 4)
	main_vb.add_child(_tri_bar_wrap)

	_tri_bar_lbl = Label.new()
	_tri_bar_lbl.name = "TriConvergenceLabel"
	_tri_bar_lbl.text = "TRI-CONVERGENCE!"
	_tri_bar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(_tri_bar_lbl, 5, Color("#FFDA6B"), true)
	_tri_bar_wrap.add_child(_tri_bar_lbl)

	_tri_bar = _PixelBasaltHPBar.new()
	_tri_bar.name = "TriConvergenceBar"
	_tri_bar.custom_minimum_size = Vector2(110.0, 6.0)
	_tri_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tri_bar.fill_color = Color("#FF6A2B")
	_tri_bar.highlight_color = Color("#FFF0A6")
	_tri_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tri_bar_wrap.add_child(_tri_bar)

	# 3. 3-Column Row: Left / Center / Right Head Cards
	_heads_hbox = HBoxContainer.new()
	_heads_hbox.name = "ThreeHeadColumns"
	_heads_hbox.add_theme_constant_override("separation", 3)
	_heads_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heads_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(_heads_hbox)

	_head_widgets.clear()
	for i in range(3):
		var card := _build_head_card(i)
		_heads_hbox.add_child(card["button"] as Button)
		_head_widgets.append(card)


func _build_head_card(head_idx: int) -> Dictionary:
	var btn := Button.new()
	btn.name = "HeadBarSlot_%d" % head_idx
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(90.0, 36.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_head_card_style(btn, false, false)

	var cap_idx := head_idx
	btn.pressed.connect(func() -> void:
		head_card_clicked.emit(cap_idx)
		if is_instance_valid(_controller):
			_controller.select_target_head(cap_idx)
	)

	var inner := VBoxContainer.new()
	inner.name = "HeadCardVBox"
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 4.0
	inner.offset_right = -4.0
	inner.offset_top = 3.0
	inner.offset_bottom = -3.0
	inner.add_theme_constant_override("separation", 2)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(inner)

	# Row A: Reticle dot / Head Name + Type Pill
	var row_a := HBoxContainer.new()
	row_a.add_theme_constant_override("separation", 2)
	row_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row_a)

	var lock_lbl := Label.new()
	lock_lbl.name = "LockGlyph"
	lock_lbl.text = "▸"
	lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(lock_lbl, 5, Color("#FFE27A"), true)
	row_a.add_child(lock_lbl)

	var name_lbl := Label.new()
	name_lbl.name = "HeadSpeciesName"
	name_lbl.text = "HEAD %d" % (head_idx + 1)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(name_lbl, 5, MesozoicUIStyle.COL_CREAM_TEXT, true)
	row_a.add_child(name_lbl)

	var type_pill := PanelContainer.new()
	type_pill.name = "HeadTypeBadge"
	type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	type_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	type_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(Color("#24262E"), Color("#8C6239"), 3, 0, 1, false))
	row_a.add_child(type_pill)

	var type_lbl := Label.new()
	type_lbl.name = "HeadTypeLabel"
	type_lbl.text = "DRG"
	type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(type_lbl, 5, Color("#FFFFFF"), false)
	type_pill.add_child(type_lbl)

	# Row B: Carved Basalt HP Bar
	var hp_bar := _PixelBasaltHPBar.new()
	hp_bar.name = "HeadHPBar"
	hp_bar.custom_minimum_size = Vector2(0.0, 6.0)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner.add_child(hp_bar)

	# Row C: HP Readout + 3 Cooldown Pips
	var row_c := HBoxContainer.new()
	row_c.add_theme_constant_override("separation", 2)
	row_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row_c)

	var hp_lbl := Label.new()
	hp_lbl.name = "HeadHPLabel"
	hp_lbl.text = "250/250"
	hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(hp_lbl, 5, Color("#D8CEBA"), false)
	row_c.add_child(hp_lbl)

	var pip_bar := _CooldownPipStrip.new()
	pip_bar.name = "HeadCooldownPips"
	pip_bar.custom_minimum_size = Vector2(21.0, 6.0)
	pip_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row_c.add_child(pip_bar)

	# Cracked-Basalt BROKEN fracture overlay (visible ONLY when is_broken == true)
	var broken_overlay := _CrackedBasaltBrokenOverlay.new()
	broken_overlay.name = "BrokenBasaltOverlay"
	broken_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	broken_overlay.visible = false
	broken_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	broken_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	broken_overlay.font = _title_font
	btn.add_child(broken_overlay)

	return {
		"button": btn,
		"lock_lbl": lock_lbl,
		"name_lbl": name_lbl,
		"type_pill": type_pill,
		"type_lbl": type_lbl,
		"hp_bar": hp_bar,
		"hp_lbl": hp_lbl,
		"pip_bar": pip_bar,
		"broken_overlay": broken_overlay,
		"element_type": "",
	}


func _apply_head_card_style(btn: Button, is_targeted: bool, is_broken: bool) -> void:
	if is_broken:
		var broken_sb := MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 2.0, 1.0, 2.0, 1.0)
		btn.add_theme_stylebox_override("normal", broken_sb)
		btn.add_theme_stylebox_override("hover", broken_sb)
		btn.add_theme_stylebox_override("pressed", broken_sb)
		btn.add_theme_stylebox_override("disabled", broken_sb)
		btn.disabled = true
	elif is_targeted:
		var sel_sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 2.0, 1.0, 2.0, 1.0)
		btn.add_theme_stylebox_override("normal", sel_sb)
		btn.add_theme_stylebox_override("hover", sel_sb)
		btn.add_theme_stylebox_override("pressed", sel_sb)
		btn.disabled = false
	else:
		var norm_sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 2.0, 1.0, 2.0, 1.0)
		var hov_sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 2.0, 1.0, 2.0, 1.0)
		btn.add_theme_stylebox_override("normal", norm_sb)
		btn.add_theme_stylebox_override("hover", hov_sb)
		btn.add_theme_stylebox_override("pressed", hov_sb)
		btn.disabled = false


func bind_controller(ctrl: TripleFusionBossController) -> void:
	_controller = ctrl
	if not is_instance_valid(_controller):
		visible = false
		return
	visible = true
	if is_instance_valid(_title_lbl):
		_title_lbl.text = "%s · LV.%d" % [_controller.boss_name.to_upper(), _controller.boss_level]
	if not _controller.target_head_changed.is_connected(_on_controller_state_changed_2):
		_controller.target_head_changed.connect(_on_controller_state_changed_2)
	if not _controller.head_damaged.is_connected(_on_controller_state_changed_4):
		_controller.head_damaged.connect(_on_controller_state_changed_4)
	if not _controller.head_broken.is_connected(_on_controller_state_changed_3):
		_controller.head_broken.connect(_on_controller_state_changed_3)
	_refresh_dynamic_state()


func set_boss_screen_anchor(screen_pos: Vector2, show_reticle: bool = true) -> void:
	_boss_screen_anchor = screen_pos
	_show_sprite_reticle = show_reticle
	if is_instance_valid(_reticle_overlay):
		_update_reticle_overlay()


func play_drop_in_animation(duration_sec: float = 0.28) -> void:
	## Smoothly drops BossHeadHUD in from the top edge right as TripleBossIntroCutIn exits.
	var target_top := CLASSIC_TOP if _classic_layout else HUD_TOP_Y
	visible = true
	if not is_instance_valid(_top_center):
		return
	if is_instance_valid(_drop_in_tween):
		_drop_in_tween.kill()
	_top_center.offset_top = -78.0
	_top_center.offset_bottom = 0.0
	if is_instance_valid(_outer_panel):
		_outer_panel.modulate.a = 0.0
	if is_inside_tree():
		_drop_in_tween = create_tween()
		_drop_in_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_drop_in_tween.set_parallel(true)
		_drop_in_tween.tween_property(_top_center, "offset_top", target_top, duration_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_drop_in_tween.tween_property(_top_center, "offset_bottom", target_top + 78.0, duration_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if is_instance_valid(_outer_panel):
			_drop_in_tween.tween_property(_outer_panel, "modulate:a", 1.0, minf(0.16, duration_sec))
	else:
		_top_center.offset_top = target_top
		_top_center.offset_bottom = target_top + 78.0
		if is_instance_valid(_outer_panel):
			_outer_panel.modulate.a = 1.0


func _on_controller_state_changed_2(_a: Variant = null, _b: Variant = null) -> void:
	_refresh_dynamic_state()


func _on_controller_state_changed_3(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	_refresh_dynamic_state()


func _on_controller_state_changed_4(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	_refresh_dynamic_state()


func set_classic_layout(enabled: bool) -> void:
	_classic_layout = enabled
	_outer_panel.custom_minimum_size.y = 40 if enabled else 54
	for w in _head_widgets:
		w.button.custom_minimum_size.y = 25 if enabled else 36
		w.pip_bar.visible = not enabled
	_top_center.position.y = CLASSIC_TOP if enabled else HUD_TOP_Y
	_refresh_dynamic_state()


func _refresh_dynamic_state() -> void:
	if not is_instance_valid(_controller):
		return
	var heads := _controller.heads
	var target_idx := _controller.active_target_index

	# Update top status badge + Tri-Convergence / Stagger bar
	if _classic_layout:
		var turn := 1
		var scene := get_parent()
		if is_instance_valid(scene) and scene.get("classic_turn_controller") != null:
			turn = maxi(1, int(scene.classic_turn_controller.turn_number))
		_status_lbl.text = "TURN %d   [TAB] TARGET" % turn
		_status_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
		_tri_bar_wrap.visible = false
	elif _controller.is_tri_broken:
		_status_lbl.text = "TRI-BREAK 1.5× · %.1fs" % _controller.tri_break_timer
		_status_lbl.add_theme_color_override("font_color", Color("#7BFFB0"))
		_tri_bar_wrap.visible = true
		_tri_bar_lbl.text = "STAGGERED · 1.5× DMG"
		_tri_bar_lbl.add_theme_color_override("font_color", Color("#7BFFB0"))
		_tri_bar.fill_color = Color("#3ED985")
		_tri_bar.highlight_color = Color("#D6FFE6")
		_tri_bar.ratio = clampf(_controller.tri_break_timer / TripleFusionBossController.TRI_BREAK_STAGGER_DURATION, 0.0, 1.0)
	elif _controller.is_winding_tri_convergence:
		_status_lbl.text = "PARRY [GRD] / DODGE [DDG]!"
		_status_lbl.add_theme_color_override("font_color", Color("#FF7448"))
		_tri_bar_wrap.visible = true
		_tri_bar_lbl.text = "TRI-CONVERGENCE %.1fs" % _controller.tri_convergence_windup_remaining
		_tri_bar_lbl.add_theme_color_override("font_color", Color("#FFE07A"))
		_tri_bar.fill_color = Color("#FF4E2A")
		_tri_bar.highlight_color = Color("#FFF0A6")
		_tri_bar.ratio = clampf(1.0 - (_controller.tri_convergence_windup_remaining / TripleFusionBossController.TRI_CONVERGENCE_WINDUP), 0.0, 1.0)
	elif _controller.is_apex_overdrive:
		_status_lbl.text = "APEX OVERDRIVE +20% SPD"
		_status_lbl.add_theme_color_override("font_color", Color("#FF6E4A"))
		_tri_bar_wrap.visible = false
	else:
		_status_lbl.text = "[TAB] TARGET · %.0fs" % _controller.tri_convergence_cooldown
		_status_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
		_tri_bar_wrap.visible = false

	# Update 3 head cards
	for i in range(mini(3, mini(heads.size(), _head_widgets.size()))):
		var h: Dictionary = heads[i]
		var w: Dictionary = _head_widgets[i]
		var is_broken := bool(h.get("is_broken", false))
		var is_targeted := (i == target_idx) and not is_broken
		var elem := str(h.get("element_type", "Dragon"))
		var elem_col: Color = MoveDatabase.TYPE_COLORS.get(elem, Color("#F4A236")) as Color

		var btn := w["button"] as Button
		_apply_head_card_style(btn, is_targeted, is_broken)

		var lock_lbl := w["lock_lbl"] as Label
		lock_lbl.text = "◎" if is_targeted else ("✕" if is_broken else "·")
		lock_lbl.add_theme_color_override("font_color", Color("#FFE875") if is_targeted else (Color("#7C6E60") if is_broken else Color("#8E8474")))

		var name_lbl := w["name_lbl"] as Label
		name_lbl.text = str(h.get("species_name", "HEAD")).to_upper()
		name_lbl.add_theme_color_override("font_color", Color("#FFF3CC") if is_targeted else (Color("#6A645E") if is_broken else MesozoicUIStyle.COL_CREAM_TEXT))

		if str(w.get("element_type", "")) != elem:
			w["element_type"] = elem
			var type_pill := w["type_pill"] as PanelContainer
			type_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(elem_col.darkened(0.45), elem_col.lightened(0.18), 3, 0, 1, false))
			var type_lbl := w["type_lbl"] as Label
			type_lbl.text = str(TYPE_SHORT.get(elem, elem.left(3).to_upper()))

		var cur_hp: int = int(h.get("current_hp", 0))
		var max_hp: int = maxi(1, int(h.get("max_hp", 1)))
		var hp_ratio := clampf(float(cur_hp) / float(max_hp), 0.0, 1.0)
		var hp_bar := w["hp_bar"] as _PixelBasaltHPBar
		hp_bar.ratio = hp_ratio
		if is_broken:
			hp_bar.fill_color = Color("#3A3538")
			hp_bar.highlight_color = Color("#544E52")
		elif _controller.is_apex_overdrive:
			hp_bar.fill_color = Color("#E84A2F")
			hp_bar.highlight_color = Color("#FFD478")
		elif hp_ratio > 0.50:
			hp_bar.fill_color = elem_col.lerp(Color("#46D678"), 0.35)
			hp_bar.highlight_color = hp_bar.fill_color.lightened(0.42)
		elif hp_ratio > 0.22:
			hp_bar.fill_color = Color("#F4A236")
			hp_bar.highlight_color = Color("#FFE694")
		else:
			hp_bar.fill_color = Color("#E24438")
			hp_bar.highlight_color = Color("#FF9E8A")
		hp_bar.queue_redraw()

		var hp_lbl := w["hp_lbl"] as Label
		hp_lbl.text = "BROKEN" if is_broken else ("%d/%d" % [cur_hp, max_hp])
		hp_lbl.add_theme_color_override("font_color", Color("#A86054") if is_broken else (Color("#FFE694") if is_targeted else Color("#D4C9B4")))

		var max_cd := maxf(0.1, float(h.get("max_cooldown", 5.2)))
		var rem_cd := clampf(float(h.get("cooldown_timer", 0.0)), 0.0, max_cd)
		var charge_01 := 0.0 if is_broken else clampf(1.0 - (rem_cd / max_cd), 0.0, 1.0)
		var pip_bar := w["pip_bar"] as _CooldownPipStrip
		pip_bar.charge_01 = charge_01
		pip_bar.is_broken = is_broken
		pip_bar.is_paused = _controller.is_tri_broken
		pip_bar.accent_color = Color("#FF6A3A") if _controller.is_apex_overdrive else elem_col.lightened(0.18)
		pip_bar.queue_redraw()

		var broken_ov := w["broken_overlay"] as _CrackedBasaltBrokenOverlay
		broken_ov.visible = is_broken

	_update_reticle_overlay()


func _update_reticle_overlay() -> void:
	if not is_instance_valid(_reticle_overlay):
		return
	if _classic_layout or not is_instance_valid(_controller) or not _controller.is_active() or not _show_sprite_reticle:
		_reticle_overlay.visible = false
		return
	var head := _controller.get_active_head()
	if head.is_empty() or bool(head.get("is_broken", false)):
		_reticle_overlay.visible = false
		return
	var offset_px: Vector2 = head.get("reticle_offset_px", Vector2.ZERO) as Vector2
	_reticle_overlay.visible = true
	_reticle_overlay.target_pos = _boss_screen_anchor + offset_px
	_reticle_overlay.head_tag = "%s · %s" % [
		str(head.get("species_name", "")).to_upper(),
		str(TYPE_SHORT.get(str(head.get("element_type", "")), "DRG")),
	]
	_reticle_overlay.is_tri_broken = _controller.is_tri_broken
	_reticle_overlay.is_overdrive = _controller.is_apex_overdrive
	_reticle_overlay.font = _font
	_reticle_overlay.queue_redraw()


func _apply_lbl(lbl: Label, sz: int, col: Color, bold: bool) -> void:
	var f := _title_font if (bold and _title_font != null) else _font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


# ==============================================================================
# CRISP NEAREST-NEIGHBOR PIXEL-ART SUB-CONTROLS (0 StyleBoxFlat)
# ==============================================================================

class _PixelBasaltHPBar extends Control:
	var ratio: float = 1.0
	var fill_color: Color = Color("#46D678")
	var highlight_color: Color = Color("#B8FFCE")

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 6.0 or h < 4.0:
			return
		# Carved dark-bronze bezel + recessed obsidian trough
		draw_rect(Rect2(0.0, 0.0, w, h), Color("#5E4428"))
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), Color("#0C0D12"))
		var inner_w := w - 2.0
		var fill_w := floorf(inner_w * clampf(ratio, 0.0, 1.0))
		if fill_w >= 1.0:
			draw_rect(Rect2(1.0, 1.0, fill_w, h - 2.0), fill_color)
			draw_rect(Rect2(1.0, 1.0, fill_w, 1.0), highlight_color)
			draw_rect(Rect2(1.0, h - 2.0, fill_w, 1.0), fill_color.darkened(0.35))
		# Crisp 1px carved segment ticks at 33% and 66%
		for frac in [0.333, 0.666]:
			var tx := floorf(1.0 + inner_w * frac)
			draw_line(Vector2(tx, 1.0), Vector2(tx, h - 1.0), Color(0.05, 0.05, 0.08, 0.55), 1.0)


class _CooldownPipStrip extends Control:
	var charge_01: float = 0.0
	var is_broken: bool = false
	var is_paused: bool = false
	var accent_color: Color = Color("#F4A236")

	func _draw() -> void:
		var pip_w := 5.0
		var pip_h := 4.0
		var gap := 2.0
		var y0 := floorf((size.y - pip_h) * 0.5)
		var lit_count := int(floor(clampf(charge_01, 0.0, 1.0) * 3.0 + 0.001))
		for i in range(3):
			var x0 := float(i) * (pip_w + gap)
			draw_rect(Rect2(x0, y0, pip_w, pip_h), Color("#4A3622") if not is_broken else Color("#282426"))
			if is_broken:
				draw_rect(Rect2(x0 + 1.0, y0 + 1.0, pip_w - 2.0, pip_h - 2.0), Color("#151418"))
			elif i < lit_count:
				var c := Color("#7BFFB0") if is_paused else accent_color
				draw_rect(Rect2(x0 + 1.0, y0 + 1.0, pip_w - 2.0, pip_h - 2.0), c)
				draw_rect(Rect2(x0 + 1.0, y0 + 1.0, pip_w - 2.0, 1.0), c.lightened(0.45))
			else:
				draw_rect(Rect2(x0 + 1.0, y0 + 1.0, pip_w - 2.0, pip_h - 2.0), Color("#191A22"))


class _CrackedBasaltBrokenOverlay extends Control:
	var font: Font = null

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 16.0 or h < 12.0:
			return
		# Dark translucent cracked-basalt veil
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), Color(0.06, 0.06, 0.08, 0.64))
		# Crisp jagged pixel fracture lines across the shattered basalt plaque
		var crack_dark := Color(0.02, 0.02, 0.04, 0.92)
		var crack_edge := Color(0.55, 0.44, 0.34, 0.65)
		var segs := [
			[Vector2(6.0, 2.0), Vector2(18.0, 10.0), Vector2(14.0, 19.0), Vector2(26.0, h - 2.0)],
			[Vector2(w - 10.0, 2.0), Vector2(w - 22.0, 12.0), Vector2(w - 16.0, 21.0), Vector2(w - 28.0, h - 2.0)],
			[Vector2(18.0, 10.0), Vector2(floorf(w * 0.5), 14.0), Vector2(w - 22.0, 12.0)],
		]
		for poly in segs:
			for si in range((poly as Array).size() - 1):
				var a: Vector2 = poly[si]
				var b: Vector2 = poly[si + 1]
				draw_line(a + Vector2(1.0, 1.0), b + Vector2(1.0, 1.0), crack_edge, 1.0)
				draw_line(a, b, crack_dark, 1.0)
		# Centered carved obsidian BROKEN stamp
		var stamp_w := 44.0
		var stamp_h := 10.0
		var sx := floorf((w - stamp_w) * 0.5)
		var sy := floorf((h - stamp_h) * 0.5)
		draw_rect(Rect2(sx, sy, stamp_w, stamp_h), Color("#5A342C"))
		draw_rect(Rect2(sx + 1.0, sy + 1.0, stamp_w - 2.0, stamp_h - 2.0), Color("#181113"))
		if font != null:
			draw_string(font, Vector2(sx, sy + 7.5), "BROKEN", HORIZONTAL_ALIGNMENT_CENTER, stamp_w, 5, Color("#E07462"))


class _SpriteReticleOverlay extends Control:
	var target_pos: Vector2 = Vector2(260.0, 96.0)
	var head_tag: String = ""
	var anim_time: float = 0.0
	var is_tri_broken: bool = false
	var is_overdrive: bool = false
	var font: Font = null

	func _draw() -> void:
		var c := Vector2(floorf(target_pos.x), floorf(target_pos.y))
		var pulse := floorf(sin(anim_time * 6.5) * 1.5)
		var r := 12.0 + pulse
		var main_col := Color("#7BFFB0") if is_tri_broken else (Color("#FF6842") if is_overdrive else Color("#FFD24D"))
		var hi_col := Color("#FFFCE0")
		var sh_col := Color(0.05, 0.04, 0.03, 0.85)
		var arm := 5.0

		# Four crisp nearest-neighbor golden-amber corner L-brackets with 1px drop shadow
		var corners := [
			[Vector2(-1.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(1.0, -1.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(-1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
			[Vector2(1.0, 1.0), Vector2(-1.0, 0.0), Vector2(0.0, -1.0)],
		]
		for cd in corners:
			var sgn: Vector2 = cd[0]
			var dx: Vector2 = cd[1]
			var dy: Vector2 = cd[2]
			var p := c + sgn * r
			draw_line(p + Vector2(1.0, 1.0), p + dx * arm + Vector2(1.0, 1.0), sh_col, 2.0)
			draw_line(p + Vector2(1.0, 1.0), p + dy * arm + Vector2(1.0, 1.0), sh_col, 2.0)
			draw_line(p, p + dx * arm, main_col, 2.0)
			draw_line(p, p + dy * arm, main_col, 2.0)
			draw_rect(Rect2(p.x - 0.5, p.y - 0.5, 1.0, 1.0), hi_col)

		# Crisp cardinal crosshair ticks + center amber pixel dot
		draw_rect(Rect2(c.x - 1.0, c.y - 1.0, 2.0, 2.0), hi_col)
		for tick_dir: Vector2 in [Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0), Vector2(1.0, 0.0)]:
			var t0 := c + tick_dir * (r + 1.0)
			var t1 := c + tick_dir * (r + 3.0)
			draw_line(t0, t1, main_col, 1.0)

		# Compact floating target pill directly under the sprite reticle
		if font != null and not head_tag.is_empty():
			var tw := 64.0
			var tx := floorf(c.x - tw * 0.5)
			var ty := floorf(c.y + r + 4.0)
			draw_rect(Rect2(tx, ty, tw, 9.0), Color("#8C6239"))
			draw_rect(Rect2(tx + 1.0, ty + 1.0, tw - 2.0, 7.0), Color(0.09, 0.09, 0.12, 0.90))
			draw_string(font, Vector2(tx, ty + 6.5), head_tag, HORIZONTAL_ALIGNMENT_CENTER, tw, 5, main_col)

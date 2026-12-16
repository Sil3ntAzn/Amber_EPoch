class_name FuseCruciblePopup
extends CanvasLayer

## Gen 5 Paleo-Tech Fuse Crucible DNA Splicing UI (res://ui/fuse_crucible_popup.gd).
## Displays Forward (Head A + Body B) and Reversed (Head B + Body A) fusions side-by-side
## for any Original×Original, Original×Ported, or Ported×Ported pair, with live stat/type
## calculation via GameState.compute_fusion_stats() and per-preview [V] CYCLE VARIANT
## toggles (BADASS / REFERENCE / custom alts) powered by FusionSpriteBuilder.

signal fusion_completed(party_index: int, creature: Dictionary)
signal variant_cycled(orientation: String, variant: String, index: int)
signal closed

@export var pixel_font: Font

var _eligible_indices: Array[int] = []
var _slot_a_pos: int = 0
var _slot_b_pos: int = 1
var _focused_orientation: String = "forward" # "forward" | "reversed"

var _forward_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var _forward_variant_idx: int = 0
var _reversed_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var _reversed_variant_idx: int = 0

var _pair_a_lbl: Label = null
var _pair_b_lbl: Label = null
var _status_lbl: Label = null

var _fwd_sprite: TextureRect = null
var _fwd_name_lbl: Label = null
var _fwd_info_lbl: Label = null
var _fwd_var_btn: Button = null
var _fwd_fuse_btn: Button = null

var _rev_sprite: TextureRect = null
var _rev_name_lbl: Label = null
var _rev_info_lbl: Label = null
var _rev_var_btn: Button = null
var _rev_fuse_btn: Button = null


func setup(p_font: Font = null) -> void:
	if p_font != null:
		pixel_font = p_font


func _ready() -> void:
	layer = 82
	process_mode = Node.PROCESS_MODE_ALWAYS
	PortedDexLoader.ensure_loaded()
	_rebuild_eligible_list()
	_build_ui()
	_refresh_previews()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_V:
				get_viewport().set_input_as_handled()
				if _focused_orientation == "reversed":
					cycle_reversed_variant()
				else:
					cycle_forward_variant()
			elif k.keycode == KEY_LEFT or k.keycode == KEY_A:
				_focused_orientation = "forward"
			elif k.keycode == KEY_RIGHT or k.keycode == KEY_D:
				_focused_orientation = "reversed"


func _rebuild_eligible_list() -> void:
	_eligible_indices.clear()
	for i in range(GameState.party.size()):
		if not bool(GameState.party[i].get("is_fused", false)):
			_eligible_indices.append(i)
	_slot_a_pos = 0
	_slot_b_pos = mini(1, maxi(0, _eligible_indices.size() - 1))


func set_pair_indices(party_idx_a: int, party_idx_b: int) -> bool:
	_rebuild_eligible_list()
	var pos_a := _eligible_indices.find(party_idx_a)
	var pos_b := _eligible_indices.find(party_idx_b)
	if pos_a < 0 or pos_b < 0 or pos_a == pos_b:
		return false
	_slot_a_pos = pos_a
	_slot_b_pos = pos_b
	_forward_variant = FusionSpriteBuilder.VARIANT_BADASS
	_forward_variant_idx = 0
	_reversed_variant = FusionSpriteBuilder.VARIANT_BADASS
	_reversed_variant_idx = 0
	_refresh_previews()
	return true


func get_selected_party_pair() -> Vector2i:
	if _eligible_indices.size() < 2:
		return Vector2i(-1, -1)
	return Vector2i(_eligible_indices[_slot_a_pos], _eligible_indices[_slot_b_pos])


func cycle_slot_a(delta: int) -> void:
	if _eligible_indices.size() < 2:
		return
	_slot_a_pos = posmod(_slot_a_pos + delta, _eligible_indices.size())
	if _slot_a_pos == _slot_b_pos:
		_slot_a_pos = posmod(_slot_a_pos + (1 if delta >= 0 else -1), _eligible_indices.size())
	_forward_variant_idx = 0
	_reversed_variant_idx = 0
	_refresh_previews()


func cycle_slot_b(delta: int) -> void:
	if _eligible_indices.size() < 2:
		return
	_slot_b_pos = posmod(_slot_b_pos + delta, _eligible_indices.size())
	if _slot_b_pos == _slot_a_pos:
		_slot_b_pos = posmod(_slot_b_pos + (1 if delta >= 0 else -1), _eligible_indices.size())
	_forward_variant_idx = 0
	_reversed_variant_idx = 0
	_refresh_previews()


func cycle_forward_variant() -> Dictionary:
	_focused_orientation = "forward"
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return {}
	var h_id := str(GameState.party[pair.x].get("species_id", "")).to_lower()
	var b_id := str(GameState.party[pair.y].get("species_id", "")).to_lower()
	var probe := {
		"head_species_id": h_id,
		"body_species_id": b_id,
		"fusion_sprite_variant": _forward_variant,
		"fusion_sprite_index": _forward_variant_idx,
	}
	var next_slot := FusionSpriteBuilder.cycle_fusion_variant(probe)
	_forward_variant = str(next_slot.get("variant", FusionSpriteBuilder.VARIANT_BADASS))
	_forward_variant_idx = int(next_slot.get("index", 0))
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("forward", _forward_variant, _forward_variant_idx)
	return next_slot


func cycle_reversed_variant() -> Dictionary:
	_focused_orientation = "reversed"
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return {}
	var h_id := str(GameState.party[pair.y].get("species_id", "")).to_lower()
	var b_id := str(GameState.party[pair.x].get("species_id", "")).to_lower()
	var probe := {
		"head_species_id": h_id,
		"body_species_id": b_id,
		"fusion_sprite_variant": _reversed_variant,
		"fusion_sprite_index": _reversed_variant_idx,
	}
	var next_slot := FusionSpriteBuilder.cycle_fusion_variant(probe)
	_reversed_variant = str(next_slot.get("variant", FusionSpriteBuilder.VARIANT_BADASS))
	_reversed_variant_idx = int(next_slot.get("index", 0))
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("reversed", _reversed_variant, _reversed_variant_idx)
	return next_slot


func confirm_fusion(use_reversed: bool = false, auto_save: bool = false) -> Dictionary:
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return { "ok": false, "reason": "need_two_unfused" }

	var head_idx: int = pair.y if use_reversed else pair.x
	var body_idx: int = pair.x if use_reversed else pair.y
	var chosen_var: String = _reversed_variant if use_reversed else _forward_variant
	var chosen_idx: int = _reversed_variant_idx if use_reversed else _forward_variant_idx

	var res := GameState.fuse_party_members(head_idx, body_idx, chosen_var, chosen_idx, auto_save)
	if not bool(res.get("ok", false)):
		return res

	var fused_mon: Dictionary = res["creature"] as Dictionary
	if AudioManager != null:
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(str(fused_mon.get("head_species_id", "")), 1.0)
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "✦ SPLICED %s (%s)! ✦" % [str(fused_mon.get("display_name", "???")).to_upper(), chosen_var.to_upper()]
	fusion_completed.emit(int(res["party_index"]), fused_mon)
	_rebuild_eligible_list()
	_refresh_previews()
	return res


func close_popup() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.07, 0.84)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.13, 0.98), Color(0.76, 0.44, 1.0), 2, 6))
	margin.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	frame.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "✦ FUSE CRUCIBLE — DNA SPLICER ✦"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, Color(1.0, 0.86, 0.36))
	hdr.add_child(title)

	var close_btn := _make_btn("CLOSE", Color(0.28, 0.12, 0.14), Color(0.92, 0.38, 0.42))
	close_btn.pressed.connect(close_popup)
	hdr.add_child(close_btn)

	# Party Pair Selector Row (Creature A <-> Creature B)
	var sel_row := HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 4)
	vbox.add_child(sel_row)

	var a_prev := _make_btn("<", Color(0.11, 0.15, 0.24), Color(0.24, 0.92, 1.0))
	a_prev.pressed.connect(cycle_slot_a.bind(-1))
	sel_row.add_child(a_prev)

	_pair_a_lbl = Label.new()
	_pair_a_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_a_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_pair_a_lbl, 7, Color(0.40, 0.94, 1.0))
	sel_row.add_child(_pair_a_lbl)

	var a_next := _make_btn(">", Color(0.11, 0.15, 0.24), Color(0.24, 0.92, 1.0))
	a_next.pressed.connect(cycle_slot_a.bind(1))
	sel_row.add_child(a_next)

	var plus_lbl := Label.new()
	plus_lbl.text = "  ×  "
	_style_label(plus_lbl, 8, Color(1.0, 0.80, 0.28))
	sel_row.add_child(plus_lbl)

	var b_prev := _make_btn("<", Color(0.16, 0.12, 0.24), Color(0.84, 0.50, 1.0))
	b_prev.pressed.connect(cycle_slot_b.bind(-1))
	sel_row.add_child(b_prev)

	_pair_b_lbl = Label.new()
	_pair_b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_pair_b_lbl, 7, Color(0.88, 0.62, 1.0))
	sel_row.add_child(_pair_b_lbl)

	var b_next := _make_btn(">", Color(0.16, 0.12, 0.24), Color(0.84, 0.50, 1.0))
	b_next.pressed.connect(cycle_slot_b.bind(1))
	sel_row.add_child(b_next)

	# Side-by-Side Forward (A+B) & Reversed (B+A) Preview Cards
	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 6)
	vbox.add_child(cards)

	var fwd_parts := _build_preview_card("FORWARD (HEAD A + BODY B)", Color(0.22, 0.92, 1.0), false)
	cards.add_child(fwd_parts["panel"] as Control)
	_fwd_sprite = fwd_parts["sprite"] as TextureRect
	_fwd_name_lbl = fwd_parts["name"] as Label
	_fwd_info_lbl = fwd_parts["info"] as Label
	_fwd_var_btn = fwd_parts["var_btn"] as Button
	_fwd_fuse_btn = fwd_parts["fuse_btn"] as Button

	var rev_parts := _build_preview_card("REVERSED (HEAD B + BODY A)", Color(1.0, 0.68, 0.24), true)
	cards.add_child(rev_parts["panel"] as Control)
	_rev_sprite = rev_parts["sprite"] as TextureRect
	_rev_name_lbl = rev_parts["name"] as Label
	_rev_info_lbl = rev_parts["info"] as Label
	_rev_var_btn = rev_parts["var_btn"] as Button
	_rev_fuse_btn = rev_parts["fuse_btn"] as Button

	_status_lbl = Label.new()
	_status_lbl.text = "[V] Cycle Variant (BADASS / REFERENCE)   |   Works for Mesozoic × Ported pairs!"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, Color(0.72, 0.84, 0.94))
	vbox.add_child(_status_lbl)


func _build_preview_card(heading: String, accent: Color, is_reversed: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.15, 0.98), accent, 1, 5))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)

	var h := Label.new()
	h.text = heading
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(h, 6, accent)
	v.add_child(h)

	var spr := TextureRect.new()
	spr.custom_minimum_size = Vector2(56.0, 56.0)
	spr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(spr)

	var name_l := Label.new()
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(name_l, 8, Color(1.0, 0.94, 0.48))
	v.add_child(name_l)

	var info_l := Label.new()
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(info_l, 6, Color(0.84, 0.92, 0.98))
	v.add_child(info_l)

	var var_btn := _make_btn("[V] CYCLE VARIANT (BADASS)", Color(0.16, 0.12, 0.26), Color(0.82, 0.50, 1.0))
	if is_reversed:
		var_btn.pressed.connect(func() -> void: cycle_reversed_variant())
	else:
		var_btn.pressed.connect(func() -> void: cycle_forward_variant())
	v.add_child(var_btn)

	var fuse_btn := _make_btn("⚡ FUSE REVERSED" if is_reversed else "⚡ FUSE FORWARD", accent.darkened(0.68), accent)
	fuse_btn.pressed.connect(func() -> void: confirm_fusion(is_reversed, false))
	v.add_child(fuse_btn)

	return {
		"panel": panel,
		"sprite": spr,
		"name": name_l,
		"info": info_l,
		"var_btn": var_btn,
		"fuse_btn": fuse_btn,
	}


func _refresh_previews() -> void:
	if _pair_a_lbl == null:
		return
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		_pair_a_lbl.text = "NEED 2 UNFUSED"
		_pair_b_lbl.text = "PARTY MEMBERS"
		_fwd_fuse_btn.disabled = true
		_rev_fuse_btn.disabled = true
		_fwd_var_btn.disabled = true
		_rev_var_btn.disabled = true
		_fwd_name_lbl.text = "---"
		_rev_name_lbl.text = "---"
		_fwd_info_lbl.text = "Catch or defuse at least 2 unfused creatures to splice DNA."
		_rev_info_lbl.text = ""
		return

	var mon_a: Dictionary = GameState.party[pair.x]
	var mon_b: Dictionary = GameState.party[pair.y]
	var sp_a := str(mon_a.get("species_id", "")).to_lower()
	var sp_b := str(mon_b.get("species_id", "")).to_lower()
	var lv := clampi(int(round(float(int(mon_a.get("level", 1)) + int(mon_b.get("level", 1))) * 0.5)), 1, GameState.MAX_LEVEL)
	var shiny := bool(mon_a.get("is_shiny", false)) or bool(mon_b.get("is_shiny", false))

	_pair_a_lbl.text = "A: %s Lv.%d" % [str(mon_a.get("display_name", sp_a.capitalize())).to_upper(), int(mon_a.get("level", 1))]
	_pair_b_lbl.text = "B: %s Lv.%d" % [str(mon_b.get("display_name", sp_b.capitalize())).to_upper(), int(mon_b.get("level", 1))]

	_fwd_fuse_btn.disabled = false
	_rev_fuse_btn.disabled = false
	_fwd_var_btn.disabled = false
	_rev_var_btn.disabled = false

	# Forward Preview (Head A + Body B)
	var fwd_calc := GameState.compute_fusion_stats(sp_a, sp_b, lv, mon_a, mon_b)
	var fwd_vis := FusionSpriteBuilder.apply_fusion_visual(_fwd_sprite, sp_a, sp_b, shiny, "", _forward_variant, _forward_variant_idx)
	_fwd_name_lbl.text = str(fwd_calc["display_name"]).to_upper()
	var f_bs: Dictionary = fwd_calc["base_stats"] as Dictionary
	_fwd_info_lbl.text = "%s\nHP %d  ATK %d  SPA %d  SPE %d" % [
		" / ".join(PackedStringArray(fwd_calc["types"] as Array)).to_upper(),
		int(f_bs["hp"]), int(f_bs["atk"]), int(f_bs["sp_atk"]), int(f_bs["spd"]),
	]
	var fwd_src := "CUSTOM" if bool(fwd_vis.get("is_custom_sprite", false)) else "SHADER"
	_fwd_var_btn.text = "[V] %s (%s)" % [_forward_variant.to_upper(), fwd_src]

	# Reversed Preview (Head B + Body A)
	var rev_calc := GameState.compute_fusion_stats(sp_b, sp_a, lv, mon_b, mon_a)
	var rev_vis := FusionSpriteBuilder.apply_fusion_visual(_rev_sprite, sp_b, sp_a, shiny, "", _reversed_variant, _reversed_variant_idx)
	_rev_name_lbl.text = str(rev_calc["display_name"]).to_upper()
	var r_bs: Dictionary = rev_calc["base_stats"] as Dictionary
	_rev_info_lbl.text = "%s\nHP %d  ATK %d  SPA %d  SPE %d" % [
		" / ".join(PackedStringArray(rev_calc["types"] as Array)).to_upper(),
		int(r_bs["hp"]), int(r_bs["atk"]), int(r_bs["sp_atk"]), int(r_bs["spd"]),
	]
	var rev_src := "CUSTOM" if bool(rev_vis.get("is_custom_sprite", false)) else "SHADER"
	_rev_var_btn.text = "[V] %s (%s)" % [_reversed_variant.to_upper(), rev_src]


func _make_btn(text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.18), border, 2, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	return btn


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)

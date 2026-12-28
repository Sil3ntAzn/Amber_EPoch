class_name FossilNurseryPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Fossil Nursery & Egg Incubator Console (res://ui/fossil_nursery_popup.gd).
## Allows depositing/withdrawing up to 2 parents, shows live Egg Group compatibility,
## IV/Nature relic inheritance preview (Destiny/Conduit Knot, Everstone/Amber Anchor),
## Masuda Shiny bonus badge, 256-step incubation progress, and Claim Egg button.

signal closed
signal egg_claimed(party_index: int, egg: Dictionary)

const COL_BG: Color = Color(0.05, 0.08, 0.14, 0.98)
const COL_CARD: Color = Color(0.09, 0.13, 0.21, 0.96)
const COL_AMBER: Color = Color("#FFB020")
const COL_CYAN: Color = Color("#00E5FF")
const COL_EMERALD: Color = Color(0.30, 0.94, 0.62)
const COL_RED: Color = Color(0.96, 0.36, 0.40)

@export var pixel_font: Font

var _parent_slots_box: HBoxContainer = null
var _compat_lbl: Label = null
var _step_lbl: Label = null
var _claim_egg_btn: Button = null
var _party_list_box: VBoxContainer = null
var _status_lbl: Label = null
var _close_btn: Button = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_refresh_ui()
	if GameState != null:
		if not GameState.nursery_changed.is_connected(_refresh_ui):
			GameState.nursery_changed.connect(_refresh_ui)
		if not GameState.party_changed.is_connected(_refresh_ui):
			GameState.party_changed.connect(_refresh_ui)


func _exit_tree() -> void:
	if GameState != null:
		if GameState.nursery_changed.is_connected(_refresh_ui):
			GameState.nursery_changed.disconnect(_refresh_ui)
		if GameState.party_changed.is_connected(_refresh_ui):
			GameState.party_changed.disconnect(_refresh_ui)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	else:
		BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(362.0, 224.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	vbox.add_child(head)

	var title := Label.new()
	title.text = "FOSSIL NURSERY — EGG INCUBATOR"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 9, MesozoicUIStyle.COL_AMBER_BRIGHT)
	head.add_child(title)

	_step_lbl = Label.new()
	_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_step_lbl, 6, MesozoicUIStyle.COL_MUTED_SAND)
	head.add_child(_step_lbl)

	# Parent Slots (2 Columns)
	_parent_slots_box = HBoxContainer.new()
	_parent_slots_box.add_theme_constant_override("separation", 5)
	vbox.add_child(_parent_slots_box)

	# Compatibility & Egg Claim Bar
	var compat_panel := PanelContainer.new()
	compat_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	vbox.add_child(compat_panel)

	var compat_row := HBoxContainer.new()
	compat_row.add_theme_constant_override("separation", 6)
	compat_panel.add_child(compat_row)

	_compat_lbl = Label.new()
	_compat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_compat_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT)
	compat_row.add_child(_compat_lbl)

	_claim_egg_btn = _make_button("CLAIM EGG!", 7, Color(0.22, 0.18, 0.06), MesozoicUIStyle.COL_AMBER_GOLD)
	MesozoicUIStyle.style_bronze_button(_claim_egg_btn, pixel_font, 7, true)
	_claim_egg_btn.custom_minimum_size = Vector2(78.0, 22.0)
	_claim_egg_btn.pressed.connect(_on_claim_egg_pressed)
	compat_row.add_child(_claim_egg_btn)

	# Party Deposit List
	var party_hdr := Label.new()
	party_hdr.text = "PARTY — SELECT A CREATURE TO DEPOSIT (UNFUSE FUSIONS FIRST)"
	_style_label(party_hdr, 6, MesozoicUIStyle.COL_MUTED_SAND)
	vbox.add_child(party_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	vbox.add_child(scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_right", 4)
	scroll.add_child(scroll_pad)

	_party_list_box = VBoxContainer.new()
	_party_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_list_box.add_theme_constant_override("separation", 3)
	scroll_pad.add_child(_party_list_box)

	# Footer
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	var pill_back := InputPromptPill.new()
	pill_back.configure("ui_cancel", "EXIT", MesozoicUIStyle.COL_BRONZE_LIGHT, "ESC", "B", true, pixel_font)
	foot.add_child(pill_back)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.clip_text = true
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, COL_EMERALD)
	foot.add_child(_status_lbl)

	_close_btn = _make_button("CLOSE", 7)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 7, false, true)
	_close_btn.custom_minimum_size = Vector2(58.0, 0.0)
	_close_btn.pressed.connect(close)
	foot.add_child(_close_btn)


func _refresh_ui() -> void:
	if not is_instance_valid(_parent_slots_box) or GameState == null:
		return

	# Step progress readout
	var egg_ready := not GameState.nursery_egg_ready.is_empty()
	if is_instance_valid(_step_lbl):
		if egg_ready:
			_step_lbl.text = "★ EGG READY!"
			_step_lbl.add_theme_color_override("font_color", COL_AMBER)
		else:
			_step_lbl.text = "STEPS: %d/%d" % [GameState.nursery_step_counter, NurseryManager.EGG_SPAWN_STEPS]
			_step_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_GOLD)

	# Rebuild 2 parent cards
	for ch in _parent_slots_box.get_children():
		_parent_slots_box.remove_child(ch)
		ch.queue_free()

	var focusables: Array[Control] = []
	for slot_idx in range(NurseryManager.MAX_PARENTS):
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var has_parent := slot_idx < GameState.nursery_parents.size()
		card.add_theme_stylebox_override("panel", _make_style(Color("#15161B"), MesozoicUIStyle.COL_AMBER_GOLD if has_parent else MesozoicUIStyle.COL_BRONZE_DIM, 1, 4))
		_parent_slots_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		card.add_child(cv)

		if has_parent:
			var p: Dictionary = GameState.nursery_parents[slot_idx]
			var sp_id := str(p.get("species_id", ""))
			var groups := NurseryManager.get_species_egg_groups(sp_id)
			var held := str(p.get("held_item", "")).replace("_", " ").to_upper()
			var p_is_sh := bool(p.get("is_shiny", p.get("shiny", false)))
			var phb := HBoxContainer.new()
			phb.add_theme_constant_override("separation", 4)
			cv.add_child(phb)
			var pico := TextureRect.new()
			pico.custom_minimum_size = Vector2(22.0, 22.0)
			pico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			FusionSpriteBuilder.apply_creature_icon(pico, p)
			phb.add_child(pico)
			var ptxt := VBoxContainer.new()
			ptxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ptxt.add_theme_constant_override("separation", 1)
			phb.add_child(ptxt)
			var top_l := Label.new()
			top_l.text = "S%d: %s%s Lv.%d" % [slot_idx + 1, "★" if p_is_sh else "", str(p.get("display_name", "?")).to_upper(), int(p.get("level", 1))]
			top_l.clip_text = true
			_style_label(top_l, 6, COL_AMBER)
			ptxt.add_child(top_l)

			var grp_l := Label.new()
			grp_l.text = "GRP: %s" % "/".join(groups).replace("_", " ").to_upper()
			grp_l.clip_text = true
			_style_label(grp_l, 5, Color(0.76, 0.88, 0.96))
			ptxt.add_child(grp_l)

			var sub_l := Label.new()
			sub_l.text = "%s · %s" % [
				str(p.get("nature", "hardy")).to_upper(),
				held if not held.is_empty() else "NO RELIC",
			]
			sub_l.clip_text = true
			_style_label(sub_l, 5, Color(0.86, 0.82, 0.72))
			ptxt.add_child(sub_l)

			var w_btn := _make_button("WITHDRAW", 6)
			MesozoicUIStyle.style_bronze_button(w_btn, pixel_font, 6, false)
			var cap_slot := slot_idx
			w_btn.pressed.connect(func() -> void: _on_withdraw_pressed(cap_slot))
			cv.add_child(w_btn)
			focusables.append(w_btn)
		else:
			var empty_l := Label.new()
			empty_l.text = "PARENT SLOT %d\n[EMPTY INCUBATION BAY]" % (slot_idx + 1)
			empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_l.custom_minimum_size = Vector2(0.0, 34.0)
			empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_style_label(empty_l, 6, Color(0.50, 0.58, 0.68))
			cv.add_child(empty_l)

	# Compatibility readout
	if GameState.nursery_parents.size() < 2:
		_compat_lbl.text = "Place 2 compatible creatures above. Hold Destiny/Conduit Knot (5 IVs) or Everstone/Amber Anchor (Nature)."
		_compat_lbl.add_theme_color_override("font_color", Color(0.78, 0.88, 0.96))
	else:
		var compat := NurseryManager.check_compatibility(GameState.nursery_parents[0], GameState.nursery_parents[1])
		_compat_lbl.text = str(compat.get("message", ""))
		_compat_lbl.add_theme_color_override("font_color", COL_EMERALD if bool(compat.get("compatible", false)) else COL_RED)

	# Claim Egg button
	if is_instance_valid(_claim_egg_btn):
		_claim_egg_btn.disabled = not egg_ready
		_claim_egg_btn.text = "★ CLAIM EGG!" if egg_ready else "NO EGG YET"
		if egg_ready:
			focusables.append(_claim_egg_btn)

	# Party list
	for ch in _party_list_box.get_children():
		_party_list_box.remove_child(ch)
		ch.queue_free()

	var nursery_full := GameState.nursery_parents.size() >= NurseryManager.MAX_PARENTS
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		var is_egg := bool(mon.get("is_egg", false))
		var is_fused := bool(mon.get("is_fused", false)) or bool(mon.get("is_triple_fused", false))

		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_stylebox_override("panel", _make_style(Color("#17181E"), MesozoicUIStyle.COL_BRONZE_DIM, 1, 3))
		_party_list_box.add_child(row)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var row_ico := TextureRect.new()
		row_ico.custom_minimum_size = Vector2(18.0, 18.0)
		row_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		row_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if is_egg:
			row_ico.texture = HD2DMenuIcons.get_menu_icon("treasure", COL_AMBER)
		else:
			FusionSpriteBuilder.apply_creature_icon(row_ico, mon)
		hbox.add_child(row_ico)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_egg:
			var rem := maxi(0, int(mon.get("hatch_steps_remaining", 0)))
			lbl.text = "[EGG] FOSSIL EGG  —  %d STEPS TO HATCH" % rem
			_style_label(lbl, 7, COL_AMBER)
		else:
			var sp_id := str(mon.get("species_id", ""))
			var groups := "/".join(NurseryManager.get_species_egg_groups(sp_id)).replace("_", " ").to_upper()
			var held := str(mon.get("held_item", "")).replace("_", " ").to_upper()
			var m_sh := bool(mon.get("is_shiny", mon.get("shiny", false)))
			var tag := " [FUSED]" if is_fused else ""
			lbl.text = "%s%s Lv.%d (%s)%s %s" % [
				"★" if m_sh else "",
				str(mon.get("display_name", "?")).to_upper(),
				int(mon.get("level", 1)),
				groups,
				tag,
				("[%s]" % held) if not held.is_empty() else "",
			]
			_style_label(lbl, 6, Color(0.94, 0.96, 1.0) if not is_fused else Color(0.76, 0.54, 0.58))
		hbox.add_child(lbl)

		var dep_btn := _make_button("EGG" if is_egg else ("UNFUSE" if is_fused else "DEPOSIT"), 6)
		dep_btn.disabled = is_egg or is_fused or nursery_full
		MesozoicUIStyle.style_bronze_button(dep_btn, pixel_font, 6, not dep_btn.disabled)
		dep_btn.custom_minimum_size = Vector2(58.0, 0.0)
		var cap_i := i
		dep_btn.pressed.connect(func() -> void: _on_deposit_pressed(cap_i))
		hbox.add_child(dep_btn)
		if not dep_btn.disabled:
			focusables.append(dep_btn)

	focusables.append(_close_btn)
	UIFocusHelper.wire_vertical_list(focusables, false)
	UIFocusHelper.focus_first_valid(focusables, 0)


func _on_deposit_pressed(party_idx: int) -> void:
	var res := NurseryManager.deposit_parent(party_idx, true)
	if bool(res.get("ok", false)):
		_set_status(str(res.get("message", "Deposited!")), COL_EMERALD)
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	else:
		_set_status(str(res.get("message", "Cannot deposit.")), COL_RED)
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
	_refresh_ui()


func _on_withdraw_pressed(slot_idx: int) -> void:
	var res := NurseryManager.withdraw_parent(slot_idx, true)
	if bool(res.get("ok", false)):
		_set_status(str(res.get("message", "Withdrawn!")), COL_CYAN)
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	else:
		_set_status(str(res.get("message", "Cannot withdraw.")), COL_RED)
	_refresh_ui()


func _on_claim_egg_pressed() -> void:
	var res := NurseryManager.claim_ready_egg(true)
	if bool(res.get("ok", false)):
		_set_status(str(res.get("message", "Egg added to party!")), COL_AMBER)
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		egg_claimed.emit(int(res.get("party_index", -1)), res.get("egg", {}) as Dictionary)
	else:
		_set_status(str(res.get("message", "Cannot claim Egg.")), COL_RED)
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
	_refresh_ui()


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _make_button(text: String, font_sz: int = 7, bg: Color = Color(0.11, 0.16, 0.25), border: Color = Color(0.32, 0.54, 0.72)) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), COL_CYAN, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.14), COL_AMBER, 2, 3))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.07, 0.09, 0.13), Color(0.22, 0.26, 0.34), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.58))
	return btn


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

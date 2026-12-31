class_name NoticeBoardModal
extends CanvasLayer

## Handcrafted Beveled 9-Slice Weathered-Timber & Aged-Bronze Town Notice Board Modal
## (res://ui/notice_board_modal.gd).
## - Dimmed full-screen modal backdrop (#0A0B0E @ ~62% opacity) suppressing LURE / REPEL HUD bleed.
## - 64x64 9-slice weathered-timber & aged-bronze (#8C6239) outer frame with heavy L-shaped corner
##   brackets, gleaming brass rivets, carved miniature ammonite corner reliefs, and rich dark-cork /
##   carved-basalt (#1A1B20 -> #2D231B) textured fiber backing.
## - Mathematically coiled 26x26 golden-amber 16-bit logarithmic Ammonite fossil spiral seal with
##   glowing golden radial chamber septa in the header plaque.
## - Distinct pinned parchment/timber placard strips for LOCAL TIP & BULLETIN with brass pushpins.
## - Isolated layered field-paper Help-Desk Quest Card with 4 brass corner tacks, soft drop shadows,
##   stitched glowing emerald [READY TO CLAIM!] ribbon, official Pokémon currency (₽ Pokédollar icon
##   & ₽600 formatting), and chunky beveled amber-gold CTA button with 4 corner rivets.
## - Interactive beveled Town Directory facility buttons navigable via mouse click or Left/Right keys,
##   plus smooth fade + scale open/close transitions.

signal quest_action_pressed
signal close_pressed
signal facility_inspected(index: int, raw_entry: String)

static var _tex_cache: Dictionary = {}
static var _style_cache: Dictionary = {}

var _board_ref: TownNoticeBoard = null
var _status_flash_msg: String = ""
var _cta_button: Button = null
var _card_root: PanelContainer = null
var _backdrop: ColorRect = null
var _vignette: TextureRect = null
var _facility_buttons: Array[Button] = []
var _facility_raw_entries: PackedStringArray = PackedStringArray()
var _selected_facility_idx: int = -1
var _facility_info_panel: PanelContainer = null
var _facility_info_label: Label = null
var _is_closing: bool = false
var _transition_tween: Tween = null


func configure(board: TownNoticeBoard, status_flash: String = "") -> void:
	_board_ref = board
	_status_flash_msg = status_flash


func _ready() -> void:
	name = "TownNoticeBoardModalLayer"
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	_play_open_transition()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func rebuild(status_flash: String = "") -> void:
	_status_flash_msg = status_flash
	var keep_fac := _selected_facility_idx
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
		_transition_tween = null
	for ch in get_children():
		ch.queue_free()
	_cta_button = null
	_card_root = null
	_backdrop = null
	_vignette = null
	_facility_buttons.clear()
	_facility_raw_entries = PackedStringArray()
	_facility_info_panel = null
	_facility_info_label = null
	_build_ui()
	if keep_fac >= 0 and keep_fac < _facility_buttons.size():
		select_facility(keep_fac, false)


func _play_open_transition() -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_card_root):
		return
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_card_root.pivot_offset = _card_root.size * 0.5
	_card_root.modulate.a = 0.0
	_card_root.scale = Vector2(0.96, 0.96)
	if is_instance_valid(_backdrop):
		_backdrop.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card_root, "modulate:a", 1.0, 0.14)
	tw.tween_property(_card_root, "scale", Vector2.ONE, 0.14)
	if is_instance_valid(_backdrop):
		tw.tween_property(_backdrop, "modulate:a", 1.0, 0.12)
	_transition_tween = tw


func play_close_transition(on_finished: Callable = Callable()) -> void:
	if _is_closing:
		return
	_is_closing = true
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_card_root) or not is_inside_tree():
		if on_finished.is_valid():
			on_finished.call()
		queue_free()
		return
	_card_root.pivot_offset = _card_root.size * 0.5
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_card_root, "modulate:a", 0.0, 0.12)
	tw.tween_property(_card_root, "scale", Vector2(0.95, 0.95), 0.12)
	if is_instance_valid(_backdrop):
		tw.tween_property(_backdrop, "modulate:a", 0.0, 0.12)
	if is_instance_valid(_vignette):
		tw.tween_property(_vignette, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(func() -> void:
		if on_finished.is_valid():
			on_finished.call()
		queue_free()
	)
	_transition_tween = tw


func step_facility_selection(delta: int) -> void:
	if _facility_buttons.is_empty():
		return
	var next_idx: int
	if _selected_facility_idx < 0:
		next_idx = 0 if delta >= 0 else (_facility_buttons.size() - 1)
	else:
		next_idx = posmod(_selected_facility_idx + delta, _facility_buttons.size())
	select_facility(next_idx, true)


func select_facility(idx: int, play_sound: bool = true) -> void:
	if idx < 0 or idx >= _facility_buttons.size():
		_selected_facility_idx = -1
		if is_instance_valid(_facility_info_panel):
			_facility_info_panel.visible = false
		_refresh_facility_button_styles()
		return
	_selected_facility_idx = idx
	_refresh_facility_button_styles()
	var raw_entry := str(_facility_raw_entries[idx]) if idx < _facility_raw_entries.size() else ""
	var meta := compact_facility_pill_meta(raw_entry)
	if is_instance_valid(_facility_info_panel) and is_instance_valid(_facility_info_label):
		_facility_info_label.text = "%s — %s" % [raw_entry.to_upper(), str(meta.get("desc", "Town facility open to visitors."))]
		_facility_info_panel.visible = true
	if play_sound and AudioManager != null:
		AudioManager.play_sfx("ui_hover", 0.02, -3.0)
	facility_inspected.emit(idx, raw_entry)


func get_selected_facility_index() -> int:
	return _selected_facility_idx


func get_facility_button_count() -> int:
	return _facility_buttons.size()


func _refresh_facility_button_styles() -> void:
	for i in range(_facility_buttons.size()):
		var btn := _facility_buttons[i]
		if not is_instance_valid(btn):
			continue
		var is_sel := (i == _selected_facility_idx)
		btn.add_theme_stylebox_override("normal", _make_facility_btn_9slice(is_sel, false))
		btn.add_theme_stylebox_override("hover", _make_facility_btn_9slice(is_sel, true))
		btn.add_theme_stylebox_override("focus", _make_facility_btn_9slice(true, true))
		btn.add_theme_stylebox_override("pressed", _make_facility_btn_9slice(true, false))


func _make_pixel_font(space_px: int = 2) -> Font:
	var base_f: Font = HD2DMenuIcons.get_display_font()
	if base_f == null:
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base_f
	fv.variation_embolden = 0.0
	fv.spacing_space = space_px
	return fv


func _build_ui() -> void:
	if _board_ref == null:
		return
	var fnt_title: Font = _make_pixel_font(2)
	var fnt_body: Font = _make_pixel_font(1)

	# 1. Dimmed Full-Screen Modal Backdrop (#0A0B0E @ ~62% opacity) + soft vignette
	_backdrop = ColorRect.new()
	_backdrop.name = "NoticeBoardBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.039, 0.043, 0.055, 0.64)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_vignette = TextureRect.new()
	_vignette.name = "NoticeBoardVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.texture = HD2DMenuIcons.make_vignette_texture()
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.modulate = Color(1.0, 1.0, 1.0, 0.50)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	# 2. Outer Tactile 9-Slice Weathered-Timber & Aged-Bronze Board Frame
	var card := PanelContainer.new()
	card.name = "NoticeBoardFrame"
	card.custom_minimum_size = Vector2(362.0, 0.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", _make_timber_bronze_board_9slice())
	center.add_child(card)
	_card_root = card

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	# 3. Header Plaque: Mathematically Perfect Ammonite Crest + Title + Subtitle
	var hdr_strip := PanelContainer.new()
	hdr_strip.name = "HeaderPlaque"
	hdr_strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_strip.add_theme_stylebox_override("panel", _make_header_plate_9slice())
	vb.add_child(hdr_strip)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 7)
	hdr_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	hdr_strip.add_child(hdr_hb)

	var crest_frame := PanelContainer.new()
	crest_frame.name = "HeaderCrestMedallion"
	crest_frame.custom_minimum_size = Vector2(30.0, 30.0)
	crest_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crest_frame.add_theme_stylebox_override("panel", _make_crest_socket_9slice())
	hdr_hb.add_child(crest_frame)

	var crest_tr := TextureRect.new()
	crest_tr.name = "HeaderCrestIcon"
	crest_tr.texture = make_ammonite_crest_icon_26()
	crest_tr.custom_minimum_size = Vector2(26.0, 26.0)
	crest_tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	crest_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crest_frame.add_child(crest_tr)

	var hdr_txt_vb := VBoxContainer.new()
	hdr_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_txt_vb.add_theme_constant_override("separation", 2)
	hdr_hb.add_child(hdr_txt_vb)

	var hdr := Label.new()
	hdr.name = "BoardTitleLabel"
	hdr.text = "%s — TOWN NOTICE BOARD" % _board_ref.town_name.to_upper()
	hdr.add_theme_font_override("font", fnt_title)
	hdr.add_theme_font_size_override("font_size", 8)
	hdr.add_theme_color_override("font_color", Color("#F8B848"))
	hdr.add_theme_color_override("font_shadow_color", Color("#0C0805"))
	hdr.add_theme_constant_override("shadow_offset_x", 1)
	hdr.add_theme_constant_override("shadow_offset_y", 1)
	hdr_txt_vb.add_child(hdr)

	var sub := Label.new()
	sub.name = "BoardSubtitleLabel"
	sub.text = _board_ref.town_motto
	sub.add_theme_font_override("font", fnt_body)
	sub.add_theme_font_size_override("font_size", 6)
	sub.add_theme_color_override("font_color", Color("#DCD0B6"))
	sub.add_theme_color_override("font_shadow_color", Color("#0A0908"))
	sub.add_theme_constant_override("shadow_offset_x", 1)
	sub.add_theme_constant_override("shadow_offset_y", 1)
	hdr_txt_vb.add_child(sub)

	# 4. Distinct Pinned Parchment / Timber Placard Strips (LOCAL TIP & BULLETIN) with Brass Pushpins!
	var notes_vb := VBoxContainer.new()
	notes_vb.name = "PinnedBulletinsContainer"
	notes_vb.add_theme_constant_override("separation", 3)
	vb.add_child(notes_vb)

	notes_vb.add_child(_build_pinned_bulletin_strip(
		"LocalTipPlacard", "LOCAL TIP", Color("#9E713F"), Color("#2E2318"), Color("#FFE6AC"),
		_board_ref.local_tip, Color("#F4ECDC"), fnt_body
	))
	notes_vb.add_child(_build_pinned_bulletin_strip(
		"TownBulletinPlacard", "BULLETIN", Color("#CF8C34"), Color("#332414"), Color("#FFF0C0"),
		_board_ref.get_active_rumor_text(), Color("#FFE5A2"), fnt_body
	))

	# 5. Isolated Layered Field-Paper Help-Desk Quest Card (Brass Corner Tacks + Glowing Stitched Ribbon + Pokédollars + Chunky Amber CTA)
	var mq: Dictionary = _board_ref.get_micro_quest_data()
	var mq_state: String = _board_ref.get_micro_quest_state()
	if not mq.is_empty():
		var quest_card := PanelContainer.new()
		quest_card.name = "HelpDeskPinnedCard"
		quest_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var highlight_ready := mq_state in ["ready", "available_ready"]
		quest_card.add_theme_stylebox_override("panel", _make_pinned_posting_card_9slice(highlight_ready, mq_state == "completed"))
		vb.add_child(quest_card)

		var qvb := VBoxContainer.new()
		qvb.add_theme_constant_override("separation", 3)
		quest_card.add_child(qvb)

		# Top row: [HELP-DESK] + Quest Title + Top-Right Stitched Glowing Emerald Ribbon
		var q_top := HBoxContainer.new()
		q_top.add_theme_constant_override("separation", 5)
		q_top.alignment = BoxContainer.ALIGNMENT_BEGIN
		qvb.add_child(q_top)

		var q_pin_tag := _make_tag_pill("HELP-DESK", Color("#C48A3E"), Color("#2B1F13"), Color("#FFDC8C"), fnt_body, 6)
		q_top.add_child(q_pin_tag)

		var q_title := Label.new()
		q_title.name = "HelpDeskTitleLabel"
		q_title.text = str(mq.get("title", "Town Request")).to_upper()
		q_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		q_title.add_theme_font_override("font", fnt_title)
		q_title.add_theme_font_size_override("font_size", 8)
		q_title.add_theme_color_override("font_color", Color("#FFE89A"))
		q_title.add_theme_color_override("font_shadow_color", Color("#0C0906"))
		q_title.add_theme_constant_override("shadow_offset_x", 1)
		q_title.add_theme_constant_override("shadow_offset_y", 1)
		q_top.add_child(q_title)

		var ribbon := _make_quest_status_ribbon(mq_state, fnt_body)
		q_top.add_child(ribbon)

		# Client quote blurb
		var q_blurb := Label.new()
		q_blurb.name = "HelpDeskBlurbLabel"
		q_blurb.text = "\"%s\" — %s" % [str(mq.get("blurb", "")), str(mq.get("client", "Townsfolk"))]
		q_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_blurb.add_theme_font_override("font", fnt_body)
		q_blurb.add_theme_font_size_override("font_size", 6)
		q_blurb.add_theme_color_override("font_color", Color("#F3EBDA"))
		q_blurb.add_theme_color_override("font_shadow_color", Color("#0E0B08"))
		q_blurb.add_theme_constant_override("shadow_offset_x", 1)
		q_blurb.add_theme_constant_override("shadow_offset_y", 1)
		qvb.add_child(q_blurb)

		# Official Pokémon Currency Reward Row:
		# REWARD: [Heavy Ball Icon] 3x Heavy Ball  +  [Pokédollar Icon] ₽600
		var rew_row := HBoxContainer.new()
		rew_row.name = "RewardIconsRow"
		rew_row.add_theme_constant_override("separation", 5)
		rew_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		qvb.add_child(rew_row)

		var rew_lbl := Label.new()
		rew_lbl.text = "REWARD:"
		rew_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rew_lbl.add_theme_font_override("font", fnt_body)
		rew_lbl.add_theme_font_size_override("font_size", 6)
		rew_lbl.add_theme_color_override("font_color", Color("#DFC086"))
		rew_row.add_child(rew_lbl)

		var raw_items: Variant = mq.get("reward_items", [])
		var chip_count := 0
		if raw_items is Array:
			for raw_it in (raw_items as Array):
				if raw_it is Dictionary:
					var it_d := raw_it as Dictionary
					var iid := str(it_d.get("id", "")).strip_edges().to_lower()
					var iqty := maxi(1, int(it_d.get("qty", 1)))
					var ilbl := str(it_d.get("label", iid.replace("_", " ").capitalize()))
					var icon_tex := _resolve_reward_item_icon(iid)
					if chip_count > 0:
						rew_row.add_child(_make_plus_sep(fnt_body))
					rew_row.add_child(_make_reward_chip("RewardItemChip_%d" % chip_count, icon_tex, "%dx %s" % [iqty, ilbl], Color("#FFE69A"), fnt_body))
					chip_count += 1

		var reward_pokedollars := maxi(0, int(mq.get("reward_pok_dollars", mq.get("reward_gold", 0))))
		if reward_pokedollars > 0:
			if chip_count > 0:
				rew_row.add_child(_make_plus_sep(fnt_body))
			var pd_tex := make_pokedollar_coin_icon_16()
			var pd_txt := GameState.format_pokedollars(reward_pokedollars) if GameState != null else ("₽%d" % reward_pokedollars)
			rew_row.add_child(_make_reward_chip("RewardPokedollarChip", pd_tex, pd_txt, Color("#FFD866"), fnt_body))

		if not _status_flash_msg.is_empty():
			var flash_lbl := Label.new()
			flash_lbl.name = "HelpDeskStatusFlash"
			flash_lbl.text = _status_flash_msg
			flash_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			flash_lbl.add_theme_font_override("font", fnt_body)
			flash_lbl.add_theme_font_size_override("font_size", 6)
			flash_lbl.add_theme_color_override("font_color", Color("#94F2A2") if mq_state == "completed" else Color("#FFE294"))
			qvb.add_child(flash_lbl)

		# Chunky Beveled Amber-and-Gold CTA Button with Physical Depth, Corner Rivets & Top Highlight
		if mq_state != "completed":
			var act_btn := Button.new()
			act_btn.name = "HelpDeskCTAButton"
			act_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			act_btn.focus_mode = Control.FOCUS_NONE
			act_btn.custom_minimum_size = Vector2(0.0, 22.0)
			act_btn.add_theme_font_override("font", fnt_title)
			act_btn.add_theme_font_size_override("font_size", 8)
			var is_ready := mq_state in ["ready", "available_ready"]
			act_btn.add_theme_stylebox_override("normal", _make_cta_button_9slice(is_ready, false, false))
			act_btn.add_theme_stylebox_override("hover", _make_cta_button_9slice(is_ready, true, false))
			act_btn.add_theme_stylebox_override("focus", _make_cta_button_9slice(is_ready, true, false))
			act_btn.add_theme_stylebox_override("pressed", _make_cta_button_9slice(is_ready, false, true))
			act_btn.add_theme_color_override("font_color", Color("#FFF9E8"))
			act_btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
			act_btn.add_theme_color_override("font_focus_color", Color("#FFFFFF"))
			act_btn.add_theme_color_override("font_pressed_color", Color("#FFE0A0"))
			if is_ready:
				act_btn.text = "[SPACE] TURN IN & CLAIM REWARD"
			elif mq_state == "available":
				act_btn.text = "[SPACE] ACCEPT HELP-DESK REQUEST"
			else:
				act_btn.text = "[SPACE] CHECK PROGRESS (%s)" % str(mq.get("req_summary", "Goal"))
			act_btn.pressed.connect(func() -> void: quest_action_pressed.emit())
			qvb.add_child(act_btn)
			_cta_button = act_btn

	# 6. Interactive Town Directory: Five Individual Beveled Facility Buttons!
	if not _board_ref.facility_entries.is_empty():
		var div_box := VBoxContainer.new()
		div_box.add_theme_constant_override("separation", 0)
		vb.add_child(div_box)
		var sep_hi := ColorRect.new()
		sep_hi.custom_minimum_size = Vector2(0.0, 1.0)
		sep_hi.color = Color("#8C6239")
		div_box.add_child(sep_hi)
		var sep_lo := ColorRect.new()
		sep_lo.custom_minimum_size = Vector2(0.0, 1.0)
		sep_lo.color = Color("#0C0B0E")
		div_box.add_child(sep_lo)

		var dir_row := HBoxContainer.new()
		dir_row.name = "TownDirectoryPillsRow"
		dir_row.add_theme_constant_override("separation", 4)
		dir_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		vb.add_child(dir_row)

		var dir_lbl := Label.new()
		dir_lbl.text = "DIRECTORY"
		dir_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dir_lbl.add_theme_font_override("font", fnt_body)
		dir_lbl.add_theme_font_size_override("font_size", 6)
		dir_lbl.add_theme_color_override("font_color", Color("#C4AA80"))
		dir_row.add_child(dir_lbl)

		var pills_hb := HBoxContainer.new()
		pills_hb.name = "FacilityPillsContainer"
		pills_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pills_hb.add_theme_constant_override("separation", 4)
		dir_row.add_child(pills_hb)

		_facility_buttons.clear()
		_facility_raw_entries = _board_ref.facility_entries.duplicate()
		for fi in range(_board_ref.facility_entries.size()):
			var raw_fac := str(_board_ref.facility_entries[fi])
			var meta := compact_facility_pill_meta(raw_fac)
			var fbtn := _make_facility_button(fi, str(meta["label"]), meta["accent"] as Color, fnt_body)
			pills_hb.add_child(fbtn)
			_facility_buttons.append(fbtn)

		# Compact Facility Inspection Strip (appears cleanly when clicking or arrow-keying a facility button)
		_facility_info_panel = PanelContainer.new()
		_facility_info_panel.name = "FacilityInspectBanner"
		_facility_info_panel.visible = false
		_facility_info_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_facility_info_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(
			Color("#1B1815"), Color("#A67A44"), 6, 2, 1, false
		))
		vb.add_child(_facility_info_panel)

		_facility_info_label = Label.new()
		_facility_info_label.name = "FacilityInspectLabel"
		_facility_info_label.text = ""
		_facility_info_label.add_theme_font_override("font", fnt_body)
		_facility_info_label.add_theme_font_size_override("font_size", 6)
		_facility_info_label.add_theme_color_override("font_color", Color("#F2E5C8"))
		_facility_info_panel.add_child(_facility_info_label)

	# 7. Crisp Footer Navigation Strip
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 6)
	vb.add_child(foot_hb)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hb.add_child(spacer)

	var foot := Label.new()
	foot.name = "BoardFooterLabel"
	foot.text = "[SPACE] REQUEST ACTION  ·  [E / ESC] CLOSE" if (not mq.is_empty() and mq_state != "completed") else "[E / ESC] CLOSE"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_theme_font_override("font", fnt_body)
	foot.add_theme_font_size_override("font_size", 6)
	foot.add_theme_color_override("font_color", Color("#F4A236"))
	foot.add_theme_color_override("font_shadow_color", Color("#0A0805"))
	foot.add_theme_constant_override("shadow_offset_x", 1)
	foot.add_theme_constant_override("shadow_offset_y", 1)
	foot_hb.add_child(foot)


func _build_pinned_bulletin_strip(
	node_name: String,
	tag: String,
	border_c: Color,
	bg_c: Color,
	tag_c: Color,
	body_txt: String,
	body_c: Color,
	fnt: Font
) -> PanelContainer:
	## Distinct pinned parchment/timber placard strip with brass pushpins at top corners.
	var strip := PanelContainer.new()
	strip.name = node_name
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strip.add_theme_stylebox_override("panel", _make_pinned_placard_strip_9slice(border_c))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	strip.add_child(hb)

	var pill := _make_tag_pill(tag, border_c, bg_c, tag_c, fnt, 6)
	pill.custom_minimum_size = Vector2(48.0, 0.0)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(pill)

	var lbl := Label.new()
	lbl.text = body_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", body_c)
	lbl.add_theme_color_override("font_shadow_color", Color("#0B0907"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	hb.add_child(lbl)
	return strip


func _make_tag_pill(txt: String, border_c: Color, bg_c: Color, txt_c: Color, fnt: Font, sz: int = 6) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pc.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(bg_c, border_c, 4, 1, 1, false))
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", txt_c)
	pc.add_child(lbl)
	return pc


func _make_quest_status_ribbon(mq_state: String, fnt: Font) -> PanelContainer:
	var badge_txt := "[COMPLETED]"
	var bg_col := Color("#163624")
	var bd_col := Color("#54B874")
	var txt_col := Color("#AEF8BC")
	var stitched := false
	match mq_state:
		"available":
			badge_txt = "[NEW REQUEST]"
			bg_col = Color("#342412")
			bd_col = Color("#E59F36")
			txt_col = Color("#FFE394")
		"available_ready", "ready":
			badge_txt = "[READY TO CLAIM!]"
			bg_col = Color("#114A2B")
			bd_col = Color("#54F59B")
			txt_col = Color("#D0FFE0")
			stitched = true
		"accepted":
			badge_txt = "[IN PROGRESS]"
			bg_col = Color("#14283D")
			bd_col = Color("#5CAEF2")
			txt_col = Color("#B5E2FF")

	var ribbon := PanelContainer.new()
	ribbon.name = "QuestStatusRibbon"
	ribbon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ribbon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ribbon.add_theme_stylebox_override("panel", _make_glowing_ribbon_9slice(bg_col, bd_col, stitched))

	var lbl := Label.new()
	lbl.name = "QuestStatusRibbonLabel"
	lbl.text = badge_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", txt_col)
	lbl.add_theme_color_override("font_shadow_color", Color("#06180C"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	ribbon.add_child(lbl)
	return ribbon


func _make_reward_chip(node_name: String, icon_tex: Texture2D, text_val: String, txt_col: Color, fnt: Font) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = node_name
	chip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chip.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(
		Color("#181513"), Color("#8C6239"), 5, 1, 1, true
	))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(hb)

	if icon_tex != null:
		var tr := TextureRect.new()
		tr.name = node_name + "_Icon"
		tr.texture = icon_tex
		tr.custom_minimum_size = Vector2(12.0, 12.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(tr)

	var lbl := Label.new()
	lbl.name = node_name + "_Label"
	lbl.text = text_val
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", txt_col)
	lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	hb.add_child(lbl)
	return chip


func _make_plus_sep(fnt: Font) -> Label:
	var plus := Label.new()
	plus.text = "+"
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.add_theme_font_override("font", fnt)
	plus.add_theme_font_size_override("font_size", 6)
	plus.add_theme_color_override("font_color", Color("#C4A574"))
	return plus


func _make_facility_button(idx: int, label_txt: String, accent: Color, fnt: Font) -> Button:
	var btn := Button.new()
	btn.name = "FacilityBtn_%s" % label_txt.replace("-", "_").replace(" ", "_")
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 16.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _make_facility_btn_9slice(false, false))
	btn.add_theme_stylebox_override("hover", _make_facility_btn_9slice(false, true))
	btn.add_theme_stylebox_override("focus", _make_facility_btn_9slice(true, true))
	btn.add_theme_stylebox_override("pressed", _make_facility_btn_9slice(true, false))
	btn.pressed.connect(func() -> void: select_facility(idx, true))

	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 3)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)

	var dot := ColorRect.new()
	dot.name = "IndicatorSwatch"
	dot.custom_minimum_size = Vector2(4.0, 4.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = accent
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(dot)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color("#F0E4CE"))
	lbl.add_theme_color_override("font_shadow_color", Color("#0A0908"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	hb.add_child(lbl)
	return btn


static func compact_facility_pill_meta(raw_entry: String) -> Dictionary:
	var lo := raw_entry.strip_edges().to_lower()
	if lo.contains("splicer") or lo.contains("crucible"):
		return {
			"label": "SPLICER",
			"accent": Color("#F4A236"),
			"desc": "Amber Resonance Splicer — fuse, customize & reverse partners!",
		}
	if lo.contains("lab"):
		return {
			"label": "LAB",
			"accent": Color("#4CC8E0"),
			"desc": "Paleo-Tech research laboratory & fossil revival bay.",
		}
	if lo.contains("healing"):
		return {
			"label": "HEALING",
			"accent": Color("#E8657A"),
			"desc": "Sacred healing oasis — restores full party HP & PP.",
		}
	if lo.contains("accord"):
		return {
			"label": "ACCORD",
			"accent": Color("#D4A4FF"),
			"desc": "Ancient Accord monument chronicling the Kindle Isles pact.",
		}
	if lo.contains("med-bay") or lo.contains("medbay") or lo.contains("shrine") or lo.contains("rest"):
		return {
			"label": "MED-BAY",
			"accent": Color("#E8657A"),
			"desc": "Full party healing, status care & field rest lounge.",
		}
	if lo.contains("smithy") or lo.contains("smith") or lo.contains("wheelworks"):
		return {
			"label": "SMITHY",
			"accent": Color("#F49336"),
			"desc": "Eastern forge — craft Fast, Heavy, Moon & Friend Balls from Apricorns.",
		}
	if lo.contains("ferry"):
		return {
			"label": "FERRY",
			"accent": Color("#5CAEF2"),
			"desc": "Harbor pier linking Basalt Haven directly to Port Nautilus.",
		}
	if lo.contains("amberbox"):
		return {
			"label": "AMBERBOX",
			"accent": Color("#FFD166"),
			"desc": "Cloud-linked dinosaur storage matrix & party organizer.",
		}
	if lo.contains("dojo"):
		return { "label": "DOJO", "accent": Color("#E87434"), "desc": "Combat training hall & move tutor sparring grounds." }
	if lo.contains("tower"):
		return { "label": "TOWER", "accent": Color("#D4A4FF"), "desc": "Endgame ranked gauntlet & Battle Points exchange." }
	if lo.contains("campfire") or lo.contains("cabin"):
		return { "label": "CAMP", "accent": Color("#FF9A3C"), "desc": "Kindle Campfire overlook for bonding & stew cooking." }
	if lo.contains("mart") or lo.contains("trading") or lo.contains("trader") or lo.contains("supply"):
		return { "label": "MART", "accent": Color("#62D289"), "desc": "Standard Poké Balls, potions & field expedition gear." }
	if lo.contains("museum") or lo.contains("appraiser"):
		return { "label": "MUSEUM", "accent": Color("#E8C468"), "desc": "Prehistoric specimen exhibits & rare shard appraisal." }
	if lo.contains("guildhall"):
		return { "label": "GUILDHALL", "accent": Color("#E0A852"), "desc": "Galvona Guildhall — move, ability & held-relic tuning." }
	if lo.contains("excavation") or lo.contains("guild"):
		return { "label": "DIG GUILD", "accent": Color("#D69C54"), "desc": "Paleo-Excavation headquarters & cavern dig supplies." }
	if lo.contains("apricorn"):
		return { "label": "APRICORN", "accent": Color("#F49336"), "desc": "Apricorn Island workshop — craft custom specialty Poké Balls." }
	if lo.contains("stadium") or lo.contains("arena") or lo.contains("league"):
		return { "label": "ARENA", "accent": Color("#FF6B52"), "desc": "Official Warden Trial stadium & Warden challenge floor." }
	if lo.contains("sanctum") or lo.contains("council") or lo.contains("lodge"):
		return { "label": "HALL", "accent": Color("#B69CFF"), "desc": "Historic assembly hall & elder lore archives." }
	if lo.contains("herbalist") or lo.contains("berry"):
		return { "label": "HERBS", "accent": Color("#5CD478"), "desc": "Regional berries, tonics & natural remedies." }
	if lo.contains("player") and lo.contains("house"):
		return { "label": "HOME", "accent": Color("#F4A236"), "desc": "Your family home — Mom heals your party & serves warm meals!" }
	if lo.contains("vex") or lo.contains("rival"):
		return { "label": "RORY'S", "accent": Color("#E8657A"), "desc": "Rival Rory's house across the Basalt Haven village green." }
	if lo.contains("pier"):
		return { "label": "PIER", "accent": Color("#5CAEF2"), "desc": "Quiet coastal pier — cast a rod for water-type species!" }
	if lo.contains("cottage"):
		return { "label": "COTTAGES", "accent": Color("#D9B277"), "desc": "Friendly Basalt Haven neighbors & village commons." }
	var words := raw_entry.strip_edges().split(" ", false)
	var fallback_lbl := words[words.size() - 1].to_upper() if not words.is_empty() else "HUB"
	return { "label": fallback_lbl.left(10), "accent": Color("#D9B277"), "desc": "Local town hub & traveler waypoint." }


static func _resolve_reward_item_icon(item_id: String) -> Texture2D:
	var iid := item_id.strip_edges().to_lower()
	if iid.ends_with("_ball") or iid.ends_with("_orb") or iid == "poke_ball":
		var btex := PokeBallDatabase.get_ball_texture(iid)
		if btex != null:
			return btex
	var cat := "relic"
	if iid.contains("berry"):
		cat = "berries"
	elif iid.contains("potion") or iid.contains("tonic"):
		cat = "meds"
	elif iid.contains("reverser") or iid.contains("splicer") or iid.contains("whistle"):
		cat = "key"
	return HD2DMenuIcons.get_item_preview_icon(iid, cat, Color("#F4A236"))


static func make_pokedollar_coin_icon_16() -> ImageTexture:
	## Handcrafted 16x16 TEXTURE_FILTER_NEAREST beveled gold coin stamped with the official
	## double-stroke Pokémon Pokédollar (₽) emblem!
	if _tex_cache.has("pokedollar_coin_16"):
		return _tex_cache["pokedollar_coin_16"] as ImageTexture
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows := PackedStringArray([
		"0000011111100000",
		"0001122332211000",
		"0012334444322100",
		"0123445555432210",
		"0124477776443210",
		"1234476447643221",
		"1234476447643221",
		"1234777776443221",
		"1234476664443221",
		"1234777764443221",
		"1234476444443221",
		"0124476444432210",
		"0123444444332210",
		"0012233333222100",
		"0001122222211000",
		"0000011111100000",
	])
	var pal := {
		"1": Color("#140D05"), # Crisp dark coin outline
		"2": Color("#7A460E"), # Deep bronze-gold outer shadow rim
		"3": Color("#C97E1E"), # Warm mid-gold bevel
		"4": Color("#EEAA2E"), # Luminous coin face gold
		"5": Color("#FFD966"), # Upper coin specular face
		"6": Color("#6B3B0A"), # Embossed ₽ drop shadow
		"7": Color("#FFFBE2"), # Bright double-stroke Pokédollar ₽ glyph
	}
	for y in range(16):
		var r := rows[y]
		for x in range(16):
			var ch := r.substr(x, 1)
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["pokedollar_coin_16"] = tex
	return tex


static func make_ammonite_crest_icon_26() -> ImageTexture:
	## Mathematically perfect 26x26 TEXTURE_FILTER_NEAREST golden-amber 16-bit pixel-art
	## logarithmic Ammonite fossil spiral seal with glowing golden radial chamber septa!
	## Evaluated directly per-pixel in polar coordinates r(theta) = R0 * exp(b * theta)
	## so all coiled whorls, spiral sutures & curved septa ribs are razor-crisp 360 degrees around.
	if _tex_cache.has("ammonite_crest_26"):
		return _tex_cache["ammonite_crest_26"] as ImageTexture
	const SZ := 26
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var center := Vector2(13.0, 13.0)
	# Step 1: Dark recessed circular medallion backing with subtle bronze inner ring
	for y in range(SZ):
		for x in range(SZ):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			if d <= 12.2:
				var bg := Color("#161210") if d > 10.8 else Color("#1D1713")
				if d <= 9.2:
					bg = Color("#241C16")
				img.set_pixel(x, y, bg)

	# Step 2: Exact polar logarithmic spiral shell mask & chamber parameters
	# Each full 2*PI turn expands radius by factor 1.88 (b = ln(1.88) / TAU ~= 0.1005)
	var r0 := 1.02
	var b := log(1.88) / TAU
	var theta_max := 3.68 * TAU # Outer whorl expands cleanly out to radius ~10.4px
	var septa_per_turn := 11.0
	var septa_step := TAU / septa_per_turn

	var shell_mask: PackedByteArray = PackedByteArray()
	shell_mask.resize(SZ * SZ)
	shell_mask.fill(0)

	var c_ink := Color("#120A05")
	var c_suture := Color("#4E2808")
	var c_deep := Color("#8A4C12")
	var c_mid := Color("#CF8122")
	var c_amber := Color("#F4A236")
	var c_gold := Color("#FFD862")
	var c_glow := Color("#FFF9D4")

	# Pass A: Populate exact shell silhouette mask
	for y in range(SZ):
		for x in range(SZ):
			var dx := float(x) + 0.5 - center.x
			var dy := float(y) + 0.5 - center.y
			var r := sqrt(dx * dx + dy * dy)
			if r > 11.1:
				continue
			if r <= 1.35:
				shell_mask[y * SZ + x] = 1
				continue
			# Rotate angle so aperture finishes gracefully at the lower-right
			var phi := fposmod(atan2(dy, dx) + 0.35, TAU)
			var th_r := log(r / r0) / b
			# Check highest spiral turn k whose outer wall r_wall(phi + 2*PI*k) encompasses r
			var k_max: float = floorf((theta_max - phi) / TAU)
			var th_outer: float = phi + k_max * TAU
			if th_r <= th_outer:
				shell_mask[y * SZ + x] = 1

	# Pass B: Shade golden-amber coiled whorls + glowing radial chamber septa + 1px dark outline
	for y in range(SZ):
		for x in range(SZ):
			var idx := y * SZ + x
			if shell_mask[idx] == 0:
				var near_shell := false
				for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + off.x
					var ny: int = y + off.y
					if nx >= 0 and nx < SZ and ny >= 0 and ny < SZ and shell_mask[ny * SZ + nx] == 1:
						near_shell = true
						break
				if near_shell:
					img.set_pixel(x, y, c_ink)
				continue

			var dx := float(x) + 0.5 - center.x
			var dy := float(y) + 0.5 - center.y
			var r := sqrt(dx * dx + dy * dy)
			if r <= 1.45:
				# Bright luminous golden spiral nucleus
				img.set_pixel(x, y, c_glow if r <= 0.85 else c_gold)
				continue

			var phi := fposmod(atan2(dy, dx) + 0.35, TAU)
			var th_r := log(r / r0) / b
			# u_whorl in [0, 1): 0 = inner coil wall, 0.5 = raised whorl crest, 1 = outer coil wall
			var u_whorl := fposmod(th_r - phi, TAU) / TAU
			# Distance from raised central ridge of the whorl (0 = ridge crest, 1 = spiral suture)
			var ridge_d := absf(u_whorl - 0.50) * 2.0
			var lit := clampf((-dx * 0.55 - dy * 0.82) / 13.0 + 0.54, 0.0, 1.0)

			var col: Color
			if ridge_d > 0.84:
				# Crisp dark spiral coil groove separating each turn of the ammonite!
				col = c_suture
			elif ridge_d > 0.62:
				col = c_deep.lerp(c_mid, 0.35 + lit * 0.65)
			elif ridge_d > 0.32:
				col = c_mid.lerp(c_amber, 0.30 + lit * 0.70)
			else:
				col = c_amber.lerp(c_gold, 0.40 + lit * 0.60)

			# Glowing golden curved radial chamber septa lines across all visible whorls
			if r > 2.6 and ridge_d < 0.84:
				var phi_curved := phi - sin(u_whorl * PI) * 0.22
				var s_phase := fposmod(phi_curved, septa_step) / septa_step
				if s_phase < 0.16:
					col = c_suture.lerp(c_deep, 0.45)
				elif s_phase < 0.38:
					col = c_gold.lerp(c_glow, 0.55 + (1.0 - ridge_d) * 0.35)

			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache["ammonite_crest_26"] = tex
	return tex


static func _make_crest_socket_9slice() -> StyleBoxTexture:
	if _style_cache.has("crest_socket"):
		return _style_cache["crest_socket"] as StyleBoxTexture
	var sz := 20
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color("#0B0806")
	var brz_hi := Color("#D8A65E")
	var brz_mid := Color("#8C6239")
	var brz_lo := Color("#4D3118")
	var bg := Color("#141213")
	for y in range(sz):
		for x in range(sz):
			var dx := mini(x, sz - 1 - x)
			var dy := mini(y, sz - 1 - y)
			var md := dx + dy
			if md < 2:
				continue
			var d := mini(dx, dy)
			var c := bg
			if d == 0 or md == 2:
				c = ink
			elif d == 1:
				c = brz_hi if (y == 1 or x == 1) else (brz_lo if (y == sz - 2 or x == sz - 2) else brz_mid)
			elif d == 2:
				c = Color("#0D0B0C") if (y == 2 or x == 2) else Color("#241F1B")
			img.set_pixel(x, y, c)
	# Tiny golden corner glint studs
	for pt: Vector2i in [Vector2i(2, 2), Vector2i(sz - 3, 2), Vector2i(2, sz - 3), Vector2i(sz - 3, sz - 3)]:
		img.set_pixel(pt.x, pt.y, Color("#F4B84A"))
	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 5.0
	sb.texture_margin_right = 5.0
	sb.texture_margin_top = 5.0
	sb.texture_margin_bottom = 5.0
	sb.content_margin_left = 2.0
	sb.content_margin_right = 2.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_style_cache["crest_socket"] = sb
	return sb


static func _make_timber_bronze_board_9slice() -> StyleBoxTexture:
	## 64x64 TEXTURE_FILTER_NEAREST tactile weathered-timber & aged-bronze (#8C6239) outer frame
	## with L-shaped bronze corner brackets, tiny brass rivets, carved miniature ammonite corner
	## accents, and rich textured dark-cork & carved-basalt (#1A1B20 -> #2D231B) fiber backing.
	if _style_cache.has("timber_bronze_board_v2"):
		return _style_cache["timber_bronze_board_v2"] as StyleBoxTexture

	const SZ := 64
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var c_ink := Color("#090807")
	var c_wood_hi := Color("#805834")
	var c_wood_mid := Color("#5B3A20")
	var c_wood_grain := Color("#462B16")
	var c_wood_dk := Color("#301D0E")
	var c_brz_hi := Color("#CFA05E")
	var c_brz_mid := Color("#8C6239")
	var c_brz_dk := Color("#54361C")

	for y in range(SZ):
		for x in range(SZ):
			var dx := mini(x, SZ - 1 - x)
			var dy := mini(y, SZ - 1 - y)
			var md := dx + dy
			if md < 2:
				continue # Crisp chamfered corners
			var d := mini(dx, dy)
			var c := Color("#211C18")

			if md == 2 or d == 0:
				c = c_ink
			elif d == 1:
				c = c_wood_hi if (y == 1 or x == 1) else (c_wood_dk if (y == SZ - 2 or x == SZ - 2) else c_wood_mid)
			elif d >= 2 and d <= 4:
				# Rich weathered-timber frame planks with organic longitudinal wood grain
				var along := x if (dy <= dx) else y
				var across := dy if (dy <= dx) else dx
				var grain_h := absi((along * 37 + across * 91) ^ (along * 13)) % 11
				if grain_h == 0 or (across == 3 and (along % 7 == 0)):
					c = c_wood_grain
				elif grain_h == 1 and (y < SZ / 2 or x < SZ / 2):
					c = c_wood_hi.darkened(0.16)
				else:
					c = c_wood_mid
				if y == 2 or x == 2:
					c = c.lightened(0.10)
				elif y == SZ - 3 or x == SZ - 3:
					c = c_wood_dk
			elif d == 5:
				# Recessed timber-to-bronze mortise seam
				c = Color("#1B120B")
			elif d == 6:
				# Hammered aged-bronze inner moulding
				c = c_brz_hi if (y == 6 or x == 6) else (c_brz_dk if (y == SZ - 7 or x == SZ - 7) else c_brz_mid)
			elif d == 7:
				c = c_brz_mid if (y == 7 or x == 7) else c_brz_dk
			elif d == 8:
				# Deep bevel drop shadow onto the dark corkboard backing
				c = Color("#0D0C0F") if (y == 8 or x == 8) else Color("#28211B")
			else:
				# Rich dark-cork & carved-basalt textured fiber backing (#1A1B20 to #2D231B)!
				var h1 := absi((x * 73856093) ^ (y * 19349663)) % 29
				var h2 := absi(((x >> 1) * 83492791) ^ ((y >> 1) * 2971215073)) % 17
				if h1 <= 2:
					c = Color("#2D231B") # Warm dark cork fleck
				elif h1 <= 6 or h2 <= 2:
					c = Color("#261F1A") # Mid cork fiber grain
				elif h1 >= 25:
					c = Color("#1A1B20") # Deep carved-basalt pore
				elif ((x + y * 2) % 5) == 0:
					c = Color("#231D19")
				else:
					c = Color("#1E1B1A")
			img.set_pixel(x, y, c)

	# 4 Heavy L-Shaped Aged-Bronze Corner Brackets + Brass Rivets + Carved Ammonite Corner Accents!
	var corner_origins: Array[Dictionary] = [
		{ "sx": 1, "sy": 1, "ox": 1, "oy": 1 },
		{ "sx": -1, "sy": 1, "ox": SZ - 2, "oy": 1 },
		{ "sx": 1, "sy": -1, "ox": 1, "oy": SZ - 2 },
		{ "sx": -1, "sy": -1, "ox": SZ - 2, "oy": SZ - 2 },
	]
	for co in corner_origins:
		var sx: int = int(co["sx"])
		var sy: int = int(co["sy"])
		var ox: int = int(co["ox"])
		var oy: int = int(co["oy"])
		# L-shaped aged-bronze bracket plate extending 12px along each arm, 5px thick
		for ly in range(13):
			for lx in range(13):
				if lx >= 6 and ly >= 6:
					continue
				if lx + ly < 1:
					continue
				var px := ox + lx * sx
				var py := oy + ly * sy
				var is_edge := (lx == 0 or ly == 0 or (lx == 5 and ly >= 5) or (ly == 5 and lx >= 5) or lx == 12 or ly == 12)
				var col := c_brz_mid
				if is_edge:
					col = c_brz_hi if (lx == 0 or ly == 0) else c_brz_dk
				elif (lx + ly) % 3 == 0:
					col = c_brz_mid.lightened(0.08)
				img.set_pixel(px, py, col)
		# Carved miniature golden-bronze ammonite spiral boss (5x5) right at the corner vertex!
		var spiral_pts: Array[Vector2i] = [
			Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 2), Vector2i(4, 3),
			Vector2i(3, 4), Vector2i(2, 4), Vector2i(1, 3), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(3, 3),
		]
		for spi in range(spiral_pts.size()):
			var sp: Vector2i = spiral_pts[spi]
			var px := ox + sp.x * sx
			var py := oy + sp.y * sy
			var scol := Color("#FFE288") if (spi >= 8 or spi == 0) else Color("#E59B34")
			img.set_pixel(px, py, scol)
		# Tiny gleaming brass rivets along both L-bracket arms
		for rv: Vector2i in [Vector2i(9, 2), Vector2i(2, 9)]:
			var rx: int = ox + rv.x * sx
			var ry: int = oy + rv.y * sy
			img.set_pixel(rx, ry, Color("#FFF4B8"))
			img.set_pixel(rx + sx, ry, Color("#E89E34"))
			img.set_pixel(rx, ry + sy, Color("#B87424"))
			img.set_pixel(rx + sx, ry + sy, Color("#4D2B0D"))

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 16.0
	sb.texture_margin_right = 16.0
	sb.texture_margin_top = 16.0
	sb.texture_margin_bottom = 16.0
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 9.0
	sb.content_margin_bottom = 8.0
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_style_cache["timber_bronze_board_v2"] = sb
	return sb


static func _make_header_plate_9slice() -> StyleBoxTexture:
	if _style_cache.has("header_plate_v2"):
		return _style_cache["header_plate_v2"] as StyleBoxTexture
	var sb := MesozoicUIStyle.make_chamfered_card_9slice(Color("#151418"), Color("#9A6E3E"), 7, 4, 4, true)
	_style_cache["header_plate_v2"] = sb
	return sb


static func _make_pinned_placard_strip_9slice(accent_border: Color) -> StyleBoxTexture:
	## Distinct pinned parchment/timber placard strip with soft bottom drop shadow
	## and gleaming 2x2 brass pushpins on the left & right edges.
	var key := "placard_strip_%s" % accent_border.to_html(false)
	if _style_cache.has(key):
		return _style_cache[key] as StyleBoxTexture

	const SZ := 24
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var bg := Color("#31271E")
	var bd_hi := accent_border.lightened(0.24)
	var bd_lo := accent_border.darkened(0.32)
	var ink := Color("#0C0907")
	var shd := Color(0.02, 0.02, 0.03, 0.62)

	for y in range(SZ):
		for x in range(SZ):
			# 1px bottom drop shadow cast onto corkboard
			if y == SZ - 1:
				if x >= 2 and x <= SZ - 2:
					img.set_pixel(x, y, shd)
				continue
			var h_eff := SZ - 1
			var dx := mini(x, SZ - 1 - x)
			var dy := mini(y, h_eff - 1 - y)
			if dx + dy == 0:
				continue
			var d := mini(dx, dy)
			var c := bg
			if d == 0:
				c = ink
			elif d == 1:
				c = bd_hi if (y == 1 or x == 1) else (bd_lo if (y == h_eff - 2 or x == SZ - 2) else accent_border)
			elif d == 2:
				c = bg.lightened(0.08) if (y == 2) else bg.darkened(0.14)
			else:
				# Warm horizontal timber/parchment fiber weave
				var g := absi((x * 131 + y * 57) ^ (y * 19)) % 11
				if g == 0:
					c = Color("#32281F")
				elif g == 1:
					c = Color("#241D16")
			img.set_pixel(x, y, c)

	# 2 Gleaming Brass Pushpins on Left & Right Top Edges (complete with pin shadow!)
	for pin: Vector2i in [Vector2i(2, 2), Vector2i(SZ - 5, 2)]:
		img.set_pixel(pin.x + 2, pin.y + 1, Color("#100B08"))
		img.set_pixel(pin.x + 1, pin.y + 2, Color("#100B08"))
		img.set_pixel(pin.x, pin.y, Color("#FFF4B8"))
		img.set_pixel(pin.x + 1, pin.y, Color("#F4B242"))
		img.set_pixel(pin.x, pin.y + 1, Color("#CC8222"))
		img.set_pixel(pin.x + 1, pin.y + 1, Color("#5E3810"))

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 7.0
	sb.texture_margin_right = 7.0
	sb.texture_margin_top = 6.0
	sb.texture_margin_bottom = 6.0
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 4.0
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_style_cache[key] = sb
	return sb


static func _make_pinned_posting_card_9slice(highlight_ready: bool, is_completed: bool) -> StyleBoxTexture:
	## Isolated layered paper field card pinned onto the corkboard with 4 gleaming 3x3 brass
	## corner tacks, warm aged-parchment grain, inner paper edge highlight & soft 2px drop shadow.
	var key := "pinned_card_v2_%s_%s" % ["rdy" if highlight_ready else "std", "done" if is_completed else "act"]
	if _style_cache.has(key):
		return _style_cache[key] as StyleBoxTexture

	const SZ := 32
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var bg := Color("#30261D") if not is_completed else Color("#1D2620")
	var bd_mid := Color("#E29B38") if highlight_ready else (Color("#5CA870") if is_completed else Color("#9C6E3B"))
	var bd_hi := bd_mid.lightened(0.24)
	var bd_lo := bd_mid.darkened(0.32)
	var ink := Color("#0B0806")
	var shd_a := Color(0.02, 0.02, 0.03, 0.62)
	var shd_b := Color(0.02, 0.02, 0.03, 0.30)

	const CARD_W := SZ - 2
	const CARD_H := SZ - 2

	for y in range(SZ):
		for x in range(SZ):
			# Soft 2px drop shadow beneath & right of the layered field-paper card
			if x >= CARD_W or y >= CARD_H:
				if x >= 2 and y >= 2:
					var is_outer := (x == SZ - 1 or y == SZ - 1)
					img.set_pixel(x, y, shd_b if is_outer else shd_a)
				continue
			var dx := mini(x, CARD_W - 1 - x)
			var dy := mini(y, CARD_H - 1 - y)
			var md := dx + dy
			if md < 1:
				continue
			var d := mini(dx, dy)
			var c := bg
			if d == 0 or md == 1:
				c = ink
			elif d == 1:
				c = bd_hi if (y == 1 or x == 1) else (bd_lo if (y == CARD_H - 2 or x == CARD_W - 2) else bd_mid)
			elif d == 2:
				# Crisp layered-paper inner edge sheen
				c = bg.lightened(0.14) if (y == 2 or x == 2) else bg.darkened(0.22)
			else:
				# Tactile warm field-paper fiber weave
				var grain := absi((x * 19349663) ^ (y * 83492791)) % 13
				if grain == 0:
					c = bg.lightened(0.07)
				elif grain == 1:
					c = bg.darkened(0.07)
				elif ((x + y) % 6) == 0:
					c = bg.lightened(0.03)
			img.set_pixel(x, y, c)

	# 4 Prominent 3x3 Gleaming Brass Corner Tacks with Cast Shadows!
	var pins: Array[Vector2i] = [
		Vector2i(3, 3),
		Vector2i(CARD_W - 7, 3),
		Vector2i(3, CARD_H - 7),
		Vector2i(CARD_W - 7, CARD_H - 7),
	]
	for p: Vector2i in pins:
		# Soft cast shadow below-right of brass tack dome
		for sy in range(1, 4):
			img.set_pixel(p.x + 3, p.y + sy, Color("#110C08"))
		for sx in range(1, 4):
			img.set_pixel(p.x + sx, p.y + 3, Color("#110C08"))
		# 3x3 rounded gleaming brass tack dome
		img.set_pixel(p.x, p.y, Color("#FFF7C4"))
		img.set_pixel(p.x + 1, p.y, Color("#F8C04A"))
		img.set_pixel(p.x + 2, p.y, Color("#C97E22"))
		img.set_pixel(p.x, p.y + 1, Color("#F4B23E"))
		img.set_pixel(p.x + 1, p.y + 1, Color("#DF9228"))
		img.set_pixel(p.x + 2, p.y + 1, Color("#7A4612"))
		img.set_pixel(p.x, p.y + 2, Color("#BA721E"))
		img.set_pixel(p.x + 1, p.y + 2, Color("#7A4612"))
		img.set_pixel(p.x + 2, p.y + 2, Color("#4D2B0B"))

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 9.0
	sb.texture_margin_right = 11.0
	sb.texture_margin_top = 9.0
	sb.texture_margin_bottom = 11.0
	sb.content_margin_left = 10.0
	sb.content_margin_right = 11.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 8.0
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_style_cache[key] = sb
	return sb


static func _make_glowing_ribbon_9slice(bg_col: Color, border_col: Color, stitched: bool = false) -> StyleBoxTexture:
	var key := "ribbon_v3_%s_%s_%s" % [bg_col.to_html(false), border_col.to_html(false), "st" if stitched else "pl"]
	if _style_cache.has(key):
		return _style_cache[key] as StyleBoxTexture

	const SZ := 20
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := border_col.lightened(0.36)
	var lo := border_col.darkened(0.32)
	var stitch_c := border_col.lightened(0.30)
	stitch_c.a = 0.72

	for y in range(SZ):
		for x in range(SZ):
			var dx := mini(x, SZ - 1 - x)
			var dy := mini(y, SZ - 1 - y)
			if dx + dy == 0:
				continue
			var d := mini(dx, dy)
			var c := bg_col
			if d == 0 or dx + dy == 1:
				c = hi if (y == 0 or x == 0) else (lo if (y == SZ - 1 or x == SZ - 1) else border_col)
			elif y == 1:
				c = bg_col.lightened(0.20)
			elif y == SZ - 2:
				c = bg_col.darkened(0.28)
			# Crisp stitched thread accents strictly along the inner border hem (y=1 / y=SZ-2)
			# so text inside content_margin_top/bottom=3 has full clean breathing room!
			if stitched and (y == 1 or y == SZ - 2) and x >= 3 and x <= SZ - 4 and ((x % 2) == 1):
				c = stitch_c
			img.set_pixel(x, y, c)

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 4.0
	sb.texture_margin_right = 4.0
	sb.texture_margin_top = 3.0
	sb.texture_margin_bottom = 3.0
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_style_cache[key] = sb
	return sb


static func _make_cta_button_9slice(is_ready: bool, is_hover: bool, is_pressed: bool) -> StyleBoxTexture:
	## Chunky beveled hammered-amber & gold CTA button with physical 3D depth,
	## top specular highlight bar, and 4 corner brass rivets.
	var key := "cta_v2_%s_%s_%s" % ["rdy" if is_ready else "std", "hov" if is_hover else "nrm", "prs" if is_pressed else "up"]
	if _style_cache.has(key):
		return _style_cache[key] as StyleBoxTexture

	const SZ := 24
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var top_hi := Color("#F4B242") if is_ready else Color("#664C2E")
	var top_c := Color("#DF8E22") if is_ready else Color("#523C24")
	var mid_c := Color("#B56816") if is_ready else Color("#3A2B1C")
	var bot_c := Color("#7D420B") if is_ready else Color("#241B12")
	var lip_c := Color("#542A06") if is_ready else Color("#18110A")
	var rim_hi := Color("#FFF4B8") if is_ready else Color("#D4A668")
	var rim_mid := Color("#F4A236") if is_ready else Color("#8C6239")
	var rim_lo := Color("#4A2405") if is_ready else Color("#302010")
	if is_hover:
		top_hi = top_hi.lightened(0.14)
		top_c = top_c.lightened(0.14)
		mid_c = mid_c.lightened(0.12)
		rim_hi = Color("#FFFBE0")
	elif is_pressed:
		top_hi = mid_c
		top_c = mid_c.darkened(0.10)
		mid_c = bot_c
		rim_hi = rim_mid.darkened(0.16)

	for y in range(SZ):
		for x in range(SZ):
			var dx := mini(x, SZ - 1 - x)
			var dy := mini(y, SZ - 1 - y)
			if dx + dy < 1:
				continue
			var d := mini(dx, dy)
			var c := mid_c
			if d == 0 or dx + dy == 1:
				c = Color("#120A04")
			elif d == 1:
				c = rim_hi if (y == 1 or x == 1) else (rim_lo if (y == SZ - 2 or x == SZ - 2) else rim_mid)
			elif y == 2:
				c = top_hi
			elif y <= 5:
				c = top_c
			elif y >= SZ - 3:
				c = lip_c # Physical 3D bottom thickness lip
			elif y >= SZ - 5:
				c = bot_c
			else:
				c = mid_c
			img.set_pixel(x, y, c)

	# 4 Hammered Brass Corner Rivets on CTA Button
	for rv: Vector2i in [Vector2i(3, 3), Vector2i(SZ - 5, 3), Vector2i(3, SZ - 6), Vector2i(SZ - 5, SZ - 6)]:
		img.set_pixel(rv.x, rv.y, rim_hi)
		img.set_pixel(rv.x + 1, rv.y, rim_mid)
		img.set_pixel(rv.x, rv.y + 1, rim_mid)
		img.set_pixel(rv.x + 1, rv.y + 1, rim_lo)

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 8.0
	sb.texture_margin_right = 8.0
	sb.texture_margin_top = 7.0
	sb.texture_margin_bottom = 7.0
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 3.0 if not is_pressed else 4.0
	sb.content_margin_bottom = 4.0 if not is_pressed else 3.0
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_style_cache[key] = sb
	return sb


static func _make_facility_btn_9slice(is_selected: bool, is_hover: bool) -> StyleBoxTexture:
	var key := "fac_btn_%s_%s" % ["sel" if is_selected else "std", "hov" if is_hover else "nrm"]
	if _style_cache.has(key):
		return _style_cache[key] as StyleBoxTexture
	var bg := Color("#2B231A") if is_selected else (Color("#231F1D") if is_hover else Color("#181920"))
	var bd := Color("#F4A236") if is_selected else (Color("#B8844A") if is_hover else Color("#805A34"))
	var sb := MesozoicUIStyle.make_chamfered_card_9slice(bg, bd, 4, 2, 2, is_selected)
	_style_cache[key] = sb
	return sb

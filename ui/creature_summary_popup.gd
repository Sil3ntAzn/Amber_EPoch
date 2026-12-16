class_name CreatureSummaryPopup
extends CanvasLayer

## Gen 5 Paleo-Tech 3-Tab Full Party Summary UI (res://ui/creature_summary_popup.gd).
## Switch tabs cleanly via Q / E (or Left / Right), cycle party members via Up / Down:
##  - Tab 0 (OVERVIEW): Sprite, Shiny Star, Era Badge, Level/EXP bar, Ability + Desc, Held Relic, Origin Zone
##  - Tab 1 (STATS & EVs): Procedural _draw() Hexagonal Stat Radar + EV progress bars highlighting maxed 252 stats
##  - Tab 2 (MOVESET): All 4 real-time moves with Type pill, Power, Cooldown (sec), and tactical tags (SOUND, MULTI-HIT, PIVOT, SHIELD)

signal closed
signal tab_changed(tab_index: int)
signal member_changed(party_index: int)
signal fusion_variant_changed(party_index: int, variant: String, index: int)
signal fusion_reversed(party_index: int, new_head: String, new_body: String)
signal sprite_changed(party_index: int, sprite_key: String)

@export var pixel_font: Font
@export var is_at_valencius_lab: bool = false

const TAB_TITLES: Array[String] = ["OVERVIEW", "STATS & EVs", "MOVESET"]

var party_index: int = 0
var active_tab: int = 0

var _tab_btns: Array[Button] = []
var _member_lbl: Label = null
var _content_box: Control = null
var _overview_page: Control = null
var _stats_page: Control = null
var _moves_page: Control = null
var _radar_ctrl: _HexStatRadar = null
var _active_gallery: SpriteGalleryStrip = null


func setup(p_party_index: int = 0, p_font: Font = null) -> void:
	party_index = clampi(p_party_index, 0, maxi(0, GameState.party.size() - 1))
	if p_font != null:
		pixel_font = p_font


func _ready() -> void:
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if not GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.connect(_on_party_changed)
	_refresh_view()


func _exit_tree() -> void:
	if GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.disconnect(_on_party_changed)


func _on_party_changed() -> void:
	_refresh_view()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_gallery):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
		return
	if event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		set_tab((active_tab - 1 + TAB_TITLES.size()) % TAB_TITLES.size())
		return
	if event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		set_tab((active_tab + 1) % TAB_TITLES.size())
		return
	if event.is_action_pressed("ui_up") and GameState.party.size() > 1:
		get_viewport().set_input_as_handled()
		set_party_index((party_index - 1 + GameState.party.size()) % GameState.party.size())
		return
	if event.is_action_pressed("ui_down") and GameState.party.size() > 1:
		get_viewport().set_input_as_handled()
		set_party_index((party_index + 1) % GameState.party.size())
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				set_tab((active_tab - 1 + TAB_TITLES.size()) % TAB_TITLES.size())
			elif k.keycode == KEY_E:
				get_viewport().set_input_as_handled()
				set_tab((active_tab + 1) % TAB_TITLES.size())
			elif k.keycode == KEY_V:
				if party_index >= 0 and party_index < GameState.party.size() and not bool(GameState.party[party_index].get("is_egg", false)) and bool(GameState.party[party_index].get("is_fused", false)):
					get_viewport().set_input_as_handled()
					cycle_active_fusion_variant()
			elif k.keycode == KEY_S:
				if party_index >= 0 and party_index < GameState.party.size() and not bool(GameState.party[party_index].get("is_egg", false)):
					get_viewport().set_input_as_handled()
					open_sprite_gallery()


func set_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TAB_TITLES.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_view()
	tab_changed.emit(active_tab)


func set_party_index(idx: int) -> void:
	if GameState.party.is_empty():
		return
	party_index = clampi(idx, 0, GameState.party.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_view()
	member_changed.emit(party_index)


func close_popup() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func cycle_active_fusion_variant() -> Dictionary:
	if party_index < 0 or party_index >= GameState.party.size():
		return {}
	var next_slot := GameState.cycle_party_fusion_variant(party_index, false)
	if next_slot.is_empty():
		return {}
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.03, -2.0)
	_refresh_view()
	fusion_variant_changed.emit(party_index, str(next_slot["variant"]), int(next_slot["index"]))
	return next_slot


func open_sprite_gallery() -> SpriteGalleryStrip:
	if is_instance_valid(_active_gallery) or party_index < 0 or party_index >= GameState.party.size():
		return _active_gallery
	var mon: Dictionary = GameState.party[party_index]
	if bool(mon.get("is_egg", false)):
		return null
	var disp := str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize())).to_upper()
	var strip := SpriteGalleryStrip.new()
	strip.setup(mon, false, "CHOOSE SPRITE — %s" % disp, pixel_font)
	var target_idx := party_index
	strip.sprite_selected.connect(func(sprite_key: String, _opt: Dictionary, set_as_default: bool) -> void:
		GameState.set_party_member_sprite(target_idx, sprite_key, false)
		if set_as_default and target_idx >= 0 and target_idx < GameState.party.size():
			var m := GameState.party[target_idx]
			var pref_target := ""
			if bool(m.get("is_triple_fused", false)):
				var tids: Array = m.get("triple_species_ids", []) as Array
				if tids.size() == 3:
					pref_target = "%s.%s.%s" % [str(tids[0]), str(tids[1]), str(tids[2])]
			elif bool(m.get("is_fused", false)):
				pref_target = "%s.%s" % [str(m.get("head_species_id", m.get("head_id", ""))), str(m.get("body_species_id", m.get("body_id", "")))]
			else:
				pref_target = str(m.get("species_id", ""))
			GameState.set_preferred_species_sprite(pref_target, sprite_key, false)
		_refresh_view()
		sprite_changed.emit(target_idx, sprite_key)
	)
	strip.closed.connect(func() -> void:
		if _active_gallery == strip:
			_active_gallery = null
	)
	_active_gallery = strip
	add_child(strip)
	return strip


func reverse_active_fusion(free_override: bool = false) -> Dictionary:
	var is_free := free_override or is_at_valencius_lab
	var res := GameState.reverse_party_fusion(party_index, is_free, false)
	if not bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		return res
	if AudioManager != null:
		AudioManager.play_sfx("pc_boot", 0.02, -2.0)
		var reversed_cry_target: Variant = GameState.party[party_index] if (party_index >= 0 and party_index < GameState.party.size()) else str(res.get("head_species_id", ""))
		AudioManager.play_cry(reversed_cry_target, 1.02)
	_refresh_view()
	fusion_reversed.emit(party_index, str(res["head_species_id"]), str(res["body_species_id"]))
	return res


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.07, 0.80)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.98), Color(0.24, 0.92, 1.0), 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Top Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	vbox.add_child(top)

	var prev_btn := _make_btn("<", Color(0.12, 0.16, 0.24), Color(0.42, 0.84, 1.0))
	prev_btn.pressed.connect(func() -> void:
		if GameState.party.size() > 1:
			set_party_index((party_index - 1 + GameState.party.size()) % GameState.party.size())
	)
	top.add_child(prev_btn)

	_member_lbl = Label.new()
	_member_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_member_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_member_lbl, 9, Color(1.0, 0.88, 0.36))
	top.add_child(_member_lbl)

	var next_btn := _make_btn(">", Color(0.12, 0.16, 0.24), Color(0.42, 0.84, 1.0))
	next_btn.pressed.connect(func() -> void:
		if GameState.party.size() > 1:
			set_party_index((party_index + 1) % GameState.party.size())
	)
	top.add_child(next_btn)

	var close_btn := _make_btn("CLOSE", Color(0.28, 0.12, 0.14), Color(0.92, 0.38, 0.42))
	close_btn.pressed.connect(close_popup)
	top.add_child(close_btn)

	# 3-Tab Bar (Q / E)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vbox.add_child(tabs)
	for i in range(TAB_TITLES.size()):
		var b := _make_btn(TAB_TITLES[i], Color(0.10, 0.13, 0.20), Color(0.36, 0.48, 0.64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ti := i
		b.pressed.connect(func() -> void: set_tab(ti))
		tabs.add_child(b)
		_tab_btns.append(b)

	# Content Container
	_content_box = PanelContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.10, 0.16, 0.96), Color(0.22, 0.36, 0.52), 1, 6))
	vbox.add_child(_content_box)

	var hint_row := HBoxContainer.new()
	hint_row.name = "InputPromptFooter"
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 10)
	vbox.add_child(hint_row)

	var tab_pill := InputPromptPill.new()
	tab_pill.configure("ui_right", "TAB", Color(0.24, 0.94, 1.0), "Q/E", "RB", true, pixel_font)
	hint_row.add_child(tab_pill)

	var party_pill := InputPromptPill.new()
	party_pill.configure("ui_down", "PARTY", Color(1.0, 0.80, 0.24), "UP/DN", "D-DN", true, pixel_font)
	hint_row.add_child(party_pill)

	var close_pill := InputPromptPill.new()
	close_pill.configure("ui_cancel", "CLOSE", Color(0.96, 0.44, 0.48), "ESC", "B", true, pixel_font)
	hint_row.add_child(close_pill)


func _refresh_view() -> void:
	for i in range(_tab_btns.size()):
		var active := (i == active_tab)
		_style_btn(_tab_btns[i], Color(0.08, 0.24, 0.30) if active else Color(0.10, 0.13, 0.20), Color(0.24, 0.94, 1.0) if active else Color(0.36, 0.46, 0.60))

	if _content_box == null:
		return
	for ch in _content_box.get_children():
		_content_box.remove_child(ch)
		ch.queue_free()
	_radar_ctrl = null

	if GameState.party.is_empty():
		_member_lbl.text = "NO PARTY CREATURES"
		return

	party_index = clampi(party_index, 0, GameState.party.size() - 1)
	var mon: Dictionary = GameState.party[party_index]
	if bool(mon.get("is_egg", false)):
		_member_lbl.text = "🥚 FOSSIL EGG  (%d/%d)" % [party_index + 1, GameState.party.size()]
		_build_egg_summary_card(mon)
		return
	var disp_name: String = str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize()))
	var shiny_str: String = "★ " if bool(mon.get("is_shiny", false)) else ""
	_member_lbl.text = "%s%s  Lv.%d  (%d/%d)" % [shiny_str, disp_name.to_upper(), int(mon.get("level", 1)), party_index + 1, GameState.party.size()]

	match active_tab:
		0:
			_build_overview_tab(mon)
		1:
			_build_stats_tab(mon)
		2:
			_build_moveset_tab(mon)


func _build_egg_summary_card(egg: Dictionary) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.07, 0.09, 0.15), Color("#FFB020"), 1, 8))
	_content_box.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)

	var rem: int = maxi(0, int(egg.get("hatch_steps_remaining", NurseryManager.DEFAULT_HATCH_STEPS)))
	var tot: int = maxi(1, int(egg.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
	var pct: int = clampi(int(round((1.0 - float(rem) / float(tot)) * 100.0)), 0, 100)
	var flame_active := NurseryManager.has_hatch_accelerator_in_party()

	var hdr := Label.new()
	hdr.text = "🥚 MYSTERY FOSSIL EGG — INCUBATION %d%%" % pct
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 8, Color("#FFB020"))
	v.add_child(hdr)

	var flavor := "It's warm and vibrating faintly! Ready to hatch very soon!" if rem <= 64 else ("Subtle amber pulses radiate from inside the obsidian shell." if rem <= 160 else "Still quiet inside. Keep walking through the Basin to warm it up!")
	var body := Label.new()
	body.text = flavor + "\n\nSTEPS REMAINING: %d / %d%s\nORIGIN: ROUTE 1 FOSSIL NURSERY" % [
		rem, tot,
		"  (🔥 2x FIRE / FLAME BODY BOOST ACTIVE!)" if flame_active else "  (Carry a Fire-type or Flame Body partner for 2x hatch speed!)",
	]
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(body, 7, Color(0.84, 0.92, 0.98))
	v.add_child(body)


func _build_overview_tab(mon: Dictionary) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_content_box.add_child(hbox)

	# Left card: Sprite + Shiny Star + Era Badge + Types
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(114.0, 0.0)
	left.add_theme_constant_override("separation", 4)
	hbox.add_child(left)

	var sp_id := str(mon.get("species_id", "kindlony")).to_lower()
	var is_shiny := bool(mon.get("is_shiny", false))
	var is_fused := bool(mon.get("is_fused", false))
	var is_triple := bool(mon.get("is_triple_fused", false))
	var era := "Tri-Core Splice" if is_triple else ("DNA Fusion" if is_fused else GameState.get_species_era(sp_id))

	var spr_frame := PanelContainer.new()
	spr_frame.custom_minimum_size = Vector2(110.0, 68.0)
	spr_frame.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.12), Color(1.0, 0.84, 0.28) if (is_shiny or is_triple) else (Color(0.76, 0.44, 1.0) if is_fused else Color(0.24, 0.86, 0.96)), 1, 4))
	left.add_child(spr_frame)

	var tex_rect := TextureRect.new()
	tex_rect.name = "SummarySpriteRect"
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	FusionSpriteBuilder.apply_creature_visual(tex_rect, mon)
	spr_frame.add_child(tex_rect)

	var era_col := Color(1.0, 0.82, 0.28) if is_triple else (Color(0.84, 0.56, 1.0) if is_fused else (Color(1.0, 0.56, 0.22) if era == "Triassic" else (Color(0.30, 0.92, 0.50) if era == "Jurassic" else Color(0.42, 0.82, 1.0))))
	var era_lbl := Label.new()
	if is_triple:
		var tids: Array = mon.get("triple_species_ids", []) as Array
		var parts := PackedStringArray()
		for t_sp in tids:
			parts.append(str(t_sp).left(4).to_upper())
		era_lbl.text = "%s✦ %s" % ["★ " if is_shiny else "", "+".join(parts)]
	elif is_fused:
		var fh := str(mon.get("head_species_id", mon.get("head_id", "?"))).to_upper()
		var fb := str(mon.get("body_species_id", mon.get("body_id", "?"))).to_upper()
		era_lbl.text = "%s%s + %s" % ["★ " if is_shiny else "", fh, fb]
	else:
		era_lbl.text = "%sERA: %s" % ["★ SHINY  |  " if is_shiny else "", era.to_upper()]
	era_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(era_lbl, 6, era_col)
	left.add_child(era_lbl)

	# Compact non-clipping 1–4 type pill rows (automatically compacts for 3–4 types!)
	var raw_types: Array = mon.get("types", ["Normal"]) as Array
	var clean_types: Array[String] = []
	for tp in raw_types:
		var ts := str(tp).strip_edges()
		if not ts.is_empty() and not clean_types.has(ts) and clean_types.size() < 4:
			clean_types.append(ts)
	if clean_types.is_empty():
		clean_types = ["Normal"]

	var compact_types: bool = clean_types.size() >= 3
	var type_box := VBoxContainer.new()
	type_box.name = "SummaryTypePillsBox"
	type_box.add_theme_constant_override("separation", 2)
	left.add_child(type_box)

	var per_row: int = 2 if clean_types.size() == 4 else clean_types.size()
	var row_start: int = 0
	while row_start < clean_types.size():
		var type_row := HBoxContainer.new()
		type_row.alignment = BoxContainer.ALIGNMENT_CENTER
		type_row.add_theme_constant_override("separation", 2 if compact_types else 4)
		type_box.add_child(type_row)
		var row_end: int = mini(clean_types.size(), row_start + per_row)
		for ti in range(row_start, row_end):
			var t_str := clean_types[ti]
			var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, Color(0.75, 0.78, 0.84)) as Color
			var pill := PanelContainer.new()
			var psb := _make_box_style(t_col.darkened(0.68), t_col, 1, 1 if compact_types else 2)
			psb.content_margin_left = 3 if compact_types else 4
			psb.content_margin_right = 3 if compact_types else 4
			pill.add_theme_stylebox_override("panel", psb)
			var tl := Label.new()
			tl.text = str(BattleHUD.COMPACT_TYPE_TAGS.get(t_str.to_lower(), t_str.left(3).to_upper())) if compact_types else t_str.to_upper()
			_style_label(tl, 5 if compact_types else 6, t_col.lightened(0.28))
			pill.add_child(tl)
			type_row.add_child(pill)
		row_start = row_end

	var change_spr_btn := _make_btn("[S] CHANGE SPRITE", Color(0.09, 0.19, 0.28), Color(0.24, 0.94, 1.0))
	change_spr_btn.name = "ChangeSpriteButton"
	change_spr_btn.pressed.connect(func() -> void: open_sprite_gallery())
	left.add_child(change_spr_btn)

	# Right details: HP, EXP bar, Nature, Ability + Description, Held Relic, Origin Zone
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	hbox.add_child(right)

	var lv: int = int(mon.get("level", 1))
	var cur_exp: int = int(mon.get("exp", 0))
	var next_exp: int = GameState.get_exp_for_next_level(lv)
	var hp_v: int = int(mon.get("hp", 0))
	var max_hp_v: int = maxi(1, int(mon.get("max_hp", 1)))

	var vitals_lbl := Label.new()
	vitals_lbl.text = "HP: %d / %d   |   EXP: %d / %d" % [hp_v, max_hp_v, cur_exp, next_exp]
	_style_label(vitals_lbl, 7, Color(0.54, 0.96, 0.70))
	right.add_child(vitals_lbl)

	var exp_bar := ProgressBar.new()
	exp_bar.min_value = 0.0
	exp_bar.max_value = float(maxi(1, next_exp))
	exp_bar.value = clampf(float(cur_exp), 0.0, float(next_exp))
	exp_bar.show_percentage = false
	exp_bar.custom_minimum_size = Vector2(0.0, 6.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.14, 0.22)
	bg.anti_aliasing = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.24, 0.88, 1.0)
	fill.anti_aliasing = false
	exp_bar.add_theme_stylebox_override("background", bg)
	exp_bar.add_theme_stylebox_override("fill", fill)
	right.add_child(exp_bar)

	var base_nat := str(mon.get("nature", "hardy")).strip_edges().to_lower()
	var ov_nat := str(mon.get("nature_stat_override", "")).strip_edges().to_lower()
	var nat_lbl := Label.new()
	nat_lbl.name = "NatureLabel"
	if not ov_nat.is_empty() and ov_nat != base_nat:
		nat_lbl.text = "NATURE: %s  (MINT: %s)" % [base_nat.capitalize(), GameState.get_nature_summary(ov_nat)]
	else:
		nat_lbl.text = "NATURE: %s" % GameState.get_nature_summary(GameState.get_effective_nature(mon))
	_style_label(nat_lbl, 7, Color(0.96, 0.94, 0.86))
	right.add_child(nat_lbl)

	var ab_raw := str(mon.get("ability", "")).strip_edges()
	var ab_disp := ab_raw.replace("_", " ").capitalize() if not ab_raw.is_empty() else "Prehistoric Instinct"
	var ab_lbl := Label.new()
	ab_lbl.name = "AbilityLabel"
	ab_lbl.text = "ABILITY: %s" % ab_disp.to_upper()
	_style_label(ab_lbl, 7, Color(1.0, 0.84, 0.36))
	right.add_child(ab_lbl)

	var ab_desc := Label.new()
	ab_desc.text = GameState.get_ability_description(ab_raw)
	ab_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(ab_desc, 6, Color(0.76, 0.84, 0.92))
	right.add_child(ab_desc)

	var held_raw := str(mon.get("held_item", "")).strip_edges()
	var held_lbl := Label.new()
	held_lbl.text = "HELD RELIC: %s" % ("NONE" if held_raw.is_empty() else held_raw.replace("_", " ").to_upper())
	_style_label(held_lbl, 7, Color(0.46, 0.94, 1.0))
	right.add_child(held_lbl)

	var origin_raw := str(mon.get("origin_zone", "basalt_haven")).replace("_", " ").to_upper()
	var origin_lbl := Label.new()
	origin_lbl.text = "ORIGIN ZONE: %s" % origin_raw
	_style_label(origin_lbl, 6, Color(0.68, 0.78, 0.88))
	right.add_child(origin_lbl)

	# Fusion Controls: Sprite Variant Toggle (BADASS / REFERENCE / custom alts) + DNA Reverse (2-part) / Tri-Core badge
	if is_fused and not is_triple:
		var fusion_row := HBoxContainer.new()
		fusion_row.name = "FusionControlsRow"
		fusion_row.add_theme_constant_override("separation", 4)
		right.add_child(fusion_row)

		var cur_var := FusionSpriteBuilder.normalize_variant(str(mon.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
		var cur_idx := maxi(0, int(mon.get("fusion_sprite_index", 0)))
		var var_btn := _make_btn(
			"[V] %s%s" % [cur_var.to_upper(), " #%d" % (cur_idx + 1) if cur_idx > 0 else ""],
			Color(0.18, 0.12, 0.28),
			Color(0.80, 0.48, 1.0)
		)
		var_btn.name = "VariantToggleButton"
		var_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var_btn.pressed.connect(func() -> void: cycle_active_fusion_variant())
		fusion_row.add_child(var_btn)

		var rev_count := int(GameState.bag.get("amber_reverser", 0)) + int(GameState.bag.get("dna_reverser", 0))
		var can_rev := GameState.can_reverse_party_fusion(party_index, is_at_valencius_lab)
		var rev_txt := "⇄ REVERSE (LAB)" if is_at_valencius_lab else "⇄ REVERSE (x%d)" % rev_count
		var rev_btn := _make_btn(rev_txt, Color(0.10, 0.22, 0.28), Color(0.24, 0.94, 1.0))
		rev_btn.name = "DnaReverseButton"
		rev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rev_btn.disabled = not can_rev
		rev_btn.tooltip_text = "Swap Head <-> Body DNA" if can_rev else "Requires an Amber Reverser (or visit Von Valencius's Lab)"
		rev_btn.pressed.connect(func() -> void: reverse_active_fusion())
		fusion_row.add_child(rev_btn)


func _build_stats_tab(mon: Dictionary) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	_content_box.add_child(hbox)

	# Left: Procedural _draw() Hexagonal Stat Radar
	_radar_ctrl = _HexStatRadar.new()
	_radar_ctrl.custom_minimum_size = Vector2(128.0, 128.0)
	_radar_ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_radar_ctrl.set_stats({
		"hp": int(mon.get("max_hp", 20)),
		"atk": int(mon.get("atk", 10)),
		"def": int(mon.get("def", 10)),
		"sp_atk": int(mon.get("sp_atk", 10)),
		"sp_def": int(mon.get("sp_def", 10)),
		"spd": int(mon.get("spd", 10)),
	}, GameState._ensure_member_evs(mon))
	hbox.add_child(_radar_ctrl)

	# Right: Stat Values + EV Progress Bars highlighting 252 Maxed Stats
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	hbox.add_child(right)

	var evs: Dictionary = GameState._ensure_member_evs(mon)
	var total_ev: int = GameState.get_total_evs(mon)
	var nat_id: String = str(mon.get("nature", "hardy")).to_lower()

	var hdr := Label.new()
	hdr.text = "TOTAL EVs: %d / %d" % [total_ev, GameState.MAX_TOTAL_EV]
	_style_label(hdr, 7, Color(1.0, 0.84, 0.34) if total_ev >= GameState.MAX_TOTAL_EV else Color(0.40, 0.94, 1.0))
	right.add_child(hdr)

	var stat_rows: Array[Array] = [
		["HP",     "max_hp", "hp"],
		["ATK",    "atk",    "atk"],
		["DEF",    "def",    "def"],
		["SP.ATK", "sp_atk", "sp_atk"],
		["SP.DEF", "sp_def", "sp_def"],
		["SPEED",  "spd",    "spd"],
	]
	for spec in stat_rows:
		var lbl_txt: String = str(spec[0])
		var stat_k: String = str(spec[1])
		var ev_k: String = str(spec[2])
		var val: int = int(mon.get(stat_k, 10))
		var ev_v: int = int(evs.get(ev_k, 0))
		var is_max_ev: bool = ev_v >= GameState.MAX_EV_PER_STAT
		var nat_mod: float = GameState.get_nature_modifier(nat_id, ev_k)
		var nat_mark: String = "↑" if nat_mod > 1.01 else ("↓" if nat_mod < 0.99 else "")

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		right.add_child(row)

		var name_l := Label.new()
		name_l.custom_minimum_size = Vector2(74.0, 0.0)
		name_l.text = "%s%s: %d" % [lbl_txt, nat_mark, val]
		var n_col := Color(1.0, 0.56, 0.42) if nat_mod > 1.01 else (Color(0.56, 0.74, 1.0) if nat_mod < 0.99 else Color(0.94, 0.94, 0.90))
		_style_label(name_l, 7, n_col)
		row.add_child(name_l)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = float(GameState.MAX_EV_PER_STAT)
		bar.value = float(ev_v)
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(56.0, 6.0)
		var b_bg := StyleBoxFlat.new()
		b_bg.bg_color = Color(0.11, 0.13, 0.19)
		b_bg.anti_aliasing = false
		var b_fill := StyleBoxFlat.new()
		b_fill.bg_color = Color(1.0, 0.84, 0.24) if is_max_ev else Color(0.24, 0.86, 0.96)
		b_fill.anti_aliasing = false
		bar.add_theme_stylebox_override("background", b_bg)
		bar.add_theme_stylebox_override("fill", b_fill)
		row.add_child(bar)

		var ev_l := Label.new()
		ev_l.custom_minimum_size = Vector2(46.0, 0.0)
		ev_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ev_l.text = "★252" if is_max_ev else "EV %d" % ev_v
		_style_label(ev_l, 6, Color(1.0, 0.88, 0.30) if is_max_ev else Color(0.74, 0.82, 0.92))
		row.add_child(ev_l)


func _build_moveset_tab(mon: Dictionary) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	_content_box.add_child(list)

	var known: Array = mon.get("moves", []) as Array
	if known.is_empty():
		var empty := Label.new()
		empty.text = "No moves learned."
		_style_label(empty, 7, Color(0.74, 0.78, 0.86))
		list.add_child(empty)
		return

	for raw_id in known:
		var mid := str(raw_id).strip_edges().to_lower()
		var mv: MoveVFXData = MoveDatabase.get_move(mid)
		var elem := mv.element_type if mv != null else "Normal"
		var type_col: Color = MoveDatabase.TYPE_COLORS.get(elem, Color(0.80, 0.80, 0.76)) as Color

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.13, 0.20), type_col.darkened(0.25), 1, 4))
		list.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var type_pill := PanelContainer.new()
		type_pill.custom_minimum_size = Vector2(54.0, 0.0)
		type_pill.add_theme_stylebox_override("panel", _make_box_style(type_col.darkened(0.68), type_col, 1, 2))
		var t_lbl := Label.new()
		t_lbl.text = elem.to_upper()
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(t_lbl, 6, type_col.lightened(0.26))
		type_pill.add_child(t_lbl)
		row.add_child(type_pill)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = mv.display_name.to_upper() if mv != null else mid.replace("_", " ").to_upper()
		_style_label(name_lbl, 7, Color(0.98, 0.96, 0.90))
		row.add_child(name_lbl)

		var meta_lbl := Label.new()
		if mv != null:
			var cat_s := "PHY" if mv.category == MoveVFXData.Category.PHYSICAL else ("SPC" if mv.category == MoveVFXData.Category.SPECIAL else "STA")
			var pwr_s := "--" if mv.power <= 0 else str(mv.power)
			var tags: PackedStringArray = get_move_tactical_tags(mv)
			var tag_str := ("  [%s]" % "/".join(tags)) if not tags.is_empty() else ""
			meta_lbl.text = "%s | PWR %s | CD %.1fs%s" % [cat_s, pwr_s, mv.cooldown, tag_str]
		else:
			meta_lbl.text = "CD 2.0s"
		_style_label(meta_lbl, 6, Color(0.76, 0.88, 0.98))
		row.add_child(meta_lbl)


static func get_move_tactical_tags(mv: MoveVFXData) -> PackedStringArray:
	var tags := PackedStringArray()
	if mv == null:
		return tags
	if mv.is_sound_based:
		tags.append("SOUND")
	if mv.max_hits > 1 or mv.is_multi_hit:
		tags.append("MULTI-HIT")
	if mv.triggers_pivot_switch or mv.triggers_baton_pass:
		tags.append("PIVOT")
	if mv.grants_protect:
		tags.append("SHIELD")
	if mv.creates_substitute:
		tags.append("DECOY")
	if mv.applies_taunt:
		tags.append("TAUNT")
	if mv.resets_all_stat_stages:
		tags.append("HAZE")
	if mv.priority > 0:
		tags.append("PRIO+%d" % mv.priority)
	if not mv.sets_hazard.is_empty():
		tags.append("HAZARD")
	return tags


func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	_style_btn(btn, bg, border)
	return btn


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb


class _HexStatRadar extends Control:
	const ORDER: Array[String] = ["hp", "atk", "def", "spd", "sp_def", "sp_atk"]
	const LABELS: Array[String] = ["HP", "ATK", "DEF", "SPE", "SPD", "SPA"]

	var _stats: Dictionary = {}
	var _evs: Dictionary = {}

	func set_stats(stats: Dictionary, evs: Dictionary) -> void:
		_stats = stats.duplicate(true)
		_evs = evs.duplicate(true)
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var max_r: float = minf(size.x, size.y) * 0.36
		var font := ThemeDB.fallback_font

		# Outer & mid hexagonal rings
		for ring in [1.0, 0.66, 0.33]:
			var pts := PackedVector2Array()
			for i in range(6):
				var ang := -PI * 0.5 + float(i) * (TAU / 6.0)
				pts.append(c + Vector2(cos(ang), sin(ang)) * (max_r * float(ring)))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.24, 0.44, 0.58, 0.55), 1.0)

		# Axis spokes & stat labels
		var max_stat: float = 40.0
		for k in ORDER:
			max_stat = maxf(max_stat, float(_stats.get(k, 20)))

		var stat_poly := PackedVector2Array()
		var ev_poly := PackedVector2Array()
		for i in range(6):
			var ang := -PI * 0.5 + float(i) * (TAU / 6.0)
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c, c + dir * max_r, Color(0.20, 0.36, 0.50, 0.45), 1.0)

			var k := ORDER[i]
			var norm_s: float = clampf(float(_stats.get(k, 20)) / max_stat, 0.15, 1.0)
			stat_poly.append(c + dir * (max_r * norm_s))

			var norm_ev: float = clampf(float(_evs.get(k, 0)) / 252.0, 0.08, 1.0)
			ev_poly.append(c + dir * (max_r * norm_ev))

			var l_pos := c + dir * (max_r + 12.0) - Vector2(10.0, -3.0)
			var ev_maxed: bool = int(_evs.get(k, 0)) >= 252
			draw_string(font, l_pos, LABELS[i], HORIZONTAL_ALIGNMENT_CENTER, 22, 6, Color(1.0, 0.88, 0.30) if ev_maxed else Color(0.78, 0.90, 1.0))

		if stat_poly.size() == 6:
			draw_colored_polygon(stat_poly, Color(0.22, 0.86, 1.0, 0.34))
			var stat_outline := stat_poly.duplicate()
			stat_outline.append(stat_poly[0])
			draw_polyline(stat_outline, Color(0.32, 0.96, 1.0, 0.95), 1.5)

		if ev_poly.size() == 6:
			draw_colored_polygon(ev_poly, Color(1.0, 0.78, 0.22, 0.24))
			var ev_outline := ev_poly.duplicate()
			ev_outline.append(ev_poly[0])
			draw_polyline(ev_outline, Color(1.0, 0.82, 0.28, 0.82), 1.0)

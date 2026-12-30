class_name LevelUpUI
extends CanvasLayer

## Authentic Pokémon Post-Battle Party EXP, Stat-Gain & Victory Narration Summary (res://ui/level_up_ui.gd).
##
## Styled in Amber Epoch's Carved-Basalt & Aged-Bronze HD-2D palette with exact official Pokémon audio:
##   - Bottom battle narration box stepping through Defeat -> Trainer Quote -> Prize Money -> Party EXP
##     -> Level-Up Stat Gains -> Newly Learned Moves, advancing with exact `pkmn_dialog_advance` blip.
##   - Full Party EXP grid (1–6 slots) animating simultaneously with exact Gen 5 `pkmn_exp_gain` (pif_bw_exp.wav)
##     sweep, exact `pkmn_exp_full` (pif_expfull.wav) ding at 100%, and layered official `level_up.ogg` fanfare
##     that keeps the looping official Pokémon Victory Theme alive underneath.
##   - Classic right-hand Pokémon Stat-Gain Card displaying exact `OLD ▸ NEW (+Δ)` stats and learned moves.

signal dismissed

@export var fast_mode: bool = false
@export var pixel_font: Font

var _member: Dictionary = {}
var _exp_res: Dictionary = {}
var _battle_summary: Dictionary = {}
var _entries: Array[Dictionary] = [] # [{ party_index, member, exp_res, card, exp_bar, lv_lbl, exp_lbl, tag_lbl }]

var _header_bar: PanelContainer = null
var _header_title_lbl: Label = null
var _header_rewards_lbl: Label = null
var _party_grid: GridContainer = null
var _stat_card: PanelContainer = null
var _stat_header_lbl: Label = null
var _stat_sub_lbl: Label = null
var _stat_rows_host: VBoxContainer = null
var _stat_moves_lbl: Label = null

var _dialog_panel: PanelContainer = null
var _dialog_speaker_lbl: Label = null
var _dialog_text_lbl: Label = null
var _dialog_caret_icon: TextureRect = null
var _continue_btn: Button = null

var _exp_bar: ProgressBar = null # Primary lead EXP bar alias for legacy compatibility
var _level_lbl: Label = null
var _exp_num_lbl: Label = null

var _ready_to_dismiss: bool = false
var _waiting_for_step: bool = false
var _step_confirmed: bool = false
var _typewriter_active: bool = false
var _typewriter_skip_requested: bool = false
var _caret_anim_t: float = 0.0
var _step_lock_timer: float = 0.0
var _sequence_alive: bool = true

var last_played_audio_cues: Array[String] = []


func configure(member: Dictionary, exp_res: Dictionary, p_fast_mode: bool = false, p_font: Font = null) -> void:
	## Legacy single-creature entrypoint (100% compatible with existing QA suites and standalone popups).
	_member = member.duplicate(true)
	_exp_res = exp_res.duplicate(true)
	_battle_summary = {}
	fast_mode = p_fast_mode
	if p_font != null:
		pixel_font = p_font
	_entries = [{
		"party_index": int(_exp_res.get("party_index", 0)),
		"member": _member,
		"exp_res": _exp_res,
		"is_lead": true,
	}]


func configure_post_battle(
	party: Array,
	active_idx: int,
	exp_res: Dictionary,
	battle_summary: Dictionary = {},
	p_fast_mode: bool = false,
	p_font: Font = null
) -> void:
	## Full Pokémon Post-Battle Summary configuration: shows the whole party's EXP bars (lead + EXP Share bench),
	## victory header, trainer defeat quote, prize money, loot, stat-gain cards, and learned moves!
	_exp_res = exp_res.duplicate(true)
	_battle_summary = battle_summary.duplicate(true)
	fast_mode = p_fast_mode
	if p_font != null:
		pixel_font = p_font
	_entries.clear()

	var shared_map: Dictionary = (_exp_res.get("shared_results", {}) as Dictionary) if (_exp_res.get("shared_results") is Dictionary) else {}
	var clean_active: int = clampi(active_idx, 0, maxi(0, party.size() - 1))
	if clean_active >= 0 and clean_active < party.size() and party[clean_active] is Dictionary:
		_member = (party[clean_active] as Dictionary).duplicate(true)
		_entries.append({
			"party_index": clean_active,
			"member": _member,
			"exp_res": _exp_res,
			"is_lead": true,
		})

	for i in range(party.size()):
		if i == clean_active or not (party[i] is Dictionary):
			continue
		var m_dict: Dictionary = (party[i] as Dictionary).duplicate(true)
		if bool(m_dict.get("is_egg", false)):
			continue
		var sub_res: Dictionary = {}
		if shared_map.has(i) and shared_map[i] is Dictionary:
			sub_res = (shared_map[i] as Dictionary).duplicate(true)
		elif shared_map.has(str(i)) and shared_map[str(i)] is Dictionary:
			sub_res = (shared_map[str(i)] as Dictionary).duplicate(true)
		else:
			var lv_now := int(m_dict.get("level", 1))
			var thr_now := maxi(1, GameState.get_exp_for_next_level(lv_now)) if GameState != null else 100
			var exp_now := int(m_dict.get("exp", 0))
			sub_res = {
				"party_index": i,
				"total": 0,
				"old_level": lv_now,
				"new_level": lv_now,
				"levels_gained": 0,
				"old_exp": exp_now,
				"old_threshold": thr_now,
				"new_exp": exp_now,
				"new_threshold": thr_now,
			}
		_entries.append({
			"party_index": i,
			"member": m_dict,
			"exp_res": sub_res,
			"is_lead": false,
		})


func _ready() -> void:
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	call_deferred("_run_pokemon_post_battle_sequence")


func _exit_tree() -> void:
	_sequence_alive = false
	if AudioManager != null:
		AudioManager.stop_exp_bar_sfx()


func _process(delta: float) -> void:
	var dt := maxf(0.0, delta)
	if _step_lock_timer > 0.0:
		_step_lock_timer = maxf(0.0, _step_lock_timer - dt)
	_caret_anim_t += dt * 7.2
	if is_instance_valid(_dialog_caret_icon):
		var show_caret := (_waiting_for_step or _ready_to_dismiss) and not _typewriter_active and _step_lock_timer <= 0.0
		_dialog_caret_icon.visible = show_caret
		if show_caret:
			_dialog_caret_icon.modulate.a = 0.65 + 0.35 * sin(_caret_anim_t)
			_dialog_caret_icon.position.y = 3.0 + sin(_caret_anim_t) * 1.4


func _active_font() -> Font:
	if pixel_font != null:
		return pixel_font
	return MesozoicUIStyle.get_pixel_font()


func _title_font() -> Font:
	return MesozoicUIStyle.get_title_font(_active_font())


func _build_ui() -> void:
	var root := Control.new()
	root.name = "LevelUpUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_root_gui_input)
	add_child(root)

	# Translucent basalt scrim keeps the live HD-2D arena atmospheric behind the Pokémon summary
	var dim := ColorRect.new()
	dim.name = "BackdropScrim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.035, 0.05, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.name = "PostBattleMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(margin)

	var main_vb := VBoxContainer.new()
	main_vb.name = "PostBattleVBox"
	main_vb.add_theme_constant_override("separation", 4)
	main_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(main_vb)

	# ------------------------------------------------------------------
	# 1. TOP VICTORY HEADER RIBBON (Carved-Bronze HD-2D Banner)
	# ------------------------------------------------------------------
	_header_bar = PanelContainer.new()
	_header_bar.name = "VictoryHeaderRibbon"
	_header_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 5, true))
	_header_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(_header_bar)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 5)
	_header_bar.add_child(hdr_hb)

	_header_title_lbl = Label.new()
	_header_title_lbl.name = "VictoryBannerTitle"
	_header_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_lbl.clip_text = true
	var hdr_txt := str(_battle_summary.get("header_title", "")).strip_edges()
	if hdr_txt.is_empty():
		var lead_n := str(_member.get("display_name", str(_member.get("species_id", "COMPANION")).capitalize())).to_upper()
		hdr_txt = "★ %s · EXP & GROWTH ★" % lead_n
	_header_title_lbl.text = hdr_txt
	_style_lbl(_header_title_lbl, 7, Color("#FFE47A"), true)
	hdr_hb.add_child(_header_title_lbl)

	_header_rewards_lbl = Label.new()
	_header_rewards_lbl.name = "VictoryRewardsChip"
	_header_rewards_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header_rewards_lbl.text = _build_header_reward_summary()
	_style_lbl(_header_rewards_lbl, 6, Color("#7CE8B4"), false)
	hdr_hb.add_child(_header_rewards_lbl)

	# ------------------------------------------------------------------
	# 2. CENTER WORKSPACE: PARTY EXP CARDS (LEFT) + POKÉMON STAT-GAIN BOX (RIGHT)
	# ------------------------------------------------------------------
	var mid_hb := HBoxContainer.new()
	mid_hb.name = "PartyAndStatsRow"
	mid_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hb.add_theme_constant_override("separation", 4)
	mid_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(mid_hb)

	var party_frame := PanelContainer.new()
	party_frame.name = "PartyExpFrame"
	party_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, true))
	party_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hb.add_child(party_frame)

	var party_vb := VBoxContainer.new()
	party_vb.add_theme_constant_override("separation", 3)
	party_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_frame.add_child(party_vb)

	var party_sub_hb := HBoxContainer.new()
	party_vb.add_child(party_sub_hb)

	var party_cap_lbl := Label.new()
	party_cap_lbl.text = "PARTY EXP" if _entries.size() > 1 else "EXPERIENCE GAINED"
	party_cap_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(party_cap_lbl, 6, Color("#F4A236"), true)
	party_sub_hb.add_child(party_cap_lbl)

	if _entries.size() > 1 and bool(_exp_res.get("exp_share_enabled", true)):
		var share_lbl := Label.new()
		share_lbl.text = "EXP SHARE ON"
		_style_lbl(share_lbl, 5, Color("#60D8FF"), false)
		party_sub_hb.add_child(share_lbl)

	_party_grid = GridContainer.new()
	_party_grid.name = "PartyExpGrid"
	_party_grid.columns = 2 if _entries.size() >= 3 else 1
	_party_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL if _entries.size() >= 3 else Control.SIZE_SHRINK_CENTER
	_party_grid.add_theme_constant_override("h_separation", 3)
	_party_grid.add_theme_constant_override("v_separation", 3)
	if _entries.size() <= 2:
		var top_sp := Control.new()
		top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		party_vb.add_child(top_sp)
		party_vb.add_child(_party_grid)
		var bot_sp := Control.new()
		bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		party_vb.add_child(bot_sp)
	else:
		party_vb.add_child(_party_grid)

	var is_compact: bool = _entries.size() >= 3
	for idx in range(_entries.size()):
		var ent: Dictionary = _entries[idx]
		var slot_ui := _build_party_exp_slot(ent, is_compact)
		_party_grid.add_child(slot_ui["card"] as Control)
		ent["card"] = slot_ui["card"]
		ent["exp_bar"] = slot_ui["exp_bar"]
		ent["lv_lbl"] = slot_ui["lv_lbl"]
		ent["exp_lbl"] = slot_ui["exp_lbl"]
		ent["tag_lbl"] = slot_ui["tag_lbl"]
		ent["sprite_rect"] = slot_ui["sprite_rect"]
		_entries[idx] = ent
		if idx == 0:
			_exp_bar = slot_ui["exp_bar"] as ProgressBar
			_level_lbl = slot_ui["lv_lbl"] as Label
			_exp_num_lbl = slot_ui["exp_lbl"] as Label

	# Classic Right-Hand Pokémon Stat-Gain Card (slides/appears on Level-Up!)
	_stat_card = PanelContainer.new()
	_stat_card.name = "StatGainCard"
	_stat_card.visible = false
	_stat_card.custom_minimum_size = Vector2(118.0, 0.0)
	_stat_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stat_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, true))
	mid_hb.add_child(_stat_card)

	var sc_vb := VBoxContainer.new()
	sc_vb.add_theme_constant_override("separation", 2)
	_stat_card.add_child(sc_vb)

	_stat_header_lbl = Label.new()
	_stat_header_lbl.name = "StatCardTitle"
	_stat_header_lbl.text = "★ LEVEL UP! ★"
	_stat_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_stat_header_lbl, 6, Color("#FFE47A"), true)
	sc_vb.add_child(_stat_header_lbl)

	_stat_sub_lbl = Label.new()
	_stat_sub_lbl.name = "StatCardSub"
	_stat_sub_lbl.text = ""
	_stat_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stat_sub_lbl.clip_text = true
	_style_lbl(_stat_sub_lbl, 5, Color("#F4A236"), false)
	sc_vb.add_child(_stat_sub_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color("#8C6239")
	sc_vb.add_child(sep)

	_stat_rows_host = VBoxContainer.new()
	_stat_rows_host.name = "StatRowsHost"
	_stat_rows_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stat_rows_host.add_theme_constant_override("separation", 2)
	sc_vb.add_child(_stat_rows_host)

	_stat_moves_lbl = Label.new()
	_stat_moves_lbl.name = "StatLearnedMovesLbl"
	_stat_moves_lbl.visible = false
	_stat_moves_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stat_moves_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(_stat_moves_lbl, 5, Color("#7CF0FF"), true)
	sc_vb.add_child(_stat_moves_lbl)

	# Pre-populate Stat-Gain Card if the lead already leveled up (for instant fast_mode / screenshot parity)
	if not _entries.is_empty():
		var lead_ent: Dictionary = _entries[0]
		if _did_entry_level_up(lead_ent["exp_res"] as Dictionary):
			_populate_stat_gain_card(lead_ent["member"] as Dictionary, lead_ent["exp_res"] as Dictionary)

	# ------------------------------------------------------------------
	# 3. BOTTOM POKÉMON BATTLE NARRATION DIALOGUE BOX (Carved-Bronze 9-Slice)
	# ------------------------------------------------------------------
	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "PokemonPostBattleDialogBox"
	_dialog_panel.custom_minimum_size = Vector2(0.0, 48.0)
	_dialog_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 6, true))
	main_vb.add_child(_dialog_panel)

	var dlg_vb := VBoxContainer.new()
	dlg_vb.add_theme_constant_override("separation", 2)
	_dialog_panel.add_child(dlg_vb)

	var dlg_top := HBoxContainer.new()
	dlg_vb.add_child(dlg_top)

	_dialog_speaker_lbl = Label.new()
	_dialog_speaker_lbl.name = "DialogSpeakerTag"
	_dialog_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialog_speaker_lbl.text = "BATTLE RESULT"
	_style_lbl(_dialog_speaker_lbl, 6, Color("#F4A236"), true)
	dlg_top.add_child(_dialog_speaker_lbl)

	_continue_btn = Button.new()
	_continue_btn.name = "LevelUpContinueBtn"
	_continue_btn.text = "NEXT  [E / ENTER]"
	_continue_btn.visible = false
	MesozoicUIStyle.style_bronze_button(_continue_btn, _active_font(), 6, true)
	_continue_btn.pressed.connect(_on_advance_pressed)
	dlg_top.add_child(_continue_btn)

	var dlg_body_hb := HBoxContainer.new()
	dlg_body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dlg_body_hb.add_theme_constant_override("separation", 4)
	dlg_vb.add_child(dlg_body_hb)

	_dialog_text_lbl = Label.new()
	_dialog_text_lbl.name = "DialogNarrationText"
	_dialog_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialog_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialog_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text_lbl.text = ""
	_style_lbl(_dialog_text_lbl, 8, Color("#FAF4E6"), false)
	dlg_body_hb.add_child(_dialog_text_lbl)

	var caret_wrap := Control.new()
	caret_wrap.custom_minimum_size = Vector2(10.0, 12.0)
	caret_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	dlg_body_hb.add_child(caret_wrap)

	_dialog_caret_icon = TextureRect.new()
	_dialog_caret_icon.name = "DialogAdvanceCaret"
	_dialog_caret_icon.texture = MesozoicUIStyle.make_amber_down_caret_icon()
	_dialog_caret_icon.custom_minimum_size = Vector2(7.0, 5.0)
	_dialog_caret_icon.position = Vector2(1.0, 3.0)
	_dialog_caret_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_dialog_caret_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dialog_caret_icon.visible = false
	caret_wrap.add_child(_dialog_caret_icon)


func _build_party_exp_slot(ent: Dictionary, compact: bool) -> Dictionary:
	var mon: Dictionary = ent["member"] as Dictionary
	var eres: Dictionary = ent["exp_res"] as Dictionary
	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var is_shiny := bool(mon.get("is_shiny", false))
	var old_lv := int(eres.get("old_level", int(mon.get("level", 5))))
	var exp_gain := int(eres.get("total", 0))

	var card := PanelContainer.new()
	card.name = "PartySlot_%d" % int(ent.get("party_index", 0))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_SHRINK_CENTER
	if not compact:
		card.custom_minimum_size = Vector2(0.0, 48.0)
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4 if compact else 5, 3 if compact else 4, Color("#8C6239")))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3 if compact else 7)
	card.add_child(hb)

	var spr_sz := 22.0 if compact else 36.0
	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(spr_sz, spr_sz)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(1 if compact else 2, 1 if compact else 2, Color("#6D4E2E")))
	hb.add_child(icon_box)

	var tex_rect := TextureRect.new()
	tex_rect.name = "PartySlotIcon"
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var vis_sp := DeoxysFormDB.resolve_effective_visual_species_id(mon) if DeoxysFormDB.is_deoxys_member(mon) else sp_id
	var vis_mon: Dictionary = mon.duplicate()
	if vis_sp != sp_id:
		vis_mon["species_id"] = vis_sp
	FusionSpriteBuilder.apply_creature_icon(tex_rect, vis_mon)
	if tex_rect.texture == null:
		tex_rect.texture = BW2SpriteAtlas.get_species_texture(vis_sp)
		if is_shiny:
			ShinyVisuals.apply_to_canvas_item(tex_rect, vis_sp, true)
	icon_box.add_child(tex_rect)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 1 if compact else 2)
	hb.add_child(col)

	# Row 1: Name + LV
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 2)
	col.add_child(r1)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	var disp_name := str(mon.get("nickname", mon.get("display_name", sp_id.capitalize()))).strip_edges()
	if disp_name.is_empty():
		disp_name = sp_id.capitalize()
	name_lbl.text = ("%s%s" % ["✦" if is_shiny else "", disp_name]).to_upper()
	_style_lbl(name_lbl, 5 if compact else 7, Color("#FAF4E6"), true)
	r1.add_child(name_lbl)

	var lv_lbl := Label.new()
	lv_lbl.text = "LV.%d" % old_lv
	_style_lbl(lv_lbl, 5 if compact else 7, Color("#F4A236"), true)
	r1.add_child(lv_lbl)

	# Row 2: Mini HP bar + +EXP readout & boost/cap tags
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 3)
	col.add_child(r2)

	var cur_hp := maxi(0, int(mon.get("hp", int(mon.get("max_hp", 20)))))
	var max_hp := maxi(1, int(mon.get("max_hp", 20)))
	var hp_ratio := clampf(float(cur_hp) / float(max_hp), 0.0, 1.0)
	var hp_bar := ProgressBar.new()
	hp_bar.min_value = 0.0
	hp_bar.max_value = 100.0
	hp_bar.value = hp_ratio * 100.0
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(22.0 if compact else 54.0, 4.0)
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hp_col := Color("#46D678") if hp_ratio > 0.5 else (Color("#F2BE3E") if hp_ratio > 0.22 else Color("#E64C4C"))
	hp_bar.add_theme_stylebox_override("background", _make_bar_sb(Color("#121318"), Color("#5A4027"), 1))
	hp_bar.add_theme_stylebox_override("fill", _make_bar_sb(hp_col, Color.TRANSPARENT, 0))
	r2.add_child(hp_bar)

	var exp_lbl := Label.new()
	exp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	exp_lbl.clip_text = true
	var is_boosted := bool(eres.get("boosted", false))
	var is_capped := bool(eres.get("soft_capped", false)) or bool(eres.get("level_cap_reached", false))
	if exp_gain > 0:
		if compact:
			var suf_c := "★" if is_boosted else (" CAP" if is_capped else "")
			exp_lbl.text = "+%d%s" % [exp_gain, suf_c]
		else:
			var tag_parts: Array[String] = []
			if is_boosted:
				tag_parts.append("LUCKY")
			if is_capped:
				tag_parts.append("CAP")
			var suf := (" [%s]" % "/".join(tag_parts)) if not tag_parts.is_empty() else ""
			exp_lbl.text = "+%d EXP%s" % [exp_gain, suf]
	else:
		exp_lbl.text = "KO" if (compact and cur_hp <= 0) else ("FAINTED" if cur_hp <= 0 else "MAX")
	_style_lbl(exp_lbl, 5 if compact else 6, Color("#FFE082") if exp_gain > 0 else Color("#8E929E"), false)
	r2.add_child(exp_lbl)

	# Row 3: Authentic Pokémon Cyan EXP Bar (with EXP label lip!)
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 2)
	col.add_child(r3)

	var tag_lbl := Label.new()
	tag_lbl.text = "EXP"
	_style_lbl(tag_lbl, 4 if compact else 5, Color("#5AD4FF"), true)
	r3.add_child(tag_lbl)

	var exp_bar := ProgressBar.new()
	exp_bar.name = "ExpProgressBar"
	exp_bar.min_value = 0.0
	exp_bar.max_value = 100.0
	exp_bar.show_percentage = false
	exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_bar.custom_minimum_size = Vector2(0.0, 5.0 if compact else 7.0)
	exp_bar.add_theme_stylebox_override("background", _make_bar_sb(Color("#0D111A"), Color("#8C6239"), 1))
	exp_bar.add_theme_stylebox_override("fill", _make_bar_sb(Color("#36C4F4"), Color("#A2EEFF"), 1))
	r3.add_child(exp_bar)

	var old_exp := float(int(eres.get("old_exp", 0)))
	var old_thr := maxf(1.0, float(int(eres.get("old_threshold", 100))))
	exp_bar.value = clampf((old_exp / old_thr) * 100.0, 0.0, 100.0)

	return {
		"card": card,
		"exp_bar": exp_bar,
		"lv_lbl": lv_lbl,
		"exp_lbl": exp_lbl,
		"tag_lbl": tag_lbl,
		"sprite_rect": tex_rect,
	}


func _build_header_reward_summary() -> String:
	var chips: Array[String] = []
	var is_trainer_sum := bool(_battle_summary.get("is_trainer", false))
	var prize_total := int(_battle_summary.get("prize_total", 0)) if is_trainer_sum else 0
	if prize_total > 0:
		var p_txt := "+%s" % (GameState.format_pokedollars(prize_total) if GameState != null else ("₽%d" % prize_total))
		if bool(_battle_summary.get("prize_doubled", false)):
			p_txt += " (×2)"
		chips.append(p_txt)
	var exp_tot := int(_exp_res.get("total", 0))
	if exp_tot > 0:
		chips.append("+%d EXP" % exp_tot)
	var loots: Array = _battle_summary.get("loot_lines", []) as Array
	if not loots.is_empty():
		chips.append("+LOOT")
	return "  •  ".join(chips)


func _did_entry_level_up(eres: Dictionary) -> bool:
	var old_lv := int(eres.get("old_level", 0))
	var new_lv := int(eres.get("new_level", old_lv))
	var lv_gained := int(eres.get("levels_gained", maxi(0, new_lv - old_lv)))
	return lv_gained > 0 or bool(eres.get("leveled_up", false))


func _extract_stat_delta(eres: Dictionary, canonical_key: String, legacy_key: String) -> int:
	var gains: Variant = eres.get("stat_gains", {})
	if gains is Dictionary and (gains as Dictionary).has(canonical_key):
		return int((gains as Dictionary).get(canonical_key, 0))
	var deltas: Variant = eres.get("stat_deltas", {})
	if deltas is Dictionary:
		var dd := deltas as Dictionary
		if dd.has(canonical_key):
			return int(dd.get(canonical_key, 0))
		if dd.has(legacy_key):
			return int(dd.get(legacy_key, 0))
	return 0


func _extract_learned_move_names(eres: Dictionary) -> Array[String]:
	var names: Array[String] = []
	var raw_arr: Variant = eres.get("learned_moves", [])
	if raw_arr is Array:
		for item in raw_arr:
			var mid := ""
			if item is Dictionary:
				mid = str((item as Dictionary).get("move_id", "")).strip_edges().to_lower()
			else:
				mid = str(item).strip_edges().to_lower()
			if mid.is_empty():
				continue
			var mv := MoveDatabase.get_move(mid)
			var disp := mv.display_name.to_upper() if mv != null else mid.replace("_", " ").to_upper()
			if not names.has(disp):
				names.append(disp)
	return names


func _populate_stat_gain_card(mon: Dictionary, eres: Dictionary) -> void:
	if not is_instance_valid(_stat_rows_host):
		return
	for ch in _stat_rows_host.get_children():
		ch.queue_free()

	var sp_id := str(mon.get("species_id", "kindlony")).to_lower()
	var disp := str(mon.get("nickname", mon.get("display_name", sp_id.capitalize()))).strip_edges().to_upper()
	var old_lv := int(eres.get("old_level", int(mon.get("level", 5))))
	var new_lv := int(eres.get("new_level", old_lv))
	if is_instance_valid(_stat_sub_lbl):
		_stat_sub_lbl.text = "%s   LV.%d ▸ LV.%d" % [disp, old_lv, new_lv]

	var stat_defs: Array[Array] = [
		["MAX HP", "max_hp", "hp"],
		["ATTACK", "atk", "atk"],
		["DEFENSE", "def", "def"],
		["SP. ATK", "sp_atk", "spa"],
		["SP. DEF", "sp_def", "spd"],
		["SPEED", "spd", "spe"],
	]
	for sd in stat_defs:
		var lbl_name := str(sd[0])
		var key := str(sd[1])
		var leg_key := str(sd[2])
		var new_val := int(mon.get(key, 0))
		var delta_val := _extract_stat_delta(eres, key, leg_key)
		var old_val := maxi(1, new_val - delta_val)

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 2)
		_stat_rows_host.add_child(row)

		var k_lbl := Label.new()
		k_lbl.text = lbl_name
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_lbl(k_lbl, 5, Color("#C4B79B"), false)
		row.add_child(k_lbl)

		var val_lbl := Label.new()
		val_lbl.text = "%d▸%d" % [old_val, new_val] if delta_val > 0 else "%d" % new_val
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_lbl(val_lbl, 5, Color("#FAF4E6"), true)
		row.add_child(val_lbl)

		var d_lbl := Label.new()
		d_lbl.custom_minimum_size = Vector2(18.0, 0.0)
		d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d_lbl.text = "+%d" % delta_val if delta_val > 0 else "+0"
		_style_lbl(d_lbl, 5, Color("#58F287") if delta_val > 0 else Color("#6C707E"), delta_val > 0)
		row.add_child(d_lbl)

	var move_names := _extract_learned_move_names(eres)
	if is_instance_valid(_stat_moves_lbl):
		if not move_names.is_empty():
			_stat_moves_lbl.text = "★ LEARNED: %s" % ", ".join(move_names)
			_stat_moves_lbl.visible = true
		else:
			_stat_moves_lbl.visible = false


func _highlight_party_slot(ent: Dictionary, active_gold: bool) -> void:
	var card := ent.get("card") as PanelContainer
	if is_instance_valid(card):
		var sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if active_gold else "plaque_slate_row", 4.0, 3.0, 4.0, 3.0)
		card.add_theme_stylebox_override("panel", sb)
	var lv_lbl := ent.get("lv_lbl") as Label
	if is_instance_valid(lv_lbl):
		lv_lbl.add_theme_color_override("font_color", Color("#FFE47A") if active_gold else Color("#F4A236"))


func _run_pokemon_post_battle_sequence() -> void:
	if fast_mode:
		_finish_instant_fast_mode()
		return

	# ------------------------------------------------------------------
	# PHASE 1: Classic Pokémon Victory / Trainer Defeat / Prize Narration
	# ------------------------------------------------------------------
	var is_trainer := bool(_battle_summary.get("is_trainer", false))
	var trainer_name := str(_battle_summary.get("trainer_name", "")).strip_edges()
	var trainer_quote := str(_battle_summary.get("trainer_quote", "")).strip_edges()
	var defeated_sp := str(_battle_summary.get("defeated_species_name", "")).strip_edges()
	var prize_total := int(_battle_summary.get("prize_total", 0))
	var prize_doubled := bool(_battle_summary.get("prize_doubled", false))
	var loot_lines: Array = _battle_summary.get("loot_lines", []) as Array

	if is_trainer and not trainer_name.is_empty():
		await _show_narration_step("VICTORY", "You defeated %s!" % trainer_name, true, 0.45)
		if not _sequence_alive: return
		if not trainer_quote.is_empty():
			await _show_narration_step(trainer_name.to_upper(), "\"%s\"" % trainer_quote, true, 0.36)
			if not _sequence_alive: return
	elif not defeated_sp.is_empty():
		await _show_narration_step("VICTORY", "The wild %s fainted!" % defeated_sp.to_upper(), false, 0.78)
		if not _sequence_alive: return

	if is_trainer and prize_total > 0:
		var money_str := GameState.format_pokedollars(prize_total) if GameState != null else ("₽%d" % prize_total)
		var coin_sfx := " (Amulet Coin ×2!)" if prize_doubled else ""
		_play_audio_cue("pkmn_item_level")
		await _show_narration_step("PRIZE MONEY", "You got %s for winning!%s" % [money_str, coin_sfx], true, 0.42)
		if not _sequence_alive: return

	for raw_loot in loot_lines:
		var l_txt := str(raw_loot).strip_edges()
		if l_txt.is_empty():
			continue
		_play_audio_cue("pkmn_item_level")
		await _show_narration_step("BATTLE REWARD", l_txt, true, 0.36)
		if not _sequence_alive: return

	# ------------------------------------------------------------------
	# PHASE 2: Simultaneous Party EXP Sweep with EXACT Gen 5 BW2 EXP SFX!
	# ------------------------------------------------------------------
	var any_exp_gained := false
	var any_leveled := false
	for ent in _entries:
		var er: Dictionary = ent["exp_res"] as Dictionary
		if int(er.get("total", 0)) > 0:
			any_exp_gained = true
		if _did_entry_level_up(er):
			any_leveled = true

	if any_exp_gained:
		var lead_name := str(_member.get("nickname", _member.get("display_name", "Your lead"))).strip_edges().to_upper()
		var exp_line := "Your party gained EXP. Points!" if _entries.size() > 1 else ("%s gained %d EXP. Points!" % [lead_name, int(_exp_res.get("total", 0))])
		await _show_narration_step("EXPERIENCE", exp_line, false, 0.28)
		if not _sequence_alive: return

		# Compute initial & first-leg target percentages for every party member
		var bar_starts: Array[float] = []
		var bar_leg1_ends: Array[float] = []
		var bar_final_ends: Array[float] = []
		for ent in _entries:
			var er: Dictionary = ent["exp_res"] as Dictionary
			var old_e := float(int(er.get("old_exp", 0)))
			var old_t := maxf(1.0, float(int(er.get("old_threshold", 100))))
			var new_e := float(int(er.get("new_exp", int((ent["member"] as Dictionary).get("exp", 0)))))
			var new_t := maxf(1.0, float(int(er.get("new_threshold", 100))))
			var s_pct := clampf((old_e / old_t) * 100.0, 0.0, 100.0)
			var e_pct := clampf((new_e / new_t) * 100.0, 0.0, 100.0)
			bar_starts.append(s_pct)
			bar_leg1_ends.append(100.0 if _did_entry_level_up(er) else e_pct)
			bar_final_ends.append(e_pct)

		# Play EXACT Gen 5 BW2 rising EXP bar sweep!
		_play_audio_cue("pkmn_exp_gain")
		await _tween_all_bars(bar_starts, bar_leg1_ends, 0.96)
		if AudioManager != null:
			AudioManager.stop_exp_bar_sfx()
		if not _sequence_alive: return

		# ------------------------------------------------------------------
		# PHASE 3: Per-Creature Level-Up Fanfare, Stat-Gain Card & Learned Moves!
		# ------------------------------------------------------------------
		if any_leveled:
			for idx in range(_entries.size()):
				var ent: Dictionary = _entries[idx]
				var er: Dictionary = ent["exp_res"] as Dictionary
				if not _did_entry_level_up(er):
					continue
				var mon: Dictionary = ent["member"] as Dictionary
				var mon_name := str(mon.get("nickname", mon.get("display_name", str(mon.get("species_id", "")).capitalize()))).strip_edges().to_upper()
				var new_lv := int(er.get("new_level", int(mon.get("level", 1))))

				# Exact Pokémon EXP-full ding -> Official Pokémon Level-Up fanfare (layered over looping Victory theme!)
				_play_audio_cue("pkmn_exp_full")
				await _wait_unscaled(0.38)
				if not _sequence_alive: return
				_play_audio_cue("level_up")

				_highlight_party_slot(ent, true)
				var lv_lbl := ent.get("lv_lbl") as Label
				if is_instance_valid(lv_lbl):
					lv_lbl.text = "LV.%d" % new_lv
				_populate_stat_gain_card(mon, er)
				if is_instance_valid(_stat_card):
					_stat_card.visible = true

				await _show_narration_step("LEVEL UP!", "%s grew to Lv. %d!" % [mon_name, new_lv], true, 0.52)
				if not _sequence_alive: return

				# Newly learned move callouts with exact Pokémon move-learned chime!
				var learned_names := _extract_learned_move_names(er)
				for mv_name in learned_names:
					_play_audio_cue("pkmn_item_level")
					await _show_narration_step("NEW MOVE!", "%s learned %s!" % [mon_name, mv_name], true, 0.42)
					if not _sequence_alive: return

				# Sweep remaining EXP past the level-up boundary (0% -> new_exp/new_threshold)
				var bar := ent.get("exp_bar") as ProgressBar
				var rem_pct: float = bar_final_ends[idx]
				if is_instance_valid(bar):
					bar.value = 0.0
					if rem_pct > 1.5:
						_play_audio_cue("pkmn_exp_gain")
						await _tween_single_bar(bar, 0.0, rem_pct, 0.48)
						if AudioManager != null:
							AudioManager.stop_exp_bar_sfx()
						if not _sequence_alive: return
				_highlight_party_slot(ent, false)

	# ------------------------------------------------------------------
	# PHASE 4: Final Ready-to-Exit Prompt
	# ------------------------------------------------------------------
	_enable_continue()


func _finish_instant_fast_mode() -> void:
	var featured_level_ent: Dictionary = {}
	for ent in _entries:
		var er: Dictionary = ent["exp_res"] as Dictionary
		var mon: Dictionary = ent["member"] as Dictionary
		var new_lv := int(er.get("new_level", int(mon.get("level", 1))))
		var new_e := float(int(er.get("new_exp", int(mon.get("exp", 0)))))
		var new_t := maxf(1.0, float(int(er.get("new_threshold", 100))))
		var lv_lbl := ent.get("lv_lbl") as Label
		if is_instance_valid(lv_lbl):
			lv_lbl.text = "LV.%d" % new_lv
		var bar := ent.get("exp_bar") as ProgressBar
		if is_instance_valid(bar):
			bar.value = clampf((new_e / new_t) * 100.0, 0.0, 100.0)
		if _did_entry_level_up(er):
			_highlight_party_slot(ent, true)
			if featured_level_ent.is_empty():
				featured_level_ent = ent
	if not featured_level_ent.is_empty():
		var f_mon: Dictionary = featured_level_ent["member"] as Dictionary
		var f_er: Dictionary = featured_level_ent["exp_res"] as Dictionary
		_populate_stat_gain_card(f_mon, f_er)
		if is_instance_valid(_stat_card):
			_stat_card.visible = true
		var feat_n := str(f_mon.get("nickname", f_mon.get("display_name", str(f_mon.get("species_id", "COMPANION")).capitalize()))).to_upper()
		if is_instance_valid(_dialog_speaker_lbl):
			_dialog_speaker_lbl.text = "LEVEL UP!"
		if is_instance_valid(_dialog_text_lbl):
			var learned_mv := _extract_learned_move_names(f_er)
			var mv_txt := ("  Learned %s!" % ", ".join(learned_mv)) if not learned_mv.is_empty() else ""
			_dialog_text_lbl.text = "%s grew to Lv. %d!%s" % [feat_n, int(f_er.get("new_level", int(f_mon.get("level", 1)))), mv_txt]
	else:
		var lead_n := str(_member.get("display_name", str(_member.get("species_id", "COMPANION")).capitalize())).to_upper()
		if is_instance_valid(_dialog_speaker_lbl):
			_dialog_speaker_lbl.text = "BATTLE RESULT"
		if is_instance_valid(_dialog_text_lbl):
			_dialog_text_lbl.text = "%s gained %d EXP. Points!" % [lead_n, int(_exp_res.get("total", 0))]
	_enable_continue()


func _show_narration_step(speaker: String, text: String, wait_for_confirm: bool, min_lock_sec: float = 0.20) -> void:
	if is_instance_valid(_dialog_speaker_lbl):
		_dialog_speaker_lbl.text = speaker
	if is_instance_valid(_dialog_text_lbl):
		_dialog_text_lbl.text = text
		_dialog_text_lbl.visible_characters = 0
		_typewriter_active = true
		_typewriter_skip_requested = false
		var total_chars := text.length()
		var chars_shown := 0.0
		var cps := 58.0
		while int(chars_shown) < total_chars and _sequence_alive and is_inside_tree():
			if _typewriter_skip_requested:
				break
			var dt := maxf(0.008, get_process_delta_time())
			chars_shown += cps * dt
			_dialog_text_lbl.visible_characters = mini(total_chars, int(chars_shown))
			await get_tree().process_frame
		_dialog_text_lbl.visible_characters = -1
		_typewriter_active = false
		_typewriter_skip_requested = false

	if not wait_for_confirm:
		if min_lock_sec > 0.0:
			await _wait_unscaled(min_lock_sec)
		return

	_waiting_for_step = true
	_step_confirmed = false
	_step_lock_timer = min_lock_sec
	if is_instance_valid(_continue_btn):
		_continue_btn.text = "NEXT  [E / ENTER]"
		_continue_btn.visible = true
		_continue_btn.call_deferred("grab_focus")
	while not _step_confirmed and _sequence_alive and is_inside_tree():
		await get_tree().process_frame
	_waiting_for_step = false
	if is_instance_valid(_continue_btn) and not _ready_to_dismiss:
		_continue_btn.visible = false


func _tween_all_bars(starts: Array[float], ends: Array[float], dur: float) -> void:
	var elapsed := 0.0
	while elapsed < dur and _sequence_alive and is_inside_tree():
		var dt := maxf(0.008, get_process_delta_time())
		elapsed = minf(dur, elapsed + dt)
		var u := clampf(elapsed / maxf(0.01, dur), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - u, 1.6)
		for i in range(mini(_entries.size(), mini(starts.size(), ends.size()))):
			var bar := _entries[i].get("exp_bar") as ProgressBar
			if is_instance_valid(bar):
				bar.value = lerpf(starts[i], ends[i], eased)
		await get_tree().process_frame


func _tween_single_bar(bar: ProgressBar, from_v: float, to_v: float, dur: float) -> void:
	var elapsed := 0.0
	while elapsed < dur and _sequence_alive and is_inside_tree():
		var dt := maxf(0.008, get_process_delta_time())
		elapsed = minf(dur, elapsed + dt)
		var u := clampf(elapsed / maxf(0.01, dur), 0.0, 1.0)
		if is_instance_valid(bar):
			bar.value = lerpf(from_v, to_v, u)
		await get_tree().process_frame


func _wait_unscaled(sec: float) -> void:
	var left := sec
	while left > 0.0 and _sequence_alive and is_inside_tree():
		left -= maxf(0.008, get_process_delta_time())
		await get_tree().process_frame


func _play_audio_cue(cue_id: String) -> void:
	last_played_audio_cues.append(cue_id)
	if AudioManager == null:
		return
	match cue_id:
		"pkmn_exp_gain":
			AudioManager.start_exp_bar_sfx(1.0)
		"pkmn_exp_full":
			AudioManager.play_exp_full_ding()
		"level_up":
			AudioManager.play_jingle("level_up")
		"pkmn_item_level":
			AudioManager.play_reward_chime()
		"pkmn_dialog_advance":
			AudioManager.play_dialog_advance_sfx()
		_:
			AudioManager.play_sfx(cue_id, 0.0, -2.0, "SFX_UI")


func _enable_continue() -> void:
	_ready_to_dismiss = true
	_step_lock_timer = 0.0 if fast_mode else 0.25
	if is_instance_valid(_dialog_text_lbl) and _dialog_text_lbl.text.is_empty():
		_dialog_text_lbl.text = "Press [E / ENTER] to return to the Kindle Isles."
	if is_instance_valid(_continue_btn):
		_continue_btn.text = "CONTINUE  [E / ENTER]"
		_continue_btn.visible = true
		_continue_btn.call_deferred("grab_focus")


func is_stat_card_visible() -> bool:
	return is_instance_valid(_stat_card) and _stat_card.visible


func _on_advance_pressed() -> void:
	if _typewriter_active:
		_typewriter_skip_requested = true
		return
	if _step_lock_timer > 0.0:
		return
	if _waiting_for_step:
		_play_audio_cue("pkmn_dialog_advance")
		_step_confirmed = true
		return
	if _ready_to_dismiss:
		_dismiss()


func _dismiss() -> void:
	if not _sequence_alive and not _ready_to_dismiss:
		return
	_ready_to_dismiss = false
	_sequence_alive = false
	if AudioManager != null:
		AudioManager.stop_exp_bar_sfx()
		AudioManager.play_dialog_advance_sfx()
	dismissed.emit()
	queue_free()


func _on_root_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_on_advance_pressed()


func _unhandled_input(event: InputEvent) -> void:
	var pressed_advance: bool = (
		event.is_action_pressed("ui_accept")
		or event.is_action_pressed("interact")
		or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	)
	if pressed_advance:
		get_viewport().set_input_as_handled()
		_on_advance_pressed()
		return
	if _ready_to_dismiss and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dismiss()


func _style_lbl(lbl: Label, sz: int, col: Color, is_title: bool = false) -> void:
	lbl.add_theme_font_override("font", _title_font() if is_title else _active_font())
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.88))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_bar_sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(1)
	sb.anti_aliasing = false
	return sb

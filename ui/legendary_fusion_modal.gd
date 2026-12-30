class_name LegendaryFusionModal
extends CanvasLayer

## Carved Aged-Bronze & Dark-Basalt 2-Slot & 3-Slot Legendary Fusion & Separation Modal
## (res://ui/LegendaryFusionModal.tscn / res://ui/legendary_fusion_modal.gd).
## Supports:
##   - DNA Splicers  (Kyurem + Reshiram -> White Kyurem | Kyurem + Zekrom -> Black Kyurem
##                    | Kyurem + Reshiram + Zekrom OR White/Black Kyurem + 3rd Dragon -> Original Dragon!)
##   - Tri-Core Splicer (Ignition + Conduit + Extinction Fossils -> K-Pg Apex Sovereign)
##   - N-Solarizer   (Necrozma + Solgaleo -> Dusk Mane Necrozma)
##   - N-Lunarizer   (Necrozma + Lunala -> Dawn Wings Necrozma)
##   - Reins of Unity (Calyrex + Glastrier -> Ice Rider | Calyrex + Spectrier -> Shadow Rider)
## Strictly 100% 9-slice StyleBoxTexture (res://assets/ui/paleo_tech/, 0 StyleBoxFlat)
## and TEXTURE_FILTER_NEAREST pixel-art sprites/icons.

signal fusion_completed(result: Dictionary)
signal separation_completed(result: Dictionary)
signal closed

const COL_GOLD_TITLE: Color = Color("#FFF2B8")
const COL_AMBER: Color = Color("#F4A236")
const COL_CREAM: Color = Color("#F4ECD8")
const COL_SLATE: Color = Color("#A8B0C2")
const COL_POS: Color = Color("#5CE888")
const COL_NEG: Color = Color("#FF6A6A")
const COL_NEUT: Color = Color("#98A2B6")
const COL_CYAN: Color = Color("#62ECFF")

const STAT_META: Array[Dictionary] = [
	{ "key": "hp",     "label": "HP",  "col": Color("#5EE482") },
	{ "key": "atk",    "label": "ATK", "col": Color("#FF725C") },
	{ "key": "def",    "label": "DEF", "col": Color("#F4B844") },
	{ "key": "sp_atk", "label": "SPA", "col": Color("#DC78FF") },
	{ "key": "sp_def", "label": "SPD", "col": Color("#64D4FF") },
	{ "key": "spd",    "label": "SPE", "col": Color("#FFE668") },
]

static var _pointer_tex: ImageTexture = null

var _key_item_id: String = "dna_splicers"
var _auto_save: bool = true
var _is_separate_mode: bool = false
var _is_triple_mode: bool = false
var _is_triple_separate: bool = false
var _is_upgrade_choice_mode: bool = false
var _supports_triple: bool = false
var _triple_result_form_id: String = ""
var _host_idx: int = -1
var _donor_choices: Array[Dictionary] = []
var _action_choices: Array[Dictionary] = []
var _triple_donor_indices: Array[int] = []
var _selected_donor_idx: int = 0
var _close_cb: Callable = Callable()

var _s_outer: StyleBoxTexture = null
var _s_header: StyleBoxTexture = null
var _s_pill: StyleBoxTexture = null
var _s_row_norm: StyleBoxTexture = null
var _s_row_hov: StyleBoxTexture = null
var _s_row_sel: StyleBoxTexture = null
var _s_bezel: StyleBoxTexture = null
var _s_crimson: StyleBoxTexture = null
var _s_crimson_foc: StyleBoxTexture = null

var _root_panel: PanelContainer = null
var _donor_buttons: Array[Button] = []
var _donor_arrows: Array[TextureRect] = []
var _result_sprite: TextureRect = null
var _result_name_lbl: Label = null
var _result_types_lbl: Label = null
var _result_ability_lbl: Label = null
var _result_swap_lbl: Label = null
var _stat_rows: Array[Dictionary] = []
var _status_lbl: Label = null
var _confirm_btn: Button = null
var _close_btn: Button = null
var _flash_rect: ColorRect = null


func configure(p_key_item_id: String, p_auto_save: bool = true, p_close_cb: Callable = Callable()) -> void:
	_key_item_id = p_key_item_id.strip_edges().to_lower()
	_auto_save = p_auto_save
	_close_cb = p_close_cb


func _ready() -> void:
	name = "LegendaryFusionModal"
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_load_styles()
	_resolve_candidates()
	_build_ui()
	_refresh_preview()
	if is_instance_valid(_root_panel):
		_root_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_root_panel, "modulate:a", 1.0, 0.14)


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _load_styles() -> void:
	_s_outer = MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 10.0, 12.0, 10.0)
	_s_header = MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 8.0, 3.0, 8.0, 3.0)
	_s_pill = MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	_s_row_norm = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 3.0, 6.0, 3.0)
	_s_row_hov = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 3.0, 6.0, 3.0)
	_s_row_sel = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 3.0, 6.0, 3.0)
	_s_bezel = MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 6.0, 6.0, 6.0, 6.0)
	_s_crimson = MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 10.0, 3.0, 10.0, 3.0)
	_s_crimson_foc = MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 10.0, 3.0, 10.0, 3.0)


func _pad(sb: StyleBoxTexture, l: float, t: float, r: float, b: float) -> StyleBoxTexture:
	var c := sb.duplicate() as StyleBoxTexture
	c.content_margin_left = l
	c.content_margin_top = t
	c.content_margin_right = r
	c.content_margin_bottom = b
	return c


func _apply_font(ctrl: Control, sz: int, col: Color) -> void:
	var pf := MesozoicUIStyle.get_pixel_font()
	if pf != null:
		ctrl.add_theme_font_override("font", pf)
	ctrl.add_theme_font_size_override("font_size", sz)
	ctrl.add_theme_color_override("font_color", col)


func _lbl(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_font(l, sz, col)
	return l


static func _get_pointer() -> ImageTexture:
	if _pointer_tex != null:
		return _pointer_tex
	var img := Image.create(6, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array[String] = ["oo....", "oHo...", "oHGo..", "oHGGo.", "oHGo..", "oHo...", "oo...."]
	for y in range(7):
		for x in range(6):
			match rows[y][x]:
				"o": img.set_pixel(x, y, Color("#2B1A08"))
				"G": img.set_pixel(x, y, Color("#FFE26A"))
				"H": img.set_pixel(x, y, Color("#FFF9CC"))
	_pointer_tex = ImageTexture.create_from_image(img)
	return _pointer_tex


func _resolve_candidates() -> void:
	var cand := LegendaryFormManager.find_fusion_candidates(_key_item_id, GameState)
	var recipe: Dictionary = cand.get("recipe", {}) as Dictionary
	_is_triple_mode = bool(cand.get("is_triple", false))
	_supports_triple = bool(cand.get("supports_triple", false))
	_triple_result_form_id = str(cand.get("triple_result_form_id", "")).strip_edges().to_lower()
	_is_triple_separate = false
	_is_upgrade_choice_mode = false
	var triple_fused_hosts: Array = cand.get("triple_fused_hosts", []) as Array
	var pair_fused_hosts: Array = cand.get("pair_fused_hosts", []) as Array
	var unfused_hosts: Array = cand.get("unfused_hosts", []) as Array
	var triple_ready := bool(cand.get("triple_ready", false))
	var triple_upgrade_ready := bool(cand.get("triple_upgrade_ready", false))
	_donor_choices.clear()
	_action_choices.clear()
	_triple_donor_indices.clear()
	for d in (cand.get("donors", []) as Array):
		if d is Dictionary:
			_donor_choices.append(d as Dictionary)
	for ri in (cand.get("ready_donor_indices", []) as Array):
		_triple_donor_indices.append(int(ri))

	if not triple_fused_hosts.is_empty():
		_is_separate_mode = true
		_is_triple_separate = true
		_host_idx = int(triple_fused_hosts[0])
	elif triple_upgrade_ready:
		# 2-Way -> 3-Way Upgrade Mode (e.g. White Kyurem + Zekrom OR Black Kyurem + Reshiram)
		_is_separate_mode = false
		_is_upgrade_choice_mode = true
		_host_idx = int(cand.get("triple_upgrade_host_idx", -1))
		var third_idx := int(cand.get("triple_upgrade_donor_idx", -1))
		var third_sp := str(cand.get("triple_upgrade_donor_species", "")).strip_edges().to_lower()
		var third_mon: Dictionary = GameState.party[third_idx] if (third_idx >= 0 and third_idx < GameState.party.size()) else {}
		var third_disp := str(third_mon.get("display_name", third_sp.capitalize())).to_upper()
		var host_m := _get_host_mon()
		var stored_p: Dictionary = (host_m.get("fused_partner_data", {}) as Dictionary) if (host_m.get("fused_partner_data") is Dictionary) else {}
		var stored_disp := str(stored_p.get("display_name", "Partner")).to_upper()
		var tr_fd := LegendaryFormManager.get_form_data(_triple_result_form_id)
		var tr_name := str(tr_fd.get("display_name", "Original Dragon")).to_upper()
		_action_choices.append({
			"kind": "triple_upgrade",
			"btn_name": "TripleFuseOriginalDragonBtn",
			"label": "TRIPLE FUSE (%s)" % tr_name,
			"sub": "+ %s → 3-WAY" % third_disp,
			"accent_hex": str(tr_fd.get("vfx_color", "#62ECFF")),
			"sprite_mon": { "species_id": _triple_result_form_id, "current_form_id": _triple_result_form_id, "is_shiny": bool(host_m.get("is_shiny", false)) or bool(third_mon.get("is_shiny", false)) },
			"third_donor_idx": third_idx,
			"result_form_id": _triple_result_form_id,
		})
		_action_choices.append({
			"kind": "separate_pair",
			"btn_name": "SeparatePairBtn",
			"label": "SEPARATE PAIR",
			"sub": "→ RESTORE %s" % stored_disp,
			"accent_hex": "#88E8FF",
			"sprite_mon": stored_p,
			"result_form_id": "",
		})
	elif not pair_fused_hosts.is_empty():
		_is_separate_mode = true
		_is_triple_separate = false
		_host_idx = int(pair_fused_hosts[0])
	elif not unfused_hosts.is_empty():
		_is_separate_mode = false
		_host_idx = int(unfused_hosts[0])
		if not _is_triple_mode:
			if triple_ready and _triple_donor_indices.size() == 2 and not _triple_result_form_id.is_empty():
				var tr_fd := LegendaryFormManager.get_form_data(_triple_result_form_id)
				var tr_name := str(tr_fd.get("display_name", "Original Dragon")).to_upper()
				var d1_m: Dictionary = GameState.party[_triple_donor_indices[0]]
				var d2_m: Dictionary = GameState.party[_triple_donor_indices[1]]
				var host_m := _get_host_mon()
				var any_sh := bool(host_m.get("is_shiny", false)) or bool(d1_m.get("is_shiny", false)) or bool(d2_m.get("is_shiny", false))
				_action_choices.append({
					"kind": "triple_direct",
					"btn_name": "TripleFuseOriginalDragonBtn",
					"label": "TRIPLE FUSE (%s)" % tr_name,
					"sub": "%s + %s" % [str(d1_m.get("display_name", "Reshiram")).to_upper(), str(d2_m.get("display_name", "Zekrom")).to_upper()],
					"accent_hex": str(tr_fd.get("vfx_color", "#62ECFF")),
					"sprite_mon": { "species_id": _triple_result_form_id, "current_form_id": _triple_result_form_id, "is_shiny": any_sh },
					"donor1_idx": _triple_donor_indices[0],
					"donor2_idx": _triple_donor_indices[1],
					"result_form_id": _triple_result_form_id,
				})
			for dc in _donor_choices:
				var d_idx := int(dc.get("party_index", -1))
				var d_mon: Dictionary = GameState.party[d_idx] if (d_idx >= 0 and d_idx < GameState.party.size()) else {}
				var res_fid := str(dc.get("result_form_id", ""))
				var res_fd := LegendaryFormManager.get_form_data(res_fid)
				_action_choices.append({
					"kind": "pair_fuse",
					"btn_name": "DonorBtn_%s" % str(dc.get("species_id", "")),
					"label": str(d_mon.get("display_name", str(dc.get("species_id", "")).capitalize())).to_upper(),
					"sub": "→ %s" % str(res_fd.get("display_name", res_fid)).to_upper(),
					"accent_hex": str(res_fd.get("vfx_color", "#F4A236")),
					"sprite_mon": d_mon,
					"party_index": d_idx,
					"species_id": str(dc.get("species_id", "")),
					"result_form_id": res_fid,
				})
	else:
		_is_separate_mode = false
		_host_idx = -1
	_selected_donor_idx = 0
	var _unused_rec := recipe


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.64)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(center)

	_root_panel = PanelContainer.new()
	_root_panel.name = "LegendaryFusionOuterFrame"
	_root_panel.custom_minimum_size = Vector2(362.0, 222.0)
	_root_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root_panel.add_theme_stylebox_override("panel", _pad(_s_outer, 10.0, 8.0, 10.0, 8.0))
	center.add_child(_root_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 5)
	_root_panel.add_child(main_vb)

	# 1. Carved-Bronze Header Bar
	var recipe := LegendaryFormManager.get_fusion_recipe(_key_item_id)
	var item_disp := str(recipe.get("display_name", _key_item_id.replace("_", " ").capitalize())).to_upper()
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _pad(_s_header, 7.0, 3.0, 7.0, 3.0))
	main_vb.add_child(hdr)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 5)
	hdr.add_child(hdr_hb)

	var item_icon := TextureRect.new()
	item_icon.custom_minimum_size = Vector2(14.0, 14.0)
	item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item_icon.texture = HD2DMenuIcons.get_item_preview_icon(_key_item_id, "KEY ITEM", COL_AMBER)
	hdr_hb.add_child(item_icon)

	var mode_tag := "SEPARATION" if _is_separate_mode else ("3-WAY RESONANCE" if _is_upgrade_choice_mode else "LEGENDARY FUSION")
	var t_lbl := _lbl("%s · %s" % [item_disp, mode_tag], 7, COL_GOLD_TITLE)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(t_lbl)

	var badge_p := PanelContainer.new()
	badge_p.add_theme_stylebox_override("panel", _pad(_s_pill, 6.0, 1.0, 6.0, 1.0))
	hdr_hb.add_child(badge_p)
	var host_mon := _get_host_mon()
	var is_sh := bool(host_mon.get("is_shiny", false))
	var has_triple_opt := _is_triple_mode or _is_triple_separate or _is_upgrade_choice_mode or (not _action_choices.is_empty() and str(_action_choices[0].get("kind", "")) == "triple_direct")
	var badge_txt := ("✦ SHINY" if is_sh else (("SEPARATE TRIO" if _is_triple_separate else "SEPARATE") if _is_separate_mode else ("3-WAY READY" if has_triple_opt else "2-SLOT SPLICE")))
	badge_p.add_child(_lbl(badge_txt, 5, ShinyVisuals.SHINY_GOLD_COLOR if is_sh else COL_CYAN, HORIZONTAL_ALIGNMENT_RIGHT))

	# 2. Body Split: Left 2-Slot Pairing | Right Resulting Form & Stat Diff Preview
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 7)
	main_vb.add_child(body_hb)

	# LEFT COLUMN — Slot 1 (Host) + Slot 2-3 (Action/Donor Selector or Stored Partners)
	var left_vb := VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(148.0, 0.0)
	left_vb.add_theme_constant_override("separation", 3)
	body_hb.add_child(left_vb)

	left_vb.add_child(_lbl("SLOT 1 · HOST VESSEL", 5, COL_AMBER))
	var host_card := PanelContainer.new()
	host_card.add_theme_stylebox_override("panel", _pad(_s_row_norm, 5.0, 3.0, 5.0, 3.0))
	left_vb.add_child(host_card)
	var h_hb := HBoxContainer.new()
	h_hb.add_theme_constant_override("separation", 5)
	host_card.add_child(h_hb)

	var h_sp := TextureRect.new()
	h_sp.custom_minimum_size = Vector2(26.0, 26.0)
	h_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not host_mon.is_empty():
		FusionSpriteBuilder.apply_creature_visual(h_sp, host_mon)
	h_hb.add_child(h_sp)

	var h_txt_vb := VBoxContainer.new()
	h_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_hb.add_child(h_txt_vb)
	var h_name := str(host_mon.get("display_name", str(recipe.get("host_species_id", "Kyurem")).capitalize())).to_upper()
	h_txt_vb.add_child(_lbl(h_name, 7, COL_GOLD_TITLE))
	var h_sub := ("LV.%d · %d/%d HP" % [int(host_mon.get("level", 70)), int(host_mon.get("hp", 0)), int(host_mon.get("max_hp", 1))]) if not host_mon.is_empty() else "NOT IN PARTY"
	h_txt_vb.add_child(_lbl(h_sub, 5, COL_SLATE))

	var slot2_hdr := ("SLOTS 2-3 · STORED DONORS" if _is_triple_separate else "SLOT 2 · STORED PARTNER") if _is_separate_mode else ("SLOTS 2-3 · DONOR FOSSILS" if _is_triple_mode else ("SELECT SPLICE ACTION" if _is_upgrade_choice_mode else ("SLOTS 2-3 · SELECT FUSION" if (_action_choices.size() > _donor_choices.size()) else "SLOT 2 · SELECT DONOR")))
	left_vb.add_child(_lbl(slot2_hdr, 5, COL_CYAN))
	_donor_buttons.clear()
	_donor_arrows.clear()

	if _is_separate_mode and not host_mon.is_empty():
		var partners_list: Array[Dictionary] = []
		if _is_triple_separate and host_mon.get("fused_partners_data") is Array:
			for rp in (host_mon["fused_partners_data"] as Array):
				if rp is Dictionary and not (rp as Dictionary).is_empty():
					partners_list.append(rp as Dictionary)
		elif host_mon.get("fused_partner_data") is Dictionary and not (host_mon["fused_partner_data"] as Dictionary).is_empty():
			partners_list.append(host_mon["fused_partner_data"] as Dictionary)
		for partner in partners_list:
			var p_card := PanelContainer.new()
			p_card.add_theme_stylebox_override("panel", _pad(_s_row_sel, 5.0, 3.0, 5.0, 3.0))
			left_vb.add_child(p_card)
			var p_hb := HBoxContainer.new()
			p_hb.add_theme_constant_override("separation", 5)
			p_card.add_child(p_hb)
			var p_sp := TextureRect.new()
			p_sp.custom_minimum_size = Vector2(22.0 if _is_triple_separate else 26.0, 22.0 if _is_triple_separate else 26.0)
			p_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			p_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			p_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			FusionSpriteBuilder.apply_creature_visual(p_sp, partner)
			p_hb.add_child(p_sp)
			var p_vb := VBoxContainer.new()
			p_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			p_hb.add_child(p_vb)
			p_vb.add_child(_lbl(str(partner.get("display_name", "Partner")).to_upper(), 6 if _is_triple_separate else 7, COL_GOLD_TITLE))
			p_vb.add_child(_lbl("LV.%d · READY TO RESTORE" % int(partner.get("level", 70)), 5, COL_POS))
	elif _is_triple_mode:
		if _triple_donor_indices.size() < 2:
			var empty_tp := PanelContainer.new()
			empty_tp.add_theme_stylebox_override("panel", _pad(_s_pill, 6.0, 6.0, 6.0, 6.0))
			left_vb.add_child(empty_tp)
			var tel := _lbl("Place all 3 Fossil Legendaries in your party to execute Tri-Core Fusion!", 5, COL_NEG)
			tel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_tp.add_child(tel)
		else:
			for ti in range(2):
				var td_idx := _triple_donor_indices[ti]
				var td_mon: Dictionary = GameState.party[td_idx] if (td_idx >= 0 and td_idx < GameState.party.size()) else {}
				var t_card := PanelContainer.new()
				t_card.add_theme_stylebox_override("panel", _pad(_s_row_sel, 5.0, 2.0, 5.0, 2.0))
				left_vb.add_child(t_card)
				var t_hb := HBoxContainer.new()
				t_hb.add_theme_constant_override("separation", 5)
				t_card.add_child(t_hb)
				var t_sp := TextureRect.new()
				t_sp.custom_minimum_size = Vector2(22.0, 22.0)
				t_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				t_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				if not td_mon.is_empty():
					FusionSpriteBuilder.apply_creature_visual(t_sp, td_mon)
				t_hb.add_child(t_sp)
				var t_vb := VBoxContainer.new()
				t_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				t_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				t_hb.add_child(t_vb)
				t_vb.add_child(_lbl("SLOT %d · %s" % [ti + 2, str(td_mon.get("display_name", "Donor")).to_upper()], 6, COL_GOLD_TITLE))
				t_vb.add_child(_lbl("LV.%d · LOCKED FOR TRIO" % int(td_mon.get("level", 70)), 5, COL_CYAN))
	elif _action_choices.is_empty():
		var empty_p := PanelContainer.new()
		empty_p.add_theme_stylebox_override("panel", _pad(_s_pill, 6.0, 6.0, 6.0, 6.0))
		left_vb.add_child(empty_p)
		var d_keys: Array = (recipe.get("donors", {}) as Dictionary).keys()
		var need_s := " or ".join(d_keys).to_upper()
		var el := _lbl("Place %s in your party to splice!" % need_s, 5, COL_NEG)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_p.add_child(el)
	else:
		var compact_rows := (_action_choices.size() >= 3)
		var btn_h := 26.0 if compact_rows else 32.0
		var icon_sz := 18.0 if compact_rows else 22.0
		for di in range(_action_choices.size()):
			var ac: Dictionary = _action_choices[di]
			var is_tr_opt := str(ac.get("kind", "")) in ["triple_direct", "triple_upgrade"]

			var rw := HBoxContainer.new()
			rw.add_theme_constant_override("separation", 2)
			left_vb.add_child(rw)

			var arr := TextureRect.new()
			arr.custom_minimum_size = Vector2(6.0, 7.0)
			arr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arr.texture = _get_pointer()
			arr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rw.add_child(arr)
			_donor_arrows.append(arr)

			var btn := Button.new()
			btn.name = str(ac.get("btn_name", "ActionBtn_%d" % di))
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(134.0, btn_h)
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			btn.add_theme_stylebox_override("normal", _pad(_s_row_norm, 5.0, 2.0, 5.0, 2.0))
			btn.add_theme_stylebox_override("hover", _pad(_s_row_hov, 5.0, 2.0, 5.0, 2.0))
			btn.add_theme_stylebox_override("focus", _pad(_s_row_sel, 5.0, 2.0, 5.0, 2.0))
			btn.add_theme_stylebox_override("pressed", _pad(_s_row_sel, 5.0, 2.0, 5.0, 2.0))
			rw.add_child(btn)

			var ihb := HBoxContainer.new()
			ihb.set_anchors_preset(Control.PRESET_FULL_RECT)
			ihb.offset_left = 4.0
			ihb.offset_right = -4.0
			ihb.offset_top = 1.0
			ihb.offset_bottom = -1.0
			ihb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ihb.add_theme_constant_override("separation", 4)
			btn.add_child(ihb)

			var dsp := TextureRect.new()
			dsp.custom_minimum_size = Vector2(icon_sz, icon_sz)
			dsp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dsp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			dsp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			dsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			dsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sp_mon: Dictionary = ac.get("sprite_mon", {}) as Dictionary
			if not sp_mon.is_empty():
				FusionSpriteBuilder.apply_creature_visual(dsp, sp_mon)
			ihb.add_child(dsp)

			var dvb := VBoxContainer.new()
			dvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dvb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dvb.add_theme_constant_override("separation", 0)
			dvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ihb.add_child(dvb)
			var d_name_lbl := _lbl(str(ac.get("label", "")), 5 if (compact_rows or is_tr_opt) else 6, COL_CYAN if is_tr_opt else COL_GOLD_TITLE)
			d_name_lbl.clip_text = true
			d_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dvb.add_child(d_name_lbl)
			var d_sub_lbl := _lbl(str(ac.get("sub", "")), 5, Color(str(ac.get("accent_hex", "#F4A236"))).lightened(0.22))
			d_sub_lbl.clip_text = true
			d_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dvb.add_child(d_sub_lbl)

			var cap_i := di
			btn.focus_entered.connect(func() -> void: _select_donor(cap_i))
			btn.mouse_entered.connect(func() -> void:
				btn.grab_focus()
				_select_donor(cap_i)
			)
			btn.pressed.connect(func() -> void:
				_select_donor(cap_i)
				_confirm_action()
			)
			_donor_buttons.append(btn)

	# RIGHT COLUMN — Resulting Fused Sprite Bezel + Move Swap + Live 6-Stat Bar Diffs
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 4)
	body_hb.add_child(right_vb)

	var hero_hb := HBoxContainer.new()
	hero_hb.add_theme_constant_override("separation", 6)
	right_vb.add_child(hero_hb)

	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(64.0, 64.0)
	bezel.add_theme_stylebox_override("panel", _pad(_s_bezel, 4.0, 4.0, 4.0, 4.0))
	hero_hb.add_child(bezel)

	_result_sprite = TextureRect.new()
	_result_sprite.name = "FusionResultPreviewSprite"
	_result_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_result_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_result_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_child(_result_sprite)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vb.add_theme_constant_override("separation", 2)
	hero_hb.add_child(info_vb)

	_result_name_lbl = _lbl("WHITE KYUREM", 7, COL_GOLD_TITLE)
	info_vb.add_child(_result_name_lbl)
	_result_types_lbl = _lbl("DRAGON / ICE", 5, COL_CYAN)
	info_vb.add_child(_result_types_lbl)
	_result_ability_lbl = _lbl("ABILITY: TURBOBLAZE", 5, COL_CREAM)
	info_vb.add_child(_result_ability_lbl)
	_result_swap_lbl = _lbl("MOVE: GLACIATE → ICE BURN", 5, COL_AMBER)
	_result_swap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(_result_swap_lbl)

	var stats_p := PanelContainer.new()
	stats_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_p.add_theme_stylebox_override("panel", _pad(_s_pill, 6.0, 4.0, 6.0, 4.0))
	right_vb.add_child(stats_p)

	var stats_vb := VBoxContainer.new()
	stats_vb.add_theme_constant_override("separation", 2)
	stats_p.add_child(stats_vb)

	_stat_rows.clear()
	for sm in STAT_META:
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 4)
		stats_vb.add_child(sr)

		var kl := _lbl(str(sm["label"]), 5, sm["col"] as Color)
		kl.custom_minimum_size = Vector2(19.0, 9.0)
		sr.add_child(kl)

		var bg := ColorRect.new()
		bg.custom_minimum_size = Vector2(92.0, 6.0)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bg.color = Color(0.08, 0.09, 0.12, 0.96)
		sr.add_child(bg)

		var bf := ColorRect.new()
		bf.anchor_top = 0.0; bf.anchor_bottom = 1.0; bf.anchor_left = 0.0; bf.anchor_right = 0.5
		bf.color = sm["col"] as Color
		bg.add_child(bf)

		var df := ColorRect.new()
		df.anchor_top = 0.0; df.anchor_bottom = 1.0; df.anchor_left = 0.5; df.anchor_right = 0.5
		df.color = COL_POS
		bg.add_child(df)

		var vl := _lbl("150", 5, COL_CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		vl.custom_minimum_size = Vector2(21.0, 9.0)
		sr.add_child(vl)

		var dl := _lbl("—", 5, COL_NEUT, HORIZONTAL_ALIGNMENT_RIGHT)
		dl.custom_minimum_size = Vector2(24.0, 9.0)
		sr.add_child(dl)

		_stat_rows.append({ "key": str(sm["key"]), "bf": bf, "df": df, "vl": vl, "dl": dl })

	# 3. Bottom Action Bar
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 5)
	main_vb.add_child(foot_hb)

	var st_p := PanelContainer.new()
	st_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_p.add_theme_stylebox_override("panel", _pad(_s_pill, 6.0, 2.0, 6.0, 2.0))
	foot_hb.add_child(st_p)
	_status_lbl = _lbl("Donor data, Shiny, IVs, EVs & HP% are safely preserved.", 5, COL_CREAM)
	st_p.add_child(_status_lbl)

	_confirm_btn = Button.new()
	_confirm_btn.name = "FusionConfirmBtn"
	_confirm_btn.text = ("[E] SEPARATE TRIO" if _is_triple_separate else "[E] SEPARATE") if _is_separate_mode else ("[E] FUSE TRIO" if _is_triple_mode else "[E] FUSE PAIR")
	_confirm_btn.custom_minimum_size = Vector2(78.0, 17.0)
	_confirm_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_font(_confirm_btn, 6, COL_GOLD_TITLE)
	_confirm_btn.add_theme_stylebox_override("normal", _pad(_s_row_sel, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("hover", _pad(_s_row_sel, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("focus", _pad(_s_row_sel, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("pressed", _pad(_s_row_hov, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("disabled", _pad(_s_row_norm, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.pressed.connect(_confirm_action)
	foot_hb.add_child(_confirm_btn)

	_close_btn = Button.new()
	_close_btn.text = "CLOSE [ESC]"
	_close_btn.custom_minimum_size = Vector2(64.0, 17.0)
	_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_font(_close_btn, 6, Color("#FFE2DC"))
	_close_btn.add_theme_stylebox_override("normal", _pad(_s_crimson, 6.0, 2.0, 6.0, 2.0))
	_close_btn.add_theme_stylebox_override("hover", _pad(_s_crimson_foc, 6.0, 2.0, 6.0, 2.0))
	_close_btn.add_theme_stylebox_override("focus", _pad(_s_crimson_foc, 6.0, 2.0, 6.0, 2.0))
	_close_btn.add_theme_stylebox_override("pressed", _pad(_s_crimson, 6.0, 2.0, 6.0, 2.0))
	_close_btn.pressed.connect(close_modal)
	foot_hb.add_child(_close_btn)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.92, 0.72, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	call_deferred("_grab_initial_focus")


func _grab_initial_focus() -> void:
	if _selected_donor_idx >= 0 and _selected_donor_idx < _donor_buttons.size() and is_instance_valid(_donor_buttons[_selected_donor_idx]):
		_donor_buttons[_selected_donor_idx].grab_focus()
	elif is_instance_valid(_confirm_btn) and not _confirm_btn.disabled:
		_confirm_btn.grab_focus()


func _get_host_mon() -> Dictionary:
	if GameState == null or _host_idx < 0 or _host_idx >= GameState.party.size():
		return {}
	return GameState.party[_host_idx] as Dictionary


func select_donor_index(idx: int) -> void:
	_select_donor(idx)
	if _selected_donor_idx >= 0 and _selected_donor_idx < _donor_buttons.size() and is_instance_valid(_donor_buttons[_selected_donor_idx]):
		_donor_buttons[_selected_donor_idx].grab_focus()


func _select_donor(idx: int) -> void:
	if _action_choices.is_empty():
		return
	_selected_donor_idx = clampi(idx, 0, _action_choices.size() - 1)
	_refresh_preview()


func get_action_choices() -> Array[Dictionary]:
	return _action_choices.duplicate(true)


func _preview_revert_host(host_mon: Dictionary, is_triple_sep: bool) -> void:
	var is_sh := bool(host_mon.get("is_shiny", false))
	var base_sp := str(host_mon.get("species_id", "kyurem"))
	if is_triple_sep and host_mon.get("original_host_snapshot") is Dictionary:
		base_sp = str((host_mon["original_host_snapshot"] as Dictionary).get("species_id", base_sp))
	var sim_base := host_mon.duplicate(true)
	sim_base["species_id"] = base_sp
	LegendaryFormManager.apply_form_to_member_dict(sim_base, "", GameState, true, false)
	FusionSpriteBuilder.apply_creature_visual(_result_sprite, {
		"species_id": base_sp,
		"current_form_id": "",
		"is_shiny": is_sh,
	})
	_result_name_lbl.text = "%s (REVERT)" % str(sim_base.get("display_name", base_sp)).to_upper()
	_result_types_lbl.text = " / ".join(sim_base.get("types", ["Dragon"])).to_upper()
	_result_ability_lbl.text = "ABILITY: %s" % str(sim_base.get("ability", "pressure")).replace("_", " ").to_upper()
	_result_swap_lbl.text = "Restores Both Donors to Party / AmberBox" if is_triple_sep else "Restores Donor to Party / AmberBox"
	_update_stat_bars(host_mon, sim_base, host_mon.get("base_stats", {}) as Dictionary, sim_base.get("base_stats", {}) as Dictionary)


func _preview_triple_form(host_mon: Dictionary, d1_m: Dictionary, d2_m: Dictionary, res_fid: String) -> void:
	var prev := LegendaryFormManager.preview_triple_fusion_result(host_mon, d1_m, d2_m, res_fid, GameState)
	FusionSpriteBuilder.apply_creature_visual(_result_sprite, {
		"species_id": res_fid,
		"current_form_id": res_fid,
		"is_shiny": bool(prev.get("is_shiny", false)),
	})
	_result_name_lbl.text = str(prev.get("display_name", res_fid)).to_upper()
	_result_types_lbl.text = " / ".join(prev.get("types", ["Dragon", "Ice"])).to_upper()
	_result_ability_lbl.text = "ABILITY: %s" % str(prev.get("ability_id", "tao_equilibrium")).replace("_", " ").to_upper()
	var sw: Dictionary = prev.get("move_swaps", {}) as Dictionary
	if not sw.is_empty():
		var to_v := str(sw.values()[0]).replace("_", " ").to_upper()
		_result_swap_lbl.text = "UNLOCKS: %s" % to_v
	else:
		_result_swap_lbl.text = "3-SLOT TRI-CORE RESONANCE"
	var tgt_s: Dictionary = prev.get("stats", {}) as Dictionary
	var tgt_stats_dict := {
		"max_hp": int(tgt_s.get("hp", 100)), "atk": int(tgt_s.get("atk", 50)),
		"def": int(tgt_s.get("def", 50)), "sp_atk": int(tgt_s.get("sp_atk", 50)),
		"sp_def": int(tgt_s.get("sp_def", 50)), "spd": int(tgt_s.get("spd", 50)),
	}
	_update_stat_bars(host_mon, tgt_stats_dict, host_mon.get("base_stats", {}) as Dictionary, prev.get("base_stats", {}) as Dictionary)


func _refresh_preview() -> void:
	var host_mon := _get_host_mon()
	var is_sh := bool(host_mon.get("is_shiny", false))
	var can_confirm := false
	if is_instance_valid(_result_sprite):
		_result_sprite.modulate = Color.WHITE
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "Donor data, Shiny, IVs, EVs & HP% are safely preserved."

	for i in range(_donor_buttons.size()):
		var is_sel := (i == _selected_donor_idx)
		_donor_arrows[i].modulate.a = 1.0 if is_sel else 0.0
		_donor_buttons[i].add_theme_stylebox_override("normal", _pad(_s_row_sel if is_sel else _s_row_norm, 5.0, 2.0, 5.0, 2.0))

	if _is_separate_mode and not host_mon.is_empty():
		can_confirm = true
		_preview_revert_host(host_mon, _is_triple_separate)
		if is_instance_valid(_confirm_btn):
			_confirm_btn.text = "[E] SEPARATE TRIO" if _is_triple_separate else "[E] SEPARATE"
	elif _is_triple_mode and not host_mon.is_empty() and _triple_donor_indices.size() == 2:
		var d1_m: Dictionary = GameState.party[_triple_donor_indices[0]]
		var d2_m: Dictionary = GameState.party[_triple_donor_indices[1]]
		var rec := LegendaryFormManager.get_fusion_recipe(_key_item_id)
		var res_fid := str(rec.get("triple_result_form_id", rec.get("result_form_id", "fossil_tricore_sovereign")))
		var tri_unlocked := (GameState == null) or GameState.is_triple_fusion_unlocked(res_fid)
		can_confirm = tri_unlocked
		_preview_triple_form(host_mon, d1_m, d2_m, res_fid)
		_result_sprite.modulate = Color.WHITE if tri_unlocked else Color(0.28, 0.26, 0.24, 0.72)
		if not tri_unlocked and is_instance_valid(_status_lbl):
			_status_lbl.text = GameState.get_triple_boss_unlock_hint(res_fid)
		if is_instance_valid(_confirm_btn):
			_confirm_btn.text = "[E] FUSE TRIO" if tri_unlocked else "SEAL LOCKED"
	elif not host_mon.is_empty() and not _action_choices.is_empty():
		var ac: Dictionary = _action_choices[clampi(_selected_donor_idx, 0, _action_choices.size() - 1)]
		var kind := str(ac.get("kind", "pair_fuse"))
		if kind == "triple_direct":
			var i1 := int(ac.get("donor1_idx", -1))
			var i2 := int(ac.get("donor2_idx", -1))
			if GameState != null and i1 >= 0 and i1 < GameState.party.size() and i2 >= 0 and i2 < GameState.party.size():
				var res_fid_d := str(ac.get("result_form_id", "kyurem_original"))
				var tri_unlocked_d := GameState.is_triple_fusion_unlocked(res_fid_d)
				can_confirm = tri_unlocked_d
				_preview_triple_form(host_mon, GameState.party[i1], GameState.party[i2], res_fid_d)
				_result_sprite.modulate = Color.WHITE if tri_unlocked_d else Color(0.28, 0.26, 0.24, 0.72)
				if not tri_unlocked_d and is_instance_valid(_status_lbl):
					_status_lbl.text = GameState.get_triple_boss_unlock_hint(res_fid_d)
				if is_instance_valid(_confirm_btn):
					_confirm_btn.text = "[E] TRIPLE FUSE" if tri_unlocked_d else "SEAL LOCKED"
		elif kind == "triple_upgrade":
			var i3 := int(ac.get("third_donor_idx", -1))
			if GameState != null and i3 >= 0 and i3 < GameState.party.size():
				var res_fid_u := str(ac.get("result_form_id", "kyurem_original"))
				var tri_unlocked_u := GameState.is_triple_fusion_unlocked(res_fid_u)
				can_confirm = tri_unlocked_u
				var stored_p: Dictionary = (host_mon.get("fused_partner_data", {}) as Dictionary) if (host_mon.get("fused_partner_data") is Dictionary) else {}
				_preview_triple_form(host_mon, stored_p, GameState.party[i3], res_fid_u)
				_result_sprite.modulate = Color.WHITE if tri_unlocked_u else Color(0.28, 0.26, 0.24, 0.72)
				if not tri_unlocked_u and is_instance_valid(_status_lbl):
					_status_lbl.text = GameState.get_triple_boss_unlock_hint(res_fid_u)
				if is_instance_valid(_confirm_btn):
					_confirm_btn.text = "[E] TRIPLE FUSE" if tri_unlocked_u else "SEAL LOCKED"
		elif kind == "separate_pair":
			can_confirm = true
			_preview_revert_host(host_mon, false)
			if is_instance_valid(_confirm_btn):
				_confirm_btn.text = "[E] SEPARATE"
		else:
			var d_pidx := int(ac.get("party_index", -1))
			if GameState == null or d_pidx < 0 or d_pidx >= GameState.party.size():
				return
			can_confirm = true
			var d_mon: Dictionary = GameState.party[d_pidx]
			var res_fid := str(ac["result_form_id"])
			var prev := LegendaryFormManager.preview_fusion_result(host_mon, d_mon, res_fid, GameState)
			FusionSpriteBuilder.apply_creature_visual(_result_sprite, {
				"species_id": res_fid,
				"current_form_id": res_fid,
				"is_shiny": is_sh,
			})
			_result_name_lbl.text = str(prev.get("display_name", res_fid)).to_upper()
			_result_types_lbl.text = " / ".join(prev.get("types", ["Dragon"])).to_upper()
			_result_ability_lbl.text = "ABILITY: %s" % str(prev.get("ability_id", "")).replace("_", " ").to_upper()
			var sw: Dictionary = prev.get("move_swaps", {}) as Dictionary
			if not sw.is_empty():
				var from_k := str(sw.keys()[0]).replace("_", " ").to_upper()
				var to_v := str(sw[sw.keys()[0]]).replace("_", " ").to_upper()
				_result_swap_lbl.text = "MOVE: %s → %s" % [from_k, to_v]
			else:
				_result_swap_lbl.text = "SIGNATURE RESONANCE READY"
			var tgt_s: Dictionary = prev.get("stats", {}) as Dictionary
			var tgt_stats_dict := {
				"max_hp": int(tgt_s.get("hp", 100)), "atk": int(tgt_s.get("atk", 50)),
				"def": int(tgt_s.get("def", 50)), "sp_atk": int(tgt_s.get("sp_atk", 50)),
				"sp_def": int(tgt_s.get("sp_def", 50)), "spd": int(tgt_s.get("spd", 50)),
			}
			_update_stat_bars(host_mon, tgt_stats_dict, host_mon.get("base_stats", {}) as Dictionary, prev.get("base_stats", {}) as Dictionary)
			if is_instance_valid(_confirm_btn):
				_confirm_btn.text = "[E] FUSE PAIR"
	else:
		# No host/donor in party yet — render authentic target form preview & real base stats instead of empty box / dummy 150s!
		var rec_fb := LegendaryFormManager.get_fusion_recipe(_key_item_id)
		var fb_fid := str(rec_fb.get("result_form_id", rec_fb.get("triple_result_form_id", "")))
		if fb_fid.is_empty():
			var dmap: Variant = rec_fb.get("donor_results", {})
			if dmap is Dictionary and not (dmap as Dictionary).is_empty():
				fb_fid = str((dmap as Dictionary).values()[0])
		if fb_fid.is_empty():
			fb_fid = "kyurem_white"
		var fdata := LegendaryFormManager.get_form_data(fb_fid)
		var fb_tex := BW2SpriteAtlas.get_species_texture(fb_fid)
		if fb_tex == null and not str(rec_fb.get("host_species_id", "")).is_empty():
			fb_tex = BW2SpriteAtlas.get_species_texture(str(rec_fb.get("host_species_id", "kyurem")))
		_result_sprite.texture = fb_tex
		_result_sprite.material = null
		_result_sprite.modulate = Color(0.62, 0.66, 0.76, 0.92)
		if not fdata.is_empty():
			_result_name_lbl.text = str(fdata.get("display_name", fb_fid)).to_upper()
			_result_types_lbl.text = " / ".join(fdata.get("types", ["Dragon", "Ice"])).to_upper()
			var f_ab := str(fdata.get("ability_id", fdata.get("ability", "turboblaze"))).replace("_", " ").to_upper()
			_result_ability_lbl.text = "ABILITY: %s" % f_ab
			var fb_bs: Dictionary = fdata.get("base_stats", {}) as Dictionary
			if not fb_bs.is_empty():
				var bs_as_stats := {
					"max_hp": int(fb_bs.get("hp", 125)), "atk": int(fb_bs.get("atk", 120)),
					"def": int(fb_bs.get("def", 90)), "sp_atk": int(fb_bs.get("sp_atk", 170)),
					"sp_def": int(fb_bs.get("sp_def", 100)), "spd": int(fb_bs.get("spd", 95)),
				}
				_update_stat_bars(bs_as_stats, bs_as_stats, fb_bs, fb_bs)

	if is_instance_valid(_confirm_btn):
		_confirm_btn.disabled = not can_confirm


func _update_stat_bars(cur_mon: Dictionary, tgt_mon: Dictionary, cur_bs: Dictionary, tgt_bs: Dictionary) -> void:
	for sr in _stat_rows:
		var k := str(sr["key"])
		var stat_k := "max_hp" if k == "hp" else k
		var cv := int(cur_mon.get(stat_k, 50))
		var tv := int(tgt_mon.get(stat_k, 50))
		var diff := tv - cv
		var cr := clampf(float(int(cur_bs.get(k, 80))) / 185.0, 0.04, 1.0)
		var tr := clampf(float(int(tgt_bs.get(k, 80))) / 185.0, 0.04, 1.0)
		var bf := sr["bf"] as ColorRect
		var df := sr["df"] as ColorRect
		if tr >= cr:
			bf.anchor_left = 0.0; bf.anchor_right = cr
			df.anchor_left = cr; df.anchor_right = tr
			df.color = COL_POS; df.visible = (tr > cr + 0.001)
		else:
			bf.anchor_left = 0.0; bf.anchor_right = tr
			df.anchor_left = tr; df.anchor_right = cr
			df.color = COL_NEG; df.visible = true
		(sr["vl"] as Label).text = str(tv)
		var dl := sr["dl"] as Label
		if diff > 0:
			dl.text = "+%d" % diff
			dl.add_theme_color_override("font_color", COL_POS)
		elif diff < 0:
			dl.text = "%d" % diff
			dl.add_theme_color_override("font_color", COL_NEG)
		else:
			dl.text = "—"
			dl.add_theme_color_override("font_color", COL_NEUT)


func _confirm_action() -> void:
	if _host_idx < 0:
		return
	if _is_separate_mode:
		var sres := LegendaryFormManager.separate_legendary_trio(_host_idx, _auto_save, GameState) if _is_triple_separate else LegendaryFormManager.separate_legendary_fusion(_host_idx, _auto_save, GameState)
		if bool(sres.get("ok", false)):
			_play_flash(Color("#88E8FF"))
			separation_completed.emit(sres)
			close_modal()
	elif _is_triple_mode and _triple_donor_indices.size() == 2:
		var tres := LegendaryFormManager.fuse_legendary_trio(_host_idx, _triple_donor_indices[0], _triple_donor_indices[1], _key_item_id, _auto_save, GameState)
		if bool(tres.get("ok", false)):
			_play_flash(Color("#FFE478"))
			fusion_completed.emit(tres)
			close_modal()
	elif not _action_choices.is_empty():
		var ac: Dictionary = _action_choices[clampi(_selected_donor_idx, 0, _action_choices.size() - 1)]
		var kind := str(ac.get("kind", "pair_fuse"))
		if kind == "triple_direct":
			var td_res := LegendaryFormManager.fuse_legendary_trio(_host_idx, int(ac["donor1_idx"]), int(ac["donor2_idx"]), _key_item_id, _auto_save, GameState)
			if bool(td_res.get("ok", false)):
				fusion_completed.emit(td_res)
				_play_flash_and_close(Color("#88F4FF"))
		elif kind == "triple_upgrade":
			var up_res := LegendaryFormManager.upgrade_pair_fusion_to_trio(_host_idx, int(ac["third_donor_idx"]), _key_item_id, _auto_save, GameState)
			if bool(up_res.get("ok", false)):
				fusion_completed.emit(up_res)
				_play_flash_and_close(Color("#88F4FF"))
		elif kind == "separate_pair":
			var sp_res := LegendaryFormManager.separate_legendary_fusion(_host_idx, _auto_save, GameState)
			if bool(sp_res.get("ok", false)):
				separation_completed.emit(sp_res)
				_play_flash_and_close(Color("#88E8FF"))
		else:
			var fres := LegendaryFormManager.fuse_legendary_pair(_host_idx, int(ac["party_index"]), _key_item_id, _auto_save, GameState)
			if bool(fres.get("ok", false)):
				fusion_completed.emit(fres)
				_play_flash_and_close(Color("#FFE478"))


func _play_flash_and_close(col: Color) -> void:
	_play_flash(col)
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		close_modal()
		return
	var tw := create_tween()
	tw.tween_interval(0.24)
	tw.tween_callback(close_modal)


func _play_flash(col: Color) -> void:
	if AudioManager != null:
		AudioManager.play_sfx("sfx_relic_pedestal", 0.08, -1.0)
		AudioManager.play_sfx("shiny_chime", 0.04, -2.0)
	if is_instance_valid(_flash_rect):
		_flash_rect.color = Color(col.r, col.g, col.b, 0.72)
		var tw := create_tween()
		tw.tween_property(_flash_rect, "color:a", 0.0, 0.28)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_modal()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if (kc == KEY_W or kc == KEY_UP) and not _donor_buttons.is_empty():
			get_viewport().set_input_as_handled()
			select_donor_index(posmod(_selected_donor_idx - 1, _donor_buttons.size()))
		elif (kc == KEY_S or kc == KEY_DOWN) and not _donor_buttons.is_empty():
			get_viewport().set_input_as_handled()
			select_donor_index(posmod(_selected_donor_idx + 1, _donor_buttons.size()))
		elif kc == KEY_E or kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_confirm_action()


func close_modal() -> void:
	closed.emit()
	if _close_cb.is_valid():
		_close_cb.call()
	queue_free()

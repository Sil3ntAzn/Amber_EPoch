class_name PaleodexNewEntryUI
extends CanvasLayer

## Thematic Kindle Isles Expedition Archive Paleodex Registration Modal (res://ui/paleodex_new_entry_ui.gd).
## Triggered on first-time capture of a species:
##  Stage 1 ("entry"): Weathered carved basalt-stone Expedition Archive device with embedded
##      glowing raw-amber corner crystals, etched ammonite/fern fossil motifs, top recessed
##      bronze/stone header plaque, left warm amber holographic scanner viewport with targeting
##      brackets + glowing circular pedestal + rounded Orb routing pill, right Specimen Log Card
##      with fern-icon classification, Type pills, HT/WT, ERA/HABITAT metadata, weathered
##      parchment field-note card with bronze rivets & PALEODEX CERTIFIED circular ink stamp,
##      and a prominent beveled amber-gold ► CONTINUE [E / ENTER] button straddling the bottom border.
##  Stage 2 ("nickname_ask"): Matching basalt & amber "[Give Nickname? YES / NO]" prompt.
##  Stage 3 ("nickname_edit"): Inline 14-char LineEdit applying nickname immediately to Party/AmberBox.

signal flow_completed(nickname_applied: String)
signal entry_acknowledged

@export var pixel_font: Font

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

var _species_id: String = ""
var _caught_mon: Dictionary = {}
var _destination: String = "party"
var _is_new_species: bool = true
var _is_new_shiny: bool = false
var _stage: String = "entry" # "entry" | "nickname_ask" | "nickname_edit" | "done"
var _applied_nickname: String = ""
var _anim_t: float = 0.0

var _entry_panel: Control = null
var _nickname_ask_panel: PanelContainer = null
var _nickname_edit_panel: PanelContainer = null
var _nickname_input: LineEdit = null
var _yes_btn: Button = null
var _no_btn: Button = null
var _continue_btn: Button = null
var _route_badge_lbl: Label = null
var _sprite_rect: TextureRect = null
var _shiny_vfx: ShinySparkleVFX = null
var _scanner_viewport: _SpecimenScannerViewport = null
var _frame_canvas: _ExpeditionArchiveFrame = null
var _sprite_base_y: float = 16.0


func configure(
	caught_mon: Dictionary,
	destination: String = "party",
	is_new_species: bool = true,
	p_font: Font = null,
	is_new_shiny: bool = false
) -> void:
	_caught_mon = caught_mon
	_species_id = str(caught_mon.get("species_id", "kindlony")).strip_edges().to_lower()
	_destination = destination
	_is_new_species = is_new_species
	_is_new_shiny = is_new_shiny or (bool(caught_mon.get("is_shiny", caught_mon.get("shiny", false))) and is_new_species)
	if p_font != null:
		pixel_font = p_font


func _ready() -> void:
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	if _is_new_species or _is_new_shiny:
		_show_stage("entry")
		if AudioManager != null:
			if bool(_caught_mon.get("is_shiny", _caught_mon.get("shiny", false))):
				AudioManager.play_sfx("shiny_chime", 0.0, -1.5)
			AudioManager.play_jingle("key_item")
			AudioManager.play_cry(_species_id, 1.0)
	else:
		_show_stage("nickname_ask")


func _active_font() -> Font:
	if pixel_font != null:
		return pixel_font
	return BattleHUD.get_display_font()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "PaleodexNewEntryRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.045, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var sp_meta := _resolve_species_dex_meta(_species_id, _caught_mon)
	var star_icon := _make_gold_star_icon()
	var play_icon := _make_play_triangle_icon()
	var orb_icon := _make_mini_capture_orb_icon()
	var fern_icon := _make_mini_fern_icon()

	# ==========================================================================
	# Stage 1: Kindle Isles Expedition Archive Registration Modal
	# ==========================================================================
	var entry_stage := Control.new()
	entry_stage.name = "PaleodexNewEntryCard"
	entry_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	entry_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(entry_stage)
	_entry_panel = entry_stage

	# Main carved basalt-stone Expedition Archive chassis (x: 16..368, y: 26..210)
	var frame_rect := Rect2(16.0, 26.0, 352.0, 184.0)
	_frame_canvas = _ExpeditionArchiveFrame.new()
	_frame_canvas.name = "ExpeditionArchiveBasaltFrame"
	_frame_canvas.frame_rect = frame_rect
	_frame_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entry_stage.add_child(_frame_canvas)

	# Top recessed bronze/stone header plaque straddling the upper basalt edge
	var hdr_plaque := PanelContainer.new()
	hdr_plaque.name = "ArchiveHeaderPlaque"
	hdr_plaque.position = Vector2(54.0, 14.0)
	hdr_plaque.size = Vector2(276.0, 27.0)
	hdr_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_plaque.add_theme_stylebox_override("panel", _make_bronze_plaque_sb())
	entry_stage.add_child(hdr_plaque)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_vb.add_theme_constant_override("separation", 1)
	hdr_plaque.add_child(hdr_vb)

	var hdr_title_row := HBoxContainer.new()
	hdr_title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_title_row.add_theme_constant_override("separation", 5)
	hdr_vb.add_child(hdr_title_row)

	var star_l := TextureRect.new()
	star_l.texture = star_icon
	star_l.custom_minimum_size = Vector2(7.0, 7.0)
	star_l.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	star_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_title_row.add_child(star_l)

	var is_caught_shiny: bool = bool(_caught_mon.get("is_shiny", _caught_mon.get("shiny", false)))

	var hdr_lbl := Label.new()
	hdr_lbl.name = "ArchiveHeaderTitle"
	if is_caught_shiny:
		hdr_lbl.text = "✦ NEW SHINY PALEODEX ENTRY ✦" if _is_new_species else "✦ SHINY VARIANT REGISTERED ✦"
		_style_lbl(hdr_lbl, 7, Color("#76F4FF"))
	else:
		hdr_lbl.text = "NEW PALEODEX ENTRY REGISTERED"
		_style_lbl(hdr_lbl, 7, Color("#FFE68A"))
	hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_title_row.add_child(hdr_lbl)

	var star_r := TextureRect.new()
	star_r.texture = star_icon
	star_r.custom_minimum_size = Vector2(7.0, 7.0)
	star_r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	star_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_title_row.add_child(star_r)

	var sub_lbl := Label.new()
	sub_lbl.name = "ArchiveHeaderSubtitle"
	sub_lbl.text = "★ RARE SHINY SPECIMEN  •  EXPEDITION ARCHIVE ★" if is_caught_shiny else "KINDLE ISLES PALEODEX  •  EXPEDITION ARCHIVE"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(sub_lbl, 5, Color("#FFE68A") if is_caught_shiny else Color("#D6BA82"))
	hdr_vb.add_child(sub_lbl)

	# --------------------------------------------------------------------------
	# Left Specimen Scanner Viewport (x: 27..143, y: 47..193 -> 116x146)
	# --------------------------------------------------------------------------
	_scanner_viewport = _SpecimenScannerViewport.new()
	_scanner_viewport.name = "SpecimenScannerViewport"
	_scanner_viewport.is_shiny = is_caught_shiny
	_scanner_viewport.position = Vector2(27.0, 47.0)
	_scanner_viewport.size = Vector2(116.0, 146.0)
	_scanner_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scanner_viewport.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entry_stage.add_child(_scanner_viewport)

	_sprite_rect = TextureRect.new()
	_sprite_rect.name = "SpecimenPixelSprite"
	_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_rect.position = Vector2(17.0, _sprite_base_y)
	_sprite_rect.size = Vector2(82.0, 82.0)
	var visual_mon: Dictionary = _caught_mon.duplicate(true)
	visual_mon["species_id"] = _species_id
	visual_mon["is_shiny"] = is_caught_shiny
	FusionSpriteBuilder.apply_creature_visual(_sprite_rect, visual_mon)
	if _sprite_rect.texture == null:
		_sprite_rect.texture = BW2SpriteAtlas.get_species_texture(_species_id)
		if is_caught_shiny:
			ShinyVisuals.apply_to_canvas_item(_sprite_rect, _species_id, true)
	_sprite_rect.modulate = Color.WHITE
	_scanner_viewport.add_child(_sprite_rect)
	SpriteIdleAnimator.apply_to_canvas_item(_sprite_rect, visual_mon)

	if is_caught_shiny:
		_shiny_vfx = ShinySparkleVFX.new()
		_shiny_vfx.name = "RegistrationShinySparkleVFX"
		_shiny_vfx.z_index = 4
		_shiny_vfx.scale = Vector2(0.74, 0.74)
		_shiny_vfx.position = Vector2(58.0, _sprite_base_y + 41.0)
		_scanner_viewport.add_child(_shiny_vfx)
		if _shiny_vfx.has_method("set_ring_emission"):
			_shiny_vfx.set_ring_emission(32.0, 46.0)
		else:
			_shiny_vfx.set_emission_extents(Vector2(38.0, 34.0))
		_shiny_vfx.set_ambient_active(true)
		_shiny_vfx.play_entry_burst()

	# Rounded Routing Status Pill anchored cleanly at bottom of Left Scanner Viewport
	var route_pill := PanelContainer.new()
	route_pill.name = "ScannerRoutingStatusPill"
	route_pill.position = Vector2(5.0, 123.0)
	route_pill.size = Vector2(106.0, 18.0)
	route_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var route_is_party := (_destination == "party")
	var route_border := Color(0.40, 0.84, 0.62, 0.78) if route_is_party else Color(0.42, 0.78, 0.96, 0.78)
	route_pill.add_theme_stylebox_override("panel", _make_rounded_pill_sb(Color(0.09, 0.08, 0.07, 0.92), route_border, 8, 5, 2))
	_scanner_viewport.add_child(route_pill)

	var route_hb := HBoxContainer.new()
	route_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	route_hb.add_theme_constant_override("separation", 4)
	route_pill.add_child(route_hb)

	var orb_rect := TextureRect.new()
	orb_rect.texture = orb_icon
	orb_rect.custom_minimum_size = Vector2(9.0, 9.0)
	orb_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	orb_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	route_hb.add_child(orb_rect)

	_route_badge_lbl = Label.new()
	_route_badge_lbl.name = "RoutingStatusLabel"
	_route_badge_lbl.text = "Added to active Party!" if route_is_party else "Sent to AmberBox!"
	_style_lbl(_route_badge_lbl, 5, Color("#72F2B8") if route_is_party else Color("#78D8FF"))
	route_hb.add_child(_route_badge_lbl)

	# --------------------------------------------------------------------------
	# Right Specimen Log Card (x: 151..357, y: 47..193 -> 206x146)
	# --------------------------------------------------------------------------
	var log_col := VBoxContainer.new()
	log_col.name = "SpecimenLogColumn"
	log_col.position = Vector2(151.0, 47.0)
	log_col.size = Vector2(206.0, 146.0)
	log_col.add_theme_constant_override("separation", 3)
	entry_stage.add_child(log_col)

	# Header Row: NO. XXX (amber) + bold species name
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	log_col.add_child(title_row)

	var dex_lbl := Label.new()
	dex_lbl.name = "DexNumberLabel"
	dex_lbl.text = "NO. %03d" % int(sp_meta["dex_num"])
	_style_lbl(dex_lbl, 7, Color("#F5B84B"))
	title_row.add_child(dex_lbl)

	var name_lbl := Label.new()
	name_lbl.name = "SpeciesNameLabel"
	name_lbl.text = str(sp_meta["display_name"]).to_upper()
	_style_lbl(name_lbl, 9, Color("#FAF4E6"))
	title_row.add_child(name_lbl)

	if is_caught_shiny:
		var shiny_pill := PanelContainer.new()
		shiny_pill.name = "ShinyRegisteredPill"
		shiny_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		shiny_pill.add_theme_stylebox_override("panel", _make_rounded_pill_sb(Color("#1A2630"), Color("#74EEFF"), 3, 4, 1))
		var sh_hb := HBoxContainer.new()
		sh_hb.add_theme_constant_override("separation", 2)
		shiny_pill.add_child(sh_hb)
		var sh_star := TextureRect.new()
		sh_star.texture = star_icon
		sh_star.custom_minimum_size = Vector2(7.0, 7.0)
		sh_star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		sh_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh_hb.add_child(sh_star)
		var sh_txt := Label.new()
		sh_txt.name = "ShinyRegisteredBadgeLabel"
		sh_txt.text = "SHINY"
		_style_lbl(sh_txt, 5, Color("#FFE87A"))
		sh_hb.add_child(sh_txt)
		title_row.add_child(shiny_pill)

	# Classification Row: small fern icon + species classification
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 4)
	log_col.add_child(cat_row)

	var fern_rect := TextureRect.new()
	fern_rect.texture = fern_icon
	fern_rect.custom_minimum_size = Vector2(8.0, 8.0)
	fern_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	fern_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cat_row.add_child(fern_rect)

	var cat_lbl := Label.new()
	cat_lbl.name = "ClassificationLabel"
	cat_lbl.text = str(sp_meta["category"])
	_style_lbl(cat_lbl, 6, Color("#C7D8B0"))
	cat_row.add_child(cat_lbl)

	# Colored Type Pills + HT / WT metrics row
	var type_metrics_row := HBoxContainer.new()
	type_metrics_row.add_theme_constant_override("separation", 5)
	log_col.add_child(type_metrics_row)

	var types_row := HBoxContainer.new()
	types_row.add_theme_constant_override("separation", 3)
	type_metrics_row.add_child(types_row)
	for t_raw in (sp_meta["types"] as Array):
		var t_str := str(t_raw)
		var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, Color(0.75, 0.78, 0.84)) as Color
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", _make_rounded_pill_sb(t_col.darkened(0.64), t_col, 3, 4, 1))
		var tl := Label.new()
		tl.text = t_str.to_upper()
		_style_lbl(tl, 5, t_col.lightened(0.32))
		tp.add_child(tl)
		types_row.add_child(tp)

	var hw_lbl := Label.new()
	hw_lbl.name = "HeightWeightLabel"
	hw_lbl.text = "HT %s  •  WT %s" % [str(sp_meta["height"]), str(sp_meta["weight"])]
	hw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hw_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_lbl(hw_lbl, 5, Color("#DED3BE"))
	type_metrics_row.add_child(hw_lbl)

	# ERA • HABITAT metadata line
	var meta_lbl := Label.new()
	meta_lbl.name = "EraHabitatLabel"
	meta_lbl.text = "ERA: %s  •  HABITAT: %s" % [str(sp_meta["era"]).to_upper(), str(sp_meta["habitat"]).to_upper()]
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(meta_lbl, 5, Color("#D8B878"))
	log_col.add_child(meta_lbl)

	# Subtle bronze divider above parchment field-note card
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.76, 0.58, 0.28, 0.42)
	log_col.add_child(sep)

	# Weathered Parchment Field-Note Card with corner rivets + faint PALEODEX CERTIFIED circular stamp
	var parchment_card := _ParchmentFieldNoteCard.new()
	parchment_card.name = "ParchmentFieldNoteCard"
	parchment_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parchment_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parchment_card.custom_minimum_size = Vector2(204.0, 72.0)
	parchment_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	log_col.add_child(parchment_card)

	var note_margin := MarginContainer.new()
	note_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	note_margin.add_theme_constant_override("margin_left", 9)
	note_margin.add_theme_constant_override("margin_right", 9)
	note_margin.add_theme_constant_override("margin_top", 8)
	note_margin.add_theme_constant_override("margin_bottom", 8)
	parchment_card.add_child(note_margin)

	var lore_lbl := Label.new()
	lore_lbl.name = "ParchmentLoreLabel"
	lore_lbl.text = str(sp_meta["lore"])
	lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_lbl.size_flags_vertical = Control.SIZE_FILL
	lore_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	lore_lbl.add_theme_font_override("font", _active_font())
	lore_lbl.add_theme_font_size_override("font_size", 6)
	lore_lbl.add_theme_color_override("font_color", Color("#2B1F14"))
	lore_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.0))
	lore_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	lore_lbl.add_theme_constant_override("outline_size", 0)
	lore_lbl.add_theme_constant_override("shadow_offset_x", 0)
	lore_lbl.add_theme_constant_override("shadow_offset_y", 0)
	lore_lbl.add_theme_constant_override("line_spacing", 3)
	note_margin.add_child(lore_lbl)

	# Prominent Beveled Amber-Gold Footer Button straddling the bottom basalt border
	_continue_btn = _make_amber_bevel_continue_btn("CONTINUE [E / ENTER]", play_icon)
	_continue_btn.name = "ContinueArchiveButton"
	_continue_btn.position = Vector2(124.0, 199.0)
	_continue_btn.size = Vector2(136.0, 23.0)
	_continue_btn.pressed.connect(advance_from_entry)
	entry_stage.add_child(_continue_btn)

	# ==========================================================================
	# Stage 2 & Stage 3: Matching Basalt & Hammered-Amber Nickname Modals
	# ==========================================================================
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_nickname_ask_panel = PanelContainer.new()
	_nickname_ask_panel.name = "NicknameAskPanel"
	_nickname_ask_panel.visible = false
	_nickname_ask_panel.custom_minimum_size = Vector2(268.0, 0.0)
	_nickname_ask_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(10, 9, false))
	center.add_child(_nickname_ask_panel)

	var avb := VBoxContainer.new()
	avb.add_theme_constant_override("separation", 6)
	_nickname_ask_panel.add_child(avb)

	var ask_title := Label.new()
	var sh_prefix := "✦ SHINY " if is_caught_shiny else ""
	ask_title.text = "GIVE A NICKNAME TO %s%s?" % [sh_prefix, str(sp_meta["display_name"]).to_upper()]
	ask_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(ask_title, 7, Color("#76F4FF") if is_caught_shiny else Color("#FFE68A"))
	avb.add_child(ask_title)

	var ask_sub := Label.new()
	ask_sub.text = (
		"Added to active Party!" if route_is_party else "Party full (6/6) — Sent to AmberBox!"
	)
	ask_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(ask_sub, 6, Color("#C7D8B0") if route_is_party else Color("#78D8FF"))
	avb.add_child(ask_sub)

	var ask_row := HBoxContainer.new()
	ask_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ask_row.add_theme_constant_override("separation", 8)
	avb.add_child(ask_row)

	_yes_btn = _make_amber_bevel_continue_btn("YES — NICKNAME", null)
	_yes_btn.custom_minimum_size = Vector2(106.0, 20.0)
	_yes_btn.pressed.connect(open_nickname_editor)
	ask_row.add_child(_yes_btn)

	_no_btn = _make_btn("NO — KEEP NAME", Color(0.14, 0.14, 0.17), Color(0.62, 0.58, 0.50))
	_no_btn.custom_minimum_size = Vector2(106.0, 20.0)
	_no_btn.pressed.connect(decline_nickname)
	ask_row.add_child(_no_btn)

	_nickname_edit_panel = PanelContainer.new()
	_nickname_edit_panel.name = "NicknameEditPanel"
	_nickname_edit_panel.visible = false
	_nickname_edit_panel.custom_minimum_size = Vector2(268.0, 0.0)
	_nickname_edit_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(10, 9, false))
	center.add_child(_nickname_edit_panel)

	var evb := VBoxContainer.new()
	evb.add_theme_constant_override("separation", 6)
	_nickname_edit_panel.add_child(evb)

	var edit_hdr := Label.new()
	edit_hdr.text = "ENTER NICKNAME (MAX 14 CHARS)"
	edit_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(edit_hdr, 7, Color("#FFE68A"))
	evb.add_child(edit_hdr)

	_nickname_input = LineEdit.new()
	_nickname_input.name = "NicknameLineEdit"
	_nickname_input.max_length = 14
	_nickname_input.placeholder_text = str(sp_meta["display_name"])
	_nickname_input.add_theme_font_override("font", _active_font())
	_nickname_input.add_theme_font_size_override("font_size", 8)
	_nickname_input.text_submitted.connect(func(txt: String) -> void: commit_nickname(txt))
	evb.add_child(_nickname_input)

	var edit_row := HBoxContainer.new()
	edit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	edit_row.add_theme_constant_override("separation", 8)
	evb.add_child(edit_row)

	var confirm_nick_btn := _make_amber_bevel_continue_btn("CONFIRM", play_icon)
	confirm_nick_btn.custom_minimum_size = Vector2(96.0, 20.0)
	confirm_nick_btn.pressed.connect(func() -> void: commit_nickname(_nickname_input.text))
	edit_row.add_child(confirm_nick_btn)

	var cancel_nick_btn := _make_btn("CANCEL", Color(0.18, 0.12, 0.12), Color(0.76, 0.44, 0.44))
	cancel_nick_btn.custom_minimum_size = Vector2(86.0, 20.0)
	cancel_nick_btn.pressed.connect(decline_nickname)
	edit_row.add_child(cancel_nick_btn)


func _show_stage(stage_name: String) -> void:
	_stage = stage_name
	if is_instance_valid(_entry_panel):
		_entry_panel.visible = (stage_name == "entry")
	if is_instance_valid(_nickname_ask_panel):
		_nickname_ask_panel.visible = (stage_name == "nickname_ask")
	if is_instance_valid(_nickname_edit_panel):
		_nickname_edit_panel.visible = (stage_name == "nickname_edit")
	if stage_name == "entry" and is_instance_valid(_continue_btn):
		_continue_btn.call_deferred("grab_focus")
	elif stage_name == "nickname_ask" and is_instance_valid(_no_btn):
		_no_btn.call_deferred("grab_focus")
	elif stage_name == "nickname_edit" and is_instance_valid(_nickname_input):
		_nickname_input.call_deferred("grab_focus")


func advance_from_entry() -> void:
	if _stage != "entry":
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	entry_acknowledged.emit()
	_show_stage("nickname_ask")


func open_nickname_editor() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	_show_stage("nickname_edit")


func commit_nickname(raw_text: String) -> void:
	var clean := raw_text.strip_edges().left(14)
	_applied_nickname = clean
	if not clean.is_empty():
		_caught_mon["nickname"] = clean
		_caught_mon["display_name"] = clean
		if GameState != null:
			if _destination == "party" and not GameState.party.is_empty():
				var last_p: Dictionary = GameState.party[GameState.party.size() - 1]
				if str(last_p.get("species_id", "")).to_lower() == _species_id:
					last_p["nickname"] = clean
					last_p["display_name"] = clean
					GameState.party_changed.emit()
			elif not GameState.storage_box.is_empty():
				var last_b: Dictionary = GameState.storage_box[GameState.storage_box.size() - 1]
				if str(last_b.get("species_id", "")).to_lower() == _species_id:
					last_b["nickname"] = clean
					last_b["display_name"] = clean
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, 0.0)
	if not clean.is_empty() and GagEncounterManager != null:
		GagEncounterManager.trigger_nickname_easter_egg(clean, true)
	_complete_flow()


func decline_nickname() -> void:
	_applied_nickname = ""
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
	_complete_flow()


func _complete_flow() -> void:
	if _stage == "done":
		return
	_stage = "done"
	flow_completed.emit(_applied_nickname)
	queue_free()


func get_stage() -> String:
	return _stage


func _unhandled_input(event: InputEvent) -> void:
	if _stage == "entry":
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_SPACE]):
			get_viewport().set_input_as_handled()
			advance_from_entry()
	elif _stage == "nickname_ask":
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			decline_nickname()
	elif _stage == "nickname_edit":
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			decline_nickname()


func _process(delta: float) -> void:
	_anim_t += delta
	if is_instance_valid(_sprite_rect):
		_sprite_rect.position.y = _sprite_base_y + sin(_anim_t * 3.2) * 1.4
	if is_instance_valid(_scanner_viewport):
		_scanner_viewport.anim_t = _anim_t
		_scanner_viewport.queue_redraw()
	if is_instance_valid(_frame_canvas):
		_frame_canvas.anim_t = _anim_t
		_frame_canvas.queue_redraw()


static func _format_habitat_name(raw_hab: String, era: String) -> String:
	var h := raw_hab.strip_edges().to_lower()
	match h:
		"basalt_haven":
			return "Basalt Haven"
		"route_1", "cycad_trail":
			return "Cycad Trail"
		"sparkcrag_city", "sparkcrag":
			return "Galvona Ridge"
		"amber_marsh", "bogstilt":
			return "Amber Marsh"
		"fernwood_canopy", "fernhollow":
			return "Fernwood Canopy"
		"caldera_flats", "volcanic", "basalt_caldera":
			return "Caldera Flats"
		"tidepool_coast", "waterfront_shoreline", "amberlink_hub":
			return "Tidepool Coast"
		"amber_preserve", "safari_preserve":
			return "Amber Preserve"
		"kpg_crater", "worldhearth":
			return "Caldera Ridge"
	if not h.is_empty():
		return h.replace("_", " ").capitalize()
	match era.to_lower():
		"jurassic":
			return "Fernwood Canopy"
		"cretaceous":
			return "Caldera Highlands"
		_:
			return "Cycad Trail"


static func _resolve_species_dex_meta(sp_id: String, caught_mon: Dictionary) -> Dictionary:
	var key := sp_id.strip_edges().to_lower()
	var d_name := str(caught_mon.get("display_name", key.replace("_", " ").capitalize()))
	if d_name.to_lower().begins_with("wild "):
		d_name = d_name.substr(5).strip_edges()
	var types: Array = caught_mon.get("types", ["Normal"]) as Array
	var dex_num := 1
	var era := "Triassic"
	var habitat := "Cycad Trail"
	var category := "Mesozoic Species"
	var height := "0.9 m"
	var weight := "18.5 kg"
	var lore := "A prehistoric creature documented across the Kindle Isles amber strata."

	if GameState != null:
		era = GameState.get_species_era(key)
		var sp_row: Dictionary = GameState.get_species_data(key).duplicate()
		# The regional catalog holds the field notes and numbers for the original species.
		sp_row.merge(GameState.get_paleodex_catalog_entry(key), false)
		if not sp_row.is_empty():
			if d_name.is_empty():
				d_name = str(sp_row.get("display_name", key.capitalize()))
			if types.is_empty() and sp_row.get("types") is Array:
				types = sp_row["types"] as Array
			if int(sp_row.get("dex_no", 0)) > 0:
				dex_num = int(sp_row.dex_no)
			elif sp_row.has("dex_number") and int(sp_row["dex_number"]) > 0:
				dex_num = int(sp_row["dex_number"])
			elif sp_row.has("dex_id") and int(sp_row["dex_id"]) > 0:
				dex_num = int(sp_row["dex_id"])
			else:
				dex_num = (abs(key.hash()) % 151) + 1
			if not str(sp_row.get("category", "")).is_empty():
				category = str(sp_row["category"])
			elif not str(sp_row.get("species_title", "")).is_empty():
				category = str(sp_row["species_title"])
			elif not str(sp_row.get("species", "")).is_empty():
				category = str(sp_row["species"])
			else:
				category = "%s %s Species" % [era, str(types[0]) if not types.is_empty() else "Fossil"]
			if not str(sp_row.get("height", "")).is_empty():
				height = str(sp_row["height"])
			else:
				height = "%.1f m" % (0.5 + float(abs(key.hash()) % 18) * 0.1)
			if not str(sp_row.get("weight", "")).is_empty():
				weight = str(sp_row["weight"])
			else:
				weight = "%.1f kg" % (6.0 + float(abs(key.hash()) % 65) * 1.4)
			if not str(sp_row.get("lore", "")).is_empty():
				lore = str(sp_row["lore"])
			elif not str(sp_row.get("description", "")).is_empty():
				lore = str(sp_row["description"])
			elif not str(sp_row.get("blurb", "")).is_empty():
				lore = str(sp_row["blurb"])
			else:
				lore = "Adapted to the volcanic amber ecology of the Kindle Isles. Its fossil lineage resonates strongly with %s energy." % (str(types[0]) if not types.is_empty() else "Mesozoic")
			var raw_hab := str(caught_mon.get("origin_zone", sp_row.get("habitat", GameState.current_habitat_id)))
			var domain := ChronoRiftManager.get_canon_domain_blueprint(key)
			if not str(domain.get("domain_name", "")).is_empty():
				raw_hab = str(domain.domain_name).get_slice(" — ", 0)
				if key == "eternatus":
					category = "Gigantic Pokémon"
					lore = "Before the storm, every meter in the plant turned backward. Basil found the same pulse carved into the walls of the Bone Cathedral."
			elif key == "swarmlord":
				raw_hab = "rift_heart"
			elif era == "Swarm" and raw_hab == "basalt_haven":
				raw_hab = "basalt_chasm"
			habitat = _format_habitat_name(raw_hab, era)
		else:
			habitat = _format_habitat_name(str(caught_mon.get("origin_zone", GameState.current_habitat_id)), era)

	return {
		"dex_num": dex_num,
		"display_name": d_name,
		"types": types,
		"category": category,
		"height": height,
		"weight": weight,
		"era": era,
		"habitat": habitat,
		"lore": lore,
	}


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	lbl.add_theme_font_override("font", _active_font())
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.90))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_btn(txt: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_override("font", _active_font())
	b.add_theme_font_size_override("font_size", 6)
	b.add_theme_stylebox_override("normal", _make_panel_sb(bg, border, 1, 4))
	b.add_theme_stylebox_override("hover", _make_panel_sb(bg.lightened(0.12), border.lightened(0.18), 1, 4))
	b.add_theme_stylebox_override("focus", _make_panel_sb(bg.lightened(0.14), Color(1.0, 0.86, 0.34), 2, 4))
	b.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	return b


static func make_beveled_amber_button(txt: String, font: Font, play_icon: Texture2D = null) -> Button:
	## Unified beveled amber-gold ► CONTINUE [E / ENTER] button shared by Paleodex & Evolution modals!
	var b := Button.new()
	b.text = txt
	if play_icon != null:
		b.icon = play_icon
		b.expand_icon = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if font != null:
		b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 7)
	b.add_theme_constant_override("h_separation", 4)
	b.add_theme_color_override("font_color", Color("#FFF9E6"))
	b.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	b.add_theme_color_override("font_focus_color", Color("#FFFFFF"))
	b.add_theme_color_override("font_pressed_color", Color("#FFE8A6"))
	b.add_theme_color_override("font_outline_color", Color(0.20, 0.11, 0.03, 0.95))
	b.add_theme_constant_override("outline_size", 2)

	var make_bevel := func(fill_c: Color, top_c: Color, bot_c: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill_c
		sb.border_color = top_c
		sb.border_width_top = 2
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.set_corner_radius_all(4)
		sb.anti_aliasing = false
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 3.0
		sb.shadow_color = Color(bot_c.r, bot_c.g, bot_c.b, 0.85)
		sb.shadow_size = 2
		sb.shadow_offset = Vector2(0.0, 2.0)
		return sb

	b.add_theme_stylebox_override("normal", make_bevel.call(Color("#C98520"), Color("#FFE08A"), Color("#422206")))
	b.add_theme_stylebox_override("hover", make_bevel.call(Color("#DF9B2C"), Color("#FFF0B0"), Color("#4A2606")))
	b.add_theme_stylebox_override("focus", make_bevel.call(Color("#E3A130"), Color("#FFF2B8"), Color("#4A2606")))
	b.add_theme_stylebox_override("pressed", make_bevel.call(Color("#A86C16"), Color("#E6B85C"), Color("#2E1604")))
	return b


func _make_amber_bevel_continue_btn(txt: String, play_icon: Texture2D = null) -> Button:
	return make_beveled_amber_button(txt, _active_font(), play_icon)


func _make_bronze_plaque_sb() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.12, 0.07, 0.98)
	sb.border_color = Color("#D9A648")
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = false
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	sb.shadow_color = Color(0.02, 0.01, 0.01, 0.65)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _make_rounded_pill_sb(bg: Color, border: Color, rad: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = false
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _make_panel_sb(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = false
	sb.set_content_margin_all(pad)
	return sb


static func _make_play_triangle_icon() -> ImageTexture:
	## Crisp 6x7 pixel-art right-pointing ► icon (zero missing-glyph tofu!).
	var img := Image.create(6, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"100000",
		"120000",
		"122000",
		"122210",
		"122000",
		"120000",
		"100000",
	])
	var ink := Color("#3B2006")
	var hi := Color("#FFF6CF")
	for y in range(7):
		for x in range(6):
			var ch: String = rows[y][x]
			if ch == "1":
				img.set_pixel(x, y, ink)
			elif ch == "2":
				img.set_pixel(x, y, hi)
	return ImageTexture.create_from_image(img)


static func _make_gold_star_icon() -> ImageTexture:
	## Crisp 7x7 pixel-art golden star icon flanking modal headers.
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"0001000",
		"0012100",
		"1123211",
		"0123210",
		"0012100",
		"0120210",
		"0100010",
	])
	var c1 := Color("#C98520")
	var c2 := Color("#FFD45C")
	var c3 := Color("#FFF8D2")
	for y in range(7):
		for x in range(7):
			var ch: String = rows[y][x]
			if ch == "1": img.set_pixel(x, y, c1)
			elif ch == "2": img.set_pixel(x, y, c2)
			elif ch == "3": img.set_pixel(x, y, c3)
	return ImageTexture.create_from_image(img)


static func _make_mini_capture_orb_icon() -> ImageTexture:
	## Crisp 9x9 pixel-art classic Capture Orb icon for the scanner routing status pill.
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color("#161418")
	var red := Color("#E24436")
	var wht := Color("#F4EFE6")
	var gld := Color("#FFD868")
	for y in range(9):
		for x in range(9):
			var d := Vector2(float(x) - 4.0, float(y) - 4.0).length()
			if d > 4.25:
				continue
			if d >= 3.35:
				img.set_pixel(x, y, ink)
			elif y == 4:
				img.set_pixel(x, y, gld if abs(x - 4) <= 1 else ink)
			elif y < 4:
				img.set_pixel(x, y, red)
			else:
				img.set_pixel(x, y, wht)
	return ImageTexture.create_from_image(img)


static func _make_mini_fern_icon() -> ImageTexture:
	## Crisp 8x8 prehistoric fern frond icon beside species classification.
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"00000110",
		"00001210",
		"00112200",
		"00122110",
		"01221100",
		"01211000",
		"12100000",
		"10000000",
	])
	var dk := Color("#4C7C38")
	var lt := Color("#98D86A")
	for y in range(8):
		for x in range(8):
			if rows[y][x] == "1": img.set_pixel(x, y, dk)
			elif rows[y][x] == "2": img.set_pixel(x, y, lt)
	return ImageTexture.create_from_image(img)


# ==============================================================================
# Custom Pixel-Crisp Thematic Sub-Visuals
# ==============================================================================

class _ExpeditionArchiveFrame extends Control:
	var frame_rect: Rect2 = Rect2(16.0, 26.0, 352.0, 184.0)
	var anim_t: float = 0.0

	func _draw() -> void:
		var r := frame_rect
		# Soft drop shadow behind carved basalt tablet
		draw_rect(Rect2(r.position + Vector2(3.0, 4.0), r.size), Color(0.0, 0.0, 0.0, 0.56))

		# Outer chiseled basalt stone body (weathered stone border + warm slate recess)
		draw_rect(r, Color("#29272C"))
		# Subtle stone block texture blocks along the 9px basalt frame rim
		var block_cols := [Color("#343138"), Color("#2E2B32"), Color("#252329"), Color("#38343B")]
		var step_x := 22.0
		var bx := r.position.x + 10.0
		var bi := 0
		while bx < r.end.x - 16.0:
			var bw := minf(step_x - 2.0, r.end.x - 10.0 - bx)
			draw_rect(Rect2(bx, r.position.y + 2.0, bw, 5.0), block_cols[bi % 4])
			draw_rect(Rect2(bx, r.end.y - 7.0, bw, 5.0), block_cols[(bi + 2) % 4])
			bx += step_x
			bi += 1
		var by := r.position.y + 12.0
		while by < r.end.y - 16.0:
			var bh := minf(20.0, r.end.y - 12.0 - by)
			draw_rect(Rect2(r.position.x + 2.0, by, 5.0, bh), block_cols[bi % 4])
			draw_rect(Rect2(r.end.x - 7.0, by, 5.0, bh), block_cols[(bi + 1) % 4])
			by += 22.0
			bi += 1

		# Outer stone bevel highlights & shadows
		draw_rect(r, Color("#151418"), false, 2.0)
		draw_line(r.position + Vector2(2.0, 2.0), Vector2(r.end.x - 2.0, r.position.y + 2.0), Color(0.46, 0.44, 0.48, 0.62), 1.0)
		draw_line(r.position + Vector2(2.0, 2.0), Vector2(r.position.x + 2.0, r.end.y - 2.0), Color(0.42, 0.40, 0.45, 0.50), 1.0)
		draw_line(Vector2(r.position.x + 2.0, r.end.y - 2.0), r.end - Vector2(2.0, 2.0), Color(0.08, 0.08, 0.10, 0.85), 1.0)

		# Inner dark bronze-framed expedition deck
		var inner := Rect2(r.position + Vector2(8.0, 8.0), r.size - Vector2(16.0, 16.0))
		draw_rect(inner, Color("#14151C"))
		draw_rect(inner, Color("#B88B44"), false, 1.5)
		draw_rect(Rect2(inner.position + Vector2(2.0, 2.0), inner.size - Vector2(4.0, 4.0)), Color(0.48, 0.36, 0.18, 0.45), false, 1.0)

		# Subtle etched ammonite spirals on left & right stone flanks + faint fern etchings
		_draw_etched_ammonite(Vector2(r.position.x + 4.5, r.position.y + r.size.y * 0.5), 3.4)
		_draw_etched_ammonite(Vector2(r.end.x - 4.5, r.position.y + r.size.y * 0.5), 3.4)
		_draw_etched_fern_motif(Vector2(r.position.x + 30.0, r.position.y + 4.5), 1.0)
		_draw_etched_fern_motif(Vector2(r.end.x - 30.0, r.position.y + 4.5), -1.0)

		# Embedded glowing raw-amber corner crystals in chiseled corner sockets!
		var glow_p := 0.82 + 0.18 * sin(anim_t * 3.0)
		_draw_amber_corner_crystal(r.position + Vector2(4.0, 4.0), Vector2(1.0, 1.0), glow_p)
		_draw_amber_corner_crystal(Vector2(r.end.x - 4.0, r.position.y + 4.0), Vector2(-1.0, 1.0), glow_p)
		_draw_amber_corner_crystal(Vector2(r.position.x + 4.0, r.end.y - 4.0), Vector2(1.0, -1.0), glow_p)
		_draw_amber_corner_crystal(r.end - Vector2(4.0, 4.0), Vector2(-1.0, -1.0), glow_p)

	func _draw_etched_ammonite(center: Vector2, rad: float) -> void:
		var pts := PackedVector2Array()
		for i in range(14):
			var frac := float(i) / 13.0
			var a := frac * TAU * 1.4
			var rr := rad * (0.22 + 0.78 * frac)
			pts.append(center + Vector2(cos(a) * rr, sin(a) * rr))
		draw_polyline(pts, Color(0.68, 0.56, 0.36, 0.34), 1.0)

	func _draw_etched_fern_motif(origin: Vector2, dir_x: float) -> void:
		var col := Color(0.64, 0.54, 0.36, 0.32)
		draw_line(origin, origin + Vector2(12.0 * dir_x, 0.0), col, 1.0)
		for k in range(1, 5):
			var px := origin.x + float(k) * 2.5 * dir_x
			draw_line(Vector2(px, origin.y), Vector2(px + 1.5 * dir_x, origin.y - 2.0), col, 1.0)
			draw_line(Vector2(px, origin.y), Vector2(px + 1.5 * dir_x, origin.y + 2.0), col, 1.0)

	func _draw_amber_corner_crystal(pos: Vector2, dir: Vector2, pulse: float) -> void:
		# Soft warm amber halo
		draw_circle(pos, 10.5, Color(1.0, 0.66, 0.16, 0.14 * pulse))
		# Chiseled dark basalt socket ring
		var sock := PackedVector2Array([
			pos + Vector2(-5.5 * dir.x, -5.5 * dir.y),
			pos + Vector2(7.5 * dir.x, -4.5 * dir.y),
			pos + Vector2(4.5 * dir.x, 7.5 * dir.y),
			pos + Vector2(-5.5 * dir.x, 5.5 * dir.y),
		])
		draw_colored_polygon(sock, Color("#18161B"))
		# Faceted raw amber crystal shard
		var shard := PackedVector2Array([
			pos + Vector2(-3.5 * dir.x, -3.5 * dir.y),
			pos + Vector2(5.5 * dir.x, -2.0 * dir.y),
			pos + Vector2(6.5 * dir.x, 3.5 * dir.y),
			pos + Vector2(1.5 * dir.x, 6.0 * dir.y),
			pos + Vector2(-3.0 * dir.x, 3.0 * dir.y),
		])
		draw_colored_polygon(shard, Color("#E5841E"))
		var facet := PackedVector2Array([
			pos + Vector2(-2.2 * dir.x, -2.2 * dir.y),
			pos + Vector2(3.8 * dir.x, -1.0 * dir.y),
			pos + Vector2(2.2 * dir.x, 3.2 * dir.y),
			pos + Vector2(-1.6 * dir.x, 1.8 * dir.y),
		])
		draw_colored_polygon(facet, Color(1.0, 0.78, 0.28, 0.96))
		draw_rect(Rect2(pos - Vector2(1.0, 1.0), Vector2(2.5, 2.5)), Color(1.0, 0.96, 0.76, 0.95 * pulse))


class _SpecimenScannerViewport extends Control:
	var anim_t: float = 0.0
	var is_shiny: bool = false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Deep warm amber-tinted holographic scanner glass (prismatic gold-cyan aura for Shiny!)
		draw_rect(r, Color("#111520") if is_shiny else Color("#17120B"))
		if is_shiny:
			var sh_p := 0.78 + 0.22 * sin(anim_t * 3.8)
			draw_circle(Vector2(size.x * 0.5, size.y * 0.45), 50.0, Color(0.36, 0.88, 1.0, 0.14 * sh_p))
			draw_circle(Vector2(size.x * 0.5, size.y * 0.45), 34.0, Color(1.0, 0.84, 0.34, 0.14 * sh_p))
		else:
			draw_circle(Vector2(size.x * 0.5, size.y * 0.45), 48.0, Color(0.96, 0.64, 0.20, 0.09))

		# Subtle warm amber (or shimmering cyan-gold for Shiny) holographic grid lines
		var grid_c := Color(0.46, 0.90, 1.0, 0.16) if is_shiny else Color(0.94, 0.68, 0.26, 0.13)
		var gx := 12.0
		while gx < size.x:
			draw_line(Vector2(gx, 2.0), Vector2(gx, size.y - 2.0), grid_c, 1.0)
			gx += 12.0
		var gy := 12.0
		while gy < size.y:
			draw_line(Vector2(2.0, gy), Vector2(size.x - 2.0, gy), grid_c, 1.0)
			gy += 12.0

		# Gentle animated horizontal scan beam
		var scan_y := 8.0 + fmod(anim_t * 22.0, size.y - 34.0)
		draw_rect(Rect2(3.0, scan_y, size.x - 6.0, 2.0), Color(1.0, 0.80, 0.34, 0.12))

		# Subtle fossil watermarks (3-toed footprint upper-left, ammonite spiral upper-right)
		var wm_c := Color(0.92, 0.72, 0.34, 0.10)
		var fp := Vector2(20.0, 22.0)
		draw_circle(fp, 3.0, wm_c)
		draw_line(fp, fp + Vector2(-4.5, -6.5), wm_c, 1.6)
		draw_line(fp, fp + Vector2(0.0, -7.5), wm_c, 1.6)
		draw_line(fp, fp + Vector2(4.5, -6.5), wm_c, 1.6)
		var am_c := Vector2(size.x - 20.0, 22.0)
		var am_pts := PackedVector2Array()
		for i in range(18):
			var f := float(i) / 17.0
			var a := f * TAU * 1.6
			var rr := 1.8 + f * 7.2
			am_pts.append(am_c + Vector2(cos(a) * rr, sin(a) * rr))
		draw_polyline(am_pts, wm_c, 1.2)

		# Glowing circular PALEODEX CERTIFIED pedestal beneath the pixel sprite!
		var ped_c := Vector2(size.x * 0.5, 100.0)
		var pulse := 0.84 + 0.16 * sin(anim_t * 3.6)
		_draw_ellipse_filled(ped_c, 36.0, 11.5, Color(0.98, 0.70, 0.22, 0.18 * pulse))
		_draw_ellipse_filled(ped_c, 26.0, 8.2, Color(1.0, 0.82, 0.36, 0.24 * pulse))
		_draw_ellipse_outline(ped_c, 34.0, 10.8, Color(1.0, 0.78, 0.30, 0.78 * pulse), 1.2)
		_draw_ellipse_outline(ped_c, 23.0, 7.2, Color(1.0, 0.92, 0.62, 0.65 * pulse), 1.0)
		# Subtle pedestal energy glow column upward
		var beam := PackedVector2Array([
			ped_c + Vector2(-24.0, -2.0),
			ped_c + Vector2(24.0, -2.0),
			ped_c + Vector2(30.0, -52.0),
			ped_c + Vector2(-30.0, -52.0),
		])
		draw_colored_polygon(beam, Color(1.0, 0.78, 0.32, 0.055 * pulse))
		var ped_font := BattleHUD.get_display_font()
		if ped_font != null:
			draw_string(ped_font, Vector2(0.0, 117.5), "PALEODEX CERTIFIED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 4, Color(0.96, 0.78, 0.38, 0.46 * pulse))

		# Outer bronze-amber viewport border
		draw_rect(r, Color("#7A5C2E"), false, 1.5)

		# Crisp bright amber corner targeting brackets
		var brk_c := Color("#FFC252")
		var b := 7.0
		var m := 4.0
		# Top-left
		draw_line(Vector2(m, m), Vector2(m + b, m), brk_c, 1.5)
		draw_line(Vector2(m, m), Vector2(m, m + b), brk_c, 1.5)
		# Top-right
		draw_line(Vector2(size.x - m, m), Vector2(size.x - m - b, m), brk_c, 1.5)
		draw_line(Vector2(size.x - m, m), Vector2(size.x - m, m + b), brk_c, 1.5)
		# Bottom-left (above routing pill)
		var by := size.y - 26.0
		draw_line(Vector2(m, by), Vector2(m + b, by), brk_c, 1.5)
		draw_line(Vector2(m, by), Vector2(m, by - b), brk_c, 1.5)
		# Bottom-right (above routing pill)
		draw_line(Vector2(size.x - m, by), Vector2(size.x - m - b, by), brk_c, 1.5)
		draw_line(Vector2(size.x - m, by), Vector2(size.x - m, by - b), brk_c, 1.5)

	func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(28):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var pts := PackedVector2Array()
		for i in range(29):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, width)


class _ParchmentFieldNoteCard extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Aged warm parchment sheet
		draw_rect(r, Color("#E9DFC5"))
		# Subtle horizontal aged paper bands & corner vignette shading
		draw_rect(Rect2(2.0, 2.0, size.x - 4.0, 6.0), Color(0.76, 0.65, 0.46, 0.16))
		draw_rect(Rect2(2.0, size.y - 8.0, size.x - 4.0, 6.0), Color(0.72, 0.60, 0.42, 0.22))
		for py in [16.0, 30.0, 44.0, 58.0]:
			if py < size.y - 6.0:
				draw_line(Vector2(6.0, py), Vector2(size.x - 6.0, py), Color(0.68, 0.56, 0.38, 0.14), 1.0)

		# Weathered sepia outer border + inner archival frame line
		draw_rect(r, Color("#9E8050"), false, 1.5)
		draw_rect(Rect2(2.5, 2.5, size.x - 5.0, size.y - 5.0), Color(0.70, 0.56, 0.36, 0.55), false, 1.0)

		# 4 hammered-bronze corner rivets
		for rv: Vector2 in [
			Vector2(5.5, 5.5),
			Vector2(size.x - 5.5, 5.5),
			Vector2(5.5, size.y - 5.5),
			Vector2(size.x - 5.5, size.y - 5.5),
		]:
			draw_circle(rv, 1.7, Color("#7A5828"))
			draw_rect(Rect2(rv - Vector2(0.8, 0.8), Vector2(1.0, 1.0)), Color("#EAC478"))

		# Faint circular PALEODEX CERTIFIED ink stamp watermark (lower-right corner)
		var sc := Vector2(size.x - 21.0, size.y - 19.0)
		var st_col := Color(0.62, 0.24, 0.16, 0.22)
		draw_arc(sc, 14.5, 0.0, TAU, 28, st_col, 1.2)
		draw_arc(sc, 11.2, 0.0, TAU, 24, st_col, 0.8)
		# Diagonal center stamp ribbon + tiny archival star dots
		var dir := Vector2(cos(-0.26), sin(-0.26))
		var perp := Vector2(-dir.y, dir.x)
		draw_line(sc - dir * 13.5 - perp * 3.0, sc + dir * 13.5 - perp * 3.0, st_col, 0.9)
		draw_line(sc - dir * 13.5 + perp * 3.0, sc + dir * 13.5 + perp * 3.0, st_col, 0.9)
		for k in [-7.0, 0.0, 7.0]:
			draw_rect(Rect2(sc + dir * k - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), st_col)
		draw_circle(sc - perp * 7.2, 1.1, st_col)
		draw_circle(sc + perp * 7.2, 1.1, st_col)
		var st_font := BattleHUD.get_display_font()
		if st_font != null:
			draw_string(st_font, Vector2(sc.x - 16.0, sc.y + 1.5), "CERTIFIED", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 4, Color(0.60, 0.22, 0.14, 0.30))

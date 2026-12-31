class_name ChronoRiftUI
extends CanvasLayer

## Bone Cathedral — Carved-Bronze Chrono-Rift Portal Selector UI
## (res://ui/ChronoRiftUI.tscn & res://ui/chrono_rift_ui.gd)
##
## Groups all 40 remaining mainline Legendaries & Sub-Legendaries across 4 elemental tiers:
##   0: TECTONIC RIFT         (8 entries)
##   1: SKY & STORM RIFT      (9 entries)
##   2: SYLVAN & GUARDIAN     (13 entries)
##   3: COSMIC & CROWN RIFT   (10 entries)
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST enforced on all panels, sprites, vortex previews, and badges.
##  - Shared Carved Aged-Bronze & Dark-Basalt 9-slice StyleBoxTexture (res://assets/ui/paleo_tech/) — ZERO StyleBoxFlat.

signal closed
signal rift_battle_requested(battle_context: Dictionary)

@export var pixel_font: Font
@export var perform_scene_change: bool = false

var active_tier_idx: int = 0
var _tiers: Array[Dictionary] = []
var _visible_entries: Array[Dictionary] = []
var _sel_idx: int = 0

var _tab_btns: Array[Button] = []
var _row_panels: Array[PanelContainer] = []
var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _progress_lbl: Label = null
var _tier_sub_lbl: Label = null

# Right-Hand Temporal Vortex Preview Pane
var _vortex_glow: TextureRect = null
var _vortex_ring: TextureRect = null
var _preview_sprite: TextureRect = null
var _preview_name_lbl: Label = null
var _preview_types_lbl: Label = null
var _preview_stats_lbl: Label = null
var _preview_status_lbl: Label = null
var _enter_btn: Button = null

var _vortex_ring_tex: ImageTexture = null
var _vortex_halo_tex: ImageTexture = null
var _rift_spark_tex: ImageTexture = null
var _padlock_tex: ImageTexture = null
var _preview_padlock: TextureRect = null


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	EpochMedalManager.dismiss_active_toast()
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_tiers = ChronoRiftManager.get_rift_tiers() if ChronoRiftManager != null else []
	_vortex_ring_tex = _build_vortex_ring_texture()
	_vortex_halo_tex = _build_vortex_halo_texture()
	_rift_spark_tex = MesozoicUIStyle.make_amber_spark4_icon(8)
	_padlock_tex = _build_padlock_texture()
	_build_ui()
	_refresh_all()
	if SideStoryManager != null and not SideStoryManager.rift_tier_unlocked.is_connected(_on_rift_tier_unlocked):
		SideStoryManager.rift_tier_unlocked.connect(_on_rift_tier_unlocked)


func _on_rift_tier_unlocked(_tier_id: String) -> void:
	_refresh_all()


func is_tier_unlocked(tier_id: String) -> bool:
	if SideStoryManager != null:
		return SideStoryManager.is_rift_tier_unlocked(tier_id)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_portal()
		return
	if event.is_action_pressed("ui_accept"):
		if _sel_idx >= 0 and _sel_idx < _visible_entries.size():
			get_viewport().set_input_as_handled()
			challenge_selected()
			return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_Q, KEY_LEFT, KEY_A:
					get_viewport().set_input_as_handled()
					set_tier((active_tier_idx - 1 + maxi(1, _tiers.size())) % maxi(1, _tiers.size()))
				KEY_TAB, KEY_RIGHT, KEY_D:
					get_viewport().set_input_as_handled()
					set_tier((active_tier_idx + 1) % maxi(1, _tiers.size()))
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_step_selection(-1)
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_step_selection(1)
				KEY_E:
					if _sel_idx >= 0 and _sel_idx < _visible_entries.size():
						get_viewport().set_input_as_handled()
						challenge_selected()


func set_tier(idx: int) -> void:
	if _tiers.is_empty():
		return
	active_tier_idx = clampi(idx, 0, _tiers.size() - 1)
	_sel_idx = 0
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -4.0)
	_refresh_all()


func select_species(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	for i in range(_visible_entries.size()):
		if str(_visible_entries[i].get("species_id", "")) == key:
			_select_index(i, false)
			return true
	return false


func get_visible_entries() -> Array[Dictionary]:
	return _visible_entries.duplicate(true)


func challenge_selected(do_scene_change: bool = false) -> Dictionary:
	if _sel_idx < 0 or _sel_idx >= _visible_entries.size() or ChronoRiftManager == null:
		return {}
	var ent: Dictionary = _visible_entries[_sel_idx]
	var sp := str(ent.get("species_id", ""))
	var tid := str(ent.get("tier_id", ""))
	if not is_tier_unlocked(tid):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.5)
		return { "ok": false, "reason": "tier_locked", "tier_id": tid, "species_id": sp }
	if not ChronoRiftManager.is_rift_entry_unlocked(ent):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.5)
		return { "ok": false, "reason": "entry_locked", "tier_id": tid, "species_id": sp }
	var ctx := ChronoRiftManager.build_rift_battle_context(sp, tid)
	if ctx.is_empty():
		return {}
	if GameState != null:
		GameState.pending_battle_context = ctx.duplicate(true)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.02, -2.5)
	rift_battle_requested.emit(ctx.duplicate(true))
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		var use_canon_domain := (tid == "canon_domains_rift") or bool(ctx.get("enter_canon_domain", false))
		var return_scene := "res://scenes/pois/ObsidianOssuary.tscn"
		if get_tree() != null and get_tree().current_scene != null and not str(get_tree().current_scene.scene_file_path).is_empty():
			return_scene = str(get_tree().current_scene.scene_file_path)
		close_portal()
		if use_canon_domain and GameState != null and GameState.has_method("enter_canon_legendary_domain"):
			GameState.pending_legendary_level = int(ctx.get("enemy_level", 75))
			GameState.enter_canon_legendary_domain(sp, return_scene, Vector2.ZERO, Vector2.DOWN, true)
		else:
			if GameState != null and not return_scene.is_empty():
				GameState.snapshot_overworld_return_state(return_scene, Vector2.ZERO, Vector2.DOWN)
			get_tree().change_scene_to_file("res://scenes/arena_battle.tscn")
	return ctx


func close_portal() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _step_selection(delta: int) -> void:
	if _visible_entries.is_empty():
		return
	_select_index(posmod(_sel_idx + delta, _visible_entries.size()), true)


func _select_index(idx: int, play_sfx: bool = true) -> void:
	if _visible_entries.is_empty():
		return
	_sel_idx = clampi(idx, 0, _visible_entries.size() - 1)
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_refresh_row_highlights()
	_refresh_vortex_preview()
	call_deferred("_ensure_selected_row_visible")


func _ensure_selected_row_visible() -> void:
	if is_instance_valid(_list_scroll) and _sel_idx >= 0 and _sel_idx < _row_panels.size():
		var rp := _row_panels[_sel_idx]
		if is_instance_valid(rp):
			_list_scroll.ensure_control_visible(rp)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "ChronoRiftRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.74)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "ChronoRiftFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	margin.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	# 1. Header Bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var sp_ico := TextureRect.new()
	sp_ico.texture = _rift_spark_tex
	sp_ico.modulate = Color("#D68AFF")
	sp_ico.custom_minimum_size = Vector2(8.0, 8.0)
	sp_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sp_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(sp_ico)

	var title := Label.new()
	title.name = "ChronoRiftTitle"
	title.text = "BONE CATHEDRAL · CHRONO-RIFT PORTAL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 6, Color("#FFE278"))
	hdr.add_child(title)

	var prog_pill := PanelContainer.new()
	prog_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prog_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
	hdr.add_child(prog_pill)

	_progress_lbl = Label.new()
	_progress_lbl.name = "ChronoRiftProgressLabel"
	_style_label(_progress_lbl, 5, Color("#CFA4FF"))
	prog_pill.add_child(_progress_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 5, false, true)
	close_btn.pressed.connect(close_portal)
	hdr.add_child(close_btn)

	# 2. 4-Tier Rift Selector Bar
	var tab_row := HBoxContainer.new()
	tab_row.name = "ChronoRiftTierTabs"
	tab_row.add_theme_constant_override("separation", 3)
	vb.add_child(tab_row)
	_tab_btns.clear()
	for i in range(_tiers.size()):
		var t: Dictionary = _tiers[i]
		var tb := Button.new()
		tb.name = "RiftTierTab_%s" % str(t.get("tier_id", i))
		tb.text = str(t.get("short_name", "RIFT"))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ci := i
		tb.pressed.connect(func() -> void: set_tier(ci))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# 3. Main Split: Rift Roster (Left) + Temporal Vortex Preview (Right)
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 5)
	vb.add_child(split)

	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	split.add_child(tray)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_list_scroll)
	tray.add_child(_list_scroll)

	_list_box = VBoxContainer.new()
	_list_box.name = "ChronoRiftRosterList"
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	_list_scroll.add_child(_list_box)

	# Right Pane: Chrono-Rift Vortex Preview Card
	var preview := PanelContainer.new()
	preview.name = "ChronoRiftVortexPreview"
	preview.custom_minimum_size = Vector2(126.0, 0.0)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 5.0, 6.0, 5.0))
	split.add_child(preview)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 3)
	preview.add_child(p_vb)

	var v_frame := PanelContainer.new()
	v_frame.custom_minimum_size = Vector2(0.0, 58.0)
	v_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 3.0, 3.0, 3.0, 3.0))
	p_vb.add_child(v_frame)

	var v_stage := Control.new()
	v_stage.clip_contents = true
	v_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v_frame.add_child(v_stage)

	var v_bg := ColorRect.new()
	v_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	v_bg.color = Color("#120E1D")
	v_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_stage.add_child(v_bg)

	var glow_cc := CenterContainer.new()
	glow_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_stage.add_child(glow_cc)

	_vortex_glow = TextureRect.new()
	_vortex_glow.texture = _vortex_halo_tex
	_vortex_glow.custom_minimum_size = Vector2(54.0, 54.0)
	_vortex_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vortex_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_vortex_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vortex_glow.modulate = Color(0.62, 0.34, 0.96, 0.42)
	glow_cc.add_child(_vortex_glow)

	var ring_cc := CenterContainer.new()
	ring_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_stage.add_child(ring_cc)

	_vortex_ring = TextureRect.new()
	_vortex_ring.texture = _vortex_ring_tex
	_vortex_ring.custom_minimum_size = Vector2(46.0, 46.0)
	_vortex_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vortex_ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_vortex_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring_cc.add_child(_vortex_ring)

	var spr_cc := CenterContainer.new()
	spr_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	spr_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_stage.add_child(spr_cc)

	_preview_sprite = TextureRect.new()
	_preview_sprite.name = "VortexSpeciesSprite"
	_preview_sprite.custom_minimum_size = Vector2(40.0, 40.0)
	_preview_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr_cc.add_child(_preview_sprite)

	_preview_padlock = TextureRect.new()
	_preview_padlock.name = "ChronoRiftTierPadlock"
	_preview_padlock.texture = _padlock_tex
	_preview_padlock.custom_minimum_size = Vector2(18.0, 18.0)
	_preview_padlock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_padlock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_padlock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_padlock.visible = false
	spr_cc.add_child(_preview_padlock)

	_preview_name_lbl = Label.new()
	_preview_name_lbl.name = "VortexSpeciesNameLabel"
	_preview_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_name_lbl.clip_text = true
	_style_label(_preview_name_lbl, 6, Color("#FFE278"))
	p_vb.add_child(_preview_name_lbl)

	_preview_types_lbl = Label.new()
	_preview_types_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_preview_types_lbl, 4, Color("#A8D8FF"))
	p_vb.add_child(_preview_types_lbl)

	_preview_stats_lbl = Label.new()
	_preview_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_preview_stats_lbl, 4, Color("#D8DFEA"))
	p_vb.add_child(_preview_stats_lbl)

	_preview_status_lbl = Label.new()
	_preview_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_preview_status_lbl, 4, Color("#62EE98"))
	p_vb.add_child(_preview_status_lbl)

	_enter_btn = Button.new()
	_enter_btn.name = "EnterChronoRiftButton"
	_enter_btn.text = "ENTER RIFT [E]"
	_enter_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_enter_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(_enter_btn, pixel_font, 5, true, false)
	_enter_btn.pressed.connect(func() -> void: challenge_selected(false))
	p_vb.add_child(_enter_btn)

	# 4. Bottom Tier Lore & Controls Footer Strip
	var foot := PanelContainer.new()
	foot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foot.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(foot)

	var f_hb := HBoxContainer.new()
	f_hb.add_theme_constant_override("separation", 6)
	foot.add_child(f_hb)

	_tier_sub_lbl = Label.new()
	_tier_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_sub_lbl.clip_text = true
	_style_label(_tier_sub_lbl, 4, Color("#DFD2B8"))
	f_hb.add_child(_tier_sub_lbl)

	var hints := Label.new()
	hints.text = "[Q/TAB] TIER · [E] CHALLENGE · [ESC] CLOSE"
	_style_label(hints, 4, Color("#B69C76"))
	f_hb.add_child(hints)


func _load_species_tex(sp: String) -> Texture2D:
	var tex: Texture2D = FusionSpriteBuilder._resolve_base_texture(sp)
	if tex == null:
		tex = SpriteRegistry.get_battle_sprite(sp)
	if tex == null:
		PortedDexLoader.ensure_loaded()
		tex = PortedDexLoader.get_base_sprite(sp)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp)
	return tex


func _refresh_all() -> void:
	if ChronoRiftManager == null or _tiers.is_empty():
		return
	var totals := ChronoRiftManager.get_total_rift_counts()
	if is_instance_valid(_progress_lbl):
		_progress_lbl.text = "%d/%d CAUGHT" % [int(totals["caught"]), int(totals["total"])]

	for i in range(_tab_btns.size()):
		var t: Dictionary = _tiers[i]
		var tid := str(t.get("tier_id", ""))
		var unlocked := is_tier_unlocked(tid)
		var rem := ChronoRiftManager.get_uncaught_count_in_tier(tid)
		var short_nm := str(t.get("short_name", "RIFT"))
		if _tab_btns.size() >= 6:
			match tid:
				"tectonic_rift":
					short_nm = "TECT"
				"sky_storm_rift":
					short_nm = "SKY"
				"sylvan_guardian_rift":
					short_nm = "SYLV"
				"cosmic_crown_rift":
					short_nm = "COSM"
				"corrupted_rift":
					short_nm = "CORR"
				"canon_domains_rift":
					short_nm = "CANON"
		elif _tab_btns.size() >= 5:
			match tid:
				"sky_storm_rift":
					short_nm = "SKY"
				"cosmic_crown_rift":
					short_nm = "COSMIC"
		_tab_btns[i].text = ("%s (%d)" % [short_nm, rem]) if unlocked else ("%s [LOCK]" % short_nm)
		MesozoicUIStyle.style_bronze_button(_tab_btns[i], pixel_font, 4, i == active_tier_idx and unlocked, false)
		if tid == "corrupted_rift" and unlocked:
			_tab_btns[i].modulate = Color("#FFD4DC")
		else:
			_tab_btns[i].modulate = Color.WHITE if unlocked else Color(0.68, 0.65, 0.72, 1.0)

	var active_t: Dictionary = _tiers[clampi(active_tier_idx, 0, _tiers.size() - 1)]
	var active_tid := str(active_t.get("tier_id", ""))
	if is_instance_valid(_tier_sub_lbl):
		_tier_sub_lbl.text = "%s — %s" % [str(active_t.get("display_name", "")), str(active_t.get("subtitle", ""))]

	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	_row_panels.clear()
	_visible_entries = ChronoRiftManager.get_available_rift_species(active_tid)

	if _visible_entries.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.name = "ChronoRiftEmptyTierNotice"
		empty_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		empty_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 6.0, 6.0, 6.0))
		var empty_lbl := Label.new()
		empty_lbl.text = "NO PORTED RIFT SIGNALS IN THIS TIER YET\nUnported Gen 8/9 species stay hidden until sprites are ported."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(empty_lbl, 4, Color("#B6A68A"))
		empty_card.add_child(empty_lbl)
		_list_box.add_child(empty_card)
	else:
		for i in range(_visible_entries.size()):
			_add_rift_row(_visible_entries[i], i)

	_sel_idx = clampi(_sel_idx, 0, maxi(0, _visible_entries.size() - 1))
	_refresh_row_highlights()
	_refresh_vortex_preview()


func _add_rift_row(ent: Dictionary, idx: int) -> void:
	var sp := str(ent.get("species_id", ""))
	var dname := str(ent.get("display_name", sp.capitalize())).to_upper()
	var lv := int(ent.get("level", 72))
	var is_caught := bool(ent.get("is_caught", false))
	var is_rematch := bool(ent.get("is_rematch", false))
	var types_arr: Array = ent.get("types", []) as Array
	var type_str := " / ".join(PackedStringArray(types_arr)).to_upper()

	var row := PanelContainer.new()
	row.name = "ChronoRiftRow_%s" % sp
	row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.set_meta("caught", is_caught)

	var cap_idx := idx
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var already := (_sel_idx == cap_idx)
			_select_index(cap_idx, true)
			if already or (ev as InputEventMouseButton).double_click:
				challenge_selected(false)
	)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)

	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(20.0, 20.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if not is_caught else "recessed_slate_pill", 2.0, 2.0, 2.0, 2.0))
	hb.add_child(bezel)

	var ico := TextureRect.new()
	ico.texture = _load_species_tex(sp)
	ico.custom_minimum_size = Vector2(16.0, 16.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Silhouette uncaught Legendaries until caught!
	ico.modulate = Color.WHITE if is_caught else Color(0.02, 0.03, 0.05, 0.96)
	bezel.add_child(ico)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 1)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(info)

	var nm_lbl := Label.new()
	nm_lbl.text = "%s  Lv.%d%s" % [dname, lv, " · REMATCH" if is_rematch else ""]
	nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(nm_lbl, 5, Color("#E4F2E8") if is_caught else Color("#F6EFE2"))
	info.add_child(nm_lbl)

	var tp_lbl := Label.new()
	tp_lbl.text = type_str
	tp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(tp_lbl, 4, Color("#A8C4DC"))
	info.add_child(tp_lbl)

	var stamp := PanelContainer.new()
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp.custom_minimum_size = Vector2(44.0, 14.0)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 2.0, 4.0, 2.0))
	hb.add_child(stamp)

	var s_lbl := Label.new()
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_caught:
		stamp.name = "ChronoRiftCaughtStamp"
		s_lbl.text = "CAUGHT"
		_style_label(s_lbl, 4, Color("#62EE98"))
	else:
		s_lbl.text = "UNCAUGHT"
		_style_label(s_lbl, 4, Color("#FFCA54"))
	stamp.add_child(s_lbl)

	_row_panels.append(row)
	_list_box.add_child(row)


func _refresh_row_highlights() -> void:
	for i in range(_row_panels.size()):
		var rp := _row_panels[i]
		if not is_instance_valid(rp):
			continue
		var is_caught := bool(rp.get_meta("caught", false))
		var style_name := "plaque_amber_selected" if (i == _sel_idx) else ("recessed_slate_pill" if is_caught else "plaque_slate_row")
		rp.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox(style_name, 5.0, 3.0, 5.0, 3.0))


func _refresh_vortex_preview() -> void:
	if _visible_entries.is_empty() or _sel_idx < 0 or _sel_idx >= _visible_entries.size():
		if is_instance_valid(_vortex_glow):
			_vortex_glow.modulate = Color(0.42, 0.36, 0.56, 0.16)
		if is_instance_valid(_vortex_ring):
			_vortex_ring.modulate = Color(0.50, 0.46, 0.58, 0.60)
		if is_instance_valid(_preview_sprite):
			_preview_sprite.texture = null
		if is_instance_valid(_preview_padlock):
			_preview_padlock.visible = false
		if is_instance_valid(_preview_name_lbl):
			_preview_name_lbl.text = "NO ACTIVE SIGNAL"
		if is_instance_valid(_preview_types_lbl):
			_preview_types_lbl.text = "AWAITING PORTED SPRITES"
		if is_instance_valid(_preview_stats_lbl):
			_preview_stats_lbl.text = "Unported species are hidden\nautomatically until battle\nsprites are added."
		if is_instance_valid(_preview_status_lbl):
			_preview_status_lbl.text = "STATUS: DORMANT RIFT"
			_preview_status_lbl.add_theme_color_override("font_color", Color("#9CA4B4"))
		if is_instance_valid(_enter_btn):
			_enter_btn.text = "NO SIGNAL"
			_enter_btn.disabled = true
		return
	var ent: Dictionary = _visible_entries[_sel_idx]
	var sp := str(ent.get("species_id", ""))
	var dname := str(ent.get("display_name", sp.capitalize())).to_upper()
	var lv := int(ent.get("level", 72))
	var is_caught := bool(ent.get("is_caught", false))
	var active_t: Dictionary = _tiers[clampi(active_tier_idx, 0, _tiers.size() - 1)]
	var active_tid := str(active_t.get("tier_id", ""))
	var tier_open := is_tier_unlocked(active_tid)
	var entry_open := ChronoRiftManager.is_rift_entry_unlocked(ent) if ChronoRiftManager != null else true
	var can_enter := tier_open and entry_open
	var accent := Color(str(active_t.get("accent_color", "#C688FF")))
	var types_arr: Array = ent.get("types", []) as Array
	var ab := str(ent.get("ability_id", "pressure")).replace("_", " ").to_upper()
	var bs: Dictionary = ent.get("base_stats", {}) as Dictionary
	var bst := int(bs.get("hp", 90)) + int(bs.get("atk", 100)) + int(bs.get("def", 90)) + int(bs.get("sp_atk", 100)) + int(bs.get("sp_def", 90)) + int(bs.get("spd", 90))

	if is_instance_valid(_vortex_glow):
		_vortex_glow.modulate = Color(accent.r, accent.g, accent.b, 0.45 if tier_open else 0.14)
	if is_instance_valid(_vortex_ring):
		_vortex_ring.modulate = accent.lightened(0.18) if tier_open else Color(0.45, 0.42, 0.50, 0.75)
	if is_instance_valid(_preview_sprite):
		_preview_sprite.texture = _load_species_tex(sp)
		# Silhouette Legendary Pokemon inside the Chrono-Rift Matrix until caught!
		_preview_sprite.modulate = Color.WHITE if (tier_open and is_caught) else Color(0.02, 0.03, 0.05, 0.96)
	if is_instance_valid(_preview_padlock):
		_preview_padlock.visible = not can_enter
	if is_instance_valid(_preview_name_lbl):
		_preview_name_lbl.text = "%s Lv.%d" % [dname, lv]
	if is_instance_valid(_preview_types_lbl):
		_preview_types_lbl.text = "%s · BST %d" % [" / ".join(PackedStringArray(types_arr)).to_upper(), bst]
	if is_instance_valid(_preview_stats_lbl):
		_preview_stats_lbl.text = "ABILITY: %s\nHP %d · ATK %d · SPA %d · SPE %d" % [
			ab, int(bs.get("hp", 90)), int(bs.get("atk", 100)), int(bs.get("sp_atk", 100)), int(bs.get("spd", 90))
		]
	if is_instance_valid(_preview_status_lbl):
		if not tier_open:
			var lock_hint := "SEALED — TALK TO BASIL AT KINDLE MUSEUM"
			match active_tid:
				"tectonic_rift":
					lock_hint = "UNLOCK: 1 ACCORD SEAL + TALK TO BASIL (KINDLE MUSEUM)"
				"sky_storm_rift":
					lock_hint = "UNLOCK: CALIBRATE TECTONIC RIFT WITH BASIL (OSSUARY)"
				"sylvan_guardian_rift":
					lock_hint = "UNLOCK: CALIBRATE SKY RIFT WITH BASIL (OSSUARY)"
				"cosmic_crown_rift":
					lock_hint = "UNLOCK: CALIBRATE SYLVAN RIFT WITH BASIL (OSSUARY)"
				"corrupted_rift":
					lock_hint = "UNLOCK: DEFEAT ETERNATUS IN COSMIC & CROWN RIFT"
				"canon_domains_rift":
					lock_hint = "UNLOCK: DEFEAT THE CHAMPION (POST-GAME)"
			_preview_status_lbl.text = lock_hint
			_preview_status_lbl.add_theme_color_override("font_color", Color("#FF9A7A"))
		elif not entry_open:
			var cur_seals: int = maxi(
				GameState.get_accord_fusion_seal_count() if (GameState != null and GameState.has_method("get_accord_fusion_seal_count")) else 0,
				GameState.get_cleared_triple_boss_count() if (GameState != null and GameState.has_method("get_cleared_triple_boss_count")) else 0
			)
			_preview_status_lbl.text = "APEX SEALED — NEED 10/10 ACCORD SEALS (%d/10)" % cur_seals
			_preview_status_lbl.add_theme_color_override("font_color", Color("#FF9A7A"))
		else:
			_preview_status_lbl.text = "STATUS: CAPTURED ✓ (REMATCH · NO DUPLICATES)" if is_caught else "STATUS: UNCAUGHT — PRESS [E] TO CHALLENGE & CATCH"
			_preview_status_lbl.add_theme_color_override("font_color", Color("#62EE98") if is_caught else Color("#FFE278"))
	if is_instance_valid(_enter_btn):
		if not tier_open:
			_enter_btn.text = "RIFT SEALED [LOCKED]"
			_enter_btn.disabled = true
		elif not entry_open:
			_enter_btn.text = "APEX SEALED [LOCKED]"
			_enter_btn.disabled = true
		else:
			_enter_btn.text = "REMATCH (NO CATCH) [E]" if is_caught else "ENTER RIFT [E]"
			_enter_btn.disabled = false


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _build_vortex_ring_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(32):
		for x in range(32):
			var dx := float(x) - 15.5
			var dy := float(y) - 15.5
			var dist := sqrt(dx * dx + dy * dy)
			if absf(dist - 13.5) <= 1.15:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.88))
			elif absf(dist - 9.5) <= 0.85 and ((x + y) % 2 == 0):
				img.set_pixel(x, y, Color(1.0, 0.92, 0.65, 0.72))
	return ImageTexture.create_from_image(img)


func _build_vortex_halo_texture() -> ImageTexture:
	## Crisp pixel-stepped circular temporal vortex glow (zero boxy rectangle edge!)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(32):
		for x in range(32):
			var dx := float(x) - 15.5
			var dy := float(y) - 15.5
			var d := sqrt(dx * dx + dy * dy)
			if d <= 9.0:
				img.set_pixel(x, y, Color(1.0, 0.95, 0.82, 0.55))
			elif d <= 12.5:
				img.set_pixel(x, y, Color(1.0, 0.85, 0.65, 0.34))
			elif d <= 15.0 and ((x + y) % 2 == 0):
				img.set_pixel(x, y, Color(1.0, 0.78, 0.52, 0.18))
	return ImageTexture.create_from_image(img)


func _build_padlock_texture() -> ImageTexture:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var steel := Color("#C8CCD8")
	var bronze := Color("#D89642")
	var dark := Color("#16141A")
	var hole := Color("#2B1F16")
	for p in [[3,0],[4,0],[5,0],[2,1],[6,1],[2,2],[6,2],[2,3],[6,3]]:
		img.set_pixel(int(p[0]), int(p[1]), steel)
	for y in range(4, 9):
		for x in range(1, 8):
			img.set_pixel(x, y, dark if (y == 4 or y == 8 or x == 1 or x == 7) else bronze)
	img.set_pixel(4, 5, hole)
	img.set_pixel(4, 6, hole)
	return ImageTexture.create_from_image(img)

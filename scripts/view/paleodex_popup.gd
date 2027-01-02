class_name PaleodexPopup
extends CanvasLayer

## Kindle Isles Paleodex — Carved-Basalt & Aged-Bronze Expedition Scanner (res://scripts/view/paleodex_popup.gd).
## Features:
##   - Fixed-width 9x9 status icon column on every species row (Caught Pokeball, Seen hollow outline,
##     Unknown dashed circle) so #00X numbers align vertically with a beveled bronze-and-basalt scrollbar.
##   - Full untruncated 6-tab era filter bar (ALL, TRIASSIC, JURASSIC, CRETACEOUS, FUSIONS, ANOMALIES).
##   - Habitat/Era diorama backdrop + carved-stone museum pedestal + ambient glow behind specimen sprite.
##   - Crisp pixel icons on elemental type pills, [C] CRY, [S] SPRITE, and SHINY controls, plus
##     matching beveled bronze/basalt frames on Era (TRIASSIC) and Status (CAUGHT) pills.
##   - Enriched EXPEDITION FIELD NOTES displaying flavor blurb, HABITAT, ABILITY, and EVOLUTION chain.
##   - Strict integer pixel font sizing (6px / 8px, variation_embolden=0.0) with zero kerning drift.

const DexArt := preload("res://ui/paleodex_art.gd")
const POKEMON_LOCATIONS_PATH: String = "res://data/pokemon_locations.json"

static var _locations_cache: Dictionary = {}

signal closed
signal tab_changed(tab_name: String)
signal preferred_sprite_selected(target_key: String, sprite_key: String)

enum DexTab {
	BASIN,
	NATIONAL,
	FUSION,
	ANOMALIES,
}

const TAB_LABELS: Array[String] = ["BASIN DEX", "NATIONAL DEX", "FUSION DEX", "ANOMALIES"]
const ERA_TAB_DEFS: Array[Dictionary] = [
	{ "id": "all",        "label": "ALL",          "ratio": 0.50 },
	{ "id": "triassic",   "label": "TRIASSIC",     "ratio": 0.88 },
	{ "id": "jurassic",   "label": "JURASSIC",     "ratio": 0.88 },
	{ "id": "cretaceous", "label": "CRETACEOUS",   "ratio": 1.06 },
	{ "id": "swarm",      "label": "SWARM (0/37)", "ratio": 1.32 },
	{ "id": "fusions",    "label": "FUSIONS",      "ratio": 0.84 },
]

const FONT_SZ_TITLE: int = 8
const FONT_SZ_BODY: int = 6

var _font: Font
var _title_font: Font
var _active_tab: int = DexTab.BASIN
var _active_era_filter: String = "all" # "all" | "triassic" | "jurassic" | "cretaceous" | "fusions" | "anomalies"
var _selected_id: String = ""
var _primal_form_mode: bool = false

var _era_tab_btns: Dictionary = {}
var _anomalies_tab_btn: Button = null
var _counters_label: Label
var _list_box: VBoxContainer
var _list_btn_by_id: Dictionary = {}
var _list_row_colors: Dictionary = {}
var _spotlight_stage: _PaleodexSpotlightPedestal = null
var _detail_sprite: TextureRect
var _detail_shiny_vfx: ShinySparkleVFX = null
var _detail_ball_icon: TextureRect = null
var _detail_era_slot: HBoxContainer = null
var _detail_title: Label
var _detail_status_pill: PanelContainer = null
var _detail_status: Label
var _detail_types_row: HBoxContainer = null
var _detail_types: Label
var _detail_blurb: Label
var _detail_habitat_lbl: Label = null
var _detail_location_lbl: Label = null
var _detail_ability_lbl: Label = null
var _detail_evo: Label
var _bst_label: Label = null
var _stats_box: VBoxContainer
var _base_form_btn: Button = null
var _primal_form_btn: Button = null
var _change_sprite_btn: Button = null
var _shiny_toggle_btn: Button = null
var _play_cry_btn: Button = null
var _preview_shiny_mode: bool = false
var _selected_anomaly_variant: String = ""
var _selected_anomaly_species: String = ""
var _active_gallery: SpriteGalleryStrip = null


func _init(pixel_font: Font = null) -> void:
	_font = pixel_font
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	EpochMedalManager.dismiss_active_toast()
	PortedDexLoader.ensure_loaded()
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font()
	_build_ui()
	if not GameState.paleodex_updated.is_connected(_on_paleodex_updated):
		GameState.paleodex_updated.connect(_on_paleodex_updated)
	if not GameState.fusion_dex_registered.is_connected(_on_fusion_dex_registered):
		GameState.fusion_dex_registered.connect(_on_fusion_dex_registered)
	if GameState.has_signal("anomaly_dex_updated") and not GameState.anomaly_dex_updated.is_connected(_on_anomaly_dex_updated):
		GameState.anomaly_dex_updated.connect(_on_anomaly_dex_updated)
	_refresh_tab_buttons()
	_refresh_all()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	if GameState.paleodex_updated.is_connected(_on_paleodex_updated):
		GameState.paleodex_updated.disconnect(_on_paleodex_updated)
	if GameState.fusion_dex_registered.is_connected(_on_fusion_dex_registered):
		GameState.fusion_dex_registered.disconnect(_on_fusion_dex_registered)
	if GameState.has_signal("anomaly_dex_updated") and GameState.anomaly_dex_updated.is_connected(_on_anomaly_dex_updated):
		GameState.anomaly_dex_updated.disconnect(_on_anomaly_dex_updated)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_gallery):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				_cycle_era_tab(-1)
			elif k.keycode == KEY_E or k.keycode == KEY_TAB:
				get_viewport().set_input_as_handled()
				_cycle_era_tab(1)
			elif k.keycode == KEY_P:
				get_viewport().set_input_as_handled()
				set_primal_preview(not _primal_form_mode)
			elif k.keycode == KEY_S:
				if is_instance_valid(_change_sprite_btn) and not _change_sprite_btn.disabled:
					get_viewport().set_input_as_handled()
					open_sprite_gallery()
			elif k.keycode == KEY_C:
				get_viewport().set_input_as_handled()
				play_selected_cry()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				_cycle_era_tab(-1)
			elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				_cycle_era_tab(1)
			elif jb.button_index == JOY_BUTTON_Y:
				get_viewport().set_input_as_handled()
				play_selected_cry()
			elif jb.button_index == JOY_BUTTON_X:
				get_viewport().set_input_as_handled()
				set_primal_preview(not _primal_form_mode)


func _cycle_era_tab(dir: int) -> void:
	var order: Array[String] = ["all", "triassic", "jurassic", "cretaceous", "swarm", "fusions", "anomalies"]
	var cur := order.find(_active_era_filter)
	if cur < 0:
		cur = 0
	set_era_filter(order[posmod(cur + dir, order.size())])


func _on_paleodex_updated(_species_id: String, _entry: Dictionary) -> void:
	_refresh_all()


func _on_fusion_dex_registered(_fusion_key: String) -> void:
	if _active_tab == DexTab.FUSION:
		_refresh_all()


func _on_anomaly_dex_updated(_catalog_id: String, _entry: Dictionary) -> void:
	if _active_tab == DexTab.ANOMALIES:
		_refresh_all()


func get_active_tab() -> int:
	return _active_tab


func get_active_tab_name() -> String:
	return TAB_LABELS[clampi(_active_tab, 0, TAB_LABELS.size() - 1)]


func get_active_era_filter() -> String:
	return _active_era_filter


func set_era_filter(era_id: String) -> void:
	var clean := era_id.strip_edges().to_lower()
	_active_era_filter = clean
	if clean == "fusions":
		_active_tab = DexTab.FUSION
	elif clean == "anomalies":
		_active_tab = DexTab.ANOMALIES
	else:
		_active_tab = DexTab.BASIN
	_selected_id = ""
	_refresh_tab_buttons()
	_refresh_all()
	tab_changed.emit(get_active_tab_name())


func set_tab(tab_idx: int) -> void:
	var clamped := clampi(tab_idx, 0, TAB_LABELS.size() - 1)
	_active_tab = clamped
	match clamped:
		DexTab.FUSION:
			_active_era_filter = "fusions"
		DexTab.ANOMALIES:
			_active_era_filter = "anomalies"
		_:
			_active_era_filter = "all"
	_selected_id = ""
	_refresh_tab_buttons()
	_refresh_all()
	tab_changed.emit(get_active_tab_name())


func set_primal_preview(enabled: bool) -> void:
	_primal_form_mode = enabled
	_refresh_form_toggle_buttons()
	if _active_tab == DexTab.FUSION:
		if not _selected_id.is_empty():
			_select_fusion_entry(_selected_id)
	elif _active_tab != DexTab.ANOMALIES and not _selected_id.is_empty():
		_select_species(_selected_id, false)


func _refresh_form_toggle_buttons() -> void:
	if is_instance_valid(_base_form_btn):
		_style_compact_button(_base_form_btn, not _primal_form_mode, 4, 2, 1)
	if is_instance_valid(_primal_form_btn):
		_style_compact_button(_primal_form_btn, _primal_form_mode, 4, 2, 1)
	if is_instance_valid(_spotlight_stage):
		_spotlight_stage.primal_mode = _primal_form_mode
		_spotlight_stage.queue_redraw()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "PaleodexCarvedBasaltRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.82)

	var vp_size := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(384, 240)
	var panel_w := minf(460.0, maxf(374.0, vp_size.x - 10.0))
	var panel_h := minf(272.0, maxf(232.0, vp_size.y - 8.0))
	var list_w := minf(150.0, maxf(132.0, panel_w * 0.355))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "PaleodexBasaltFrame"
	panel.custom_minimum_size = Vector2(panel_w, panel_h)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(6, 5, true))
	center.add_child(panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 2)
	panel.add_child(main_vbox)

	# 1. Carved-Basalt Header Row
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 5)
	main_vbox.add_child(header_row)

	var hdr_ball := TextureRect.new()
	hdr_ball.texture = PokeBallDatabase.get_ball_icon("poke_ball", 10, false)
	hdr_ball.custom_minimum_size = Vector2(10.0, 10.0)
	hdr_ball.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdr_ball.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr_ball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header_row.add_child(hdr_ball)

	var title := Label.new()
	title.text = "KINDLE ISLES PALEODEX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(title, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	header_row.add_child(title)

	var count_pill := PanelContainer.new()
	count_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	count_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
	header_row.add_child(count_pill)

	_counters_label = Label.new()
	_counters_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counters_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_counters_label, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	count_pill.add_child(_counters_label)

	# 2. Top Era Filter Tabs Row — all 6 full untruncated labels (ALL..ANOMALIES) at integer 6px
	var tab_row := HBoxContainer.new()
	tab_row.name = "DexEraTabBar"
	tab_row.add_theme_constant_override("separation", 2)
	main_vbox.add_child(tab_row)

	_era_tab_btns.clear()
	for tdef in ERA_TAB_DEFS:
		var tid := str(tdef["id"])
		var tb := _make_button(str(tdef["label"]), FONT_SZ_BODY)
		tb.name = "DexEraTab_%s" % tid.to_upper()
		tb.clip_text = false
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.size_flags_stretch_ratio = float(tdef.get("ratio", 1.0))
		tb.pressed.connect(set_era_filter.bind(tid))
		tab_row.add_child(tb)
		_era_tab_btns[tid] = tb

	_anomalies_tab_btn = _make_button("ANOMALIES", FONT_SZ_BODY)
	_anomalies_tab_btn.name = "DexEraTab_ANOMALIES"
	_anomalies_tab_btn.clip_text = false
	_anomalies_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anomalies_tab_btn.size_flags_stretch_ratio = 1.24
	_anomalies_tab_btn.tooltip_text = "Rare & Exclusive Anomaly Variants"
	_anomalies_tab_btn.pressed.connect(set_era_filter.bind("anomalies"))
	tab_row.add_child(_anomalies_tab_btn)

	# 3. Main Split Body: Left Scrollable Species Roster | Right Detail Scanner Panel
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 4)
	main_vbox.add_child(body_hbox)

	# Left Column — Recessed Scrollable Species Roster + Beveled Bronze Scrollbar
	var list_panel := PanelContainer.new()
	list_panel.name = "PaleodexSpeciesListTray"
	list_panel.custom_minimum_size = Vector2(list_w, 0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(3, 3, MesozoicUIStyle.COL_BRONZE_DIM))
	body_hbox.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	list_panel.add_child(scroll)
	DexArt.apply_bronze_scrollbar(scroll)

	var list_margin := MarginContainer.new()
	list_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_margin.add_theme_constant_override("margin_right", 2)
	scroll.add_child(list_margin)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 2)
	list_margin.add_child(_list_box)

	# Right Column — Carved-Basalt Specimen Scanner
	var detail_panel := PanelContainer.new()
	detail_panel.name = "PaleodexDetailPanel"
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 3, MesozoicUIStyle.COL_BRONZE_BORDER))
	body_hbox.add_child(detail_panel)

	var detail_vbox := VBoxContainer.new()
	detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_vbox.add_theme_constant_override("separation", 3)
	detail_panel.add_child(detail_vbox)

	# Top Specimen Header: Habitat Diorama + Carved-Stone Pedestal (Left) | Identity + Controls (Right)
	var top_detail_hbox := HBoxContainer.new()
	top_detail_hbox.add_theme_constant_override("separation", 5)
	detail_vbox.add_child(top_detail_hbox)

	var sprite_frame := PanelContainer.new()
	sprite_frame.name = "DexPortraitShowcaseFrame"
	sprite_frame.custom_minimum_size = Vector2(60.0, 60.0)
	sprite_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sprite_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 3.0, 3.0, 3.0, 3.0))
	top_detail_hbox.add_child(sprite_frame)

	var stage_stack := Control.new()
	stage_stack.custom_minimum_size = Vector2(54.0, 54.0)
	stage_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_stack.clip_contents = true
	stage_stack.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_frame.add_child(stage_stack)

	_spotlight_stage = _PaleodexSpotlightPedestal.new()
	_spotlight_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spotlight_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spotlight_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_stack.add_child(_spotlight_stage)

	_detail_sprite = TextureRect.new()
	_detail_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_sprite.offset_left = 3.0
	_detail_sprite.offset_right = -3.0
	_detail_sprite.offset_top = 1.0
	_detail_sprite.offset_bottom = -7.0
	_detail_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_stack.add_child(_detail_sprite)

	_detail_shiny_vfx = ShinySparkleVFX.new()
	_detail_shiny_vfx.name = "DexDetailShinySparkleVFX"
	_detail_shiny_vfx.z_index = 2
	_detail_shiny_vfx.scale = Vector2(0.58, 0.58)
	stage_stack.add_child(_detail_shiny_vfx)
	if _detail_shiny_vfx.has_method("set_ring_emission"):
		_detail_shiny_vfx.set_ring_emission(34.0, 44.0)
	else:
		_detail_shiny_vfx.set_emission_extents(Vector2(36.0, 32.0))
	_detail_shiny_vfx.position = Vector2(27.0, 27.0)
	stage_stack.resized.connect(func() -> void:
		if is_instance_valid(_detail_shiny_vfx):
			_detail_shiny_vfx.position = stage_stack.size * 0.5
	)

	var head_vbox := VBoxContainer.new()
	head_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_vbox.add_theme_constant_override("separation", 2)
	top_detail_hbox.add_child(head_vbox)

	# Identity Row: Caught Ball + #001 SPECIES + Beveled Era Pill (TRIASSIC)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 3)
	head_vbox.add_child(title_row)

	_detail_ball_icon = TextureRect.new()
	_detail_ball_icon.name = "DexDetailCaughtBall"
	_detail_ball_icon.custom_minimum_size = Vector2(9.0, 9.0)
	_detail_ball_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_ball_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_ball_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_ball_icon.visible = false
	title_row.add_child(_detail_ball_icon)

	_detail_title = Label.new()
	_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_title.clip_text = true
	_style_label(_detail_title, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	title_row.add_child(_detail_title)

	_detail_era_slot = HBoxContainer.new()
	_detail_era_slot.name = "DexEraBadgeSlot"
	_detail_era_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_era_slot.add_theme_constant_override("separation", 2)
	title_row.add_child(_detail_era_slot)

	# Type Pills (with elemental pixel icons) + Beveled Status Pill (CAUGHT / SEEN)
	var type_status_row := HBoxContainer.new()
	type_status_row.add_theme_constant_override("separation", 4)
	head_vbox.add_child(type_status_row)

	_detail_types_row = HBoxContainer.new()
	_detail_types_row.name = "DexTypePillsRow"
	_detail_types_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_types_row.add_theme_constant_override("separation", 3)
	type_status_row.add_child(_detail_types_row)

	_detail_types = Label.new()
	_detail_types.visible = false
	_style_label(_detail_types, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	type_status_row.add_child(_detail_types)

	var type_spacer := Control.new()
	type_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_status_row.add_child(type_spacer)

	_detail_status_pill = PanelContainer.new()
	_detail_status_pill.name = "DexStatusBadgePill"
	_detail_status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_status_pill.add_theme_stylebox_override("panel", _make_beveled_pill_style(Color("#241C11"), MesozoicUIStyle.COL_BRONZE_LIGHT))
	type_status_row.add_child(_detail_status_pill)

	_detail_status = Label.new()
	_detail_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_label(_detail_status, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	_detail_status_pill.add_child(_detail_status)

	# BASE / PRIMAL Form Toggle Row
	var form_row := HBoxContainer.new()
	form_row.name = "DexBasePrimalToggleRow"
	form_row.add_theme_constant_override("separation", 3)
	head_vbox.add_child(form_row)

	_base_form_btn = _make_button("BASE", FONT_SZ_BODY)
	_base_form_btn.name = "DexBaseFormButton"
	_base_form_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_form_btn.pressed.connect(set_primal_preview.bind(false))
	form_row.add_child(_base_form_btn)

	_primal_form_btn = _make_button("PRIMAL", FONT_SZ_BODY)
	_primal_form_btn.name = "DexPrimalFormButton"
	_primal_form_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primal_form_btn.pressed.connect(set_primal_preview.bind(true))
	form_row.add_child(_primal_form_btn)

	# Action Micro-Row with Crisp Pixel Icons: [C] CRY | [S] SPRITE | SHINY
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 3)
	head_vbox.add_child(btn_row)

	_play_cry_btn = _make_button("[C] CRY", FONT_SZ_BODY)
	_play_cry_btn.name = "DexPlayCryButton"
	_play_cry_btn.icon = DexArt.get_cry_speaker_icon()
	_play_cry_btn.expand_icon = false
	_play_cry_btn.add_theme_constant_override("h_separation", 3)
	_play_cry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_cry_btn.size_flags_stretch_ratio = 0.94
	_style_compact_button(_play_cry_btn, true, 6, 1)
	_play_cry_btn.pressed.connect(play_selected_cry)
	btn_row.add_child(_play_cry_btn)

	_change_sprite_btn = _make_button("[S] SPRITE", FONT_SZ_BODY)
	_change_sprite_btn.name = "DexChangeSpriteButton"
	_change_sprite_btn.icon = DexArt.get_sprite_spark_icon()
	_change_sprite_btn.expand_icon = false
	_change_sprite_btn.add_theme_constant_override("h_separation", 3)
	_change_sprite_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_change_sprite_btn.size_flags_stretch_ratio = 1.16
	_style_compact_button(_change_sprite_btn, false, 6, 1)
	_change_sprite_btn.pressed.connect(func() -> void: open_sprite_gallery())
	btn_row.add_child(_change_sprite_btn)

	_shiny_toggle_btn = _make_button("SHINY", FONT_SZ_BODY)
	_shiny_toggle_btn.name = "DexShinyToggleButton"
	_shiny_toggle_btn.icon = DexArt.get_shiny_star_icon(false, false)
	_shiny_toggle_btn.expand_icon = false
	_shiny_toggle_btn.add_theme_constant_override("h_separation", 3)
	_shiny_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shiny_toggle_btn.size_flags_stretch_ratio = 0.90
	_style_compact_button(_shiny_toggle_btn, false, 6, 1)
	_shiny_toggle_btn.disabled = true
	_shiny_toggle_btn.pressed.connect(toggle_shiny_preview)
	btn_row.add_child(_shiny_toggle_btn)

	# Middle Section: Segmented Combat Metrics Box
	var stats_frame := PanelContainer.new()
	stats_frame.name = "PaleodexSegmentedStatsBox"
	stats_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stats_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 3.0, 6.0, 3.0))
	detail_vbox.add_child(stats_frame)

	var stats_outer := VBoxContainer.new()
	stats_outer.add_theme_constant_override("separation", 1)
	stats_frame.add_child(stats_outer)

	var stats_hdr := HBoxContainer.new()
	stats_outer.add_child(stats_hdr)

	var stats_title := Label.new()
	stats_title.text = "COMBAT METRICS"
	stats_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(stats_title, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, true)
	stats_hdr.add_child(stats_title)

	_bst_label = Label.new()
	_bst_label.text = "BST ---"
	_bst_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_bst_label, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	stats_hdr.add_child(_bst_label)

	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 1)
	stats_outer.add_child(_stats_box)

	# Bottom Section: Enriched EXPEDITION FIELD NOTES (Blurb + HABITAT + ABILITY + EVO)
	var lore_frame := PanelContainer.new()
	lore_frame.name = "PaleodexLoreBox"
	lore_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lore_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lore_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 2.0, 6.0, 2.0))
	detail_vbox.add_child(lore_frame)

	var lore_vb := VBoxContainer.new()
	lore_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lore_vb.add_theme_constant_override("separation", 1)
	lore_frame.add_child(lore_vb)

	var lore_hdr := Label.new()
	lore_hdr.text = "EXPEDITION FIELD NOTES"
	_style_label(lore_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	lore_vb.add_child(lore_hdr)

	_detail_blurb = Label.new()
	_detail_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_blurb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_detail_blurb, 5, MesozoicUIStyle.COL_CREAM_TEXT, false)
	lore_vb.add_child(_detail_blurb)

	# Structured HABITAT & ABILITY field-dossier strip (fills the vertical space cleanly!)
	var meta_strip := PanelContainer.new()
	meta_strip.name = "DexFieldMetaStrip"
	meta_strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	meta_strip.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.5, 5.0, 1.5))
	lore_vb.add_child(meta_strip)

	var meta_vb := VBoxContainer.new()
	meta_vb.add_theme_constant_override("separation", 1)
	meta_strip.add_child(meta_vb)

	_detail_habitat_lbl = Label.new()
	_detail_habitat_lbl.visible = false
	_detail_habitat_lbl.clip_text = true
	_style_label(_detail_habitat_lbl, 5, Color("#DECAA4"), false)
	meta_vb.add_child(_detail_habitat_lbl)

	_detail_location_lbl = Label.new()
	_detail_location_lbl.name = "PaleodexWhereToCatchLabel"
	_detail_location_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_location_lbl.max_lines_visible = 2
	_detail_location_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_detail_location_lbl, 5, Color("#7CE8D8"), false)
	meta_vb.add_child(_detail_location_lbl)

	_detail_ability_lbl = Label.new()
	_detail_ability_lbl.clip_text = true
	_style_label(_detail_ability_lbl, 5, Color("#A8D8EC"), false)
	meta_vb.add_child(_detail_ability_lbl)

	_detail_evo = Label.new()
	_detail_evo.clip_text = true
	_style_label(_detail_evo, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	lore_vb.add_child(_detail_evo)

	# 4. Footer Controls Strip (strict integer 6px typography)
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 5)
	main_vbox.add_child(foot_row)

	var foot_hint := Label.new()
	foot_hint.text = "[Q/E] ERA · [P] PRIMAL · [C] CRY · [S] SPRITE · [ESC] CLOSE"
	foot_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(foot_hint, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	foot_row.add_child(foot_hint)

	var close_btn := _make_button("CLOSE", FONT_SZ_BODY)
	close_btn.custom_minimum_size = Vector2(46.0, 12.0)
	MesozoicUIStyle.style_bronze_button(close_btn, _font, FONT_SZ_BODY, false, true)
	close_btn.pressed.connect(func() -> void: closed.emit())
	foot_row.add_child(close_btn)

	_refresh_form_toggle_buttons()


func _make_beveled_pill_style(_bg: Color, _border: Color, pad_top: float = 2.0, pad_bottom: float = 1.0) -> StyleBoxTexture:
	return MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, pad_top, 4.0, pad_bottom)


func _style_compact_button(btn: Button, active: bool, pad_h: int = 3, pad_top: int = 2, pad_bottom: int = -1) -> void:
	if not is_instance_valid(btn):
		return
	var pb := pad_top if pad_bottom < 0 else pad_bottom
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f: Font = _title_font if (active and _title_font != null) else _font
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	var ph := float(maxi(3, pad_h))
	var pt := float(maxi(1, pad_top))
	var pbot := float(maxi(1, pb))
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if active else "plaque_slate_row", ph, pt, ph, pbot))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if active else "plaque_slate_hover", ph, pt, ph, pbot))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", ph, pt, ph, pbot))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", ph, pt, ph, pbot))
	btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", ph, pt, ph, pbot))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if active else MesozoicUIStyle.COL_CREAM_TEXT)
	btn.add_theme_color_override("font_hover_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_focus_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#6B6458"))


func _refresh_tab_buttons() -> void:
	var swarm_caught := TyranidSpeciesDB.get_caught_swarm_count(GameState.paleodex) if GameState != null else 0
	for tid in _era_tab_btns.keys():
		var tb := _era_tab_btns[tid] as Button
		if is_instance_valid(tb):
			if str(tid) == "swarm":
				tb.text = "SWARM (%d/%d)" % [swarm_caught, TyranidSpeciesDB.TOTAL_BIOFORMS]
				tb.tooltip_text = "Operation Synapse — Swarm Expansion (%d/%d Caught)" % [swarm_caught, TyranidSpeciesDB.TOTAL_BIOFORMS]
			_style_compact_button(tb, _active_era_filter == str(tid), 3, 3, 1)
	if is_instance_valid(_anomalies_tab_btn):
		_style_compact_button(_anomalies_tab_btn, _active_era_filter == "anomalies", 3, 3, 1)


func _resolve_caught_ball_for_species(species_id: String) -> String:
	var sp := species_id.strip_edges().to_lower()
	for mon in GameState.party:
		if str(mon.get("species_id", "")).strip_edges().to_lower() == sp:
			return str(mon.get("caught_ball_id", "poke_ball"))
	for mon in GameState.storage_box:
		if str(mon.get("species_id", "")).strip_edges().to_lower() == sp:
			return str(mon.get("caught_ball_id", "poke_ball"))
	return "poke_ball"


func _set_era_badge(era_tag: String) -> void:
	if not is_instance_valid(_detail_era_slot):
		return
	for ch in _detail_era_slot.get_children():
		_detail_era_slot.remove_child(ch)
		ch.queue_free()
	var clean := era_tag.strip_edges()
	if clean.is_empty():
		return
	var era_col: Color = MesozoicUIStyle.ERA_COLORS.get(clean, MesozoicUIStyle.COL_AMBER_GOLD) as Color
	var pill := PanelContainer.new()
	pill.name = "EraBadgePill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Matching beveled bronze/basalt border with subtle era accent tint inside
	var bg := Color("#1A1714").lerp(era_col.darkened(0.68), 0.55)
	var bd := MesozoicUIStyle.COL_BRONZE_LIGHT.lerp(era_col, 0.35)
	pill.add_theme_stylebox_override("panel", _make_beveled_pill_style(bg, bd, 2.0, 1.0))
	var lbl := Label.new()
	lbl.text = clean.to_upper()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(lbl, FONT_SZ_BODY, era_col.lightened(0.36), true)
	pill.add_child(lbl)
	_detail_era_slot.add_child(pill)


func _set_status_badge(status_text: String, accent_kind: String) -> void:
	if is_instance_valid(_detail_status):
		_detail_status.text = status_text
	if not is_instance_valid(_detail_status_pill):
		return
	var bg := Color("#1A1714")
	var bd := MesozoicUIStyle.COL_BRONZE_BORDER
	var tc := MesozoicUIStyle.COL_AMBER_BRIGHT
	match accent_kind:
		"caught":
			bg = Color("#241C11")
			bd = MesozoicUIStyle.COL_AMBER_GOLD
			tc = MesozoicUIStyle.COL_AMBER_BRIGHT
		"primal":
			bg = Color("#2C1610")
			bd = Color("#F06834")
			tc = Color("#FFE094")
		"seen":
			bg = Color("#181A22")
			bd = MesozoicUIStyle.COL_BRONZE_LIGHT
			tc = MesozoicUIStyle.COL_CREAM_TEXT
		"fusion":
			bg = Color("#16212C")
			bd = Color("#62B8DC")
			tc = Color("#C8F2FF")
		_:
			bg = Color("#131419")
			bd = Color("#4B4034")
			tc = Color("#8A8070")
	_detail_status_pill.add_theme_stylebox_override("panel", _make_beveled_pill_style(bg, bd))
	if is_instance_valid(_detail_status):
		_detail_status.add_theme_color_override("font_color", tc)


func _set_type_pills(raw_types: Array) -> void:
	if not is_instance_valid(_detail_types_row):
		return
	for ch in _detail_types_row.get_children():
		_detail_types_row.remove_child(ch)
		ch.queue_free()
	var parts := PackedStringArray()
	for t in raw_types:
		var t_str := str(t).strip_edges()
		if t_str.is_empty():
			continue
		parts.append(t_str.to_upper())
		var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, MoveDatabase.TYPE_COLORS.get(t_str.capitalize(), Color("#8C6239"))) as Color
		var pill := PanelContainer.new()
		pill.name = "TypeBadgePill_%s" % t_str.to_upper()
		pill.add_theme_stylebox_override("panel", _make_beveled_pill_style(t_col.darkened(0.42), t_col.lightened(0.22), 1.0, 1.0))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 3)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pill.add_child(hb)

		var ico := TextureRect.new()
		ico.texture = DexArt.get_type_icon(t_str)
		ico.custom_minimum_size = Vector2(8.0, 8.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(ico)

		# +1px top offset compensates for OpenType font descender slack so ALL-CAPS text sits dead-center
		var lbl_wrap := MarginContainer.new()
		lbl_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl_wrap.add_theme_constant_override("margin_top", 1)
		lbl_wrap.add_theme_constant_override("margin_bottom", 0)
		lbl_wrap.add_theme_constant_override("margin_left", 0)
		lbl_wrap.add_theme_constant_override("margin_right", 0)
		hb.add_child(lbl_wrap)

		var lbl := Label.new()
		lbl.text = t_str.to_upper()
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_label(lbl, FONT_SZ_BODY, Color("#FFF9EE"), true)
		lbl_wrap.add_child(lbl)
		_detail_types_row.add_child(pill)
	_detail_types.text = "TYPE: %s" % (" / ".join(parts) if not parts.is_empty() else "???")


static func get_where_to_catch(species_id: String, fallback: String = "Kindle Isles") -> String:
	var key := species_id.strip_edges().to_lower()
	var field_location := preload("res://systems/field_species.gd").location(key)
	if not field_location.is_empty():
		return field_location
	if _locations_cache.is_empty() and FileAccess.file_exists(POKEMON_LOCATIONS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(POKEMON_LOCATIONS_PATH))
		if parsed is Dictionary:
			_locations_cache = parsed as Dictionary
	if not key.is_empty():
		if TyranidSpeciesDB.is_tyranid(key):
			var thab := str(TyranidSpeciesDB.build_species_base_entry(key).get("habitat", "")).strip_edges()
			if not thab.is_empty():
				return thab
		if _locations_cache.has(key):
			var loc := str(_locations_cache[key]).strip_edges()
			if not loc.is_empty():
				return loc
		if GameState != null and GameState.has_method("get_pokemon_location"):
			var gs_loc := str(GameState.get_pokemon_location(key)).strip_edges()
			if not gs_loc.is_empty():
				return gs_loc
	return fallback


func _set_field_meta(habitat_text: String, ability_text: String, where_to_catch_text: String = "") -> void:
	if is_instance_valid(_detail_habitat_lbl):
		_detail_habitat_lbl.text = "HABITAT: %s" % habitat_text
	if is_instance_valid(_detail_location_lbl):
		var loc_str := where_to_catch_text if not where_to_catch_text.is_empty() else habitat_text
		_detail_location_lbl.text = "Where to Catch: %s" % loc_str
	if is_instance_valid(_detail_ability_lbl):
		_detail_ability_lbl.text = "ABILITY: %s" % ability_text


func _format_species_abilities_line(species_id: String, is_caught: bool) -> String:
	if not is_caught:
		return "??? (Catch to unlock)"
	var std_abs := GameState.get_species_standard_abilities(species_id)
	var ha := GameState.get_species_hidden_ability(species_id)
	var names: PackedStringArray = PackedStringArray()
	for ab in std_abs:
		var fmt := DexArt.format_ability_name(ab)
		if not fmt.is_empty() and not names.has(fmt):
			names.append(fmt)
	var base_str := " / ".join(names) if not names.is_empty() else "Adaptive Instinct"
	var ha_fmt := DexArt.format_ability_name(ha)
	if not ha_fmt.is_empty() and not names.has(ha_fmt):
		return "%s · HA: %s" % [base_str, ha_fmt]
	return base_str


func _build_evolution_chain_text(species_id: String, is_caught: bool) -> String:
	var sp := species_id.strip_edges().to_lower()
	if sp == AmbreeEvolutionDB.BASE_SPECIES_ID:
		return (
			"EVO: ANCESTOR POKEMON -> 18 LINEAGES (STONES, ITEMS, TIME, FRIENDSHIP & CALDERA)"
			if is_caught else
			"EVO: AMBREE -> 18 BRANCHING LINEAGES"
		)
	if AmbreeEvolutionDB.is_ambree_evolution(sp):
		var a_entry := AmbreeEvolutionDB.get_entry(sp)
		var cond := str(a_entry.get("condition", "")).strip_edges()
		var dname := str(a_entry.get("display_name", sp.capitalize())).to_upper()
		if is_caught and not cond.is_empty():
			return "EVO: AMBREE -> %s (%s)" % [dname, cond.to_upper()]
		return "EVO: AMBREE -> %s" % dname
	var pre_id := ""
	var pre_lv := 0
	for k in GameState.SPECIES_EVOLUTIONS.keys():
		var ev: Dictionary = GameState.SPECIES_EVOLUTIONS[k] as Dictionary
		if str(ev.get("to_species", "")).strip_edges().to_lower() == sp:
			pre_id = str(k)
			pre_lv = int(ev.get("level", 16))
			break
	var parts: PackedStringArray = PackedStringArray()
	if not pre_id.is_empty():
		parts.append("%s (Lv.%d)" % [pre_id.to_upper(), pre_lv])
	parts.append(sp.to_upper())
	if TyranidSpeciesDB.is_tyranid(sp):
		var evo_txt := TyranidSpeciesDB.get_evolution_summary_text(sp)
		return ("EVO: %s" % evo_txt.to_upper()) if is_caught else "EVO: ???"
	if OtterLineSpeciesDB.is_otter_line(sp):
		var oe := OtterLineSpeciesDB.build_species_base_entry(sp)
		var ot_evo := str(oe.get("evolution_summary", "")).strip_edges()
		if not ot_evo.is_empty():
			return ("EVO: %s" % ot_evo.to_upper()) if is_caught else "EVO: ???"
	var cur := sp
	var guard := 0
	while GameState.SPECIES_EVOLUTIONS.has(cur) and guard < 3:
		guard += 1
		var evo: Dictionary = GameState.SPECIES_EVOLUTIONS[cur] as Dictionary
		var nxt_id := str(evo.get("to_species", "")).strip_edges().to_lower()
		var nxt_name := str(evo.get("display_name", nxt_id.capitalize())).to_upper() if is_caught else "???"
		parts.append("Lv.%d %s" % [int(evo.get("level", 16)), nxt_name])
		cur = nxt_id
	if parts.size() <= 1:
		return "EVO: STANDALONE / APEX STAGE" if is_caught else "EVO: ???"
	return "EVO: " + " -> ".join(parts)


func _get_active_catalog() -> Array[Dictionary]:
	if _active_tab == DexTab.NATIONAL:
		return GameState.get_national_paleodex_catalog()
	var base_cat := GameState.get_basin_paleodex_catalog()
	if _active_era_filter == "swarm":
		var swarm_list: Array[Dictionary] = []
		for spec in base_cat:
			if bool(spec.get("is_swarm_expansion", false)) or TyranidSpeciesDB.is_tyranid(str(spec.get("id", ""))):
				swarm_list.append(spec)
		return swarm_list
	if _active_era_filter in ["triassic", "jurassic", "cretaceous"]:
		var filtered: Array[Dictionary] = []
		for spec in base_cat:
			var sp_id := str(spec.get("id", ""))
			var era := str(spec.get("era_tag", GameState.get_species_era(sp_id))).strip_edges().to_lower()
			if era == _active_era_filter:
				filtered.append(spec)
		return filtered
	return base_cat


func _refresh_all() -> void:
	_refresh_tab_buttons()
	for child in _list_box.get_children():
		child.queue_free()
	_list_btn_by_id.clear()
	_list_row_colors.clear()

	if _active_tab == DexTab.FUSION:
		_refresh_fusion_dex_tab()
		return
	if _active_tab == DexTab.ANOMALIES:
		_refresh_anomalies_tab()
		return

	var catalog := _get_active_catalog()
	var total := catalog.size()
	var seen_cnt := 0
	var caught_cnt := 0
	var shiny_cnt := 0
	for spec in catalog:
		var e := GameState.get_paleodex_entry(str(spec["id"]))
		if bool(e["seen"]):
			seen_cnt += 1
		if bool(e["caught"]):
			caught_cnt += 1
		if bool(e["shiny"]):
			shiny_cnt += 1

	_counters_label.text = "SEEN %d/%d · CAUGHT %d/%d · ★ %d" % [
		seen_cnt, total, caught_cnt, total, shiny_cnt,
	]

	var first_btn: Button = null
	var valid_selected := false
	for spec in catalog:
		var sp_id := str(spec["id"])
		var dex_no := int(spec["dex_no"])
		var entry := GameState.get_paleodex_entry(sp_id)
		var is_seen := bool(entry["seen"])
		var is_caught := bool(entry["caught"])
		var is_shiny := bool(entry["shiny"])
		var is_ported := bool(spec.get("is_ported", false))

		var label_name := str(spec["name"]).to_upper() if is_seen else "???"
		var shiny_mark := " ★" if is_shiny else ""
		var prefix := "N#" if is_ported else "#"

		var btn := _make_button("%s%03d %s%s" % [prefix, dex_no, label_name, shiny_mark], FONT_SZ_BODY)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.expand_icon = false
		btn.add_theme_constant_override("h_separation", 4)
		btn.add_theme_constant_override("icon_max_width", 9)
		# Fixed-width 9x9 icon on EVERY row so #001-#027 numbers align vertically!
		if is_caught:
			btn.icon = PokeBallDatabase.get_ball_icon(_resolve_caught_ball_for_species(sp_id), 9, false)
		elif is_seen:
			btn.icon = DexArt.get_seen_ball_outline_icon()
		else:
			btn.icon = DexArt.get_unknown_dashed_icon()

		var txt_col := MesozoicUIStyle.COL_CREAM_TEXT
		if is_shiny:
			txt_col = MesozoicUIStyle.COL_AMBER_BRIGHT
		elif not is_seen:
			txt_col = Color("#6E675C")
		elif not is_caught:
			txt_col = Color("#B8AE9A")
		elif is_ported:
			txt_col = Color("#A6DCF0")
		_list_row_colors[sp_id] = txt_col
		_style_list_row_button(btn, false, txt_col)

		btn.pressed.connect(_select_species.bind(sp_id, true))
		btn.focus_entered.connect(func() -> void:
			if _selected_id != sp_id:
				_select_species(sp_id, false)
		)
		_list_box.add_child(btn)
		_list_btn_by_id[sp_id] = btn

		if first_btn == null:
			first_btn = btn
		if _selected_id == sp_id:
			valid_selected = true
		if _selected_id == "":
			_selected_id = sp_id
			valid_selected = true

	if not valid_selected and not catalog.is_empty():
		_selected_id = str(catalog[0]["id"])
	if _selected_id != "":
		_select_species(_selected_id, false)
	if first_btn:
		first_btn.grab_focus()


func _style_list_row_button(btn: Button, active: bool, base_text_col: Color) -> void:
	if not is_instance_valid(btn):
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f: Font = _title_font if (active and _title_font != null) else _font
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if active else "plaque_slate_row", 4.0, 2.0, 4.0, 2.0))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if active else "plaque_slate_hover", 4.0, 2.0, 4.0, 2.0))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if active else base_text_col)
	btn.add_theme_color_override("font_hover_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_focus_color", MesozoicUIStyle.COL_AMBER_BRIGHT)


func _highlight_selected_row(active_key: String) -> void:
	for k in _list_btn_by_id.keys():
		var b := _list_btn_by_id[k] as Button
		if is_instance_valid(b):
			var is_act := (str(k) == active_key)
			var base_col: Color = _list_row_colors.get(k, MesozoicUIStyle.COL_CREAM_TEXT) as Color
			_style_list_row_button(b, is_act, base_col)
			if is_act and b.is_visible_in_tree() and not b.has_focus():
				b.grab_focus()


func _refresh_fusion_dex_tab() -> void:
	var entries := GameState.get_fusion_dex_entries()
	var keys := entries.keys()
	keys.sort()
	_counters_label.text = "FUSIONS REGISTERED: %d" % keys.size()

	if keys.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No DNA Fusions recorded yet.\nUse a Resonance Splicer to splice two species!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(empty_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
		_list_box.add_child(empty_lbl)
		if _detail_sprite != null:
			_detail_sprite.texture = null
			_detail_sprite.material = null
		if is_instance_valid(_spotlight_stage):
			_spotlight_stage.set_theme_context("unknown", "Fusion", false)
		_detail_title.text = "FUSION ARCHIVE"
		_set_era_badge("FUSION")
		_set_status_badge("0 REGISTERED", "locked")
		_set_type_pills([])
		_detail_blurb.text = "Combine two creatures with a Resonance Splicer to register custom & procedural hybrid sprites."
		_set_field_meta("Resonance Splicer Lab", "Inherits either parent's Ability", "Fuse Crucible / Resonance Splicer")
		_detail_evo.text = "EVO: DNA HYBRID"
		if is_instance_valid(_bst_label):
			_bst_label.text = "BST ---"
		if is_instance_valid(_change_sprite_btn):
			_change_sprite_btn.disabled = true
		for child in _stats_box.get_children():
			child.queue_free()
		return

	var first_btn: Button = null
	for raw_k in keys:
		var fkey := str(raw_k)
		var fdata: Dictionary = entries[fkey] as Dictionary
		var h_id := str(fdata.get("head_id", ""))
		var b_id := str(fdata.get("body_id", ""))
		var is_shiny := bool(fdata.get("shiny", false))
		var has_custom := FusionSpriteBuilder.has_custom_fusion_sprite(h_id, b_id)
		var btn := _make_button("%s + %s%s" % [h_id.to_upper(), b_id.to_upper(), " ★" if is_shiny else ""], FONT_SZ_BODY)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.icon = DexArt.get_fusion_row_icon(has_custom)
		btn.expand_icon = false
		btn.add_theme_constant_override("h_separation", 4)
		btn.add_theme_constant_override("icon_max_width", 9)
		var row_col := MesozoicUIStyle.COL_AMBER_BRIGHT if is_shiny else MesozoicUIStyle.COL_CREAM_TEXT
		_list_row_colors[fkey] = row_col
		_style_list_row_button(btn, false, row_col)
		btn.pressed.connect(_select_fusion_entry.bind(fkey))
		_list_box.add_child(btn)
		_list_btn_by_id[fkey] = btn
		if first_btn == null:
			first_btn = btn
		if _selected_id == "":
			_selected_id = fkey

	if _selected_id != "" and entries.has(_selected_id):
		_select_fusion_entry(_selected_id)
	elif not keys.is_empty():
		_select_fusion_entry(str(keys[0]))
	if first_btn:
		first_btn.grab_focus()


func get_anomaly_tab_entry_count() -> int:
	return AnomalyVariantDB.ANOMALY_CATALOG.size()


func play_selected_cry() -> Dictionary:
	if _active_tab == DexTab.ANOMALIES and not _selected_anomaly_species.is_empty():
		if AnomalyAudioManager != null:
			var p := AnomalyAudioManager.play_anomaly_cry(_selected_anomaly_species, _selected_anomaly_variant)
			var ev := AnomalyAudioManager.last_audio_event.duplicate(true)
			ev["played"] = (p != null)
			return ev
	if not _selected_id.is_empty() and AudioManager != null:
		AudioManager.play_cry(_selected_id, 1.0)
		return { "played": true, "mode": "standard", "species_id": _selected_id }
	return { "played": false, "mode": "none" }


func _refresh_anomalies_tab() -> void:
	var catalog := AnomalyVariantDB.get_catalog_entries()
	var seen_cnt := 0
	var caught_cnt := 0
	var purified_cnt := 0
	for cat in catalog:
		var cid := str(cat.get("catalog_id", ""))
		var e: Dictionary = GameState.anomaly_dex.get(cid, {}) as Dictionary
		if bool(e.get("seen", false)):
			seen_cnt += 1
		if bool(e.get("caught", false)):
			caught_cnt += 1
		if bool(e.get("purified", false)):
			purified_cnt += 1
	_counters_label.text = "ANOMALIES %d/%d · CAUGHT %d · PURIFIED %d" % [seen_cnt, catalog.size(), caught_cnt, purified_cnt]

	var first_btn: Button = null
	for cat in catalog:
		var cid := str(cat.get("catalog_id", ""))
		var v_id := str(cat.get("variant", ""))
		var e: Dictionary = GameState.anomaly_dex.get(cid, {}) as Dictionary
		var is_seen := bool(e.get("seen", false))
		var title_s := str(cat.get("title", cid.to_upper())) if is_seen else ("??? [%s]" % AnomalyVariantDB.get_badge_text(v_id))
		var btn := _make_button(title_s, FONT_SZ_BODY)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.icon = DexArt.get_anomaly_row_icon(is_seen)
		btn.expand_icon = false
		btn.add_theme_constant_override("h_separation", 4)
		btn.add_theme_constant_override("icon_max_width", 9)
		var row_col := Color("#D8B8FF") if is_seen else Color("#6E675C")
		_list_row_colors[cid] = row_col
		_style_list_row_button(btn, false, row_col)
		btn.pressed.connect(_select_anomaly_entry.bind(cid))
		_list_box.add_child(btn)
		_list_btn_by_id[cid] = btn
		if first_btn == null:
			first_btn = btn
		if _selected_id == "":
			_selected_id = cid

	if not _selected_id.is_empty():
		_select_anomaly_entry(_selected_id)
	if first_btn:
		first_btn.grab_focus()


func _select_anomaly_entry(catalog_id: String) -> void:
	_selected_id = catalog_id
	_highlight_selected_row(catalog_id)
	var cat: Dictionary = {}
	for item in AnomalyVariantDB.get_catalog_entries():
		if str(item.get("catalog_id", "")) == catalog_id:
			cat = item
			break
	if cat.is_empty():
		return
	var sp_id := str(cat.get("species_id", "kindlony"))
	var v_id := str(cat.get("variant", ""))
	_selected_anomaly_species = sp_id
	_selected_anomaly_variant = v_id
	var e: Dictionary = GameState.anomaly_dex.get(catalog_id, {}) as Dictionary
	var is_seen := bool(e.get("seen", false))
	var is_caught := bool(e.get("caught", false))
	var has_trophy := GameState.anomaly_trophies.has(catalog_id)

	var preview_mon := {
		"species_id": sp_id,
		"is_fused": false,
		"anomaly_variant": v_id,
		"is_shiny": false,
	}
	var is_leg_anom := GameState.is_legendary_species(sp_id)
	var show_anom_color := is_caught if is_leg_anom else is_seen
	FusionSpriteBuilder.apply_creature_visual(_detail_sprite, preview_mon)
	if not show_anom_color:
		_detail_sprite.material = null
		_detail_sprite.modulate = Color(0.02, 0.03, 0.05, 0.96)
	else:
		_detail_sprite.modulate = Color.WHITE
		SpriteIdleAnimator.apply_to_canvas_item(_detail_sprite, preview_mon)
	if is_instance_valid(_spotlight_stage):
		_spotlight_stage.set_theme_context("anomaly" if show_anom_color else "unknown", "Anomaly", show_anom_color)
	if is_instance_valid(_detail_ball_icon):
		_detail_ball_icon.visible = is_caught
		if is_caught:
			_detail_ball_icon.texture = PokeBallDatabase.get_ball_icon("poke_ball", 9, false)
	_set_era_badge(AnomalyVariantDB.get_badge_text(v_id))
	_detail_title.text = str(cat.get("title", sp_id.to_upper())).to_upper() if is_seen else "UNDISCOVERED ANOMALY"
	var st_parts: Array[String] = ["CAUGHT" if is_caught else ("SEEN" if is_seen else "LOCKED")]
	if has_trophy:
		st_parts.append("TROPHY")
	_set_status_badge(" · ".join(st_parts), "caught" if is_caught else ("seen" if is_seen else "locked"))
	var spec := GameState.get_species_data(sp_id)
	var types_arr: Array = spec.get("types", []) as Array
	_set_type_pills(types_arr if is_seen else [])
	_detail_blurb.text = str(cat.get("lore", "Rare Meso-Anomaly variant.")) if is_seen else "Encounter this Anomaly in the Kindle Isles to unlock field data."
	_set_field_meta(
		"Anomaly Rift / " + DexArt.get_species_habitat(sp_id, types_arr, "Anomaly") if is_seen else "???",
		_format_species_abilities_line(sp_id, is_seen),
		get_where_to_catch(sp_id, "Chrono-Rift / Anomaly Outbreaks")
	)
	_detail_evo.text = "VARIANT: %s" % AnomalyVariantDB.get_badge_text(v_id)
	_populate_segmented_stats(spec.get("base_stats", {}) as Dictionary, AnomalyVariantDB.get_stat_multipliers(v_id))


func _select_fusion_entry(fusion_key: String) -> void:
	_selected_id = fusion_key
	_highlight_selected_row(fusion_key)
	var entries := GameState.get_fusion_dex_entries()
	if not entries.has(fusion_key):
		return
	var fdata: Dictionary = entries[fusion_key] as Dictionary
	var h_id := str(fdata.get("head_id", ""))
	var b_id := str(fdata.get("body_id", ""))
	var is_shiny := bool(fdata.get("shiny", false))

	var preview_mon := PostgameEncounterManager.create_fused_creature(h_id, b_id, 75, is_shiny, false)
	preview_mon["selected_sprite_key"] = GameState.get_preferred_species_sprite(fusion_key)
	var vis := FusionSpriteBuilder.apply_creature_visual(_detail_sprite, preview_mon)
	if _primal_form_mode and is_instance_valid(_detail_sprite):
		CombatJuice.apply_2d_combat_shader(_detail_sprite, 0.78, true)
	elif is_instance_valid(_detail_sprite):
		SpriteIdleAnimator.apply_to_canvas_item(_detail_sprite, preview_mon)
	if is_instance_valid(_detail_shiny_vfx):
		_detail_shiny_vfx.set_ambient_active(is_shiny)
		if is_shiny:
			_detail_shiny_vfx.play_entry_burst()
	var is_custom := bool(vis.get("is_custom_sprite", false))
	var f_types: Array = preview_mon.get("types", []) as Array
	if is_instance_valid(_spotlight_stage):
		var primary_t := str(f_types[0]).to_lower() if not f_types.is_empty() else "dragon"
		_spotlight_stage.set_theme_context(primary_t, "Fusion", true)
	if is_instance_valid(_change_sprite_btn):
		_change_sprite_btn.disabled = false
	if is_instance_valid(_detail_ball_icon):
		_detail_ball_icon.visible = false
	_set_era_badge("FUSION")
	var h_dex := int(fdata.get("head_dex_id", PortedDexLoader.get_dex_id_for_species(h_id)))
	var b_dex := int(fdata.get("body_dex_id", PortedDexLoader.get_dex_id_for_species(b_id)))
	_detail_title.text = "%s × %s" % [h_id.to_upper(), b_id.to_upper()]
	var f_st := ("PRIMAL" if _primal_form_mode else ("CUSTOM" if is_custom else "SPLICED")) + (" ★" if is_shiny else "")
	_set_status_badge(f_st, "primal" if _primal_form_mode else "fusion")
	_set_type_pills(f_types)
	_detail_blurb.text = "Head: %s (#%d) | Body: %s (#%d). Spliced via Resonance DNA synthesis." % [
		h_id.capitalize(), h_dex, b_id.capitalize(), b_dex,
	]
	var f_abs := GameState.get_creature_standard_abilities(preview_mon)
	var f_ab_names := PackedStringArray()
	for ab in f_abs:
		var fm := DexArt.format_ability_name(ab)
		if not fm.is_empty() and not f_ab_names.has(fm):
			f_ab_names.append(fm)
	_set_field_meta(
		"Resonance Splicer / Fusion Region",
		" / ".join(f_ab_names) if not f_ab_names.is_empty() else "Hybrid Resonance",
		"Fuse Crucible / Resonance Splicer"
	)
	_detail_evo.text = "EVO: DNA HYBRID"
	_populate_segmented_stats(preview_mon.get("base_stats", {}) as Dictionary, _get_form_stat_mults())


func toggle_shiny_preview() -> void:
	if _selected_id.is_empty():
		return
	var entry := GameState.get_paleodex_entry(_selected_id)
	var is_caught := bool(entry.get("caught", false))
	var is_seen := bool(entry.get("seen", false))
	if not bool(entry.get("shiny", false)) or (GameState.is_legendary_species(_selected_id) and not is_caught):
		return
	_preview_shiny_mode = not _preview_shiny_mode
	_apply_paleodex_preview_sprite(_selected_id, is_seen, _preview_shiny_mode, is_caught)
	if is_instance_valid(_shiny_toggle_btn):
		_shiny_toggle_btn.text = "SHINY: ON" if _preview_shiny_mode else "SHINY"
		_shiny_toggle_btn.icon = DexArt.get_shiny_star_icon(true, _preview_shiny_mode)
		_style_compact_button(_shiny_toggle_btn, _preview_shiny_mode, 4, 1)


func _apply_paleodex_preview_sprite(species_id: String, is_seen: bool, show_shiny: bool, is_caught: bool = true) -> void:
	if _detail_sprite == null:
		return
	var is_leg := GameState.is_legendary_species(species_id)
	var reveal_color := is_caught if is_leg else is_seen
	var primal_fid := ""
	if reveal_color and _primal_form_mode and OriginalLegendariesDB.has_primal_form(species_id):
		primal_fid = str(OriginalLegendariesDB.get_entry(species_id).get("primal_form_id", ""))
	var preview_dict := {
		"species_id": species_id,
		"current_form_id": primal_fid,
		"is_fused": false,
		"is_shiny": show_shiny and reveal_color,
		"selected_sprite_key": GameState.get_preferred_species_sprite(species_id),
	}
	FusionSpriteBuilder.apply_creature_visual(_detail_sprite, preview_dict)
	if not reveal_color:
		# Classic mystery silhouette: ALL Legendaries stay silhouetted until actually CAUGHT!
		_detail_sprite.material = null
		_detail_sprite.modulate = Color(0.02, 0.03, 0.05, 0.96)
	elif _primal_form_mode and not show_shiny and primal_fid.is_empty():
		CombatJuice.apply_2d_combat_shader(_detail_sprite, 0.80, true)
		_detail_sprite.modulate = Color(1.06, 0.98, 0.92, 1.0)
	else:
		_detail_sprite.modulate = Color.WHITE
		SpriteIdleAnimator.apply_to_canvas_item(_detail_sprite, preview_dict)
	if is_instance_valid(_detail_shiny_vfx):
		var sh_on := reveal_color and show_shiny
		_detail_shiny_vfx.set_ambient_active(sh_on)
		if sh_on:
			_detail_shiny_vfx.play_entry_burst()


func _get_form_stat_mults() -> Dictionary:
	if _primal_form_mode:
		return { "hp": 1.0, "atk": 1.15, "def": 1.10, "sp_atk": 1.15, "sp_def": 1.10, "spd": 1.15 }
	return { "hp": 1.0, "atk": 1.0, "def": 1.0, "sp_atk": 1.0, "sp_def": 1.0, "spd": 1.0 }


func _populate_segmented_stats(stats: Dictionary, mults: Dictionary) -> void:
	for child in _stats_box.get_children():
		child.queue_free()
	var stat_order: Array = [
		["HP", "hp", Color("#4CE07A")],
		["ATK", "atk", Color("#F06852")],
		["DEF", "def", Color("#F4B642")],
		["SPA", "sp_atk", Color("#56B8FF")],
		["SPD", "sp_def", Color("#A886F6")],
		["SPE", "spd", Color("#4CE6D8")],
	]
	var bst_total := 0
	for row_def in stat_order:
		var skey := str(row_def[1])
		var raw_v := int(stats.get(skey, 0))
		var adj_v := int(round(float(raw_v) * float(mults.get(skey, 1.0))))
		bst_total += adj_v
		_stats_box.add_child(_make_stat_bar(str(row_def[0]), adj_v, row_def[2] as Color))
	if is_instance_valid(_bst_label):
		_bst_label.text = ("PRIMAL BST %d" if _primal_form_mode else "BASE BST %d") % bst_total


func _select_species(species_id: String, play_audio: bool = true) -> void:
	_selected_id = species_id
	_highlight_selected_row(species_id)

	var spec: Dictionary = {}
	for item in _get_active_catalog():
		if str(item["id"]) == species_id:
			spec = item
			break
	if spec.is_empty():
		return

	var entry := GameState.get_paleodex_entry(species_id)
	var is_seen := bool(entry["seen"])
	var is_caught := bool(entry["caught"])
	var is_shiny := bool(entry["shiny"])
	var is_leg_sp := GameState.is_legendary_species(species_id)
	var reveal_sp := is_caught if is_leg_sp else is_seen
	_preview_shiny_mode = is_shiny and reveal_sp
	if play_audio and is_seen and AudioManager != null:
		AudioManager.play_cry(species_id, 1.0)

	_apply_paleodex_preview_sprite(species_id, is_seen, _preview_shiny_mode, is_caught)
	if is_instance_valid(_change_sprite_btn):
		_change_sprite_btn.disabled = not reveal_sp
	if is_instance_valid(_shiny_toggle_btn):
		var shiny_enabled := reveal_sp and is_shiny
		_shiny_toggle_btn.disabled = not shiny_enabled
		_shiny_toggle_btn.text = ("SHINY: ON" if _preview_shiny_mode else "SHINY") if shiny_enabled else "SHINY"
		_shiny_toggle_btn.icon = DexArt.get_shiny_star_icon(shiny_enabled, shiny_enabled and _preview_shiny_mode)
		_style_compact_button(_shiny_toggle_btn, shiny_enabled and _preview_shiny_mode, 4, 1)

	for child in _stats_box.get_children():
		child.queue_free()

	var era_str := str(spec.get("era_tag", GameState.get_species_era(species_id)))
	var types_arr: Array = spec.get("types", []) as Array
	var primary_type := str(types_arr[0]).strip_edges().to_lower() if not types_arr.is_empty() else "normal"

	if not is_seen:
		if is_instance_valid(_spotlight_stage):
			_spotlight_stage.set_theme_context("unknown", era_str, false)
		if is_instance_valid(_detail_ball_icon):
			_detail_ball_icon.visible = false
		_set_era_badge(era_str)
		_detail_title.text = "#%03d ???" % int(spec["dex_no"])
		_set_status_badge("UNDISCOVERED", "locked")
		_set_type_pills([])
		_detail_blurb.text = "Encounter this species across the Kindle Isles to register its Paleodex field dossier."
		_set_field_meta(
			"??? (Uncharted Territory)",
			"???",
			get_where_to_catch(species_id, "Uncharted Territory")
		)
		_detail_evo.text = "EVO: ???"
		if is_instance_valid(_bst_label):
			_bst_label.text = "BST ---"
		return

	if is_instance_valid(_spotlight_stage):
		_spotlight_stage.set_theme_context(primary_type if reveal_sp else "unknown", era_str, reveal_sp)
	if is_instance_valid(_detail_ball_icon):
		_detail_ball_icon.visible = is_caught
		if is_caught:
			_detail_ball_icon.texture = PokeBallDatabase.get_ball_icon(_resolve_caught_ball_for_species(species_id), 9, false)
	_set_era_badge(era_str)
	_detail_title.text = "#%03d %s%s" % [int(spec["dex_no"]), "★ " if is_shiny else "", str(spec["name"]).to_upper()]
	var st_tag := "PRIMAL" if _primal_form_mode else ("CAUGHT" if is_caught else "SEEN")
	if is_shiny:
		st_tag += " ★"
	_set_status_badge(st_tag, "primal" if _primal_form_mode else ("caught" if is_caught else "seen"))
	_set_type_pills(types_arr)
	_detail_blurb.text = str(spec.get("blurb", "")) if is_caught else "Catch this species to unlock full field notes and combat metrics."
	var fallback_hab := DexArt.get_species_habitat(species_id, types_arr, era_str)
	_set_field_meta(
		fallback_hab,
		_format_species_abilities_line(species_id, is_caught),
		get_where_to_catch(species_id, fallback_hab)
	)
	var sp_class := str(spec.get("species", "")).strip_edges()
	var sig_item := str(spec.get("signature_item", "")).strip_edges()
	if is_caught and not sp_class.is_empty() and not sig_item.is_empty():
		_detail_evo.text = "%s · ITEM: %s" % [sp_class.to_upper(), sig_item.to_upper()]
	else:
		_detail_evo.text = _build_evolution_chain_text(species_id, is_caught)

	if is_caught and spec.has("base_stats"):
		_populate_segmented_stats(spec["base_stats"] as Dictionary, _get_form_stat_mults())
	elif is_instance_valid(_bst_label):
		_bst_label.text = "BST ???"


func open_sprite_gallery() -> SpriteGalleryStrip:
	if is_instance_valid(_active_gallery) or _selected_id.is_empty():
		return _active_gallery

	var target_key := _selected_id.strip_edges().to_lower()
	var preview_creature: Dictionary = {}
	var title_str := ""
	if _active_tab == DexTab.FUSION:
		var entries := GameState.get_fusion_dex_entries()
		if not entries.has(target_key):
			return null
		var fdata: Dictionary = entries[target_key] as Dictionary
		var h_id := str(fdata.get("head_id", ""))
		var b_id := str(fdata.get("body_id", ""))
		preview_creature = {
			"is_fused": true,
			"head_species_id": h_id,
			"body_species_id": b_id,
			"head_id": h_id,
			"body_id": b_id,
			"is_shiny": bool(fdata.get("shiny", false)),
			"selected_sprite_key": GameState.get_preferred_species_sprite(target_key),
		}
		title_str = "DEFAULT SPRITE — %s × %s" % [h_id.to_upper(), b_id.to_upper()]
	else:
		var entry := GameState.get_paleodex_entry(target_key)
		if not bool(entry.get("seen", false)) or (GameState.is_legendary_species(target_key) and not bool(entry.get("caught", false))):
			return null
		preview_creature = {
			"species_id": target_key,
			"is_fused": false,
			"is_shiny": bool(entry.get("shiny", false)),
			"selected_sprite_key": GameState.get_preferred_species_sprite(target_key),
		}
		title_str = "DEFAULT SPRITE — %s" % target_key.to_upper()

	var strip := SpriteGalleryStrip.new()
	strip.setup(preview_creature, true, title_str, _font)
	strip.include_owned()
	strip.sprite_selected.connect(func(sprite_key: String, _opt: Dictionary, _as_def: bool) -> void:
		GameState.set_preferred_species_sprite(target_key, sprite_key, false)
		if _active_tab == DexTab.FUSION:
			_select_fusion_entry(target_key)
		else:
			_select_species(target_key, false)
		preferred_sprite_selected.emit(target_key, sprite_key)
	)
	strip.closed.connect(func() -> void:
		if _active_gallery == strip:
			_active_gallery = null
	)
	_active_gallery = strip
	add_child(strip)
	return strip


func _make_stat_bar(stat_label: String, value: int, fill_color: Color) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)

	var lbl := Label.new()
	lbl.text = "%-3s" % stat_label
	lbl.custom_minimum_size = Vector2(20.0, 0.0)
	_style_label(lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	hbox.add_child(lbl)

	var seg_bar := _SegmentedStatBar.new()
	seg_bar.stat_value = value
	seg_bar.max_stat = 160
	seg_bar.fill_color = fill_color
	seg_bar.custom_minimum_size = Vector2(68.0, 5.0)
	seg_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(seg_bar)

	var val_lbl := Label.new()
	val_lbl.text = "%3d" % value
	val_lbl.custom_minimum_size = Vector2(18.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(val_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if _primal_form_mode else MesozoicUIStyle.COL_CREAM_TEXT, false)
	hbox.add_child(val_lbl)
	return hbox


func _make_button(text: String, font_sz: int = FONT_SZ_BODY) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	MesozoicUIStyle.style_bronze_button(btn, _font, font_sz, false)
	return btn


func _style_label(lbl: Label, sz: int, color: Color, bold: bool = false) -> void:
	var f: Font = _title_font if (bold and _title_font != null) else _font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", color)


# ==============================================================================
# PORTRAIT HABITAT DIORAMA & CARVED-STONE PEDESTAL + SEGMENTED STAT BAR
# ==============================================================================

class _PaleodexSpotlightPedestal extends Control:
	## Era/Habitat pixel-art diorama backdrop, ambient radial glow, drifting particles,
	## and sculpted carved-stone & bronze museum pedestal for the Paleodex specimen stage.
	var primal_mode: bool = false
	var primary_type: String = "fire"
	var era_tag: String = "Triassic"
	var discovered: bool = true

	func set_theme_context(p_type: String, p_era: String, p_discovered: bool) -> void:
		primary_type = p_type.strip_edges().to_lower()
		era_tag = p_era.strip_edges()
		discovered = p_discovered
		queue_redraw()

	func _get_biome_palette() -> Dictionary:
		if not discovered or primary_type == "unknown":
			return {
				"sky_top": Color("#0B0C11"),
				"sky_mid": Color("#11131B"),
				"sky_low": Color("#171923"),
				"ridge": Color("#0D0E14"),
				"horizon": Color("#2A2C38"),
				"glow": Color("#5A627A"),
				"mote": Color("#7E88A4"),
				"kind": "cavern",
			}
		if primal_mode:
			return {
				"sky_top": Color("#180A0A"),
				"sky_mid": Color("#32120E"),
				"sky_low": Color("#561E12"),
				"ridge": Color("#1C0C0C"),
				"horizon": Color("#E8581E"),
				"glow": Color("#FF7424"),
				"mote": Color("#FFE08A"),
				"kind": "volcano",
			}
		match primary_type:
			"fire":
				return {
					"sky_top": Color("#140B0C"),
					"sky_mid": Color("#281310"),
					"sky_low": Color("#461D12"),
					"ridge": Color("#1A0F0E"),
					"horizon": Color("#D45018"),
					"glow": Color("#F48A28"),
					"mote": Color("#FFD670"),
					"kind": "volcano",
				}
			"water":
				return {
					"sky_top": Color("#0A1524"),
					"sky_mid": Color("#112842"),
					"sky_low": Color("#1A4060"),
					"ridge": Color("#0D1D30"),
					"horizon": Color("#38A0C8"),
					"glow": Color("#4CC4EC"),
					"mote": Color("#B8F2FF"),
					"kind": "reef",
				}
			"ice":
				return {
					"sky_top": Color("#0E1826"),
					"sky_mid": Color("#1A304A"),
					"sky_low": Color("#284D70"),
					"ridge": Color("#132438"),
					"horizon": Color("#7AD4F4"),
					"glow": Color("#9EE8FF"),
					"mote": Color("#FFFFFF"),
					"kind": "reef",
				}
			"grass", "bug":
				return {
					"sky_top": Color("#0B1710"),
					"sky_mid": Color("#142C1C"),
					"sky_low": Color("#204426"),
					"ridge": Color("#0E2013"),
					"horizon": Color("#64B84A"),
					"glow": Color("#86DE64"),
					"mote": Color("#E4FF9E"),
					"kind": "canopy",
				}
			"electric", "flying":
				return {
					"sky_top": Color("#101424"),
					"sky_mid": Color("#1B2440"),
					"sky_low": Color("#283658"),
					"ridge": Color("#13182A"),
					"horizon": Color("#E8B42E"),
					"glow": Color("#78C4F8"),
					"mote": Color("#FFF294"),
					"kind": "spire",
				}
			"rock", "ground", "steel":
				return {
					"sky_top": Color("#15110E"),
					"sky_mid": Color("#281F17"),
					"sky_low": Color("#3F2E1E"),
					"ridge": Color("#1D1611"),
					"horizon": Color("#C88A3C"),
					"glow": Color("#E8A440"),
					"mote": Color("#FFE296"),
					"kind": "quarry",
				}
			"dragon", "dark", "ghost", "anomaly", "poison":
				return {
					"sky_top": Color("#140D1C"),
					"sky_mid": Color("#261638"),
					"sky_low": Color("#3C1E50"),
					"ridge": Color("#180F24"),
					"horizon": Color("#B056E0"),
					"glow": Color("#D478FF"),
					"mote": Color("#F6D4FF"),
					"kind": "spire",
				}
			_:
				return {
					"sky_top": Color("#14120F"),
					"sky_mid": Color("#241E16"),
					"sky_low": Color("#362A1C"),
					"ridge": Color("#1A1510"),
					"horizon": Color("#C89042"),
					"glow": Color("#F0B04C"),
					"mote": Color("#FFE6A0"),
					"kind": "quarry",
				}

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 16.0 or h < 16.0:
			return
		var cx := floorf(w * 0.5)
		var pal := _get_biome_palette()
		var sky_top: Color = pal["sky_top"] as Color
		var sky_mid: Color = pal["sky_mid"] as Color
		var sky_low: Color = pal["sky_low"] as Color
		var ridge: Color = pal["ridge"] as Color
		var horizon: Color = pal["horizon"] as Color
		var glow_col: Color = pal["glow"] as Color
		var mote_col: Color = pal["mote"] as Color
		var kind: String = str(pal["kind"])

		# 1. Stepped Pixel-Art Habitat Sky / Cavern Gradient
		draw_rect(Rect2(0.0, 0.0, w, h), sky_top)
		draw_rect(Rect2(0.0, floorf(h * 0.28), w, floorf(h * 0.34)), sky_mid)
		draw_rect(Rect2(0.0, floorf(h * 0.56), w, h - floorf(h * 0.56)), sky_low)

		# 2. Biome Silhouette Details (Cavern Stalactites / Caldera Peaks / Canopy Fronds / Reef Spires)
		if kind == "volcano" or kind == "quarry":
			# Upper cavern stalactite rim
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, 0.0), Vector2(w, 0.0),
				Vector2(w, 9.0), Vector2(w - 8.0, 5.0), Vector2(w - 15.0, 10.0),
				Vector2(cx + 5.0, 4.0), Vector2(cx - 6.0, 7.0),
				Vector2(12.0, 4.0), Vector2(6.0, 9.0), Vector2(0.0, 6.0),
			]), Color(ridge.r * 0.72, ridge.g * 0.72, ridge.b * 0.72, 1.0))
			# Distant jagged volcanic caldera ridge
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, h - 10.0), Vector2(0.0, h * 0.62),
				Vector2(10.0, h * 0.48), Vector2(18.0, h * 0.56),
				Vector2(cx - 2.0, h * 0.44), Vector2(cx + 8.0, h * 0.54),
				Vector2(w - 10.0, h * 0.46), Vector2(w, h * 0.58), Vector2(w, h - 10.0),
			]), ridge)
			# Subtle molten magma vein / amber seam along horizon base
			draw_line(Vector2(2.0, h - 14.0), Vector2(15.0, h - 16.0), Color(horizon.r, horizon.g, horizon.b, 0.55), 1.0)
			draw_line(Vector2(w - 16.0, h - 15.0), Vector2(w - 2.0, h - 13.0), Color(horizon.r, horizon.g, horizon.b, 0.55), 1.0)
		elif kind == "reef":
			# Diagonal underwater caustic shafts
			draw_colored_polygon(PackedVector2Array([
				Vector2(6.0, 0.0), Vector2(16.0, 0.0), Vector2(26.0, h - 10.0), Vector2(16.0, h - 10.0),
			]), Color(glow_col.r, glow_col.g, glow_col.b, 0.08))
			draw_colored_polygon(PackedVector2Array([
				Vector2(w - 20.0, 0.0), Vector2(w - 12.0, 0.0), Vector2(w - 4.0, h - 10.0), Vector2(w - 12.0, h - 10.0),
			]), Color(glow_col.r, glow_col.g, glow_col.b, 0.07))
			# Distant trench coral / ice spires
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, h - 10.0), Vector2(0.0, h * 0.58), Vector2(9.0, h * 0.45),
				Vector2(15.0, h * 0.62), Vector2(w - 13.0, h * 0.58), Vector2(w - 7.0, h * 0.42),
				Vector2(w, h * 0.56), Vector2(w, h - 10.0),
			]), ridge)
		elif kind == "canopy":
			# Hanging prehistoric fern canopy edges + warm sunbeam
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - 8.0, 0.0), Vector2(cx + 8.0, 0.0), Vector2(cx + 18.0, h - 10.0), Vector2(cx - 18.0, h - 10.0),
			]), Color(glow_col.r, glow_col.g, glow_col.b, 0.09))
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, 0.0), Vector2(18.0, 0.0), Vector2(12.0, 7.0), Vector2(6.0, 12.0), Vector2(0.0, 15.0),
			]), ridge)
			draw_colored_polygon(PackedVector2Array([
				Vector2(w, 0.0), Vector2(w - 18.0, 0.0), Vector2(w - 12.0, 7.0), Vector2(w - 6.0, 12.0), Vector2(w, 15.0),
			]), ridge)
		else:
			# Jagged spire peaks
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, h - 10.0), Vector2(8.0, h * 0.44), Vector2(18.0, h * 0.60),
				Vector2(w - 16.0, h * 0.58), Vector2(w - 7.0, h * 0.40), Vector2(w, h - 10.0),
			]), ridge)

		# 3. Soft Ambient Backlight Glow Behind Specimen
		var glow_cy := floorf(h * 0.50)
		draw_circle(Vector2(cx, glow_cy), w * 0.42, Color(glow_col.r, glow_col.g, glow_col.b, 0.14 if not primal_mode else 0.24))
		draw_circle(Vector2(cx, glow_cy), w * 0.26, Color(glow_col.r, glow_col.g, glow_col.b, 0.20 if not primal_mode else 0.30))

		# Tiny drifting pixel embers / spores / bubbles (deterministic placement so zero flicker)
		if discovered:
			for mp: Vector2 in [
				Vector2(8.0, 12.0), Vector2(w - 9.0, 10.0), Vector2(12.0, 26.0),
				Vector2(w - 12.0, 22.0), Vector2(6.0, 36.0), Vector2(w - 7.0, 34.0),
			]:
				draw_rect(Rect2(mp, Vector2(1.0, 1.0)), Color(mote_col.r, mote_col.g, mote_col.b, 0.80))
				draw_rect(Rect2(mp + Vector2(0.0, 1.0), Vector2(1.0, 1.0)), Color(glow_col.r, glow_col.g, glow_col.b, 0.35))

		# 4. Dark Cavern Ground Floor + Sculpted Carved-Stone & Bronze Museum Pedestal
		var floor_y := h - 12.0
		draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#111014"))
		draw_line(Vector2(0.0, floor_y), Vector2(w, floor_y), Color(horizon.r, horizon.g, horizon.b, 0.28), 1.0)

		var py := h - 11.0
		# Ground cast shadow beneath pedestal
		draw_rect(Rect2(cx - 21.0, py + 8.0, 42.0, 2.0), Color(0.0, 0.0, 0.0, 0.65))
		# Stepped Basalt Base Plinth (38x4)
		draw_rect(Rect2(cx - 19.0, py + 4.0, 38.0, 4.0), Color("#25201D"))
		draw_rect(Rect2(cx - 19.0, py + 4.0, 38.0, 1.0), Color("#463A30"))
		draw_rect(Rect2(cx + 8.0, py + 5.0, 11.0, 3.0), Color("#181514"))
		draw_rect(Rect2(cx - 19.0, py + 7.0, 38.0, 1.0), Color("#121012"))
		# Carved stone vertical flutes
		for gx in [-13.0, -6.0, 6.0, 13.0]:
			draw_line(Vector2(cx + gx, py + 4.0), Vector2(cx + gx, py + 8.0), Color("#151211"), 1.0)
		# Center hammered-bronze stud on pedestal front
		draw_rect(Rect2(cx - 2.0, py + 5.0, 4.0, 2.0), Color("#B87B32") if discovered else Color("#3E362E"))
		if discovered:
			draw_rect(Rect2(cx - 1.0, py + 5.0, 2.0, 1.0), Color("#FFE48E"))

		# Top Hammered-Bronze & Stone Showcase Platform (32x4)
		var rim_hi := Color("#FFE28A") if primal_mode else (Color("#D69E4E") if discovered else Color("#4C433B"))
		var rim_mid := Color("#A86022") if primal_mode else (Color("#6E4E2E") if discovered else Color("#2C2824"))
		draw_rect(Rect2(cx - 16.0, py, 32.0, 4.0), rim_mid)
		draw_rect(Rect2(cx - 15.0, py, 30.0, 1.0), rim_hi)
		draw_rect(Rect2(cx - 14.0, py + 1.0, 28.0, 2.0), Color("#2C241E") if discovered else Color("#19181C"))
		# Soft contact shadow right where the creature's feet stand
		draw_rect(Rect2(cx - 10.0, py + 1.0, 20.0, 2.0), Color(0.0, 0.0, 0.0, 0.48))

		# Subtle inner top shadow lip & corner bronze rivets framing the diorama viewport
		draw_rect(Rect2(0.0, 0.0, w, 1.0), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(0.0, 0.0, 1.0, h), Color(0.0, 0.0, 0.0, 0.45))


class _SegmentedStatBar extends Control:
	var stat_value: int = 60
	var max_stat: int = 160
	var fill_color: Color = Color("#4CE07A")
	var segments: int = 12

	func _draw() -> void:
		var gap := 1.0
		var seg_w := (size.x - gap * float(segments - 1)) / float(segments)
		var filled_f := clampf(float(stat_value) / float(maxi(1, max_stat)), 0.0, 1.0) * float(segments)
		var full_segs := int(floor(filled_f))
		var partial := filled_f - float(full_segs)
		for i in range(segments):
			var x := float(i) * (seg_w + gap)
			var r := Rect2(x, 0.0, seg_w, size.y)
			draw_rect(r, Color("#1A1B22"), true)
			draw_rect(r, Color("#3B3025"), false, 0.6)
			if i < full_segs:
				draw_rect(Rect2(x + 0.5, 0.5, maxf(1.0, seg_w - 1.0), size.y - 1.0), fill_color, true)
				draw_line(Vector2(x + 0.5, 1.0), Vector2(x + seg_w - 0.5, 1.0), fill_color.lightened(0.32), 1.0)
			elif i == full_segs and partial > 0.15:
				var pw := maxf(1.0, (seg_w - 1.0) * partial)
				draw_rect(Rect2(x + 0.5, 0.5, pw, size.y - 1.0), fill_color, true)

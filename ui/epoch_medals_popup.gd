class_name EpochMedalsPopup
extends CanvasLayer

## Kindle Isles Trophy Room & Epoch Medals Hall (res://ui/epoch_medals_popup.gd).
## Museum-grade prehistoric relic case featuring carved-basalt (#1A1B20), aged-bronze
## (#8C6239), and amber (#F4A236) framing:
##   - 8 handcrafted 24x24 pixel-art Apex Trial Crests with periodic metallic glint shader,
##     hover gleam + micro-lift, recessed dark-obsidian velvet niches, sculpted 3-tier
##     carved-bronze & stone pedestals, soft upward spotlight glows, and a diagonal
##     pixel-art glass-case reflection across the display bay.
##   - Locked slots feature recessed carved-stone sockets with faint engraved silhouettes.
##   - Dynamic engraved bronze nameplate displaying the selected crest's icon, Warden title,
##     inscription, and earned/locked stamp.
##   - Metallic ribbon accents on Battle Tower Streak milestones (7/14/21/50) & Extinction Survivor.
##   - Strict integer pixel font sizing (6px / 8px, variation_embolden=0.0) with zero kerning drift.

signal closed

const CrestArt := preload("res://ui/trophy_crest_art.gd")

const PRIMARY_TABS: Array[String] = ["apex_crests", "superboss_plaques", "shrine_plaques", "battle_tower", "medals"]
const LEGACY_MEDAL_TABS: Array[String] = ["all", "adventure", "battle", "fusion_extra"]

const SUPERBOSS_PLAQUE_DEFS: Array[Dictionary] = [
	{ "plaque_id": "plaque_superboss_red", "trainer_key": "red", "title": "RED · SUMMIT LEGEND", "relic_id": "summit_crest", "location": "Worldhearth Summit" },
	{ "plaque_id": "plaque_superboss_cynthia", "trainer_key": "cynthia", "title": "CYNTHIA · SINNOH MYTH", "relic_id": "sinnoh_mythic_slate", "location": "Tideglass Villa" },
	{ "plaque_id": "plaque_superboss_ash", "trainer_key": "ash", "title": "ASH · WORLD MONARCH", "relic_id": "monarchs_band", "location": "Amber Caldera Peak" },
	{ "plaque_id": "plaque_superboss_steven", "trainer_key": "steven", "title": "STEVEN · HOENN STONE", "relic_id": "meteorite_core", "location": "Obsidian Fossil Vault" },
	{ "plaque_id": "plaque_superboss_n", "trainer_key": "n", "title": "N · HERO OF IDEALS", "relic_id": "accord_prism", "location": "Cycad Spire Overlook" },
	{ "plaque_id": "plaque_superboss_blue", "trainer_key": "blue", "title": "BLUE · KANTO CHAMPION", "relic_id": "kanto_badge_case", "location": "Basalt Colosseum" },
	{ "plaque_id": "plaque_superboss_lance", "trainer_key": "lance", "title": "LANCE · DRAGON MASTER", "relic_id": "dragons_cape", "location": "Drakeperch Pinnacle" },
	{ "plaque_id": "plaque_grand_champion_seal", "trainer_key": "all_superbosses", "title": "GRAND CHAMPION SEAL", "relic_id": "grand_champions_seal", "location": "All 7 Superbosses" },
]

const COL_BG: Color = Color("#1A1B20")
const COL_CARD: Color = Color("#1F2027")
const COL_CARD_LOCKED: Color = Color("#131419")
const COL_AMBER: Color = Color("#F4A236")
const COL_CYAN: Color = Color("#FFE28A")

const ROMAN_NUMS: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

const FONT_SZ_TITLE: int = 8
const FONT_SZ_BODY: int = 6

@export var pixel_font: Font

var _title_font: Font = null
var _active_view: String = "apex_crests" # "apex_crests" | "battle_tower" | "medals"
var _active_medal_cat: String = "all"
var _selected_trial_idx: int = 0
var _primary_tab_btns: Dictionary = {}
var _plinth_entries: Array[Dictionary] = []

var _summary_lbl: Label = null
var _crests_grid: GridContainer = null
var _crests_view_box: Control = null
var _plaques_view_box: Control = null
var _plaques_grid: GridContainer = null
var _plaque_buttons: Dictionary = {}
var _shrine_plaques_view_box: Control = null
var _shrine_plaques_grid: GridContainer = null
var _shrine_plaque_buttons: Dictionary = {}
var _tower_view_box: VBoxContainer = null
var _medals_view_box: VBoxContainer = null
var _list_box: VBoxContainer = null

# Engraved Bronze Nameplate widgets
var _detail_panel: PanelContainer = null
var _detail_icon_rect: TextureRect = null
var _detail_title_lbl: Label = null
var _detail_lbl: Label = null
var _detail_stamp_panel: PanelContainer = null
var _detail_stamp_lbl: Label = null

# Bottom Milestone Strip widgets
var _tower_streak_lbl: Label = null
var _tower_pips_box: HBoxContainer = null
var _extinction_badge_lbl: Label = null
var _extinction_badge_panel: PanelContainer = null
var _extinction_icon_rect: TextureRect = null
var _extinction_ribbon_ctrl: Control = null
var _close_btn: Button = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	# Always build clean integer-aligned fonts (variation_embolden=0.0, spacing_glyph=0, spacing_space=1)
	pixel_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font()
	MesozoicUIStyle.push_modal_overlay(self)
	EpochMedalManager.evaluate_all_medals(false)
	_build_ui()
	_refresh_view()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				_cycle_tab(-1)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_E or k.keycode == KEY_TAB:
				_cycle_tab(1)
				get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				_cycle_tab(-1)
				get_viewport().set_input_as_handled()
			elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				_cycle_tab(1)
				get_viewport().set_input_as_handled()


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	else:
		BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func select_tab(tab_id: String) -> void:
	var key := tab_id.strip_edges().to_lower()
	if PRIMARY_TABS.has(key):
		_active_view = key
	elif LEGACY_MEDAL_TABS.has(key):
		_active_view = "medals"
		_active_medal_cat = key
	else:
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_view()


func _cycle_tab(dir: int) -> void:
	var idx := PRIMARY_TABS.find(_active_view)
	if idx < 0:
		idx = 0
	select_tab(PRIMARY_TABS[posmod(idx + dir, PRIMARY_TABS.size())])


func _build_ui() -> void:
	var root := Control.new()
	root.name = "TrophyRoomBasaltRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.82)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "TrophyRoomChamberFrame"
	panel.custom_minimum_size = Vector2(374.0, 232.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(6, 5, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	# 1. Header Row
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	vbox.add_child(header_row)

	var title_lbl := Label.new()
	title_lbl.text = "★ KINDLE ISLES TROPHY ROOM"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(title_lbl, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	header_row.add_child(title_lbl)

	var sum_pill := PanelContainer.new()
	sum_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#121318"), MesozoicUIStyle.COL_BRONZE_BORDER, 1, 2, 5, 1))
	header_row.add_child(sum_pill)

	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_summary_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_summary_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, false)
	sum_pill.add_child(_summary_lbl)

	# 2. Primary Tabs Bar (APEX CRESTS | BATTLE TOWER | EPOCH MEDALS)
	var tabs_row := HBoxContainer.new()
	tabs_row.name = "TrophyPrimaryTabBar"
	tabs_row.add_theme_constant_override("separation", 3)
	vbox.add_child(tabs_row)

	var tab_defs := [
		["apex_crests", "CRESTS"],
		["superboss_plaques", "LEGENDS"],
		["shrine_plaques", "SHRINES"],
		["battle_tower", "TOWER"],
		["medals", "MEDALS"],
	]
	for td in tab_defs:
		var tid := str(td[0])
		var tbtn := _make_button(str(td[1]), FONT_SZ_BODY)
		tbtn.name = "TrophyTab_%s" % tid.to_upper()
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.pressed.connect(select_tab.bind(tid))
		tabs_row.add_child(tbtn)
		_primary_tab_btns[tid] = tbtn

	# 3. Main Showcase Vault (Museum Display Bay)
	var vault_tray := PanelContainer.new()
	vault_tray.name = "TrophyShowcaseVault"
	vault_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vault_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vault_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vault_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 3, MesozoicUIStyle.COL_BRONZE_BORDER))
	vbox.add_child(vault_tray)

	var vault_stack := Control.new()
	vault_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vault_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vault_stack.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vault_tray.add_child(vault_stack)

	# 3A. APEX CRESTS: Dedicated 2x4 Recessed Museum Relic Case + Glass Overlay
	_crests_view_box = Control.new()
	_crests_view_box.name = "ApexCrestsShowcaseView"
	_crests_view_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crests_view_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vault_stack.add_child(_crests_view_box)

	_crests_grid = GridContainer.new()
	_crests_grid.name = "ApexCrests2x4Grid"
	_crests_grid.columns = 4
	_crests_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crests_grid.add_theme_constant_override("h_separation", 4)
	_crests_grid.add_theme_constant_override("v_separation", 3)
	_crests_view_box.add_child(_crests_grid)

	# Subtle diagonal pixel-art museum glass-case sheen spanning the entire display bay
	var glass_overlay := _MuseumGlassCaseOverlay.new()
	glass_overlay.name = "MuseumGlassCaseOverlay"
	glass_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	glass_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glass_overlay.z_index = 6
	_crests_view_box.add_child(glass_overlay)

	# 3B. SUPERBOSS HALL OF LEGENDS PLAQUES (Auto-mounted 2x4 Carved Bronze Plaques)
	_plaques_view_box = Control.new()
	_plaques_view_box.name = "SuperbossPlaquesShowcaseView"
	_plaques_view_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plaques_view_box.visible = false
	_plaques_view_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vault_stack.add_child(_plaques_view_box)

	_plaques_grid = GridContainer.new()
	_plaques_grid.name = "SuperbossPlaques2x4Grid"
	_plaques_grid.columns = 4
	_plaques_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plaques_grid.add_theme_constant_override("h_separation", 4)
	_plaques_grid.add_theme_constant_override("v_separation", 4)
	_plaques_view_box.add_child(_plaques_grid)

	# 3B2. 13 ORIGINAL AMBER EPOCH LEGENDARY SHRINE PLAQUES (Scrollable Carved Bronze Grid)
	_shrine_plaques_view_box = VBoxContainer.new()
	_shrine_plaques_view_box.name = "OriginalLegendaryPlaquesShowcaseView"
	_shrine_plaques_view_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shrine_plaques_view_box.visible = false
	_shrine_plaques_view_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vault_stack.add_child(_shrine_plaques_view_box)

	var shrine_scroll := ScrollContainer.new()
	shrine_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shrine_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shrine_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(shrine_scroll)
	_shrine_plaques_view_box.add_child(shrine_scroll)

	_shrine_plaques_grid = GridContainer.new()
	_shrine_plaques_grid.name = "OriginalLegendaryPlaquesGrid"
	_shrine_plaques_grid.columns = 5
	_shrine_plaques_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shrine_plaques_grid.add_theme_constant_override("h_separation", 3)
	_shrine_plaques_grid.add_theme_constant_override("v_separation", 2)
	shrine_scroll.add_child(_shrine_plaques_grid)

	# 3C. BATTLE TOWER View (Sudden Death + Draft & Rental Cards + Anomaly Plaques)
	_tower_view_box = VBoxContainer.new()
	_tower_view_box.name = "BattleTowerShowcaseView"
	_tower_view_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tower_view_box.visible = false
	_tower_view_box.add_theme_constant_override("separation", 4)
	vault_stack.add_child(_tower_view_box)

	# 3C. EPOCH MEDALS Archive View
	_medals_view_box = VBoxContainer.new()
	_medals_view_box.name = "EpochMedalsArchiveView"
	_medals_view_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_medals_view_box.visible = false
	_medals_view_box.add_theme_constant_override("separation", 2)
	vault_stack.add_child(_medals_view_box)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	_medals_view_box.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 2)
	scroll.add_child(_list_box)

	# 4. Engraved Bronze Museum Nameplate (Selected Crest / Tower / Medal Plaque)
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "EngravedBronzeNameplate"
	_detail_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_panel.custom_minimum_size = Vector2(0.0, 24.0)
	_detail_panel.add_theme_stylebox_override("panel", _make_engraved_bronze_style(false))
	vbox.add_child(_detail_panel)

	var plaque_trim := _EngravedBronzePlaqueTrim.new()
	plaque_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
	plaque_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque_trim.z_index = 4
	_detail_panel.add_child(plaque_trim)

	var detail_hb := HBoxContainer.new()
	detail_hb.add_theme_constant_override("separation", 5)
	detail_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail_panel.add_child(detail_hb)

	# Selected crest mini-icon medallion socket
	var icon_socket := PanelContainer.new()
	icon_socket.custom_minimum_size = Vector2(18.0, 18.0)
	icon_socket.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_socket.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#0D0E12"), MesozoicUIStyle.COL_BRONZE_BORDER, 1, 2, 1, 1))
	detail_hb.add_child(icon_socket)

	_detail_icon_rect = TextureRect.new()
	_detail_icon_rect.custom_minimum_size = Vector2(14.0, 14.0)
	_detail_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_socket.add_child(_detail_icon_rect)

	var detail_txt_vb := VBoxContainer.new()
	detail_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_txt_vb.add_theme_constant_override("separation", 0)
	detail_hb.add_child(detail_txt_vb)

	_detail_title_lbl = Label.new()
	_detail_title_lbl.clip_text = true
	_style_label(_detail_title_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	detail_txt_vb.add_child(_detail_title_lbl)

	_detail_lbl = Label.new()
	_detail_lbl.clip_text = true
	_style_label(_detail_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	detail_txt_vb.add_child(_detail_lbl)

	# Dynamic Completion / Era Stamp Pill on the right of the bronze nameplate
	_detail_stamp_panel = PanelContainer.new()
	_detail_stamp_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#2D2010"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 4, 1))
	detail_hb.add_child(_detail_stamp_panel)

	_detail_stamp_lbl = Label.new()
	_detail_stamp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_stamp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_detail_stamp_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	_detail_stamp_panel.add_child(_detail_stamp_lbl)

	# 5. Permanent Bottom Milestone Strip: BATTLE TOWER STREAK & EXTINCTION SURVIVOR
	var milestone_row := HBoxContainer.new()
	milestone_row.name = "TrophyBottomMilestoneStrip"
	milestone_row.add_theme_constant_override("separation", 4)
	vbox.add_child(milestone_row)

	# Left Milestone Plaque: BATTLE TOWER STREAK with Metallic Ribbon Pips (7, 14, 21, 50)
	var streak_panel := PanelContainer.new()
	streak_panel.name = "BattleTowerStreakPlaque"
	streak_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	streak_panel.custom_minimum_size = Vector2(0.0, 24.0)
	streak_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#17151A"), MesozoicUIStyle.COL_BRONZE_BORDER, 1, 2, 7, 2))
	milestone_row.add_child(streak_panel)

	var streak_trim := _EngravedBronzePlaqueTrim.new()
	streak_trim.compact = true
	streak_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
	streak_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	streak_trim.z_index = 4
	streak_panel.add_child(streak_trim)

	var streak_hb := HBoxContainer.new()
	streak_hb.add_theme_constant_override("separation", 4)
	streak_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	streak_panel.add_child(streak_hb)

	var tower_icon_box := PanelContainer.new()
	tower_icon_box.custom_minimum_size = Vector2(16.0, 16.0)
	tower_icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tower_icon_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#0E0F14"), Color("#6C4E2C"), 1, 2, 1, 1))
	streak_hb.add_child(tower_icon_box)

	var tower_icon := TextureRect.new()
	tower_icon.texture = CrestArt.get_battle_tower_icon()
	tower_icon.custom_minimum_size = Vector2(12.0, 12.0)
	tower_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tower_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tower_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tower_icon_box.add_child(tower_icon)

	var st_vb := VBoxContainer.new()
	st_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st_vb.add_theme_constant_override("separation", 0)
	streak_hb.add_child(st_vb)

	var st_hdr := Label.new()
	st_hdr.text = "BATTLE TOWER STREAK"
	_style_label(st_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	st_vb.add_child(st_hdr)

	_tower_streak_lbl = Label.new()
	_tower_streak_lbl.text = "BEST: 0 WINS · BP 0"
	_style_label(_tower_streak_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	st_vb.add_child(_tower_streak_lbl)

	_tower_pips_box = HBoxContainer.new()
	_tower_pips_box.alignment = BoxContainer.ALIGNMENT_END
	_tower_pips_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tower_pips_box.add_theme_constant_override("separation", 2)
	streak_hb.add_child(_tower_pips_box)

	# Right Milestone Plaque: EXTINCTION SURVIVOR with Crown Seal & Royal Ribbon Accent
	_extinction_badge_panel = PanelContainer.new()
	_extinction_badge_panel.name = "ExtinctionSurvivorPlaque"
	_extinction_badge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extinction_badge_panel.custom_minimum_size = Vector2(0.0, 24.0)
	_extinction_badge_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#17151A"), Color("#5A4530"), 1, 2, 7, 2))
	milestone_row.add_child(_extinction_badge_panel)

	var ext_trim := _EngravedBronzePlaqueTrim.new()
	ext_trim.compact = true
	ext_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ext_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ext_trim.z_index = 4
	_extinction_badge_panel.add_child(ext_trim)

	var ext_hb := HBoxContainer.new()
	ext_hb.add_theme_constant_override("separation", 5)
	ext_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_extinction_badge_panel.add_child(ext_hb)

	var ext_icon_box := PanelContainer.new()
	ext_icon_box.custom_minimum_size = Vector2(16.0, 16.0)
	ext_icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ext_icon_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#0E0F14"), Color("#6C4E2C"), 1, 2, 1, 1))
	ext_hb.add_child(ext_icon_box)

	_extinction_icon_rect = TextureRect.new()
	_extinction_icon_rect.custom_minimum_size = Vector2(12.0, 12.0)
	_extinction_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_extinction_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_extinction_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ext_icon_box.add_child(_extinction_icon_rect)

	var ext_vb := VBoxContainer.new()
	ext_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ext_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ext_vb.add_theme_constant_override("separation", 0)
	ext_hb.add_child(ext_vb)

	var ext_hdr := Label.new()
	ext_hdr.text = "EXTINCTION SURVIVOR"
	_style_label(ext_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	ext_vb.add_child(ext_hdr)

	_extinction_badge_lbl = Label.new()
	_extinction_badge_lbl.text = "LOCKED · CLEAR EXTINCTION MODE"
	_style_label(_extinction_badge_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	ext_vb.add_child(_extinction_badge_lbl)

	# Decorative woven crimson-gold pennant ribbon badge on right edge of Extinction card
	_extinction_ribbon_ctrl = _ExtinctionRibbonPennant.new()
	_extinction_ribbon_ctrl.custom_minimum_size = Vector2(12.0, 18.0)
	_extinction_ribbon_ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_extinction_ribbon_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ext_hb.add_child(_extinction_ribbon_ctrl)

	# 6. Compact Footer Controls
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 6)
	vbox.add_child(foot_row)

	var hint_tabs := Label.new()
	hint_tabs.text = "[Q/E] TAB · [WASD] INSPECT · CLICK PEDESTALS · [ESC] CLOSE"
	hint_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_tabs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(hint_tabs, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	foot_row.add_child(hint_tabs)

	_close_btn = _make_button("CLOSE", FONT_SZ_BODY)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, FONT_SZ_BODY, false, true)
	_close_btn.custom_minimum_size = Vector2(46.0, 12.0)
	_close_btn.pressed.connect(close)
	foot_row.add_child(_close_btn)


func _make_engraved_bronze_style(earned_highlight: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#241B12") if earned_highlight else Color("#16151B")
	sb.border_color = Color("#B58038") if earned_highlight else Color("#5A452E")
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


func _is_extinction_survivor_unlocked() -> bool:
	for rec in GameState.hall_of_epochs_records:
		if bool((rec as Dictionary).get("is_extinction_mode", false)):
			return true
	if GameState.unlocked_medals.has("trophy_extinction_survivor") or GameState.unlocked_medals.has("extinction_survivor"):
		return true
	return bool(GameState.get_flag("trophy_extinction_survivor", false))


func _refresh_milestone_strip() -> void:
	var best_map: Dictionary = GameState.tower_run.get("best_streaks", {}) as Dictionary
	var best_overall := maxi(
		GameState.tower_best_streak,
		maxi(int(best_map.get("sudden_death", 0)), maxi(int(best_map.get("draft_rental", 0)), GameState.factory_best_streak))
	)
	if is_instance_valid(_tower_streak_lbl):
		_tower_streak_lbl.text = "BEST: %d WINS · BP %d" % [best_overall, GameState.battle_points]
	if is_instance_valid(_tower_pips_box):
		for ch in _tower_pips_box.get_children():
			ch.queue_free()
		var tiers := [
			[7, "bronze"],
			[14, "silver"],
			[21, "gold"],
			[50, "prism"],
		]
		for td in tiers:
			var ms_i: int = int(td[0])
			var tier_id: String = str(td[1])
			var hit: bool = best_overall >= ms_i
			var badge := _StreakRibbonBadge.new()
			badge.setup(str(ms_i), tier_id, hit, _title_font if hit else pixel_font, FONT_SZ_BODY)
			_tower_pips_box.add_child(badge)

	var ext_won := _is_extinction_survivor_unlocked()
	if is_instance_valid(_extinction_badge_panel):
		_extinction_badge_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(
			Color("#271C12") if ext_won else Color("#14151B"),
			MesozoicUIStyle.COL_AMBER_GOLD if ext_won else Color("#4A3B2C"),
			1, 2, 7, 2
		))
	if is_instance_valid(_extinction_icon_rect):
		_extinction_icon_rect.texture = CrestArt.get_extinction_seal_icon(ext_won)
	if is_instance_valid(_extinction_ribbon_ctrl):
		(_extinction_ribbon_ctrl as _ExtinctionRibbonPennant).set_unlocked(ext_won)
	if is_instance_valid(_extinction_badge_lbl):
		if ext_won:
			_extinction_badge_lbl.text = "★ UNLOCKED · KINDLE CHAMPION"
			_extinction_badge_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
		else:
			var fallen := GameState.amber_memorial_vault.size()
			_extinction_badge_lbl.text = "LOCKED · VAULT MEMORIAL: %d" % fallen
			_extinction_badge_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_MUTED_SAND)


func _refresh_crest_plinths() -> void:
	if not is_instance_valid(_crests_grid):
		return
	for ch in _crests_grid.get_children():
		_crests_grid.remove_child(ch)
		ch.queue_free()
	_plinth_entries.clear()

	var glint_shader := CrestArt.get_glint_shader()
	var plinth_btns: Array[Button] = []

	for i in range(GameState.APEX_TRIALS.size()):
		var trial: Dictionary = GameState.APEX_TRIALS[i] as Dictionary
		var tr_id := str(trial.get("trial_id", ""))
		var cleared := GameState.is_trial_cleared(tr_id)
		var emb_col: Color = trial.get("emblem_color", MesozoicUIStyle.COL_AMBER_GOLD) as Color
		var e_name := str(trial.get("emblem_name", "Trial Crest")).replace(" Emblem", "").replace(" Crest", "").to_upper()
		var w_short := str(trial.get("warden_name", "Warden")).replace("Warden ", "").to_upper()
		var roman := ROMAN_NUMS[i] if i < ROMAN_NUMS.size() else str(i + 1)

		var plinth_btn := Button.new()
		plinth_btn.name = "TrialCrestPlinth_%d" % (i + 1)
		plinth_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plinth_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		plinth_btn.custom_minimum_size = Vector2(78.0, 52.0)
		plinth_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plinth_btn.text = ""
		_apply_plinth_button_style(plinth_btn, cleared, i == _selected_trial_idx)

		# Recessed dark-obsidian velvet niche + soft upward spotlight + 3-tier sculpted bronze/stone pedestal
		var niche_art := _TrialCrestPlinthArt.new()
		niche_art.name = "MuseumNicheBackdrop"
		niche_art.set_anchors_preset(Control.PRESET_FULL_RECT)
		niche_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		niche_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		niche_art.trial_number = i + 1
		niche_art.act_number = int(trial.get("act", 1))
		niche_art.earned = cleared
		niche_art.selected = (i == _selected_trial_idx)
		niche_art.crest_color = emb_col
		plinth_btn.add_child(niche_art)

		# Handcrafted 24x24 pixel-art Apex Crest sprite (or engraved recessed stone socket when locked)
		var crest_holder := Control.new()
		crest_holder.name = "CrestSpriteAnchor"
		crest_holder.set_anchors_preset(Control.PRESET_CENTER)
		crest_holder.offset_left = -12.0
		crest_holder.offset_right = 12.0
		crest_holder.offset_top = -15.0
		crest_holder.offset_bottom = 9.0
		crest_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest_holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plinth_btn.add_child(crest_holder)

		var crest_sprite := TextureRect.new()
		crest_sprite.name = "ApexCrestSprite"
		crest_sprite.texture = CrestArt.get_crest_texture(i + 1, cleared)
		crest_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
		crest_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var shader_mat: ShaderMaterial = null
		if cleared and glint_shader != null:
			shader_mat = ShaderMaterial.new()
			shader_mat.shader = glint_shader
			shader_mat.set_shader_parameter("phase_offset", float(i) * 0.78)
			shader_mat.set_shader_parameter("hover_boost", 0.35 if i == _selected_trial_idx else 0.0)
			shader_mat.set_shader_parameter("sparkle_uv", CrestArt.get_sparkle_uv(i + 1))
			shader_mat.set_shader_parameter("glint_color", emb_col.lightened(0.68))
			crest_sprite.material = shader_mat
		crest_holder.add_child(crest_sprite)

		# Top Roman Trial Header (strict integer 6px pixel font)
		var top_tag := Label.new()
		top_tag.text = "TRIAL %s" % roman
		top_tag.set_anchors_preset(Control.PRESET_TOP_WIDE)
		top_tag.offset_top = 1.0
		top_tag.offset_bottom = 10.0
		top_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		top_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(top_tag, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if cleared else Color("#665E52"), cleared)
		plinth_btn.add_child(top_tag)

		# Bottom Emblem · Warden Caption (strict integer 6px pixel font)
		var bot_lbl := Label.new()
		bot_lbl.text = ("%s · %s" % [e_name, w_short]) if cleared else "LOCKED"
		bot_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bot_lbl.offset_left = 2.0
		bot_lbl.offset_right = -2.0
		bot_lbl.offset_top = -10.0
		bot_lbl.offset_bottom = -1.0
		bot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bot_lbl.clip_text = true
		bot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(bot_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT if cleared else Color("#635B50"), false)
		plinth_btn.add_child(bot_lbl)

		var entry := {
			"index": i,
			"trial": trial.duplicate(true),
			"cleared": cleared,
			"button": plinth_btn,
			"niche": niche_art,
			"holder": crest_holder,
			"material": shader_mat,
			"tween": null,
		}
		_plinth_entries.append(entry)

		var cap_idx := i
		plinth_btn.mouse_entered.connect(func() -> void: _on_plinth_interact(cap_idx, true))
		plinth_btn.mouse_exited.connect(func() -> void: _on_plinth_hover_end(cap_idx))
		plinth_btn.focus_entered.connect(func() -> void: _on_plinth_interact(cap_idx, true))
		plinth_btn.focus_exited.connect(func() -> void: _on_plinth_hover_end(cap_idx))
		plinth_btn.pressed.connect(func() -> void:
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.03, -4.0)
			if is_instance_valid(plinth_btn):
				plinth_btn.grab_focus()
			_on_plinth_interact(cap_idx, true)
		)
		_crests_grid.add_child(plinth_btn)
		plinth_btns.append(plinth_btn)

	# Wire clean 2x4 grid directional navigation for keyboard & gamepad D-Pad/Stick
	for idx in range(plinth_btns.size()):
		var btn := plinth_btns[idx]
		var col := idx % 4
		var row := idx / 4
		var left_idx := row * 4 + posmod(col - 1, 4)
		var right_idx := row * 4 + posmod(col + 1, 4)
		var vert_idx := ((row + 1) % 2) * 4 + col
		btn.focus_neighbor_left = btn.get_path_to(plinth_btns[left_idx])
		btn.focus_neighbor_right = btn.get_path_to(plinth_btns[right_idx])
		if vert_idx < plinth_btns.size():
			btn.focus_neighbor_top = btn.get_path_to(plinth_btns[vert_idx])
			btn.focus_neighbor_bottom = btn.get_path_to(plinth_btns[vert_idx])

	if not _plinth_entries.is_empty():
		var init_idx := clampi(_selected_trial_idx, 0, _plinth_entries.size() - 1)
		var init_entry := _plinth_entries[init_idx]
		_show_trial_plinth_detail(init_entry["trial"] as Dictionary, init_idx + 1, bool(init_entry["cleared"]))


func _apply_plinth_button_style(btn: Button, cleared: bool, is_selected: bool) -> void:
	var bg := Color("#1E1811") if cleared else Color("#111217")
	if is_selected and cleared:
		bg = Color("#241B12")
	var bd := MesozoicUIStyle.COL_AMBER_BRIGHT if (is_selected and cleared) else (
		MesozoicUIStyle.COL_AMBER_GOLD if cleared else (
			Color("#6B5842") if is_selected else Color("#39312A")
		)
	)
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_flat_style(bg, bd, 1, 2, 2, 2))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_flat_style(bg.lightened(0.05), MesozoicUIStyle.COL_AMBER_BRIGHT if cleared else Color("#8E775A"), 1, 2, 2, 2))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_flat_style(Color("#261D13") if cleared else Color("#17181F"), MesozoicUIStyle.COL_AMBER_BRIGHT if cleared else Color("#A08660"), 1, 2, 2, 2))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_flat_style(Color("#2B2116") if cleared else Color("#1B1C24"), MesozoicUIStyle.COL_AMBER_BRIGHT, 1, 2, 2, 2))


func _on_plinth_interact(idx: int, lift: bool) -> void:
	if idx < 0 or idx >= _plinth_entries.size():
		return
	var prev_idx := _selected_trial_idx
	_selected_trial_idx = idx

	if prev_idx != idx and prev_idx >= 0 and prev_idx < _plinth_entries.size():
		var prev_e := _plinth_entries[prev_idx]
		var p_btn := prev_e["button"] as Button
		var p_niche := prev_e["niche"] as _TrialCrestPlinthArt
		if is_instance_valid(p_btn):
			_apply_plinth_button_style(p_btn, bool(prev_e["cleared"]), false)
		if is_instance_valid(p_niche):
			p_niche.selected = false
			p_niche.hovered = false
			p_niche.queue_redraw()
		_animate_plinth_lift(prev_e, false)

	var entry := _plinth_entries[idx]
	var btn := entry["button"] as Button
	var niche := entry["niche"] as _TrialCrestPlinthArt
	var cleared := bool(entry["cleared"])
	if is_instance_valid(btn):
		_apply_plinth_button_style(btn, cleared, true)
	if is_instance_valid(niche):
		niche.selected = true
		niche.hovered = lift
		niche.queue_redraw()
	_animate_plinth_lift(entry, lift)
	_show_trial_plinth_detail(entry["trial"] as Dictionary, idx + 1, cleared)


func _on_plinth_hover_end(idx: int) -> void:
	if idx < 0 or idx >= _plinth_entries.size():
		return
	var entry := _plinth_entries[idx]
	var btn := entry["button"] as Button
	if is_instance_valid(btn) and btn.has_focus():
		return
	var niche := entry["niche"] as _TrialCrestPlinthArt
	if is_instance_valid(niche):
		niche.hovered = false
		niche.queue_redraw()
	_animate_plinth_lift(entry, false)


func _animate_plinth_lift(entry: Dictionary, raised: bool) -> void:
	if not bool(entry.get("cleared", false)):
		return
	var holder := entry.get("holder") as Control
	var mat := entry.get("material") as ShaderMaterial
	if not is_instance_valid(holder):
		return
	var old_tw = entry.get("tween")
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	var target_top := -17.0 if raised else -15.0
	var target_bot := 7.0 if raised else 9.0
	var target_boost := 0.90 if raised else (0.30 if int(entry.get("index", -1)) == _selected_trial_idx else 0.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "offset_top", target_top, 0.14)
	tw.tween_property(holder, "offset_bottom", target_bot, 0.14)
	if mat != null:
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("hover_boost", v), float(mat.get_shader_parameter("hover_boost")), target_boost, 0.14)
	entry["tween"] = tw


func _refresh_battle_tower_view() -> void:
	if not is_instance_valid(_tower_view_box):
		return
	for ch in _tower_view_box.get_children():
		ch.queue_free()

	var rules := BattleTowerManager.load_tower_rules()
	var modes: Dictionary = rules.get("modes", {}) as Dictionary
	var best_map: Dictionary = GameState.tower_run.get("best_streaks", {}) as Dictionary

	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 5)
	_tower_view_box.add_child(cards_row)

	for raw_m_id in ["sudden_death", "draft_rental"]:
		var m_id: String = str(raw_m_id)
		var m_cfg: Dictionary = modes.get(m_id, {}) as Dictionary
		var label_s := str(m_cfg.get("label", m_id.capitalize())).to_upper()
		var bp_win := int(m_cfg.get("reward_bp_per_win", 15 if m_id == "sudden_death" else 12))
		var heal_pct := float(m_cfg.get("heal_between_floors_pct", 0.0 if m_id == "sudden_death" else 1.0))
		var ms_arr: Array = m_cfg.get("streak_milestones", [7, 14, 21]) as Array
		var best_s := int(best_map.get(m_id, GameState.tower_best_streak if m_id == "sudden_death" else GameState.factory_best_streak))
		var is_live: bool = bool(GameState.tower_run.get("active", false)) and str(GameState.tower_run.get("mode", "")) == m_id

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(
			Color("#191A21"),
			MesozoicUIStyle.COL_AMBER_GOLD if is_live else MesozoicUIStyle.COL_BRONZE_BORDER,
			1, 3, 6, 4
		))
		cards_row.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 3)
		card.add_child(cvb)

		var hdr := Label.new()
		hdr.text = "✦ " + label_s
		_style_label(hdr, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
		cvb.add_child(hdr)

		var rule_txt := "NO BETWEEN-FLOOR HEAL · NO ITEMS" if heal_pct <= 0.01 else "6-UNIT DRAFT POOL · SWAP AFTER WIN"
		var rl := Label.new()
		rl.text = "%s\nLV.%d CAP · +%d BP / WIN" % [rule_txt, int(m_cfg.get("level_cap", 50)), bp_win]
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(rl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
		cvb.add_child(rl)

		var stat_l := Label.new()
		stat_l.text = "BEST STREAK: %d WINS%s" % [best_s, "  [ACTIVE FLOOR %d]" % int(GameState.tower_run.get("floor", 1)) if is_live else ""]
		_style_label(stat_l, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
		cvb.add_child(stat_l)

		var ms_row := HBoxContainer.new()
		ms_row.add_theme_constant_override("separation", 3)
		cvb.add_child(ms_row)
		for mv in ms_arr:
			var m_int := int(mv)
			var done := best_s >= m_int
			var tier_id := "bronze" if m_int <= 7 else ("silver" if m_int <= 14 else ("gold" if m_int <= 21 else "prism"))
			var mb := _StreakRibbonBadge.new()
			mb.setup("%dW" % m_int, tier_id, done, _title_font if done else pixel_font, FONT_SZ_BODY)
			ms_row.add_child(mb)

	var anom_cnt := GameState.anomaly_trophies.size()
	var vault_bar := PanelContainer.new()
	vault_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#121318"), MesozoicUIStyle.COL_BRONZE_DIM, 1, 2, 5, 2))
	_tower_view_box.add_child(vault_bar)
	var vl := Label.new()
	vl.text = "BATTLE POINTS VAULT: %d BP · WARDEN CUPS: %d · ANOMALY TROPHIES: %d" % [
		GameState.battle_points, GameState.warden_cups_won, anom_cnt
	]
	_style_label(vl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	vault_bar.add_child(vl)

	if is_instance_valid(_detail_panel):
		_detail_panel.add_theme_stylebox_override("panel", _make_engraved_bronze_style(true))
	if is_instance_valid(_detail_icon_rect):
		_detail_icon_rect.texture = CrestArt.get_battle_tower_icon()
	if is_instance_valid(_detail_title_lbl):
		_detail_title_lbl.text = "✦ KINDLE BATTLE TOWER · ENDGAME GAUNTLET"
		_detail_title_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	if is_instance_valid(_detail_lbl):
		_detail_lbl.text = "Test Lv.50 mastery in Sudden Death (no heal) or Draft & Rental (6-unit swap pool)."
		_detail_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
	if is_instance_valid(_detail_stamp_panel) and is_instance_valid(_detail_stamp_lbl):
		_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#2E2112"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 4, 1))
		_detail_stamp_lbl.text = "BP %d" % GameState.battle_points
		_detail_stamp_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)


func _show_trial_plinth_detail(trial: Dictionary, trial_num: int, cleared: bool) -> void:
	var act_n := int(trial.get("act", 1))
	var era_s := "TRIASSIC" if act_n == 1 else ("JURASSIC" if act_n == 2 else "CRETACEOUS")
	var w_name := str(trial.get("warden_name", "Apex Warden")).to_upper()
	var e_name := str(trial.get("emblem_name", "Trial Crest")).to_upper()
	var loc_s := str(trial.get("location", "Kindle Isles")).to_upper()
	var spec_s := str(trial.get("specialty", "")).to_upper()
	var cap_v := int(trial.get("level_cap_after", 20))
	var roman := ROMAN_NUMS[trial_num - 1] if (trial_num >= 1 and trial_num <= ROMAN_NUMS.size()) else str(trial_num)
	var flavor := CrestArt.get_inscription(trial_num)

	if is_instance_valid(_detail_panel):
		_detail_panel.add_theme_stylebox_override("panel", _make_engraved_bronze_style(cleared))
	if is_instance_valid(_detail_icon_rect):
		_detail_icon_rect.texture = CrestArt.get_crest_texture(trial_num, cleared)
	if is_instance_valid(_detail_title_lbl):
		if cleared:
			_detail_title_lbl.text = "★ TRIAL %s · %s — %s · LV.CAP %d" % [roman, e_name, w_name, cap_v]
			_detail_title_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
		else:
			_detail_title_lbl.text = "TRIAL %s · %s — %s · LV.CAP %d" % [roman, e_name, w_name, cap_v]
			_detail_title_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_MUTED_SAND)
	if is_instance_valid(_detail_lbl):
		if cleared:
			_detail_lbl.text = "%s (%s) · %s" % [loc_s, spec_s, flavor]
			_detail_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
		else:
			_detail_lbl.text = "%s (%s) · Defeat %s to illuminate pedestal" % [loc_s, spec_s, str(trial.get("warden_name", "Warden"))]
			_detail_lbl.add_theme_color_override("font_color", Color("#938876"))
	if is_instance_valid(_detail_stamp_panel) and is_instance_valid(_detail_stamp_lbl):
		if cleared:
			_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#342410"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 4, 1))
			_detail_stamp_lbl.text = "★ EARNED · %s" % era_s
			_detail_stamp_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
		else:
			_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#121318"), Color("#4B4034"), 1, 2, 4, 1))
			_detail_stamp_lbl.text = "LOCKED · %s" % era_s
			_detail_stamp_lbl.add_theme_color_override("font_color", Color("#807566"))


func _refresh_view() -> void:
	var summary := EpochMedalManager.get_completion_summary()
	var unlocked_count: int = int(summary["unlocked"])
	var total_count: int = int(summary["total"])
	var crest_cnt: int = GameState.cleared_apex_trials.size()
	if is_instance_valid(_summary_lbl):
		_summary_lbl.text = "CRESTS %d/8 · MEDALS %d/%d" % [crest_cnt, unlocked_count, total_count]

	for tid in PRIMARY_TABS:
		var btn: Button = _primary_tab_btns.get(tid) as Button
		if is_instance_valid(btn):
			var is_act := (tid == _active_view)
			MesozoicUIStyle.style_bronze_button(btn, _title_font if is_act else pixel_font, FONT_SZ_BODY, is_act)

	_refresh_milestone_strip()
	# Always populate crest plinths & superboss plaques so scene nodes exist for inspection
	_refresh_crest_plinths()
	_refresh_superboss_plaques()
	_refresh_original_legendary_plaques()

	if is_instance_valid(_crests_view_box):
		_crests_view_box.visible = (_active_view == "apex_crests")
	if is_instance_valid(_plaques_view_box):
		_plaques_view_box.visible = (_active_view == "superboss_plaques")
	if is_instance_valid(_shrine_plaques_view_box):
		_shrine_plaques_view_box.visible = (_active_view == "shrine_plaques")
	if is_instance_valid(_tower_view_box):
		_tower_view_box.visible = (_active_view == "battle_tower")
	if is_instance_valid(_medals_view_box):
		_medals_view_box.visible = (_active_view == "medals")

	if _active_view == "apex_crests":
		if not _plinth_entries.is_empty():
			var idx := clampi(_selected_trial_idx, 0, _plinth_entries.size() - 1)
			var b := _plinth_entries[idx]["button"] as Button
			if is_instance_valid(b):
				b.grab_focus()
		return
	if _active_view == "superboss_plaques":
		if not SUPERBOSS_PLAQUE_DEFS.is_empty():
			var first_def := SUPERBOSS_PLAQUE_DEFS[0]
			var first_pid := str(first_def["plaque_id"])
			_show_superboss_plaque_detail(first_def, GameState.is_superboss_plaque_mounted(first_pid))
			var fb := _plaque_buttons.get(first_pid) as Button
			if is_instance_valid(fb):
				fb.grab_focus()
		return
	if _active_view == "shrine_plaques":
		var orig_plaques := OriginalLegendariesDB.get_all_trophy_plaques()
		if not orig_plaques.is_empty():
			var f_def: Dictionary = orig_plaques[0]
			var f_pid := str(f_def["plaque_id"])
			_show_original_legendary_plaque_detail(f_def, GameState != null and GameState.is_original_legendary_plaque_mounted(f_pid))
			var ob := _shrine_plaque_buttons.get(f_pid) as Button
			if is_instance_valid(ob):
				ob.grab_focus()
		return
	if _active_view == "battle_tower":
		_refresh_battle_tower_view()
		return
	if _active_view != "medals":
		return

	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()

	var medals := EpochMedalManager.get_medals_by_category(_active_medal_cat)
	var focusables: Array[Control] = []
	for entry in medals:
		var card_btn := _build_medal_row(entry)
		_list_box.add_child(card_btn)
		focusables.append(card_btn)

	if not focusables.is_empty():
		UIFocusHelper.wire_vertical_list(focusables, false)
		UIFocusHelper.focus_first_valid(focusables, 0)
		_show_medal_detail(medals[0])
	elif is_instance_valid(_close_btn):
		UIFocusHelper.focus_first_valid([_close_btn], 0)


func _build_medal_row(meta: Dictionary) -> Button:
	var mid := str(meta["id"])
	var tier := str(meta.get("tier", "bronze"))
	var emblem := str(meta.get("emblem", "star"))
	var prog := EpochMedalManager.get_medal_progress_info(mid)
	var is_unlocked := bool(prog["unlocked"])
	var cur := int(prog["current"])
	var target := int(prog["target"])
	var tier_col := EpochMedalManager.get_tier_color(tier)

	var row_btn := Button.new()
	row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_btn.custom_minimum_size = Vector2(0.0, 26.0)
	row_btn.text = ""
	var bg := COL_CARD if is_unlocked else COL_CARD_LOCKED
	var border := tier_col if is_unlocked else Color("#463829")
	row_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_flat_style(bg, border, 1, 2, 3, 2))
	row_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_flat_style(bg.lightened(0.08), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 3, 2))
	row_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_flat_style(bg.lightened(0.10), MesozoicUIStyle.COL_AMBER_BRIGHT, 2, 2, 3, 2))

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 4
	hbox.offset_right = -4
	hbox.offset_top = 2
	hbox.offset_bottom = -2
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	row_btn.add_child(hbox)

	var icon := EpochMedalManager.MedalEmblemBadge.new()
	icon.configure(tier, emblem, is_unlocked)
	hbox.add_child(icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 0)
	hbox.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = str(meta["name"]).to_upper()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(name_lbl, FONT_SZ_BODY, Color(0.97, 0.98, 1.0) if is_unlocked else Color(0.58, 0.64, 0.74), true)
	info.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = str(meta["description"]) if is_unlocked else ("LOCKED — " + str(meta["hint"]))
	sub_lbl.clip_text = true
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(sub_lbl, FONT_SZ_BODY, Color(0.76, 0.88, 0.96) if is_unlocked else Color(0.46, 0.52, 0.62), false)
	info.add_child(sub_lbl)

	var right_lbl := Label.new()
	right_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_unlocked:
		right_lbl.text = "[%s] EARNED" % tier.to_upper()
		_style_label(right_lbl, FONT_SZ_BODY, tier_col, true)
	elif target > 1:
		right_lbl.text = "%d/%d" % [cur, target]
		_style_label(right_lbl, FONT_SZ_BODY, Color(0.62, 0.70, 0.80), false)
	else:
		right_lbl.text = "LOCKED"
		_style_label(right_lbl, FONT_SZ_BODY, Color(0.46, 0.52, 0.62), false)
	hbox.add_child(right_lbl)

	row_btn.focus_entered.connect(func() -> void: _show_medal_detail(meta))
	row_btn.mouse_entered.connect(func() -> void: _show_medal_detail(meta))
	return row_btn


func _refresh_superboss_plaques() -> void:
	if not is_instance_valid(_plaques_grid):
		return
	for ch in _plaques_grid.get_children():
		_plaques_grid.remove_child(ch)
		ch.queue_free()
	_plaque_buttons.clear()

	for pdef in SUPERBOSS_PLAQUE_DEFS:
		var pid := str(pdef["plaque_id"])
		var relic_id := str(pdef["relic_id"])
		var title_s := str(pdef["title"])
		var mounted := GameState != null and GameState.is_superboss_plaque_mounted(pid)

		var btn := Button.new()
		btn.name = "SuperbossPlaque_%s" % pid
		btn.text = ""
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if mounted:
			btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 4.0, 6.0, 4.0))
			btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 4.0, 6.0, 4.0))
			btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 4.0, 6.0, 4.0))
			btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 4.0, 6.0, 4.0))
		else:
			btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 4.0, 6.0, 4.0))
			btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 4.0, 6.0, 4.0))
			btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 4.0, 6.0, 4.0))
			btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 4.0, 6.0, 4.0))

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)
		btn.add_child(vb)

		var ico := TextureRect.new()
		ico.texture = RelicManager.get_relic_icon_texture(relic_id)
		ico.custom_minimum_size = Vector2(20.0, 20.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.modulate = Color.WHITE if mounted else Color(0.28, 0.28, 0.34, 0.55)
		vb.add_child(ico)

		var lbl := Label.new()
		lbl.text = title_s if mounted else "??? PLAQUE"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(lbl, FONT_SZ_BODY, Color("#FFE87A") if mounted else Color("#6C665B"), mounted)
		vb.add_child(lbl)

		var st_lbl := Label.new()
		st_lbl.text = "★ MOUNTED" if mounted else "UNCLAIMED"
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(st_lbl, 5, Color("#F4C244") if mounted else Color("#504A44"), false)
		vb.add_child(st_lbl)

		var cap_def := pdef
		var cap_m := mounted
		btn.pressed.connect(func() -> void: _show_superboss_plaque_detail(cap_def, cap_m))
		btn.focus_entered.connect(func() -> void: _show_superboss_plaque_detail(cap_def, cap_m))
		btn.mouse_entered.connect(func() -> void: _show_superboss_plaque_detail(cap_def, cap_m))
		_plaques_grid.add_child(btn)
		_plaque_buttons[pid] = btn


func _show_superboss_plaque_detail(pdef: Dictionary, mounted: bool) -> void:
	var relic_id := str(pdef.get("relic_id", ""))
	var rdef := RelicManager.get_relic_data(relic_id)
	var r_name := str(rdef.get("display_name", relic_id.capitalize()))
	if is_instance_valid(_detail_panel):
		_detail_panel.add_theme_stylebox_override("panel", _make_engraved_bronze_style(mounted))
	if is_instance_valid(_detail_icon_rect):
		_detail_icon_rect.texture = RelicManager.get_relic_icon_texture(relic_id)
		_detail_icon_rect.modulate = Color.WHITE if mounted else Color(0.02, 0.03, 0.05, 0.96)
	if is_instance_valid(_detail_title_lbl):
		_detail_title_lbl.text = ("★ %s" if mounted else "%s") % str(pdef.get("title", "LEGEND PLAQUE"))
		_detail_title_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if mounted else MesozoicUIStyle.COL_MUTED_SAND)
	if is_instance_valid(_detail_lbl):
		if mounted:
			_detail_lbl.text = "%s · Relic: %s" % [str(pdef.get("location", "Kindle Isles")), r_name]
			_detail_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
		else:
			_detail_lbl.text = "%s · Defeat this Legend to mount their commemorative plaque." % str(pdef.get("location", "Kindle Isles"))
			_detail_lbl.add_theme_color_override("font_color", Color("#938876"))
	if is_instance_valid(_detail_stamp_panel) and is_instance_valid(_detail_stamp_lbl):
		if mounted:
			_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#342410"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 4, 1))
			_detail_stamp_lbl.text = "★ MOUNTED"
			_detail_stamp_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
		else:
			_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#121318"), Color("#4B4034"), 1, 2, 4, 1))
			_detail_stamp_lbl.text = "LOCKED"
			_detail_stamp_lbl.add_theme_color_override("font_color", Color("#807566"))


func get_mounted_superboss_plaque_ids() -> Array[String]:
	var out: Array[String] = []
	for pdef in SUPERBOSS_PLAQUE_DEFS:
		var pid := str(pdef["plaque_id"])
		if GameState != null and GameState.is_superboss_plaque_mounted(pid):
			out.append(pid)
	return out


func _refresh_original_legendary_plaques() -> void:
	if not is_instance_valid(_shrine_plaques_grid):
		return
	for ch in _shrine_plaques_grid.get_children():
		_shrine_plaques_grid.remove_child(ch)
		ch.queue_free()
	_shrine_plaque_buttons.clear()

	for pdef in OriginalLegendariesDB.get_all_trophy_plaques():
		_add_shrine_plaque_button(pdef, GameState != null and GameState.is_original_legendary_plaque_mounted(str(pdef["plaque_id"])))

	for tb_id in TriCoreRegistry.get_all_ten_triple_boss_ids():
		var tb_meta := TriCoreRegistry.get_triple_boss_meta(tb_id)
		var pid := str(tb_meta.get("trophy_plaque_id", "plaque_triple_%s" % tb_id))
		var b_name := str(tb_meta.get("boss_name", tb_id.capitalize()))
		var s_name := str(tb_meta.get("shrine_name", "Kindle Isles"))
		var ico_path := str(tb_meta.get("sprite_path", ""))
		var tb_def := {
			"plaque_id": pid,
			"display_name": b_name,
			"title": "%s · ACCORD SEAL" % b_name.to_upper(),
			"location": s_name,
			"icon_path": ico_path,
			"is_triple_boss": true,
		}
		var mounted := GameState != null and GameState.is_triple_boss_plaque_mounted(pid)
		_add_shrine_plaque_button(tb_def, mounted)


func _add_shrine_plaque_button(pdef: Dictionary, mounted: bool) -> void:
	var pid := str(pdef["plaque_id"])
	var dname := str(pdef["display_name"]).to_upper()
	var ico_path := str(pdef.get("icon_path", ""))
	var is_tb := bool(pdef.get("is_triple_boss", false))

	var btn := Button.new()
	btn.name = ("TripleBossPlaque_%s" if is_tb else "OriginalPlaque_%s") % pid
	btn.text = ""
	btn.custom_minimum_size = Vector2(58.0, 34.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if mounted:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 3.0, 2.0, 3.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 3.0, 2.0, 3.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 3.0, 2.0, 3.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 3.0, 2.0, 3.0, 2.0))
	else:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 3.0, 2.0, 3.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 3.0, 2.0, 3.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 3.0, 2.0, 3.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 3.0, 2.0, 3.0, 2.0))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	btn.add_child(vb)

	var ico := TextureRect.new()
	if not ico_path.is_empty() and ResourceLoader.exists(ico_path):
		var raw_plaque_tex := ResourceLoader.load(ico_path) as Texture2D
		ico.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(raw_plaque_tex) if raw_plaque_tex != null else null
	ico.custom_minimum_size = Vector2(15.0, 15.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.modulate = Color.WHITE if mounted else Color(0.02, 0.03, 0.05, 0.96)
	vb.add_child(ico)

	var lbl := Label.new()
	lbl.text = dname if mounted else "???"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(lbl, 5, Color("#FFE87A") if mounted else Color("#6C665B"), mounted)
	vb.add_child(lbl)

	var st_lbl := Label.new()
	st_lbl.text = ("ACCORD SEAL" if is_tb else "MOUNTED") if mounted else "SEALED"
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(st_lbl, 4, Color("#F4C244") if mounted else Color("#504A44"), false)
	vb.add_child(st_lbl)

	var cap_def := pdef
	var cap_m := mounted
	btn.pressed.connect(func() -> void: _show_original_legendary_plaque_detail(cap_def, cap_m))
	btn.focus_entered.connect(func() -> void: _show_original_legendary_plaque_detail(cap_def, cap_m))
	btn.mouse_entered.connect(func() -> void: _show_original_legendary_plaque_detail(cap_def, cap_m))
	_shrine_plaques_grid.add_child(btn)
	_shrine_plaque_buttons[pid] = btn


func _show_original_legendary_plaque_detail(pdef: Dictionary, mounted: bool) -> void:
	var ico_path := str(pdef.get("icon_path", ""))
	if is_instance_valid(_detail_panel):
		_detail_panel.add_theme_stylebox_override("panel", _make_engraved_bronze_style(mounted))
	if is_instance_valid(_detail_icon_rect) and not ico_path.is_empty() and ResourceLoader.exists(ico_path):
		var raw_det_tex := ResourceLoader.load(ico_path) as Texture2D
		_detail_icon_rect.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(raw_det_tex) if raw_det_tex != null else null
		_detail_icon_rect.modulate = Color.WHITE if mounted else Color(0.02, 0.03, 0.05, 0.96)
	if is_instance_valid(_detail_title_lbl):
		_detail_title_lbl.text = ("★ %s" if mounted else "%s") % str(pdef.get("title", "SHRINE PLAQUE"))
		_detail_title_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if mounted else MesozoicUIStyle.COL_MUTED_SAND)
	if is_instance_valid(_detail_lbl):
		if mounted:
			_detail_lbl.text = "%s · Commemorative Bronze Shrine Plaque Mounted" % str(pdef.get("location", "Kindle Isles"))
			_detail_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
		else:
			_detail_lbl.text = "%s · Encounter & overcome this Legendary to mount its shrine plaque." % str(pdef.get("location", "Kindle Isles"))
			_detail_lbl.add_theme_color_override("font_color", Color("#938876"))
	if is_instance_valid(_detail_stamp_panel) and is_instance_valid(_detail_stamp_lbl):
		if mounted:
			_detail_stamp_lbl.text = "★ MOUNTED"
			_detail_stamp_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
		else:
			_detail_stamp_lbl.text = "SEALED"
			_detail_stamp_lbl.add_theme_color_override("font_color", Color("#807566"))


func get_mounted_original_legendary_plaque_ids() -> Array[String]:
	var out: Array[String] = []
	for pdef in OriginalLegendariesDB.get_all_trophy_plaques():
		var pid := str(pdef["plaque_id"])
		if GameState != null and GameState.is_original_legendary_plaque_mounted(pid):
			out.append(pid)
	return out


func get_mounted_triple_boss_plaque_ids() -> Array[String]:
	var out: Array[String] = []
	for tb_id in TriCoreRegistry.get_all_ten_triple_boss_ids():
		var tb_meta := TriCoreRegistry.get_triple_boss_meta(tb_id)
		var pid := str(tb_meta.get("trophy_plaque_id", ""))
		if not pid.is_empty() and GameState != null and GameState.is_triple_boss_plaque_mounted(pid):
			out.append(pid)
	return out


func _show_medal_detail(meta: Dictionary) -> void:
	var mid := str(meta["id"])
	var prog := EpochMedalManager.get_medal_progress_info(mid)
	var unlocked := bool(prog["unlocked"])
	var tier := str(meta.get("tier", "bronze")).to_upper()
	var tier_col := EpochMedalManager.get_tier_color(tier.to_lower())

	if is_instance_valid(_detail_panel):
		_detail_panel.add_theme_stylebox_override("panel", _make_engraved_bronze_style(unlocked))
	if is_instance_valid(_detail_icon_rect):
		_detail_icon_rect.texture = CrestArt.get_extinction_seal_icon(unlocked)
		_detail_icon_rect.modulate = Color.WHITE
	if is_instance_valid(_detail_title_lbl):
		_detail_title_lbl.text = ("★ %s" if unlocked else "%s") % str(meta["name"]).to_upper()
		_detail_title_lbl.add_theme_color_override("font_color", tier_col.lightened(0.20) if unlocked else MesozoicUIStyle.COL_MUTED_SAND)
	if is_instance_valid(_detail_lbl):
		if unlocked:
			_detail_lbl.text = str(meta["description"])
			_detail_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
		else:
			var prog_str := " (%d/%d)" % [int(prog["current"]), int(prog["target"])] if int(prog["target"]) > 1 else ""
			_detail_lbl.text = "HINT%s: %s" % [prog_str, str(meta["hint"])]
			_detail_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_MUTED_SAND)
	if is_instance_valid(_detail_stamp_panel) and is_instance_valid(_detail_stamp_lbl):
		if unlocked:
			_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(tier_col.darkened(0.70), tier_col, 1, 2, 4, 1))
			_detail_stamp_lbl.text = "★ %s" % tier
			_detail_stamp_lbl.add_theme_color_override("font_color", tier_col.lightened(0.32))
		else:
			_detail_stamp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#121318"), Color("#4B4034"), 1, 2, 4, 1))
			_detail_stamp_lbl.text = "LOCKED"
			_detail_stamp_lbl.add_theme_color_override("font_color", Color("#807566"))


func _make_button(text: String, font_sz: int = FONT_SZ_BODY) -> Button:
	var btn := Button.new()
	btn.text = text
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, font_sz, false)
	return btn


func _style_label(lbl: Label, sz: int, col: Color, bold: bool = false) -> void:
	var f: Font = _title_font if (bold and _title_font != null) else pixel_font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# MUSEUM RELIC CASE CUSTOM ART SUB-CONTROLS (TEXTURE_FILTER_NEAREST)
# ==============================================================================

class _TrialCrestPlinthArt extends Control:
	## Sculpted dark-obsidian velvet museum niche, upward amber spotlight glow,
	## and shaded 3-tier carved-bronze & basalt museum pedestal.
	var trial_number: int = 1
	var act_number: int = 1
	var earned: bool = false
	var selected: bool = false
	var hovered: bool = false
	var crest_color: Color = Color("#F4A236")

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 24.0 or h < 24.0:
			return
		var cx := floorf(w * 0.5)

		# Subtle outer carved corner bronze pins
		var pin_col := Color("#D89B42") if earned else Color("#40372F")
		var pin_hi := Color("#FFE694") if earned else Color("#5A4E42")
		for p: Vector2 in [Vector2(2.0, 2.0), Vector2(w - 4.0, 2.0), Vector2(2.0, h - 4.0), Vector2(w - 4.0, h - 4.0)]:
			draw_rect(Rect2(p, Vector2(2.0, 2.0)), pin_col)
			draw_rect(Rect2(p, Vector2(1.0, 1.0)), pin_hi)

		# 1. Recessed Dark-Obsidian Velvet Niche
		var nx := 4.0
		var ny := 10.0
		var nw := w - 8.0
		var nh := h - 20.0
		var niche_rect := Rect2(nx, ny, nw, nh)

		# Layered velvet backdrop bands (warm obsidian-umber when earned, deep unlit obsidian when locked)
		var top_velvet := Color("#16100C") if earned else Color("#0B0C10")
		var mid_velvet := Color("#120D0B") if earned else Color("#090A0E")
		var bot_velvet := Color("#1E150E") if earned else Color("#0E0F14")
		draw_rect(niche_rect, mid_velvet)
		draw_rect(Rect2(nx, ny, nw, floorf(nh * 0.34)), top_velvet)
		draw_rect(Rect2(nx, ny + floorf(nh * 0.66), nw, nh - floorf(nh * 0.66)), bot_velvet)

		# Subtle vertical velvet ribbing lines inside the niche
		var rib_col := Color(1.0, 0.85, 0.60, 0.035) if earned else Color(0.70, 0.76, 0.90, 0.022)
		var rx := nx + 4.0
		while rx < nx + nw - 3.0:
			draw_line(Vector2(rx, ny + 2.0), Vector2(rx, ny + nh - 2.0), rib_col, 1.0)
			rx += 6.0

		# 2. Soft Upward Museum Spotlight Glow behind earned crests
		var ped_top_y := ny + nh - 10.0
		var crest_cy := ny + floorf((nh - 9.0) * 0.5)
		if earned:
			var boost := 1.32 if (hovered or selected) else 1.0
			# Wide upward trapezoidal cone from the pedestal uplight
			var outer_cone := PackedVector2Array([
				Vector2(cx - 10.0, ped_top_y),
				Vector2(cx + 10.0, ped_top_y),
				Vector2(cx + 22.0, ny + 1.0),
				Vector2(cx - 22.0, ny + 1.0),
			])
			draw_colored_polygon(outer_cone, Color(crest_color.r, crest_color.g, crest_color.b, minf(0.14 * boost, 0.24)))

			var inner_cone := PackedVector2Array([
				Vector2(cx - 5.0, ped_top_y),
				Vector2(cx + 5.0, ped_top_y),
				Vector2(cx + 13.0, ny + 2.0),
				Vector2(cx - 13.0, ny + 2.0),
			])
			draw_colored_polygon(inner_cone, Color(1.0, 0.86, 0.54, minf(0.13 * boost, 0.22)))

			# Soft concentric halo behind the floating emblem
			draw_circle(Vector2(cx, crest_cy), 14.0, Color(crest_color.r, crest_color.g, crest_color.b, minf(0.15 * boost, 0.24)))
			draw_circle(Vector2(cx, crest_cy), 9.0, Color(1.0, 0.92, 0.68, minf(0.16 * boost, 0.26)))
		else:
			# Subtle cold overhead museum shadow gradient so the engraved stone socket has depth
			draw_circle(Vector2(cx, crest_cy), 12.0, Color(0.32, 0.34, 0.42, 0.06))

		# 3. Recessed Alcove Inner Shadow & Bronze Catch-Light Frame
		# Top & Left deep stone shadow lip (gives true 3D recessed niche depth)
		draw_rect(Rect2(nx, ny, nw, 2.0), Color("#050508"))
		draw_rect(Rect2(nx, ny, 2.0, nh), Color("#06060A"))
		draw_rect(Rect2(nx + nw - 1.0, ny, 1.0, nh), Color("#08080C"))
		# Bottom shelf rim catch-light
		draw_line(Vector2(nx + 1.0, ny + nh - 1.0), Vector2(nx + nw - 1.0, ny + nh - 1.0), Color("#4A3520") if earned else Color("#23201E"), 1.0)
		# Crisp bronze niche perimeter trim
		draw_rect(niche_rect, Color("#6E4F2C") if earned else Color("#282522"), false, 1.0)
		# Tiny overhead museum lamp bevel centered at top edge of niche
		draw_rect(Rect2(cx - 5.0, ny, 10.0, 2.0), Color("#3A2B1C") if earned else Color("#1D1B1C"))
		if earned:
			draw_rect(Rect2(cx - 3.0, ny + 1.0, 6.0, 1.0), Color("#FFE28A"))

		# 4. Sculpted 3-Tier Carved-Bronze & Basalt Museum Pedestal
		var py := ped_top_y
		# Contact cast shadow on the velvet niche floor
		draw_rect(Rect2(cx - 20.0, py + 8.0, 40.0, 2.0), Color(0.0, 0.0, 0.0, 0.62))

		# Tier 3: Wide Stepped Carved-Basalt Footing (36x3)
		var t3_base := Color("#2A221C") if earned else Color("#18181D")
		var t3_hi := Color("#463729") if earned else Color("#27262B")
		var t3_sh := Color("#161210") if earned else Color("#0F1014")
		draw_rect(Rect2(cx - 18.0, py + 6.0, 36.0, 3.0), t3_base)
		draw_rect(Rect2(cx - 18.0, py + 6.0, 36.0, 1.0), t3_hi)
		draw_rect(Rect2(cx + 10.0, py + 7.0, 8.0, 2.0), t3_sh)
		draw_rect(Rect2(cx - 18.0, py + 8.0, 36.0, 1.0), t3_sh)

		# Tier 2: Fluted Stone & Bronze Collar (28x3)
		var t2_left := Color("#543E28") if earned else Color("#282628")
		var t2_mid := Color("#3D2E20") if earned else Color("#1F1E22")
		var t2_right := Color("#261D15") if earned else Color("#151519")
		draw_rect(Rect2(cx - 14.0, py + 3.0, 28.0, 3.0), t2_mid)
		draw_rect(Rect2(cx - 14.0, py + 3.0, 8.0, 3.0), t2_left)
		draw_rect(Rect2(cx + 6.0, py + 3.0, 8.0, 3.0), t2_right)
		# Fluted vertical pillar etch grooves
		var groove_col := Color("#1E1610") if earned else Color("#111115")
		for gx in [-10.0, -5.0, 5.0, 10.0]:
			draw_line(Vector2(cx + gx, py + 3.0), Vector2(cx + gx, py + 6.0), groove_col, 1.0)
		# Center hammered-bronze crest inlay stud on pedestal front
		draw_rect(Rect2(cx - 2.0, py + 4.0, 4.0, 2.0), Color("#B87B32") if earned else Color("#342E28"))
		if earned:
			draw_rect(Rect2(cx - 1.0, py + 4.0, 2.0, 1.0), Color("#FFE694"))

		# Tier 1: Hammered-Bronze Beveled Plinth Plate (22x3)
		var t1_top := Color("#F6CA6A") if earned else Color("#433C35")
		var t1_mid := Color("#9A682E") if earned else Color("#2A2623")
		var t1_bot := Color("#4E3316") if earned else Color("#181617")
		draw_rect(Rect2(cx - 11.0, py, 22.0, 3.0), t1_mid)
		draw_rect(Rect2(cx - 11.0, py, 22.0, 1.0), t1_top)
		draw_rect(Rect2(cx - 11.0, py + 2.0, 22.0, 1.0), t1_bot)
		# Recessed glowing amber uplight slit centered in the bronze top plate
		if earned:
			draw_rect(Rect2(cx - 4.0, py, 8.0, 1.0), Color("#FFF7CC"))
			draw_rect(Rect2(cx - 3.0, py + 1.0, 6.0, 1.0), crest_color.lightened(0.32))


class _MuseumGlassCaseOverlay extends Control:
	## Subtle pixel-stepped diagonal glass-case reflection across the 2x4 relic display bay.
	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 32.0 or h < 32.0:
			return
		# Crisp 1px top & left glass catch-light inner edge
		draw_line(Vector2(1.0, 1.0), Vector2(w - 2.0, 1.0), Color(0.92, 0.96, 1.0, 0.08), 1.0)
		draw_line(Vector2(1.0, 1.0), Vector2(1.0, h - 2.0), Color(0.92, 0.96, 1.0, 0.06), 1.0)

		# Three crisp pixel-stepped diagonal glass reflections (classic HD-2D museum cabinet sheen)
		var bands := [
			[w * 0.16, 16.0, Color(0.94, 0.96, 1.0, 0.048)],
			[w * 0.23, 5.0,  Color(1.0, 0.96, 0.86, 0.042)],
			[w * 0.68, 12.0, Color(0.94, 0.96, 1.0, 0.036)],
		]
		var step_h := 2.0
		for b in bands:
			var start_x: float = float(b[0])
			var bw: float = float(b[1])
			var col: Color = b[2] as Color
			var y := 0.0
			while y < h:
				var x := floorf(start_x - y * 0.52)
				var rx0 := clampf(x, 0.0, w)
				var rx1 := clampf(x + bw, 0.0, w)
				if rx1 > rx0:
					draw_rect(Rect2(rx0, y, rx1 - rx0, minf(step_h, h - y)), col)
				y += step_h


class _EngravedBronzePlaqueTrim extends Control:
	## Hammered-bronze top specular lip, inner hairline groove, and four brass corner rivets
	## giving the Achievement Nameplate and Bottom Milestone Cards museum-plaque richness.
	var compact: bool = false

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 16.0 or h < 10.0:
			return
		# Top metallic bronze catch-light & bottom dark bevel shadow
		draw_line(Vector2(2.0, 1.0), Vector2(w - 2.0, 1.0), Color(1.0, 0.90, 0.62, 0.34), 1.0)
		draw_line(Vector2(2.0, h - 1.5), Vector2(w - 2.0, h - 1.5), Color(0.05, 0.04, 0.03, 0.72), 1.0)
		# Four brass corner studs cleanly nested in the outer border margin
		var inset := 2.0
		for rv: Vector2 in [
			Vector2(inset, inset),
			Vector2(w - inset - 2.0, inset),
			Vector2(inset, h - inset - 2.0),
			Vector2(w - inset - 2.0, h - inset - 2.0),
		]:
			draw_rect(Rect2(rv, Vector2(2.0, 2.0)), Color("#8F6028"))
			draw_rect(Rect2(rv, Vector2(1.0, 1.0)), Color("#FFE28A"))


class _StreakRibbonBadge extends Control:
	## Metallic Battle Tower milestone ribbon badge (Bronze 7 / Silver 14 / Gold 21 / Prism 50)
	## with notched pennant tail, beveled metallic rim, and integer-crisp 6px numeral.
	var _label_text: String = "7"
	var _tier: String = "bronze"
	var _earned: bool = false
	var _lbl: Label = null

	func setup(txt: String, tier_id: String, earned_flag: bool, font: Font, font_sz: int) -> void:
		_label_text = txt
		_tier = tier_id
		_earned = earned_flag
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		custom_minimum_size = Vector2(16.0 if txt.length() <= 2 else 21.0, 15.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		_lbl = Label.new()
		_lbl.text = txt
		_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lbl.offset_bottom = -3.0
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if font != null:
			_lbl.add_theme_font_override("font", font)
		_lbl.add_theme_font_size_override("font_size", font_sz)
		_lbl.add_theme_color_override("font_color", _get_text_color())
		add_child(_lbl)
		queue_redraw()

	func _get_palette() -> Dictionary:
		if not _earned:
			return {
				"fill": Color("#13141A"),
				"border": Color("#3C352E"),
				"hi": Color("#524940"),
				"tail": Color("#1D1B1E"),
				"text": Color("#6A6258"),
			}
		match _tier:
			"bronze":
				return {
					"fill": Color("#462814"),
					"border": Color("#D48244"),
					"hi": Color("#FFBE80"),
					"tail": Color("#9A4C22"),
					"text": Color("#FFE4B8"),
				}
			"silver":
				return {
					"fill": Color("#243040"),
					"border": Color("#BACCE0"),
					"hi": Color("#F0F8FF"),
					"tail": Color("#5C7898"),
					"text": Color("#F4FAFF"),
				}
			"gold":
				return {
					"fill": Color("#47300E"),
					"border": Color("#F4B836"),
					"hi": Color("#FFF2A0"),
					"tail": Color("#B87618"),
					"text": Color("#FFF6C4"),
				}
			_: # prism (50 streak)
				return {
					"fill": Color("#1A3446"),
					"border": Color("#76EAFF"),
					"hi": Color("#FFFFFF"),
					"tail": Color("#4698CC"),
					"text": Color("#ECFCFF"),
				}

	func _get_text_color() -> Color:
		return _get_palette()["text"] as Color

	func _draw() -> void:
		var pal := _get_palette()
		var w := floorf(size.x)
		var h := floorf(size.y)
		var body_h := h - 3.0
		var fill_c: Color = pal["fill"] as Color
		var bd_c: Color = pal["border"] as Color
		var hi_c: Color = pal["hi"] as Color
		var tail_c: Color = pal["tail"] as Color

		# Twin notched ribbon tails peeking beneath the metallic plaque
		var mid_x := floorf(w * 0.5)
		draw_rect(Rect2(2.0, body_h - 1.0, mid_x - 3.0, 4.0), tail_c)
		draw_rect(Rect2(mid_x + 1.0, body_h - 1.0, w - mid_x - 3.0, 4.0), tail_c)
		# Crisp notch cutout at bottom center
		draw_rect(Rect2(3.0, body_h + 2.0, mid_x - 5.0, 1.0), bd_c if _earned else Color("#282422"))
		draw_rect(Rect2(mid_x + 2.0, body_h + 2.0, w - mid_x - 5.0, 1.0), bd_c if _earned else Color("#282422"))

		# Metallic shield/plaque body
		draw_rect(Rect2(0.0, 0.0, w, body_h), bd_c)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, body_h - 2.0), fill_c)
		# Specular top bevel sheen
		draw_line(Vector2(1.0, 1.0), Vector2(w - 2.0, 1.0), hi_c, 1.0)
		if _earned:
			# Crisp corner metallic glint pixel
			draw_rect(Rect2(1.0, 1.0, 2.0, 1.0), Color("#FFFFFF"))


class _ExtinctionRibbonPennant extends Control:
	## Woven crimson-and-gold champion pennant ribbon accent on the right edge of Extinction Survivor.
	var _unlocked: bool = false

	func set_unlocked(v: bool) -> void:
		_unlocked = v
		queue_redraw()

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 8.0 or h < 12.0:
			return
		var mid_x := floorf(w * 0.5)
		var rod_c := Color("#F4B836") if _unlocked else Color("#40372E")
		var rod_hi := Color("#FFF0A4") if _unlocked else Color("#584E44")
		var silk_dark := Color("#6E161A") if _unlocked else Color("#18181E")
		var silk_mid := Color("#B82C2A") if _unlocked else Color("#222126")
		var gold_trim := Color("#F4A236") if _unlocked else Color("#3A332D")

		# Top brass banner crossbar
		draw_rect(Rect2(0.0, 1.0, w, 2.0), rod_c)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, 1.0), rod_hi)

		# Swallowtail ribbon banner body
		var poly := PackedVector2Array([
			Vector2(1.0, 3.0),
			Vector2(w - 1.0, 3.0),
			Vector2(w - 1.0, h - 1.0),
			Vector2(mid_x, h - 5.0),
			Vector2(1.0, h - 1.0),
		])
		draw_colored_polygon(poly, silk_mid)
		# Inner gold chevron & side piping
		draw_line(Vector2(2.0, 3.0), Vector2(2.0, h - 3.0), gold_trim, 1.0)
		draw_line(Vector2(w - 2.0, 3.0), Vector2(w - 2.0, h - 3.0), gold_trim, 1.0)
		draw_rect(Rect2(3.0, 3.0, w - 6.0, 2.0), silk_dark)
		if _unlocked:
			# Golden star-diamond center stitch
			draw_rect(Rect2(mid_x - 1.0, 6.0, 3.0, 3.0), Color("#FFE28A"))
			draw_rect(Rect2(mid_x, 7.0, 1.0, 1.0), Color("#FFFFFF"))
